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

// 2. Caption + hashtags with Groq. Tries several current models in order, because Groq retires
// models and accounts can have different model access.
const GROQ_MODELS = [env.GROQ_MODEL, 'openai/gpt-oss-120b', 'llama-3.3-70b-versatile', 'openai/gpt-oss-20b', 'llama-3.1-8b-instant']
  .filter(Boolean);

async function groq(model, messages, jsonMode) {
  const res = await fetch('https://api.groq.com/openai/v1/chat/completions', {
    method: 'POST',
    headers: { Authorization: `Bearer ${need('GROQ_API_KEY')}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ model, temperature: 0.9, messages, ...(jsonMode ? { response_format: { type: 'json_object' } } : {}) }),
  });
  const text = await res.text();
  return { ok: res.ok, status: res.status, text };
}

async function caption() {
  const messages = [
    { role: 'system', content: 'You are the social media manager of AquaPure, an Indian water purifier brand. Write an engaging Instagram caption (60-110 words, warm and benefit-led, 2-4 emojis, clear call to action, no prices, no hashtags in the caption). Return ONLY a JSON object: {"caption": string, "hashtags": string[12] (no # symbol, India-relevant), "scene": string (short phrase: realistic setting to photograph the product in)}' },
    { role: 'user', content: `Product: ${product.name}\nCategory: ${product.category}\nDescription: ${product.description}\nKey features: ${product.features.join(', ')}` },
  ];
  let ai; let lastErr = '';
  for (const model of GROQ_MODELS) {
    for (const jsonMode of [true, false]) {
      const r = await groq(model, messages, jsonMode);
      if (!r.ok) {
        lastErr = `Groq ${r.status} (${model}): ${r.text.slice(0, 200)}`;
        if (r.status === 404 || /model/i.test(r.text)) break; // model unavailable → next model
        continue; // e.g. JSON mode unsupported → retry without it
      }
      try {
        const content = JSON.parse(r.text).choices[0].message.content;
        ai = JSON.parse(content.slice(content.indexOf('{'), content.lastIndexOf('}') + 1));
        console.log('Caption model:', model);
        break;
      } catch { lastErr = `Groq (${model}) returned non-JSON caption`; }
    }
    if (ai) break;
  }
  if (!ai) throw new Error(lastErr);
  const tags = (ai.hashtags || []).map((h) => '#' + String(h).replace(/^#/, '').replace(/[^\p{L}\p{N}_]/gu, '')).filter((h) => h.length > 1).slice(0, 15).join(' ');
  const text = `${ai.caption}\n\n💧 ${product.name} — ₹${product.price.toLocaleString('en-IN')}\n🛒 Order now on the AquaPure app | Free installation on RO purifiers\n\n${tags}`;
  return { text: text.slice(0, 2200), scene: ai.scene };
}

// 3. Image with FLUX.1 [schnell] on Cloudflare Workers AI (free daily allowance, no card)
// Fallback when Cloudflare's free allowance is used up: Pollinations' keyless image endpoint (FLUX).
async function imagePollinations(prompt) {
  const url = `https://image.pollinations.ai/prompt/${encodeURIComponent(prompt)}?width=1024&height=1024&model=flux&nologo=true&seed=${Date.now() % 100000}`;
  for (let attempt = 1; attempt <= 3; attempt++) {
    const res = await fetch(url, { headers: { 'User-Agent': 'AquaPure-daily-post/1.0' } });
    const type = res.headers.get('content-type') || '';
    if (res.ok && type.startsWith('image/')) {
      console.log('Image source: Pollinations (FLUX)');
      return Buffer.from(await res.arrayBuffer());
    }
    console.log(`Pollinations attempt ${attempt}: ${res.status} ${type}`);
    await sleep(16000);
  }
  throw new Error('Pollinations image generation failed');
}

// Fallback 1: FLUX.1 [schnell] on the official Hugging Face Space (free ZeroGPU quota, uses HF_TOKEN).
async function imageHfSpace(prompt) {
  const { Client } = await import('@gradio/client');
  const opts = env.HF_TOKEN ? { hf_token: env.HF_TOKEN } : {};
  for (let attempt = 1; attempt <= 3; attempt++) {
    try {
      const app = await Client.connect('black-forest-labs/FLUX.1-schnell', opts);
      const result = await app.predict('/infer', [prompt, 0, true, 1024, 1024, 4]);
      const file = Array.isArray(result.data) ? result.data[0] : result.data;
      const url = typeof file === 'string' ? file : file?.url;
      if (!url) throw new Error('no image url in result: ' + JSON.stringify(result.data).slice(0, 200));
      const res = await fetch(url, env.HF_TOKEN ? { headers: { Authorization: `Bearer ${env.HF_TOKEN}` } } : {});
      if (!res.ok) throw new Error(`download ${res.status}`);
      console.log('Image source: FLUX.1 [schnell] on Hugging Face Space');
      return Buffer.from(await res.arrayBuffer());
    } catch (e) {
      console.log(`HF Space attempt ${attempt}: ${String(e?.message || e).slice(0, 200)}`);
      if (attempt < 3) await sleep(10000);
    }
  }
  throw new Error('HF Space image generation failed');
}

async function image(scene, attempt = 1) {
  try { return await imageCloudflare(scene, attempt); }
  catch (e) { console.log(`Cloudflare image failed (${String(e.message).slice(0, 120)}) → trying Hugging Face Space`); }
  try { return await imageHfSpace(imagePromptFor(scene)); }
  catch (e) { console.log(`${e.message} → trying Pollinations`); }
  return imagePollinations(imagePromptFor(scene));
}

const imagePromptFor = (scene) => `Professional advertising product photograph of ${product.imagePrompt}, ${scene || 'placed in a bright modern Indian kitchen'}, soft natural window light, shallow depth of field, photorealistic, high detail, no text, no logos, no watermark, no people`;

async function imageCloudflare(scene, attempt = 1) {
  if (!env.CF_ACCOUNT_ID || !env.CF_API_TOKEN) throw new Error('Cloudflare not configured');
  const prompt = imagePromptFor(scene);
  const res = await fetch(`https://api.cloudflare.com/client/v4/accounts/${env.CF_ACCOUNT_ID}/ai/run/@cf/black-forest-labs/flux-1-schnell`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${env.CF_API_TOKEN}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ prompt, steps: 4 }),
  });
  const json = await res.json().catch(() => ({}));
  if ((res.status === 429 || res.status >= 500) && attempt < 3 && !JSON.stringify(json).includes('4006')) {
    await sleep(10000 * attempt); return imageCloudflare(scene, attempt + 1);
  }
  if (!res.ok || !json?.result?.image) throw new Error(`Cloudflare ${res.status}: ${JSON.stringify(json.errors || json).slice(0, 300)}`);
  return Buffer.from(json.result.image, 'base64');
}

