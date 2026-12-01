import { useEffect, useState } from 'react';
import { onSnapshot } from 'firebase/firestore';
import { auth } from './firebase';

export const inr = (n) => '₹' + Math.round(Number(n) || 0).toLocaleString('en-IN');
export const shortId = (id = '') => '#' + id.slice(-6).toUpperCase();
export const toDate = (ts) => (ts?.toDate ? ts.toDate() : ts ? new Date(ts) : null);
export const fmtDate = (ts, time = true) => {
  const d = toDate(ts);
  return d ? d.toLocaleString('en-IN', { day: 'numeric', month: 'short', year: 'numeric', ...(time ? { hour: '2-digit', minute: '2-digit' } : {}) }) : '—';
};
export const byNewest = (a, b) => (toDate(b.createdAt) || new Date()) - (toDate(a.createdAt) || new Date());

// Live Firestore query → array of docs. `deps` re-subscribes when they change.
export function useLive(makeQuery, deps = []) {
  const [state, setState] = useState({ docs: [], loading: true, error: null });
  useEffect(() => {
    const q = makeQuery();
    if (!q) return undefined;
    return onSnapshot(q, (snap) => setState({ docs: snap.docs.map((d) => ({ id: d.id, ...d.data() })), loading: false, error: null }),
      (error) => setState({ docs: [], loading: false, error }));
  }, deps); // eslint-disable-line react-hooks/exhaustive-deps
  return state;
}

// Calls the Vercel functions with the admin's ID token. Notification failures never block the UI.
export async function api(path, body) {
  const token = await auth.currentUser?.getIdToken();
  const res = await fetch(path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify(body),
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(json.error || `HTTP ${res.status}`);
  return json;
}

export const notify = (event, id) => api('/api/notify', { event, id })
  .then((r) => r)
  .catch((e) => ({ error: e.message }));

export const describeNotify = (r) => (r?.error
  ? `Notifications not sent (${r.error})`
  : `Push: ${r.push} · Email: ${r.email} · SMS: ${r.sms}`);
