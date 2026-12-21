// pail: the web app's writing. uploads, deletes, moves and new collections
// all go to the S3 endpoint at /pail with the session cookie, the same
// path any S3 client takes. the pages work for reading without it.

const MAX = 8 * 1024 * 1024
const $ = id => document.getElementById(id)
const url = key => '/pail/' + key.split('/').map(encodeURIComponent).join('/')
const s3 = (key, init = {}) => fetch(url(key), { credentials: 'same-origin', ...init })
const say = text => { const s = $('status'); if (s) s.textContent = text }

// a key that is free: cat.jpg, then cat-2.jpg, cat-3.jpg
async function free(dir, name) {
  const dot = name.lastIndexOf('.')
  const stem = dot > 0 ? name.slice(0, dot) : name
  const ext = dot > 0 ? name.slice(dot) : ''
  for (let n = 1; ; n++) {
    const key = dir + (n === 1 ? name : stem + '-' + n + ext)
    if ((await s3(key, { method: 'HEAD' })).status === 404) return key
  }
}

async function upload(dir, files) {
  let done = 0, failed = []
  for (const f of files) {
    if (f.size > MAX) { failed.push(f.name + ' (over 8 MB)'); continue }
    say('Uploading ' + f.name + '…')
    const key = await free(dir, f.name.replace(/\//g, '-'))
    const r = await s3(key, { method: 'PUT', body: f, headers: { 'content-type': f.type || 'application/octet-stream' } })
    r.ok ? done++ : failed.push(f.name + ' (' + r.status + ')')
  }
  say(failed.length ? 'Not uploaded: ' + failed.join(', ') : '')
  if (done) location.reload()
}

async function move(key, dir) {
  const name = key.split('/').pop()
  const to = await free(dir, name)
  const copy = await s3(to, { method: 'PUT', headers: { 'x-amz-copy-source': url(key) } })
  if (!copy.ok) { say('Could not move ' + name + ' (' + copy.status + ')'); return false }
  await s3(key, { method: 'DELETE' })
  return to
}

// a pdf's thumbnail is its first page in the browser's own viewer. a
// browser without one would download the file, so there the badge stays.
if (navigator.pdfViewerEnabled) for (const badge of document.querySelectorAll('[data-pdf]')) {
  const page = document.createElement('div')
  const view = document.createElement('iframe')
  page.className = 'pdf'
  view.loading = 'lazy'
  view.tabIndex = -1
  view.title = 'First page'
  view.src = badge.dataset.pdf + '#toolbar=0&navpanes=0&scrollbar=0&view=FitH'
  page.append(view)
  badge.replaceWith(page)
}

// dropping files on a collection tile or a breadcrumb uploads them into
// that collection, and anywhere else below the header into this one.
// dropping an item on a tile or a breadcrumb moves it there.
const drop = $('drop')
const here = drop ? drop.dataset.here : null
let dragged = null
const files = e => !dragged && e.dataTransfer.types.includes('Files')
const within = (e, sel) => e.target.closest ? e.target.closest(sel) : null
const takesFiles = e => files(e) && here !== null && !within(e, 'header')
document.addEventListener('dragstart', e => {
  const card = within(e, '[data-key]')
  dragged = card ? card.dataset.key : null
})
document.addEventListener('dragover', e => {
  const target = within(e, '[data-dir]')
  if (target && (dragged || files(e))) {
    e.preventDefault(); target.classList.add('over'); document.body.classList.remove('dragging')
  }
  else if (takesFiles(e)) { e.preventDefault(); document.body.classList.add('dragging') }
  else document.body.classList.remove('dragging')
})
document.addEventListener('dragleave', e => {
  const target = within(e, '[data-dir]')
  if (target && !target.contains(e.relatedTarget)) target.classList.remove('over')
  if (!e.relatedTarget) document.body.classList.remove('dragging')
})
document.addEventListener('drop', async e => {
  document.body.classList.remove('dragging')
  const target = within(e, '[data-dir]')
  if (target) target.classList.remove('over')
  if (dragged) {
    e.preventDefault()
    const key = dragged; dragged = null
    if (target && !key.startsWith(target.dataset.dir + key.split('/').pop())) {
      if (await move(key, target.dataset.dir)) location.reload()
    }
    return
  }
  if (!e.dataTransfer.files.length) return
  if (target) { e.preventDefault(); upload(target.dataset.dir, [...e.dataTransfer.files]); return }
  if (!takesFiles(e)) return
  e.preventDefault()
  upload(here, [...e.dataTransfer.files])
})
document.addEventListener('dragend', () => { dragged = null })
const pick = $('pick')
if (pick) pick.addEventListener('change', () => upload(here, [...pick.files]))

const fresh = $('new-collection')
if (fresh) fresh.addEventListener('click', async () => {
  const name = (prompt('Name the collection') || '').trim().replace(/\//g, '-')
  if (!name) return
  const r = await s3(here + name + '/', { method: 'PUT' })
  r.ok ? location.reload() : say('Could not make ' + name + ' (' + r.status + ')')
})

document.addEventListener('click', async e => {
  const del = e.target.closest('[data-delete]')
  if (del) {
    const key = del.dataset.delete
    if (!confirm('Delete ' + key.split('/').pop() + '? Its link stops working at once.')) return
    const r = await s3(key, { method: 'DELETE' })
    if (!r.ok) { say('Could not delete (' + r.status + ')'); return }
    if (del.dataset.back) location.href = del.dataset.back
    else del.closest('.card').remove()
    return
  }
  const copy = e.target.closest('[data-copy]')
  if (copy) {
    const v = copy.dataset.copy
    const text = /^https?:/.test(v) || !v.startsWith('/') ? v : location.origin + v
    try {
      await navigator.clipboard.writeText(text)
      copy.classList.add('copied')
      setTimeout(() => copy.classList.remove('copied'), 1200)
    } catch { prompt('Copy this', text) }
  }
})

document.addEventListener('submit', async e => {
  const f = e.target
  if (f.dataset.confirm && !confirm(f.dataset.confirm)) { e.preventDefault(); return }
  if (f.id !== 'move') return
  e.preventDefault()
  const to = await move(f.dataset.key, $('move-to').value)
  if (to) location.href = '/grubbery/pail/item/' + to.split('/').map(seg =>
    [...new TextEncoder().encode(seg)].map(b => {
      const c = String.fromCharCode(b)
      return /[a-z0-9._-]/.test(c) ? c : '~' + b.toString(16).padStart(2, '0')
    }).join('')).join('/')
})
