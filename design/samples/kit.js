// Shared by both samples: made-up data, selection, the command line, the list and the cleaning order.
const G = (n, v, sub, sel) => ({ n, v, sub, sel: !!sel, gone: 0 })
const SECTIONS = [
  { id: 'projects', name: 'Projects', cmd: 'modules', verb: 'Clean', text: 'node_modules, one for each project. They come back with one install.', items: [
    G('storefront-v1', 5.2, '14 months ago', 1), G('mobile-app', 4.1, 'This week'), G('landing-2024', 3.6, '11 months ago', 1), G('design-system', 3.1, '2 months ago'), G('hackathon', 2.7, '9 months ago', 1), G('admin-panel', 2.2, '3 months ago'), G('api-gateway', 1.8, '8 months ago', 1), G('docs-site', 1.4, '5 months ago')] },
  { id: 'caches', name: 'Caches', cmd: 'gc', verb: 'Clean', text: 'Your tools build these again when they need them.', items: [
    G('DerivedData', 4.8, 'Xcode', 1), G('Simulators', 3.9, 'Xcode'), G('Build cache', 3.4, 'Docker', 1), G('npm', 2.6, '_cacache', 1), G('Gradle', 2.2, 'caches', 1), G('cargo', 1.4, 'registry'), G('pip', 1.1, 'wheels', 1)] },
  { id: 'ai', name: 'AI models', cmd: 'models', verb: 'Remove', text: 'Models on this Mac, and when you last ran them.', items: [
    G('llama-70b-q4', 7.4, 'Not used for 5 months', 1), G('qwen-coder', 4.6, 'Today'), G('whisper-large', 2.9, '3 months ago'), G('sdxl', 1.9, '2 months ago')] },
  { id: 'files', name: 'Files', cmd: 'big', verb: 'Trash', text: 'The largest files, and exact copies.', items: [
    G('ubuntu.iso', 4.7, 'Downloads', 1), G('screen-rec.mov', 3.2, 'Desktop'), G('backup.tar.gz', 2.5, 'Documents'), G('backup copy.tar.gz', 1.5, 'Exact copy', 1)] },
  { id: 'apps', name: 'Apps', cmd: 'apps', verb: 'Uninstall', text: 'An app leaves together with its settings and data.', items: [
    G('Old IDE', 3.1, 'Not opened for a year'), G('Video editor', 2.4, '4 months ago'), G('DB client', 1.6, 'Last month'), G('Chat', 1.2, 'Open now')] },
  { id: 'startup', name: 'Startup', cmd: 'daemons', verb: 'Turn off', count: 'start', text: 'What starts by itself when you log in.', items: ['Updater', 'Cloud sync', 'VPN helper', 'Menu clock', 'Printer agent', 'Database', 'Game launcher', 'Crash reporter', 'Audio driver'].map((n, i) => G(n, 1, ['Every hour', 'At login', 'Always'][i % 3])) },
  { id: 'security', name: 'Security', cmd: 'guard', verb: 'Fix', count: 'checks', text: 'Six things worth having right.', items: [
    G('SSH key', 1, 'Others can read it', 1), ...['FileVault', 'Firewall', 'Gatekeeper', 'System integrity', 'Updates'].map(n => ({ ...G(n, 1, 'Good'), ok: true }))] },
]
for (const s of SECTIONS) for (const i of s.items) i.sec = s
const $ = q => document.querySelector(q), still = matchMedia('(prefers-reduced-motion: reduce)').matches
const sum = l => l.reduce((a, i) => a + i.v, 0), live = s => s.items.filter(i => !i.gone), gb = v => v.toFixed(1)
const total = s => s.count ? live(s).length : sum(live(s))
const K = { view: null, hover: null, busy: false, freed: 0, hooks: {}, sound: true }
K.chosen = () => (K.view ? live(K.view) : SECTIONS.filter(s => !s.count).flatMap(live)).filter(i => i.sel && !i.ok)

