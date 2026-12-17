// One drawing for each page. Each reads the same few numbers of an item, so the picture always shows what is true:
// a = chosen, g = being removed, o = on or fixed, h = pointed at, al = how visible, t = seconds.
const X = 600, Y = 78, W = 556, H = 588, TAU = Math.PI * 2
const rnd = n => { const x = Math.sin(n * 127.1 + 11.7) * 43758.5453; return x - Math.floor(x) }
const cl = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), mix = (a, b, k) => a + (b - a) * k
const DRESS = {
  white: { bg: '#f7f7f5', ink: '#16121f', dim: '#5c5768', go: '#dc2418', ongo: '#fff', stay: ['#1c36c9', '#0b6e45', '#1c36c9', '#e9a50c'], panel: '#ffffff', pin: '#16121f', out: '#d9d9d6' },
  green: { bg: '#3f5f1f', ink: '#fdf6e0', dim: '#d5dbb4', go: '#ff8a3c', ongo: '#1d0f05', stay: ['#e6b34d', '#d5dad2', '#e6b34d', '#a8bd5a'], panel: '#15110f', pin: '#fdf6e0', out: '#2e4716' },
  sand: { bg: '#d8c594', ink: '#1f130f', dim: '#57452e', go: '#f2603f', ongo: '#1f0a04', stay: ['#0a6b3e', '#17120f', '#0a6b3e', '#e8b81c'], panel: '#efe3c2', pin: '#1f130f', out: '#b9a571' },
}
const NIGHT = {
  white: { bg: '#16121f', ink: '#f7f5fb', dim: '#b3adc2', go: '#ff5142', ongo: '#200300', stay: ['#5872ff', '#2cae78', '#5872ff', '#ffc234'], pin: '#f7f5fb', out: '#0c0912' },
  green: { bg: '#1c2b0e', ink: '#fdf6e0', dim: '#b4bd90', out: '#111b08' },
  sand: { bg: '#2b2016', ink: '#f3e6c6', dim: '#c2ae86', go: '#ff7350', stay: ['#3bb37b', '#f3e6c6', '#3bb37b', '#f5ca3a'], panel: '#3b2d20', pin: '#f3e6c6', out: '#1a130c' },
}
const dress = (id, night) => night ? { ...DRESS[id], ...NIGHT[id] } : DRESS[id]
function diamond(g, x, y, r, c, sy = 1) { g.fillStyle = c; g.beginPath(); g.moveTo(x, y - r * sy); g.lineTo(x + r, y); g.lineTo(x, y + r * sy); g.lineTo(x - r, y); g.fill() }
function blend(a, b, k) { if (k < .01) return a; if (k > .99) return b; const p = s => [1, 3, 5].map(i => parseInt(s.slice(i, i + 2), 16)), x = p(a), y = p(b); return `rgb(${x.map((v, i) => Math.round(mix(v, y[i], k)))})` }
const tone = (D, i, k) => blend(D.stay[k % D.stay.length], D.go, i.a)

