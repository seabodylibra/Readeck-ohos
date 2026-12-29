import { fileIo as fs } from '@kit.CoreFileKit'
import { Client } from './Client'

export interface Book {
  id: string
  title: string
  url: string
  site_name: string
  description: string
  labels: string[]
  is_archived: boolean
  is_marked: boolean
  is_deleted: boolean
  has_article: boolean
  read_progress: number
  updated: string
}

export interface Mark {
  id: string
  text: string
  note: string
  color: string
}

export function pathFor(id: string): string {
  if (!/^[a-zA-Z0-9_-]+$/.test(id)) throw new Error('无效编号')
  return 'bookmarks/' + id
}

export function matches(b: Book, tab: string, query: string): boolean {
  if (b.is_deleted) return false
  if (tab === '待读' && (b.is_archived || b.read_progress === 100)) return false
  if (tab === '收藏' && !b.is_marked) return false
  if (tab === '归档' && !b.is_archived) return false
  const q = query.trim().toLowerCase()
  if (q.startsWith('#')) return b.labels.some((s: string) => s.toLowerCase() === q.slice(1))
  return [b.title, b.url, b.description, b.labels.join(' ')].join(' ').toLowerCase().includes(q)
}

export class Library {
  client: Client = new Client()
  dir: string = ''
  async read(name: string): Promise<string> {
    const file = this.dir + '/rd-' + name
    if (!await fs.access(file)) return ''
    return fs.readText(file)
  }
  write(name: string, value: string): void {
    const file = this.dir + '/rd-' + name
    const handle = fs.openSync(file + '.part', fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC)
    try {
      fs.writeSync(handle.fd, value)
    } finally {
      fs.closeSync(handle)
    }
    fs.renameSync(file + '.part', file)
  }
  clear(): void {
    for (const name of fs.listFileSync(this.dir)) {
      if (name.startsWith('rd-')) fs.unlinkSync(this.dir + '/' + name)
    }
  }
  forget(id: string): void {
    pathFor(id)
    for (const suffix of ['.html', '.version', '.marks']) {
      const file = this.dir + '/rd-' + id + suffix
      if (fs.accessSync(file)) fs.unlinkSync(file)
    }
  }
  async sync(): Promise<Book[]> {
    const books: Book[] = []
    const seen = new Set<string>()
    let offset = 0
    while (true) {
      const rows = JSON.parse(await this.client.get('bookmarks?limit=100&offset=' + offset)) as Book[]
      if (!Array.isArray(rows)) throw new Error('无效列表')
      if (!rows.length) break
      for (let row of rows) {
        pathFor(row.id)
        if (seen.has(row.id)) throw new Error('同步时列表发生变化，请重试')
        seen.add(row.id)
        if (!row.is_deleted) books.push(row)
      }
      offset += rows.length
    }
    this.write('index', JSON.stringify(books))
    return books
  }
}
