// Endod design: every page, woven, with a game feel. Made-up data from data.js.
const $ = (q, e = document) => e.querySelector(q), $$ = (q, e = document) => [...e.querySelectorAll(q)], el = h => { const t = document.createElement('template'); t.innerHTML = h.trim(); return t.content.firstChild }
const still = matchMedia('(prefers-reduced-motion: reduce)').matches, gb = v => v.toFixed(1), sum = l => l.reduce((a, i) => a + i.v, 0), many = (n, w) => `${n} ${w}${n === 1 ? '' : 's'}`, wait = ms => new Promise(r => setTimeout(r, still ? 10 : ms)), frame = () => new Promise(r => requestAnimationFrame(r))
const V = { page: null, item: null, hot: null, over: null, tab: 0, sort: 'Size', dry: false, sound: true, busy: null, freed: 0, woven: 0, scanning: true, path: [], moving: false, cheer: 0 }
const HANG = ['security', 'startup', 'apps', 'files', 'ai', 'caches', 'projects'].map(id => P.find(p => p.id === id))
for (const s of P) for (const i of s.items) Object.assign(i, { s, tab: i.g, a: i.sel ? 1 : 0, g: 0, o: s.mode === 'log' ? 0 : s.mode === 'check' ? +i.ok : +i.on, h: 0, al: 1, vis: 1, grow: 1, flip: 1 })
const bytes = s => s.mode === 'pick', sized = i => bytes(i.s) && !i.sw, live = s => s.items.filter(i => !i.gone)
const shown = s => { if (s.id === 'map') return here(); let l = live(s); const t = s.tabs?.[V.tab]; if (t && t !== 'All') l = l.filter(i => s.id === 'projects' ? i.age >= parseInt(t) : i.tab === t); return V.sort === 'Name' ? [...l].sort((a, b) => a.n.localeCompare(b.n)) : V.sort === 'Oldest' ? [...l].sort((a, b) => (b.age || 0) - (a.age || 0)) : bytes(s) ? [...l].sort((a, b) => b.v - a.v) : l }
const chosen = () => V.page ? (V.page.id === 'map' ? here().filter(i => i.sel) : live(V.page).filter(i => i.sel && !i.ok && !i.sw)) : HANG.filter(bytes).flatMap(live).filter(i => i.sel && !i.sw)
const D = () => dress(V.page?.dress || 'paper')
const QUIP = { overview: 'Seven cloths. The tomato parts can go.', caches: 'Your tools will happily build these again.', projects: 'node_modules weighs more than your code. Again.', files: 'Big files love to hide in Downloads.', map: 'Bigger patch, more space. Click one to go inside.', apps: 'An app leaves with all its stuff. No crumbs.', ai: 'Models are big. Some are very big.', startup: 'Fewer things starting means a faster login.', security: 'Six checks. Endod only looks until you press fix.', tweaks: 'Hidden settings. Every one can be undone.', autopilot: 'Small jobs that run while you do other things.', history: 'Changed your mind? Most things can go back.' }

// ---- The map keeps its own little tree
const MAP = P.find(p => p.id === 'map')
const node = ([n, v, kids]) => ({ n, v, kids: Array.isArray(kids) ? kids.map(node) : null, lock: kids === 0, sub: Array.isArray(kids) ? many(kids.length, 'item') : kids === 0 ? 'Used by macOS or an app' : 'File or folder', s: MAP, a: 0, g: 0, o: 1, h: 0, al: 1, vis: 1, grow: 1, flip: 1, d: 'It goes to the Trash, so you can put it back.', c: `mv ~/${n} ~/.Trash` })
const root = node(DISK); V.path = [root]
const here = () => V.path.at(-1).kids.filter(i => !i.gone).sort((a, b) => b.v - a.v)

// ---- Sound: short square-wave blips, only after you have clicked something.
let ac; function blip(f, len = .07, to = f, vol = .03, type = 'square', at = 0) { if (!V.sound || still || !navigator.userActivation?.hasBeenActive) return; ac ??= new AudioContext(); const o = ac.createOscillator(), g = ac.createGain(), t = ac.currentTime + at; o.type = type; o.frequency.setValueAtTime(f, t); o.frequency.exponentialRampToValueAtTime(to, t + len); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.0001, t + len); o.connect(g).connect(ac.destination); o.start(t); o.stop(t + len) }
const tune = () => [523, 659, 784, 1046].forEach((f, k) => blip(f, k === 3 ? .22 : .09, f, .035, 'square', k * .09))

// ---- Woven strips for dialog and card tops
const strip = (k, col) => { const c = document.createElement('canvas'); c.width = 480; c.height = 44; band(c.getContext('2d'), 0, 44, k, col, false, 480); return `url(${c.toDataURL()})` }
$('#find .hem').style.backgroundImage = strip(0, '#e9b231'); const HEMS = [strip(0, '#e9b231'), strip(2, '#3b4ba3'), strip(1, '#3e6b3c'), strip(3, '#4f9a92')], CARDHEM = [[0, '#e9b231'], [2, '#3b4ba3'], [1, '#3e6b3c'], [0, '#4f9a92'], [3, '#7b5ea7'], [4, '#e9b231'], [2, '#7b5ea7'], [1, '#e3b25a'], [0, '#e3b25a'], [3, '#8fb36a'], [4, '#e3b25a'], [2, '#4f9a92']].map(([k, c]) => strip(k, c))

// ---- Icons and the sidebar
const ICON = { overview: 'M3 10 10 3.5 17 10M5 8.5V17h10V8.5', caches: 'M3.5 5.5h13M8 5.5V3h4v2.5M5 5.5 6 17h8l1-11.5M8.5 9v5M11.5 9v5', projects: 'M2.5 4.5h5.5l2 2h7.5v10h-15z', files: 'M5 2.5h6.5l4 4V17.5H5zM11.5 2.5v4h4', map: 'M3 3h6v8H3zM11 3h6v5h-6zM11 10h6v7h-6zM3 13h6v4H3z', apps: 'M3 3h5.5v5.5H3zM11.5 3H17v5.5h-5.5zM3 11.5h5.5V17H3zM11.5 11.5H17V17h-5.5z', ai: 'M10 2.5 11.8 8.2 17.5 10 11.8 11.8 10 17.5 8.2 11.8 2.5 10 8.2 8.2z', startup: 'M10 2.5v7M6 5.2a6.3 6.3 0 1 0 8 0', security: 'M10 2.5 16.5 5v5c0 3.8-2.8 6.5-6.5 7.5-3.7-1-6.5-3.7-6.5-7.5V5z', tweaks: 'M3 5.5h14M3 10h14M3 14.5h14M7 3.5v4M13 8v4M9 12.5v4', autopilot: 'M10 3a7 7 0 1 1 0 14 7 7 0 0 1 0-14zM10 6.5V10l2.8 2', history: 'M3.5 10A6.5 6.5 0 1 0 5.4 5.4M3.5 2.8v3.4h3.4M10 6.8V10l2.4 1.6' }
const icon = id => `<svg width="18" height="18" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linejoin="round" stroke-linecap="square"><path d="${ICON[id]}"/></svg>`
const GROUP = { caches: 'Free up space', ai: 'Control this Mac', autopilot: 'In the background' }
const nav = $('nav'), navBtn = (id, name) => { const b = el(`<button class="nav" data-id="${id}">${icon(id)}<span>${name}</span><em></em></button>`); return b }
const ovBtn = navBtn('overview', 'Overview'); ovBtn.onclick = () => go(null); nav.append(ovBtn)
for (const s of P) { if (GROUP[s.id]) nav.append(el(`<div class="grp mono">${GROUP[s.id]}</div>`)); const b = s.nav = navBtn(s.id, s.id === 'map' ? 'Disk map' : s.name); b.onclick = () => go(s); nav.append(b) }
$('.cells').innerHTML = '<i></i>'.repeat(24)
const value = s => s.id === 'map' ? '274 GB' : bytes(s) ? `${gb(sum(live(s).filter(i => !i.sw)))} GB` : s.mode === 'check' ? `${s.items.filter(i => i.ok).length} of ${s.items.length}` : s.mode === 'log' ? `${s.items.filter(i => !i.fixed && !i.back).length}` : `${s.items.filter(i => i.on).length} on`

