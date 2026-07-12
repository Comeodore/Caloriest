'use strict';

// Relabel legacy food sources (tk / missing / unknown) by re-resolving each
// users/*/foods and users/*/ingredients doc through the live proxy chain
// zakaz -> silpo -> off -> gemini, then backfill users/*/dishes embedded
// ingredients' source by identity match against the ingredients collection.
// Diary entries are never touched. Dry-run by default; pass --apply to write.
// Usage: node migrate-foodsource.js [--apply] [--max-ai N]

const admin = require('firebase-admin');
const fs = require('fs');
const os = require('os');
const path = require('path');

const PROJECT_ID = 'caloriest-febf1';
const PROXY = 'https://caloriest-api.comeodore.services';
const KNOWN = new Set(['userCreated', 'zakaz', 'silpo', 'off', 'gemini']);
const FIREBASE_TOOLS_CONFIG = path.join(os.homedir(), '.config', 'configstore', 'firebase-tools.json');

const APPLY = process.argv.includes('--apply');
const MAX_AI = Number(process.argv[process.argv.indexOf('--max-ai') + 1]) || 30;

function setupAdc() {
  if (process.env.GOOGLE_APPLICATION_CREDENTIALS) return;
  const toolsConfig = JSON.parse(fs.readFileSync(FIREBASE_TOOLS_CONFIG, 'utf8'));
  const refreshToken = toolsConfig?.tokens?.refresh_token;
  if (!refreshToken) {
    console.error('ERROR: no refresh_token in firebase-tools config; run `firebase login`.');
    process.exit(1);
  }
  const adc = {
    type: 'authorized_user',
    client_id: '563584335869-fgrhgmd47bqnekij5i8b5pr03ho849e6.apps.googleusercontent.com',
    client_secret: 'j9iVZfS8kkCEFUPaAeJV0sAi',
    refresh_token: refreshToken,
  };
  const tempAdcPath = path.join(os.tmpdir(), `adc-migrate-${process.pid}.json`);
  fs.writeFileSync(tempAdcPath, JSON.stringify(adc), { mode: 0o600 });
  process.env.GOOGLE_APPLICATION_CREDENTIALS = tempAdcPath;
  process.env.GOOGLE_CLOUD_QUOTA_PROJECT = PROJECT_ID;
  process.on('exit', () => { try { fs.unlinkSync(tempAdcPath); } catch (_) {} });
}

function adminToken() {
  const token = process.env.CALORIEST_ADMIN_TOKEN;
  if (!token) {
    console.error('ERROR: set CALORIEST_ADMIN_TOKEN (proxy .env ADMIN_TOKEN on the mini-PC).');
    process.exit(1);
  }
  return token.trim();
}

const PACKAGING = /^\d+([.,]\d+)?(мл|л|г|кг|шт|ml|l|g|kg|pcs)?$/i;

function tokens(s) {
  return String(s || '')
    .toLowerCase()
    .replace(/[^\p{L}\p{N}%.,]+/gu, ' ')
    .split(/\s+/)
    .filter(t => t.length >= 2 && !PACKAGING.test(t));
}

function nameMatches(docName, hitName) {
  const a = tokens(docName);
  const b = new Set(tokens(hitName));
  if (!a.length || !b.size) return false;
  const contained = a.filter(t => b.has(t)).length;
  return contained >= Math.ceil(a.length * 0.8) || [...b].every(t => a.includes(t));
}

function brandMatches(docBrand, hitBrand) {
  if (!docBrand || !hitBrand) return true;
  const a = tokens(docBrand).join(' ');
  const b = tokens(hitBrand).join(' ');
  return a === b || a.includes(b) || b.includes(a);
}

function sourceFromSlug(slug) {
  const prefix = String(slug || '').split(':')[0];
  return KNOWN.has(prefix) ? prefix : null;
}

async function proxyGet(token, pathname, params) {
  const url = new URL(PROXY + pathname);
  for (const [k, v] of Object.entries(params || {})) url.searchParams.set(k, v);
  const res = await fetch(url, { headers: { 'X-Admin-Token': token } });
  if (res.status === 404) return null;
  if (res.status === 429) return { rateLimited: true };
  if (!res.ok) throw new Error(`${pathname} -> ${res.status}`);
  return res.json();
}

let aiCalls = 0;

