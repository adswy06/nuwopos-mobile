import crypto from 'node:crypto';

const saJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
const flavor = process.env.FLAVOR || 'stg';
const repo = process.env.GITHUB_REPOSITORY || '';
const commitSha = (process.env.GITHUB_SHA || '').slice(0, 7);
const downloadUrl =
  process.env.APK_DOWNLOAD_URL ||
  (repo ? `https://github.com/${repo}/releases/download/apk-${flavor}-latest/app-${flavor}-release.apk` : '');

if (!saJson || !saJson.trim()) {
  console.log('FIREBASE_SERVICE_ACCOUNT_JSON tidak diset, lewati broadcast FCM.');
  process.exit(0);
}

const sa = JSON.parse(saJson);
const now = Math.floor(Date.now() / 1000);
const b64url = (obj) =>
  Buffer.from(JSON.stringify(obj))
    .toString('base64')
    .replace(/=/g, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');

const header = b64url({ alg: 'RS256', typ: 'JWT' });
const claim = b64url({
  iss: sa.client_email,
  scope: 'https://www.googleapis.com/auth/firebase.messaging',
  aud: 'https://oauth2.googleapis.com/token',
  exp: now + 3600,
  iat: now,
});

const sign = crypto.createSign('RSA-SHA256');
sign.update(`${header}.${claim}`);
const signature = sign
  .sign(sa.private_key, 'base64')
  .replace(/=/g, '')
  .replace(/\+/g, '-')
  .replace(/\//g, '_');

const jwt = `${header}.${claim}.${signature}`;

const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
  method: 'POST',
  headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
  body: new URLSearchParams({
    grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
    assertion: jwt,
  }),
});

const tokenData = await tokenRes.json();
if (!tokenRes.ok || !tokenData.access_token) {
  console.error('Gagal mengambil access token Google:', tokenData);
  process.exit(1);
}

const fcmRes = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
  method: 'POST',
  headers: {
    Authorization: `Bearer ${tokenData.access_token}`,
    'Content-Type': 'application/json',
  },
  body: JSON.stringify({
    message: {
      topic: 'app_updates',
      notification: {
        title: `Update NuwoPos (${flavor.toUpperCase()}) Tersedia`,
        body: `Versi terbaru (${commitSha || 'latest'}) sudah selesai di-build. Ketuk untuk lihat link unduhan.`,
      },
      data: {
        type: 'app_update',
        flavor,
        commit: commitSha,
        download_url: downloadUrl,
      },
    },
  }),
});

const fcmData = await fcmRes.json();
if (!fcmRes.ok) {
  console.error('Gagal mengirim notifikasi FCM:', fcmData);
  process.exit(1);
}

console.log('Notifikasi update FCM terkirim:', fcmData);