// ---- Cloth, used by Overview and Caches
const COLS = 91, C = 12, PLAIN = 11
const motifs = [
  (x, y, h) => { const m = (h - 1) / 2, p = Math.max(6, h + 1), a = Math.abs((x + p / 2) % p - p / 2) + Math.abs(y - m); return a <= m && a % 3 != 1 },
  (x, y, h) => (y + Math.abs(x % 8 - 4)) % 4 < 2,
  (x, y, h) => { const p = h > 6 ? 10 : 6, m = (h - 1) / 2, a = Math.abs((x + p / 2) % p - p / 2), b = Math.abs(y - m); return (a < 1 || b < 1 || a === Math.round(b)) && a + b < m + 2 },
  (x, y, h) => { const p = h + 3, m = (h - 1) / 2, a = (x + p) % p, b = Math.abs(y - m); return Math.abs(a - b) < 2 || (a > m + 1 && b < 1) },
]
// What color a stitch has. Every dress is woven in its own way.
function weave(D, s, i, k, x, y) {
  const c = i.sw && !i.on ? null : i.gonePast ? null : (i.sel && !i.ok ? D.go : D.stay[k % D.stay.length]), h = i.rows
  if (s.dress === 'white') {
    if (y === 0 || y === h - 1) return x % 2 ? '#fff' : '#16121f'
    if (h > 8 && Math.abs(y - (h - 1) / 2) < 3) { const a = Math.abs((x + 5) % 10 - 5) + Math.abs(y - Math.round((h - 1) / 2)); if (a === 2) return '#fff' }
    return c
  }
  if (s.dress === 'green') { if (!c) return (x + y) % 4 ? null : '#4b443c'; const m = motifs[k % 4](x, y, h); return m ? ((x + y) % 5 === 0 ? '#d7372b' : c) : null }
  const m = motifs[(k + 2) % 4](x, y, h); if (!c) return m && (x + y) % 2 ? '#cbb98c' : null
  return m ? c : (x % 10 === 5 && Math.abs(y - (h - 1) / 2) < 1 ? '#e8b81c' : null)
}
function cell(q, x, y, col, base) {
  q.fillStyle = base; q.fillRect(x * C, y * C, C, C); q.fillStyle = 'rgba(128,120,140,.13)'; q.fillRect(x * C, y * C + ((x + y) % 2 ? C - 2 : 0), C, 1.5)
  if (!col) return
  q.fillStyle = col; q.beginPath(); q.roundRect(x * C + .4, y * C + .4, C - .8, C - .8, 2.5); q.fill(); q.fillStyle = 'rgba(255,255,255,.2)'; for (let k = 0; k < 3; k++) q.fillRect(x * C + 1.5, y * C + 2 + k * 3.5, C - 3, 1)
}
function makeCloth(s, D) {
  const base = s.dress === 'green' ? '#15110f' : s.dress === 'sand' ? '#efe3c2' : '#ffffff', scale = 84 / 24.9
  const bytes = s.mode !== 'switch' && s.mode !== 'check', list = s.items.filter(i => !(s.id === 'ai' && i.sw) && i.tab !== 'Left behind')
  s.base = base; s.rows = Array.from({ length: PLAIN }, (_, k) => ({ src: k, h: 1 })); let r = PLAIN
  list.forEach((i, k) => { i.k = k; i.rows = bytes ? Math.max(4, Math.round(i.v * scale) - 1) : s.id === 'startup' ? 3 : 4; i.y0 = r; for (let y = 0; y <= i.rows; y++) s.rows.push({ src: r + y, i, n: y, h: 1 }); r += i.rows + 1 })
  s.cv = document.createElement('canvas'); s.cv.width = COLS * C; s.cv.height = r * C; s.q = s.cv.getContext('2d')
  for (let y = 0; y < r; y++) for (let x = 0; x < COLS; x++) cell(s.q, x, y, null, base)
  if (s.dress === 'white') for (let x = 0; x < COLS; x++) cell(s.q, x, PLAIN - 1, x % 2 ? null : '#16121f', base)
  for (const i of list) sew(s, D, i, 0, COLS)
}
function sew(s, D, i, a, b) { if (!i.rows) return; for (let x = Math.max(0, a | 0); x < Math.min(COLS, b); x++) for (let y = 0; y < i.rows; y++) cell(s.q, x, i.y0 + y, weave(D, s, i, i.k, Math.abs(x - 45), y), s.base) }
// Draws a hanging cloth and returns where a thread is being pulled out.
function hang(g, s, x, w, c, t, o) {
  const y0 = 74 + (o.dy || 0), m = s.m ??= { a: 0, va: 0, b: 0, vb: 0 }; let len = 0, thread = null
  for (const r of s.rows) len += r.h * c
  m.va = (m.va - m.a * .006) * .972; m.a += m.va; m.vb = (m.vb - m.b * .018) * .965; m.b += m.vb
  const sway = y => { const u = y / Math.max(80, len); return m.a * Math.pow(u, 1.5) + m.b * Math.sin(u * 4.2) * u + (o.still ? 0 : Math.sin(t * 1.15 + (o.k || 0) * .7 - u * 3.2) * 6 * u * Math.min(1, len / 420)) }
  g.fillStyle = 'rgba(20,10,30,.16)'; g.beginPath(); g.moveTo(x + 9, y0); for (let a = 0; a <= len; a += 20) g.lineTo(x + 9 + sway(a) * 1.2, y0 + a + 8); for (let a = len; a >= 0; a -= 20) g.lineTo(x + w + 9 + sway(a) * 1.2, y0 + a + 8); g.fill()
  let y = 0, prev = 0; const cols = w / c, sx = (COLS - cols) / 2 * C, total = s.rows.length
  s.rows.forEach((r, n) => {
    const i = r.i, p = i ? i.g : 0, L = i ? i.rows + 1 : 1, k = Math.min(cl(L * (1 - p) - (i ? r.n : 0)), cl((o.woven ?? 1) * (total + 6) - n)), want = (i && p >= 1) || (i && i.vis < .5) ? 0 : 1
    r.h += (want - r.h) * .16; const h = r.h * c; if (h < .12) return
    const dx = sway(y), yy = y0 + y, xx = x + dx - (i ? i.h * 10 : 0)
    if (k > 0) { g.globalAlpha = i ? Math.max(.3, i.al) : 1; g.drawImage(s.cv, sx, r.src * C, cols * C * k, C, xx, yy, w * k, h + .5); g.globalAlpha = 1 }
    if (p > 0 && k > 0 && k < 1) thread = { x: xx + w * k, y: yy + h / 2, c: s.go }
    const slope = (dx - prev) / Math.max(.5, h); if (k === 1 && Math.abs(slope) > .004) { g.fillStyle = slope > 0 ? `rgba(20,10,40,${Math.min(.2, slope * 1.2)})` : `rgba(255,255,255,${Math.min(.22, -slope)})`; g.fillRect(xx, yy, w, h + .5) }
    prev = dx; if (i) { i.px = xx + w / 2; i.py = yy - r.n * h + i.rows * h / 2; i.box = [xx, yy - r.n * h, w, i.rows * h] } y += h
  })
  if ((o.woven ?? 1) > .98) { const e = sway(len), f0 = (m.va + m.vb) * 4; g.strokeStyle = s.dress === 'green' ? '#a8bd5a' : s.dress === 'sand' ? '#17120f' : D0.ink === '#f7f5fb' ? '#fff' : '#16121f'; if (s.dress === 'sand' && D0.ink === '#f7f5fb') g.strokeStyle = '#efe3c2'; g.lineWidth = 1.6; g.beginPath(); for (let q = 3; q < w; q += 6) { const l = 16 + Math.sin(q * 2.3) * 3, f = (o.still ? 0 : Math.sin(t * 1.6 + q * .08) * 2) + f0; g.moveTo(x + q + e, y0 + len); g.quadraticCurveTo(x + q + e + f * .3, y0 + len + l * .6, x + q + e + f, y0 + len + l) } g.stroke() }
  s.len = len; return thread
}

