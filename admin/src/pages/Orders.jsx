import React, { useEffect, useMemo, useRef, useState } from 'react';
import { arrayUnion, collection, doc, limit, orderBy, query, serverTimestamp, Timestamp, updateDoc } from 'firebase/firestore';
import { db } from '../firebase';
import { Badge, Drawer, Empty, useToast } from '../components/ui';
import { describeNotify, fmtDate, inr, notify, shortId, useLive } from '../utils';

export const STATUSES = ['placed', 'confirmed', 'shipped', 'delivered', 'cancelled'];

function beep() {
  try {
    const ctx = new AudioContext(); const o = ctx.createOscillator(); const g = ctx.createGain();
    o.connect(g); g.connect(ctx.destination); o.frequency.value = 880; g.gain.value = 0.08;
    o.start(); o.stop(ctx.currentTime + 0.18);
  } catch { /* autoplay blocked */ }
}

export function OrderDrawer({ order, onClose }) {
  const toast = useToast();
  const [status, setStatus] = useState(order?.status);
  const [busy, setBusy] = useState(false);
  useEffect(() => setStatus(order?.status), [order?.id, order?.status]);
  if (!order) return null;
  const o = order;

  const save = async () => {
    setBusy(true);
    try {
      await updateDoc(doc(db, 'orders', o.id), {
        status,
        statusHistory: arrayUnion({ status, at: Timestamp.now() }),
        updatedAt: serverTimestamp(),
        ...(status === 'delivered' && o.payment?.method === 'cod' ? { 'payment.status': 'paid' } : {}),
      });
      toast(`Order ${shortId(o.id)} → ${status}`, 'success');
      const r = await notify('order_status', o.id);
      toast(describeNotify(r), r.error ? 'warn' : 'info');
    } catch (e) { toast(e.message, 'error'); }
    setBusy(false);
  };

  const a = o.address || {};
  return (
    <Drawer open onClose={onClose} title={`Order ${shortId(o.id)}`}>
      <div className="row between"><Badge status={o.status} /><Badge status={o.type} /></div>
      <p className="muted">Placed {fmtDate(o.createdAt)}</p>

      <h4>Customer</h4>
      <p><b>{o.userName}</b>{o.businessName ? ` · ${o.businessName}` : ''}<br />{o.userEmail}<br />{o.userPhone}</p>

      <h4>Items</h4>
      <div className="items">
        {o.items.map((i) => (
          <div key={i.productId} className="item">
            <img src={i.imageUrl} alt="" />
            <div><b>{i.name}</b><small>{i.qty} × {inr(i.unitPrice)}</small></div>
            <strong>{inr(i.lineTotal)}</strong>
          </div>
        ))}
      </div>
      <div className="totals">
        <div><span>Subtotal</span><span>{inr(o.subtotal)}</span></div>
        <div><span>Delivery</span><span>{o.shipping ? inr(o.shipping) : 'FREE'}</span></div>
        {o.walletUsed ? <div><span>Wallet</span><span>-{inr(o.walletUsed)}</span></div> : null}
        <div className="grand"><span>Total</span><span>{inr(o.total)}</span></div>
      </div>

      <h4>Payment</h4>
      <p>{o.payment?.method === 'razorpay' ? 'Razorpay (test)' : o.payment?.method?.toUpperCase()} · <Badge status={o.payment?.status === 'paid' ? 'paid' : 'pending'} />
        {o.payment?.razorpayPaymentId ? <><br /><code>{o.payment.razorpayPaymentId}</code></> : null}</p>

      <h4>Delivery address</h4>
      <p>{a.name} · {a.phone}<br />{a.line1}{a.line2 ? `, ${a.line2}` : ''}<br />{a.city}, {a.state} {a.pincode}</p>
      {a.lat ? (
        <iframe title="map" className="map"
          src={`https://www.openstreetmap.org/export/embed.html?bbox=${a.lng - 0.004},${a.lat - 0.003},${a.lng + 0.004},${a.lat + 0.003}&layer=mapnik&marker=${a.lat},${a.lng}`} />
      ) : null}

      <h4>Timeline</h4>
      <ul className="timeline">
        {(o.statusHistory || []).map((h, i) => <li key={i}><Badge status={h.status} /> {fmtDate(h.at)}</li>)}
      </ul>

      <div className="sticky-actions">
        <select value={status} onChange={(e) => setStatus(e.target.value)}>
          {STATUSES.map((s) => <option key={s} value={s}>{s[0].toUpperCase() + s.slice(1)}</option>)}
        </select>
        <button className="btn primary" disabled={busy || status === o.status} onClick={save}>{busy ? 'Saving…' : 'Update & notify'}</button>
      </div>
    </Drawer>
  );
}

