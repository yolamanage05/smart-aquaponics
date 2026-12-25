const express = require('express'), crypto = require('crypto'), fs = require('fs'), path = require('path');
const PORT = process.env.PORT || 3000;
const KEY = process.env.DEVICE_KEY || 'smartcampus-dev-key';   // kunci yang dikirim ESP32
const SIM = process.env.SIMULATE !== '0';                      // SIMULATE=0 untuk perangkat asli
const UF = path.join(__dirname, 'data', 'users.json');
const app = express();
app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));

// ---------- Autentikasi (kata sandi disimpan sebagai hash scrypt) ----------
const hash = (pw, salt = crypto.randomBytes(16).toString('hex')) => salt + ':' + crypto.scryptSync(pw, salt, 32).toString('hex');
const verify = (pw, h) => { const [s, k] = h.split(':'); return crypto.timingSafeEqual(Buffer.from(k, 'hex'), crypto.scryptSync(pw, s, 32)); };
fs.mkdirSync(path.dirname(UF), { recursive: true });
if (!fs.existsSync(UF)) fs.writeFileSync(UF, JSON.stringify([{ username: 'admin', password: hash(process.env.ADMIN_PASSWORD || 'admin123') }]));
const sessions = new Map();
const auth = (req, res, next) => { const t = (req.get('authorization') || '').slice(7); if (!sessions.has(t)) return res.sendStatus(401); req.token = t; next(); };
const fails = new Map();
app.post('/api/login', (req, res) => {
  const ip = (process.env.TRUST_PROXY && req.headers['x-forwarded-for']) || req.socket.remoteAddress, f = fails.get(ip);
  if (f && f.n >= 5 && Date.now() - f.t < 60000) return res.status(429).json({ error: 'Terlalu banyak percobaan. Tunggu 1 menit.' });
  const { username, password } = req.body || {};
  const u = JSON.parse(fs.readFileSync(UF)).find(x => x.username === username);
  if (!u || typeof password !== 'string' || !verify(password, u.password)) { fails.set(ip, { n: f && Date.now() - f.t < 60000 ? f.n + 1 : 1, t: Date.now() }); return res.status(401).json({ error: 'Username atau password salah' }); }
  fails.delete(ip);
  const t = crypto.randomBytes(24).toString('hex'); sessions.set(t, username); res.json({ token: t });
});
app.post('/api/logout', auth, (req, res) => { sessions.delete(req.token); res.json({ ok: 1 }); });

// ---------- Model perangkat (1 entri per subsistem) ----------
const D = {
  irrigation:  { name: 'Smart Irrigation',       mode: 'AUTO', data: { soil: 50, pump: 'OFF' },         cfg: { soilOn: 35, soilOff: 60 } },
  feeder:      { name: 'Smart Fish Feeder',      mode: 'AUTO', data: { feedPct: 80, feeder: 'OFF' },    cfg: { hour1: 8, hour2: 17, lowPct: 20 } },
  aquaculture: { name: 'Smart Aquaculture',      mode: 'AUTO', data: { turbidity: 25, filter: 'OFF' },  cfg: { filterOn: 50, filterOff: 30 } },
  waterlevel:  { name: 'Water Level Controller', mode: 'AUTO', data: { level: 70, pump: 'OFF' },        cfg: { pumpOn: 40, pumpOff: 80 } },
};
for (const d of Object.values(D)) Object.assign(d, { lastSeen: 0, pending: [], history: [] });
const online = d => Date.now() - d.lastSeen < 15000;

// ---------- Notifikasi kondisi tidak normal ----------
const alerts = [], active = new Set();
const flag = (k, cond, msg, level = 'warn') => {
  if (cond) { if (!active.has(k)) { active.add(k); alerts.unshift({ t: Date.now(), level, msg }); alerts.length = Math.min(alerts.length, 50); notify(); fcm?.send({ topic: 'alerts', notification: { title: 'Smart Aquaponics', body: msg }, android: { priority: 'high' } }).catch(e => console.error('FCM:', e.message)); } }
  else active.delete(k);
};
let fcm, wss, queued;
const notify = () => { if (queued) return; queued = setTimeout(() => { queued = null; wss?.clients.forEach(c => sessions.has(c.token) ? c.send('update') : c.close()); }, 500); };
function check(id) {
  const d = D[id], x = d.data, c = d.cfg;
  flag(id + 'off', d.lastSeen > 0 && !online(d), `${d.name}: perangkat offline`, 'bad');
  if (id === 'irrigation') flag('il', x.soil < c.soilOn, `Tanah kering (${x.soil}%)`);
  if (id === 'feeder') flag('fl', x.feedPct <= c.lowPct, `Pakan hampir habis (${x.feedPct}%)`);
  if (id === 'aquaculture') flag('at', x.turbidity >= c.filterOn, `Air kolam keruh (${x.turbidity} NTU)`, 'bad');
  if (id === 'waterlevel') flag('wl', x.level < c.pumpOn, `Ketinggian air rendah (${x.level}%)`, 'bad');
}

