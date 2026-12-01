# AquaPure — Water Purifier E-Commerce (Califnco Round 1)

An Android e-commerce app for water purifiers with **Customer** and **Dealer** roles, a live **Admin Panel** on Vercel, and a fully automated **daily AI Instagram post**. Everything runs on free tiers (₹0).

```
aquapure/
├── mobile/        Flutter Android app — customer + dealer (dark + amber theme)
├── admin/         React + Vite admin panel  +  /api serverless functions (Vercel)
├── automation/    n8n workflow + WAHA (docker-compose), GitHub Actions fallback script
├── firebase/      Firestore security rules
├── data/          54-product catalog (+ AI image prompts) → products.json / sheet CSV
└── scripts/       AI image generation (HF → Cloudinary) + Firestore seeding
```

## Architecture

```
 Android app (Flutter) ─Firestore SDK (realtime)──►  Firebase Auth + Firestore  ◄──realtime──  Admin panel (Vercel)
        │                                                   ▲                                       │
        └──── HTTPS + Firebase ID token ───►  Vercel /api functions (firebase-admin)  ◄─────────────┘
                                                │  razorpay-order / razorpay-verify  → Razorpay (test mode)
                                                │  notify   → FCM push · EmailJS email · TextBee SMS
                                                └  referral → wallet credits (server-only)

 n8n (cron 10:00 IST) → Google Sheet → Groq (caption+hashtags) → Hugging Face FLUX (image)
                     → Cloudinary (public URL) → Instagram Graph API → mark row posted
                                                └→ WAHA → WhatsApp Status (bonus)
```

## Feature checklist

| Requirement | Where |
|---|---|
| 50+ products (purifiers, dispensers, pumps, filters, spares) with matching images | `data/catalog.mjs` (54 items, each with a visual prompt) + `scripts/generate-images.mjs` |
| Customer: cart, checkout, order history, service booking, profile, push | `mobile/lib/screens/*` |
| Dealer: separate role, wholesale price, MOQ, bulk orders, order history, approval gate | `register_screen.dart`, `dealer_pending_screen.dart`, `models.dart#unitPrice` |
| Admin: orders, approve/reject dealers, service desk (+ products, dashboard) | `admin/src/pages/*` |
| Firebase Auth + Firestore + FCM | `mobile/lib/state/auth_controller.dart`, `services/push.dart`, `admin/api/_lib/notify.js` |
| Razorpay test checkout (server-priced order + signature verification) | `mobile/lib/screens/checkout_screen.dart` (razorpay_flutter), `admin/api/razorpay-*.js` |
| Maps / address (free) | `address_picker_screen.dart` — flutter_map + OpenStreetMap/CARTO tiles + Nominatim geocoding + GPS |
| Email + SMS | EmailJS + TextBee in `admin/api/_lib/notify.js` |
| Daily AI post (image + caption + hashtags), no manual work | `automation/n8n-daily-instagram-post.json` |
| **Bonus** WhatsApp Status via WAHA | same workflow, `docker-compose.yml` |
| **Bonus** polish | dark theme with amber accents + Settings → Dark / Light / System, pinch-zoom lightbox with Hero animation, referral system with wallet, animations (staggered cards, elastic success screen, animated tracking timeline, live row flash in admin) |
| Security | `firebase/firestore.rules` — users can't make themselves admin/approve themselves, can't raise wallet, dealers can't bulk-order until approved; payment amount computed on server |

---

## Setup (≈30 min)

### 1. Firebase (Spark / free plan)
1. Create a project at console.firebase.google.com → **Authentication → Email/Password: enable**.
2. **Firestore Database → Create** (production mode). Paste `firebase/firestore.rules` into **Rules → Publish** (or `firebase deploy --only firestore:rules` from `firebase/`).
3. **Project settings → Your apps → Add Web app** → copy the config (used by both app and admin).
4. **Add Android app** with package `com.aquapure.store` → download `google-services.json` into `mobile/` (needed for FCM).
5. **Project settings → Service accounts → Generate new private key** → save as `scripts/serviceAccount.json` (never commit it).

### 2. Product images + seed data
```bash
cd scripts && npm install
cp .env.example .env          # HF_TOKEN, Cloudinary cloud + unsigned preset, admin login
node --env-file=.env generate-images.mjs   # 54 FLUX product photos → Cloudinary (resumable)
npm run build-data                          # merges image URLs into data/products.json
node --env-file=.env seed.mjs               # writes products + creates the admin user
```
> Images are generated from a per-product description of what the item looks like (e.g. *"a stainless steel cylindrical inline UV water sterilizer chamber…"*), so each picture matches its name. Until you run the generator, products show a clean labelled placeholder.

### 3. Admin panel + API on Vercel
```bash
cd admin && npm install
cp .env.example .env.local    # VITE_FIREBASE_* for local dev
npm run dev                   # http://localhost:5173
```
Deploy: push the repo to GitHub → vercel.com → **New Project** → Root directory **`admin`** → add every variable from `admin/.env.example` (the `FIREBASE_SERVICE_ACCOUNT` can be the JSON or `base64 -w0 serviceAccount.json`). Check `https://<your-app>.vercel.app/api/health` — it shows which integrations are configured.

