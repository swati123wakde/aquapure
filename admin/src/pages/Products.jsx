import React, { useMemo, useState } from 'react';
import { collection, doc, serverTimestamp, setDoc, updateDoc } from 'firebase/firestore';
import { db } from '../firebase';
import { Drawer, Empty, useToast } from '../components/ui';
import { inr, useLive } from '../utils';

const CATS = ['RO Purifiers', 'UV & UF Purifiers', 'Dispensers', 'Pumps', 'Filters', 'Spares'];
const blank = { name: '', category: CATS[0], price: '', dealerPrice: '', minDealerQty: 5, stock: 10, warrantyMonths: 12, imageUrl: '', description: '', features: '', active: true };

function Editor({ product, onClose }) {
  const toast = useToast();
  const isNew = !product.id;
  const [f, setF] = useState({ ...blank, ...product, features: (product.features || []).join('\n') });
  const [busy, setBusy] = useState(false);
  const set = (k) => (e) => setF((p) => ({ ...p, [k]: e.target.type === 'checkbox' ? e.target.checked : e.target.value }));
  const save = async (e) => {
    e.preventDefault();
    const data = {
      name: f.name.trim(), category: f.category, description: f.description, imageUrl: f.imageUrl, active: !!f.active,
      price: Number(f.price), dealerPrice: Number(f.dealerPrice), minDealerQty: Number(f.minDealerQty),
      stock: Number(f.stock), warrantyMonths: Number(f.warrantyMonths),
      features: f.features.split('\n').map((x) => x.trim()).filter(Boolean), updatedAt: serverTimestamp(),
    };
    if (data.dealerPrice >= data.price) return toast('Dealer price should be lower than retail price', 'warn');
    setBusy(true);
    try {
      if (isNew) {
        const id = `p${Date.now().toString(36)}-${data.name.toLowerCase().replace(/[^a-z0-9]+/g, '-')}`.slice(0, 60);
        await setDoc(doc(db, 'products', id), { ...data, brand: 'AquaPure', rating: 4.5 });
      } else {
        await updateDoc(doc(db, 'products', product.id), data);
      }
      toast(`${data.name} saved — live in the app now`, 'success');
      onClose();
    } catch (err) { toast(err.message, 'error'); }
    setBusy(false);
  };
  return (
    <Drawer open onClose={onClose} title={isNew ? 'Add product' : 'Edit product'}>
      <form onSubmit={save} className="form">
        {f.imageUrl ? <img className="preview" src={f.imageUrl} alt="" /> : null}
        <label>Name<input required value={f.name} onChange={set('name')} /></label>
        <label>Category<select value={f.category} onChange={set('category')}>{CATS.map((c) => <option key={c}>{c}</option>)}</select></label>
        <div className="row gap">
          <label>Retail price ₹<input required type="number" value={f.price} onChange={set('price')} /></label>
          <label>Dealer price ₹<input required type="number" value={f.dealerPrice} onChange={set('dealerPrice')} /></label>
        </div>
        <div className="row gap">
          <label>Dealer MOQ<input type="number" value={f.minDealerQty} onChange={set('minDealerQty')} /></label>
          <label>Stock<input type="number" value={f.stock} onChange={set('stock')} /></label>
          <label>Warranty (mo)<input type="number" value={f.warrantyMonths} onChange={set('warrantyMonths')} /></label>
        </div>
        <label>Image URL (Cloudinary / ImgBB)<input value={f.imageUrl} onChange={set('imageUrl')} /></label>
        <label>Description<textarea rows={3} value={f.description} onChange={set('description')} /></label>
        <label>Features (one per line)<textarea rows={4} value={f.features} onChange={set('features')} /></label>
        <label className="check"><input type="checkbox" checked={!!f.active} onChange={set('active')} /> Visible in app</label>
        <button className="btn primary" disabled={busy}>{busy ? 'Saving…' : 'Save product'}</button>
      </form>
    </Drawer>
  );
}

export default function Products() {
  const { docs, loading } = useLive(() => collection(db, 'products'));
  const [cat, setCat] = useState('All');
  const [q, setQ] = useState('');
  const [editing, setEditing] = useState(null);
  const list = useMemo(() => docs.filter((p) => (cat === 'All' || p.category === cat) && p.name.toLowerCase().includes(q.toLowerCase()))
    .sort((a, b) => a.id.localeCompare(b.id)), [docs, cat, q]);
  return (
    <section>
      <div className="page-head">
        <div><h2>Products</h2><p className="muted">{docs.length} products · edits go live in the app instantly</p></div>
        <div className="row gap"><input className="search" placeholder="Search…" value={q} onChange={(e) => setQ(e.target.value)} />
          <button className="btn primary" onClick={() => setEditing({})}>+ Add product</button></div>
      </div>
      <div className="filters">
        {['All', ...CATS].map((c) => <button key={c} className={`pill ${cat === c ? 'on' : ''}`} onClick={() => setCat(c)}>{c}</button>)}
      </div>
      <div className="card table-wrap">
        <table>
          <thead><tr><th></th><th>Product</th><th>Category</th><th>Retail</th><th>Dealer</th><th>MOQ</th><th>Stock</th><th>Visible</th></tr></thead>
          <tbody>
            {list.map((p) => (
              <tr key={p.id} onClick={() => setEditing(p)}>
                <td><img className="thumb" src={p.imageUrl} alt="" /></td>
                <td><b>{p.name}</b></td><td>{p.category}</td><td>{inr(p.price)}</td>
                <td className="purple">{inr(p.dealerPrice)}</td><td>{p.minDealerQty}</td>
                <td className={p.stock < 10 ? 'danger' : ''}>{p.stock}</td>
                <td onClick={(e) => e.stopPropagation()}>
                  <input type="checkbox" checked={!!p.active} onChange={(e) => updateDoc(doc(db, 'products', p.id), { active: e.target.checked })} />
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        {!loading && !list.length ? <Empty>No products. Run the seed script (scripts/seed.mjs).</Empty> : null}
      </div>
      {editing ? <Editor product={editing} onClose={() => setEditing(null)} /> : null}
    </section>
  );
}
