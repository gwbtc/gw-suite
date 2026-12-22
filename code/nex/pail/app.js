// pail: the web app's writing. uploads, deletes, moves and new collections
// all go to the S3 endpoint at /pail with the session cookie, the same
// path any S3 client takes. the pages work for reading without it.

const MAX = 8 * 1024 * 1024
const $ = id => document.getElementById(id)
const spell = key => key.split('/').map(encodeURIComponent).join('/')
const url = key => '/pail/' + spell(key)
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

// an item's page shows a pdf in the browser's own viewer. a browser
// without one would download the file, so there the badge stays.
const viewed = document.querySelector('[data-view]')
if (viewed && navigator.pdfViewerEnabled) {
  const view = document.createElement('iframe')
  view.className = 'pdf'
  view.title = 'Document'
  view.src = viewed.dataset.view + '#navpanes=0'
  viewed.replaceWith(view)
}

// a pdf's thumbnail is its first page, drawn by pdf.js at the size of its
// square. one is drawn at a time, once it nears the window. the badge
// stays on a pdf that will not draw: locked, damaged or not a pdf.
const pdfs = document.querySelectorAll('[data-pdf]')
let library = null
const loadLibrary = async () => {
  const pdf = await import('/grubbery/pail/pdf.js')
  pdf.GlobalWorkerOptions.workerSrc = '/grubbery/pail/pdf-worker.js'
  return { pdf, worker: new pdf.PDFWorker() }
}
async function drawPdf(badge) {
  library ??= loadLibrary()
  const { pdf, worker } = await library
  const box = badge.parentElement
  // four cells share a square, unless this one has it alone
  const side = box.clientWidth / (box.childElementCount > 1 ? 2 : 1) * devicePixelRatio
  const task = pdf.getDocument({ url: badge.dataset.pdf, worker })
  try {
    const page = await (await task.promise).getPage(1)
    const { width, height } = page.getViewport({ scale: 1 })
    const viewport = page.getViewport({ scale: side / Math.min(width, height) })
    const canvas = document.createElement('canvas')
    canvas.width = Math.ceil(viewport.width)
    canvas.height = Math.ceil(viewport.height)
    await page.render({ canvas, viewport }).promise
    // shown as an image, so the card draws a pdf the way it draws a photo
    const image = new Image()
    image.className = 'page'
    image.alt = ''
    image.src = URL.createObjectURL(await new Promise(done => canvas.toBlob(done)))
    await image.decode()
    URL.revokeObjectURL(image.src)
    badge.replaceWith(image)
  } finally { task.destroy() }
}
if (pdfs.length) {
  let last = Promise.resolve()
  const near = new IntersectionObserver(seen => {
    for (const { isIntersecting, target } of seen) {
      if (!isIntersecting) continue
      near.unobserve(target)
      last = last.then(() => drawPdf(target)).catch(err => console.warn('no thumbnail', target.dataset.pdf, err))
    }
  }, { rootMargin: '300px' })
  for (const badge of pdfs) near.observe(badge)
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

// the camera gives one file and keeps it selected, so clear the input
// after: pointing at the same shot twice should upload twice.
const snap = $('snap')
if (snap) snap.addEventListener('change', async () => {
  const shots = [...snap.files]
  snap.value = ''
  if (shots.length) await upload(here, shots)
})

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
    // a key ending in / is a collection. S3 deletes one key at a time, so
    // the app deletes the whole of it
    const dir = key.endsWith('/')
    const name = key.split('/').at(dir ? -2 : -1)
    if (!confirm('Delete ' + name + (dir ? ' and everything in it? Links to its items stop' : '? Its link stops') + ' working at once.')) return
    const r = dir
      ? await fetch('/grubbery/pail/delete/' + spell(key), { method: 'POST', credentials: 'same-origin' })
      : await s3(key, { method: 'DELETE' })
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
  if (to) location.href = '/grubbery/pail/item/' + spell(to)
})
