const $ = (q, e = document) => e.querySelector(q), $$ = (q, e = document) => [...e.querySelectorAll(q)], el = (h) => { const t = document.createElement('template'); t.innerHTML = h.trim(); return t.content.firstChild }
const still = matchMedia('(prefers-reduced-motion: reduce)').matches, gb = v => v.toFixed(1), sum = l => l.reduce((a, i) => a + i.v, 0), many = (n, w) => `${n} ${w}${n === 1 ? '' : 's'}`, wait = ms => new Promise(r => setTimeout(r, still ? 10 : ms))
const V = { page: null, item: null, hot: null, tab: 0, sort: 'Size', night: false, dry: false, busy: null, freed: 0, woven: 0, scanning: true, path: [] }
const HANG = ['security', 'startup', 'apps', 'files', 'ai', 'caches', 'projects'].map(id => P.find(p => p.id === id))
for (const s of P) for (const i of s.items) Object.assign(i, { s, tab: i.g, a: i.sel ? 1 : 0, g: 0, o: s.mode === 'log' ? 0 : s.mode === 'check' ? +i.ok : +i.on, h: 0, al: 1, vis: 1, grow: 1, flip: 1 })
const bytes = s => s.mode === 'pick', sized = i => bytes(i.s) && !i.sw, live = s => s.items.filter(i => !i.gone)
const shown = s => { if (s.id === 'map') return here(); let l = live(s); const t = s.tabs?.[V.tab]; if (t && t !== 'All') l = l.filter(i => s.id === 'projects' ? i.age >= parseInt(t) : i.tab === t); return V.sort === 'Name' ? [...l].sort((a, b) => a.n.localeCompare(b.n)) : V.sort === 'Oldest' ? [...l].sort((a, b) => (b.age || 0) - (a.age || 0)) : bytes(s) ? [...l].sort((a, b) => b.v - a.v) : l }
const chosen = () => V.page ? (V.page.id === 'map' ? here().filter(i => i.sel) : live(V.page).filter(i => i.sel && !i.ok && !i.sw)) : HANG.filter(bytes).flatMap(live).filter(i => i.sel && !i.sw)
const D = () => dress(V.page?.dress || 'white', V.night)

// ---- The map keeps its own little tree
const node = ([n, v, kids]) => ({ n, v, kids: Array.isArray(kids) ? kids.map(node) : null, lock: kids === 0, sub: Array.isArray(kids) ? many(kids.length, 'item') : kids === 0 ? 'Used by macOS or an app' : 'File or folder', s: P[3], a: 0, g: 0, o: 1, h: 0, al: 1, vis: 1, grow: 1, flip: 1, d: 'It goes to the Trash, so you can put it back.', c: `mv ~/${n} ~/.Trash` })
const root = node(DISK); V.path = [root]
const here = () => V.path.at(-1).kids.filter(i => !i.gone).sort((a, b) => b.v - a.v)

// ---- Colors and the woven hem of every dress
function hem(id, night, tall) {
  const D = dress(id, night), c = document.createElement('canvas'), g = c.getContext('2d'), s = 4, N = id === 'white' ? 60 : 24; c.width = N * s; c.height = 10 * s
  g.fillStyle = id === 'green' ? '#15110f' : id === 'sand' ? D.panel : '#fff'; g.fillRect(0, 0, c.width, c.height); const dot = (x, y, k) => { g.fillStyle = k; g.fillRect(x * s + .3, y * s + .3, s - .6, s - .6) }
  for (let x = 0; x < N; x++) for (let y = 0; y < 10; y++) {
    if (id === 'white') { const b = x / 12 | 0, e = x % 12; if (e < 2) { if ((y + e) % 2) dot(x, y, '#16121f') } else dot(x, y, [D.stay[0], D.stay[1], D.stay[0], D.go, D.stay[1]][b]) }
    else if (id === 'green') { if (y === 0 || y === 9) { if (x % 2) dot(x, y, '#d5dad2') } else { const a = Math.abs(x % 8 - 4) + Math.abs(y - 4.5); if (a < 4.6) dot(x, y, a < 1.6 ? '#d7372b' : a < 3 ? '#15110f' : x % 16 < 8 ? '#e6b34d' : '#ff8a3c') } }
    else { const a = Math.abs(x % 12 - 6); if (y < 1) dot(x, y, D.pin); else if (y - 1 <= 7 - a * 1.4) dot(x, y, a + y < 4 ? D.stay[3] : x % 24 < 12 ? D.stay[0] : D.go); else if (a === 6 && y < 5) dot(x, y, D.pin) }
  }
  if (tall) { const r = document.createElement('canvas'); r.width = c.height; r.height = c.width; const q = r.getContext('2d'); q.translate(r.width, 0); q.rotate(Math.PI / 2); q.drawImage(c, 0, 0); return `url(${r.toDataURL()})` } return `url(${c.toDataURL()})`
}
function wear() { const d = D(), id = V.page?.dress || 'white', st = document.documentElement.style; for (const k of ['bg', 'ink', 'dim', 'go', 'ongo', 'out', 'pin']) st.setProperty('--' + k, d[k]); st.setProperty('--stay', id === 'green' ? '#a5471a' : id === 'sand' ? '#0a6b3e' : d.stay[0]); st.setProperty('--line', d.ink + '33'); st.setProperty('--soft', d.ink + '1c'); for (const h of $$('.hem')) h.style.backgroundImage = hem(id, V.night); D0 = dress('white', V.night) }
function cloths() { for (const s of HANG) { const m = s.m; for (const i of s.items) { i.gonePast = false } makeCloth(s, DRESS[s.dress]); s.m = m; s.go = DRESS[s.dress].go } }

