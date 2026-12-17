// Endod sample: two pages drawn as pixel art, 4 screen pixels per art pixel. Made-up data.
const $ = q => document.querySelector(q), $$ = q => [...document.querySelectorAll(q)]
const still = matchMedia('(prefers-reduced-motion: reduce)').matches, gb = v => v.toFixed(1), sum = l => l.reduce((a, i) => a + i.v, 0), cl = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v))
const C = { paper: '#f7ecd3', paper2: '#ebddb9', paper3: '#fbf4e2', desk: '#e0cfa2', ink: '#2b1f1c', soft: '#6a564c', go: '#ff5b35', go2: '#d05a34', teal: '#5f9f98', teal2: '#8cc3b8', leaf: '#8fae6a', leaf2: '#b9cf7e', forest: '#3e6b3c', mustard: '#e3b25a', brown: '#8a4a32', brown2: '#5e3122', sage: '#c9d29b' }
const U = {}; for (const k in C) { const h = C[k]; U[k] = 0xff000000 | parseInt(h.slice(5, 7), 16) << 16 | parseInt(h.slice(3, 5), 16) << 8 | parseInt(h.slice(1, 3), 16) }
const I = (n, v, sub, o = {}) => ({ n, v, sub, sel: false, gone: false, g: 0, h: 0, ...o })
const SECTIONS = [
  ['overview', 'Overview', 'scan'], 0, ['caches', 'Caches', '19.4 GB', 'gc'], ['projects', 'Projects', '25.0 GB', 'modules'], ['files', 'Files', '17.4 GB', 'big'], ['map', 'Disk map', '274 GB', 'map'], ['apps', 'Apps', '9.2 GB', 'apps'], 1, ['ai', 'AI', '16.8 GB', 'ai'], ['startup', 'Startup', '7 on', 'daemons'], ['security', 'Security', '5 of 6', 'guard'], ['tweaks', 'Tweaks', '9 on', 'flags'], 2, ['autopilot', 'Autopilot', '2 on', 'cron'], ['history', 'History', '5', 'log']]
const PROJECTS = [['storefront-v1', 5.2, 14, 1], ['mobile-app', 4.1, 0], ['landing-2024', 3.6, 11, 1], ['design-system', 3.1, 2], ['hackathon', 2.7, 9, 1], ['admin-panel', 2.2, 3], ['api-gateway', 1.8, 8, 1], ['docs-site', 1.4, 5], ['playground', .9, 7]].map(([n, v, m, s], k) => I(n, v, m ? `${m} months ago` : 'This week', { age: m, sel: !!s, k }))
// The seven cloths on the Overview. Each band is one item. Tomato bands are the ones that go.
const CLOTHS = [['Security', 'security', [1, 1, 1, 1, 1, 1], [1]], ['Startup', 'startup', Array(7).fill(1), []], ['Apps', 'apps', [3.1, 2.4, 1.6, 1.2, .6, .3], [1]], ['Files', 'files', [4.7, 3.2, 2.5, 2.5, 1.9, 1.2, .7, .7], [0, 3, 6]], ['AI', 'ai', [7.4, 4.6, 2.9, 1.9], [0]], ['Caches', 'caches', [4.8, 3.9, 3.4, 2.6, 2.2, 1.4, 1.1], [0, 2, 3, 4, 6]], ['Projects', 'projects', null, null]].map(([n, id, vs, sel], k) => {
  const items = id === 'projects' ? PROJECTS : vs.map((v, i) => I(n + ' ' + (i + 1), v, '', { sel: sel.includes(i), k: i })), count = id === 'security' || id === 'startup'
  return { n, id, k, items, count, m: { a: 0, va: 0 } }
})
const V = { page: 'overview', moving: false, hot: null, freed: 0, ball: 0, tab: 0, dry: false, sound: true, busy: false, t: 0, hero: { row: 'overview', x: 0, y: 0, hop: null, mood: 0 } }
const chosen = () => V.page === 'projects' ? PROJECTS.filter(i => i.sel && !i.gone) : CLOTHS.filter(c => !c.count).flatMap(c => c.items).filter(i => i.sel && !i.gone)

// ---- Sound: tiny square-wave blips, only after you click something.
let ac; function blip(f, len = .07, to = f, vol = .035, type = 'square') { if (!V.sound || !navigator.userActivation?.hasBeenActive) return; ac ??= new AudioContext(); const o = ac.createOscillator(), g = ac.createGain(), t = ac.currentTime; o.type = type; o.frequency.setValueAtTime(f, t); o.frequency.exponentialRampToValueAtTime(to, t + len); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.0001, t + len); o.connect(g).connect(ac.destination); o.start(); o.stop(t + len) }