let D0 = DRESS.white
const SCENES = {
  // Branches from the white dress. One branch is one project, its leaves are its packages. Cleaning blows the leaves away.
  projects(g, D, t, L) {
    const bx = X + W / 2, by = Y + H - 30
    g.strokeStyle = D.ink; g.lineCap = 'round'
    const order = [...L].sort((a, b) => b.v - a.v), slot = [0, 1, -1, 2, -2, 3, -3, 4, -4]
    order.forEach((i, n) => {
      let ang = (slot[n] ?? 0) * .265 * (1 + .02 * Math.sin(t * .7 + n)), len = Math.min((210 + 290 * Math.sqrt(i.v / 5.2)) * (.96 + .04 * i.al) * i.grow, 250 / Math.max(.01, Math.abs(Math.sin(ang)))) , wind = Math.sin(t * .9 + n * 1.3) * 7 + i.h * 5, bend = Math.sin(ang) * 60
      const at = u => { const s = u * len, w = wind * u * u; return [bx + Math.sin(ang) * s * 1.02 + bend * u * u + w, by - Math.cos(ang * .86) * s + Math.abs(ang) * 34 * u * u] }
      g.globalAlpha = i.al * (1 - cl((i.g - .75) * 4)); g.lineWidth = 2.2 + i.h; g.strokeStyle = D.ink; g.beginPath(); g.moveTo(bx, by); for (let u = .1; u <= 1.001; u += .1) g.lineTo(...at(u)); g.stroke()
      const pairs = Math.round(6 + i.v * 2.6), old = cl((i.age || 0) / 14), lc = blend(D.ink, D.go, i.a * .9)
      for (let q = 0; q < pairs; q++) for (const side of [-1, 1]) {
        const u = .3 + .66 * q / pairs, [x, y] = at(u), id = q * 2 + (side > 0) + n * 40, size = (17 - 7 * u) * (.8 + .2 * Math.sqrt(i.v / 3))
        if (old > .4 && rnd(id) < old * .35) continue // Old projects have lost some leaves.
        const f = cl(i.g * 2.2 - rnd(id) * .9 - (1 - u) * .3), fx = f * f * (260 + 240 * rnd(id + 1)), fy = -f * 70 * rnd(id + 2) + f * f * 120 * rnd(id + 3), a = ang + side * (.85 + .25 * old) + Math.sin(t * 1.4 + id) * .05 + f * 9 * (rnd(id) - .3)
        g.save(); g.translate(x + fx, y + fy + Math.sin(f * 12 + id) * 10 * f); g.rotate(a); g.globalAlpha = i.al * (1 - f * f); g.fillStyle = lc; g.beginPath(); g.moveTo(0, 0); g.quadraticCurveTo(-size * .34, -size * .6, 0, -size * 1.25); g.quadraticCurveTo(size * .34, -size * .6, 0, 0); g.fill(); g.restore()
      }
      // The flame at the tip says if it goes.
      const [tx, ty] = at(1.0), fl = 1 + Math.sin(t * 6 + n * 2) * .1 * i.a, r = (11 + i.a * 5 + i.h * 4) * (1 - i.g); g.globalAlpha = i.al
      const drop = (r, c) => { g.fillStyle = c; g.beginPath(); g.moveTo(tx, ty - r * 2.1 * fl); g.quadraticCurveTo(tx + r, ty - r * .5, tx, ty + r * .55); g.quadraticCurveTo(tx - r, ty - r * .5, tx, ty - r * 2.1 * fl); g.fill() }
      if (r > .5) { drop(r + 2.5, D.ink); drop(r, tone(D, i, n)); drop(r * .42, '#ffd24a') }
      i.px = tx; i.py = ty - 34; i.hitR = 34; i.hx = tx; i.hy = ty - 8; i.seg = [at(.35), at(.6), at(.8)]; g.globalAlpha = 1
    })
    const base = [['#1c36c9', -2], ['#0b6e45', -1], ['#dc2418', 0], ['#0b6e45', 1], ['#1c36c9', 2]]
    for (const [c, k] of base) { diamond(g, bx + k * 46, by + 8, 25, D.ink, .8); diamond(g, bx + k * 46, by + 8, 19, c, .8); diamond(g, bx + k * 46, by + 8, 8, '#fff', .8) }
  },
  // Spirals from the hem of the white dress. A file unwinds when it goes. Copies are tied together.
  files(g, D, t, L) {
    if (L.key !== L.length) { L.key = L.length; const top = Math.sqrt(Math.max(...L.map(i => i.v))); let k = .34, p; for (; ; k *= .96) { p = pack(L.map(i => k * Math.max(.34, Math.sqrt(i.v) / top))); const m = Math.max(...p.map(q => Math.hypot(q.x, q.y) + q.r)); if (m < 1) break } L.forEach((i, n) => Object.assign(i, { tx: X + W / 2 + p[n].x * 282, ty: Y + H / 2 + p[n].y * 282, r: p[n].r * 282 })) }
    for (const i of L) { const j = L.find(j => j !== i && i.twin && j.twin === i.twin); if (j && i.v && L.indexOf(i) < L.indexOf(j)) { g.globalAlpha = Math.min(i.al, j.al) * (1 - Math.max(i.g, j.g)); g.strokeStyle = D.go; g.lineWidth = 3; g.setLineDash([7, 6]); g.lineDashOffset = -t * 14; g.beginPath(); g.moveTo(i.tx, i.ty); g.quadraticCurveTo((i.tx + j.tx) / 2 + 30, (i.ty + j.ty) / 2 + 40, j.tx, j.ty); g.stroke(); g.setLineDash([]) } }
    L.forEach((i, n) => {
      const r = i.r * .93 * i.grow * (1 + i.h * .05), x = i.tx, y = i.ty + Math.sin(t * .8 + n * 2) * 3, e = 1 - i.g; i.px = x; i.py = y; i.hx = x; i.hy = y; i.hitR = r; if (i.g >= 1) return
      g.save(); g.translate(x, y); g.globalAlpha = i.al; g.rotate(Math.sin(t * .4 + n) * .05 + i.g * 5)
      const s = r * e; g.fillStyle = D.pin; g.beginPath(); g.roundRect(-s, -s, s * 2, s * 2, s * .42); g.fill(); g.fillStyle = blend(['#5a1a50', '#0b6e45', '#1c36c9', '#17121f'][n % 4], D.go, i.a); g.beginPath(); g.roundRect(-s + 4, -s + 4, Math.max(0, s * 2 - 8), Math.max(0, s * 2 - 8), s * .36); g.fill()
      g.strokeStyle = i.a > .5 ? '#fff' : '#ffd24a'; g.lineWidth = Math.max(2.5, r * .085); g.beginPath(); const turns = 3.1 * e; for (let a = 0; a < turns * TAU; a += .16) { const q = r * .74 * a / (3.1 * TAU); g.lineTo(Math.cos(a + t * (.15 + i.h)) * q, Math.sin(a + t * (.15 + i.h)) * q) } g.stroke(); g.restore()
      if (i.g > 0) { g.strokeStyle = D.go; g.lineWidth = 3; g.beginPath(); g.moveTo(x, y); for (let u = 0; u <= 1; u += .05) g.lineTo(x + Math.sin(u * 14 + t * 8) * 22 * (1 - i.g), y + u * (Y + H + 60 - y) * cl(i.g * 2)); g.stroke() }
      for (const [a, b] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) if (s > 22) diamond(g, x + a * (s + 5) * .82, y + b * (s + 5) * .82, 4, D.pin)
    })
  },
  // Star crosses from the sand dress. The buds around one are its files. Uninstalling folds it up petal by petal.
  apps(g, D, t, L) {
    const spot = [[.31, .29, 1], [.75, .25, .82], [.3, .74, .78], [.72, .66, .74], [.52, .5, .48], [.93, .47, .44], [.53, .91, .42]]
    L.forEach((i, n) => {
      const [a, b, k] = i.g0 === undefined ? spot[n % 7] : spot[n % 7], x = X + a * W, y = Y + b * H, f = i.focus || 0, r = 98 * k * i.grow * (1 + i.h * .07 + f * .12), turn = Math.sin(t * .35 + n) * .06; i.px = x; i.py = y; i.hx = x; i.hy = y; i.hitR = r * 1.05; if (i.g >= 1) return
      g.save(); g.translate(x, y); g.rotate(turn); g.globalAlpha = i.al
      for (let p = 0; p < 8; p++) {
        const gone = cl(i.g * 9 - p), big = p % 2 ? .66 : 1, R = r * big, w = R * .27; if (gone >= 1) continue
        g.save(); g.rotate(p * TAU / 8); g.translate(0, gone * gone * 160); g.rotate(gone * 2.4); g.scale(1 - gone, 1); g.globalAlpha = i.al * (1 - gone)
        const c = p % 2 ? D.stay[3] : tone(D, i, 0), tip = (d, c) => { g.fillStyle = c; g.beginPath(); g.moveTo(0, -R - d); g.lineTo(w + d, -R * .46); g.lineTo(0, 0); g.lineTo(-w - d, -R * .46); g.fill() }
        tip(3, D.pin); tip(0, c); g.fillStyle = 'rgba(0,0,0,.2)'; g.beginPath(); g.moveTo(0, -R); g.lineTo(w, -R * .46); g.lineTo(0, 0); g.fill(); g.restore()
      }
      const e = 1 - cl(i.g * 1.3); g.globalAlpha = i.al * e; diamond(g, 0, 0, r * .24, D.pin); diamond(g, 0, 0, r * .18, D.stay[3]); diamond(g, 0, 0, r * .08, D.go)
      i.p?.forEach((p, q) => { if (!q) return; const an = (q - .5) * TAU / 8 + t * .04, d = r * (1.02 + (p.on ? 0 : .12)) + Math.sin(t * 1.3 + q) * 2, s = (5 + r * .045) * (1 + (p.h || 0)); g.globalAlpha = i.al * e * (p.on ? 1 : .35); const X1 = Math.cos(an) * d, Y1 = Math.sin(an) * d; for (const [u, v] of [[0, -1], [1, 0], [0, 1], [-1, 0]]) diamond(g, X1 + u * s, Y1 + v * s, s * .8, p.on ? tone(D, i, 0) : D.pin); diamond(g, X1, Y1, s * .6, D.stay[3]) })
      g.restore()
    })
  },
  // The long front panel of the sand dress. Every model owns some rows. Features send a wave through it while they're on.
  ai(g, D, t, L, S) {
    const models = L.filter(i => !i.sw), feats = L.filter(i => i.sw), S0 = 25, N = 12, total = models.reduce((a, i) => a + i.v, 0), R = 22, cx = X + W / 2 - 20
    let row = 0; const pw = feats.reduce((a, i) => a + i.o, 0) / Math.max(1, feats.length)
    g.fillStyle = D.pin; g.beginPath(); const hw = N * S0 / 2 + 12, top = Y - 4, bot = top + R * S0 + 4; g.moveTo(cx - hw, top); g.lineTo(cx + hw, top); g.lineTo(cx + hw, bot - 90); g.lineTo(cx, bot + 30); g.lineTo(cx - hw, bot - 90); g.fill()
    models.forEach((i, n) => {
      const rows = n === models.length - 1 ? R - row : Math.round(i.v / total * R); i.px = cx; i.py = top + (row + rows / 2) * S0; i.box = [cx - hw, top + row * S0, hw * 2, rows * S0]
      for (let y = row; y < row + rows; y++) for (let x = 0; x < N; x++) {
        const px = cx + (x - N / 2 + .5) * S0, py = top + 8 + (y + .5) * S0; if (Math.abs(px - cx) > hw - 14 - Math.max(0, (y - R + 5)) * 34) continue
        const id = x + y * 13, dead = cl(i.g * 2 - rnd(id)), k = i.grow * (1 - dead), wave = Math.max(0, Math.sin(Math.hypot(px - cx, py - top) * .03 - t * 2.4)) * pw, r = S0 * .56 * k * (1 + i.h * .08); if (r < .5) continue
        g.globalAlpha = i.al; const odd = (x + y) % 2; diamond(g, px, py, r, odd ? D.stay[3] : tone(D, i, 0)); diamond(g, px, py, r * .62, D.pin); diamond(g, px, py, r * (.26 + .26 * wave), blend(odd ? tone(D, i, 0) : D.stay[3], '#fff6d8', wave))
      }
      row += rows
    })
    g.globalAlpha = 1
    // Feature tassels hang on the side. They light up while the feature is on.
    feats.forEach((i, n) => { const x = cx + hw + 42, y = top + 40 + n * 100, sw = Math.sin(t * 1.2 + n) * 4; i.px = x; i.py = y + 28; i.hx = x; i.hy = y + 24; i.hitR = 44; g.globalAlpha = i.al * mix(.4, 1, i.o); g.strokeStyle = D.pin; g.lineWidth = 2; g.beginPath(); g.moveTo(cx + hw, y - 22); g.quadraticCurveTo(x, y - 34, x, y); g.stroke(); diamond(g, x, y, 19, D.pin); diamond(g, x, y, 14, blend('#8d8064', D.stay[0], i.o)); diamond(g, x, y, 6 + Math.sin(t * 3 + n) * 2 * i.o, D.stay[3]); g.strokeStyle = blend('#8d8064', D.go, i.o); g.lineWidth = 2.4; for (let q = -3; q <= 3; q++) { g.beginPath(); g.moveTo(x + q * 1.4, y + 18); g.quadraticCurveTo(x + q * 2.5, y + 34, x + q * 4 + sw, y + 54); g.stroke() } g.globalAlpha = 1 })
  },
  // Beads on the green dress. Each string is one startup item and its beads run while it's on. Off, the string goes slack.
  startup(g, D, t, L, S, dt) {
    g.fillStyle = D.panel; g.beginPath(); g.roundRect(X, Y, W, H, 6); g.fill(); edge(g, D)
    const gap = (H - 70) / L.length
    L.forEach((i, n) => {
      const y = Y + 35 + gap * (n + .5), x0 = X + 34, w = W - 68, sag = (1 - i.o) * gap * .42, c = blend('#6d665c', D.stay[n % 2 * 3], i.o), busy = { Always: 1, 'Every hour': .55, 'At login': .3, 'Every day': .16 }[i.sub] || .3
      i.ph = (i.ph || rnd(n)) + dt * i.o * busy * .34; i.px = X + W / 2; i.py = y - 22; i.box = [X, y - gap / 2, W, gap]
      const at = u => [x0 + u * w, y + Math.sin(u * Math.PI) * sag + Math.sin(u * 40 - t * 12 * busy) * 1.2 * i.o * i.h]
      g.globalAlpha = i.al; g.fillStyle = 'rgba(255,255,255,.07)'; if (i.h > .02) g.fillRect(X + 14, y - gap / 2 + 2, (W - 28) * i.h, gap - 4)
      g.strokeStyle = c; g.lineWidth = 1.5; g.beginPath(); for (let u = 0; u <= 1.001; u += .04) g.lineTo(...at(u)); g.stroke()
      for (let q = 0; q < 23; q++) { const u = ((q / 23 + i.ph) % 1), u2 = mix(.5 + (u - .5) * .34, u, i.o), [x, yy] = at(u2), r = q % 4 ? 5 : 12; if (q % 4) { g.fillStyle = blend('#57514a', q % 2 ? '#d5dad2' : D.stay[0], i.o); g.beginPath(); g.arc(x, yy, r * .8, 0, TAU); g.fill() } else { diamond(g, x, yy, r, blend('#6d665c', q % 8 ? D.go : '#d7372b', i.o)); diamond(g, x, yy, r * .45, D.panel) } }
      for (const x of [x0 - 8, x0 + w + 8]) { g.fillStyle = '#d5dad2'; g.beginPath(); g.arc(x, y, 6, 0, TAU); g.fill(); g.fillStyle = D.panel; g.beginPath(); g.arc(x, y, 2.4, 0, TAU); g.fill() }
      g.globalAlpha = 1
    })
  },
  // A silver pendant. Six parts for six checks. A loose part hangs on its thread until it's fixed.
  security(g, D, t, L) {
    const cx = X + W / 2, cy = Y + 318, R = 190
    g.strokeStyle = '#d5dad2'; for (const s of [-1, 1]) for (let u = 0; u < 1; u += .052) { const x = cx + s * mix(16, 226, u), y = mix(cy - R - 14, Y - 8, u * u * .4 + u * .6), r = 6 + (Math.round(u / .052) % 3 ? 0 : 3); g.fillStyle = Math.round(u / .052) % 3 ? '#d5dad2' : D.go; g.beginPath(); g.arc(x, y + Math.sin(t + u * 6) * 1.5, r, 0, TAU); g.fill() }
    g.fillStyle = D.panel; g.beginPath(); g.arc(cx, cy, R + 26, 0, TAU); g.fill()
    for (let k = 0; k < 48; k++) { const a = k / 48 * TAU, l = Math.max(0, Math.cos(a - t * .9)); g.fillStyle = blend('#8f958c', '#ffffff', l * l); g.beginPath(); g.arc(cx + Math.cos(a) * (R + 13), cy + Math.sin(a) * (R + 13), 5, 0, TAU); g.fill() }
    L.forEach((i, n) => {
      const a = -TAU / 4 + n * TAU / 6, loose = 1 - i.o, sw = Math.sin(t * 2.1) * .22 * loose; let x = cx + Math.cos(a) * 112, y = cy + Math.sin(a) * 112, rot = a + TAU / 4
      if (loose > .01) { const hx = x, hy = y - 50; y -= loose * 4; x += loose * 196 + Math.sin(t * 2.1) * 16 * loose; y -= loose * 30; rot += loose * .7 + sw; g.strokeStyle = D.go; g.lineWidth = 2.4; g.beginPath(); g.moveTo(hx, hy + 60); g.quadraticCurveTo(hx + 90, hy + 10, x - 6, y - 4); g.stroke() }
      g.save(); g.translate(x, y); g.rotate(rot); g.scale(1 + i.h * .08, 1 + i.h * .08); g.globalAlpha = i.al * i.grow
      const c = blend(D.go, '#d5dad2', i.o), kite = (s, c) => { g.fillStyle = c; g.beginPath(); g.moveTo(0, -66 * s); g.lineTo(50 * s, 6 * s); g.lineTo(0, 62 * s); g.lineTo(-50 * s, 6 * s); g.fill() }
      kite(1, c); kite(.8, D.panel); kite(.66, blend(D.go, n % 2 ? '#e6b34d' : '#d7372b', i.o)); kite(.4, D.panel); kite(.26, c); g.restore()
      i.px = x; i.py = y; i.hx = x; i.hy = y; i.hitR = 52; g.globalAlpha = 1
    })
    const all = L.every(i => i.ok), pulse = 1 + Math.sin(t * 2) * .05; diamond(g, cx, cy, 34 * pulse, '#d5dad2'); diamond(g, cx, cy, 25 * pulse, D.panel); diamond(g, cx, cy, 15 * pulse, all ? '#a8bd5a' : D.go)
    for (let k = -3; k <= 3; k++) { const x = cx + k * 30, y = cy + R + 22 - Math.abs(k) * 7, s = Math.sin(t * 1.5 + k) * 3; g.strokeStyle = '#d5dad2'; g.lineWidth = 1.5; g.beginPath(); g.moveTo(x, y); g.lineTo(x + s, y + 22); g.stroke(); diamond(g, x + s, y + 30, 8, '#d5dad2', 1.3) }
  },
  // Patches from the sleeve. A switch that's on is embroidered. Off, only the chalk outline is left.
  tweaks(g, D, t, L) {
    g.fillStyle = D.panel; g.beginPath(); g.roundRect(X, Y, W, H, 6); g.fill(); edge(g, D)
    const n4 = 4, cw = (W - 40) / n4, ch = (H - 44) / Math.ceil(L.length / n4)
    L.forEach((i, n) => {
      const x = X + 20 + cw * (n % n4 + .5), y = Y + 22 + ch * ((n / n4 | 0) + .5), r = Math.min(cw, ch) * .46 * (1 + i.h * .06), turn = Math.cos((1 - i.flip) * Math.PI * 2); i.px = x; i.py = y; i.box = [x - cw / 2, y - ch / 2, cw, ch]
      g.save(); g.translate(x, y); g.globalAlpha = i.al * i.grow; g.scale(Math.max(.05, Math.abs(turn)), 1); g.strokeStyle = '#8b8378'; g.lineWidth = 1.6; g.setLineDash([5, 5]); g.beginPath(); g.moveTo(0, -r); g.lineTo(r, 0); g.lineTo(0, r); g.lineTo(-r, 0); g.closePath(); g.stroke(); g.setLineDash([])
      const cs = [['#e6b34d', '#15110f', '#d7372b', '#15110f', '#e6b34d'], ['#ff8a3c', '#15110f', '#d5dad2', '#15110f', '#d7372b'], ['#a8bd5a', '#15110f', '#e6b34d', '#15110f', '#ff8a3c'], ['#d7372b', '#15110f', '#e6b34d', '#15110f', '#d5dad2']][(n + (n / 4 | 0)) % 4]
      cs.forEach((c, k) => { const q = cl(i.o * 1.6 - (4 - k) * .12); if (q > .01) diamond(g, 0, 0, r * (1 - k * .2) * q, c) })
      if (i.o > .5) for (const [a, b] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) diamond(g, a * r * .78, b * r * .78, 5 + Math.sin(t * 2 + n) * .8, '#d5dad2'); g.restore()
    })
  },
  // A loom that works by itself. The shuttle only flies while a job is on.
  autopilot(g, D, t, L, S, dt) {
    const on = L.filter(i => i.on).length, x0 = X + 30, w = W - 60, c = 9, cols = Math.floor(w / c), fell = Y + 250
    S.sp = mix(S.sp ?? 0, on ? .35 + on * .28 : 0, .03); S.row = (S.row ?? 30) + dt * S.sp * 1.6; const row = Math.floor(S.row), u = S.row - row, dir = row % 2
    g.fillStyle = '#6b3f1d'; g.beginPath(); g.roundRect(X, Y + 8, W, 22, 6); g.fill(); g.beginPath(); g.roundRect(X, Y + H - 26, W, 26, 8); g.fill()
    for (let k = 0; k < cols; k++) { const x = x0 + k * c + c / 2, up = (k + row) % 2 ? 1 : -1, open = Math.sin(u * Math.PI) * 13 * up; g.strokeStyle = k % 2 ? '#fdf6e0' : '#d5dbb4'; g.lineWidth = 1.5; g.beginPath(); g.moveTo(x, Y + 30); g.quadraticCurveTo(x + open * .5, (Y + fell) / 2 + open, x, fell); g.stroke() }
    const beat = Math.max(0, 1 - Math.abs(u - .97) * 14), by = Y + 108 + beat * 120 * cl(S.sp * 2); g.fillStyle = '#8c5626'; g.beginPath(); g.roundRect(X + 8, by, W - 16, 15, 5); g.fill()
    const n = Math.floor((Y + H - 26 - fell) / c); g.fillStyle = D.panel; g.fillRect(x0, fell, cols * c, n * c)
    for (let r = 0; r < n; r++) { const q = row - r - 1, band = Math.floor(q / 11), y = ((q % 11) + 11) % 11; for (let k = 0; k < cols; k++) { const a = Math.abs(k - (cols - 1) / 2) | 0; let col = y === 0 || y === 10 ? (a % 2 ? '#d5dad2' : null) : motifs[((band % 4) + 4) % 4](a, y - 1, 9) ? ['#e6b34d', '#ff8a3c', '#d7372b', '#a8bd5a'][((band % 4) + 4) % 4] : null; if (r === 0 && (dir ? k / cols < 1 - u : k / cols > u)) col = null; if (col) { g.fillStyle = col; g.beginPath(); g.roundRect(x0 + k * c + .5, fell + r * c + .5, c - 1, c - 1, 2); g.fill() } } }
    const p = dir ? 1 - u : u, sx = x0 + p * w, sy = fell - 16; g.strokeStyle = D.go; g.lineWidth = 2; g.beginPath(); g.moveTo(dir ? x0 + w : x0, fell); g.lineTo(sx, sy); g.stroke(); g.fillStyle = '#b5712f'; g.beginPath(); g.moveTo(sx - 44, sy); g.quadraticCurveTo(sx, sy - 18, sx + 44, sy); g.quadraticCurveTo(sx, sy + 18, sx - 44, sy); g.fill(); g.fillStyle = D.go; g.beginPath(); g.ellipse(sx, sy, 17, 5.5, 0, 0, TAU); g.fill()
    L.forEach((i, k) => { i.px = X + W / 2; i.py = -99; i.box = null })
  },
  // The hem. Every tassel is something that was removed. Putting it back pulls the thread up and weaves it in.
  history(g, D, t, L) {
    const n = L.length, w = W / n, top = Y + 10, bh = 132; g.fillStyle = D.panel; g.fillRect(X, top, W, bh); g.fillStyle = D.pin; g.fillRect(X, top, W, 5); g.fillRect(X, top + bh - 5, W, 5)
    L.forEach((i, k) => {
      const cx = X + w * (k + .5), b = i.o, c = 7.4; i.px = cx; i.py = top + bh + 64; i.hx = cx; i.hy = top + bh + 110; i.hitR = 60; i.box = [X + w * k, top, w, H - 20]; g.globalAlpha = i.al
      const cols = Math.floor(w / c), rows = 15, ox = X + w * k + (w - cols * c) / 2; for (let y = 0; y < rows; y++) for (let x = 0; x < cols; x++) { const a = Math.abs(x - (cols - 1) / 2) | 0, m = motifs[(k + 2) % 4](a, y, rows); if (!m) continue; const q = cl(b * (rows + 4) - (rows - y)); g.fillStyle = q > .5 ? (D.stay[k % 2 ? 3 : 0]) : 'rgba(90,70,40,.2)'; g.beginPath(); g.roundRect(ox + x * c + .4, top + 11 + y * c + .4, c - .8, c - .8, 2); g.fill() }
      const L0 = (110 + 215 * Math.sqrt(i.v / 9.8)) * (1 - b) * i.grow, y0 = top + bh, sway = Math.sin(t * 1.1 + k * .9) * 10 + i.h * 8, col = i.fixed ? D.pin : D.go; if (L0 > 6) {
        for (let q = 0; q < 15; q++) { const f = (q - 7) / 7; g.strokeStyle = q % 3 ? col : blend(col.length === 7 ? col : '#f2603f', '#000000', .28); g.lineWidth = 3.2; g.beginPath(); g.moveTo(cx + f * 30, y0); g.quadraticCurveTo(cx + f * 8, y0 + 24, cx + f * 6, y0 + 44); g.quadraticCurveTo(cx + f * 22 + sway * .3, y0 + 44 + L0 * .4, cx + f * 24 + sway + Math.sin(t * 2 + q) * 2, y0 + 44 + L0 * (.92 + rnd(q + k * 20) * .12)); g.stroke() }
        g.fillStyle = D.pin; g.beginPath(); g.roundRect(cx - 13, y0 + 36, 26, 15, 5); g.fill(); g.fillStyle = D.stay[3]; g.fillRect(cx - 12, y0 + 42, 24, 3)
      } g.globalAlpha = 1
    })
  },
}
function edge(g, D) { for (let y = Y + 12; y < Y + H - 6; y += 15) for (const x of [X + 9, X + W - 9]) diamond(g, x, y, 4.6, (y - Y) % 2 ? '#d5dad2' : '#e6b34d') }
function pack(rs) { const p = []; for (const r of rs) { let best; for (let d = 0; !best; d += .012) for (let k = 0; k < 60; k++) { const a = k / 60 * TAU + d * 9, x = Math.cos(a) * d, y = Math.sin(a) * d; if (p.every(q => Math.max(Math.abs(q.x - x), Math.abs(q.y - y)) > q.r + r + .03)) { best = { x, y, r }; break } } p.push(best) } return p }