document.querySelector('#win').insertAdjacentHTML('beforeend', `
  <header><button class="home" aria-label="Overview"><svg viewBox="0 0 24 24" width="22"><g fill="currentColor">${[0, 72, 144, 216, 288].map(a => `<circle cx="12" cy="6.4" r="4.4" transform="rotate(${a} 12 12)"/>`).join('')}</g><circle cx="12" cy="12" r="2.6" class="eye"/></svg><b>endod</b></button><span class="path"></span>
    <nav>${['Map', 'Tweaks', 'Autopilot', 'History'].map(n => `<button class="later">${n}</button>`).join('')}</nav></header>
  <section class="over"><h1><span class="num"></span> <span class="unit">GB</span><br><span class="can">can go</span></h1><p class="say"></p><button class="act"></button></section>
  <section class="page" inert><button class="back">Back <kbd>esc</kbd></button><h2></h2><p></p><ul></ul><button class="act"></button></section>
  <footer><span class="ps">~ %</span><code></code><i class="caret"></i><span class="free"></span><button class="snd" aria-pressed="true">Sound</button></footer>
  <div class="toast" role="status"></div>`)

let typed = '', want = ''
function command() {
  const s = K.view || K.hover
  if (!s) return 'endod clean'
  const c = live(s).filter(i => i.sel && !i.ok)
  return `endod ${s.cmd}` + (K.view && c.length ? ` rm ${c.map(i => i.n.includes(' ') ? `"${i.n}"` : i.n).join(' ')}` : '')
}
setInterval(() => {
  want = command()
  if (typed === want) return
  let same = 0; while (same < typed.length && typed[same] === want[same]) same++
  typed = typed.length > same ? typed.slice(0, Math.max(same, typed.length - 4)) : want.slice(0, typed.length + 2)
  $('footer code').textContent = typed
}, 22)