// ---- The hero: a little soapberry. It hops down the sidebar to the page you open, and watches your pointer.
const BERRY = `<g transform="translate(17 21)"><path d="M0-12.5 1.5-18" stroke="#2b1f1c" stroke-width="2.4" stroke-linecap="round"/><path d="M1.2-16.5C4-22 11-22.5 14-19c-3.5 3.6-9 4.4-12.8 2.5z" fill="#3e6b3c" stroke="#2b1f1c" stroke-width="2" stroke-linejoin="round"/>
<g class="feet"><ellipse cx="-6" cy="14.5" rx="4.2" ry="2.6" fill="#2b1f1c"/><ellipse cx="6" cy="14.5" rx="4.2" ry="2.6" fill="#2b1f1c"/></g><circle r="13.5" fill="#f2b134" stroke="#2b1f1c" stroke-width="2.5"/><path d="M-8.5-6.5a10 10 0 0 1 8-5" stroke="#fff3cf" stroke-width="2.6" fill="none" stroke-linecap="round"/>
<ellipse cx="-8.6" cy="5.6" rx="2.5" ry="1.5" fill="#f0886a"/><ellipse cx="8.6" cy="5.6" rx="2.5" ry="1.5" fill="#f0886a"/>
<g class="eyes"><ellipse cx="-4.6" cy="-.5" rx="3.5" ry="4.3" fill="#fbf4e2" stroke="#2b1f1c" stroke-width="1.6"/><ellipse cx="4.6" cy="-.5" rx="3.5" ry="4.3" fill="#fbf4e2" stroke="#2b1f1c" stroke-width="1.6"/><g class="pupils"><circle cx="-4.6" cy="0" r="2"/><circle cx="4.6" cy="0" r="2"/></g></g>
<path class="mouth" d="M-3 6.2q3 2.6 6 0" stroke="#2b1f1c" stroke-width="2" fill="none" stroke-linecap="round"/><g class="joy" style="display:none"><path d="M-8 .5q3.2-4.4 6.4 0M1.6 .5q3.2-4.4 6.4 0" stroke="#2b1f1c" stroke-width="2.2" fill="none" stroke-linecap="round"/><path d="M-4.2 4.6q4.2 7.6 8.4 0z" fill="#2b1f1c"/></g></g>`
const hero = $('#hero'); hero.innerHTML = BERRY; hero.setAttribute('viewBox', '0 0 34 38'); $('.logo').innerHTML = BERRY; $('.logo').setAttribute('viewBox', '0 0 34 38')
const H0 = { row: 'overview', y: 0, hop: null }
const rowY = id => $(`.nav[data-id=${id}]`).offsetTop - 5
function hop(to) {
  const rows = $$('.nav').map(b => b.dataset.id), a = rows.indexOf(H0.row), b = rows.indexOf(to), dir = Math.sign(b - a), stops = []
  for (let i = a + dir; dir && (dir > 0 ? i <= b : i >= b); i += dir) stops.push(rows[i])
  const path = stops.length > 4 ? stops.filter((_, k) => k % Math.ceil(stops.length / 4) === 0 || k === stops.length - 1) : stops
  return new Promise(done => { let k = 0; const next = () => { if (k >= path.length) { H0.row = to; H0.hop = null; done(); return } const y1 = rowY(path[k]); H0.hop = { from: H0.y, to: y1, t0: performance.now(), len: 150 }; blip(330 + k * 90, .05, 520 + k * 90); setTimeout(() => { H0.y = y1; k++; next() }, 155) }; next() })
}
function heroFrame(now) {
  let y = H0.y - (H0.jolt > 0 ? Math.sin(H0.jolt / .35 * Math.PI) * 10 : 0), sq = 1; H0.jolt = (H0.jolt || 0) - .016; if (H0.hop) { const u = cl((now - H0.hop.t0) / H0.hop.len); y = mix(H0.hop.from, H0.hop.to, u) - Math.sin(u * Math.PI) * 22; sq = u < .12 || u > .92 ? .82 : 1.08 }
  const joy = V.cheer > 0 || (V.busy && !V.busy.dry), jump = joy && !still ? -Math.abs(Math.sin(T * 9)) * 9 : 0
  hero.style.transform = `translateY(${y + jump}px) scale(${2 - sq}, ${sq})`; hero.style.transformOrigin = '50% 100%'
  $('.eyes', hero).style.display = $('.mouth', hero).style.display = joy ? 'none' : ''; $('.joy', hero).style.display = joy ? '' : 'none'
  const r = hero.getBoundingClientRect(), wr = $('#win').getBoundingClientRect(), hx = (r.left - wr.left) / K + 17, hy = (r.top - wr.top) / K + 20, a = Math.atan2(mouse.y - hy, mouse.x - hx), d = Math.min(1.5, Math.hypot(mouse.x - hx, mouse.y - hy) / 60)
  $('.pupils', hero).setAttribute('transform', `translate(${Math.cos(a) * d} ${Math.sin(a) * d})`); $('.eyes', hero).setAttribute('transform', T % 3.4 < .12 ? 'translate(0 -.5) scale(1 .12) translate(0 4)' : '')
}

