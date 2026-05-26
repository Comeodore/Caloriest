'use strict';

const https = require('https');
const path = require('path');
const os = require('os');

const PROJECT_ID = process.env.PROJECT_ID || 'caloriest-febf1';
const UID = process.env.UID || '0xrZKBrn9VYyn6IcHvJEQp4cRnw2';
const DAY = process.env.DAY || '2026-05-26';

const FIREBASE_CLI_CONFIG = path.join(
  os.homedir(), '.config', 'configstore', 'firebase-tools.json'
);

const FIRESTORE_BASE = `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents`;

function loadAccessToken() {
  let config;
  try {
    config = require(FIREBASE_CLI_CONFIG);
  } catch {
    return null;
  }
  return (config && config.tokens && config.tokens.access_token) || null;
}

function httpsRequest(method, url, body, token) {
  return new Promise((resolve, reject) => {
    const parsed = new URL(url);
    const payload = body ? JSON.stringify(body) : null;
    const options = {
      hostname: parsed.hostname,
      path: parsed.pathname + parsed.search,
      method,
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
        ...(payload ? { 'Content-Length': Buffer.byteLength(payload) } : {}),
      },
    };
    const req = https.request(options, res => {
      let data = '';
      res.on('data', chunk => { data += chunk; });
      res.on('end', () => {
        if (res.statusCode >= 200 && res.statusCode < 300) {
          resolve(JSON.parse(data));
        } else {
          reject(new Error(`HTTP ${res.statusCode}: ${data}`));
        }
      });
    });
    req.on('error', reject);
    if (payload) req.write(payload);
    req.end();
  });
}

function serverTimestampValue() {
  return { timestampValue: new Date().toISOString() };
}

function firestoreValue(value) {
  if (value === null || value === undefined) return { nullValue: null };
  if (typeof value === 'string') return { stringValue: value };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') {
    if (Number.isInteger(value)) return { integerValue: String(value) };
    return { doubleValue: value };
  }
  if (typeof value === 'object') {
    const fields = {};
    for (const [k, v] of Object.entries(value)) {
      fields[k] = firestoreValue(v);
    }
    return { mapValue: { fields } };
  }
  throw new Error(`Unsupported value type: ${typeof value}`);
}

function buildDocument(data) {
  const fields = {};
  for (const [k, v] of Object.entries(data)) {
    if (k === 'createdAt' || k === 'updatedAt') {
      fields[k] = serverTimestampValue();
    } else {
      fields[k] = firestoreValue(v);
    }
  }
  return { fields };
}

function randomDocId() {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  return Array.from({ length: 20 }, () => chars[Math.floor(Math.random() * chars.length)]).join('');
}

const foods = [
  {
    name: 'Oatmeal, cooked',
    per100g: { kcal: 71, p: 2.5, f: 1.4, c: 12 },
    defaultServingG: 250,
    source: 'userCreated',
    isFavorite: false,
  },
  {
    name: 'Grilled chicken breast',
    per100g: { kcal: 165, p: 31, f: 3.6, c: 0 },
    defaultServingG: 150,
    source: 'userCreated',
    isFavorite: false,
  },
  {
    name: 'Salmon fillet, baked',
    per100g: { kcal: 208, p: 22, f: 13, c: 0 },
    defaultServingG: 140,
    source: 'userCreated',
    isFavorite: false,
  },
  {
    name: 'Apple, raw',
    per100g: { kcal: 52, p: 0.3, f: 0.2, c: 14 },
    defaultServingG: 180,
    source: 'userCreated',
    isFavorite: false,
  },
];

const diaryEntries = [
  { meal: 'breakfast', grams: 250, cachedMacros: { kcal: 177.5, p: 6.25, f: 3.5, c: 30 }, name: 'Oatmeal, cooked' },
  { meal: 'lunch',     grams: 150, cachedMacros: { kcal: 247.5, p: 46.5, f: 5.4, c: 0  }, name: 'Grilled chicken breast' },
  { meal: 'dinner',    grams: 140, cachedMacros: { kcal: 291.2, p: 30.8, f: 18.2, c: 0 }, name: 'Salmon fillet, baked' },
  { meal: 'other',     grams: 180, cachedMacros: { kcal: 93.6,  p: 0.54, f: 0.36, c: 25.2 }, name: 'Apple, raw' },
];

(async () => {
  const token = loadAccessToken();
  if (!token) {
    console.error(
      'No access token found at ~/.config/configstore/firebase-tools.json.\n' +
      'Run `firebase login` and retry.'
    );
    process.exit(1);
  }
  console.log('ADC: using Firebase CLI access token from configstore.');

  const foodIds = [];

  for (let i = 0; i < foods.length; i++) {
    const foodId = randomDocId();
    const url = `${FIRESTORE_BASE}/users/${UID}/foods/${foodId}`;
    const doc = buildDocument({ ...foods[i], createdAt: 'SERVER', updatedAt: 'SERVER' });
    await httpsRequest('PATCH', url, doc, token);
    foodIds.push(foodId);
    console.log(`Created food [${i + 1}/${foods.length}]: "${foods[i].name}" -> ${foodId}`);
  }

  for (let i = 0; i < diaryEntries.length; i++) {
    const entryId = randomDocId();
    const url = `${FIRESTORE_BASE}/users/${UID}/diary/${entryId}`;
    const entry = {
      day: DAY,
      meal: diaryEntries[i].meal,
      foodId: foodIds[i],
      grams: diaryEntries[i].grams,
      cachedMacros: diaryEntries[i].cachedMacros,
      name: diaryEntries[i].name,
      createdAt: 'SERVER',
      updatedAt: 'SERVER',
    };
    const doc = buildDocument(entry);
    await httpsRequest('PATCH', url, doc, token);
    console.log(`Created diary entry [${i + 1}/${diaryEntries.length}]: [${entry.meal}] "${entry.name}"`);
  }

  console.log(`\nSeeded ${foods.length} foods and ${diaryEntries.length} diary entries.`);

  const listUrl = `${FIRESTORE_BASE}/users/${UID}/diary?pageSize=20`;
  const listResult = await httpsRequest('GET', listUrl, null, token);
  const docs = listResult.documents || [];
  const todayDocs = docs.filter(d => {
    const dayField = d.fields && d.fields.day;
    return dayField && (dayField.stringValue === DAY);
  });
  console.log(`\nRead-back: ${todayDocs.length} diary doc(s) for day ${DAY}:`);
  todayDocs.forEach(d => {
    const f = d.fields;
    const meal = f.meal && f.meal.stringValue;
    const name = f.name && f.name.stringValue;
    const kcal = f.cachedMacros && f.cachedMacros.mapValue && f.cachedMacros.mapValue.fields.kcal;
    const kcalVal = kcal && (kcal.doubleValue || kcal.integerValue);
    console.log(`  [${meal}] ${name}  kcal=${kcalVal}`);
  });

  process.exit(0);
})().catch(err => {
  console.error('\nSeed failed:', err.message);
  process.exit(1);
});
