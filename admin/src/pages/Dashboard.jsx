import React, { useMemo, useState } from 'react';
import { collection, limit, orderBy, query, where } from 'firebase/firestore';
import { db } from '../firebase';
import { Badge, Stat } from '../components/ui';
import { fmtDate, inr, shortId, toDate, useLive } from '../utils';
import { OrderDrawer, STATUSES } from './Orders';

export default function Dashboard({ go }) {
  const { docs: orders } = useLive(() => query(collection(db, 'orders'), orderBy('createdAt', 'desc'), limit(500)));
  const { docs: dealers } = useLive(() => query(collection(db, 'users'), where('role', '==', 'dealer')));
  const { docs: tickets } = useLive(() => query(collection(db, 'serviceRequests'), where('status', 'in', ['open', 'assigned'])));
  const [openId, setOpenId] = useState(null);

  const stats = useMemo(() => {
    const today = new Date(); today.setHours(0, 0, 0, 0);
    const valid = orders.filter((o) => o.status !== 'cancelled');
    const todays = orders.filter((o) => (toDate(o.createdAt) || new Date()) >= today);
    // Revenue for the last 7 days
    const days = Array.from({ length: 7 }, (_, i) => { const d = new Date(today); d.setDate(d.getDate() - (6 - i)); return d; });
    const daily = days.map((d) => {
      const next = new Date(d); next.setDate(d.getDate() + 1);
      return { d, v: valid.filter((o) => { const t = toDate(o.createdAt) || new Date(); return t >= d && t < next; }).reduce((s, o) => s + o.total, 0) };
    });
    return {
      revenue: valid.reduce((s, o) => s + o.total, 0),
      bulk: valid.filter((o) => o.type === 'bulk').reduce((s, o) => s + o.total, 0),
      todayCount: todays.length,
      todayRevenue: todays.filter((o) => o.status !== 'cancelled').reduce((s, o) => s + o.total, 0),
      byStatus: STATUSES.map((s) => ({ s, n: orders.filter((o) => o.status === s).length })),
      daily,
    };
  }, [orders]);
  const max = Math.max(1, ...stats.daily.map((x) => x.v));
  const pending = dealers.filter((d) => d.dealerStatus === 'pending');

  return (
    <section>
      <div className="page-head"><div><h2>Dashboard</h2><p className="muted"><span className="live-dot" /> Real-time from Firestore</p></div></div>
      <div className="stats">
        <Stat label="Total revenue" value={inr(stats.revenue)} sub={`${inr(stats.bulk)} from dealers`} />
        <Stat label="Orders today" value={stats.todayCount} sub={inr(stats.todayRevenue)} tone="blue" />
        <Stat label="Pending dealer approvals" value={pending.length} sub={`${dealers.length} dealers total`} tone="purple" />
        <Stat label="Open service tickets" value={tickets.length} sub="open + assigned" tone="amber" />
      </div>

      <div className="grid2">
        <div className="card">
          <h3>Revenue · last 7 days</h3>
          <div className="bars">
            {stats.daily.map(({ d, v }) => (
              <div key={d.toISOString()} className="bar-col" title={inr(v)}>
                <div className="bar" style={{ height: `${(v / max) * 100}%` }} />
                <small>{d.toLocaleDateString('en-IN', { weekday: 'short' })}</small>
              </div>
            ))}
          </div>
        </div>
        <div className="card">
          <h3>Orders by status</h3>
          {stats.byStatus.map(({ s, n }) => (
            <div key={s} className="status-row"><Badge status={s} /><div className="meter"><i style={{ width: `${(n / Math.max(1, orders.length)) * 100}%` }} /></div><b>{n}</b></div>
          ))}
        </div>
      </div>

      <div className="card">
        <div className="row between"><h3>Latest orders</h3><button className="btn ghost small" onClick={() => go('orders')}>View all →</button></div>
        <table>
          <thead><tr><th>Order</th><th>Customer</th><th>Total</th><th>Status</th><th>Placed</th></tr></thead>
          <tbody>
            {orders.slice(0, 8).map((o) => (
              <tr key={o.id} onClick={() => setOpenId(o.id)}>
                <td><b>{shortId(o.id)}</b> {o.type === 'bulk' ? <Badge status="bulk" /> : null}</td>
                <td>{o.userName}</td><td>{inr(o.total)}</td><td><Badge status={o.status} /></td><td className="muted">{fmtDate(o.createdAt)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {pending.length ? (
        <div className="card callout" onClick={() => go('dealers')}>
          🏢 <b>{pending.length}</b> dealer application{pending.length > 1 ? 's' : ''} waiting for approval →
        </div>
      ) : null}
      {openId ? <OrderDrawer order={orders.find((o) => o.id === openId)} onClose={() => setOpenId(null)} /> : null}
    </section>
  );
}