// ---- Screens
const nav = $('nav'); for (const s of P) { const b = s.tabEl = el(`<button>${s.name}</button>`); b.onclick = () => go(s); nav.append(b) }
for (const s of HANG) { const b = s.tag = el(`<button><b>${s.name === 'AI' ? 'AI models' : s.name}</b><span></span></button>`); b.onclick = () => go(s); b.onmouseenter = b.onfocus = () => V.over = s; b.onmouseleave = b.onblur = () => V.over = null; $('.tags').append(b) }
let moving = false
async function go(s, item) {
  if (V.busy || moving) return
  const from = V.page?.dress || 'white', to = s?.dress || 'white'
  if (from !== to && !still) { moving = true; const w = $('#wipe'), d = dress(to, V.night); $('b', w).style.background = d.bg; $('i', w).style.backgroundImage = hem(to, V.night, true); await w.animate([{ transform: 'translateX(102%)' }, { transform: 'translateX(-34px)' }], { duration: 380, easing: 'cubic-bezier(.6,0,.3,1)', fill: 'forwards' }).finished; set(s, item); await w.animate([{ transform: 'translateX(-34px)', opacity: 1 }, { transform: 'translateX(-34px)', opacity: 0 }], { duration: 160, fill: 'forwards' }).finished; w.getAnimations().forEach(a => a.cancel()); moving = false } else set(s, item)
}
function set(s, item) {
  const old = V.page; V.page = s; V.item = item || null; V.hot = null; V.over = null; if (old !== s) { V.tab = item && s.tabs?.includes(item.tab) ? s.tabs.indexOf(item.tab) : 0; V.sort = 'Size'; V.at = T; if (s) for (const i of s.id === 'map' ? here() : s.items) i.grow = 0; if (!s) V.path = [root]; mapIn = null }
  document.body.classList.toggle('in', !!s); wear(); paint()
}
const tick = (i) => `<button class="pick" role="checkbox" aria-checked="${i.sel}" aria-label="Choose ${i.n}"><i class="tick"></i></button>`
function row(i) {
  const s = i.s, pick = (bytes(s) && !i.sw) || (s.id === 'map' && !i.kids && !i.lock)
  const li = el(`<li>${pick ? tick(i) : ''}<button class="open"><b></b><small></small>${sized(i) || s.id === 'map' || s.mode === 'log' ? `<em>${gb(i.v)} GB</em>` : ''}</button>${i.sw ? `<button class="sw" role="switch" aria-checked="${i.on}" aria-label="${i.n}"></button>` : s.mode === 'log' && !i.fixed && !i.back ? '<button class="put">Put back</button>' : s.mode === 'check' && !i.ok ? '<button class="put">Fix</button>' : ''}</li>`)
  $('b', li).textContent = i.n; $('small', li).textContent = i.back ? 'Put back' : i.sub; li.i = i
  li.onmouseenter = () => V.hot = i; li.onmouseleave = () => V.hot = null
  $('.open', li).onclick = () => i.kids ? dive(i) : (V.item = i, paint())
  if (pick) $('.pick', li).onclick = () => choose(i)
  const sw = $('.sw', li); if (sw) sw.onclick = () => flip(i)
  const put = $('.put', li); if (put) put.onclick = () => s.mode === 'log' ? putBack(i) : fix(i)
  return li
}
function paint() {
  $('.over').inert = !!V.page; $('.page').inert = !V.page; for (const s of P) s.tabEl.className = s === V.page ? 'on' : ''
  $('.home').setAttribute('aria-current', !V.page)
  const l = chosen(), total = sum(l)
  if (!V.page) { const o = $('.over'), done = !l.length && !V.busy
    o.innerHTML = V.scanning ? `<h1>Reading\nyour disk</h1><p>Endod only reads. Nothing changes.</p>` : done ? `<h1>All\nclean</h1><p>${gb(V.freed)} GB is free again. Your tools rebuild what they need.</p><div class="row"><button class="act again">Scan again</button></div>` : `<h1><span class="num">${gb(V.num ?? total)}</span> GB\ncan go</h1><p>${V.busy ? '&nbsp;' : `${many(l.length, 'thing')} you haven't needed for a while.`}</p><div class="foot"></div>`
    if ($('.foot', o)) foot($('.foot', o), l, total); if ($('.again', o)) $('.again', o).onclick = scan; return }
  const p = $('.page'), s = V.page, i = V.item; p.replaceChildren()
  if (i) return detail(p, i)
  if (s.id === 'map' && V.path.length > 1) { const b = el(`<button class="back">${V.path.slice(0, -1).map(x => x.n).join(' / ')} <kbd>esc</kbd></button>`); b.onclick = up; p.append(b) }
  p.append(el(`<h2>${s.id === 'map' && V.path.length > 1 ? V.path.at(-1).n : s.name}</h2>`), el(`<p>${s.id === 'map' && V.path.length > 1 ? `${V.path.at(-1).v} GB in ${many(here().length, 'place')}.` : s.text}</p>`))
  if (s.tabs) { const t = el('<div class="tabs"></div>'); s.tabs.forEach((n, k) => { const b = el(`<button class="${k === V.tab ? 'on' : ''}">${n}</button>`); b.onclick = () => { V.tab = k; paint() }; t.append(b) }); if (bytes(s)) { const o = s.id === 'projects' ? ['Size', 'Oldest', 'Name'] : ['Size', 'Name'], b = el(`<button class="sort">By ${V.sort.toLowerCase()}</button>`); b.onclick = () => { V.sort = o[(o.indexOf(V.sort) + 1) % o.length]; paint() }; t.append(b) } p.append(t) }
  const ul = el('<ul></ul>'); ul.append(...shown(s).map(row)); p.append(ul)
  const f = el('<div class="foot"></div>'); p.append(f); foot(f, l, total)
}
function foot(f, l, total) {
  const s = V.page
  if (V.busy) { const b = V.busy; f.innerHTML = `<div class="prog">${b.list.map((_, k) => `<i class="${k < b.at ? 'd' : k === b.at ? 'n' : ''}"></i>`).join('')}</div><div class="row" style="width:440px;height:36px"><b>${b.list[b.at]?.n || 'Done'}</b><span style="color:var(--dim)">${Math.min(b.at + 1, b.list.length)} of ${b.list.length}</span><button class="stop" style="margin-left:auto;font-weight:600">${b.stop ? 'Stopping' : 'Stop after this'}</button></div>`; $('.stop', f).onclick = () => { b.stop = true; paint() }; return }
  if (s && !bytes(s) && s.id !== 'map') { f.innerHTML = `<p>${s.mode === 'check' ? (s.items.every(i => i.ok) ? 'All six are right.' : '5 of 6 are right.') : s.mode === 'log' ? 'Anything in the Trash can go back until you empty it.' : `${s.items.filter(i => i.on).length} of ${s.items.length} are on.`}</p>`; return }
  if (s?.id === 'ai' && s.tabs[V.tab] === 'Features') { f.innerHTML = `<p>A model can go once every feature that uses it is off.</p>`; return }
  f.className = 'foot row'; const b = el(`<button class="act" ${l.length ? '' : 'disabled'}>${l.length ? `${V.dry ? 'Preview' : s?.id === 'map' ? 'Move to Trash' : s?.verb || 'Clean'} ${s?.id === 'apps' ? many(l.length, 'app') : gb(total) + ' GB'}` : 'Choose something'}</button>`); b.onclick = () => review(l); f.append(b)
  if (s && l.length > 1) { const c = el(`<button class="act alt">Clear ${l.length}</button>`); c.onclick = () => { l.forEach(i => choose(i, false)); paint() }; f.append(c) }
}
function detail(p, i) {
  const s = i.s, b = el(`<button class="back">${s.name} <kbd>esc</kbd></button>`); b.onclick = () => { V.item = null; paint() }
  const now = i.p ? i.p.filter(x => x.on).reduce((a, x) => a + x.v, 0) : i.v
  const facts = i.sw ? [['Now', i.on ? 'On' : 'Off'], [s.id === 'startup' ? 'Runs' : 'Group', s.id === 'startup' ? i.sub : i.tab || 'Endod'], ['Undo', 'Any time']] : s.mode === 'check' ? [['Now', i.ok ? 'Good' : 'Needs a fix'], ['Password', 'Not needed']] : s.mode === 'log' ? [['When', i.sub], ['Undo', i.fixed ? 'Not needed' : i.back ? 'Already back' : 'Until you empty the Trash']] : i.lock ? [['Can it go?', 'No, something uses it']] : [['Goes to', s.to || 'Trash'], ['Undo', s.undo || 'Until you empty the Trash'], [s.id === 'projects' ? 'Last change' : s.id === 'apps' || s.id === 'ai' ? 'Last used' : 'Where', i.sub]]
  p.append(b, el(`<h3></h3>`)); $('h3', p).textContent = i.n
  if (!i.sw && s.mode !== 'check') p.append(el(`<div class="big">${gb(now)} GB</div>`))
  p.append(el(`<p></p>`)); p.lastChild.textContent = i.lock ? 'An app or macOS needs this. Endod shows it, but never removes it.' : i.d || 'You can download it again.'
  if (i.p) { const q = el('<div class="parts"></div>'); i.p.forEach(x => { const r = el(`<button role="checkbox" aria-checked="${x.on}"><i class="tick"></i><span>${x.t}</span><span>${x.v < .1 ? Math.round(x.v * 1000) + ' MB' : gb(x.v) + ' GB'}</span></button>`); r.onclick = () => { x.on = !x.on; paint() }; r.onmouseenter = () => x.h = .5; r.onmouseleave = () => x.h = 0; q.append(r) }); p.append(q) } else p.append(el(`<dl>${facts.map(([a, b]) => `<div><dt>${a}</dt><dd>${b}</dd></div>`).join('')}</dl>`))
  if (i.c && !i.lock) { const c = el('<pre></pre>'); c.textContent = i.c; p.append(c) }
  const r = el('<div class="row"></div>'), add = (t, f, alt) => { const b = el(`<button class="act ${alt ? 'alt' : ''}"></button>`); b.textContent = t; b.onclick = f; r.append(b) }
  if (i.sw) add(i.on ? 'Turn off' : 'Turn on', () => flip(i)); else if (s.mode === 'check') { if (!i.ok) add('Fix', () => fix(i)) } else if (s.mode === 'log') { if (!i.fixed && !i.back) add('Put back', () => putBack(i)) } else if (s.id === 'apps') { add(i.tab === 'Installed' ? 'Uninstall' : 'Move to Trash', () => review([i])); if (i.tab === 'Installed') add('Reset', () => toast(`${i.n} starts fresh, and stays installed`), 1) } else if (!i.lock) add(i.sel ? 'Keep it' : 'Choose it', () => choose(i), i.sel)
  if (bytes(s) && !i.sw && s.id !== 'ai') add('Show in Finder', () => toast('Opens Finder in the real app'), 1); p.append(r)
}

