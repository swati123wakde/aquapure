// POST /api/razorpay-verify  { razorpay_order_id, razorpay_payment_id, razorpay_signature }
// Verifies Razorpay's HMAC-SHA256 signature so a fake "success" can't create a paid order.
import crypto from 'node:crypto';
import { route, requireUser, HttpError } from './_lib/admin.js';

export default route(async (body, req) => {
  await requireUser(req);
  const { razorpay_order_id: orderId, razorpay_payment_id: paymentId, razorpay_signature: signature } = body;
  if (!orderId || !paymentId || !signature) throw new HttpError(400, 'Missing payment fields');
  const expected = crypto.createHmac('sha256', process.env.RAZORPAY_KEY_SECRET || '')
    .update(`${orderId}|${paymentId}`).digest('hex');
  const ok = expected.length === signature.length
    && crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(signature));
  if (!ok) throw new HttpError(400, 'Invalid payment signature');
  return { verified: true, paymentId };
});
