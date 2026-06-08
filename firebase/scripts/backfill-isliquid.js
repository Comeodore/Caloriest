'use strict';

/**
 * backfill-isliquid.js
 * --------------------
 * One-time migration: stamps isLiquid onto existing Firestore foods + diary entries
 * for the Caloriest project (caloriest-febf1).
 *
 * USAGE
 * -----
 * 1. Install deps (first time only):
 *      cd firebase/scripts && npm install
 *
 * 2. Obtain a service-account key:
 *    Firebase Console -> Project Settings -> Service accounts -> Generate new private key
 *    Save to a local path NEVER committed to git (e.g. ~/caloriest-sa.json).
 *
 * 3. Set the env var:
 *      export GOOGLE_APPLICATION_CREDENTIALS=~/caloriest-sa.json
 *
 * 4. Dry-run (default — no writes, just logs what would change):
 *      node backfill-isliquid.js --dry-run
 *      node backfill-isliquid.js          # --dry-run is the default
 *
 * 5. Limit to one user first:
 *      node backfill-isliquid.js --apply --uid <uid>
 *
 * 6. Full migration:
 *      node backfill-isliquid.js --apply
 *
 * FLAGS
 * -----
 *   --dry-run   (default) Log planned changes; no Firestore writes.
 *   --apply     Execute writes.
 *   --uid <id>  Restrict to a single user document (owner-first dry-run pattern).
 *
 * IDEMPOTENCY
 * -----------
 * A food doc is skipped when isLiquid is already present (defined, even if false).
 * Re-running is safe at any point.
 *
 * PROXY CONTRACT  (caloriest-api.comeodore.services /v1/*)
 * ---------------------------------------------------------
 *   GET /v1/barcode/{ean}             -> { found, isLiquid, ... }
 *   GET /v1/search?q={name}&page=0   -> { items: [{ name, isLiquid, ... }] }
 *   GET /v1/product?slug=&name=&brand= -> { found, isLiquid, ... }
 */

const admin = require('firebase-admin');

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------
const PROJECT_ID = 'caloriest-febf1';
const PROXY_BASE = 'https://caloriest-api.comeodore.services';
const MAX_CONCURRENCY = 4;    // simultaneous proxy requests
const BATCH_CHUNK = 450;       // Firestore batch limit is 500; stay well under
const PROXY_TIMEOUT_MS = 12000;

// ---------------------------------------------------------------------------
// CLI argument parsing
// ---------------------------------------------------------------------------
const args = process.argv.slice(2);
const DRY_RUN = !args.includes('--apply');
const uidFlagIndex = args.indexOf('--uid');
const SINGLE_UID = uidFlagIndex !== -1 ? args[uidFlagIndex + 1] : null;

if (DRY_RUN) {
  console.log('[mode] DRY-RUN — no Firestore writes. Pass --apply to commit changes.');
} else {
  console.log('[mode] APPLY — Firestore writes are LIVE.');
}
if (SINGLE_UID) {
  console.log(`[scope] Restricted to uid: ${SINGLE_UID}`);
}
console.log('');

// ---------------------------------------------------------------------------
// Firebase Admin init
// ---------------------------------------------------------------------------
if (!process.env.GOOGLE_APPLICATION_CREDENTIALS) {
  console.error(
    'ERROR: GOOGLE_APPLICATION_CREDENTIALS is not set.\n' +
    'Export the path to your service-account key, e.g.:\n' +
    '  export GOOGLE_APPLICATION_CREDENTIALS=~/caloriest-sa.json\n' +
    'Obtain the key: Firebase Console -> Project Settings -> Service accounts -> ' +
    'Generate new private key.'
  );
  process.exit(1);
}

admin.initializeApp({ projectId: PROJECT_ID });
const db = admin.firestore();

// ---------------------------------------------------------------------------
// Stats tracking
// ---------------------------------------------------------------------------
const stats = {
  usersScanned: 0,
  foodsScanned: 0,
  foodsAlreadySet: 0,
  foodsUpdated: 0,
  foodsUnresolved: 0,
  diaryEntriesUpdated: 0,
};
const unresolvedFoods = []; // { uid, foodId, name, source }

// ---------------------------------------------------------------------------
// Proxy helpers
// ---------------------------------------------------------------------------

/**
 * Fetch with a timeout. Returns null on network error / timeout.
 */
