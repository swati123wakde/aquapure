// POST /api/notify  { event, id }
// Sends push (FCM) + email (EmailJS) + SMS (TextBee) for an order / service / dealer event.
// Called by the mobile app (order placed, service booked) and by the admin panel (status changes).
import { db, route, requireUser, HttpError } from './_lib/admin.js';
import { sendAll } from './_lib/notify.js';

const inr = (n) => '₹' + Math.round(n).toLocaleString('en-IN');
const short = (id) => '#' + id.slice(-6).toUpperCase();
const ORDER_TEXT = {
  placed: 'has been placed',
  confirmed: 'is confirmed and being packed',
  shipped: 'has been shipped and is on its way',
  delivered: 'has been delivered. Thank you for shopping with AquaPure!',
  cancelled: 'has been cancelled',
};
const SERVICE_TEXT = {
  open: 'is booked. A technician will be assigned shortly',
  assigned: 'has a technician assigned',
  completed: 'is completed. Thank you!',
  cancelled: 'has been cancelled',
};

export default route(async ({ event, id }, req) => {
  const { uid, profile } = await requireUser(req);
  const isAdmin = profile.role === 'admin';
  if (!event || !id) throw new HttpError(400, 'event and id are required');

  let target; let title; let body; let data = {};

  if (event === 'order_placed' || event === 'order_status') {
    const snap = await db.collection('orders').doc(id).get();
    if (!snap.exists) throw new HttpError(404, 'Order not found');
    const o = snap.data();
    if (o.userId !== uid && !isAdmin) throw new HttpError(403, 'Forbidden');
    target = o.userId;
    title = o.status === 'placed' ? 'Order placed 🎉' : `Order ${o.status}`;
    body = `Your order ${short(id)} of ${inr(o.total)} ${ORDER_TEXT[o.status] || `is now ${o.status}`}.`;
    data = { orderId: id };
  } else if (event === 'service_booked' || event === 'service_status') {
    const snap = await db.collection('serviceRequests').doc(id).get();
    if (!snap.exists) throw new HttpError(404, 'Service request not found');
    const r = snap.data();
    if (r.userId !== uid && !isAdmin) throw new HttpError(403, 'Forbidden');
    target = r.userId;
    const when = r.preferredDate?.toDate?.().toLocaleDateString('en-IN', { day: 'numeric', month: 'short', timeZone: 'Asia/Kolkata' });
    title = 'Service update';
    body = `Your service request ${short(id)} for ${when}, ${r.slot} ${SERVICE_TEXT[r.status] || r.status}`
      + (r.technician ? ` — ${r.technician}${r.technicianPhone ? ` (${r.technicianPhone})` : ''}.` : '.');
    data = { serviceId: id };
  } else if (event === 'dealer_status') {
    if (!isAdmin) throw new HttpError(403, 'Admins only');
    target = id;
    const d = (await db.collection('users').doc(id).get()).data() || {};
    title = d.dealerStatus === 'approved' ? 'Dealer account approved ✅' : 'Dealer application update';
    body = d.dealerStatus === 'approved'
      ? `Welcome aboard, ${d.businessName}! Wholesale pricing and bulk ordering are now unlocked in the AquaPure app.`
      : `Your dealer application for ${d.businessName} was not approved. ${d.rejectionReason || ''}`.trim();
  } else {
    throw new HttpError(400, 'Unknown event');
  }

  const user = (await db.collection('users').doc(target).get()).data() || {};
  const result = await sendAll({
    token: user.fcmToken, email: user.email, name: user.name, phone: user.phone, title, body, data,
  });
  return { ok: true, ...result };
});