// ---- Pixel icons for the sidebar, 9 by 9.
const ICONS = { overview: '....#....|...###...|..#####..|.#######.|..#...#..|..#.#.#..|..#.#.#..|..#####..|.........', caches: '...###...|#########|.#.....#.|.#.#.#.#.|.#.#.#.#.|.#.#.#.#.|.#.....#.|..#####..|.........', projects: '###......|#..#####.|#.......#|#########|#.......#|#.......#|#.......#|#########|.........', files: '#####....|#...##...|#...###..|#.....#..|#.....#..|#.....#..|#.....#..|#######..|.........', map: '###.###..|#.#.#.#..|###.###..|.........|###.###..|#.#.#.#..|###.###..|.........|.........', apps: '###.###..|###.###..|###.###..|.........|###.###..|###.###..|###.###..|.........|.........', ai: '....#....|....#....|...###...|#########|...###...|....#....|....#....|.........|.........', startup: '....#....|.#..#..#.|#...#...#|#...#...#|#.......#|#.......#|.#.....#.|..#####..|.........', security: '.#######.|.#.....#.|.#.....#.|.#.....#.|..#...#..|..#...#..|...#.#...|....#....|.........', tweaks: '#########|.....#...|.........|#########|..#......|.........|#########|......#..|.........', autopilot: '..#####..|.#.....#.|#...#...#|#...#...#|#...###.#|#.......#|.#.....#.|..#####..|.........', history: '..#####..|.#.....#.|#...#...#|###.#...#|.#..##..#|#.......#|.#.....#.|..#####..|.........' }
const icon = id => `<svg width="18" height="18" viewBox="0 0 9 9" shape-rendering="crispEdges" fill="currentColor">${ICONS[id].split('|').flatMap((r, y) => [...r].map((c, x) => c === '#' ? `<rect x="${x}" y="${y}" width="1" height="1"/>` : '')).join('')}</svg>`
const nav = $('nav'), GROUPS = ['Free up space', 'Control this Mac', 'Background']
for (const s of SECTIONS) { if (typeof s === 'number') { nav.insertAdjacentHTML('beforeend', `<div class="grp mono">${GROUPS[s]}</div>`); continue } const [id, name, v] = s, b = document.createElement('button'); b.className = 'nav'; b.dataset.id = id; b.innerHTML = `${icon(id)}<span>${name}</span><em>${v}</em>`; b.onclick = () => go(id); nav.append(b) }
$('.cells').innerHTML = Array.from({ length: 20 }, () => '<i></i>').join('')

// ---- The hero: a little soapberry. It hops along the sidebar to the page you pick.
const HERO = ['.....gg.....', '....gg......', '...oooooo...', '..oaaaaaao..', '.oassaaaaao.', '.oaWKaaWKao.', '.oaWKaaWKao.', '.oaaaaaaaao.', '.oaaakkaaao.', '..oaaaaaao..', '...oooooo...', '...ko..ko...', '............']
const hctx = $('#hero').getContext('2d'), lctx = $('#logo').getContext('2d')
function sprite(q, blink, cheer, dx = 0) { q.clearRect(0, 0, 13, 13); HERO.forEach((r, y) => [...r].forEach((c, x) => { if (c === '.') return; let k = { g: C.forest, o: C.ink, a: C.go, s: C.paper3, W: C.paper3, K: C.ink, k: C.ink }[c]; if (blink && (c === 'W' || c === 'K')) k = y === 6 ? C.ink : C.go; if (cheer && c === 'k') k = C.paper3; if (y > 10 && cheer) return; q.fillStyle = k; q.fillRect(x + dx, y - (cheer ? 1 : 0), 1, 1) })) }
sprite(lctx, false, false)
const rowY = id => { const b = $(`.nav[data-id=${id}]`); return b.offsetTop - 4 }
function hop(to) {
  const h = V.hero, rows = $$('.nav').map(b => b.dataset.id), a = rows.indexOf(h.row), b = rows.indexOf(to), dir = Math.sign(b - a), stops = []
  for (let i = a + dir; dir && (dir > 0 ? i <= b : i >= b); i += dir) stops.push(rows[i])
  const path = stops.length > 5 ? stops.filter((_, k) => k % Math.ceil(stops.length / 5) === 0 || k === stops.length - 1) : stops
  return new Promise(done => { let k = 0; const next = () => { if (k >= path.length) { h.row = to; h.hop = null; done(); return } const from = h.y, y1 = rowY(path[k]); h.hop = { from, to: y1, t0: performance.now(), len: still ? 1 : 105 }; blip(330 + k * 70, .05, 520 + k * 70); setTimeout(() => { h.y = y1; k++; next() }, still ? 0 : 110) }; next() })
}