// 4. Public hosting on Cloudinary (Instagram fetches the image from a public URL)
async function host(buf) {
  const form = new FormData();
  form.append('file', new Blob([buf]), 'post.jpg');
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
let postId;
if (env.MAKE_WEBHOOK_URL) {
  // Hand the finished post to a Make.com scenario (Custom webhook → Instagram for Business: Create a Photo Post).
  const r = await fetch(env.MAKE_WEBHOOK_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ image_url: url, caption: cap.text, product: product.name, product_id: product.id }),
  });
  if (!r.ok) throw new Error(`Make webhook ${r.status}: ${await r.text()}`);
  postId = 'sent to Make.com → Instagram';
} else if (env.IG_USER_ID && env.IG_ACCESS_TOKEN) {
  postId = await publish(url, cap.text);
} else {
  postId = 'skipped (no Instagram credentials configured)';
}
console.log('✔ Instagram:', postId);

// Show today's generated post on the GitHub Actions run page.
if (env.GITHUB_STEP_SUMMARY) {
  fs.appendFileSync(env.GITHUB_STEP_SUMMARY, [
    `## 💧 AquaPure daily AI post — ${new Date().toLocaleDateString('en-IN', { timeZone: 'Asia/Kolkata', dateStyle: 'full' })}`,
    `**Product:** ${product.name} (₹${product.price.toLocaleString('en-IN')})`,
    '', `<img src="${url}" width="420" alt="AI-generated product image">`, '',
    '**AI caption (Groq):**', '', '```', cap.text, '```',
    '', `**Image:** AI-generated with FLUX (Cloudflare Workers AI / Hugging Face Space fallback) → hosted on Cloudinary: ${url}`,
    `**Instagram:** ${postId}`, '',
  ].join('\n'));
}
console.log('WhatsApp status:', await whatsappStatus(url, cap.text));