// ---------- Rule engine (mode AUTO) ----------
const hyst = (cur, on, off) => on ? 'ON' : off ? 'OFF' : cur;
const RULES = {
  irrigation:  ['pump',   (x, c) => hyst(x.pump, x.soil < c.soilOn, x.soil >= c.soilOff)],
  aquaculture: ['filter', (x, c) => hyst(x.filter, x.turbidity >= c.filterOn, x.turbidity <= c.filterOff)],
  waterlevel:  ['pump',   (x, c) => hyst(x.pump, x.level < c.pumpOn, x.level >= c.pumpOff)],
};
function send(id, key, value) {
  const d = D[id];
  if (d.viaMqtt && mq?.connected) mq.publish(`aqua/${id}/cmd`, JSON.stringify({ key, value }), { qos: 1 });
  else d.pending = [...d.pending.filter(c => c.key !== key), { key, value }];
}
function rules(id) {
  const d = D[id], r = RULES[id]; if (!r || d.mode !== 'AUTO') return;
  const want = r[1](d.data, d.cfg); if (want !== d.data[r[0]]) send(id, r[0], want);
}

// ---------- Scheduler pakan (WIB) ----------
let fed = '';
setInterval(() => {
  const d = D.feeder, now = new Date(Date.now() + 7 * 3600e3), h = now.getUTCHours(), slot = now.toISOString().slice(0, 13);
  if (d.mode === 'AUTO' && slot !== fed && now.getUTCMinutes() === 0 && [d.cfg.hour1, d.cfg.hour2].includes(h)) { fed = slot; send('feeder', 'feeder', 'ON'); }
}, 10000);
setInterval(() => Object.keys(D).forEach(check), 5000);

// ---------- Data masuk dari ESP32 ----------
function push(d, body) {
  for (const k in d.data) if (typeof body[k] === typeof d.data[k] && (typeof body[k] === 'number' ? Number.isFinite(body[k]) : ['ON', 'OFF'].includes(body[k]))) d.data[k] = body[k];
  d.lastSeen = Date.now();
  if (db) db.query('INSERT INTO readings(device, data) VALUES($1, $2)', [Object.keys(D).find(k => D[k] === d), d.data]).catch(e => console.error('DB:', e.message));
  notify();
  d.history.push({ t: d.lastSeen, ...d.data });
  if (d.history.length > 5000) d.history.shift();
}
// ESP32: POST JSON ke /api/ingest/<id> dengan header x-device-key. Balasan berisi perintah, mode & ambang batas terbaru.
app.post('/api/ingest/:id', (req, res) => {
  if (req.get('x-device-key') !== KEY) return res.sendStatus(401);
  const d = D[req.params.id]; if (!d) return res.sendStatus(404);
  d.viaMqtt = false; push(d, req.body || {}); rules(req.params.id); check(req.params.id);
  res.json({ commands: d.pending.splice(0), mode: d.mode, cfg: d.cfg });
});

// ---------- API untuk dashboard ----------
const CMD = { irrigation: { pump: ['ON', 'OFF'] }, feeder: { feeder: ['ON'] }, aquaculture: { filter: ['ON', 'OFF'] }, waterlevel: { pump: ['ON', 'OFF'] } };
for (const c of Object.values(CMD)) c.mode = ['AUTO', 'MANUAL'];
app.post('/api/command', auth, (req, res) => {
  const { id, key, value } = req.body || {}, d = D[id];
  if (!d || !(CMD[id][key] || []).includes(value)) return res.status(400).json({ error: 'Perintah tidak valid' });
  if (key === 'mode') { d.mode = value; save(id); } else send(id, key, value);
  notify();
  res.json({ ok: 1 });
});
app.post('/api/config', auth, (req, res) => {
  const d = D[(req.body || {}).id]; if (!d) return res.sendStatus(400);
  const c = { ...d.cfg };
  for (const [k, v] of Object.entries(req.body.cfg || {})) if (k in c && v !== '' && Number.isFinite(+v)) c[k] = +v;
  const bad = Object.values(c).some(v => v < 0) || c.soilOn >= c.soilOff || c.pumpOn >= c.pumpOff || c.filterOff >= c.filterOn || c.hour1 > 23 || c.hour2 > 23;
  if (bad) return res.status(400).json({ error: 'Nilai ambang batas tidak masuk akal (periksa batas bawah/atas dan jam 0-23)' });
  d.cfg = c;
  save(req.body.id); notify(); res.json(d.cfg);
});
app.get('/api/state', auth, (req, res) => {
  const devices = {};
  for (const [id, d] of Object.entries(D)) devices[id] = { name: d.name, mode: d.mode, online: online(d), lastSeen: d.lastSeen, data: d.data, cfg: d.cfg };
  res.json({ devices, alerts: alerts.slice(0, 50) });
});
const save = id => db?.query('INSERT INTO settings VALUES($1, $2) ON CONFLICT (device) DO UPDATE SET data = $2', [id, { mode: D[id].mode, cfg: D[id].cfg }]).catch(e => console.error('DB:', e.message));
app.get('/api/history/:id', auth, async (req, res, next) => {
  if (!db || !D[req.params.id]) return next();
  try {
    const q = await db.query('SELECT data, at FROM readings WHERE device = $1 AND at >= $2 ORDER BY at DESC LIMIT 5000', [req.params.id, new Date(+req.query.since || 0)]);
    res.json(q.rows.reverse().map(x => ({ t: x.at.getTime(), ...x.data })));
  } catch (e) { next(e); }
});
app.get('/api/history/:id', auth, (req, res) => res.json(D[req.params.id] ? D[req.params.id].history.filter(x => x.t >= (+req.query.since || 0)) : []));