// ---- Page changes: the page card crashes onto the screen like a real object. Each page drops it in its own way.
// It bounces off the floor and walls, you can grab it, swing it and throw it, a tap flicks it away, and left alone it falls out by itself.
const TR = { k: 0 }, cardEl = $('#card'), CARD = { on: false }, FLOOR = 716, WALL = 216
// How the card arrives on each page.
const CRASH = { overview: 'slam', caches: 'drop', projects: 'swing', files: 'slide', map: 'spin', apps: 'launch', ai: 'tilt', startup: 'swingR', security: 'slam', tweaks: 'spin', autopilot: 'slide', history: 'launch' }
let shaking = null; const shake = (n = 1) => { shaking?.cancel(); const a = 9 * n; shaking = $('#win').animate([{ translate: '0 0' }, { translate: `${a}px ${a * .4}px` }, { translate: `${-a * .7}px ${-a * .3}px` }, { translate: `${a * .4}px ${a * .2}px` }, { translate: '0 0' }], { duration: 240 }) }
function dust(x, y, n = 14) { const c = ['#ebddb9', '#e0cfa2', '#e9b231', '#fbf4e2']; for (let k = 0; k < n; k++) BITS.push({ x: x + (Math.random() - .5) * 30, y, vx: (Math.random() - .5) * 9, vy: -1 - Math.random() * 5, r: Math.random() * TAU, vr: (Math.random() - .5) * .4, s: 3 + Math.random() * 4, c: c[k % 4], life: .7 }) }
function cardShow(s, id, n) {
  $('.hem', cardEl).style.backgroundImage = CARDHEM[n - 1]; $('span', cardEl).textContent = `Page ${n} of 12`; $('b', cardEl).textContent = s ? (s.id === 'map' ? 'Disk map' : s.name) : 'Overview'; $('p', cardEl).textContent = QUIP[id]
  cardEl.style.display = 'block'; cardEl.classList.toggle('dark', s?.dress === 'dark'); cardEl.style.setProperty('--card', s?.dress === 'sand' ? '#ebddb9' : '#fbf4e2'); const hw = 190, hh = cardEl.offsetHeight / 2, r = Math.random, mode = CRASH[id]
  Object.assign(CARD, { rise: 0, on: true, hw, hh, I: ((hw * 2) ** 2 + (hh * 2) ** 2) / 12, mode, s: 1, grow: 0, pin: null, held: null, fall: false, life: 2.6, cool: 0 })
  if (mode === 'drop') Object.assign(CARD, { x: 600 + r() * 200, y: -hh - 40, vx: 0, vy: 200, a: (r() - .5) * .08, w: 0 })
  if (mode === 'tilt') Object.assign(CARD, { x: 760, y: -hh - 80, vx: -150, vy: 400, a: .7, w: -1.2 })
  if (mode === 'spin') Object.assign(CARD, { x: 300, y: -hh, vx: 1100, vy: -300, a: -1, w: 7 })
  if (mode === 'launch') Object.assign(CARD, { x: 560 + r() * 200, y: 760 + hh, vx: (r() - .5) * 300, vy: -2350, a: .2, w: (r() > .5 ? 1 : -1) * 5.5, rise: .7 })
  if (mode === 'swingR') Object.assign(CARD, { x: 980, y: -hh - 60, vx: -900, vy: 300, a: .5, w: 0, pin: { lx: hw - 26, ly: -hh + 12, x: 950, y: 26, t: 1.1 } })
  if (mode === 'swing') Object.assign(CARD, { x: 470, y: -hh - 60, vx: 900, vy: 300, a: -.5, w: 0, pin: { lx: -hw + 26, ly: -hh + 12, x: 470, y: 26, t: 1.1 } })
  if (mode === 'slam') Object.assign(CARD, { x: 708, y: 330, vx: 0, vy: 0, a: -.1, w: 1.6, grow: .26 })
  if (mode === 'slide') Object.assign(CARD, { x: 1200 + hw + 80, y: 300, vx: -2900, vy: -260, a: .15, w: -1.2 })
  blip(mode === 'slide' ? 900 : 700, .22, 120, .02, 'triangle'); cardDraw()
}
function cardDraw() { const c = CARD; cardEl.style.transform = `translate(${c.x - c.hw}px,${c.y - c.hh}px) rotate(${c.a}rad) scale(${c.s})` }
function cardStep(dt) {
  const c = CARD; if (!c.on) return
  if (c.grow > 0) { c.grow -= dt; c.s = 1 + Math.max(0, c.grow) / .26 * 1.4; if (c.grow <= 0) { c.s = 1; shake(1.4); blip(80, .18, 50, .08); dust(c.x, c.y + c.hh, 24) } cardDraw(); return }
  if (!c.held && !c.fall) { c.life -= dt; if (c.life <= 0) { c.fall = true; blip(500, .3, 80, .02, 'triangle') } }
  c.cool -= dt; const n = 5, h = dt / n
  const force = (lx, ly, tx, ty, K, Cd) => { const co = Math.cos(c.a), si = Math.sin(c.a), rx = lx * co - ly * si, ry = lx * si + ly * co, px = c.x + rx, py = c.y + ry, vx = c.vx - c.w * ry, vy = c.vy + c.w * rx, fx = K * (tx - px) - Cd * vx, fy = K * (ty - py) - Cd * vy; c.vx += fx * h; c.vy += fy * h; c.w += (rx * fy - ry * fx) * h / c.I }
  for (let k = 0; k < n; k++) {
    c.vy += 2600 * h; if (c.rise > 0) c.rise -= h
    if (!c.held && !c.pin && c.rise <= 0 && !c.fall && c.vy > -200) { const d = Math.atan2(Math.sin(c.a), Math.cos(c.a)); if (Math.abs(d) > .6) { c.w -= Math.sign(d) * 70 * h; c.w *= .985 } }
    if (c.pin) { c.pin.t -= h; force(c.pin.lx, c.pin.ly, c.pin.x, c.pin.y, 260, 3); if (c.pin.t <= 0) { c.pin = null; blip(1400, .05, 1800, .03) } }
    if (c.held) force(c.held.lx, c.held.ly, mouse.x, mouse.y, 520, 26)
    c.w *= .9985; c.x += c.vx * h; c.y += c.vy * h; c.a += c.w * h
    const co = Math.cos(c.a), si = Math.sin(c.a)
    for (const [lx, ly] of [[-c.hw, -c.hh], [c.hw, -c.hh], [c.hw, c.hh], [-c.hw, c.hh]]) {
      const rx = lx * co - ly * si, ry = lx * si + ly * co, px = c.x + rx, py = c.y + ry
      for (const [nx, ny, pen] of [[0, -1, c.fall || c.rise > 0 ? -1 : py - FLOOR], [1, 0, WALL - px], [-1, 0, px - 1200]]) {
        if (pen <= 0) continue
        const vx = c.vx - c.w * ry, vy = c.vy + c.w * rx, vn = vx * nx + vy * ny; c.x += nx * pen * .9; c.y += ny * pen * .9; if (vn >= 0) continue
        const rn = rx * ny - ry * nx, e = vn < -120 ? .32 : 0, j = -(1 + e) * vn / (1 + rn * rn / c.I); c.vx += j * nx; c.vy += j * ny; c.w += rn * j / c.I
        const tx = -ny, ty = nx, vt = vx * tx + vy * ty, rt = rx * ty - ry * tx, jt = cl(-vt / (1 + rt * rt / c.I), -.5 * j, .5 * j); c.vx += jt * tx; c.vy += jt * ty; c.w += rt * jt / c.I
        if (vn < -420 && c.cool <= 0) { c.cool = .15; shake(Math.min(1.6, -vn / 1400)); blip(110, .14, 60, .06); dust(px, py, Math.min(22, -vn / 60 | 0)); H0.jolt = .35 }
      }
    }
  }
  cardDraw(); if ((c.y - 300 > 760 && c.rise <= 0) || c.x < -500 || c.x > 1700) { c.on = false; cardEl.style.display = 'none' }
}
cardEl.onpointerdown = e => { const c = CARD; e.preventDefault(); cardEl.setPointerCapture(e.pointerId); const dx = mouse.x - c.x, dy = mouse.y - c.y, co = Math.cos(-c.a), si = Math.sin(-c.a); c.held = { lx: dx * co - dy * si, ly: dx * si + dy * co, x0: mouse.x, y0: mouse.y }; c.pin = null; c.grow = 0; c.s = 1; c.fall = false; blip(500, .04) }
cardEl.onpointerup = () => { const c = CARD, h = c.held; if (!h) return; c.held = null; if (Math.hypot(mouse.x - h.x0, mouse.y - h.y0) < 6) { c.vy = -1500; c.vx = (c.x > 700 ? 1 : -1) * 600; c.w = (c.x > 700 ? 1 : -1) * 7; c.fall = true; blip(300, .25, 1200, .025, 'triangle') } else c.life = 1.8 }
async function go(s, item) {
  if (V.busy || V.moving || sheet.open) return
  if (s === V.page) { V.item = item || null; if (s?.id === 'map' && !item && V.path.length > 1) { V.path = [root] } paint(); return }
  const id = s?.id || 'overview', n = $$('.nav').findIndex(b => b.dataset.id === id) + 1
  if (still) { set(s, item); H0.row = id; H0.y = rowY(id); return }
  V.moving = true; V.hot = V.over = null; const hopping = hop(id); set(s, item); cardShow(s, id, n)
  await hopping; V.moving = false
}
function set(s, item) {
  const old = V.page; V.page = s; V.item = item || null; V.hot = null; V.over = null
  if (old !== s) { V.tab = item && s.tabs?.includes(item.tab) ? s.tabs.indexOf(item.tab) : 0; V.sort = 'Size'; V.at = T; if (s) for (const i of s.id === 'map' ? here() : s.items) i.grow = 0; if (!s) V.path = [root]; mapIn = null }
  V.fresh = old !== s; wear(); paint()
}
function wear() { const d = D(), st = $('#win').style; st.setProperty('--bg', d.bg); st.setProperty('--fg', d.ink); st.setProperty('--edge', d.edge) }
function cloths() { let most = 0; for (const s of HANG) { const m = s.m; makeCloth(s, DRESS[s.dress]); s.m = m; s.go = '#ff5b35'; most = Math.max(most, s.rows.length) } V.oc = Math.min(5.4, 470 / most) }