// ---- Pixel canvas
const W = 140, H = 179, px = $('#px'), pq = px.getContext('2d'), img = pq.createImageData(W, H), buf = new Uint32Array(img.data.buffer), obj = new Uint8Array(W * H)
const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5], dith = (x, y, k) => k * 16 > BAYER[(y & 3) * 4 + (x & 3)]
const P = (x, y, c, o = 1) => { x |= 0; y |= 0; if (x < 0 || y < 0 || x >= W || y >= H) return; buf[y * W + x] = U[c]; obj[y * W + x] = o }
const rect = (x, y, w, h, c, o) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) P(x + i, y + j, c, o) }
const line = (x0, y0, x1, y1, c, o = 1) => { x0 |= 0; y0 |= 0; x1 |= 0; y1 |= 0; const dx = Math.abs(x1 - x0), dy = -Math.abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1; let e = dx + dy; for (; ;) { P(x0, y0, c, o); if (x0 === x1 && y0 === y1) break; const e2 = 2 * e; if (e2 >= dy) { e += dy; x0 += sx } if (e2 <= dx) { e += dx; y0 += sy } } }
const disc = (cx, cy, r, c, o, ry = r) => { for (let y = -ry; y <= ry; y++) for (let x = -r; x <= r; x++) if ((x * x) / (r * r + .5) + (y * y) / (ry * ry + .5) <= 1) P(cx + x, cy + y, c, o) }
function sky(tint) { for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const k = y / H; buf[y * W + x] = U[(x + y) % 2 === 0 && (x & 1) === 0 && dith(x >> 1, y >> 1, .15 + k * .55) ? tint : 'paper']; obj[y * W + x] = 0 } }
function outline() { const o2 = obj.slice(); for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const i = y * W + x; if (o2[i]) continue; if ((x > 0 && o2[i - 1] === 1) || (x < W - 1 && o2[i + 1] === 1) || (y > 0 && o2[i - W] === 1) || (y < H - 1 && o2[i + W] === 1)) buf[i] = U.ink } }
function cloud(x, y, s) { x = ((x % 190) + 190) % 190 - 30; for (const [a, b, r] of [[0, 0, 4], [5, -2, 5], [10, 0, 4], [5, 2, 3]]) disc(x + a * s, y + b * s, r * s, 'paper3', 1) }
function island(cx, cy, rx, ry, t) {
  disc(cx, cy + 3, rx + 8, 'teal', 1, ry + 7); for (let k = 0; k < 26; k++) { const a = k / 26 * 6.28 + t * .05, r = rx + 4 + Math.sin(k * 3) * 2; if (Math.sin(a) > -.3) rect(cx + Math.cos(a) * r, cy + 3 + Math.sin(a) * (ry + 4), 2 + (k % 2), 1, 'teal2', 2) }
  for (let y = 0; y <= 7; y++) for (let x = -rx; x <= rx; x++) { const top = ry * Math.sqrt(1 - (x / rx) ** 2); if (top > 0) P(cx + x, cy + top * .4 + y, dith(x, y, y / 8) ? 'brown2' : 'brown', 1) }
  for (let y = -ry; y <= ry; y++) for (let x = -rx; x <= rx; x++) if (x * x / (rx * rx) + y * y / (ry * ry) <= 1) P(cx + x, cy + y, dith(x + 7, y, .35 + .3 * Math.sin(x * .7 + y * 1.3)) ? 'forest' : 'leaf', 1)
}

