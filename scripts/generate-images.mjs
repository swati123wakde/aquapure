// Generates a realistic product photo for every catalog item with Hugging Face (FLUX.1-schnell)
// and uploads it to Cloudinary. Results are cached in data/images.json, so the script can be
// re-run safely (it skips products that already have an image).
//
//   cd scripts && node --env-file=.env generate-images.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { products } from '../data/catalog.mjs';

const { HF_TOKEN, CLOUDINARY_CLOUD_NAME, CLOUDINARY_UPLOAD_PRESET } = process.env;
const HF_MODEL = process.env.HF_MODEL || 'black-forest-labs/FLUX.1-schnell';
if (!HF_TOKEN || !CLOUDINARY_CLOUD_NAME || !CLOUDINARY_UPLOAD_PRESET) {
  console.error('Set HF_TOKEN, CLOUDINARY_CLOUD_NAME and CLOUDINARY_UPLOAD_PRESET (see .env.example)');
  process.exit(1);
}

const dir = path.dirname(fileURLToPath(import.meta.url));
const cacheFile = path.join(dir, '..', 'data', 'images.json');
const cache = fs.existsSync(cacheFile) ? JSON.parse(fs.readFileSync(cacheFile, 'utf8')) : {};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const promptFor = (p) =>
  `Professional e-commerce product photograph of ${p.imagePrompt}. ` +
  'Single product centered, isolated on a pure white seamless background, soft studio lighting, ' +
  'subtle shadow, sharp focus, photorealistic, high detail, no text, no watermark, no people.';

async function generate(p, attempt = 1) {
  const res = await fetch(`https://router.huggingface.co/hf-inference/models/${HF_MODEL}`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${HF_TOKEN}`, 'Content-Type': 'application/json', Accept: 'image/png' },
    body: JSON.stringify({ inputs: promptFor(p), parameters: { width: 768, height: 768, num_inference_steps: 4 } }),
  });
  if (res.status === 503 || res.status === 429) {
    if (attempt > 5) throw new Error(`HF busy after ${attempt} attempts`);
    await sleep(10000 * attempt);
    return generate(p, attempt + 1);
  }
  if (!res.ok) throw new Error(`HF ${res.status}: ${await res.text()}`);
  return Buffer.from(await res.arrayBuffer());
}

async function upload(p, buffer) {
  const form = new FormData();
  form.append('file', new Blob([buffer], { type: 'image/png' }), `${p.id}.png`);
  form.append('upload_preset', CLOUDINARY_UPLOAD_PRESET);
  form.append('folder', 'aquapure/products');
  form.append('public_id', p.id);
  const res = await fetch(`https://api.cloudinary.com/v1_1/${CLOUDINARY_CLOUD_NAME}/image/upload`, { method: 'POST', body: form });
  const json = await res.json();
  if (!res.ok) throw new Error(`Cloudinary: ${json.error?.message}`);
  // f_auto,q_auto = automatic WebP/AVIF + compression for fast mobile loading
  return json.secure_url.replace('/upload/', '/upload/f_auto,q_auto,w_800/');
}

let done = 0;
for (const p of products) {
  if (cache[p.id]) { done++; continue; }
  try {
    process.stdout.write(`[${done + 1}/${products.length}] ${p.name} … `);
    const img = await generate(p);
    cache[p.id] = await upload(p, img);
    fs.writeFileSync(cacheFile, JSON.stringify(cache, null, 2));
    console.log('ok');
    done++;
  } catch (e) {
    console.log(`FAILED – ${e.message}`);
  }
}
console.log(`\n${done}/${products.length} products have images. Now run: npm run build-data && npm run seed`);