// ---- The panel
const tick = i => `<button class="pick" role="checkbox" aria-checked="${i.sel}" aria-label="Choose ${i.n}"><i class="box"></i></button>`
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
function stats(s, l, total) {
  const free = gb(63.7 + V.freed); let c
  if (!s) c = [['Free now', free, 'GB'], ['Can go', V.scanning ? '…' : gb(total), 'GB', 1], ['Scanned', V.scanning ? 'now' : '8', V.scanning ? '' : 's ago']]
  else if (s.id === 'map') c = [['Here', V.path.at(-1).v, 'GB'], ['Chosen', gb(total), 'GB', 1], ['Free', free, 'GB']]
  else if (bytes(s)) c = [['Chosen', s.id === 'apps' ? l.length : gb(total), s.id === 'apps' ? many(l.length, 'app').replace(/^\d+ /, '') : 'GB', 1], ['Found', live(s).filter(i => !i.sw).length, ''], ['Free', free, 'GB']]
  else if (s.mode === 'check') { const ok = s.items.filter(i => i.ok).length; c = [['Right', ok, `of ${s.items.length}`], ['To fix', s.items.length - ok, '', 1], ['Password', 'No', '']] }
  else if (s.mode === 'log') c = [['Changes', s.items.length, ''], ['Can go back', s.items.filter(i => !i.fixed && !i.back).length, ''], ['Free', free, 'GB']]
  else { const on = s.items.filter(i => i.on).length; c = [['On', on, ''], ['Off', s.items.length - on, ''], ['In all', s.items.length, '']] }
  return el(`<div class="stats mono">${c.map(([a, b, u, hi]) => `<div><span>${a}</span><b class="disp ${hi ? 'go' : ''}">${b}<small>${u}</small></b></div>`).join('')}</div>`)
}
function paint() {
  const s = V.page, l = chosen(), total = sum(l), id = s?.id || 'overview'
  for (const b of $$('.nav')) { b.classList.toggle('on', b.dataset.id === id); b.toggleAttribute('aria-current', b.dataset.id === id) }
  for (const p of P) $('em', p.nav).textContent = value(p)
  const t = $('.title'), bd = $('.badge')
  if (!s) t.innerHTML = V.scanning ? 'Reading<br>your disk' : !l.length && !V.busy ? 'All<br>clean' : `<span class="num">${gb(V.num ?? total)}</span> GB<br>can go`
  else t.textContent = s.id === 'map' ? (V.path.length > 1 ? V.path.at(-1).n : 'Disk map') : s.name
  t.style.fontSize = t.textContent.length > 14 && s ? '46px' : ''
  const on = s ? s.items.filter(i => i.on).length : 0, ok = s?.mode === 'check' ? s.items.filter(i => !i.ok).length : 0
  const [n, w, calm] = !s ? [V.scanning ? 0 : l.length, 'items'] : s.id === 'map' ? [here().length, 'places', 1] : bytes(s) ? [l.length, 'chosen'] : s.mode === 'check' ? [ok, 'to fix'] : s.mode === 'log' ? [s.items.filter(i => !i.fixed && !i.back).length, 'to undo', 1] : [on, 'are on', 1]
  bd.hidden = !n; bd.className = `badge disp ${calm ? 'calm' : ''}`; bd.innerHTML = `<b>${n}</b><span class="mono">${w}</span>`
  const pn = $('#panel'), b = el('<div class="body"></div>'); pn.replaceChildren(stats(s, l, total), b)
  if (V.fresh) { V.fresh = false; requestAnimationFrame(() => enterPanel(id)) }
  if (!s) return overview(b, l, total)
  if (V.item) return detail(b, V.item)
  if (s.id === 'map' && V.path.length > 1) { const k = el(`<button class="back">← ${V.path.slice(0, -1).map(x => x.n).join(' / ')} <kbd>esc</kbd></button>`); k.onclick = up; b.append(k) }
  b.append(el(`<p class="lead"></p>`)); b.lastChild.textContent = s.id === 'map' && V.path.length > 1 ? `${V.path.at(-1).v} GB in ${many(here().length, 'place')}. Click a patch to choose it, or to go inside.` : s.text
  if (s.tabs) { const tb = el('<div class="tabs mono"></div>'); s.tabs.forEach((x, k) => { const q = el(`<button class="${k === V.tab ? 'on' : ''}">${x}</button>`); q.onclick = () => { V.tab = k; blip(620, .03); paint() }; tb.append(q) }); if (bytes(s)) { const o = s.id === 'projects' ? ['Size', 'Oldest', 'Name'] : ['Size', 'Name'], q = el(`<button class="sort">By ${V.sort.toLowerCase()}</button>`); q.onclick = () => { V.sort = o[(o.indexOf(V.sort) + 1) % o.length]; paint() }; tb.append(q) } b.append(tb) }
  const ul = el('<ul></ul>'); ul.append(...shown(s).map(row)); b.append(ul)
  const f = el('<div class="foot"></div>'); b.append(f); foot(f, l, total)
}
const PANEL = { overview: 'rise', caches: 'drop', projects: 'pop', files: 'slide', map: 'zoom', apps: 'spin', ai: 'curtain', startup: 'slide', security: 'drop', tweaks: 'flip', autopilot: 'rise', history: 'curtain' }
const PANELK = { rise: [{ transform: 'translateY(40px)', opacity: 0 }, { transform: 'none', opacity: 1 }], drop: [{ transform: 'translateY(-60px)', opacity: 0 }, { transform: 'translateY(8px)', opacity: 1, offset: .7 }, { transform: 'none', opacity: 1 }], pop: [{ transform: 'scale(.6)', opacity: 0 }, { transform: 'scale(1.06)', opacity: 1, offset: .7 }, { transform: 'none', opacity: 1 }], slide: [{ transform: 'translateX(90px) skewX(-12deg)', opacity: 0 }, { transform: 'translateX(-6px) skewX(3deg)', opacity: 1, offset: .75 }, { transform: 'none', opacity: 1 }], zoom: [{ transform: 'scale(1.4)', opacity: 0, filter: 'blur(3px)' }, { transform: 'none', opacity: 1, filter: 'none' }], spin: [{ transform: 'rotate(-8deg) translateY(30px)', opacity: 0 }, { transform: 'rotate(2deg)', opacity: 1, offset: .7 }, { transform: 'none', opacity: 1 }], curtain: [{ transform: 'scaleY(0)', transformOrigin: 'top', opacity: 0 }, { transform: 'none', transformOrigin: 'top', opacity: 1 }], flip: [{ transform: 'perspective(600px) rotateX(-90deg)', transformOrigin: 'top', opacity: 0 }, { transform: 'perspective(600px) rotateX(12deg)', transformOrigin: 'top', opacity: 1, offset: .7 }, { transform: 'none', transformOrigin: 'top', opacity: 1 }] }
function enterPanel(id) {
  if (still) return; const k = PANELK[PANEL[id]], parts = [...$$('#panel .stats > div'), ...$$('#panel .body > *:not(ul)'), ...$$('#panel .body li, #panel .body .tile')].slice(0, 24)
  parts.forEach((e, n) => e.animate(k, { duration: 420, delay: 60 + n * 35, easing: 'cubic-bezier(.2,.8,.3,1)', fill: 'backwards' }))
  for (const b of $$('#panel .stats b')) { const t = b.firstChild; if (!t || t.nodeType !== 3) continue; const goal = parseFloat(t.data); if (isNaN(goal)) continue; const dec = t.data.includes('.') ? 1 : 0, t0 = performance.now(); const tickN = now => { const u = cl((now - t0) / 650), e = 1 - (1 - u) ** 3; t.data = (goal * e).toFixed(dec); if (u < 1) requestAnimationFrame(tickN) }; requestAnimationFrame(tickN) }
}
function overview(b, l, total) {
  b.append(el(`<p class="lead">${V.scanning ? 'Endod only reads while it looks. Nothing changes.' : l.length || V.busy ? `${many(l.length, 'thing')} you haven't needed for a while. The tomato parts of the cloths are what goes.` : `${gb(V.freed)} GB is free again. Your tools rebuild what they need.`}</p>`))
  const f = el('<div class="foot"></div>'); b.append(f)
  if (V.scanning) f.innerHTML = `<button class="btn disp" disabled>Reading…</button>`
  else if (!l.length && !V.busy) { f.innerHTML = '<button class="btn disp">Scan again</button>'; $('button', f).onclick = scan } else foot(f, l, total)
  const tiles = el('<div class="tiles"></div>'); for (const s of ['projects', 'caches', 'ai', 'files', 'apps', 'map', 'startup', 'security'].map(id => P.find(p => p.id === id))) { const x = el(`<button class="tile">${icon(s.id)}<span>${s.id === 'map' ? 'Disk map' : s.name}</span><em>${value(s)}</em></button>`); x.onclick = () => go(s); x.onmouseenter = () => V.over = HANG.includes(s) ? s : null; x.onmouseleave = () => V.over = null; tiles.append(x) } b.append(tiles)
  b.append(el('<p class="hint mono">Click a cloth to open it. Enter cleans.</p>'))
}
function foot(f, l, total) {
  const s = V.page
  if (V.busy) { const k = V.busy; f.innerHTML = `<div class="prog">${k.list.map((_, n) => `<i class="${n < k.at ? 'd' : n === k.at ? 'n' : ''}"></i>`).join('')}</div><div class="busy"><b></b><span>${Math.min(k.at + 1, k.list.length)} of ${k.list.length}</span><button>${k.stop ? 'Stopping' : 'Stop after this'}</button></div>`; $('b', f).textContent = k.list[k.at]?.n || 'Done'; $('button', f).onclick = () => { k.stop = true; paint() }; return }
  if (s && !bytes(s) && s.id !== 'map') { f.innerHTML = `<p class="lead" style="margin:0">${s.mode === 'check' ? (s.items.every(i => i.ok) ? 'All six are right.' : `${s.items.filter(i => i.ok).length} of 6 are right. Fix needs no password.`) : s.mode === 'log' ? 'Anything in the Trash can go back until you empty it.' : `${s.items.filter(i => i.on).length} of ${s.items.length} are on. Every switch can go back.`}</p>`; return }
  if (s?.id === 'ai' && s.tabs[V.tab] === 'Features') { f.innerHTML = `<p class="lead" style="margin:0">A model can go once every feature that uses it is off.</p>`; return }
  f.className = 'foot row'; const verb = V.dry ? 'Preview' : s?.id === 'map' ? 'Trash' : s?.verb || 'Clean'
  const txt = l.length ? `▶ ${verb} ${s?.id === 'apps' ? many(l.length, 'app') : gb(total) + ' GB'}` : 'Choose something', k = el(`<button class="btn disp" ${l.length ? '' : 'disabled'} style="${txt.length > 15 && l.length > 1 ? 'font-size:22px' : ''}">${txt}</button>`); k.onclick = () => review(l); f.append(k)
  if (s && l.length > 1) { const c = el(`<button class="btn alt disp">Clear</button>`); c.onclick = () => { l.forEach(i => choose(i, false, true)); blip(220, .1, 120); paint() }; f.append(c) }
}
function detail(p, i) {
  const s = i.s, k = el(`<button class="back">← ${s.id === 'map' ? V.path.at(-1).n : s.name} <kbd>esc</kbd></button>`); k.onclick = () => { V.item = null; paint() }
  const now = i.p ? i.p.filter(x => x.on).reduce((a, x) => a + x.v, 0) : i.v
  const facts = i.sw ? [['Now', i.on ? 'On' : 'Off'], [s.id === 'startup' ? 'Runs' : 'Group', s.id === 'startup' ? i.sub : i.tab || 'Endod'], ['Undo', 'Any time']] : s.mode === 'check' ? [['Now', i.ok ? 'Good' : 'Needs a fix'], ['Password', 'Not needed']] : s.mode === 'log' ? [['When', i.sub], ['Undo', i.fixed ? 'Not needed' : i.back ? 'Already back' : 'Until you empty the Trash']] : i.lock ? [['Can it go?', 'No, something uses it']] : [['Goes to', s.to || 'Trash'], ['Undo', s.undo || 'Until you empty the Trash'], [s.id === 'projects' ? 'Last change' : s.id === 'apps' || s.id === 'ai' ? 'Last used' : 'Where', i.sub]]
  p.append(k, el(`<h3 class="disp"></h3>`)); $('h3', p).textContent = i.n
  if (!i.sw && s.mode !== 'check') p.append(el(`<div class="big disp">${gb(now)} GB</div>`))
  p.append(el(`<p class="d"></p>`)); p.lastChild.textContent = i.lock ? 'An app or macOS needs this. Endod shows it, but never removes it.' : i.d || 'You can download it again.'
  if (i.p) { const q = el('<div class="parts"></div>'); i.p.forEach(x => { const r = el(`<button role="checkbox" aria-checked="${x.on}"><i class="box"></i><span>${x.t}</span><span>${x.v < .1 ? Math.round(x.v * 1000) + ' MB' : gb(x.v) + ' GB'}</span></button>`); r.onclick = () => { x.on = !x.on; blip(x.on ? 660 : 330, .04); paint() }; r.onmouseenter = () => x.h = .5; r.onmouseleave = () => x.h = 0; q.append(r) }); p.append(q) } else p.append(el(`<dl>${facts.map(([a, b]) => `<div><dt>${a}</dt><dd>${b}</dd></div>`).join('')}</dl>`))
  if (i.c && !i.lock) { const c = el('<pre></pre>'); c.textContent = i.c; p.append(c) }
  const r = el('<div class="row" style="margin-top:auto"></div>'), add = (t, f, alt) => { const b = el(`<button class="btn sm disp ${alt ? 'alt' : ''}"></button>`); b.textContent = t; b.onclick = f; r.append(b) }
  if (i.sw) add(i.on ? 'Turn off' : 'Turn on', () => flip(i)); else if (s.mode === 'check') { if (!i.ok) add('Fix', () => fix(i)) } else if (s.mode === 'log') { if (!i.fixed && !i.back) add('Put back', () => putBack(i)) } else if (s.id === 'apps') { add(i.tab === 'Installed' ? 'Uninstall' : 'Trash', () => review([i])); if (i.tab === 'Installed') add('Reset', () => toast(`${i.n} starts fresh, and stays installed`), 1) } else if (!i.lock) add(i.sel ? 'Keep it' : 'Choose it', () => choose(i), i.sel)
  if (bytes(s) && !i.sw && s.id !== 'ai') add('Finder', () => toast('Opens Finder in the real app'), 1); p.append(r)
}

// ---- Actions
function choose(i, v = !i.sel, quiet) { if (i.lock || V.busy) return; i.sel = v; if (HANG.includes(i.s) && i.rows && !i.gone) i.st = 0; if (!quiet) { blip(v ? 660 : 330, .05, v ? 990 : 220); paint() } }
function flip(i) { i.on = !i.on; i.flip = 0; if (HANG.includes(i.s) && i.rows) i.st = 0; blip(i.on ? 520 : 400, .07, i.on ? 780 : 240); paint(); toast(i.on ? `${i.n} is on` : `${i.n} is off`) }
function fix(i) { i.ok = true; i.sel = false; i.sub = 'Only you can read them'; if (i.rows) i.st = 0; tune(); V.cheer = 1.4; paint(); toast('Only you can read your keys now') }
function putBack(i) { i.back = true; V.freed = Math.max(0, V.freed - i.v); blip(300, .12, 700); paint(); toast(`${i.n} is back where it was`) }
function dive(i) { if (i.box) mapIn = { from: i.box, t: 0, old: here(), sq: V.sq }; V.path.push(i); V.hot = null; blip(300, .12, 900, .025, 'triangle'); paint() }
function up() { const i = V.path.pop(); mapIn = { to: i, t: 0, old: i.kids.filter(k => !k.gone), sq: V.sq }; V.hot = null; blip(900, .12, 300, .025, 'triangle'); paint() }
let mapIn = null, tt
function toast(t) { const e = $('.toast'); e.textContent = t; e.classList.add('show'); clearTimeout(tt); tt = setTimeout(() => e.classList.remove('show'), 2400) }
const sheet = $('#sheet')
function open(html, k = 0) { sheet.innerHTML = `<div class="hem" style="background-image:${HEMS[k].replace(/"/g, "'")}"></div><div class="in2">${html}</div>`; if (!sheet.open) sheet.showModal(); for (const b of $$('[data-no]', sheet)) b.onclick = () => sheet.close() }
function review(l) {
  if (!l.length || V.busy) return
  const apps = l.some(i => i.s.id === 'apps'), v = gb(sum(l)), trash = l.filter(i => (i.s.to || 'Trash') === 'Trash').length
  open(`<h3 class="disp">${V.dry ? `Preview ${v} GB` : apps ? (l.length === 1 ? `Uninstall ${l[0].n}?` : `Uninstall ${l.length} apps?`) : `Clean ${v} GB?`}</h3><p>${V.dry ? 'Dry run is on. Endod checks every item and changes nothing.' : trash === l.length ? 'Everything goes to the Trash. You can put it back from History.' : trash ? `${many(trash, 'item')} go to the Trash. The rest rebuilds by itself.` : 'Nothing here needs undoing. It rebuilds or downloads again.'}</p><ul>${l.map(i => `<li><button class="open" tabindex="-1"><b>${i.n}</b><small>${i.s.name}</small><em>${gb(i.v)} GB</em></button></li>`).join('')}</ul><div class="row"><button class="btn sm disp yes">${V.dry ? 'Run preview' : apps ? 'Uninstall' : 'Clean'}</button><button class="btn sm alt disp" data-no>Keep all</button></div>`)
  $('.yes', sheet).onclick = async () => { if (apps && !V.dry) { open(`<svg class="finger" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"><path d="M5 9a8 8 0 0 1 14 0"/><path d="M4 14c0-6 3-8 8-8s8 3 8 9"/><path d="M7 18c1-2 .6-4 1-6 .6-4 7.5-4 8 0 .3 3 0 5-.6 7"/><path d="M10.5 20c1.5-2.5 1.5-5 1.5-8"/><path d="M13.5 21c1-2 1.5-5 1.3-8"/></svg><h3 class="disp">Touch ID first</h3><p>macOS asks for your finger or password before an app goes. Cancel, and nothing changes.</p><button class="btn sm alt disp" data-no>Cancel</button>`, 1); await wait(1700); if (!sheet.open) return } sheet.close(); run(l) }
}
// Where an item is on screen, for coins and score numbers.
function spot(i) { if (i.px === undefined) return [496, 360]; return V.page ? toWin(i.px, i.py) : [i.px, i.py] }
async function run(l) {
  const dry = V.dry; l = [...l].sort((a, b) => a.v - b.v); const k = V.busy = { list: l, at: 0, stop: false, dry }; V.item = null; V.num = V.page ? null : sum(chosen()); let n = 0, v = 0
  for (const i of l) {
    if (k.stop) break; paint()
    if (dry) { i.tug = 1; const [x, y] = spot(i); pop(`${gb(i.v)} GB`, x, y, 'would go'); blip(500, .06); await wait(300) }
    else {
      const [x, y] = spot(i); i.gone = true; i.sel = false; while (i.g < 1) { await wait(30); if (still) i.g = 1 }
      V.freed += i.v; coins(x, y, i.v); pop(`+${gb(i.v)} GB`, x, y, n ? `Combo ×${n + 1}` : ''); blip(660 * 2 ** (n / 12), .07, 990 * 2 ** (n / 12), .035)
      if (i.s !== MAP && i.s.to === 'Trash') { const h = P.at(-1); h.items.unshift(Object.assign(I(i.n, i.v, 'Just now', { d: 'Back where it was.' }), { s: h, a: 0, g: 0, o: 0, h: 0, al: 1, vis: 1, grow: 1, flip: 1 })); h.items.length = Math.min(7, h.items.length) }
    }
    n++; v += i.v; k.at++
  }
  await wait(400); V.busy = null; V.num = null; paint()
  if (!dry) { V.cheer = 2.4; tune(); confetti(496, 330); const st = $('.stamp'); st.textContent = k.stop ? 'Nice!' : 'Clean!'; st.animate([{ transform: 'translate(-50%,-50%) scale(2.4) rotate(-14deg)', opacity: 0 }, { transform: 'translate(-50%,-50%) scale(.92) rotate(-5deg)', opacity: 1, offset: .55 }, { transform: 'translate(-50%,-50%) scale(1) rotate(-6deg)', opacity: 1, offset: .8 }, { transform: 'translate(-50%,-50%) scale(1) rotate(-6deg)', opacity: 0 }], { duration: still ? 10 : 1500, easing: 'ease-out' }); shake(); await wait(1300) }
  open(`<h3 class="disp">${dry ? `${gb(v)} GB would go` : `${gb(v)} GB is free again`}</h3><p>${dry ? 'Nothing changed. Turn off dry run when you want to do it.' : `${many(n, 'item')} ${n === 1 ? 'is' : 'are'} gone.${k.stop ? ' You stopped the rest.' : ''} You have ${gb(63.7 + V.freed)} GB free now.`}</p><div class="row"><button class="btn sm disp" data-no>Done</button>${dry ? '' : '<button class="btn sm alt disp hist">History</button>'}</div>`, 2); const h = $('.hist', sheet); if (h) h.onclick = () => { sheet.close(); go(P.at(-1)) }
}
async function scan() { for (const s of P) for (const i of s.items) if (s.mode === 'pick') { i.gone = false; i.g = 0; if (i.s0) i.sel = true; i.a = +i.sel } V.freed = 0; V.ball = V.ballTo = 0; cloths(); V.woven = 0; V.scanning = true; blip(200, .4, 800, .02, 'triangle'); paint() }
for (const s of P) for (const i of s.items) i.s0 = i.sel
const find = $('#find'); function search() { $('input', find).value = ''; list(); find.showModal() }
function list() { const q = $('input', find).value.toLowerCase(), all = [...[{ n: 'Overview', w: 'Everything at once', f: () => go(null) }], ...P.map(s => ({ n: s.id === 'map' ? 'Disk map' : s.name, w: s.text, f: () => go(s) })), ...P.flatMap(s => live(s).map(i => ({ n: i.n, w: s.name, f: () => go(s, i) })))].filter(x => !q || x.n.toLowerCase().includes(q)).slice(0, 24); $('ul', find).replaceChildren(...(all.length ? all.map(x => { const li = el('<li><button class="open"><b></b><small></small></button></li>'); $('b', li).textContent = x.n; $('small', li).textContent = x.w; li.firstChild.onclick = () => { find.close(); x.f() }; return li }) : [el('<p style="padding-top:16px">Nothing has that name. Try part of a folder or app.</p>')])) }
$('input', find).oninput = list; $('input', find).onkeydown = e => { if (e.key === 'Enter') $('ul button', find)?.click() }
for (const d of [sheet, find]) d.onclick = e => { if (e.target === d) d.close() }
$('.srch').onclick = search; $('.brand').onclick = () => go(null)
$('.dry').onclick = () => { V.dry = !V.dry; $('.dry').setAttribute('aria-checked', V.dry); paint() }
$('.snd').onclick = () => { V.sound = !V.sound; $('.snd').setAttribute('aria-checked', V.sound) }
addEventListener('keydown', e => {
  if ((e.metaKey || e.ctrlKey) && e.key === 'k') { e.preventDefault(); if (!find.open) search() } else if (sheet.open || find.open) return
  else if (e.key === 'Escape') { if (V.item) { V.item = null; paint() } else if (V.page?.id === 'map' && V.path.length > 1) up(); else go(null) }
  else if (e.key === 'Enter' && (document.activeElement === document.body || !document.activeElement)) review(chosen())
  else if (V.item && /^Arrow(Up|Down)$/.test(e.key)) { const l = shown(V.page), k = l.indexOf(V.item) + (e.key === 'ArrowDown' ? 1 : -1); if (l[k]) { V.item = l[k]; paint() } }
})

let typed = ''; setInterval(() => { const s = V.page || V.over, c = chosen(), q = n => n.includes(' ') ? `"${n}"` : n, want = !s ? (V.scanning ? 'endod scan' : V.busy ? 'endod clean --chosen' : 'endod clean') : s.id === 'map' ? `endod map ~${V.path.slice(1).map(p => '/' + p.n).join('')}` : `endod ${s.cmd}` + (V.item ? ` show ${q(V.item.n)}` : V.page && c.length && bytes(s) ? ` rm ${c.map(i => q(i.n)).join(' ')}` : ''); if (typed !== want) { let k = 0; while (k < typed.length && typed[k] === want[k]) k++; typed = typed.length > k ? typed.slice(0, Math.max(k, typed.length - 5)) : want.slice(0, typed.length + 2); $('footer code').textContent = typed } }, 22)

// ---- Effects: coins fly to the free-space meter, confetti, score numbers
const fxc = $('#fx'), fx = fxc.getContext('2d'), COINS = [], BITS = []
function coins(x, y, v) { const n = Math.min(14, 3 + Math.round(v * 1.6)); for (let k = 0; k < n; k++) COINS.push({ x0: x + (Math.random() - .5) * 40, y0: y + (Math.random() - .5) * 30, x1: 30 + Math.random() * 150, y1: 726, t: -k * .05, len: .75 + Math.random() * .25, s: 7 + Math.random() * 3 }) }
function confetti(x, y) { const c = ['#e9b231', '#3b4ba3', '#3e6b3c', '#4f9a92', '#7b5ea7', '#ff5b35', '#fbf4e2']; for (let k = 0; k < 90; k++) { const a = Math.random() * TAU, sp = 4 + Math.random() * 9; BITS.push({ x, y, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp - 6, r: Math.random() * TAU, vr: (Math.random() - .5) * .5, s: 5 + Math.random() * 6, c: c[k % c.length], life: 1 }) } }
function pop(text, x, y, sub) { const e = el(`<div class="pop disp">${text}${sub ? `<small class="mono">${sub}</small>` : ''}</div>`); e.style.left = x + 'px'; e.style.top = y - 40 + 'px'; $('#win').append(e); setTimeout(() => e.remove(), 1300) }
function token(q, x, y, s, turn) { q.save(); q.translate(x, y); q.scale(Math.max(.15, Math.abs(Math.cos(turn))), 1); diamond(q, 0, 0, s + 2.5, '#2b1f1c'); diamond(q, 0, 0, s, '#e9b231'); diamond(q, 0, 0, s * .5, '#fbf4e2'); q.restore() }
function effects(dt) {
  fx.setTransform(R, 0, 0, R, 0, 0); fx.clearRect(0, 0, 1200, 760)
  if (false) { // the woven tiles
    const S = 64, x0 = 216, cols = ['#e9b231', '#3b4ba3', '#3e6b3c', '#4f9a92']; fx.save(); fx.beginPath(); fx.rect(x0, 0, 984, 716); fx.clip()
    for (let j = 0; j <= 716 / (S / 2) + 1; j++) for (let i = 0; i <= 984 / S + 1; i++) {
      const cx = x0 + i * S + (j % 2 ? S / 2 : 0), cy = j * S / 2, d = cl((cx - x0) / 984 * .78 + Math.abs(cy - 358) / 716 * .44), q = cl(TR.k * 1.9 - (TR.open ? 1 - d : d) * .9); if (q <= 0) continue
      const e = 1 - (1 - q) ** 3, r = S / 2 * 1.05 * e, c = cols[(i + j * 3) % 4]
      fx.save(); fx.translate(cx, cy); fx.rotate((1 - e) * Math.PI / 2); diamond(fx, 0, 0, r, '#2b1f1c'); diamond(fx, 0, 0, r * .84, c); diamond(fx, 0, 0, r * .64, '#2b1f1c'); diamond(fx, 0, 0, r * .5, '#fbf4e2'); diamond(fx, 0, 0, r * .3, c); fx.fillStyle = '#2b1f1c'; fx.beginPath(); fx.moveTo(-r * .2, -r * .14); fx.lineTo(0, 0); fx.lineTo(-r * .2, r * .14); fx.moveTo(r * .2, -r * .14); fx.lineTo(0, 0); fx.lineTo(r * .2, r * .14); fx.fill(); fx.restore()
    } fx.restore()
  }
  for (let k = COINS.length - 1; k >= 0; k--) { const c = COINS[k]; c.t += dt / c.len; if (c.t < 0) continue; if (c.t >= 1) { COINS.splice(k, 1); blip(1200 + Math.random() * 400, .035, 1800, .012); const f = $('.free'); f.classList.remove('bump'); void f.offsetWidth; f.classList.add('bump'); continue } const u = c.t * c.t * (3 - 2 * c.t), x = mix(c.x0, c.x1, u), y = mix(c.y0, c.y1, u) - Math.sin(u * Math.PI) * 170; token(fx, x, y, c.s, c.t * 14) }
  for (let k = BITS.length - 1; k >= 0; k--) { const b = BITS[k]; b.vy += .35; b.vx *= .985; b.x += b.vx; b.y += b.vy; b.r += b.vr; b.life -= dt * .45; if (b.life <= 0 || b.y > 800) { BITS.splice(k, 1); continue } fx.save(); fx.globalAlpha = Math.min(1, b.life * 3); fx.translate(b.x, b.y); fx.rotate(b.r); fx.scale(Math.cos(b.r * 3), 1); diamond(fx, 0, 0, b.s + 1.5, '#2b1f1c'); diamond(fx, 0, 0, b.s, b.c); fx.restore() }
}

// ---- The stage. Pages are drawn in their own space and scaled into the stage; the Overview is drawn straight onto it.
const cv = $('#art'), g = cv.getContext('2d'); let K = 1, R = 1, T = 0, mouse = { x: -99, y: -99 }, drag = 0
const SX = .94, OX = 216 + (560 - 556 * SX) / 2, OY = 120, toWin = (x, y) => [(x - X) * SX + OX, (y - Y) * SX + OY], toScene = (x, y) => [(x - OX) / SX + X, (y - OY) / SX + Y]
const OVX = 246, OVW = 62, OVG = 73, OVY = 162
const fit = () => { K = Math.min(innerWidth / 1230, (innerHeight - 24) / 790); $('#win').style.transform = `translate(-50%,-52%) scale(${K})`; for (const d of [sheet, find]) d.style.zoom = K; R = Math.min(2, devicePixelRatio * K); cv.width = 560 * R; cv.height = 716 * R; fxc.width = 1200 * R; fxc.height = 760 * R }; addEventListener('resize', fit)
$('#win').addEventListener('pointermove', e => { const r = $('#win').getBoundingClientRect(), x = (e.clientX - r.left) / K; drag = x - mouse.x; mouse = { x, y: (e.clientY - r.top) / K } })
const stageEl = $('#stage')
const hit = () => { const l = V.page ? shown(V.page) : [], [mx, my] = toScene(mouse.x, mouse.y); return l.find(i => i.hitR && i.px !== undefined && Math.hypot(i.hx - mx, i.hy - my) < i.hitR) || l.find(i => i.box && !i.hitR && mx > i.box[0] && mx < i.box[0] + i.box[2] && my > i.box[1] && my < i.box[1] + i.box[3]) }
const overCloth = () => HANG.find(s => mouse.x > s.x - 4 && mouse.x < s.x + OVW + 4 && mouse.y > OVY - 8 && mouse.y < OVY + (s.len || 300) + 18)
stageEl.onpointermove = () => { if (V.moving) return; if (V.page) { V.hot = hit() || null; stageEl.style.cursor = V.hot ? 'pointer' : '' } else { V.over = overCloth() || null; stageEl.style.cursor = V.over ? 'pointer' : '' } }
stageEl.onpointerleave = () => { V.hot = null; V.over = null }
stageEl.onclick = () => { if (V.moving) return; if (!V.page) return V.over && go(V.over); const i = hit(); if (!i) return; if (i.kids) dive(i); else if (i.sw) flip(i); else if (sized(i) || (i.s.id === 'map' && !i.lock)) choose(i); else { V.item = i; paint() } }
function step(dt) {
  T += dt; const page = V.page, vis = page ? new Set(shown(page)) : null, e = still ? 1 : 1 - Math.pow(.87, dt * 60); V.cheer = Math.max(0, V.cheer - dt)
  if (V.scanning) { V.woven = still ? 1 : Math.min(1, V.woven + dt / 2.4); if (V.woven >= 1) { V.scanning = false; V.num = 0; paint(); blip(784, .1); blip(1046, .16, 1046, .03, 'square', .1) } }
  const items = page?.id === 'map' ? here() : page ? page.items : HANG.flatMap(s => s.items)
  items.forEach((i, n) => {
    const to = { a: i.sel && !i.ok ? 1 : 0, o: i.s.mode === 'log' ? +!!i.back : i.s.mode === 'check' ? +i.ok : +i.on, h: i === V.hot || i === V.item ? 1 : 0, vis: !page || vis.has(i) || i.gone ? 1 : 0 }
    for (const k in to) i[k] += (to[k] - i[k]) * e * (k === 'o' ? .6 : 1); i.al += (Math.max(.22, i.vis) * (V.item && V.item !== i ? .25 : 1) - i.al) * e
    if (page && T - V.at > n * .05) i.grow += (1 - i.grow) * e * .7; i.flip = Math.min(1, i.flip + dt * 1.9)
    if (i.gone && i.g < 1) i.g = Math.min(1, i.g + dt / (.5 + Math.min(.9, i.v * .12)))
    if (i.tug > 0) { i.tug = Math.max(0, i.tug - dt * 2); i.g = Math.sin(i.tug * Math.PI) * .3; if (!i.tug) i.g = 0 }
    if (i.st !== undefined && i.st < 1) { const a0 = i.st; i.st = Math.min(1, i.st + dt * 2.4); sew(i.s, DRESS[i.s.dress], i, a0 * COLS, i.st * COLS) }
  })
  if (!page) HANG.forEach(s => { const x = mouse.x - s.x, d = (mouse.y - OVY) / (s.len || 300); if (x > 0 && x < OVW && d > 0 && d < 1.05 && s.m && drag) { const f = cl(drag, -16, 16); s.m.va += f * .05 * d; s.m.vb += f * .03 * (1 - d) } })
  drag *= .7; V.ball = mix(V.ball || 0, V.freed, .06)
  if (!page && !V.scanning) { const goal = sum(chosen()); V.num = Math.abs(goal - (V.num ?? goal)) < .06 ? goal : mix(V.num ?? goal, goal, .12); const n = $('.num'); if (n) n.textContent = gb(V.num) }
  if (mapIn) { mapIn.t += dt * 2.4; if (mapIn.t >= 1 || still) mapIn = null }
  cv.dt = dt
}
function ball(x, y, th) {
  const b = V.ball || 0, r = b > .05 || th ? 11 + Math.sqrt(b) * 3.4 : 0
  if (th) { g.strokeStyle = '#ff5b35'; g.lineWidth = 2.6; g.beginPath(); g.moveTo(th.x, th.y); g.bezierCurveTo(th.x + 40, th.y + 30, (th.x + x) / 2, Math.max(th.y, y) - 40 + Math.sin(T * 9) * 14, x, y - r); g.stroke() }
  if (!r) return; g.save(); g.translate(x, y); g.rotate(th ? T * 7 : b * .3); g.fillStyle = '#ff5b35'; g.beginPath(); g.arc(0, 0, r, 0, TAU); g.fill(); g.clip(); g.lineWidth = 1.8
  for (let k = 0; k < 4; k++) { g.rotate(.85); g.strokeStyle = k % 2 ? 'rgba(255,255,255,.5)' : 'rgba(80,10,0,.45)'; for (let a = -r; a < r; a += 6) { g.beginPath(); g.ellipse(a, 0, r * .32, r * 1.1, 0, -1.2, 1.2); g.stroke() } } g.restore()
  if (b > .1) { g.fillStyle = '#2b1f1c'; g.font = '900 20px system-ui'; g.textAlign = 'left'; g.fillText(`${gb(b)} GB`, x + r + 12, y + 7) }
}
// How the picture of each page arrives.
const easeBack = u => 1 + 2.4 * (u - 1) ** 3 + 1.4 * (u - 1) ** 2, wobble = u => u >= 1 ? 1 : 1 - Math.cos(u * Math.PI * 4.5) * Math.exp(-u * 6)
const bounce = u => { const n = 7.5625, d = 2.75; if (u < 1 / d) return n * u * u; if (u < 2 / d) return n * (u -= 1.5 / d) * u + .75; if (u < 2.5 / d) return n * (u -= 2.25 / d) * u + .9375; return n * (u -= 2.625 / d) * u + .984375 }
const about = (x, y, f) => { g.translate(x, y); f(); g.translate(-x, -y) }
const ENTER = {
  overview: u => g.translate(0, -720 * (1 - bounce(u))),
  caches: () => {},
  projects: u => about(496, 650, () => { const k = Math.max(.01, easeBack(u)); g.scale(k, k) }),
  files: u => about(496, 400, () => { const k = easeBack(u); g.rotate(-1.1 * (1 - k)); g.scale(Math.max(.01, k), Math.max(.01, k)) }),
  map: u => { g.globalAlpha = cl(u * 2); about(496, 400, () => { const k = mix(2.4, 1, 1 - (1 - u) ** 4); g.scale(k, k) }) },
  apps: u => about(496, 400, () => { const k = 1 - (1 - u) ** 3; g.rotate(TAU * (1 - k)); g.scale(Math.max(.01, k), Math.max(.01, k)) }),
  ai: u => about(496, 118, () => g.scale(1, Math.max(.01, wobble(u)))),
  startup: u => about(496, 400, () => g.scale(Math.max(.01, wobble(u)), 1)),
  security: u => about(496, -40, () => { g.rotate(.9 * Math.cos(u * 11) * (1 - u) ** 2); g.translate(0, -500 * (1 - Math.min(1, u * 3)) ** 2) }),
  tweaks: u => about(496, 400, () => g.scale(Math.max(.02, Math.abs(Math.cos((1 - (1 - u) ** 2) * TAU))), 1)),
  autopilot: u => g.translate(0, 720 * (1 - bounce(u))),
  history: u => about(496, 118, () => { g.translate(0, -560 * (1 - Math.min(1, u * 2.2)) ** 2); g.scale(1, Math.max(.01, wobble(u))) }),
}
function draw() {
  const d = D(), page = V.page; g.setTransform(R, 0, 0, R, -216 * R, 0); g.clearRect(216, 0, 560, 716); g.lineJoin = 'round'
  const ent = cl((T - (V.at ?? -9)) / .95); g.save(); if (ent < 1 && !still) ENTER[page?.id || 'overview'](ent)
  if (!page) {
    ground(g, 496, 682, 236, 17); g.fillStyle = '#8a4a32'; g.fillRect(232, 150, 10, 534); g.fillRect(750, 150, 10, 534)
    let th = null; HANG.forEach((s, k) => { s.x = OVX + k * OVG; const x = hang(g, s, s.x, OVW, V.oc, T, { k, still, woven: V.woven, y0: OVY }); if (x) th = x; if (V.over === s) { g.fillStyle = '#ff5b35'; g.fillRect(s.x, OVY - 2, OVW, 5) } })
    g.fillStyle = '#5e3122'; g.beginPath(); g.roundRect(222, 152, 548, 11, 5); g.fill(); diamond(g, 237, 157, 10, '#e9b231'); diamond(g, 755, 157, 10, '#e9b231'); ball(496, 664, th)
  } else {
    g.save(); g.translate(OX, OY); g.scale(SX, SX); g.translate(-X, -Y)
    if (page.id === 'caches') { const vis = page.rows.reduce((a, r) => a + (r.i && (r.i.vis < .5 || r.i.g >= 1) ? 0 : 1), 0); page.c = mix(page.c || 6, Math.min(11, 520 / vis), still ? 1 : .08); const th = hang(g, page, X, W, page.c, T, { still, dy: -640 * (1 - cl((T - V.at) * 1.6)) ** 3 }); g.fillStyle = '#5e3122'; g.beginPath(); g.roundRect(X - 16, 66, W + 32, 11, 5); g.fill(); if (th || V.ball > .05) ball(X + W - 70, Y + H - 30, th) }
    else if (page.id === 'map') {
      const l = here(), sq = squares(l, X, Y, W, H), one = (p, n) => patch(g, d, p, p.e, n, T)
      if (mapIn) { const k = 1 - (1 - mapIn.t) ** 3, into = mapIn.from, box = into || squares(l, X, Y, W, H).find(p => p.e === mapIn.to), b = into ? box : [box.x, box.y, box.w, box.h], z = into ? k : 1 - k, sx = mix(b[2] / W, 1, z), sy = mix(b[3] / H, 1, z), outer = into ? mapIn.sq : sq, inner = into ? sq : mapIn.sq
        g.save(); g.beginPath(); g.rect(X, Y, W, H); g.clip(); const zx = mix(1, W / b[2], z), zy = mix(1, H / b[3], z); g.save(); g.translate(mix(0, X - b[0] * W / b[2], z), mix(0, Y - b[1] * H / b[3], z)); g.scale(zx, zy); outer.forEach((p, n) => one(p, n)); g.restore(); g.save(); g.translate(mix(b[0], X, z), mix(b[1], Y, z)); g.scale(sx, sy); g.translate(-X, -Y); inner.forEach((p, n) => { const al = p.e.al; p.e.al = cl(z * 1.6); one(p, n); p.e.al = al }); g.restore(); g.restore() }
      else sq.forEach((p, n) => { const e = p.e.grow * (1 - p.e.g); if (e > .98) one(p, n); else { g.save(); g.translate(p.x + p.w / 2, p.y + p.h / 2); g.scale(Math.max(.01, e), Math.max(.01, e)); g.translate(-p.x - p.w / 2, -p.y - p.h / 2); one(p, n); g.restore() } }); V.sq = sq }
    else { const l = page.id === 'apps' ? page.items.filter(i => i.vis > .03 || i.gone) : page.items; SCENES[page.id](g, d, still ? 0 : T, l, page, cv.dt || 0) }
    g.restore()
  }
  g.restore()
  // Thread texture and a soft light from the top left, over everything drawn.
  g.save(); g.globalCompositeOperation = 'source-atop'; g.fillStyle = g.createPattern(TW, 'repeat'); g.fillRect(216, 0, 560, 716); const lg = g.createLinearGradient(216, 0, 776, 716); lg.addColorStop(0, 'rgba(255,250,235,.14)'); lg.addColorStop(1, 'rgba(40,20,10,.12)'); g.fillStyle = lg; g.fillRect(216, 0, 560, 716); g.restore()
  // The label under the pointer
  const tip = $('.tip'); let at = null, txt = ''
  if (!V.moving && !page && V.over) { const s = V.over; at = [s.x + OVW / 2, OVY + s.len + 30]; txt = `${s.name}<em>${value(s)}</em>` }
  else if (!V.moving && page && V.hot && V.hot.px !== undefined && V.hot.py > 0 && !V.hot.gone && page.id !== 'map') { const i = V.hot; at = toWin(i.px, i.py); at[1] -= 18; txt = `${i.n}<em>${sized(i) || page.mode === 'log' ? gb(i.v) + ' GB' : i.sw ? (i.on ? 'on' : 'off') : i.ok === false ? 'fix' : ''}</em>` }
  if (at) { tip.innerHTML = txt; const w = tip.offsetWidth; tip.style.transform = `translate(${cl(at[0] - w / 2, 222, 770 - w)}px,${cl(at[1], 120, 680)}px)`; tip.style.opacity = 1 } else tip.style.opacity = 0
  for (const li of $$('#panel li')) li.classList.toggle('hot', li.i === V.hot)
}
function meter() { const free = 63.7 + V.ball, used = Math.round((494 - 63.7 - V.freed) / 494 * 24), gain = Math.round(V.freed / 494 * 24 + (V.freed > 0 ? .5 : 0)); $$('.cells i').forEach((c, k) => c.className = k < used ? 'f' : k < used + gain ? 'n' : ''); $('.freeN').textContent = `${gb(free)} GB free` }

fit(); cloths(); wear(); paint(); H0.y = rowY('overview')
// #page, #page/2 (an item), and these for pictures: ?t=2 skips ahead, &go cleans, &tab=1, &ask opens the review, &tr=1 shows the page change.
const q = new URLSearchParams(location.search), [pid, nth] = location.hash.slice(1).split('/'), skip = +q.get('t') || 0
if (skip) document.body.classList.add('shot')
if (pid || skip) { for (let n = 0; n < 170; n++) step(1 / 60) } if (pid && P.some(p => p.id === pid)) { set(P.find(p => p.id === pid)); H0.row = pid; H0.y = rowY(pid); V.tab = +q.get('tab') || 0; if (nth) V.item = shown(V.page)[+nth]; paint() }
if (q.has('go')) { V.busy = { list: chosen(), at: 0 }; chosen().forEach((i, k) => { if (k < (+q.get('go') || 2)) { i.gone = true; V.freed += i.v } }); V.cheer = 1 } if (q.has('ask')) review(chosen())
if (q.has('card')) { const m = +q.get('card'); set(P[m + 1]); cardShow(P[m + 1], P[m + 1].id, m + 4); for (let n = 0; n < (+q.get('ct') || 1.2) * 60; n++) cardStep(1 / 60) }
for (let n = 0; n < skip * 60; n++) { step(1 / 60); if (n % 4 === 0) draw() }
let last = performance.now(); const loop = now => { const dt = Math.min(.05, (now - last) / 1000); last = now; if (!skip) step(dt); draw(); cardStep(dt); effects(dt); heroFrame(now); meter(); requestAnimationFrame(loop) }; requestAnimationFrame(loop)