async function fetchWithTimeout(url) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), PROXY_TIMEOUT_MS);
  try {
    const res = await fetch(url, { signal: controller.signal });
    clearTimeout(timer);
    return res;
  } catch (err) {
    clearTimeout(timer);
    console.warn(`  [proxy] fetch error for ${url}: ${err.message}`);
    return null;
  }
}

/**
 * Ask the proxy for isLiquid by barcode.
 * Returns boolean | null (null = not found or error).
 */
async function proxyLookupByBarcode(barcode) {
  const url = `${PROXY_BASE}/v1/barcode/${encodeURIComponent(barcode)}`;
  const res = await fetchWithTimeout(url);
  if (!res) return null;
  if (res.status === 404) return null;
  if (!res.ok) {
    console.warn(`  [proxy] barcode ${barcode} -> HTTP ${res.status}`);
    return null;
  }
  let body;
  try { body = await res.json(); } catch { return null; }
  if (!body.found) return null;
  return typeof body.isLiquid === 'boolean' ? body.isLiquid : null;
}

/**
 * Ask the proxy for isLiquid by searching the food name.
 * Prefers an exact case-insensitive name match; falls back to the top result.
 * Returns boolean | null.
 */
async function proxyLookupByName(name) {
  if (!name) return null;
  const url = `${PROXY_BASE}/v1/search?q=${encodeURIComponent(name.trim())}&page=0`;
  const res = await fetchWithTimeout(url);
  if (!res) return null;
  if (!res.ok) {
    console.warn(`  [proxy] search "${name}" -> HTTP ${res.status}`);
    return null;
  }
  let body;
  try { body = await res.json(); } catch { return null; }
  const items = Array.isArray(body.items) ? body.items : [];
  if (items.length === 0) return null;

  const nameLower = name.trim().toLowerCase();
  const exact = items.find(
    item => item.name && item.name.trim().toLowerCase() === nameLower
  );
  const candidate = exact || items[0];
  return typeof candidate.isLiquid === 'boolean' ? candidate.isLiquid : null;
}

/**
 * Resolve isLiquid for a single food document.
 * Returns { isLiquid: boolean } | null (null = unresolvable, leave unset).
 */
async function resolveIsLiquid(foodData) {
  const { barcode, name, source } = foodData;

  if (barcode) {
    const result = await proxyLookupByBarcode(barcode);
    if (result !== null) return result;
  }

  const nameResult = await proxyLookupByName(name);
  if (nameResult !== null) return nameResult;

  // userCreated with no proxy match -> default to solid (false)
  if (source === 'userCreated') return false;

  // tkProxy / system with no match -> leave unset
  return null;
}

// ---------------------------------------------------------------------------
// Concurrency limiter (semaphore pattern)
// ---------------------------------------------------------------------------
function createSemaphore(max) {
  let running = 0;
  const queue = [];
  function next() {
    if (queue.length === 0 || running >= max) return;
    running++;
    const { fn, resolve, reject } = queue.shift();
    Promise.resolve(fn()).then(
      val => { running--; resolve(val); next(); },
      err => { running--; reject(err); next(); }
    );
  }
  return function run(fn) {
    return new Promise((resolve, reject) => {
      queue.push({ fn, resolve, reject });
      next();
    });
  };
}

const throttle = createSemaphore(MAX_CONCURRENCY);

// ---------------------------------------------------------------------------
// Batch write helper (chunks into ≤ BATCH_CHUNK operations)
// ---------------------------------------------------------------------------
async function commitBatches(updates, dryRun) {
  // updates: Array<{ ref: DocumentReference, data: object }>
  if (updates.length === 0) return;

  for (let i = 0; i < updates.length; i += BATCH_CHUNK) {
    const chunk = updates.slice(i, i + BATCH_CHUNK);
    if (dryRun) {
      chunk.forEach(u => console.log(`  [dry-run] would update ${u.ref.path}`));
    } else {
      const batch = db.batch();
      chunk.forEach(u => batch.update(u.ref, u.data));
      await batch.commit();
      console.log(`  [batch] committed ${chunk.length} writes`);
    }
  }
}

