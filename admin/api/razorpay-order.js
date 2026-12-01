// POST /api/razorpay-order  { items: [{productId, qty}], useWallet }
// Creates a Razorpay (test mode) order for the server-computed amount.
import { route, requireUser, HttpError } from './_lib/admin.js';
import { computeSummary } from './_lib/pricing.js';

export default route(async (body, req) => {
  const { uid, profile } = await requireUser(req);
  const { RAZORPAY_KEY_ID, RAZORPAY_KEY_SECRET } = process.env;
  if (!RAZORPAY_KEY_ID || !RAZORPAY_KEY_SECRET) throw new HttpError(500, 'Razorpay keys not configured');

  const { lines, ...summary } = await computeSummary({ items: body.items, profile, useWallet: !!body.useWallet });
  if (summary.total < 1) throw new HttpError(400, 'Nothing to pay online — use wallet/COD');

  const res = await fetch('https://api.razorpay.com/v1/orders', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: 'Basic ' + Buffer.from(`${RAZORPAY_KEY_ID}:${RAZORPAY_KEY_SECRET}`).toString('base64'),
    },
    body: JSON.stringify({
      amount: Math.round(summary.total * 100), // paise
      currency: 'INR',
      receipt: `rcpt_${Date.now()}`,
      notes: { uid, items: String(lines.length), role: profile.role || 'customer' },
    }),
  });
  const order = await res.json();
  if (!res.ok) throw new HttpError(502, order.error?.description || 'Razorpay order failed');
  return { orderId: order.id, amount: order.amount, keyId: RAZORPAY_KEY_ID, summary };
});
