import React, { useEffect, useMemo, useState } from 'react';
import { collection, doc, query, serverTimestamp, updateDoc } from 'firebase/firestore';
import { db } from '../firebase';
import { Badge, Drawer, Empty, useToast } from '../components/ui';
import { byNewest, describeNotify, fmtDate, notify, shortId, useLive } from '../utils';

const TYPES = { installation: 'Installation', repair: 'Repair', filter_change: 'Filter change', amc: 'AMC / Service' };
const STATUSES = ['open', 'assigned', 'completed', 'cancelled'];
const TECHS = ['Ramesh K (+91 90000 11111)', 'Suresh P (+91 90000 22222)', 'Anil M (+91 90000 33333)'];

function Ticket({ t, onClose }) {
  const toast = useToast();
  const [f, setF] = useState({});
  const [busy, setBusy] = useState(false);
  useEffect(() => setF({ status: t.status, technician: t.technician || '', technicianPhone: t.technicianPhone || '', adminNote: t.adminNote || '' }), [t.id, t.status]); // eslint-disable-line react-hooks/exhaustive-deps
  const set = (k) => (e) => setF((p) => ({ ...p, [k]: e.target.value }));
  const pickTech = (s) => { const m = s.match(/^(.*) \((.*)\)$/); setF((p) => ({ ...p, technician: m[1], technicianPhone: m[2], status: p.status === 'open' ? 'assigned' : p.status })); };

  const save = async () => {
    setBusy(true);
    try {
      await updateDoc(doc(db, 'serviceRequests', t.id), { ...f, updatedAt: serverTimestamp() });
      toast(`Ticket ${shortId(t.id)} updated`, 'success');
      const r = await notify('service_status', t.id);
      toast(describeNotify(r), r.error ? 'warn' : 'info');
    } catch (e) { toast(e.message, 'error'); }
    setBusy(false);
  };
  const a = t.address || {};
  return (
    <Drawer open onClose={onClose} title={`Ticket ${shortId(t.id)}`}>
      <div className="row between"><b>{TYPES[t.type] || t.type}</b><Badge status={t.status} /></div>
      <p className="muted">Created {fmtDate(t.createdAt)}</p>
      <h4>Customer</h4>
      <p><b>{t.userName}</b><br />{t.userEmail}<br />{t.phone}</p>
      <h4>Visit</h4>
      <p>📅 {fmtDate(t.preferredDate, false)} · {t.slot}<br />🔧 {t.productName}</p>
      <p>{a.line1}{a.line2 ? `, ${a.line2}` : ''}, {a.city} {a.pincode}</p>
      {t.notes ? <><h4>Issue</h4><p className="note">{t.notes}</p></> : null}
      <h4>Assign technician</h4>
      <div className="chips">{TECHS.map((x) => <button key={x} className="pill" onClick={() => pickTech(x)}>{x.split(' (')[0]}</button>)}</div>
      <label>Technician<input value={f.technician || ''} onChange={set('technician')} placeholder="Name" /></label>
      <label>Technician phone<input value={f.technicianPhone || ''} onChange={set('technicianPhone')} /></label>
      <label>Note to customer<textarea value={f.adminNote || ''} onChange={set('adminNote')} rows={3} /></label>
      <label>Status
        <select value={f.status} onChange={set('status')}>{STATUSES.map((s) => <option key={s} value={s}>{s}</option>)}</select>
      </label>
      <div className="sticky-actions"><button className="btn primary" disabled={busy} onClick={save}>{busy ? 'Saving…' : 'Save & notify customer'}</button></div>
    </Drawer>
  );
}

export default function Service() {
  const { docs, loading } = useLive(() => query(collection(db, 'serviceRequests')));
  const [tab, setTab] = useState('open');
  const [openId, setOpenId] = useState(null);
  const list = useMemo(() => docs.filter((d) => tab === 'all' || d.status === tab).sort(byNewest), [docs, tab]);
  const open = docs.find((d) => d.id === openId);
  return (
    <section>
      <div className="page-head"><div><h2>Service desk</h2><p className="muted"><span className="live-dot" /> Installation, repair, filter change & AMC requests</p></div></div>
      <div className="filters">
        {['all', ...STATUSES].map((s) => (
          <button key={s} className={`pill ${tab === s ? 'on' : ''}`} onClick={() => setTab(s)}>
            {s[0].toUpperCase() + s.slice(1)} <em>{s === 'all' ? docs.length : docs.filter((d) => d.status === s).length}</em>
          </button>
        ))}
      </div>
      <div className="card table-wrap">
        <table>
          <thead><tr><th>Ticket</th><th>Type</th><th>Customer</th><th>Product</th><th>Visit</th><th>Technician</th><th>Status</th></tr></thead>
          <tbody>
            {list.map((t) => (
              <tr key={t.id} onClick={() => setOpenId(t.id)}>
                <td><b>{shortId(t.id)}</b></td><td>{TYPES[t.type] || t.type}</td>
                <td>{t.userName}<small>{t.phone}</small></td><td>{t.productName}</td>
                <td>{fmtDate(t.preferredDate, false)}<small>{t.slot}</small></td>
                <td>{t.technician || <span className="muted">Unassigned</span>}</td><td><Badge status={t.status} /></td>
              </tr>
            ))}
          </tbody>
        </table>
        {!loading && !list.length ? <Empty>No tickets here.</Empty> : null}
      </div>
      {open ? <Ticket t={open} onClose={() => setOpenId(null)} /> : null}
    </section>
  );
}
