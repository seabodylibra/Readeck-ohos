// SPDX-License-Identifier: GPL-3.0-only
import { asset } from '@kit.AssetStoreKit'
import { http } from '@kit.NetworkKit'
import { BusinessError } from '@kit.BasicServicesKit'
import { util } from '@kit.ArkTS'

interface Session {
  server: string
  token: string
  oauth: boolean
}

interface Profile {
  user: Object
}

export interface DevicePrompt {
  url: string
  code: string
}

interface Registration {
  client_id: string
}

interface Grant {
  verification_uri: string
  user_code: string
  device_code: string
  expires_in: number
  interval: number
}

interface TokenResult {
  access_token: string
  error: string
}

const DEVICE = 'urn:ietf:params:oauth:grant-type:device_code'

// Avoid propagating parser diagnostics containing fragments of an OAuth reply.
function parseReply(value: string): Object {
  try {
    const data = JSON.parse(value) as Object
    if (data && typeof data === 'object') {
      return data
    }
  } catch {
    throw new Error('授权响应格式错误')
  }
  throw new Error('授权响应格式错误')
}

function endpoint(input: string): string {
  const server = input.trim().replace(/\/+$/, '')
  if (!/^https:\/\/([a-zA-Z0-9.-]+|\[[a-fA-F0-9:]+\])(:[0-9]+)?(\/[a-zA-Z0-9_~.-]+)*$/.test(server) ||
    server.split('/').some((s: string) => s === '.' || s === '..')) {
    throw new Error('请输入完整的 HTTPS 服务器根地址')
  }
  return server
}

function key(): asset.AssetMap {
  const query: asset.AssetMap = new Map()
  query.set(asset.Tag.ALIAS, new util.TextEncoder().encodeInto('readeck.session.v1'))
  return query
}

async function send(server: string, token: string, method: http.RequestMethod, path: string,
  body: string = ''): Promise<string> {
  if (!server || (!token && !path.startsWith('oauth/'))) {
    throw new Error('请先登录')
  }
  const format = path.endsWith('/article') ? 'text/html' : 'application/json'
  const headers: Record<string, string> = { 'Accept': format }
  if (body) headers['Content-Type'] = 'application/json'
  if (token) {
    headers['Authorization'] = 'Bearer ' + token
  }
  const options: http.HttpRequestOptions = {
    method: method, header: headers, usingCache: false, maxRedirects: 0,
    connectTimeout: 10000, readTimeout: 30000, expectDataType: http.HttpDataType.STRING
  }
  if (body) {
    options.extraData = body
  }
  const request = http.createHttp()
  let response: http.HttpResponse
  try {
    response = await request.request(server + '/api/' + path, options)
  } catch {
    throw new Error('连接失败，请检查网络、证书和服务器地址')
  } finally {
    request.destroy()
  }
  const status = response.responseCode
  if (status === 400 && path === 'oauth/token') {
    const failure = parseReply(response.result as string) as TokenResult
    if (failure.error === 'authorization_pending' || failure.error === 'slow_down') {
      return JSON.stringify({ error: failure.error })
    }
  }
  if (status < 200 || status >= 300) {
    throw new Error('服务器返回 HTTP ' + status)
  }
  return response.result as string
}

export class Client {
  private session: Session = { server: '', token: '', oauth: false }
  private host: string = ''
  private clientId: string = ''
  private deviceCode: string = ''
  private interval: number = 5000
  private next: number = 0
  private expiry: number = 0

