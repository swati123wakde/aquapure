import React, { useMemo, useState } from 'react';
import { collection, deleteField, doc, query, serverTimestamp, updateDoc, where } from 'firebase/firestore';
import { db } from '../firebase';
import { Badge, Empty, useToast } from '../components/ui';
import { byNewest, describeNotify, fmtDate, inr, notify, useLive } from '../utils';

export default function Dealers() {
  const toast = useToast();
  const { docs, loading } = useLive(() => query(collection(db, 'users'), where('role', '==', 'dealer')));
  const { docs: bulk } = useLive(() => query(collection(db, 'orders'), where('type', '==', 'bulk')));
  const [tab, setTab] = useState('pending');
  const [busy, setBusy] = useState(null);

  const dealers = useMemo(() => docs.filter((d) => (d.dealerStatus || 'pending') === tab).sort(byNewest), [docs, tab]);
  const spend = (uid) => bulk.filter((o) => o.userId === uid && o.status !== 'cancelled').reduce((s, o) => s + o.total, 0);

  const decide = async (d, status) => {
    let reason = '';
    if (status === 'rejected') {
      reason = window.prompt(`Reason for rejecting ${d.businessName}? (shown to the dealer)`, 'Incomplete business details');
      if (reason === null) return;
    }
    setBusy(d.id);
    try {
      await updateDoc(doc(db, 'users', d.id), {
        dealerStatus: status, dealerReviewedAt: serverTimestamp(),
        rejectionReason: status === 'rejected' ? reason : deleteField(),
      });
      toast(`${d.businessName} ${status}`, 'success');
      const r = await notify('dealer_status', d.id);
      toast(describeNotify(r), r.error ? 'warn' : 'info');
    } catch (e) { toast(e.message, 'error'); }
    setBusy(null);
  };

  return (
    <section>
      <div className="page-head"><div><h2>Dealers</h2><p className="muted">Approve dealers to unlock wholesale pricing & bulk ordering in the app.</p></div></div>
      <div className="filters">
        {['pending', 'approved', 'rejected'].map((s) => (
          <button key={s} className={`pill ${tab === s ? 'on' : ''}`} onClick={() => setTab(s)}>
            {s[0].toUpperCase() + s.slice(1)} <em>{docs.filter((d) => (d.dealerStatus || 'pending') === s).length}</em>
          </button>
        ))}
      </div>
      <div className="cards">
        {dealers.map((d) => (
          <div key={d.id} className="card dealer">
            <div className="row between"><h3>{d.businessName}</h3><Badge status={d.dealerStatus || 'pending'} /></div>
            <p><b>{d.name}</b><br />{d.email}<br />{d.phone}</p>
            <p className="muted">📍 {d.city || '—'}{d.gstin ? ` · GSTIN ${d.gstin}` : ' · No GSTIN'}<br />Applied {fmtDate(d.createdAt)}</p>
            {d.dealerStatus === 'approved' ? <p>Bulk purchases: <b>{inr(spend(d.id))}</b></p> : null}
            {d.rejectionReason ? <p className="muted">Reason: {d.rejectionReason}</p> : null}
            <div className="row gap">
              {d.dealerStatus !== 'approved' ? <button className="btn success" disabled={busy === d.id} onClick={() => decide(d, 'approved')}>✓ Approve</button> : null}
              {d.dealerStatus !== 'rejected' ? <button className="btn danger" disabled={busy === d.id} onClick={() => decide(d, 'rejected')}>{d.dealerStatus === 'approved' ? 'Revoke' : '✕ Reject'}</button> : null}
            </div>
          </div>
        ))}
      </div>
      {!loading && !dealers.length ? <Empty>No {tab} dealers.</Empty> : null}
    </section>
  );
}
