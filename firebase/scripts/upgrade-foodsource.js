'use strict';

// Phase A: upgrade gemini-labelled library docs to retailer versions
//   --candidates            dump search candidates per gemini doc (JSON to stdout file arg)
//   --apply-upgrade FILE    apply reviewed decisions {docPath: slug|null}; full field replace
// Phase B: dedupe users/*/foods and users/*/ingredients (per user, per collection)
//   --dedupe-plan           dump duplicate groups with proposed winner/losers
//   --apply-dedupe FILE     apply reviewed plan: remap diary foodId / dish ingredientId, delete losers
// Auth: CALORIEST_ADMIN_TOKEN for the proxy; firebase CLI refresh token as ADC.

const admin = require('firebase-admin');
const fs = require('fs');
const os = require('os');
const path = require('path');

const PROJECT_ID = 'caloriest-febf1';
const PROXY = 'https://caloriest-api.comeodore.services';
const PRIORITY = { zakaz: 0, silpo: 0, off: 1, gemini: 2, userCreated: 3 };
const FIREBASE_TOOLS_CONFIG = path.join(os.homedir(), '.config', 'configstore', 'firebase-tools.json');

function setupAdc() {
  if (process.env.GOOGLE_APPLICATION_CREDENTIALS) return;
  const toolsConfig = JSON.parse(fs.readFileSync(FIREBASE_TOOLS_CONFIG, 'utf8'));
  const refreshToken = toolsConfig?.tokens?.refresh_token;
  if (!refreshToken) { console.error('ERROR: run `firebase login`.'); process.exit(1); }
  const adc = {
    type: 'authorized_user',
    client_id: '563584335869-fgrhgmd47bqnekij5i8b5pr03ho849e6.apps.googleusercontent.com',
    client_secret: 'j9iVZfS8kkCEFUPaAeJV0sAi',
    refresh_token: refreshToken,
  };
  const tempAdcPath = path.join(os.tmpdir(), `adc-upgrade-${process.pid}.json`);
  fs.writeFileSync(tempAdcPath, JSON.stringify(adc), { mode: 0o600 });
  process.env.GOOGLE_APPLICATION_CREDENTIALS = tempAdcPath;
  process.env.GOOGLE_CLOUD_QUOTA_PROJECT = PROJECT_ID;
  process.on('exit', () => { try { fs.unlinkSync(tempAdcPath); } catch (_) {} });
}

function adminToken() {
  const token = process.env.CALORIEST_ADMIN_TOKEN;
  if (!token) { console.error('ERROR: set CALORIEST_ADMIN_TOKEN.'); process.exit(1); }
  return token.trim();
}

async function proxyGet(token, pathname, params) {
  const url = new URL(PROXY + pathname);
  for (const [k, v] of Object.entries(params || {})) url.searchParams.set(k, v);
  const res = await fetch(url, { headers: { 'X-Admin-Token': token } });
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`${pathname} -> ${res.status}`);
  return res.json();
}

function norm(s) {
  return String(s || '').toLowerCase().replace(/[^\p{L}\p{N}%]+/gu, ' ').trim().replace(/\s+/g, ' ');
}

async function forEachLibraryDoc(db, fn) {
  const users = await db.collection('users').listDocuments();
  for (const userRef of users) {
    for (const coll of ['foods', 'ingredients']) {
      const snap = await userRef.collection(coll).get();
      for (const doc of snap.docs) await fn(userRef, coll, doc);
    }
  }
}

async function collectCandidates(db, token, outFile) {
  const out = [];
  await forEachLibraryDoc(db, async (userRef, coll, doc) => {
    const d = doc.data();
    if (d.source !== 'gemini') return;
    const q = [d.name, d.brand].filter(Boolean).join(' ');
    const search = await proxyGet(token, '/v1/search', { q, page: 0 });
    let items = search?.items || [];
    if (!items.length && d.brand) {
      const fallback = await proxyGet(token, '/v1/search', { q: d.name, page: 0 });
      items = fallback?.items || [];
    }
    out.push({
      path: `users/${userRef.id}/${coll}/${doc.id}`,
      doc: { name: d.name, brand: d.brand || null, kcal: d.per100g?.kcal ?? null, isLiquid: d.isLiquid ?? null },
      candidates: items.slice(0, 8).map(h => ({
        slug: h.slug, name: h.name, brand: h.brand || null, kcal100: h.kcal100 ?? null, isLiquid: h.isLiquid ?? null,
      })),
    });
    console.log(`collected ${out.length}: "${d.name}" -> ${items.length} hits`);
  });
  fs.writeFileSync(outFile, JSON.stringify(out, null, 1));
  console.log(`\nwrote ${out.length} gemini docs with candidates to ${outFile}`);
}

