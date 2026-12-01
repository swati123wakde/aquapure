// GET-friendly health check that reports which integrations are configured (never the values).
export default function handler(req, res) {
  const has = (...k) => k.every((x) => !!process.env[x]);
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.status(200).json({
    ok: true,
    firebase: has('FIREBASE_SERVICE_ACCOUNT'),
    razorpay: has('RAZORPAY_KEY_ID', 'RAZORPAY_KEY_SECRET'),
    emailjs: has('EMAILJS_SERVICE_ID', 'EMAILJS_TEMPLATE_ID', 'EMAILJS_PUBLIC_KEY'),
    textbee: has('TEXTBEE_API_KEY', 'TEXTBEE_DEVICE_ID'),
  });
}
