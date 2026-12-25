import { useState, useEffect, useCallback } from 'react';
import { createRoot } from 'react-dom/client';
import './style.css';

const DEV = {
  irrigation: ['soil', 'Kelembapan tanah', '%', 'pump', 'Pompa', { soilOn: 'Pompa hidup di bawah (%)', soilOff: 'Pompa mati di atas (%)' }],
  feeder: ['feedPct', 'Stok pakan', '%', 'feeder', 'Dispenser', { hour1: 'Jam pakan 1 (WIB)', hour2: 'Jam pakan 2 (WIB)', lowPct: 'Batas pakan menipis (%)' }],
  aquaculture: ['turbidity', 'Kekeruhan air', ' NTU', 'filter', 'Filter', { filterOn: 'Filter hidup di atas (NTU)', filterOff: 'Filter mati di bawah (NTU)' }],
  waterlevel: ['level', 'Ketinggian air', '%', 'pump', 'Pompa', { pumpOn: 'Pompa hidup di bawah (%)', pumpOff: 'Pompa mati di atas (%)' }],
};
let token = null;
async function api(path, body) {
  const res = await fetch('/api/' + path, { method: body ? 'POST' : 'GET', headers: { 'content-type': 'application/json', authorization: 'Bearer ' + token }, body: body && JSON.stringify(body) });
  if (res.status === 401 && path !== 'login') location.reload();
  const data = await res.json();
  if (!res.ok) throw new Error(data.error || 'Permintaan gagal');
  return data;
}

function Login({ done }) {
  const [error, setError] = useState('');
  const submit = async e => {
    e.preventDefault();
    try { token = (await api('login', Object.fromEntries(new FormData(e.target)))).token; done(); } catch (x) { setError(x.message); }
  };
  return <form className="login" onSubmit={submit}>
    <h1>Smart Aquaponics</h1>
    <label>Username<input name="username" required /></label>
    <label>Password<input name="password" type="password" required /></label>
    <button>Masuk</button>
    <p role="alert">{error}</p>
  </form>;
}

function Card({ id, d, tick, run }) {
  const [key, label, unit, act, actName, cfg] = DEV[id];
  const [hist, setHist] = useState([]);
  useEffect(() => { api(`history/${id}?since=${Date.now() - 600000}`).then(setHist).catch(() => {}); }, [id, tick]);
  const max = Math.max(100, ...hist.map(h => h[key]));
  const points = hist.map((h, i) => `${i / Math.max(1, hist.length - 1) * 300},${80 - h[key] / max * 76}`).join(' ');
  const save = e => { e.preventDefault(); run('config', { id, cfg: Object.fromEntries(new FormData(e.target)) }); };
  const command = (k, value) => run('command', { id, key: k, value });
  return <section>
    <header><h2>{d.name}</h2><span className={d.online ? 'on' : 'off'}>{d.online ? 'Online' : 'Offline'}</span></header>
    <p>{label}</p>
    <strong>{d.data[key]}{unit}</strong>
    <svg viewBox="0 0 300 82" role="img" aria-label={`Grafik ${label} 10 menit terakhir`}><polyline points={points} /></svg>
    <p>{actName}: <b>{d.data[act] === 'ON' ? 'Hidup' : 'Mati'}</b></p>
    <div className="row">
      {['AUTO', 'MANUAL'].map(m => <button key={m} className={d.mode === m ? '' : 'ghost'} onClick={() => command('mode', m)}>{m === 'AUTO' ? 'Otomatis' : 'Manual'}</button>)}
      {id === 'feeder'
        ? <button onClick={() => command(act, 'ON')}>Beri pakan</button>
        : ['ON', 'OFF'].map(v => <button key={v} className="ghost" disabled={d.mode === 'AUTO'} onClick={() => command(act, v)}>{v === 'ON' ? 'Hidupkan' : 'Matikan'}</button>)}
    </div>
    <details><summary>Pengaturan</summary>
      <form onSubmit={save}>
        {Object.entries(cfg).map(([k, l]) => <label key={k}>{l}<input name={k} type="number" defaultValue={d.cfg[k]} required /></label>)}
        <button>Simpan pengaturan</button>
      </form>
    </details>
  </section>;
}

function Dashboard() {
  const [state, setState] = useState(null), [tick, setTick] = useState(0), [msg, setMsg] = useState('');
  const load = useCallback(() => api('state').then(s => { setState(s); setTick(t => t + 1); }).catch(() => setMsg('Server tidak terjangkau')), []);
  useEffect(() => {
    let ws, retry, closed = false;
    const connect = () => {
      ws = new WebSocket(`${location.protocol === 'https:' ? 'wss' : 'ws'}://${location.host}/ws?token=${token}`);
      ws.onmessage = load;
      ws.onclose = () => { if (!closed) retry = setTimeout(connect, 3000); };
    };
    load(); connect();
    const timer = setInterval(load, 10000);
    return () => { closed = true; ws.close(); clearTimeout(retry); clearInterval(timer); };
  }, [load]);
  const run = (path, body) => api(path, body).then(() => { setMsg(path === 'config' ? 'Pengaturan disimpan' : 'Perintah dikirim'); load(); }).catch(e => setMsg(e.message));
  if (!state) return <p className="wrap">{msg || 'Memuat data...'}</p>;
  return <div className="wrap">
    <header><h1>Smart Aquaponics</h1><button className="ghost" onClick={() => api('logout', {}).finally(() => location.reload())}>Keluar</button></header>
    <p role="status">{msg}</p>
    <main>{Object.entries(state.devices).map(([id, d]) => <Card key={id} id={id} d={d} tick={tick} run={run} />)}</main>
    <h2>Notifikasi</h2>
    {state.alerts.length === 0 && <p>Belum ada peringatan.</p>}
    <ul>{state.alerts.slice(0, 10).map((a, i) => <li key={i} className={a.level}><time>{new Date(a.t).toLocaleString('id-ID')}</time> {a.msg}</li>)}</ul>
  </div>;
}

function App() {
  const [logged, setLogged] = useState(false);
  return logged ? <Dashboard /> : <Login done={() => setLogged(true)} />;
}
createRoot(document.getElementById('root')).render(<App />);