// ---------- Simulator (demo tanpa perangkat; matikan dengan SIMULATE=0) ----------
const r = (a, b) => a + Math.random() * (b - a), clamp = (v, a, b) => Math.max(a, Math.min(b, v)), rd = (v, n = 1) => +v.toFixed(n);
const SIMF = {
  irrigation: x => ({ soil: rd(clamp(x.soil + (x.pump === 'ON' ? 6 : -1.5) + r(-.5, .5), 0, 100)) }),
  feeder: x => ({ feedPct: rd(x.feeder === 'ON' ? (x.feedPct <= 5 ? 100 : x.feedPct - 5) : x.feedPct, 0), feeder: 'OFF' }),
  aquaculture: x => ({ turbidity: rd(clamp(x.turbidity + (x.filter === 'ON' ? -4 : 2) + r(-1, 1), 0, 100)) }),
  waterlevel: x => ({ level: rd(clamp(x.level + (x.pump === 'ON' ? 4 : -1.5), 0, 100)) }),
};
if (SIM) setInterval(() => {
  for (const id in D) { const d = D[id], cmds = d.pending.splice(0), out = SIMF[id](d.data); cmds.forEach(c => out[c.key] = c.value); push(d, out); rules(id); check(id); }
}, 3000);

// ---------- MQTT (Mosquitto) & PostgreSQL: aktif bila variabel lingkungan diisi ----------
let mq, db;
if (process.env.MQTT_URL) {
  mq = require('mqtt').connect(process.env.MQTT_URL);
  mq.on('connect', () => mq.subscribe('aqua/+/data'));
  mq.on('error', e => console.error('MQTT:', e.message));
  mq.on('message', (topic, msg) => {
    const id = topic.split('/')[1], d = D[id]; if (!d) return;
    try { const body = JSON.parse(msg); d.viaMqtt = true; push(d, body || {}); rules(id); check(id); } catch (e) { console.error('Payload:', e.message); }
  });
}
if (process.env.DATABASE_URL) {
  db = new (require('pg').Pool)({ connectionString: process.env.DATABASE_URL });
  db.query('CREATE TABLE IF NOT EXISTS readings(id bigserial PRIMARY KEY, device text, data jsonb, at timestamptz DEFAULT now())').then(() => db.query('CREATE INDEX IF NOT EXISTS readings_idx ON readings(device, at)'))
    .then(() => db.query('CREATE TABLE IF NOT EXISTS settings(device text PRIMARY KEY, data jsonb)'))
    .then(() => db.query('SELECT * FROM settings'))
    .then(q => q.rows.forEach(({ device, data }) => { const d = D[device]; if (d) { d.mode = data.mode; Object.assign(d.cfg, data.cfg); } }))
    .catch(e => console.error('DB:', e.message));
}
if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
  require('firebase-admin/app').initializeApp();
  fcm = require('firebase-admin/messaging').getMessaging();
}

const server = app.listen(PORT, () => console.log(`Smart Aquaponics dashboard: http://localhost:${PORT}  (simulator ${SIM ? 'ON' : 'OFF'})`));
wss = new (require('ws').WebSocketServer)({ server, path: '/ws' });
wss.on('connection', (c, req) => {
  c.token = new URL(req.url, 'http://x').searchParams.get('token');
  c.on('error', () => {});
  if (!sessions.has(c.token)) c.close();
});
