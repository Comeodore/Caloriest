'use strict';

/**
 * backfill-isliquid.js
 * --------------------
 * Two-mode migration for Firestore foods + diary entries.
 *
 * MODE 1 — fill-missing (default)
 *   Stamps isLiquid onto food docs that lack the field entirely.
 *   Skips any food where isLiquid is already present (even if false).
 *
 * MODE 2 — recheck (--recheck)
 *   Re-resolves isLiquid from the proxy for EVERY food (including those with
 *   isLiquid already set) and writes ONLY where the resolved value DIFFERS from
 *   the stored value.  Use this to correct wrong values (e.g. a drink stored
 *   with isLiquid=false because the proxy previously returned the wrong value).
 *
 * USAGE
 * -----
 * 1. Install deps (first time only):
 *      cd firebase/scripts && npm install
 *
 * 2. ADC via firebase-tools refresh token (no service-account key needed):
 *      The script auto-builds a temp authorized_user ADC file from
 *      ~/.config/configstore/firebase-tools.json and sets
 *      GOOGLE_APPLICATION_CREDENTIALS before initialising firebase-admin.
 *      The temp file is deleted when the process exits.
 *
 *    Alternatively, set GOOGLE_APPLICATION_CREDENTIALS manually to a
 *    service-account key file.
 *
 * 3. Dry-run (default — no writes):
 *      node backfill-isliquid.js --dry-run
 *      node backfill-isliquid.js --recheck --dry-run   # recheck mode, dry
 *
 * 4. Limit to one user first:
 *      node backfill-isliquid.js --apply --uid <uid>
 *      node backfill-isliquid.js --recheck --apply --uid <uid>
 *
 * 5. Full migration:
 *      node backfill-isliquid.js --apply
 *      node backfill-isliquid.js --recheck --apply
 *
 * 6. Exclude specific foodIds (repeatable, or comma-separated):
 *      node backfill-isliquid.js --recheck --apply --exclude <foodId>
 *      node backfill-isliquid.js --recheck --apply --exclude <id1>,<id2>
 *      node backfill-isliquid.js --recheck --apply --exclude <id1> --exclude <id2>
 *
 * FLAGS
 * -----
 *   --dry-run          (default) Log planned changes; no Firestore writes.
 *   --apply            Execute writes.
 *   --recheck          Re-resolve and correct already-set isLiquid values that differ.
 *   --uid <id>         Restrict to a single user document.
 *   --exclude <id(s)>  Skip these foodIds entirely (both Food update and diary update).
 *                      Repeatable. Also accepts comma-separated values.
 *
 * IDEMPOTENCY
 * -----------
 * fill-missing: skips foods where isLiquid is already present.
 * recheck:      only writes where resolved value != stored value; safe to re-run.
 *
 * PROXY CONTRACT  (caloriest-api.comeodore.services /v1/*)
 * ---------------------------------------------------------
 *   GET /v1/barcode/{ean}             -> { found, isLiquid, ... }
 *   GET /v1/search?q={name}&page=0   -> { items: [{ name, isLiquid, ... }] }
 *   GET /v1/product?slug=&name=&brand= -> { found, isLiquid, ... }
 */

const admin = require('firebase-admin');
const fs = require('fs');
const os = require('os');
const path = require('path');

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------
const PROJECT_ID = 'caloriest-febf1';
const PROXY_BASE = 'https://caloriest-api.comeodore.services';
const MAX_CONCURRENCY = 4;    // simultaneous proxy requests
const BATCH_CHUNK = 450;       // Firestore batch limit is 500; stay well under
const PROXY_TIMEOUT_MS = 12000;
const FIREBASE_TOOLS_CONFIG = path.join(
  os.homedir(), '.config', 'configstore', 'firebase-tools.json'
);

// ---------------------------------------------------------------------------
// CLI argument parsing
// ---------------------------------------------------------------------------
const args = process.argv.slice(2);
const DRY_RUN = !args.includes('--apply');
const RECHECK = args.includes('--recheck');
const uidFlagIndex = args.indexOf('--uid');
const SINGLE_UID = uidFlagIndex !== -1 ? args[uidFlagIndex + 1] : null;

// Build the exclude set from all --exclude <id> flags (also accepts comma-separated values).
const EXCLUDED_FOOD_IDS = new Set();
for (let i = 0; i < args.length; i++) {
  if (args[i] === '--exclude' && i + 1 < args.length) {
    args[i + 1].split(',').map(s => s.trim()).filter(Boolean).forEach(id => EXCLUDED_FOOD_IDS.add(id));
    i++; // consume the value token
  }
}