// ---- Overview: seven tibeb cloths on a rod between two posts
const STAY = ['teal', 'forest', 'mustard', 'brown']
function cloth(c, x0, t) {
  const w = 13, scale = 84 / 25, head = 5, m = c.m; let rows = []
  c.items.forEach((i, n) => { const h = c.count ? 4 : Math.max(3, Math.round(i.v * scale)); for (let y = 0; y < h; y++) rows.push({ i, y, h, n }) })
  m.va = (m.va - m.a * .01 + (still ? 0 : Math.sin(t * 1.2 + c.k) * .006)) * .95; m.a += m.va
  const len = head + rows.length; let y = 44
  const sway = r => Math.round((m.a * 8 + (still ? 0 : Math.sin(t * 1.3 + c.k * .9 - r / 18) * 1.3)) * (r / Math.max(40, len)) ** 1.4)
  for (let r = 0; r < head; r++) rect(x0 + sway(r), y + r, w, 1, r === head - 1 ? 'ink' : 'paper3', 1)
  for (let x = 0; x < w; x += 2) P(x0 + x + sway(head - 1), y + head - 1, 'paper3', 1)
  let thread = null, ry = y + head
  for (const R of rows) {
    const i = R.i, L = R.h, k = cl(L * (1 - i.g) - (L - 1 - R.y)); if (i.g >= 1) continue
    const dx = sway(ry - y), col = i.sel ? 'go' : STAY[(R.n + c.k) % 4], edge = R.y === 0, mid = Math.abs(R.y - (L - 1) / 2) < 1
    const cols = Math.round(w * k); for (let x = 0; x < cols; x++) { let cc = edge ? (x % 2 ? 'ink' : 'paper3') : col; if (!edge && mid && Math.abs(x - 6) % 4 === 0) cc = 'paper3'; P(x0 + x + dx, ry, cc, 1) }
    if (k > 0 && k < 1) thread = { x: x0 + cols + dx, y: ry }; ry++
  }
  const dx = sway(ry - y); for (let x = 0; x < w; x += 2) for (let f = 0; f < 3; f++) P(x0 + x + dx + (f === 2 && !still ? Math.round(Math.sin(t * 2 + x)) : 0), ry + f, f ? 'paper3' : 'ink', 2)
  c.box = [x0, y, w, ry - y + 3]; return thread
}
function overview(t) {
  sky('desk'); cloud(t * 2 + 10, 20, 1); cloud(t * 1.4 + 120, 36, .8)
  island(70, 160, 54, 11, t)
  rect(5, 40, 3, 122, 'brown', 1); rect(132, 40, 3, 122, 'brown', 1); rect(3, 41, 134, 3, 'brown2', 1); P(6, 39, 'mustard'); P(133, 39, 'mustard')
  let th = null; CLOTHS.forEach((c, k) => { const t2 = cloth(c, 11 + k * 17.6, t); if (t2) th = t2 })
  const bx = 70, by = 156, r = Math.round(2 + Math.sqrt(V.ball) * 1.25)
  if (th) line(th.x, th.y, bx + r, by - r, 'go', 2)
  if (V.ball > .05 || th) { disc(bx, by, r, 'go', 1); for (let y = -r; y <= r; y++) for (let x = -r; x <= r; x++) if (x * x + y * y < r * r && (x + y + Math.round(t * (th ? 8 : 0))) % 3 === 0) P(bx + x, by + y, 'go2', 1) }
}