// ---- Actions
function restitch(i) { const s = i.s; if (HANG.includes(s) && i.rows && !i.gone) { i.st = 0 } }
function choose(i, v = !i.sel) { if (i.lock || V.busy) return; i.sel = v; restitch(i); paint() }
function flip(i) { i.on = !i.on; i.flip = 0; restitch(i); paint(); toast(i.on ? `${i.n} is on` : `${i.n} is off`) }
function fix(i) { i.ok = true; i.sel = false; i.sub = 'Only you can read them'; restitch(i); paint(); toast('Only you can read your keys now') }
async function putBack(i) { i.back = true; V.freed = Math.max(0, V.freed - i.v); paint(); toast(`${i.n} is back where it was`) }
function dive(i) { if (i.box) mapIn = { from: i.box, t: 0, old: here(), sq: V.sq }; V.path.push(i); V.hot = null; paint() }
function up() { const i = V.path.pop(); mapIn = { to: i, t: 0, old: i.kids.filter(k => !k.gone), sq: V.sq }; V.hot = null; paint() }
let mapIn = null, tt
function toast(t) { const e = $('.toast'); e.textContent = t; e.classList.add('show'); clearTimeout(tt); tt = setTimeout(() => e.classList.remove('show'), 2400) }
const sheet = $('#sheet')
function open(html) { sheet.innerHTML = `<div class="hem" style="background-image:${$('footer .hem').style.backgroundImage.replace(/"/g, "'")}"></div><div class="in2">${html}</div>`; if (!sheet.open) sheet.showModal(); for (const b of $$('[data-no]', sheet)) b.onclick = () => sheet.close() }
function review(l) {
  const apps = l.some(i => i.s.id === 'apps'), v = gb(sum(l)), trash = l.filter(i => (i.s.to || 'Trash') === 'Trash').length
  open(`<h3>${V.dry ? `Preview ${v} GB` : apps ? (l.length === 1 ? `Uninstall ${l[0].n}?` : `Uninstall ${l.length} apps?`) : `Clean ${v} GB?`}</h3><p>${V.dry ? 'Dry run is on. Endod checks every item and changes nothing.' : trash === l.length ? 'Everything goes to the Trash. You can put it back from History.' : trash ? `${many(trash, 'item')} go to the Trash. The rest rebuilds by itself.` : 'Nothing here needs undoing. It rebuilds or downloads again.'}</p><ul>${l.map(i => `<li><button class="open" tabindex="-1"><b>${i.n}</b><small>${i.s.name}</small><em>${gb(i.v)} GB</em></button></li>`).join('')}</ul><div class="row"><button class="act yes">${V.dry ? 'Run preview' : apps ? 'Uninstall' : 'Clean'}</button><button class="act alt" data-no>Keep everything</button></div>`)
  $('.yes', sheet).onclick = async () => { if (apps && !V.dry) { open(`<svg class="finger" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"><path d="M5 9a8 8 0 0 1 14 0"/><path d="M4 14c0-6 3-8 8-8s8 3 8 9"/><path d="M7 18c1-2 .6-4 1-6 .6-4 7.5-4 8 0 .3 3 0 5-.6 7"/><path d="M10.500 20c1.500-2.500 1.500-5 1.500-8"/><path d="M13.500 21c1-2 1.500-5 1.300-8"/></svg><h3>Touch ID first</h3><p>macOS asks for your finger or password before an app goes. Cancel, and nothing changes.</p><button class="act alt" data-no>Cancel</button>`); await wait(1700); if (!sheet.open) return } sheet.close(); run(l) }
}
async function run(l) {
  const dry = V.dry; l = [...l].sort((a, b) => a.v - b.v); const b = V.busy = { list: l, at: 0, stop: false }; V.item = null; V.num = V.page ? null : sum(chosen()); let n = 0, v = 0
  for (const i of l) { if (b.stop) break; paint(); if (dry) { i.tug = 1; await wait(260) } else { i.gone = true; i.sel = false; while (i.g < 1) { await wait(30); if (still) i.g = 1 } V.freed += i.v; V.ballTo = V.freed; if (i.s !== P[3] && (i.s.to === 'Trash')) P.at(-1).items.unshift(Object.assign(I(i.n, i.v, 'Just now', { d: 'Back where it was.' }), { s: P.at(-1), a: 0, g: 0, o: 0, h: 0, al: 1, vis: 1, grow: 1, flip: 1 })), P.at(-1).items.length = Math.min(7, P.at(-1).items.length) } n++; v += i.v; b.at++ }
  await wait(350); V.busy = null; V.num = null; paint()
  open(`<h3>${dry ? `${gb(v)} GB would go` : `${gb(v)} GB is free again`}</h3><p>${dry ? 'Nothing changed. Turn off dry run when you want to do it.' : `${many(n, 'item')} ${n === 1 ? 'is' : 'are'} gone.${b.stop ? ' You stopped the rest.' : ''} You have ${gb(63.7 + V.freed)} GB free now.`}</p><div class="row"><button class="act" data-no>Done</button>${dry ? '' : '<button class="act alt hist">Open History</button>'}</div>`); const h = $('.hist', sheet); if (h) h.onclick = () => { sheet.close(); go(P.at(-1)) }
}
async function scan() { for (const s of P) for (const i of s.items) if (s.mode === 'pick') { i.gone = false; i.g = 0; if (i.s0) i.sel = true; i.a = +i.sel } V.freed = 0; V.ball = V.ballTo = 0; cloths(); V.woven = 0; V.scanning = true; paint() }
for (const s of P) for (const i of s.items) i.s0 = i.sel
const find = $('#find'); function search() { $('input', find).value = ''; list(); find.showModal() }
function list() { const q = $('input', find).value.toLowerCase(), all = [...P.map(s => ({ n: s.name, w: s.text, f: () => go(s) })), ...P.flatMap(s => live(s).map(i => ({ n: i.n, w: s.name, f: () => go(s, i) })))].filter(x => !q || x.n.toLowerCase().includes(q)).slice(0, 24); $('ul', find).replaceChildren(...(all.length ? all.map(x => { const li = el('<li><button class="open"><b></b><small></small></button></li>'); $('b', li).textContent = x.n; $('small', li).textContent = x.w; li.firstChild.onclick = () => { find.close(); x.f() }; return li }) : [el('<p style="padding-top:16px">Nothing has that name. Try part of a folder or app.</p>')])) }
$('input', find).oninput = list; $('input', find).onkeydown = e => { if (e.key === 'Enter') $('ul button', find)?.click() }
for (const d of [sheet, find]) d.onclick = e => { if (e.target === d) d.close() }
$('#sb').onclick = search; $('.home').onclick = () => go(null); $('#nb').onclick = () => { V.night = !V.night; cloths(); wear(); paint() }
$('.dry').onclick = () => { V.dry = !V.dry; $('.dry').setAttribute('aria-checked', V.dry); paint() }
addEventListener('keydown', e => { if ((e.metaKey || e.ctrlKey) && e.key === 'k') { e.preventDefault(); if (!find.open) search() } else if (sheet.open || find.open) return; else if (e.key === 'Escape') { if (V.item) { V.item = null; paint() } else if (V.page?.id === 'map' && V.path.length > 1) up(); else go(null) } else if (V.item && /^Arrow(Up|Down)$/.test(e.key)) { const l = shown(V.page), k = l.indexOf(V.item) + (e.key === 'ArrowDown' ? 1 : -1); if (l[k]) { V.item = l[k]; paint() } } })

