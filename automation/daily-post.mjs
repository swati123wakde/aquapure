// Zero-infrastructure alternative to the n8n workflow: the same pipeline as a single script,
// scheduled by GitHub Actions (.github/workflows/daily-instagram.yml) — free and runs even
// when your laptop is off. Picks a product by rotating through the catalog by date (stateless).
//
//   node --env-file=.env automation/daily-post.mjs            # posts for real
//   DRY_RUN=1 node --env-file=.env automation/daily-post.mjs  # generates caption+image, skips Instagram
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const env = process.env;
const need = (k) => { if (!env[k]) throw new Error(`Missing env ${k}`); return env[k]; };
const dir = path.dirname(fileURLToPath(import.meta.url));
const products = JSON.parse(fs.readFileSync(path.join(dir, '..', 'data', 'products.json'), 'utf8'));
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// 1. Pick today's product (IST date) — every product gets a turn before any repeats.
const istDay = Math.floor((Date.now() + 5.5 * 3600e3) / 86400e3);
const product = products[(istDay + Number(env.OFFSET || 0)) % products.length];
console.log('Product:', product.name);

// 2. Caption + hashtags with Groq
async function caption() {
  const res = await fetch('https://api.groq.com/openai/v1/chat/completions', {
    method: 'POST',
    headers: { Authorization: `Bearer ${need('GROQ_API_KEY')}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      model: env.GROQ_MODEL || 'llama-3.3-70b-versatile', temperature: 0.9, response_format: { type: 'json_object' },
      messages: [
        { role: 'system', content: 'You are the social media manager of AquaPure, an Indian water purifier brand. Write an engaging Instagram caption (60-110 words, warm and benefit-led, 2-4 emojis, clear call to action, no prices, no hashtags in the caption). Return ONLY JSON: {"caption": string, "hashtags": string[12] (no # symbol, India-relevant), "scene": string (short phrase: realistic setting to photograph the product in)}' },
        { role: 'user', content: `Product: ${product.name}\nCategory: ${product.category}\nDescription: ${product.description}\nKey features: ${product.features.join(', ')}` },
      ],
    }),
  });
  if (!res.ok) throw new Error(`Groq ${res.status}: ${await res.text()}`);
  const ai = JSON.parse((await res.json()).choices[0].message.content);
  const tags = ai.hashtags.map((h) => '#' + String(h).replace(/^#/, '').replace(/[^\p{L}\p{N}_]/gu, '')).slice(0, 15).join(' ');
  const text = `${ai.caption}\n\n💧 ${product.name} — ₹${product.price.toLocaleString('en-IN')}\n🛒 Order now on the AquaPure app | Free installation on RO purifiers\n\n${tags}`;
  return { text: text.slice(0, 2200), scene: ai.scene };
}

// 3. Image with Hugging Face FLUX.1-schnell
async function image(scene, attempt = 1) {
  const prompt = `Professional advertising product photograph of ${product.imagePrompt}, ${scene || 'placed in a bright modern Indian kitchen'}, soft natural window light, shallow depth of field, photorealistic, high detail, no text, no logos, no watermark, no people`;
  const res = await fetch(`https://router.huggingface.co/hf-inference/models/${env.HF_IMAGE_MODEL || 'black-forest-labs/FLUX.1-schnell'}`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${need('HF_TOKEN')}`, 'Content-Type': 'application/json', Accept: 'image/png' },
    body: JSON.stringify({ inputs: prompt, parameters: { width: 1024, height: 1024, num_inference_steps: 4 } }),
  });
  if ((res.status === 503 || res.status === 429) && attempt < 5) { await sleep(15000 * attempt); return image(scene, attempt + 1); }
  if (!res.ok) throw new Error(`Hugging Face ${res.status}: ${await res.text()}`);
  return Buffer.from(await res.arrayBuffer());
}

// 4. Public hosting on Cloudinary (Instagram fetches the image from a public URL)
async function host(buf) {
  const form = new FormData();
  form.append('file', new Blob([buf], { type: 'image/png' }), 'post.png');
  form.append('upload_preset', need('CLOUDINARY_UPLOAD_PRESET'));
  form.append('folder', 'aquapure/instagram');
  const res = await fetch(`https://api.cloudinary.com/v1_1/${need('CLOUDINARY_CLOUD_NAME')}/image/upload`, { method: 'POST', body: form });
  const j = await res.json();
  if (!res.ok) throw new Error(`Cloudinary: ${j.error?.message}`);
  return j.secure_url.replace('/upload/', '/upload/f_jpg,q_90/'); // Instagram requires JPEG
}

// 5. Publish via the Instagram API (create container → wait → publish).
// Default: "Instagram API with Instagram Login" (graph.instagram.com) — no Facebook Page needed;
// the token comes from Meta App Dashboard → Instagram → API setup with Instagram business login.
// Set META_GRAPH_HOST=graph.facebook.com if you use the Facebook-Login flow instead.
async function publish(imageUrl, text) {
  const host = env.META_GRAPH_HOST || 'graph.instagram.com';
  const v = env.META_GRAPH_VERSION || 'v26.0';
  const base = `https://${host}/${v}/${need('IG_USER_ID')}`;
  const token = need('IG_ACCESS_TOKEN');
  const call = async (url, method = 'GET') => {
    const r = await fetch(url, { method });
    return r.json();
  };
  const c = await call(`${base}/media?${new URLSearchParams({ image_url: imageUrl, caption: text, access_token: token })}`, 'POST');
  if (!c.id) throw new Error(`IG create: ${JSON.stringify(c.error || c)}`);
  for (let i = 0; i < 12; i++) {
    const s = await call(`https://${host}/${v}/${c.id}?fields=status_code&access_token=${token}`);
    if (s.status_code === 'FINISHED') break;
    if (s.status_code === 'ERROR') throw new Error('IG container processing failed');
    await sleep(5000);
  }
  const p = await call(`${base}/media_publish?${new URLSearchParams({ creation_id: c.id, access_token: token })}`, 'POST');
  if (!p.id) throw new Error(`IG publish: ${JSON.stringify(p.error || p)}`);
  return p.id;
}

// 6. Bonus: WhatsApp Status via WAHA (only if WAHA_URL is reachable, e.g. self-hosted runner)
async function whatsappStatus(imageUrl, text) {
  if (!env.WAHA_URL) return 'skipped';
  const res = await fetch(`${env.WAHA_URL}/api/${env.WAHA_SESSION || 'default'}/status/image`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'X-Api-Key': env.WAHA_API_KEY || '' },
    body: JSON.stringify({ file: { mimetype: 'image/jpeg', filename: 'aquapure.jpg', url: imageUrl }, caption: text.split('\n\n#')[0] }),
  });
  return res.ok ? 'posted' : `failed ${res.status}`;
}

const cap = await caption();
console.log('\nCaption:\n' + cap.text + '\n');
const img = await image(cap.scene);
const url = await host(img);
console.log('Image:', url);
if (env.DRY_RUN) { console.log('DRY_RUN – not publishing.'); process.exit(0); }
const postId = await publish(url, cap.text);
console.log('✔ Instagram post published:', postId);
console.log('WhatsApp status:', await whatsappStatus(url, cap.text));