let shown = 0
K.frame = () => {
  const goal = K.view ? 0 : sum(K.chosen())
  if (!K.view) shown = Math.abs(goal - shown) < 0.06 ? goal : shown + (goal - shown) * 0.12
  if (!K.view) { $('.num').textContent = gb(shown) }
  $('.free').textContent = `${gb(63.7 + K.freed)} GB free`
}
K.paint = () => {
  const list = K.chosen(), s = K.view, done = !s && !list.length && !K.busy
  $('.over .act').textContent = K.busy ? 'Cleaning' : done ? 'Start over' : `Clean ${gb(sum(list))} GB`
  $('.over .say').textContent = done ? 'That was all of it. Your tools rebuild what they need.' : `${list.length} things you haven't needed for a while.`
  $('.path').textContent = s ? `/ ${s.name.toLowerCase()}` : ''
  if (!s) return
  $('.page h2').textContent = s.name; $('.page p').textContent = s.text
  const b = $('.page .act')
  b.disabled = !list.length || K.busy
  b.textContent = !list.length ? (s.count === 'checks' ? 'All good' : 'Choose something') : `${s.verb} ${s.count ? list.length : gb(sum(list)) + ' GB'}`
  for (const li of $('.page ul').children) {
    const i = li.item
    li.classList.toggle('gone', !!i.gone); li.firstChild.setAttribute('aria-pressed', i.sel && !i.ok); li.firstChild.disabled = !!i.ok || !!i.gone
    li.querySelector('small').textContent = i.ok ? 'Good' : i.sub
  }
}
K.go = s => {
  if (K.busy) return
  K.view = s; K.hover = null; K.item = null
  document.body.classList.toggle('in', !!s)
  $('.page').inert = !s; $('.over').inert = !!s
  if (s) $('.page ul').replaceChildren(...live(s).sort((a, b) => b.v - a.v).map(i => {
    const li = document.createElement('li'); li.item = i
    li.innerHTML = `<button><i class="tick"></i><span><b></b><small></small></span>${s.count ? '' : `<em>${gb(i.v)} GB</em>`}</button>`
    li.querySelector('b').textContent = i.n
    li.onmouseenter = () => K.item = i; li.onmouseleave = () => K.item = null
    li.firstChild.onclick = () => K.toggle(i)
    return li
  }))
  K.hooks.go?.(s); K.paint()
}
K.toggle = i => { if (K.busy || i.ok || i.gone) return; i.sel = !i.sel; K.hooks.toggle?.(i); K.blip(i.sel ? 520 : 390, .05); K.paint() }
K.run = async () => {
  const list = K.chosen().sort((a, b) => a.v - b.v)
  if (!list.length) return location.reload()
  K.busy = true; K.paint()
  let n = 0
  for (const i of list) {
    if (i.sec.id === 'security') { i.ok = true; i.sel = false; K.hooks.toggle?.(i) } else { i.gone = performance.now(); K.hooks.gone?.(i); if (!i.sec.count) { K.freed += i.v; n += i.v } }
    K.paint(); await new Promise(r => setTimeout(r, still ? 60 : K.pace || 190))
  }
  await new Promise(r => setTimeout(r, still ? 0 : 500))
  K.busy = false; K.paint()
  K.toast(n ? `${gb(n)} GB is free again` : K.view.id === 'security' ? 'Only you can read the key now' : `${list.length} no longer start by themselves`)
}
let tt; K.toast = t => { $('.toast').textContent = t; $('.toast').classList.add('on'); clearTimeout(tt); tt = setTimeout(() => $('.toast').classList.remove('on'), 2600) }
let ac; K.blip = (f, vol = .06, to = f * 1.5, len = .09) => {
  if (!K.sound || !navigator.userActivation?.hasBeenActive) return
  ac ??= new AudioContext(); const o = ac.createOscillator(), g = ac.createGain(), t = ac.currentTime
  o.frequency.setValueAtTime(f, t); o.frequency.exponentialRampToValueAtTime(to, t + len); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.0001, t + len)
  o.connect(g).connect(ac.destination); o.start(); o.stop(t + len)
}
for (const b of document.querySelectorAll('.act')) b.onclick = K.run
$('.back').onclick = $('.home').onclick = () => K.go(null)
for (const b of document.querySelectorAll('.later')) b.onclick = () => K.toast(`${b.textContent} is not part of this sample`)
$('.snd').onclick = e => { K.sound = !K.sound; e.target.setAttribute('aria-pressed', K.sound) }
addEventListener('keydown', e => { if (e.key === 'Escape') K.go(null); else if (/^[1-7]$/.test(e.key) && !e.metaKey) K.go(K.order[e.key - 1]) })
// The app window has a fixed size, so the sample is scaled as one piece.
K.scale = 1
const fit = () => { K.scale = Math.min(innerWidth / 1240, innerHeight / 850); $('#win').style.transform = `translate(-50%,-50%) scale(${K.scale})`; K.hooks.fit?.() }
addEventListener('resize', fit)
K.mouse = { x: -999, y: -999 }
$('#win').addEventListener('pointermove', e => { const r = $('#win').getBoundingClientRect(); K.mouse = { x: (e.clientX - r.left) / K.scale, y: (e.clientY - r.top) / K.scale } })
$('#win').addEventListener('pointerleave', () => K.mouse = { x: -999, y: -999 })
// Section labels are real buttons, placed over the drawing.
K.labels = order => {
  K.order = order
  const box = document.createElement('div'); box.className = 'labels'
  for (const s of order) {
    const b = s.el = document.createElement('button')
    b.innerHTML = `<b>${s.name}</b><span></span>`
    b.onclick = () => K.go(s); b.onfocus = b.onmouseenter = () => { if (!K.view) K.hover = s }; b.onblur = b.onmouseleave = () => K.hover = null
    box.append(b)
  }
  $('#win').insertBefore(box, $('header'))
}
K.label = s => { const v = s.count === 'checks' ? `${s.items.filter(i => i.ok).length} of 6` : s.count ? `${total(s)} start` : `${gb(total(s))} GB`; const e = s.el.lastChild; if (e.textContent !== v) e.textContent = v }
K.start = step => {
  fit(); K.paint()
  // #caches@2 opens a page and skips ahead. #run@1 starts cleaning. Used to take pictures.
  const [id, t] = location.hash.slice(1).split('@'), s = SECTIONS.find(s => s.id === id)
  for (let i = 0; i < 180; i++) step(1 / 60)
  if (s) K.go(s)
  if (id === 'run') { const l = K.chosen().sort((a, b) => a.v - b.v); K.busy = true; l.forEach((i, k) => { for (let n = 0; n < 11; n++) step(1 / 60); if (k < 6) { i.gone = 1; K.hooks.gone?.(i); K.freed += i.v } }); K.paint() }
  for (let i = 0; i < (t || 0) * 60; i++) { step(1 / 60); K.frame() }
  let last = performance.now()
  const loop = now => { let dt = Math.min(.05, (now - last) / 1000); last = now; if (t === undefined || !navigator.webdriver) step(dt); K.frame(); K.hooks.draw(); requestAnimationFrame(loop) }
  requestAnimationFrame(loop)
}