if (DRY_RUN) {
  console.log('[mode] DRY-RUN — no Firestore writes. Pass --apply to commit changes.');
} else {
  console.log('[mode] APPLY — Firestore writes are LIVE.');
}
if (RECHECK) {
  console.log('[mode] RECHECK — re-resolving isLiquid for ALL foods (including already-set); will only write where resolved value differs from stored value.');
} else {
  console.log('[mode] FILL-MISSING — only stamping foods that lack isLiquid entirely.');
}
if (SINGLE_UID) {
  console.log(`[scope] Restricted to uid: ${SINGLE_UID}`);
}
if (EXCLUDED_FOOD_IDS.size > 0) {
  console.log(`[exclude] Skipping foodIds: ${[...EXCLUDED_FOOD_IDS].join(', ')}`);
}
console.log('');

// ---------------------------------------------------------------------------
// ADC setup — build a temp authorized_user credential from firebase-tools
// refresh token when GOOGLE_APPLICATION_CREDENTIALS is not already set.
// ---------------------------------------------------------------------------
let tempAdcPath = null;

function setupAdc() {
  if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    console.log(`[adc] Using existing GOOGLE_APPLICATION_CREDENTIALS: ${process.env.GOOGLE_APPLICATION_CREDENTIALS}`);
    return;
  }

  if (!fs.existsSync(FIREBASE_TOOLS_CONFIG)) {
    console.error(
      'ERROR: GOOGLE_APPLICATION_CREDENTIALS is not set and ' +
      `${FIREBASE_TOOLS_CONFIG} not found.\n` +
      'Run `firebase login` or set GOOGLE_APPLICATION_CREDENTIALS manually.'
    );
    process.exit(1);
  }

  let toolsConfig;
  try {
    toolsConfig = JSON.parse(fs.readFileSync(FIREBASE_TOOLS_CONFIG, 'utf8'));
  } catch (err) {
    console.error(`ERROR: could not parse ${FIREBASE_TOOLS_CONFIG}: ${err.message}`);
    process.exit(1);
  }

  const refreshToken = toolsConfig?.tokens?.refresh_token;
  if (!refreshToken) {
    console.error(
      'ERROR: tokens.refresh_token not found in firebase-tools config.\n' +
      'Run `firebase login` to refresh credentials.'
    );
    process.exit(1);
  }

  const adcJson = JSON.stringify({
    type: 'authorized_user',
    client_id: '563584335869-fgrhgmd47bqnekij5i8b5pr03ho849e6.apps.googleusercontent.com',
    client_secret: 'j9iVZfS8kkCEFUPaAeJV0sAi',
    refresh_token: refreshToken,
  });

  tempAdcPath = path.join(os.tmpdir(), `caloriest-adc-${process.pid}.json`);
  fs.writeFileSync(tempAdcPath, adcJson, { mode: 0o600 });
  process.env.GOOGLE_APPLICATION_CREDENTIALS = tempAdcPath;
  process.env.GOOGLE_CLOUD_QUOTA_PROJECT = PROJECT_ID;
  console.log(`[adc] Built temp authorized_user ADC at ${tempAdcPath} (will be deleted on exit)`);
}

function cleanupAdc() {
  if (tempAdcPath && fs.existsSync(tempAdcPath)) {
    try {
      fs.unlinkSync(tempAdcPath);
      console.log(`[adc] Deleted temp ADC file: ${tempAdcPath}`);
    } catch (err) {
      console.warn(`[adc] WARNING: could not delete temp ADC file ${tempAdcPath}: ${err.message}`);
    }
  }
}

process.on('exit', cleanupAdc);
process.on('SIGINT', () => { cleanupAdc(); process.exit(130); });
process.on('SIGTERM', () => { cleanupAdc(); process.exit(143); });
process.on('uncaughtException', (err) => { cleanupAdc(); console.error(err); process.exit(1); });

setupAdc();

// ---------------------------------------------------------------------------
// Firebase Admin init
// ---------------------------------------------------------------------------
admin.initializeApp({ projectId: PROJECT_ID });
const db = admin.firestore();

// ---------------------------------------------------------------------------
// Stats tracking
// ---------------------------------------------------------------------------
const stats = {
  usersScanned: 0,
  foodsScanned: 0,
  foodsAlreadySet: 0,    // fill-missing mode: already had isLiquid, skipped
  foodsRecheckSkipped: 0, // recheck mode: resolved value matches stored value
  foodsUpdated: 0,
  foodsUnresolved: 0,
  diaryEntriesUpdated: 0,
};
const unresolvedFoods = []; // { uid, foodId, name, source }
const recheckFlips = [];    // { uid, foodId, name, barcode, source, storedIsLiquid, resolvedIsLiquid, method }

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
 * Returns { isLiquid: boolean, method: 'barcode'|'name'|'userCreated-default' }
 *   or null (null = unresolvable, leave unset).
 */