let typed = ''; setInterval(() => { const s = V.page || V.over, c = chosen(), q = n => n.includes(' ') ? `"${n}"` : n, want = !s ? (V.scanning ? 'endod scan' : 'endod clean') : s.id === 'map' ? `endod map ~${V.path.slice(1).map(p => '/' + p.n).join('')}` : `endod ${s.cmd}` + (V.item ? ` show ${q(V.item.n)}` : V.page && c.length && bytes(s) ? ` rm ${c.map(i => q(i.n)).join(' ')}` : ''); if (typed !== want) { let k = 0; while (k < typed.length && typed[k] === want[k]) k++; typed = typed.length > k ? typed.slice(0, Math.max(k, typed.length - 5)) : want.slice(0, typed.length + 2); $('code').textContent = typed } $('.free').textContent = `${gb(63.7 + V.freed)} GB free` }, 22)

// ---- The picture
const cv = $('#art'), g = cv.getContext('2d'); let K = 1, R = 1, T = 0, mouse = { x: -99, y: -99 }, drag = 0
const fit = () => { K = Math.min(innerWidth / 1230, innerHeight / 790); $('#win').style.transform = `translate(-50%,-50%) scale(${K})`; for (const d of [sheet, find]) d.style.zoom = K; R = Math.min(2, devicePixelRatio * K); cv.width = 1200 * R; cv.height = 760 * R }; addEventListener('resize', fit)
$('#win').addEventListener('pointermove', e => { const r = $('#win').getBoundingClientRect(), x = (e.clientX - r.left) / K; drag = x - mouse.x; mouse = { x, y: (e.clientY - r.top) / K } })
const hit = () => { const l = V.page ? shown(V.page) : []; return l.find(i => i.hitR && i.px !== undefined && Math.hypot(i.hx - mouse.x, i.hy - mouse.y) < i.hitR) || l.find(i => i.box && !i.hitR && mouse.x > i.box[0] && mouse.x < i.box[0] + i.box[2] && mouse.y > i.box[1] && mouse.y < i.box[1] + i.box[3]) }
cv.onpointermove = () => { if (V.page) { V.hot = hit() || null; cv.style.cursor = V.hot ? 'pointer' : '' } else { V.over = HANG.find(s => mouse.x > s.x && mouse.x < s.x + 138 && mouse.y < 74 + s.len) || null; cv.style.cursor = V.over ? 'pointer' : '' } }
cv.onpointerleave = () => { V.hot = null; V.over = null }
cv.onclick = () => { if (!V.page) return V.over && go(V.over); const i = hit(); if (!i) return; if (i.kids) dive(i); else if (i.sw) flip(i); else if (sized(i) || (i.s.id === 'map' && !i.lock)) choose(i); else { V.item = i; paint() } }
HANG.forEach((s, k) => s.x = 40 + k * 163.7)
function step(dt) {
  T += dt; const page = V.page, vis = page ? new Set(shown(page)) : null, e = still ? 1 : 1 - Math.pow(.87, dt * 60)
  if (V.scanning) { V.woven = still ? 1 : Math.min(1, V.woven + dt / 2.4); if (V.woven >= 1) { V.scanning = false; V.num = 0; paint() } }
  const items = page?.id === 'map' ? here() : page ? page.items : HANG.flatMap(s => s.items)
  items.forEach((i, n) => {
    const to = { a: i.sel && !i.ok ? 1 : 0, o: i.s.mode === 'log' ? +!!i.back : i.s.mode === 'check' ? +i.ok : +i.on, h: i === V.hot || i === V.item ? 1 : 0, vis: !page || vis.has(i) || i.gone ? 1 : 0 }
    for (const k in to) i[k] += (to[k] - i[k]) * e * (k === 'o' ? .6 : 1); i.al += (Math.max(.22, i.vis) * (V.item && V.item !== i ? .25 : 1) - i.al) * e
    if (page && T - V.at > n * .05) i.grow += (1 - i.grow) * e * .7; i.flip = Math.min(1, i.flip + dt * 1.9)
    if (i.gone && i.g < 1) i.g = Math.min(1, i.g + dt / (.5 + Math.min(.9, i.v * .12)))
    if (i.tug > 0) { i.tug = Math.max(0, i.tug - dt * 2); i.g = Math.sin(i.tug * Math.PI) * .3; if (!i.tug) i.g = 0 }
    if (i.st !== undefined && i.st < 1) { const a = i.st * COLS; i.st = Math.min(1, i.st + dt * 2.6); sew(i.s, DRESS[i.s.dress], i, a - 1, i.st * COLS + 1) }
  })
  if (!page) HANG.forEach((s, k) => { const x = mouse.x - s.x, d = (mouse.y - 74) / (s.len || 300); if (x > 0 && x < 138 && d > 0 && d < 1.05 && s.m && drag) { const f = cl(drag, -16, 16); s.m.va += f * .05 * d; s.m.vb += f * .03 * (1 - d) } })
  drag *= .7; V.ball = mix(V.ball || 0, V.ballTo || 0, .06)
  if (!page && !V.scanning) { const goal = sum(chosen()); V.num = Math.abs(goal - (V.num ?? goal)) < .06 ? goal : mix(V.num ?? goal, goal, .12); const n = $('.num'); if (n) n.textContent = gb(V.num) }
  if (mapIn) { mapIn.t += dt * 2.4; if (mapIn.t >= 1 || still) mapIn = null }
  cv.dt = dt
}
function ball(x, y, th, c) {
  const b = V.ball || 0, r = b > .05 || th ? 13 + Math.sqrt(b) * 5.6 : 0
  if (th) { g.strokeStyle = th.c; g.lineWidth = 2.4; g.beginPath(); g.moveTo(th.x, th.y); g.bezierCurveTo(th.x + 46, th.y + 30, (th.x + x) / 2, Math.max(th.y, y) - 30 + Math.sin(T * 9) * 14, x, y - r); g.stroke() }
  if (!r) return; g.fillStyle = 'rgba(20,10,30,.18)'; g.beginPath(); g.ellipse(x + 7, y + r * .95, r, r * .2, 0, 0, 7); g.fill(); g.save(); g.translate(x, y); g.rotate(th ? T * 7 : b * .3); g.fillStyle = c; g.beginPath(); g.arc(0, 0, r, 0, 7); g.fill(); g.clip(); g.lineWidth = 1.6
  for (let k = 0; k < 4; k++) { g.rotate(.85); g.strokeStyle = k % 2 ? 'rgba(255,255,255,.45)' : 'rgba(60,0,10,.5)'; for (let a = -r; a < r; a += 6) { g.beginPath(); g.ellipse(a, 0, r * .32, r * 1.1, 0, -1.2, 1.2); g.stroke() } } g.restore()
  if (b > .1) { g.fillStyle = D().ink; g.font = '600 13px -apple-system,system-ui'; g.textAlign = 'center'; g.fillText(`${gb(b)} GB`, x, y + r + 20) }
}
function draw() {
  const d = D(), page = V.page; g.setTransform(R, 0, 0, R, 0, 0); g.clearRect(0, 0, 1200, 760); g.lineJoin = 'round'
  const rod = () => { g.fillStyle = d.pin; g.beginPath(); g.roundRect(24, 69, 1152, 8, 4); g.fill() }
  if (!page) { let th = null; HANG.forEach((s, k) => { const x = hang(g, s, s.x, 138, 6, T, { k, still, woven: V.woven }); if (x) th = { ...x, c: DRESS[s.dress].go }; const u = s.m, dx = u.a * .02; s.tag.style.transform = `translate(${s.x + dx}px,74px)`; s.tag.style.color = s.dress === 'green' ? '#fdf6e0' : s.dress === 'sand' && V.night ? '#1f130f' : '#16121f'; s.tag.lastChild.textContent = s.mode === 'check' ? `${s.items.filter(i => i.ok).length} of 6` : s.mode === 'switch' ? `${s.items.filter(i => i.on).length} start` : `${gb(sum(live(s).filter(i => !i.sw)))} GB`; if (V.over === s) { g.fillStyle = d.go; g.fillRect(s.x, 62, 138, 5) } }); rod(); ball(566, 600, th, d.go) }
  else if (page.id === 'caches') { const vis = page.rows.reduce((a, r) => a + (r.i && (r.i.vis < .5 || r.i.g >= 1) ? 0 : 1), 0); page.c = mix(page.c || 6, Math.min(11, 530 / vis), still ? 1 : .08); const th = hang(g, page, X, W, page.c, T, { still, dy: -640 * (1 - cl((T - V.at) * 1.6)) ** 3 }); g.fillStyle = d.pin; g.beginPath(); g.roundRect(X - 16, 69, W + 32, 8, 4); g.fill(); if (th || V.ball > .05) ball(512, 600, th && { ...th, c: d.go }, d.go) }
  else if (page.id === 'map') {
    const l = here(), sq = squares(l, X, Y, W, H), one = (p, n, f) => { if (f) g.save(), g.globalAlpha = 1, f(); patch(g, d, p, p.e, n, T); if (f) g.restore() }
    if (mapIn) { const k = 1 - (1 - mapIn.t) ** 3, into = mapIn.from, box = into || squares(l, X, Y, W, H).find(p => p.e === mapIn.to), b = into ? box : [box.x, box.y, box.w, box.h], z = into ? k : 1 - k, sx = mix(b[2] / W, 1, z), sy = mix(b[3] / H, 1, z), outer = into ? mapIn.sq : sq, inner = into ? sq : mapIn.sq
      g.save(); g.beginPath(); g.rect(X, Y, W, H); g.clip(); const zx = mix(1, W / b[2], z), zy = mix(1, H / b[3], z); g.save(); g.translate(mix(0, X - b[0] * W / b[2], z), mix(0, Y - b[1] * H / b[3], z)); g.scale(zx, zy); outer.forEach((p, n) => one(p, n)); g.restore(); g.save(); g.translate(mix(b[0], X, z), mix(b[1], Y, z)); g.scale(sx, sy); g.translate(-X, -Y); inner.forEach((p, n) => { const al = p.e.al; p.e.al = cl(z * 1.6); one(p, n); p.e.al = al }); g.restore(); g.restore() }
    else sq.forEach((p, n) => { const e = p.e.grow * (1 - p.e.g); if (e > .98) one(p, n); else { g.save(); g.translate(p.x + p.w / 2, p.y + p.h / 2); g.scale(Math.max(.01, e), Math.max(.01, e)); g.translate(-p.x - p.w / 2, -p.y - p.h / 2); one(p, n); g.restore() } }); V.sq = sq }
  else { const l = page.mode === 'pick' ? (page.id === 'apps' ? page.items.filter(i => i.vis > .03 || i.gone) : page.items) : page.items; SCENES[page.id](g, d, still ? 0 : T, l, page, cv.dt || 0) }
  const i = V.hot, tip = $('.tip'); if (page && i && i.px !== undefined && i.py > 0 && !i.gone && page.id !== 'map') { tip.textContent = i.n + (sized(i) || page.mode === 'log' ? `  ${gb(i.v)} GB` : i.sw ? (i.on ? '  on' : '  off') : ''); const w = tip.offsetWidth; tip.style.transform = `translate(${cl(i.px - w / 2, X - 10, 1190 - w)}px,${i.py - 16}px)`; tip.style.opacity = 1 } else tip.style.opacity = 0
  for (const li of $$('.page li')) li.classList.toggle('hot', li.i === V.hot)
}
fit(); cloths(); wear(); paint()
// #page, #page/2 (an item), and these for pictures: ?t=2 skips ahead, &night, &go cleans, &tab=1, &ask opens the review.
const q = new URLSearchParams(location.search), [pid, nth] = location.hash.slice(1).split('/'), skip = +q.get('t') || 0
if (skip) document.body.classList.add('shot')
if (q.has('night')) { V.night = true; cloths(); wear() }
if (pid || skip) { for (let n = 0; n < 170; n++) step(1 / 60) } if (pid && P.some(p => p.id === pid)) { set(P.find(p => p.id === pid)); V.tab = +q.get('tab') || 0; if (nth) V.item = shown(V.page)[+nth]; paint() }
if (q.has('go')) { V.busy = { list: chosen(), at: 0 }; chosen().forEach((i, k) => { if (k < (+q.get('go') || 2)) i.gone = true }); V.ballTo = 9.4 } if (q.has('ask')) review(chosen())
for (let n = 0; n < skip * 60; n++) { step(1 / 60); if (n % 4 === 0) draw() }
let last = performance.now(); const loop = now => { const dt = Math.min(.05, (now - last) / 1000); last = now; if (!skip) step(dt); draw(); requestAnimationFrame(loop) }; requestAnimationFrame(loop)