- **Razorpay**: dashboard in *Test mode* → API Keys → `rzp_test_…` id + secret. Test card `4111 1111 1111 1111`, any future expiry, any CVV; or UPI `success@razorpay`.
- **EmailJS**: add an email service + template whose *To* is `{{to_email}}`, subject `{{subject}}`, body `{{message}}`. In Account → Security enable *“Allow EmailJS API for non-browser applications”*.
- **TextBee**: install the TextBee app on a spare Android phone, register the device, copy API key + device id.

### 4. Mobile app (Flutter)
```bash
cd mobile
flutter pub get
dart run tool/setup_android.dart          # android/ folder, permissions, Razorpay ProGuard rules, appId com.aquapure.store
dart pub global activate flutterfire_cli
flutterfire configure --platforms=android --android-package-name=com.aquapure.store
cp tool/dart_defines.example.json tool/dart_defines.json    # API_URL = your Vercel URL, RAZORPAY_KEY_ID = rzp_test_…
flutter run --dart-define-from-file=tool/dart_defines.json
flutter build apk --release --dart-define-from-file=tool/dart_defines.json
```
The app saves its FCM token to `users/{uid}.fcmToken`; the Vercel `/api/notify` function pushes straight through Firebase Cloud Messaging. Theme: dark + amber by default — **Profile → Settings** switches Dark / Light / System. More detail in `mobile/README.md`.

**Accounts for the demo:** register a customer in the app; register a dealer (it waits on the *Application under review* screen until you approve it in Admin → Dealers — the app unlocks live); log into the admin panel with the `ADMIN_EMAIL`/`ADMIN_PASSWORD` from `scripts/.env`.

### 5. AI automation (n8n)
```bash
cd automation && cp .env.example .env    # Groq, HF, Cloudinary, Instagram, Google Sheet id, WAHA key
docker compose up -d                     # n8n → :5678, WAHA → :3000
```
1. Create a Google Sheet, rename the tab to **`products`**, *File → Import* `automation/products_sheet.csv`. Put its id in `GOOGLE_SHEET_ID`.
2. n8n → **Workflows → Import from file** → `n8n-daily-instagram-post.json` → open both Google Sheets nodes and select/create a Google Sheets OAuth credential.
3. **Instagram**: Instagram *Business/Creator* account linked to a Facebook Page → Meta developer app with `instagram_basic`, `instagram_content_publish`, `pages_show_list` → long-lived token + IG user id.
4. Click **Test workflow** once, then toggle **Active** — it runs daily at 10:00 IST with no manual input. Each run takes the next unposted product and marks it `posted=yes`.
5. **Bonus WhatsApp Status**: open `http://localhost:3000/dashboard`, start session `default`, scan the QR with the *secondary* number. The workflow posts the same image + caption to Status in parallel (failures don't block Instagram).

**Tool choices / alternatives (as the brief allows):** Groq `llama-3.3-70b-versatile` for captions (free, fast, JSON mode); Hugging Face Inference Providers `FLUX.1-schnell` for images (set `HF_IMAGE_MODEL` to swap models if the free quota is exhausted); CARTO basemap tiles (OpenStreetMap data, no key) instead of raw OSM tiles because OSM's tile policy discourages app traffic. If you prefer not to keep Docker running, `.github/workflows/daily-instagram.yml` runs the identical pipeline (`automation/daily-post.mjs`) free on GitHub Actions — add the keys as repo secrets and use *Run workflow* for a live demo.

---

## Screen-recording script (App → Admin → Firestore)
1. Split screen: phone (scrcpy) · Admin **Orders** page · Firestore console `orders` collection.
2. In the app: add an RO purifier to cart → Checkout → pick address on the map → **Pay with Razorpay** (test card) → success screen.
3. Admin panel: the order appears instantly with a toast, beep and green row flash (no refresh).
4. Firestore: show the new `orders/{id}` document (items, total, `payment.razorpayPaymentId`, `status: placed`).
5. In Admin set status → **Shipped** → phone receives the push notification, email + SMS; the order screen in the app updates live; Firestore `status` and `statusHistory` change.
6. Bonus: register a dealer → approve in Admin → app unlocks with wholesale prices; place a bulk order. Show Profile → Settings → Dark / Light / System, the image zoom and the referral code.
7. n8n: run the workflow → show the generated Instagram post and WhatsApp Status.

## Data model (Firestore)
- `users/{uid}` — name, email, phone, role (`customer|dealer|admin`), dealerStatus, businessName, gstin, addresses[], fcmToken, referralCode, walletBalance
- `products/{id}` — name, category, price, dealerPrice, minDealerQty, stock, warrantyMonths, features[], imageUrl, active
- `orders/{id}` — userId, type (`retail|bulk`), items[], subtotal, shipping, walletUsed, total, address{…lat,lng}, payment{method,status,razorpayPaymentId}, status, statusHistory[]
- `serviceRequests/{id}` — userId, type, productName, preferredDate, slot, address, notes, status, technician
- `referrals/{id}` — written only by the server
