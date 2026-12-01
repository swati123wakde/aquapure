import React, { useEffect, useState } from 'react';
import { onAuthStateChanged, signInWithEmailAndPassword, signOut } from 'firebase/auth';
import { doc, getDoc, collection, query, where } from 'firebase/firestore';
import { auth, db } from './firebase';
import { ToastProvider } from './components/ui';
import { useLive } from './utils';
import Dashboard from './pages/Dashboard';
import Orders from './pages/Orders';
import Dealers from './pages/Dealers';
import Service from './pages/Service';
import Products from './pages/Products';

const PAGES = [
  { key: 'dashboard', label: 'Dashboard', icon: '📊', el: Dashboard },
  { key: 'orders', label: 'Orders', icon: '🧾', el: Orders },
  { key: 'dealers', label: 'Dealers', icon: '🏢', el: Dealers },
  { key: 'service', label: 'Service desk', icon: '🛠️', el: Service },
  { key: 'products', label: 'Products', icon: '💧', el: Products },
];

function Login({ error: initialError }) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState(initialError);
  const [busy, setBusy] = useState(false);
  useEffect(() => setError(initialError), [initialError]);
  const submit = async (e) => {
    e.preventDefault(); setBusy(true); setError('');
    try { await signInWithEmailAndPassword(auth, email, password); } catch { setError('Invalid email or password.'); }
    setBusy(false);
  };
  return (
    <div className="login">
      <form onSubmit={submit} className="login-card">
        <div className="logo">💧</div>
        <h1>AquaPure Admin</h1>
        <p className="muted">Orders, dealers & service desk</p>
        <input placeholder="Admin email" type="email" value={email} onChange={(e) => setEmail(e.target.value)} required />
        <input placeholder="Password" type="password" value={password} onChange={(e) => setPassword(e.target.value)} required />
        {error ? <div className="error">{error}</div> : null}
        <button className="btn primary" disabled={busy}>{busy ? 'Signing in…' : 'Sign in'}</button>
      </form>
    </div>
  );
}

function Shell({ admin }) {
  const [page, setPage] = useState(() => location.hash.slice(1) || 'dashboard');
  const [dark, setDark] = useState(() => localStorage.getItem('aq-dark') === '1');
  const [menu, setMenu] = useState(false);
  useEffect(() => { document.documentElement.dataset.theme = dark ? 'dark' : 'light'; localStorage.setItem('aq-dark', dark ? '1' : '0'); }, [dark]);
  useEffect(() => { location.hash = page; setMenu(false); }, [page]);

  // Sidebar counters (live)
  const pendingDealers = useLive(() => query(collection(db, 'users'), where('dealerStatus', '==', 'pending'))).docs.length;
  const newOrders = useLive(() => query(collection(db, 'orders'), where('status', '==', 'placed'))).docs.length;
  const openTickets = useLive(() => query(collection(db, 'serviceRequests'), where('status', '==', 'open'))).docs.length;
  const counts = { orders: newOrders, dealers: pendingDealers, service: openTickets };

  const Page = (PAGES.find((p) => p.key === page) || PAGES[0]).el;
  return (
    <div className="shell">
      <nav className={`sidebar ${menu ? 'open' : ''}`}>
        <div className="brand"><span>💧</span> AquaPure <small>Admin</small></div>
        {PAGES.map((p) => (
          <button key={p.key} className={`nav ${page === p.key ? 'active' : ''}`} onClick={() => setPage(p.key)}>
            <span>{p.icon}</span>{p.label}{counts[p.key] ? <em>{counts[p.key]}</em> : null}
          </button>
        ))}
        <div className="side-foot">
          <button className="nav" onClick={() => setDark(!dark)}><span>{dark ? '☀️' : '🌙'}</span>{dark ? 'Light mode' : 'Dark mode'}</button>
          <div className="me">{admin.name || admin.email}</div>
          <button className="btn ghost small" onClick={() => signOut(auth)}>Sign out</button>
        </div>
      </nav>
      <main>
        <button className="menu-btn" onClick={() => setMenu(!menu)}>☰</button>
        <Page go={setPage} />
      </main>
    </div>
  );
}

export default function App() {
  const [state, setState] = useState({ loading: true, admin: null, error: '' });
  useEffect(() => onAuthStateChanged(auth, async (u) => {
    if (!u) return setState({ loading: false, admin: null, error: '' });
    try {
      const snap = await getDoc(doc(db, 'users', u.uid));
      if (snap.data()?.role !== 'admin') {
        await signOut(auth);
        return setState({ loading: false, admin: null, error: 'This account is not an admin.' });
      }
      setState({ loading: false, admin: { uid: u.uid, ...snap.data() }, error: '' });
    } catch (e) {
      await signOut(auth);
      setState({ loading: false, admin: null, error: e.message });
    }
  }), []);

  if (state.loading) return <div className="splash">💧</div>;
  return <ToastProvider>{state.admin ? <Shell admin={state.admin} /> : <Login error={state.error} />}</ToastProvider>;
}