async function resolveIsLiquid(foodData) {
  const { barcode, name, source } = foodData;

  if (barcode) {
    const result = await proxyLookupByBarcode(barcode);
    if (result !== null) return { isLiquid: result, method: 'barcode' };
  }

  const nameResult = await proxyLookupByName(name);
  if (nameResult !== null) return { isLiquid: nameResult, method: 'name' };

  // userCreated with no proxy match -> default to solid (false)
  if (source === 'userCreated') return { isLiquid: false, method: 'userCreated-default' };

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

  // foodUpdates: Map<foodId, isLiquid boolean>
  const foodUpdates = new Map();

  const resolutionJobs = foodsSnap.docs.map(doc => throttle(async () => {
    if (EXCLUDED_FOOD_IDS.has(doc.id)) {
      console.log(`  [excluded] skipping foodId=${doc.id} name="${doc.data().name}" (--exclude flag)`);
      return;
    }
    stats.foodsScanned++;
    const data = doc.data();
    const storedIsLiquid = data.isLiquid;

    if (RECHECK) {
      // In recheck mode we resolve every food and only flag where value differs.
      const resolved = await resolveIsLiquid(data);

      if (resolved === null) {
        // Proxy couldn't resolve — leave the stored value unchanged.
        stats.foodsUnresolved++;
        unresolvedFoods.push({ uid, foodId: doc.id, name: data.name, source: data.source });
        console.log(`  [unresolved] uid=${uid} foodId=${doc.id} name="${data.name}" source=${data.source}`);
        return;
      }

      if (resolved.isLiquid === storedIsLiquid) {
        // Value already correct — no-op.
        stats.foodsRecheckSkipped++;
        return;
      }

      // Value differs — queue an update.
      foodUpdates.set(doc.id, resolved.isLiquid);
      recheckFlips.push({
        uid,
        foodId: doc.id,
        name: data.name,
        barcode: data.barcode || null,
        source: data.source,
        storedIsLiquid: storedIsLiquid,
        resolvedIsLiquid: resolved.isLiquid,
        method: resolved.method,
      });
      console.log(
        `  [flip] uid=${uid} foodId=${doc.id} name="${data.name}"` +
        ` barcode=${data.barcode || 'none'} source=${data.source}` +
        ` stored=${storedIsLiquid} → resolved=${resolved.isLiquid} (via ${resolved.method})`
      );
    } else {
      // Fill-missing mode: skip foods that already have isLiquid set.
      if (typeof storedIsLiquid === 'boolean') {
        stats.foodsAlreadySet++;
        return;
      }

      const resolved = await resolveIsLiquid(data);

      if (resolved !== null) {
        foodUpdates.set(doc.id, resolved.isLiquid);
      } else {
        stats.foodsUnresolved++;
        unresolvedFoods.push({ uid, foodId: doc.id, name: data.name, source: data.source });
        console.log(`  [unresolved] uid=${uid} foodId=${doc.id} name="${data.name}" source=${data.source}`);
      }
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
    if (!RECHECK) {
      // In fill-missing mode these weren't logged above individually
      console.log(`  [food] uid=${uid} foodId=${foodId} isLiquid=${isLiquid}`);
    }
    stats.foodsUpdated++;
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
    console.log(`Mode:                   ${RECHECK ? 'RECHECK' : 'FILL-MISSING'}`);
    console.log(`Users scanned:          ${stats.usersScanned}`);
    console.log(`Foods scanned:          ${stats.foodsScanned}`);
    if (RECHECK) {
      console.log(`Foods already correct:  ${stats.foodsRecheckSkipped}`);
      console.log(`Foods to flip:          ${stats.foodsUpdated}`);
    } else {
      console.log(`Foods already set:      ${stats.foodsAlreadySet}`);
      console.log(`Foods stamped:          ${stats.foodsUpdated}`);
    }
    console.log(`Foods unresolved:       ${stats.foodsUnresolved}`);
    console.log(`Diary entries updated:  ${stats.diaryEntriesUpdated}`);
    if (DRY_RUN) {
      console.log('\n(DRY-RUN — no writes performed. Re-run with --apply to commit.)');
    }

    if (RECHECK && recheckFlips.length > 0) {
      console.log('\n--- RECHECK FLIPS (foods whose isLiquid would change) ---');
      recheckFlips.forEach(f => {
        console.log(
          `  name="${f.name}"  barcode=${f.barcode || 'none'}  source=${f.source}` +
          `  stored=${f.storedIsLiquid} → resolved=${f.resolvedIsLiquid}  method=${f.method}` +
          `  (uid=${f.uid} foodId=${f.foodId})`
        );
      });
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