// ---------------------------------------------------------------------------
// Per-user migration
// ---------------------------------------------------------------------------
async function migrateUser(uid) {
  stats.usersScanned++;

  // 1. Load all foods for this user
  const foodsSnap = await db.collection(`users/${uid}/foods`).get();
  if (foodsSnap.empty) return;

  // 2. Resolve isLiquid for each food that lacks it
  // foodUpdates: Map<foodId, { isLiquid: boolean }>
  const foodUpdates = new Map(); // foodId -> isLiquid boolean

  const resolutionJobs = foodsSnap.docs.map(doc => throttle(async () => {
    stats.foodsScanned++;
    const data = doc.data();

    if (typeof data.isLiquid === 'boolean') {
      stats.foodsAlreadySet++;
      return; // idempotent: already has the field
    }

    const resolved = await resolveIsLiquid(data);

    if (resolved !== null) {
      foodUpdates.set(doc.id, resolved);
    } else {
      stats.foodsUnresolved++;
      unresolvedFoods.push({ uid, foodId: doc.id, name: data.name, source: data.source });
      console.log(`  [unresolved] uid=${uid} foodId=${doc.id} name="${data.name}" source=${data.source}`);
    }
  }));

  await Promise.all(resolutionJobs);

  if (foodUpdates.size === 0) return;

  // 3. Build food doc update list
  const now = admin.firestore.FieldValue.serverTimestamp();
  const foodDocUpdates = [];
  for (const [foodId, isLiquid] of foodUpdates) {
    const foodRef = db.doc(`users/${uid}/foods/${foodId}`);
    foodDocUpdates.push({ ref: foodRef, data: { isLiquid, updatedAt: now } });
    console.log(`  [food] uid=${uid} foodId=${foodId} isLiquid=${isLiquid}`);
    if (!DRY_RUN) stats.foodsUpdated++;
    else stats.foodsUpdated++; // counted same way in dry-run for report accuracy
  }
  await commitBatches(foodDocUpdates, DRY_RUN);

  // 4. Denormalise onto diary entries
  // diary.foodId is stored path-prefixed: "foods/{foodId}"
  const diaryUpdates = [];
  for (const [foodId, isLiquid] of foodUpdates) {
    const pathPrefixed = `foods/${foodId}`;
    const diarySnap = await db
      .collection(`users/${uid}/diary`)
      .where('foodId', '==', pathPrefixed)
      .get();

    if (diarySnap.empty) continue;

    for (const diaryDoc of diarySnap.docs) {
      diaryUpdates.push({ ref: diaryDoc.ref, data: { isLiquid, updatedAt: now } });
      console.log(`  [diary] uid=${uid} entryId=${diaryDoc.id} foodId=${pathPrefixed} isLiquid=${isLiquid}`);
      stats.diaryEntriesUpdated++;
    }
  }
  await commitBatches(diaryUpdates, DRY_RUN);
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------
(async () => {
  try {
    if (SINGLE_UID) {
      await migrateUser(SINGLE_UID);
    } else {
      // Paginate through the users collection
      let lastDoc = null;
      const PAGE_SIZE = 100;

      for (;;) {
        let query = db.collection('users').limit(PAGE_SIZE);
        if (lastDoc) query = query.startAfter(lastDoc);
        const snap = await query.get();
        if (snap.empty) break;

        for (const userDoc of snap.docs) {
          await migrateUser(userDoc.id);
        }

        if (snap.docs.length < PAGE_SIZE) break;
        lastDoc = snap.docs[snap.docs.length - 1];
      }
    }

    console.log('\n--- SUMMARY ---');
    console.log(`Users scanned:          ${stats.usersScanned}`);
    console.log(`Foods scanned:          ${stats.foodsScanned}`);
    console.log(`Foods already set:      ${stats.foodsAlreadySet}`);
    console.log(`Foods updated:          ${stats.foodsUpdated}`);
    console.log(`Foods unresolved:       ${stats.foodsUnresolved}`);
    console.log(`Diary entries updated:  ${stats.diaryEntriesUpdated}`);
    if (DRY_RUN) {
      console.log('\n(DRY-RUN — no writes performed. Re-run with --apply to commit.)');
    }

    if (unresolvedFoods.length > 0) {
      console.log('\n--- UNRESOLVED FOODS (isLiquid not written) ---');
      unresolvedFoods.forEach(f => {
        console.log(`  uid=${f.uid}  foodId=${f.foodId}  source=${f.source}  name="${f.name}"`);
      });
      console.log(
        '\nThese are tkProxy/system foods with no proxy match. ' +
        'Patch them manually or re-run after the proxy is updated.'
      );
    }

    process.exit(0);
  } catch (err) {
    console.error('\nMigration failed:', err);
    process.exit(1);
  }
})();
