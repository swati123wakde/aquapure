// POST /api/referral  { code }
// Credits ₹100 to the new user and ₹100 to the referrer. Runs on the server because users
// can't increase their own walletBalance (blocked by Firestore rules).
import { FieldValue } from 'firebase-admin/firestore';
import { db, route, requireUser, HttpError } from './_lib/admin.js';

const REWARD = 100;

export default route(async ({ code }, req) => {
  const { uid } = await requireUser(req);
  const clean = String(code || '').trim().toUpperCase();
  if (!clean) throw new HttpError(400, 'Referral code is required');

  const hits = await db.collection('users').where('referralCode', '==', clean).limit(1).get();
  if (hits.empty) throw new HttpError(404, 'Invalid referral code');
  const referrerRef = hits.docs[0].ref;
  if (referrerRef.id === uid) throw new HttpError(400, 'You cannot use your own code');
  const userRef = db.collection('users').doc(uid);

  await db.runTransaction(async (tx) => {
    const me = await tx.get(userRef);
    if (!me.exists) throw new HttpError(400, 'Profile not found');
    if (me.data().referredBy) throw new HttpError(400, 'Referral already applied');
    const created = me.data().createdAt?.toDate?.() || new Date();
    if (Date.now() - created.getTime() > 24 * 3600 * 1000) throw new HttpError(400, 'Referral codes can only be used at sign-up');
    tx.update(userRef, { referredBy: referrerRef.id, walletBalance: FieldValue.increment(REWARD) });
    tx.update(referrerRef, { walletBalance: FieldValue.increment(REWARD), referralCount: FieldValue.increment(1) });
    tx.set(db.collection('referrals').doc(), {
      referrerId: referrerRef.id, referredId: uid, code: clean, reward: REWARD, createdAt: FieldValue.serverTimestamp(),
    });
  });
  return { ok: true, message: `Referral applied! ₹${REWARD} has been added to your wallet.` };
});
