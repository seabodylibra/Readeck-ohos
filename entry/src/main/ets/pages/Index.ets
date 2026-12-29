import { Library, Book, Mark, matches, pathFor } from '../Library'
import { Reader } from '../Reader'
import { common } from '@kit.AbilityKit'
import { systemShare } from '@kit.ShareKit'

const ink = $r('app.color.ink')
const muted = $r('app.color.muted')
const brand = $r('app.color.brand')
const paper = $r('app.color.paper')
const card = $r('app.color.card')

interface Summary {
  id: string
  bookmark_id: string
  bookmark_title: string
  text: string
  note: string
}

@Entry
@Component
struct Index {
  private lib: Library = new Library()
  @State online: boolean = false
  @State busy: boolean = false
  @State message: string = ''
  @State server: string = ''
  @State token: string = ''
  @State code: string = ''
  @State verify: string = ''
  @State books: Book[] = []
  @State tab: string = '全部'
  @State q: string = ''
  @State wide: boolean = false
  @State current: string = ''
  @State html: string = ''
  @State labels: string = ''
  @State marks: Mark[] = []
  @State panel: boolean = false
  @State textScale: number = 19
  @State adding: boolean = false
  @State highlights: boolean = false
  @State summaries: Summary[] = []
  @State sortMode: number = 0
  @State editing: string = ''
  @State note: string = ''
  @State shade: string = ''
  @State titleDraft: string = ''
  @State pending: string[] = []
  @State restored: boolean = false
  @StorageLink('incoming') @Watch('received') incoming: string = ''

  received(): void {
    if (this.incoming && !this.adding) {
      this.adding = true
      this.closeReader()
    }
  }

  aboutToAppear(): void {
    this.received()
    this.lib.dir = (this.getUIContext().getHostContext() as common.UIAbilityContext).filesDir
    this.restoreSession()
  }

  restoreSession(): void {
    this.run(async () => {
      this.online = await this.lib.client.restore()
      if (!this.online) this.lib.clear()
      this.restored = true
      if (this.online) {
        this.books = JSON.parse(await this.lib.read('index') || '[]') as Book[]
        this.pending = JSON.parse(await this.lib.read('pending') || '[]') as string[]
        this.textScale = Number(await this.lib.read('scale')) || 19
        this.summaries = JSON.parse(await this.lib.read('highlights') || '[]') as Summary[]
        if (!this.books.length) await this.refresh()
        else this.message = '已载入离线书架，点同步获取更新'
      }
    })
  }

  async run(job: () => Promise<void>): Promise<void> {
    if (this.busy) return
    this.busy = true
    this.message = ''
    try {
      await job()
    } catch (e) {
      const reason = (e as Error).message || ''
      this.message = /^(服务器返回 HTTP \d+|请|连接失败|无法|授权地址|令牌格式|同步时)/.test(reason) ?
        reason : '操作失败，请检查网络、服务器版本或本地存储'
    } finally {
      this.busy = false
    }
  }

  async refresh(): Promise<void> {
    this.books = await this.lib.sync()
    if (this.current && !this.books.some((b: Book) => b.id === this.current)) this.closeReader()
    this.message = '已同步 ' + this.books.length + ' 条书签'
  }

  visibleBooks(): Book[] {
    const list = this.books.filter((b: Book) => matches(b, this.tab, this.q))
    if (this.sortMode === 1) return list.reverse()
    if (this.sortMode === 2) return list.sort((a: Book, b: Book) => a.title.localeCompare(b.title))
    return list
  }

  visibleSummaries(): Summary[] {
    const q = this.q.toLowerCase()
    if (!q) return this.summaries
    return this.summaries.filter((s: Summary) => (s.text + s.note + s.bookmark_title).toLowerCase().includes(q))
  }

