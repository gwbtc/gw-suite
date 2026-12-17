// paste: the editor's behaviour. type detection, copying urls, and the
// delete confirmation. the server works without any of it: a missing
// kind is plain text.

// what a source looks like: html, markdown, or plain text. starts from
// sky's detectLanguage(), cut to three outcomes; CODE stands in for its
// other languages as evidence against markdown.
const H = /^#{1,6} +\S/, LI = /^ {0,3}([-*+]|\d+[.)]) +\S/
const Q = /^ {0,3}> /, T = /^\|.*\|\s*$/
const BOLD = /\*\*[^*\n]+\*\*/, LINK = /\[[^\]\n]+\]\([^)\s]+\)/
// lines that end like code, or begin like a comment, hoon rune or statement
const CODE = /[;{}]\s*$|^\s*(::|\/\/|\/\*|[-=|?%:~;^.!+$&*<>\/]{2}(\s|$))|^\s*(def|import|from|func|package|const|let|var|return|if|for|while)\b.*[:({]\s*$/

function kind(src) {
  const t = src.trim()
  if (!t || t.startsWith('#!')) return 'text'
  if (/^(<!--[\s\S]*?-->\s*)*(<!doctype html|<html\b)/i.test(t)) return 'html'
  if (/^<(div|span|p|h[1-6]|body|head|link|meta|script|style|nav|section|article|main|header|footer|ul|ol|table|form|img|a)\b[\s\S]*>$/i.test(t)) return 'html'
  if (/^ {0,3}(```|~~~)[\w-]*\s*$/m.test(src)) return 'mark'
  const ls = src.split('\n').filter(l => l.trim())
  const share = f => ls.filter(f).length / ls.length
  if (share(l => CODE.test(l)) > 0.15) return 'text'
  const b = src.replace(/`[^`\n]+`/g, '`x`')
  const signals = [H, LI, Q, T].filter(r => ls.some(l => r.test(l))).length
    + [BOLD, LINK, /`x`/].filter(r => r.test(b)).length
  if (signals >= 2) return 'mark'
  if (share(l => LI.test(l) || Q.test(l)) > 0.5) return 'mark'
  if (/^#{1,6} .*\n\s*\n/.test(t)) return 'mark'
  return LINK.test(b) ? 'mark' : 'text'
}

const NAMES = { text: 'plain text', html: 'HTML', mark: 'Markdown' }
const EXT = { txt: 'text', text: 'text', md: 'mark', markdown: 'mark', html: 'html', htm: 'html' }
const $ = id => document.getElementById(id)

// the editor is swapped in place, so every handler looks its elements up
// when it runs. .said is a type a dropped file's extension stated; typing
// clears it and detection takes over again.
function detect(said) {
  const text = $('text'), field = $('kind'), shown = $('detected')
  if (!text || !field || !shown) return
  const k = said || field.dataset.said || kind(text.value)
  field.value = k
  shown.textContent = 'Publishes as ' + NAMES[k]
}

document.addEventListener('input', e => {
  if (e.target.id !== 'text') return
  delete $('kind').dataset.said
  detect()
})
document.addEventListener('submit', e => {
  if (e.target.id === 'editor') detect()
  const f = e.target.closest('form[data-confirm]')
  if (f && !confirm(f.dataset.confirm)) e.preventDefault()
})

// the text box takes a dropped .txt, .md or .html file
const onText = e => e.target.closest && e.target.closest('#text')
document.addEventListener('dragover', e => {
  const t = onText(e)
  if (!t) return
  e.preventDefault()
  t.classList.add('drop')
})
document.addEventListener('dragleave', e => {
  const t = onText(e)
  if (t) t.classList.remove('drop')
})
document.addEventListener('drop', async e => {
  const t = onText(e)
  const f = t && e.dataTransfer.files[0]
  if (!f) return
  e.preventDefault()
  t.classList.remove('drop')
  const k = EXT[(f.name.match(/\.([a-z]+)$/i) || [])[1]?.toLowerCase()]
  if (!k) { $('detected').textContent = 'Drop a .txt, .md or .html file'; return }
  t.value = await f.text()
  $('kind').dataset.said = k
  detect(k)
})

// opening a paste is a change of route, not of page: fetch the editor
// for it and swap the two panels, keeping the scroll and the list
async function go(url, push) {
  let doc
  try {
    const r = await fetch(url, { credentials: 'same-origin' })
    if (!r.ok) throw r.status
    doc = new DOMParser().parseFromString(await r.text(), 'text/html')
  } catch { location.href = url; return }
  for (const id of ['editor-panel', 'pastes']) $(id).replaceWith(doc.getElementById(id))
  document.title = doc.title
  if (push) history.pushState(null, '', url)
  detect()
  $('text').focus({ preventScroll: true })
}
document.addEventListener('click', e => {
  const a = e.target.closest('a[data-route]')
  if (!a || e.metaKey || e.ctrlKey || e.shiftKey || e.button) return
  e.preventDefault()
  if (a.pathname !== location.pathname) go(a.pathname, true)
})
window.addEventListener('popstate', () => go(location.pathname, false))

// copy a paste's full url; the button holds its path and shows a tick
document.addEventListener('click', async e => {
  const b = e.target.closest('[data-copy]')
  if (!b) return
  const url = location.origin + b.dataset.copy
  try {
    await navigator.clipboard.writeText(url)
    b.classList.add('copied')
    setTimeout(() => b.classList.remove('copied'), 1200)
  } catch { prompt('Copy this URL', url) }
})

detect()