export default function Orders() {
  const toast = useToast();
  const { docs: orders, loading, error } = useLive(() => query(collection(db, 'orders'), orderBy('createdAt', 'desc'), limit(300)));
  const [filter, setFilter] = useState('all');
  const [type, setType] = useState('all');
  const [q, setQ] = useState('');
  const [openId, setOpenId] = useState(null);
  const [fresh, setFresh] = useState(new Set());
  const known = useRef(null);

  // Detect orders that arrive while the page is open → toast + highlight + beep.
  useEffect(() => {
    if (loading) return;
    const ids = new Set(orders.map((o) => o.id));
    if (known.current) {
      const added = orders.filter((o) => !known.current.has(o.id));
      if (added.length) {
        added.forEach((o) => toast(`🛒 New ${o.type === 'bulk' ? 'bulk ' : ''}order ${shortId(o.id)} from ${o.userName} · ${inr(o.total)}`, 'success'));
        beep();
        setFresh((f) => new Set([...f, ...added.map((o) => o.id)]));
        setTimeout(() => setFresh(new Set()), 6000);
      }
    }
    known.current = ids;
  }, [orders, loading]); // eslint-disable-line react-hooks/exhaustive-deps

  const list = useMemo(() => orders.filter((o) => (filter === 'all' || o.status === filter)
    && (type === 'all' || o.type === type)
    && (!q || `${o.id} ${o.userName} ${o.userEmail} ${o.userPhone} ${o.businessName || ''}`.toLowerCase().includes(q.toLowerCase()))), [orders, filter, type, q]);
  const open = orders.find((o) => o.id === openId);

  return (
    <section>
      <div className="page-head">
        <div><h2>Orders</h2><p className="muted"><span className="live-dot" /> Live · updates automatically from the app</p></div>
        <input className="search" placeholder="Search name, phone, order id…" value={q} onChange={(e) => setQ(e.target.value)} />
      </div>
      <div className="filters">
        {['all', ...STATUSES].map((s) => (
          <button key={s} className={`pill ${filter === s ? 'on' : ''}`} onClick={() => setFilter(s)}>
            {s === 'all' ? 'All' : s[0].toUpperCase() + s.slice(1)} <em>{s === 'all' ? orders.length : orders.filter((o) => o.status === s).length}</em>
          </button>
        ))}
        <select value={type} onChange={(e) => setType(e.target.value)}>
          <option value="all">All types</option><option value="retail">Retail</option><option value="bulk">Dealer bulk</option>
        </select>
      </div>
      {error ? <div className="error">{error.message}</div> : null}
      <div className="card table-wrap">
        <table>
          <thead><tr><th>Order</th><th>Customer</th><th>Items</th><th>Total</th><th>Payment</th><th>Status</th><th>Placed</th></tr></thead>
          <tbody>
            {list.map((o) => (
              <tr key={o.id} onClick={() => setOpenId(o.id)} className={fresh.has(o.id) ? 'flash' : ''}>
                <td><b>{shortId(o.id)}</b> {o.type === 'bulk' ? <Badge status="bulk" /> : null}</td>
                <td>{o.userName}<small>{o.businessName || o.userPhone}</small></td>
                <td>{o.itemCount}</td>
                <td><b>{inr(o.total)}</b></td>
                <td>{o.payment?.method === 'razorpay' ? 'Razorpay' : o.payment?.method?.toUpperCase()} <Badge status={o.payment?.status === 'paid' ? 'paid' : 'pending'} /></td>
                <td><Badge status={o.status} /></td>
                <td className="muted">{fmtDate(o.createdAt)}</td>
              </tr>
            ))}
          </tbody>
        </table>
        {!loading && !list.length ? <Empty>No orders match.</Empty> : null}
        {loading ? <Empty>Loading…</Empty> : null}
      </div>
      {open ? <OrderDrawer order={open} onClose={() => setOpenId(null)} /> : null}
    </section>
  );
}
