// Push (FCM), email (EmailJS) and SMS (TextBee) senders. Each channel is optional:
// if its env vars are missing it is skipped and reported as "not configured".
import { messaging } from './admin.js';

export async function sendPush(token, title, body, data = {}) {
  if (!token) return 'no device token';
  await messaging.send({
    token,
    notification: { title, body },
    data: Object.fromEntries(Object.entries(data).map(([k, v]) => [k, String(v)])),
    android: { priority: 'high', notification: { channelId: 'orders', color: '#0284C7', sound: 'default' } },
  });
  return 'sent';
}

export async function sendEmail({ to, name, subject, message }) {
  const { EMAILJS_SERVICE_ID, EMAILJS_TEMPLATE_ID, EMAILJS_PUBLIC_KEY, EMAILJS_PRIVATE_KEY } = process.env;
  if (!EMAILJS_SERVICE_ID || !EMAILJS_TEMPLATE_ID || !EMAILJS_PUBLIC_KEY) return 'not configured';
  if (!to) return 'no email';
  const res = await fetch('https://api.emailjs.com/api/v1.0/email/send', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      service_id: EMAILJS_SERVICE_ID,
      template_id: EMAILJS_TEMPLATE_ID,
      user_id: EMAILJS_PUBLIC_KEY,
      accessToken: EMAILJS_PRIVATE_KEY,
      template_params: { to_email: to, to_name: name, subject, message },
    }),
  });
  if (!res.ok) throw new Error(`EmailJS ${res.status}: ${await res.text()}`);
  return 'sent';
}

export async function sendSms(phone, message) {
  const { TEXTBEE_API_KEY, TEXTBEE_DEVICE_ID } = process.env;
  if (!TEXTBEE_API_KEY || !TEXTBEE_DEVICE_ID) return 'not configured';
  const digits = String(phone || '').replace(/\D/g, '').slice(-10);
  if (digits.length !== 10) return 'no phone';
  const res = await fetch(`https://api.textbee.dev/api/v1/gateway/devices/${TEXTBEE_DEVICE_ID}/send-sms`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'x-api-key': TEXTBEE_API_KEY },
    body: JSON.stringify({ recipients: [`+91${digits}`], message }),
  });
  if (!res.ok) throw new Error(`TextBee ${res.status}: ${await res.text()}`);
  return 'sent';
}

// Runs all channels in parallel and never throws — one failing channel must not block the others.
export async function sendAll({ token, email, name, phone, title, body, data }) {
  const settle = (p) => p.then((v) => v, (e) => `error: ${e.message}`);
  const [push, mail, sms] = await Promise.all([
    settle(sendPush(token, title, body, data)),
    settle(sendEmail({ to: email, name, subject: title, message: body })),
    settle(sendSms(phone, `AquaPure: ${body}`)),
  ]);
  return { push, email: mail, sms };
}