  async restore(): Promise<boolean> {
    const query = key()
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL)
    try {
      const result = await asset.query(query)
      if (!result.length) {
        return false
      }
      const bytes = result[0].get(asset.Tag.SECRET) as Uint8Array
      this.session = JSON.parse(util.TextDecoder.create('utf-8').decodeWithStream(bytes)) as Session
      return true
    } catch (err) {
      if ((err as BusinessError).code === asset.ErrorCode.NOT_FOUND) {
        return false
      }
      throw new Error('无法读取凭据，请解锁设备后重试')
    }
  }

  async login(server: string, token: string, oauth: boolean = false): Promise<void> {
    const data: Session = { server: endpoint(server), token: token.trim(), oauth: oauth }
    if (!/^[!-~]+$/.test(data.token)) {
      throw new Error('令牌格式无效')
    }
    const profile = parseReply(await send(data.server, data.token, http.RequestMethod.GET, 'profile')) as Profile
    if (!profile.user) {
      throw new Error('无法验证用户资料')
    }
    const entry = key()
    entry.set(asset.Tag.SECRET, new util.TextEncoder().encodeInto(JSON.stringify(data)))
    entry.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_UNLOCKED)
    entry.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE)
    await asset.add(entry)
    this.session = data
    this.deviceCode = ''
  }

  async logout(): Promise<void> {
    const old = this.session
    try {
      await asset.remove(key())
    } catch (err) {
      if ((err as BusinessError).code !== asset.ErrorCode.NOT_FOUND) {
        throw new Error('无法清除本机凭据')
      }
    }
    this.session = { server: '', token: '', oauth: false }
    this.deviceCode = ''
    if (old.oauth) {
      try {
        await send(old.server, '', http.RequestMethod.POST, 'oauth/revoke', JSON.stringify({ token: old.token }))
      } catch {
        // Offline logout still clears the local session.
      }
    }
  }

  async get(path: string): Promise<string> {
    return send(this.session.server, this.session.token, http.RequestMethod.GET, path)
  }

  async post(path: string, body: string): Promise<string> {
    return send(this.session.server, this.session.token, http.RequestMethod.POST, path, body)
  }

  async patch(path: string, body: string): Promise<void> {
    await send(this.session.server, this.session.token, http.RequestMethod.PATCH, path, body)
  }

  async remove(path: string): Promise<void> {
    await send(this.session.server, this.session.token, http.RequestMethod.DELETE, path)
  }

  async beginDevice(server: string): Promise<DevicePrompt> {
    const host = endpoint(server)
    this.deviceCode = ''
    const registration = JSON.stringify({
      client_name: 'Readeck for HarmonyOS', client_uri: 'https://readeck.org/',
      software_id: 'org.readeck.apps.harmony', software_version: '0.1.0', grant_types: [DEVICE]
    })
    const app = parseReply(await send(host, '', http.RequestMethod.POST, 'oauth/client', registration)) as Registration
    const request = JSON.stringify({ client_id: app.client_id, scope: 'bookmarks:read bookmarks:write profile:read' })
    const grant = parseReply(await send(host, '', http.RequestMethod.POST, 'oauth/device', request)) as Grant
    if (!grant.verification_uri.startsWith(host + '/') || !grant.user_code || !grant.device_code) {
      throw new Error('授权地址或设备码无效')
    }
    this.host = host
    this.clientId = app.client_id
    this.deviceCode = grant.device_code
    this.interval = Math.max(1, grant.interval || 5) * 1000
    this.next = Date.now() + this.interval
    this.expiry = Date.now() + grant.expires_in * 1000
    return { url: grant.verification_uri, code: grant.user_code }
  }

  async pollDevice(): Promise<boolean> {
    if (!this.deviceCode || Date.now() >= this.expiry) {
      throw new Error('请重新申请设备授权')
    }
    if (Date.now() < this.next) {
      return false
    }
    this.next = Date.now() + this.interval
    const host = this.host
    const request = JSON.stringify({ grant_type: DEVICE, client_id: this.clientId, device_code: this.deviceCode })
    const token = parseReply(await send(host, '', http.RequestMethod.POST, 'oauth/token', request)) as TokenResult
    if (token.error === 'slow_down') {
      this.interval += 5000
      this.next = Date.now() + this.interval
    }
    if (!token.access_token) {
      return false
    }
    await this.login(host, token.access_token, true)
    return true
  }
}

