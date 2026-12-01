// Server-side price calculation — mirrors mobile/src/utils/format.js#priceSummary but uses
// prices from Firestore so the amount charged by Razorpay can't be tampered with.
import { db, HttpError } from './admin.js';

export const FREE_SHIPPING_ABOVE = 999;
export const SHIPPING_FEE = 99;

export async function computeSummary({ items, profile, useWallet }) {
  if (!Array.isArray(items) || !items.length) throw new HttpError(400, 'Cart is empty');
  const isDealer = profile.role === 'dealer' && profile.dealerStatus === 'approved';
  const refs = items.map((i) => db.collection('products').doc(String(i.productId)));
  const snaps = await db.getAll(...refs);
  let subtotal = 0;
  const lines = snaps.map((snap, idx) => {
    if (!snap.exists) throw new HttpError(400, `Product ${items[idx].productId} not found`);
    const p = snap.data();
    const qty = Math.floor(Number(items[idx].qty));
    const min = isDealer ? p.minDealerQty || 1 : 1;
    if (!(qty >= min)) throw new HttpError(400, `${p.name}: minimum quantity is ${min}`);
    if (p.stock != null && qty > p.stock) throw new HttpError(400, `${p.name}: only ${p.stock} in stock`);
    const unitPrice = isDealer ? p.dealerPrice : p.price;
    subtotal += unitPrice * qty;
    return { productId: snap.id, name: p.name, qty, unitPrice };
  });
  const shipping = isDealer || subtotal >= FREE_SHIPPING_ABOVE ? 0 : SHIPPING_FEE;
  const walletUsed = useWallet ? Math.min(profile.walletBalance || 0, subtotal + shipping) : 0;
  return { lines, subtotal, shipping, walletUsed, total: subtotal + shipping - walletUsed };
}
