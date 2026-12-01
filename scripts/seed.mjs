// Seeds Firestore with the product catalog and creates the first Admin account.
//   cd scripts && npm i && node --env-file=.env seed.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { initializeApp, cert } from 'firebase-admin/app';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';
import { getAuth } from 'firebase-admin/auth';

const dir = path.dirname(fileURLToPath(import.meta.url));
const credPath = path.resolve(dir, process.env.GOOGLE_APPLICATION_CREDENTIALS || './serviceAccount.json');
initializeApp({ credential: cert(JSON.parse(fs.readFileSync(credPath, 'utf8'))) });
const db = getFirestore();

const products = JSON.parse(fs.readFileSync(path.join(dir, '..', 'data', 'products.json'), 'utf8'));
const batch = db.batch();
for (const { imagePrompt, ...p } of products) {
  batch.set(db.collection('products').doc(p.id), { ...p, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
}
await batch.commit();
console.log(`✔ ${products.length} products written`);

const email = process.env.ADMIN_EMAIL || 'admin@aquapure.test';
const password = process.env.ADMIN_PASSWORD || 'Admin@12345';
let user;
try { user = await getAuth().getUserByEmail(email); }
catch { user = await getAuth().createUser({ email, password, displayName: 'AquaPure Admin' }); }
await db.collection('users').doc(user.uid).set({
  name: 'AquaPure Admin', email, role: 'admin', createdAt: FieldValue.serverTimestamp(),
}, { merge: true });
console.log(`✔ admin account ready: ${email}`);
process.exit(0);