  async globalMarks(): Promise<void> {
    const all: Summary[] = []
    const seen = new Set<string>()
    while (true) {
      const page = JSON.parse(await this.lib.client.get('bookmarks/annotations?limit=100&offset=' + all.length)) as Summary[]
      if (!page.length) break
      for (const item of page) {
        if (seen.has(item.id)) throw new Error('同步时高亮发生变化，请重试')
        seen.add(item.id)
        all.push(item)
      }
    }
    this.lib.write('highlights', JSON.stringify(all))
    this.summaries = all
  }

  savePending(items: string[]): void {
    this.lib.write('pending', JSON.stringify(items))
    this.pending = items
  }

  async sendPending(): Promise<void> {
    while (this.pending.length) {
      await this.lib.client.post('bookmarks', JSON.stringify({ url: this.pending[0], title: '', labels: [] }))
      this.savePending(this.pending.slice(1))
    }
    this.adding = false
    await this.refresh()
  }

  async enter(): Promise<void> {
    this.online = true
    this.token = ''
    this.code = ''
    this.verify = ''
    await this.refresh()
  }

  closeReader(): void {
    this.current = ''
    this.html = ''
    this.marks = []
    this.panel = false
    this.editing = ''
    this.note = ''
  }

  onBackPress(): boolean {
    if (this.panel) this.panel = false
    else if (this.current) this.closeReader()
    else if (this.adding) this.adding = false
    else return false
    return true
  }

  async fetchMarks(id: string): Promise<void> {
    const raw = await this.lib.client.get(pathFor(id) + '/annotations')
    const marks = JSON.parse(raw) as Mark[]
    this.lib.write(id + '.marks', raw)
    if (this.current === id) this.marks = marks
  }

  async reloadAnnotations(book: Book): Promise<void> {
    await this.fetchMarks(book.id)
    this.lib.write(book.id + '.version', '')
    const raw = await this.lib.client.get(pathFor(book.id) + '/article')
    this.lib.write(book.id + '.html', raw)
    this.lib.write(book.id + '.version', book.updated)
    if (this.current === book.id) this.html = raw
  }

  resizeBy(delta: number): void {
    this.run(async () => {
      this.textScale = Math.min(34, Math.max(14, this.textScale + delta))
      this.lib.write('scale', String(this.textScale))
    })
  }

  async openBook(book: Book): Promise<void> {
    this.closeReader()
    this.current = book.id
    this.titleDraft = book.title
    this.labels = book.labels.join(', ')
    const html = await this.lib.read(book.id + '.html')
    if (this.current !== book.id) return
    this.html = html
    const marks = await this.lib.read(book.id + '.marks')
    if (this.current !== book.id) return
    this.marks = JSON.parse(marks || '[]') as Mark[]
    if (!book.has_article) {
      this.message = '此书签暂无正文，可打开原文'
      return
    }
    const version = html ? await this.lib.read(book.id + '.version') : ''
    if (this.current !== book.id) return
    if (!html || version !== book.updated) {
      const raw = await this.lib.client.get(pathFor(book.id) + '/article')
      this.lib.write(book.id + '.html', raw)
      this.lib.write(book.id + '.version', book.updated)
      if (this.current === book.id) this.html = raw
    }
    await this.fetchMarks(book.id)
  }

  change(book: Book, body: string): void {
    this.run(async () => {
      await this.lib.client.patch(pathFor(book.id), body)
      const saved = JSON.parse(await this.lib.client.get(pathFor(book.id))) as Book
      this.books = this.books.map((b: Book) => b.id === saved.id ? saved : b)
      this.lib.write('index', JSON.stringify(this.books))
      this.message = '已保存'
    })
  }