// ---- Projects: ferns from a mesob basket. Each branch is one project, its leaves are its packages.
const bits = []
function branch(i, k, t) {
  const slot = [0, 1, -1, 2, -2, 3, -3, 4, -4][k], ang = slot * .355 + Math.sin(t * .9 + k) * .025 * (still ? 0 : 1), L = (30 + 50 * Math.sqrt(i.v / 5.2)) * (1 - i.g) * i.grow, bx = 70, by = 112
  const at = u => [bx + Math.sin(ang) * L * u * 1.05 + slot * 3 * u * u, by - Math.cos(ang * .85) * L * u + Math.abs(slot) * 5 * u * u]
  const hot = V.hot === i, old = cl((i.age || 0) / 14)
  let p = at(0); for (let u = .05; u <= 1.001; u += .05) { const q = at(u); line(p[0], p[1], q[0], q[1], hot ? 'go2' : 'brown2', 2); line(p[0] + 1, p[1], q[0] + 1, q[1], hot ? 'go2' : 'brown', 2); p = q }
  const pairs = Math.round(3 + i.v * .9)
  for (let n = 0; n < pairs; n++) for (const s of [-1, 1]) {
    const id = n * 2 + (s > 0) + k * 50, u = .2 + .7 * (n + (s > 0) * .5) / pairs; if (old > .45 && ((id * 7919) % 100) / 100 < old * .38) continue
    const [x, y] = at(u), len = Math.max(2, Math.round((7 - 3 * u) * (.7 + .3 * Math.sqrt(i.v / 3)))), a = ang + s * 1.05, sw = still ? 0 : Math.sin(t * 2 + id) * .15
    const c = hot ? 'leaf2' : dith(x | 0, y | 0, old * .9) ? 'mustard' : n % 3 ? 'leaf' : 'forest'
    const lx = x + Math.sin(a + sw) * len, ly = y - Math.cos(a + sw) * len * .7 - len * .3; line(x, y, lx, ly, 'forest', 2); rect(lx - 1, ly - 1, 3, 2, c, 1); P(lx, ly - 2, c, 1)
  }
  const [tx, ty] = at(1); i.tip = [tx, ty]
  if (L > 3) { if (i.sel) { const f = still ? 0 : Math.round(Math.sin(t * 9 + k)); rect(tx - 1, ty - 4 - f, 3, 4 + f, 'go', 1); P(tx, ty - 5 - f, 'go', 1); P(tx, ty - 2, 'mustard', 2) } else { disc(tx, ty - 1, 1, 'teal', 1) } }
}
function basket(t) {
  for (let y = 0; y < 16; y++) { const w = Math.round(6 + y * .9); for (let x = -w; x <= w; x++) { const band = (y >> 2) % 4; let c = ['go', 'paper3', 'teal', 'mustard'][band]; if (y % 4 === 0) c = x % 2 ? 'ink' : 'paper3'; else if (band === 1 && Math.abs(x) % 4 === (y % 4)) c = 'go'; P(70 + x, 108 + y, c, 1) } }
  rect(56, 124, 29, 3, 'brown', 1); for (let y = 127; y < 138; y++) { const w = 12 - (y - 127) * .4; for (let x = -w; x <= w; x++) P(70 + x, y, dith(x | 0, y, .5) ? 'brown' : 'mustard', 1) }
}
function projects(t) {
  sky('sage'); cloud(t * 1.6 + 40, 22, 1); cloud(t * 2.2 + 150, 46, .7)
  island(70, 152, 62, 15, t)
  PROJECTS.forEach((i, k) => { i.grow = Math.min(1, (i.grow ?? 0) + (still ? 1 : .025 - k * .0015)); branch(i, k, t) })
  basket(t)
  for (const b of bits) { b.vx += .02; b.vy += .025; b.x += b.vx; b.y += b.vy; b.life -= .012; if (b.life > 0 && dith(b.x | 0, b.y | 0, b.life + .2)) P(b.x, b.y, b.c, 2) }
  for (let k = bits.length - 1; k >= 0; k--) if (bits[k].life <= 0) bits.splice(k, 1)
}
function blow(i) { const [tx, ty] = i.tip, k = i.k; for (let n = 0; n < 40 + i.v * 18; n++) { const u = Math.random(), x = 70 + (tx - 70) * u, y = 112 + (ty - 112) * u; bits.push({ x, y, vx: Math.random() * 1.2 - .2, vy: -Math.random() * 1.1, c: ['leaf', 'forest', 'mustard', 'leaf2'][n % 4], life: .7 + Math.random() * .6 }) } }

// ---- The game moment between pages: tibeb diamonds close over the stage, a page card stamps in, and opens again.
const iris = { k: 0 }
function diamonds() { if (iris.k <= 0) return; const s = 10; for (let gy = 0; gy <= H / s + 1; gy++) for (let gx = 0; gx <= W / s + 1; gx++) { const d = (gx / (W / s)) * .55 + Math.abs(gy / (H / s) - .5) * .5, r = cl(iris.k * 1.7 - d * .9) * 11.5; if (r < .5) continue; const cx = gx * s, cy = gy * s; for (let y = -12; y <= 12; y++) for (let x = -12; x <= 12; x++) { const m = Math.abs(x) + Math.abs(y); if (m > r) continue; const c = m > r - 2 ? 'ink' : m < r - 7 ? ((gx + gy) % 2 ? 'mustard' : 'teal') : m < r - 4 ? 'paper3' : 'go'; P(cx + x, cy + y, r > 10.5 && m > 9 ? 'ink' : c, 3) } } }

