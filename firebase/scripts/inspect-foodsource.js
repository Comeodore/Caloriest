'use strict';

// Read-only inspection: tally FoodSource values across users/*/foods and
// users/*/ingredients; list docs with source "system", missing, or unknown.
// Usage: node inspect-foodsource.js

const admin = require('firebase-admin');
const fs = require('fs');
const os = require('os');
const path = require('path');

const PROJECT_ID = 'caloriest-febf1';
const KNOWN = new Set(['userCreated', 'zakaz', 'silpo', 'off', 'gemini']);
const FIREBASE_TOOLS_CONFIG = path.join(os.homedir(), '.config', 'configstore', 'firebase-tools.json');

let tempAdcPath = null;

function setupAdc() {
  if (process.env.GOOGLE_APPLICATION_CREDENTIALS) return;
  const toolsConfig = JSON.parse(fs.readFileSync(FIREBASE_TOOLS_CONFIG, 'utf8'));
  const refreshToken = toolsConfig?.tokens?.refresh_token;
  if (!refreshToken) {
    console.error('ERROR: no refresh_token in firebase-tools config; run `firebase login`.');
    process.exit(1);
  }
  // The OAuth client below is Google's own PUBLIC "installed app" client for
  // the gcloud/firebase-tools CLIs — the same pair ships in every install and
  // Google's docs treat it as non-secret. The actual credential is the
  // refresh token read from the local firebase-tools config above.
  const adc = {
    type: 'authorized_user',
    client_id: '563584335869-fgrhgmd47bqnekij5i8b5pr03ho849e6.apps.googleusercontent.com', // gitleaks:allow
    client_secret: 'j9iVZfS8kkCEFUPaAeJV0sAi', // gitleaks:allow
    refresh_token: refreshToken,
  };
  tempAdcPath = path.join(os.tmpdir(), `adc-inspect-${process.pid}.json`);
  fs.writeFileSync(tempAdcPath, JSON.stringify(adc), { mode: 0o600 });
  process.env.GOOGLE_APPLICATION_CREDENTIALS = tempAdcPath;
  process.env.GOOGLE_CLOUD_QUOTA_PROJECT = PROJECT_ID;
  process.on('exit', () => { try { fs.unlinkSync(tempAdcPath); } catch (_) {} });
}

async function main() {
  setupAdc();
  admin.initializeApp({ projectId: PROJECT_ID });
  const db = admin.firestore();

  const users = await db.collection('users').listDocuments();
  console.log(`users: ${users.length}`);

  const tally = {};
  const suspects = [];

  for (const userRef of users) {
    for (const coll of ['foods', 'ingredients']) {
      const snap = await userRef.collection(coll).get();
      for (const doc of snap.docs) {
        const d = doc.data();
        const src = d.source === undefined ? '<missing>' : String(d.source);
        tally[src] = (tally[src] || 0) + 1;
        if (!KNOWN.has(src)) {
          suspects.push({
            path: `${userRef.id}/${coll}/${doc.id}`,
            source: src,
            name: d.name || '',
            brand: d.brand || '',
            barcode: d.barcode || '',
            imageURL: d.imageURL || '',
            emoji: d.emoji || '',
            createdAt: d.createdAt ? d.createdAt.toDate().toISOString().slice(0, 10) : '',
          });
        }
      }
    }
  }

  console.log('\nsource tally:', JSON.stringify(tally, null, 2));
  console.log(`\nsuspect docs (${suspects.length}):`);
  for (const s of suspects) {
    console.log(`  [${s.source}] ${s.path} — "${s.name}" brand="${s.brand}" barcode="${s.barcode}" emoji="${s.emoji}" created=${s.createdAt} img="${s.imageURL}"`);
  }
}

main().then(() => process.exit(0)).catch(err => { console.error(err); process.exit(1); });