  visit(url: string): void {
    if (!/^https?:\/\//i.test(url)) return
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext
    ctx.startAbility({ action: 'ohos.want.action.viewData', uri: url }).catch(() => {
      this.message = '无法打开浏览器'
    })
  }

  async share(book: Book): Promise<void> {
    if (!/^https?:\/\//i.test(book.url)) throw new Error('无法分享此地址')
    const data = new systemShare.SharedData({ utd: 'general.hyperlink', content: book.url, title: book.title })
    const sheet = new systemShare.ShareController(data)
    await sheet.show(this.getUIContext().getHostContext() as common.UIAbilityContext, {})
  }

  deleteBook(book: Book): void {
    this.getUIContext().showAlertDialog({ title: '从服务器删除这条书签？', message: book.title || book.url,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '删除', action: () => this.run(async () => {
        await this.lib.client.remove(pathFor(book.id))
        this.closeReader()
        this.books = this.books.filter((b: Book) => b.id !== book.id)
        this.lib.write('index', JSON.stringify(this.books))
        this.summaries = this.summaries.filter((s: Summary) => s.bookmark_id !== book.id)
        this.lib.write('highlights', JSON.stringify(this.summaries))
        this.lib.forget(book.id)
        this.message = '已提交删除'
      }) } })
  }

  @Builder
  action(label: string, click: () => void, active: boolean = false) {
    Button(label).fontSize(14).height(38).fontColor(active ? paper : brand)
      .backgroundColor(active ? brand : card).enabled(!this.busy).onClick(click)
  }

  @Builder
  login() {
    Scroll() {
      Column({ space: 16 }) {
        Text('Readeck').fontSize(40).fontWeight(FontWeight.Bold).fontColor(brand)
        Text('连接你的阅读库').fontSize(22).fontColor(ink)
        TextInput({ placeholder: 'https://你的服务器', text: this.server })
          .onChange((v: string) => { this.server = v; this.code = '' })
        if (this.code) {
          Text(this.code).fontSize(28).fontColor(ink).copyOption(CopyOptions.LocalDevice)
          Text(this.verify).fontColor(brand).onClick(() => this.visit(this.verify))
          this.action('已在浏览器授权，检查登录', () => this.run(async () => {
            if (await this.lib.client.pollDevice()) await this.enter()
            else this.message = '等待授权，请稍后再检查'
          }), true)
        } else {
          this.action('获取设备授权码', () => this.run(async () => {
            const prompt = await this.lib.client.beginDevice(this.server)
            this.code = prompt.code
            this.verify = prompt.url
          }), true)
        }
        Divider()
        Text('或使用个人 API 令牌').fontColor(muted)
        TextInput({ placeholder: 'API 令牌', text: this.token }).type(InputType.Password)
          .onChange((v: string) => { this.token = v })
        this.action('连接', () => this.run(async () => {
          this.lib.clear()
          await this.lib.client.login(this.server, this.token)
          await this.enter()
        }))
      }.constraintSize({ maxWidth: 460 }).width('100%').padding(24)
    }.layoutWeight(1)
  }

  @Builder
  shelf() {
    Column({ space: 10 }) {
      Row({ space: 6 }) {
        Text(this.highlights ? '高亮' : '阅读库').fontColor(ink).fontSize(23).fontWeight(FontWeight.Bold).layoutWeight(1)
        this.action(this.highlights ? '书签' : '高亮', () => {
          this.highlights = !this.highlights
          if (this.highlights) this.run(async () => this.globalMarks())
        })
        this.action('同步', () => this.run(async () => this.refresh()))
        this.action('添加', () => { this.adding = !this.adding }, true)
      }.width('100%')
      if (this.adding) {
        TextInput({ placeholder: '粘贴或分享网址', text: this.incoming })
          .onChange((v: string) => { this.incoming = v })
        this.action('保存到 Readeck', () => this.run(async () => {
          const url = this.incoming.trim()
          if (!/^https?:\/\/[^\s]+$/i.test(url)) throw new Error('请输入有效网址')
          if (!this.pending.includes(url)) this.savePending(this.pending.concat([url]))
          this.incoming = ''
          await this.sendPending()
        }), true)
      }
      if (this.pending.length) {
        Row() {
          Text(this.pending[0]).layoutWeight(1).maxLines(1).fontColor(muted)
          this.action('重试 ' + this.pending.length + ' 项', () => this.run(async () => this.sendPending()))
          this.action('移除首项', () => this.run(async () => { this.savePending(this.pending.slice(1)) }))
        }
      }
      Search({ value: this.q, placeholder: this.highlights ? '搜索高亮和笔记' : '搜索标题、摘要或 #标签' }).onChange((v: string) => { this.q = v })
      if (this.highlights) {
        List({ space: 10 }) {
          Repeat<Summary>(this.visibleSummaries())
            .each((row: RepeatItem<Summary>) => {
              ListItem() {
                Column({ space: 8 }) {
                  Text(row.item.bookmark_title).fontSize(14).fontColor(brand)
                  Text(row.item.text).fontColor(ink)
                  if (row.item.note) { Text(row.item.note).fontColor(muted) }
                }.width('100%').padding(15).backgroundColor(card).borderRadius(16).onClick(() => {
                  const found = this.books.find((b: Book) => b.id === row.item.bookmark_id)
                  if (found) this.run(async () => this.openBook(found))
                  else this.message = '请先同步书签'
                })
              }
            })
            .key((s: Summary) => s.id)
            .virtualScroll()
        }.layoutWeight(1).width('100%')
      } else {
      Row({ space: 4 }) {
        ForEach(['全部', '待读', '收藏', '归档'], (t: string) => {
          this.action(t, () => { this.tab = t }, this.tab === t)
        })
      }
      List({ space: 10 }) {
        ForEach(this.visibleBooks(), (b: Book) => {
          ListItem() {
            Column({ space: 7 }) {
              Text((b.is_marked ? '★  ' : '') + (b.site_name || b.url)).fontColor(brand).fontSize(13).maxLines(1)
              Text(b.title || b.url).fontSize(19).fontWeight(FontWeight.Medium).fontColor(ink).maxLines(3)
              if (b.description) {
                Text(b.description).fontSize(14).fontColor(muted).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              Text((b.is_archived ? '归档  ' : '') + (b.read_progress || 0) + '%   ' +
                b.labels.map((v: string) => '#' + v).join('  ')).fontSize(13).fontColor(muted)
            }.width('100%').alignItems(HorizontalAlign.Start).padding(16).borderRadius(16)
              .backgroundColor(card).onClick(() => this.run(async () => this.openBook(b)))
          }
        }, (b: Book) => b.id + b.updated)
      }.layoutWeight(1).width('100%')
      }
      Row() {
        Text('共 ' + this.books.length + ' 条').fontColor(muted).layoutWeight(1)
        if (!this.highlights) {
          this.action(['默认顺序','倒序','按标题'][this.sortMode], () => { this.sortMode = (this.sortMode + 1) % 3 })
        }
        this.action('退出', () => {
          this.getUIContext().showAlertDialog({ title: '退出并清除离线内容？', message: '服务器上的书签会保留。待发送的 ' + this.pending.length + ' 个网址将被移除。',
            primaryButton: { value: '取消', action: () => {} },
            secondaryButton: { value: '退出', action: () => this.run(async () => {
              await this.lib.client.logout()
              this.online = false
              this.books = []
              this.pending = []
              this.summaries = []
              this.highlights = false
              this.q = ''
              this.labels = ''
              this.titleDraft = ''
              this.closeReader()
              this.lib.clear()
            }) } })
        })
      }
    }.width(this.wide && this.current ? '38%' : '100%').padding(12).height('100%')
  }

  @Builder
  detail(b: Book) {
    Column({ space: 8 }) {
      Row({ space: 4 }) {
        this.action('返回', () => this.closeReader())
        this.action(b.is_marked ? '已收藏' : '收藏', () => this.change(b, JSON.stringify({ is_marked: !b.is_marked })), b.is_marked)
        this.action(b.is_archived ? '移出' : '归档', () => this.change(b, JSON.stringify({ is_archived: !b.is_archived })))
        this.action('更多', () => { this.panel = !this.panel })
      }
      Text(b.title || b.url).fontColor(ink).fontSize(21).fontWeight(FontWeight.Bold).maxLines(2)
      if (this.panel) {
        Scroll() {
          Column({ space: 10 }) {
            Row() {
              this.action('原文', () => this.visit(b.url))
              this.action('A−', () => this.resizeBy(-2))
              this.action('A+', () => this.resizeBy(2))
              this.action(b.read_progress === 100 ? '设为未读' : '设为已读', () =>
                this.change(b, JSON.stringify({ read_progress: b.read_progress === 100 ? 0 : 100 })))
            }
            TextInput({ text: this.titleDraft, placeholder: '标题' }).onChange((v: string) => { this.titleDraft = v })
            this.action('保存标题', () => this.change(b, JSON.stringify({ title: this.titleDraft })))
            Row({ space: 8 }) {
              this.action('分享原文', () => this.run(async () => this.share(b)))
              this.action('删除书签', () => this.deleteBook(b))
            }
            TextInput({ text: this.labels, placeholder: '逗号分隔标签' }).onChange((v: string) => { this.labels = v })
            this.action('保存标签', () => this.change(b, JSON.stringify({
              labels: this.labels.split(/[,，]/).map((v: string) => v.trim()).filter((v: string) => v.length > 0)
            })))
            Text('高亮 · ' + this.marks.length).fontSize(18).fontColor(brand)
            ForEach(this.marks, (m: Mark) => {
              Text(m.text + (m.note ? '\n' + m.note : '')).fontColor(ink).copyOption(CopyOptions.LocalDevice)
              if (this.editing === m.id) {
                TextInput({ text: this.note, placeholder: '笔记' }).onChange((v: string) => { this.note = v })
                Row({ space: 5 }) {
                  ForEach(['yellow','green','blue','red'], (color: string) => {
                    Button(this.shade === color ? '✓' : '').fontColor(Color.Black).width(44).backgroundColor(color)
                      .onClick(() => { this.shade = color })
                  })
                }
                this.action('保存笔记与颜色', () => this.run(async () => {
                  await this.lib.client.patch(pathFor(b.id) + '/annotations/' + encodeURIComponent(m.id),
                    JSON.stringify({ color: this.shade, note: this.note }))
                  this.editing = ''
                  await this.reloadAnnotations(b)
                }))
              } else {
                this.action('编辑高亮', () => { this.note = m.note || ''; this.shade = m.color; this.editing = m.id })
              }
              this.action('移除高亮', () => this.run(async () => {
                await this.lib.client.remove(pathFor(b.id) + '/annotations/' + encodeURIComponent(m.id))
                await this.reloadAnnotations(b)
              }))
            })
          }
        }.layoutWeight(1)
      } else if (this.html) {
        Reader({ html: this.html, textScale: this.textScale, progressValue: b.read_progress || 0,
          onSave: (percent: number) => this.change(b, JSON.stringify({ read_progress: percent })),
          onHighlight: (body: string) => {
          this.run(async () => {
            await this.lib.client.post(pathFor(b.id) + '/annotations', body)
            await this.reloadAnnotations(b)
            this.message = '高亮已保存，点更多查看'
          })
        } }).layoutWeight(1)
      } else {
        Text(b.description).fontColor(muted)
        this.action('打开原文', () => this.visit(b.url))
      }
    }.padding(10).height('100%').layoutWeight(1)
  }

  build() {
    Column() {
      if (this.busy) {
        Progress({ value: 0, type: ProgressType.Linear }).color(brand)
      }
      if (this.message || this.busy) {
        Text(this.busy ? '正在处理…' : this.message).fontColor(brand).fontSize(14).padding(6)
          .onClick(() => { this.message = '' })
      }
      if (!this.restored) {
        if (!this.busy) {
          this.action('重新读取凭据', () => this.restoreSession())
        }
      } else if (!this.online) {
        this.login()
      } else {
        Row() {
          if (!this.current || this.wide) {
            this.shelf()
          }
          ForEach(this.books.filter((b: Book) => b.id === this.current), (b: Book) => {
            this.detail(b)
          }, (b: Book) => b.id + b.updated)
        }.layoutWeight(1).width('100%')
      }
    }.width('100%').height('100%').backgroundColor(paper)
      .onAreaChange((oldArea: Area, area: Area) => { this.wide = Number(area.width) >= 760 })
  }
}