async function resolveDoc(token, d) {
  if (d.barcode) {
    const product = await proxyGet(token, `/v1/barcode/${encodeURIComponent(d.barcode)}`);
    if (product?.found && KNOWN.has(product.source)) return { source: product.source, via: 'barcode' };
  }
  const search = await proxyGet(token, '/v1/search', { q: [d.name, d.brand].filter(Boolean).join(' '), page: 0 });
  for (const hit of search?.items || []) {
    if (nameMatches(d.name, hit.name) && brandMatches(d.brand, hit.brand)) {
      const source = sourceFromSlug(hit.slug);
      if (source) return { source, via: 'search' };
    }
  }
  if (aiCalls >= MAX_AI) return { source: null, via: 'ai-budget-exhausted' };
  aiCalls += 1;
  await new Promise(r => setTimeout(r, 13000));
  const ai = await proxyGet(token, '/v1/ai', { q: d.name });
  if (ai?.rateLimited) return { source: null, via: 'ai-rate-limited' };
  if (ai?.found) return { source: 'gemini', via: 'ai' };
  return { source: null, via: 'unresolved' };
}

function identityKey(name, brand) {
  return `${tokens(name).join(' ')}|${tokens(brand).join(' ')}`;
}

async function main() {
  setupAdc();
  admin.initializeApp({ projectId: PROJECT_ID });
  const db = admin.firestore();

  const users = await db.collection('users').listDocuments();
  console.log(`mode=${APPLY ? 'APPLY' : 'DRY-RUN'} users=${users.length}`);
  const token = adminToken();

  const unresolved = [];
  let relabelled = 0;

  for (const userRef of users) {
    for (const coll of ['foods', 'ingredients']) {
      const snap = await userRef.collection(coll).get();
      for (const doc of snap.docs) {
        const d = doc.data();
        const src = d.source === undefined ? '<missing>' : String(d.source);
        if (KNOWN.has(src)) continue;
        const { source, via } = await resolveDoc(token, d);
        const label = `${userRef.id}/${coll}/${doc.id} "${d.name}" brand="${d.brand || ''}" barcode="${d.barcode || ''}"`;
        if (!source) {
          unresolved.push(`[${via}] ${label}`);
          console.log(`  UNRESOLVED (${via}): ${label}`);
          continue;
        }
        console.log(`  ${src} -> ${source} (${via}): ${label}`);
        relabelled += 1;
        if (APPLY) await doc.ref.update({ source });
      }
    }
  }

  let dishesTouched = 0;
  let dishIngredientsStamped = 0;
  const dishUnmatched = [];
  for (const userRef of users) {
    const historySnap = await userRef.collection('ingredients').get();
    const historyByIdentity = new Map();
    for (const doc of historySnap.docs) {
      const d = doc.data();
      if (KNOWN.has(String(d.source))) historyByIdentity.set(identityKey(d.name, d.brand), d.source);
    }
    const dishSnap = await userRef.collection('dishes').get();
    for (const doc of dishSnap.docs) {
      const d = doc.data();
      let changed = false;
      const ingredients = (d.ingredients || []).map(ing => {
        if (ing.source && KNOWN.has(String(ing.source))) return ing;
        const source = historyByIdentity.get(identityKey(ing.name, ing.brand));
        if (!source) {
          dishUnmatched.push(`${userRef.id}/dishes/${doc.id} "${ing.name}" brand="${ing.brand || ''}"`);
          return ing;
        }
        changed = true;
        dishIngredientsStamped += 1;
        console.log(`  dish ${doc.id} "${d.name}": ingredient "${ing.name}" -> ${source}`);
        return { ...ing, source };
      });
      if (changed) {
        dishesTouched += 1;
        if (APPLY) await doc.ref.update({ ingredients });
      }
    }
  }

  console.log(`\nrelabelled=${relabelled} unresolved=${unresolved.length} aiCalls=${aiCalls}`);
  console.log(`dishesTouched=${dishesTouched} dishIngredientsStamped=${dishIngredientsStamped} dishUnmatched=${dishUnmatched.length}`);
  for (const u of unresolved) console.log(`  UNRESOLVED ${u}`);
  for (const u of dishUnmatched) console.log(`  DISH-UNMATCHED ${u}`);
  if (!APPLY) console.log('\nDry run only — re-run with --apply to write.');
}

main().then(() => process.exit(0)).catch(err => { console.error(err); process.exit(1); });