// Patchwork for the disk map.
function squares(list, x, y, w, h) { const out = [], go = (l, x, y, w, h) => { if (!l.length) return; if (l.length === 1) return out.push({ e: l[0], x, y, w, h }); const tot = l.reduce((a, e) => a + e.v, 0); let a = 0, n = 0; while (n < l.length - 1 && (a + l[n].v / 2 < tot / 2 || !n)) a += l[n++].v; const k = a / tot; if (w > h) { go(l.slice(0, n), x, y, w * k, h); go(l.slice(n), x + w * k, y, w * (1 - k), h) } else { go(l.slice(0, n), x, y, w, h * k); go(l.slice(n), x, y + h * k, w, h * (1 - k)) } }; go(list, x, y, w, h); return out }
function patch(g, D, p, i, n, t) {
  const c = 8, x = p.x + 3, y = p.y + 3, w = p.w - 6, h = p.h - 6, cols = Math.floor(w / c), rows = Math.floor(h / c), ox = x + (w - cols * c) / 2, oy = y + (h - rows * c) / 2, main = i.lock ? '#8b7c5c' : tone(D, i, i.kids ? 0 : 1), bg = i.kids ? D.panel : blend(D.panel, D.stay[3], .25)
  g.globalAlpha = i.al; g.fillStyle = bg; g.beginPath(); g.roundRect(x - i.h * 2, y - i.h * 2, w + i.h * 4, h + i.h * 4, 4); g.fill(); g.fillStyle = main
  g.beginPath(); for (let a = 0; a < cols; a++) for (let b = 0; b < rows; b++) { const e = Math.min(a, b, cols - 1 - a, rows - 1 - b), ma = Math.abs(a - (cols - 1) / 2) | 0, mb = Math.abs(b - (rows - 1) / 2) | 0; let on; if (e === 0) on = (a + b) % 2; else if (e === 1) on = true; else if (e === 2) on = false; else on = n % 3 === 0 ? (ma + mb) % 6 < 2 : n % 3 === 1 ? (ma % 6 === mb % 6 || ma % 6 === 6 - mb % 6) : Math.max(ma % 8, mb % 8) % 3 === 0; if (on) g.rect(ox + a * c + .6, oy + b * c + .6, c - 1.2, c - 1.2) } g.fill()
  g.strokeStyle = D.pin; g.setLineDash([5, 4]); g.lineWidth = 1.5; g.strokeRect(x - 1.5, y - 1.5, w + 3, h + 3); g.setLineDash([])
  if (w > 66 && h > 44) { g.font = '700 13px -apple-system, system-ui'; const s = i.n, tw = Math.min(w - 20, Math.max(g.measureText(s).width, 44) + 20); g.fillStyle = i.a > .5 ? D.go : D.pin; g.beginPath(); g.roundRect(x + w / 2 - tw / 2, y + h / 2 - 20, tw, 40, 4); g.fill(); g.fillStyle = i.a > .5 ? D.ongo : D.bg; g.textAlign = 'center'; g.fillText(s, x + w / 2, y + h / 2 - 3, tw - 12); g.font = '500 12px -apple-system, system-ui'; g.fillText(`${i.v} GB`, x + w / 2, y + h / 2 + 13) }
  g.globalAlpha = 1; i.px = x + w / 2; i.py = y + h / 2; i.box = [p.x, p.y, p.w, p.h]
}