let last = performance.now()
function frame(now) {
  const dt = Math.min(.05, (now - last) / 1000); last = now; V.t += dt; const t = still ? 0 : V.t
  V.ball += (V.freed - V.ball) * .05
  if (V.page === 'overview') overview(t); else projects(t)
  outline(); diamonds(); pq.putImageData(img, 0, 0)
  // Hero
  const h = V.hero; let y = h.y, sq = 1; if (h.hop) { const u = cl((now - h.hop.t0) / h.hop.len); y = h.hop.from + (h.hop.to - h.hop.from) * u - Math.sin(u * Math.PI) * 16; sq = u < .15 || u > .9 ? .8 : 1.1 }
  const cheer = V.busy || h.mood > 0; h.mood -= dt; const bounce = cheer && !still ? -Math.abs(Math.sin(V.t * 10)) * 7 : 0
  const hero = $('#hero'); hero.style.transform = `translateY(${y + bounce}px) scaleY(${sq})`; sprite(hctx, (V.t % 3.2) < .12, cheer)
  // Free space cells
  const free = 63.7 + V.freed, cells = $$('.cells i'), used = Math.round((494 - free) / 494 * 20), gain = Math.round(V.freed / 494 * 20 + .4 * (V.freed > 0)); cells.forEach((c, k) => c.className = k < used ? 'f' : k < used + gain ? 'n' : ''); $('.freeN').textContent = `${gb(63.7 + V.ball)} GB free`
  const show = String(cl(1 - iris.k * 2.5)); $('.title').style.opacity = show; $('.badge').style.opacity = show
  tip(); requestAnimationFrame(frame)
}
function tip() {
  const e = $('.tag'), i = V.hot; if (!i || V.moving) { e.style.opacity = 0; return }
  let x, y, text, note
  if (i.box) { x = (i.box[0] + i.box[2] / 2) * 4; y = (i.box[1] + i.box[3]) * 4 + 10; text = i.n; note = i.count ? `${i.items.length} items` : `${gb(sum(i.items.filter(x => !x.gone)))} GB` } else if (i.tip) { x = i.tip[0] * 4; y = i.tip[1] * 4 - 54; text = i.n; note = `${gb(i.v)} GB` } else { e.style.opacity = 0; return }
  e.innerHTML = `${text}<em>${note}</em>`; e.style.opacity = 1; const w = e.offsetWidth; e.style.transform = `translate(${cl(x - w / 2, 8, 552 - w)}px,${y}px)`
}

