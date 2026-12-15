import {readFileSync} from 'node:fs'
import {stripTypeScriptTypes} from 'node:module'
import assert from 'node:assert/strict'
import {test} from 'node:test'

const read = name => readFileSync(new URL('../entry/src/main/ets/' + name + '.ets', import.meta.url),'utf8')
const client = read('Client')
const lib = read('Library')
const reader = read('Reader')
const load = async text => import('data:text/javascript;base64,' + Buffer.from(stripTypeScriptTypes(text)).toString('base64'))
const {endpoint,parseReply} = await load(client.slice(client.indexOf('function parseReply'),client.indexOf('function key')) + '\nexport {endpoint,parseReply}')
const {matches,pathFor,Library} = await load('class Client {}\n' + lib.slice(lib.indexOf('export interface Book')))
test('HTTPS endpoint including subpaths', () => {
  assert.equal(endpoint(' https://reader.example:8443/base/ '),'https://reader.example:8443/base')
  for(const s of ['http://example','https://u@example','https://example/..','https://example/#x','https://example?x','https://example/%2f','https://example/\\x']) assert.throws(()=>endpoint(s))
})
test('malformed authorization reply is redacted',()=>{
  assert.throws(()=>parseReply('untrusted response text'),{message:'授权响应格式错误'})
})
test('bookmark path cannot escape API',()=>{
  assert.equal(pathFor('AB_123'),'bookmarks/AB_123')
  for(const id of ['../profile','a?x','a/b','..','']) assert.throws(()=>pathFor(id))
})
test('Chinese exact label, free text, archived, marked, read and deleted filters',()=>{
  const b={title:'架构',labels:['中文'],description:'Read Later',url:'https://example',read_progress:100,is_archived:true,is_marked:true}
  assert(matches(b,'全部','#中文'))
  assert(!matches(b,'全部','#中'))
  assert(matches(b,'收藏','read'))
  assert(matches(b,'归档','架构'))
  assert(!matches(b,'待读',''))
  assert(!matches({...b,is_deleted:true},'全部',''))
})
test('pagination persists one complete snapshot and excludes deleted entries',async()=>{
  const l=new Library()
  const paths=[]
  const writes=[]
  l.client.get=async p=>{paths.push(p);return paths.length===1?'[{"id":"a"},{"id":"b","is_deleted":true}]':'[]'}
  l.write=(...args)=>writes.push(args)
  assert.deepEqual(await l.sync(),[{id:'a'}])
  assert.equal(paths[1],'bookmarks?limit=100&offset=2')
  assert.deepEqual(writes,[['index','[{"id":"a"}]']])
})
test('unstable or interrupted pagination preserves previous snapshot',async()=>{
  const l=new Library()
  let written=false
  l.write=()=>{written=true}
  l.client.get=async ()=>'[{"id":"a"}]'
  await assert.rejects(l.sync(),/同步时/)
  l.client.get=async ()=>{throw Error('offline')}
  await assert.rejects(l.sync(),/offline/)
  assert(!written)
})
test('static security checks for reader and network policy',()=>{
  for(const pattern of ['.blockNetwork(true)','.fileAccess(false)',"default-src 'none'",'document.createElement(\'template\')']) assert(reader.includes(pattern))
  assert(client.includes('maxRedirects: 0'))
  assert(client.includes('asset.Accessibility.DEVICE_UNLOCKED'))
  for(const file of [client,lib,reader,read('EntryAbility'),read('pages/Index')]) assert.doesNotMatch(file,/console\.|hilog\./)
})