async function applyUpgrade(db, token, decisionsFile) {
  const decisions = JSON.parse(fs.readFileSync(decisionsFile, 'utf8'));
  let upgraded = 0;
  let skipped = 0;
  for (const [docPath, slug] of Object.entries(decisions)) {
    if (!slug) { skipped += 1; continue; }
    const product = await proxyGet(token, '/v1/product', { slug });
    if (!product?.found || !PRIORITY.hasOwnProperty(product.source)) {
      console.log(`  SKIP (product not found live): ${docPath} slug=${slug}`);
      skipped += 1;
      continue;
    }
    const update = {
      source: product.source,
      name: product.name,
      per100g: {
        kcal: product.per100g.kcal ?? 0,
        p: product.per100g.protein ?? 0,
        f: product.per100g.fat ?? 0,
        c: product.per100g.carbs ?? 0,
      },
    };
    if (product.brand) update.brand = product.brand;
    if (product.barcode) update.barcode = product.barcode;
    if (product.imageURL) update.imageURL = product.imageURL;
    if (product.isLiquid !== null && product.isLiquid !== undefined) update.isLiquid = product.isLiquid;
    if (product.emoji) update.emoji = product.emoji;
    await db.doc(docPath).update(update);
    upgraded += 1;
    console.log(`  UPGRADED ${docPath} -> [${product.source}] "${product.name}" kcal=${update.per100g.kcal}`);
  }
  console.log(`\nupgraded=${upgraded} kept-gemini=${skipped}`);
}

async function dedupePlan(db, outFile) {
  const plan = [];
  const users = await db.collection('users').listDocuments();
  for (const userRef of users) {
    for (const coll of ['foods', 'ingredients']) {
      const snap = await userRef.collection(coll).get();
      const groups = new Map();
      for (const doc of snap.docs) {
        const d = doc.data();
        const keys = [];
        if (d.barcode) keys.push(`bc:${d.barcode}`);
        keys.push(`nb:${norm(d.name)}|${norm(d.brand)}`);
        const entry = {
          id: doc.id, name: d.name, brand: d.brand || null, barcode: d.barcode || null,
          source: d.source, kcal: d.per100g?.kcal ?? null, hasImage: !!d.imageURL,
          updatedAt: d.updatedAt ? d.updatedAt.toMillis() : 0,
        };
        for (const key of keys) {
          if (!groups.has(key)) groups.set(key, []);
          groups.get(key).push(entry);
        }
      }
      const seenPairs = new Set();
      for (const [key, entries] of groups) {
        const unique = [...new Map(entries.map(e => [e.id, e])).values()];
        if (unique.length < 2) continue;
        const pairKey = unique.map(e => e.id).sort().join('+');
        if (seenPairs.has(pairKey)) continue;
        seenPairs.add(pairKey);
        const ranked = unique.slice().sort((a, b) =>
          (PRIORITY[a.source] ?? 9) - (PRIORITY[b.source] ?? 9)
          || (b.hasImage - a.hasImage)
          || (!!b.barcode - !!a.barcode)
          || (b.updatedAt - a.updatedAt));
        plan.push({
          user: userRef.id, coll, key,
          winner: ranked[0],
          losers: ranked.slice(1),
        });
      }
    }
  }
  fs.writeFileSync(outFile, JSON.stringify(plan, null, 1));
  console.log(`wrote ${plan.length} duplicate groups to ${outFile}`);
}

async function applyDedupe(db, planFile) {
  const plan = JSON.parse(fs.readFileSync(planFile, 'utf8'));
  let deleted = 0;
  let diaryRemapped = 0;
  let dishRemapped = 0;
  for (const group of plan) {
    if (group.skip) continue;
    const { user, coll, winner, losers } = group;
    for (const loser of losers) {
      if (coll === 'foods') {
        const refs = await db.collection(`users/${user}/diary`).where('foodId', '==', `foods/${loser.id}`).get();
        for (const entry of refs.docs) {
          await entry.ref.update({ foodId: `foods/${winner.id}` });
          diaryRemapped += 1;
        }
      } else {
        const dishes = await db.collection(`users/${user}/dishes`).get();
        for (const dish of dishes.docs) {
          const d = dish.data();
          let changed = false;
          const ingredients = (d.ingredients || []).map(ing => {
            if (ing.ingredientId !== loser.id) return ing;
            changed = true;
            dishRemapped += 1;
            return { ...ing, ingredientId: winner.id };
          });
          if (changed) await dish.ref.update({ ingredients });
        }
      }
      await db.doc(`users/${user}/${coll}/${loser.id}`).delete();
      deleted += 1;
      console.log(`  DELETED ${coll}/${loser.id} "${loser.name}" [${loser.source}] -> kept ${winner.id} "${winner.name}" [${winner.source}]`);
    }
  }
  console.log(`\ndeleted=${deleted} diaryRemapped=${diaryRemapped} dishRemapped=${dishRemapped}`);
}

async function main() {
  setupAdc();
  admin.initializeApp({ projectId: PROJECT_ID });
  const db = admin.firestore();
  const arg = flag => {
    const i = process.argv.indexOf(flag);
    return i >= 0 ? process.argv[i + 1] : null;
  };
  if (process.argv.includes('--candidates')) return collectCandidates(db, adminToken(), arg('--candidates'));
  if (arg('--apply-upgrade')) return applyUpgrade(db, adminToken(), arg('--apply-upgrade'));
  if (arg('--dedupe-plan')) return dedupePlan(db, arg('--dedupe-plan'));
  if (arg('--apply-dedupe')) return applyDedupe(db, arg('--apply-dedupe'));
  console.error('Usage: --candidates FILE | --apply-upgrade FILE | --dedupe-plan FILE | --apply-dedupe FILE');
  process.exit(1);
}

main().then(() => process.exit(0)).catch(err => { console.error(err); process.exit(1); });