// ---- Panels
const panel = $('#panel')
function paint(anim) {
  const l = chosen(), v = sum(l)
  $$('.nav').forEach(b => b.classList.toggle('on', b.dataset.id === V.page))
  const title = $('.title'), badge = $('.badge')
  if (V.page === 'overview') {
    title.innerHTML = l.length || V.busy ? `${gb(v + (V.busy ? 0 : 0))} GB<br>can go.` : 'All<br>clean.'; badge.innerHTML = `<b>${l.length}</b><span class="mono">items</span>`; badge.style.display = l.length ? '' : 'none'
    panel.innerHTML = `<div class="head"><h2 class="disp">Overview</h2><span class="chip mono"><i></i>Live</span></div>
      <div class="stats mono"><div><span>Free now</span><b class="disp go">${gb(63.7 + V.freed)}<small>GB</small></b></div><div><span>Can go</span><b class="disp">${gb(v)}<small>GB</small></b></div><div><span>Scanned</span><b class="disp">8<small>s ago</small></b></div></div>
      <p>Your tools rebuild every one of these. The tomato parts of the cloth are what goes.</p>
      <button class="btn disp go-btn" ${l.length && !V.busy ? '' : 'disabled'}>${V.busy ? 'Cleaning' : l.length ? `&#9654; ${V.dry ? 'Preview' : 'Clean'} ${gb(v)} GB` : 'Nothing to clean'} <kbd>Enter</kbd></button>
      <div class="tiles">${CLOTHS.slice().reverse().map(c => `<button class="tile" data-id="${c.id}">${icon(c.id)}<span>${c.n}</span><em>${c.count ? c.id === 'security' ? '5 of 6' : '7 on' : gb(sum(c.items.filter(i => !i.gone))) + ' GB'}</em></button>`).join('')}<button class="tile" data-id="map">${icon('map')}<span>Disk map</span><em>274 GB</em></button></div>
      <p class="hint mono">Space opens. Enter cleans.</p>`
  } else {
    title.innerHTML = 'Projects'; badge.innerHTML = `<b>${l.length}</b><span class="mono">chosen</span>`; badge.style.display = ''
    const tabs = [['All', 0], ['3+ months', 3], ['6+ months', 6]], list = PROJECTS.filter(i => (i.age || 0) >= tabs[V.tab][1]), old = Math.max(...PROJECTS.filter(i => !i.gone).map(i => i.age || 0))
    panel.innerHTML = `<div class="head"><h2 class="disp">Projects</h2><span class="chip mono">${PROJECTS.filter(i => !i.gone).length} found</span></div>
      <div class="stats mono"><div><span>Chosen</span><b class="disp go">${gb(v)}<small>GB</small></b></div><div><span>Oldest</span><b class="disp">${old}<small>months</small></b></div><div><span>Free</span><b class="disp">${gb(63.7 + V.freed)}<small>GB</small></b></div></div>
      <div class="tabs mono">${tabs.map(([n], k) => `<button class="${k === V.tab ? 'on' : ''}" data-k="${k}">${n}</button>`).join('')}</div>
      <ul>${list.map(i => `<li class="${i.gone ? 'gone' : ''}" data-n="${i.n}"><button role="checkbox" aria-checked="${i.sel}"><i class="box"></i><span><b>${i.n}</b><small>${i.sub}</small></span><em>${gb(i.v)} GB</em></button></li>`).join('')}</ul>
      <div class="row"><button class="btn disp go-btn" ${l.length && !V.busy ? '' : 'disabled'}>${V.busy ? 'Cleaning' : l.length ? `&#9654; ${V.dry ? 'Preview' : 'Clean'} ${gb(v)} GB` : 'Choose some'}</button>${l.length > 1 && !V.busy ? '<button class="btn alt disp clear">Clear</button>' : ''}</div>
      <p class="hint mono">Space chooses. Enter cleans. Esc goes back.</p>`
    $$('#panel li').forEach(li => { const i = PROJECTS.find(p => p.n === li.dataset.n); li.firstChild.onclick = () => toggle(i); li.onmouseenter = () => V.hot = i; li.onmouseleave = () => V.hot = null })
    $$('.tabs button').forEach(b => b.onclick = () => { V.tab = +b.dataset.k; blip(600, .03); paint() }); const c = $('.clear'); if (c) c.onclick = () => { PROJECTS.forEach(i => i.sel = false); blip(200, .1, 120); paint() }
  }
  $$('.tile').forEach(b => b.onclick = () => go(b.dataset.id)); const g = $('.go-btn'); if (g) g.onclick = clean
  if (anim) [...panel.children].forEach((e, k) => { e.classList.add('fade'); e.style.animationDelay = k * 45 + 'ms' })
  const q = n => n.includes(' ') ? `"${n}"` : n; $('footer code').innerHTML = (V.page === 'overview' ? `endod ${V.busy ? 'clean --all' : 'scan'}` : `endod modules${l.length ? ' rm ' + l.map(i => q(i.n)).join(' ') : ''}`) + '<span class="caret"></span>'
}
function toggle(i) { if (V.busy || i.gone) return; i.sel = !i.sel; blip(i.sel ? 660 : 330, .05, i.sel ? 990 : 220); paint() }
let tt; function toast(t) { const e = $('.toast'); e.textContent = t; e.classList.add('on'); clearTimeout(tt); tt = setTimeout(() => e.classList.remove('on'), 2200) }
function pop(text, x, y) { const e = document.createElement('div'); e.className = 'pop disp'; e.textContent = text; e.style.left = x + 'px'; e.style.top = y + 'px'; $('#stage').append(e); setTimeout(() => e.remove(), 1200) }
const wait = ms => new Promise(r => setTimeout(r, still ? 0 : ms))
async function clean() {
  const l = chosen().sort((a, b) => a.v - b.v); if (!l.length || V.busy) return; V.busy = true; paint(); let n = 0
  for (const i of l) {
    if (V.dry) { pop(`${gb(i.v)} GB`, 260, 300); blip(500, .06); await wait(260); continue }
    i.gone = true; if (V.page === 'projects') blow(i)
    const start = performance.now(), len = still ? 1 : 420 + i.v * 90
    while (i.g < 1) { await new Promise(r => requestAnimationFrame(r)); i.g = cl((performance.now() - start) / len) }
    V.freed += i.v; n += i.v; blip(880, .06, 1320, .04); const at = i.tip ? [i.tip[0] * 4 - 30, i.tip[1] * 4 - 30] : [250, 520]; pop(`+${gb(i.v)} GB`, ...at); i.sel = false; paint()
  }
  V.busy = false; V.hero.mood = 1.6; paint(); blip(523, .09); setTimeout(() => blip(659, .09), 100); setTimeout(() => blip(784, .16), 200)
  toast(V.dry ? `${gb(sum(l))} GB would go. Nothing changed.` : `${gb(n)} GB is free again`)
}
async function go(id) {
  if (V.moving || V.busy || id === V.page) return
  const real = id === 'overview' || id === 'projects', card = $('#card'), names = Object.fromEntries(SECTIONS.filter(s => typeof s !== 'number').map(s => [s[0], s[1]])), n = $$('.nav').findIndex(b => b.dataset.id === id) + 1
  V.moving = true; V.hot = null
  const cover = async (to, ms) => { const from = iris.k, t0 = performance.now(); while (true) { const u = cl((performance.now() - t0) / ms); iris.k = from + (to - from) * (u < .5 ? 2 * u * u : 1 - (-2 * u + 2) ** 2 / 2); if (u >= 1) break; await new Promise(r => requestAnimationFrame(r)) } }
  if (still) { await hop(id); if (real) { V.page = id; paint() } else toast(`${names[id]} is not in this sample`); V.moving = false; return }
  const moving = hop(id); await wait(80); blip(150, .25, 600, .03, 'triangle'); await cover(1, 380)
  $('span', card).textContent = real ? `Page ${String(n).padStart(2, '0')} of 12` : 'Not in this sample'
  $('b', card).textContent = names[id]; $('p', card).textContent = id === 'projects' ? `${PROJECTS.filter(i => !i.gone).length} projects. ${gb(sum(chosen().length ? chosen() : []))} GB chosen.` : id === 'overview' ? 'Everything on one cloth.' : 'Only Overview and Projects are in this sample. The rest come next.'
  card.animate([{ transform: 'translate(-50%,-50%) scale(1.6) rotate(-4deg)', opacity: 0 }, { transform: 'translate(-50%,-50%) scale(.94) rotate(1deg)', opacity: 1, offset: .7 }, { transform: 'translate(-50%,-50%) scale(1) rotate(0)', opacity: 1 }], { duration: 260, fill: 'forwards' }); blip(98, .12, 70, .06)
  if (real) { V.page = id; if (id === 'projects') PROJECTS.forEach(i => i.grow = 0); paint(true) }
  await moving; await wait(real ? 380 : 900)
  if (!real) { await hop(V.page); }
  card.animate([{ transform: 'translate(-50%,-50%) scale(1)' }, { transform: 'translate(-50%,120%) rotate(14deg)', opacity: 1 }], { duration: 340, easing: 'cubic-bezier(.5,0,.8,.4)', fill: 'forwards' }); blip(400, .2, 90, .03, 'triangle')
  await cover(0, 420); V.moving = false
}
$('.dry').onclick = e => { V.dry = !V.dry; e.currentTarget.setAttribute('aria-pressed', V.dry); paint() }
$('.snd').onclick = e => { V.sound = !V.sound; e.currentTarget.setAttribute('aria-pressed', V.sound) }
addEventListener('keydown', e => { if (e.key === 'Enter') clean(); else if (e.key === 'Escape') go('overview'); else if (e.key === ' ' && V.page === 'overview') { e.preventDefault(); go('projects') } else if (e.key === ' ' && V.hot && !V.hot.box) { e.preventDefault(); toggle(V.hot) } })
const hitStage = () => { const x = mouse[0] / 4, y = mouse[1] / 4; if (V.page === 'overview') return CLOTHS.find(c => c.box && x >= c.box[0] - 1 && x <= c.box[0] + c.box[2] + 1 && y >= c.box[1] && y <= c.box[1] + c.box[3]); return PROJECTS.filter(i => !i.gone && i.tip).find(i => Math.hypot(i.tip[0] - x, i.tip[1] - 2 - y) < 7) }
let mouse = [0, 0]; px.onpointermove = e => { const r = px.getBoundingClientRect(), s = r.width / 560; mouse = [(e.clientX - r.left) / s, (e.clientY - r.top) / s]; const h = hitStage(); V.hot = h || null; px.style.cursor = h ? 'pointer' : ''; $$('#panel li').forEach(li => li.classList.toggle('hot', h?.n === li.dataset.n)); if (h?.m && e.movementX) h.m.va += e.movementX * .004 }
px.onpointerleave = () => V.hot = null; px.onclick = () => { const h = hitStage(); if (!h) return; if (h.box) go(h.id === 'projects' ? 'projects' : h.id); else toggle(h) }
const fit = () => { const k = Math.min(innerWidth / 1230, (innerHeight - 30) / 790); $('#win').style.transform = `translate(-50%,-52%) scale(${k})` }; addEventListener('resize', fit); fit()
// #projects opens that page; ?t=2 skips ahead for pictures.
if (location.hash === '#projects') { V.page = 'projects' } V.hero.row = V.page; V.hero.y = rowY(V.page); paint()
const skip = +new URLSearchParams(location.search).get('t') || 0; if (skip) { for (let n = 0; n < skip * 60; n++) frame(last + 1000 / 60) } else requestAnimationFrame(frame)
if (new URLSearchParams(location.search).has('iris')) iris.k = +new URLSearchParams(location.search).get('iris')
if (skip) requestAnimationFrame(frame)
