// Shared helpers for the Vercel serverless functions (files starting with "_" are not routes).
import { initializeApp, cert, getApps } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { getAuth } from 'firebase-admin/auth';
import { getMessaging } from 'firebase-admin/messaging';

function credentials() {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (!raw) throw new Error('FIREBASE_SERVICE_ACCOUNT env var is not set');
  // Accept raw JSON or base64-encoded JSON (easier to paste into Vercel).
  const json = raw.trim().startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8');
  return cert(JSON.parse(json));
}

if (!getApps().length) initializeApp({ credential: credentials() });

export const db = getFirestore();
export const auth = getAuth();
export const messaging = getMessaging();

export class HttpError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}

// Verifies the Firebase ID token sent as "Authorization: Bearer <token>" and loads the profile.
export async function requireUser(req) {
  const token = (req.headers.authorization || '').replace(/^Bearer /, '');
  if (!token) throw new HttpError(401, 'Missing auth token');
  let decoded;
  try { decoded = await auth.verifyIdToken(token); } catch { throw new HttpError(401, 'Invalid auth token'); }
  const snap = await db.collection('users').doc(decoded.uid).get();
  return { uid: decoded.uid, profile: snap.exists ? snap.data() : {} };
}

// Wraps a handler with CORS (the mobile app calls these cross-origin), JSON parsing and errors.
export function route(fn) {
  return async (req, res) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
    res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    if (req.method === 'OPTIONS') return res.status(204).end();
    if (req.method !== 'POST') return res.status(405).json({ error: 'Method not allowed' });
    try {
      const body = typeof req.body === 'string' ? JSON.parse(req.body || '{}') : req.body || {};
      const result = await fn(body, req);
      return res.status(200).json(result);
    } catch (e) {
      console.error(e);
      return res.status(e.status || 500).json({ error: e.message || 'Server error' });
    }
  };
}
