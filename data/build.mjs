// Builds data/products.json and automation/products_sheet.csv from catalog.mjs,
// merging AI image URLs from data/images.json when they exist.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { products } from './catalog.mjs';

const dir = path.dirname(fileURLToPath(import.meta.url));
const imagesFile = path.join(dir, 'images.json');
const images = fs.existsSync(imagesFile) ? JSON.parse(fs.readFileSync(imagesFile, 'utf8')) : {};

const out = products.map((p) => ({ ...p, imageUrl: images[p.id] || p.imageUrl }));
fs.writeFileSync(path.join(dir, 'products.json'), JSON.stringify(out, null, 2));

const esc = (v) => `"${String(v ?? '').replace(/"/g, '""')}"`;
const header = ['id', 'name', 'category', 'price', 'description', 'features', 'image_prompt', 'posted', 'posted_at', 'ig_post_id'];
const rows = out.map((p) => [p.id, p.name, p.category, p.price, p.description, p.features.join(' | '), p.imagePrompt, 'no', '', '']);
fs.writeFileSync(path.join(dir, '..', 'automation', 'products_sheet.csv'),
  [header, ...rows].map((r) => r.map(esc).join(',')).join('\n') + '\n');

console.log(`Wrote ${out.length} products (${Object.keys(images).length} with AI images).`);
