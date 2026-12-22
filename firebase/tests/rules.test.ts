import {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import { readFileSync } from 'fs';
import { resolve, dirname } from 'path';
import { fileURLToPath } from 'url';
import {
  collection,
  doc,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
} from 'firebase/firestore';

const __dirname = dirname(fileURLToPath(import.meta.url));
const rulesPath = resolve(__dirname, '..', 'firestore.rules');
const rulesContent = readFileSync(rulesPath, 'utf-8');

const PROJECT_ID = 'caloriest-test';

const OWNER_UID = 'user_alice';
const STRANGER_UID = 'user_bob';
const DAY = '2026-05-15';

let testEnv: RulesTestEnvironment;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: rulesContent,
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

after(async () => {
  await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

// ── DB helpers — each returns a Firestore instance for the named actor ────────

const ownerDb = () => testEnv.authenticatedContext(OWNER_UID).firestore();
const strangerDb = () => testEnv.authenticatedContext(STRANGER_UID).firestore();
const anonDb = () => testEnv.unauthenticatedContext().firestore();

// ── Seed helpers ──────────────────────────────────────────────────────────────

async function seedData(
  collPath: string,
  docId: string,
  data: Record<string, unknown>
): Promise<void> {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), collPath, docId), data);
  });
}

function userDoc(over: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    profileComplete: false,
    displayName: 'Alice',
    ...over,
  };
}

async function seedOwnerUser(): Promise<void> {
  await seedData('users', OWNER_UID, userDoc());
}

// ── Payload constants ─────────────────────────────────────────────────────────

const oatsPayload = {
  name: 'Oats',
  per100g: { kcal: 389, p: 17, f: 7, c: 66 },
};

const porridgePayload = {
  name: 'Porridge',
  cookedWeightG: 400,
  per100g: { kcal: 80, p: 4, f: 2, c: 12 },
  ingredients: [],
};

const espressoPayload = {
  name: 'Espresso',
  per100g: { kcal: 5, p: 0.3, f: 0.2, c: 0 },
  isLiquid: true,
  source: 'tkProxy',
};

// ── Suite generators ──────────────────────────────────────────────────────────

function privateSubcollectionSuite(
  coll: string,
  docId: string,
  sample: Record<string, unknown>
): void {
  describe(`users/{uid}/${coll} — always private`, () => {
    it(`owner can read their own ${coll} entry`, async () => {
      await seedData(`users/${OWNER_UID}/${coll}`, docId, sample);
      await assertSucceeds(
        getDoc(doc(ownerDb(), `users/${OWNER_UID}/${coll}`, docId))
      );
    });

    it(`owner can write a ${coll} entry`, async () => {
      await assertSucceeds(
        setDoc(doc(ownerDb(), `users/${OWNER_UID}/${coll}`, docId), sample)
      );
    });

    it(`stranger cannot read ${coll}`, async () => {
      await seedData(`users/${OWNER_UID}/${coll}`, docId, sample);
      await assertFails(
        getDoc(doc(strangerDb(), `users/${OWNER_UID}/${coll}`, docId))
      );
    });

    it(`stranger cannot write a ${coll} entry`, async () => {
      await assertFails(
        setDoc(doc(strangerDb(), `users/${OWNER_UID}/${coll}`, docId), sample)
      );
    });

    it(`unauthenticated user cannot access ${coll}`, async () => {
      await seedData(`users/${OWNER_UID}/${coll}`, docId, sample);
      await assertFails(
        getDoc(doc(anonDb(), `users/${OWNER_UID}/${coll}`, docId))
      );
    });
  });
}

function ownerOnlySuite(
  coll: string,
  sample: Record<string, unknown>
): void {
  const docId = `${coll}1`;

  describe(`users/{uid}/${coll} — owner-only`, () => {
    it(`owner can read their own ${coll}`, async () => {
      await seedData(`users/${OWNER_UID}/${coll}`, docId, sample);
      await assertSucceeds(
        getDoc(doc(ownerDb(), `users/${OWNER_UID}/${coll}`, docId))
      );
    });

    it(`owner can write a ${coll}`, async () => {
      await assertSucceeds(
        setDoc(doc(ownerDb(), `users/${OWNER_UID}/${coll}`, docId), sample)
      );
    });

    it(`stranger cannot read ${coll}`, async () => {
      await seedData(`users/${OWNER_UID}/${coll}`, docId, sample);
      await assertFails(
        getDoc(doc(strangerDb(), `users/${OWNER_UID}/${coll}`, docId))
      );
    });

    it(`stranger cannot write to another user ${coll}`, async () => {
      await assertFails(
        setDoc(doc(strangerDb(), `users/${OWNER_UID}/${coll}`, `${coll}_malicious`), {
          name: 'hacked',
        })
      );
    });

    it(`unauthenticated user cannot read ${coll}`, async () => {
      await seedData(`users/${OWNER_UID}/${coll}`, docId, sample);
      await assertFails(
        getDoc(doc(anonDb(), `users/${OWNER_UID}/${coll}`, docId))
      );
    });
  });
}

// ── users/{uid} ────────────────────────────────────────────────────────────────

describe('users/{uid} — owner-only', () => {
  it('owner can create their own user doc (request.auth.uid == uid)', async () => {
    await assertSucceeds(
      setDoc(doc(ownerDb(), 'users', OWNER_UID), {
        profileComplete: false,
        displayName: 'Alice',
      })
    );
  });

  it('owner with uid mismatch cannot create a user doc for another uid', async () => {
    await assertFails(
      setDoc(doc(strangerDb(), 'users', OWNER_UID), {
        profileComplete: false,
        displayName: 'Attacker',
      })
    );
  });

  it('unauthenticated user cannot create a user doc', async () => {
    await assertFails(
      setDoc(doc(anonDb(), 'users', OWNER_UID), {
        profileComplete: false,
      })
    );
  });

  it('owner can read their own user doc', async () => {
    await seedData('users', OWNER_UID, userDoc({ profileComplete: true }));
    await assertSucceeds(getDoc(doc(ownerDb(), 'users', OWNER_UID)));
  });

  it('owner can look up their own user doc before it exists', async () => {
    await assertSucceeds(getDoc(doc(ownerDb(), 'users', OWNER_UID)));
  });

  it('signed-in stranger cannot read a user doc', async () => {
    await seedData('users', OWNER_UID, userDoc({ profileComplete: true }));
    await assertFails(getDoc(doc(strangerDb(), 'users', OWNER_UID)));
  });

  it('signed-in user cannot list all users', async () => {
    await seedData('users', OWNER_UID, userDoc({ profileComplete: true }));
    await assertFails(getDocs(collection(ownerDb(), 'users')));
  });

  it('unauthenticated user cannot read a user doc', async () => {
    await seedData('users', OWNER_UID, userDoc());
    await assertFails(getDoc(doc(anonDb(), 'users', OWNER_UID)));
  });

  it('owner can update profile fields in the whitelist', async () => {
    await seedData('users', OWNER_UID, userDoc());
    await assertSucceeds(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), {
        profileComplete: true,
        displayName: 'Alice B.',
      })
    );
  });

  it('stranger cannot write to another user doc', async () => {
    await seedData('users', OWNER_UID, userDoc());
    await assertFails(
      updateDoc(doc(strangerDb(), 'users', OWNER_UID), { displayName: 'Hacker' })
    );
  });

  it('owner can delete their own user doc', async () => {
    await seedData('users', OWNER_UID, userDoc());
    await assertSucceeds(deleteDoc(doc(ownerDb(), 'users', OWNER_UID)));
  });
});

// ── users/{uid}/private/{doc} ──────────────────────────────────────────────────

describe('users/{uid}/private/{doc} — private profile', () => {
  it('owner can read their private profile', async () => {
    await seedData(`users/${OWNER_UID}/private`, 'profile', {
      sex: 'female',
      heightCm: 165,
    });
    await assertSucceeds(
      getDoc(doc(ownerDb(), `users/${OWNER_UID}/private`, 'profile'))
    );
  });

  it('owner can write their private profile', async () => {
    await assertSucceeds(
      setDoc(doc(ownerDb(), `users/${OWNER_UID}/private`, 'profile'), {
        sex: 'male',
        heightCm: 180,
        goal: 'lose',
      })
    );
  });

  it('stranger cannot read private profile', async () => {
    await seedData(`users/${OWNER_UID}/private`, 'profile', {
      sex: 'female',
      heightCm: 165,
    });
    await assertFails(
      getDoc(doc(strangerDb(), `users/${OWNER_UID}/private`, 'profile'))
    );
  });

  it('stranger cannot write private profile', async () => {
    await assertFails(
      setDoc(doc(strangerDb(), `users/${OWNER_UID}/private`, 'profile'), {
        sex: 'male',
      })
    );
  });

  it('unauthenticated user cannot access private profile', async () => {
    await seedData(`users/${OWNER_UID}/private`, 'profile', { sex: 'female' });
    await assertFails(
      getDoc(doc(anonDb(), `users/${OWNER_UID}/private`, 'profile'))
    );
  });
});

// ── Always-private subcollections via generator ────────────────────────────────

privateSubcollectionSuite('diary', 'entry1', {
  day: DAY,
  meal: 'breakfast',
  grams: 100,
});

privateSubcollectionSuite('weights', DAY, { kg: 72.5 });

privateSubcollectionSuite('ingredients', 'ingredient1', espressoPayload);

// ── Owner-only subcollections ─────────────────────────────────────────────────

ownerOnlySuite('foods', oatsPayload);

ownerOnlySuite('dishes', porridgePayload);

// ── users/{uid} update whitelist (hasOnly guard) ───────────────────────────────

describe('users/{uid} update — hasOnly whitelist', () => {
  beforeEach(async () => {
    await seedData('users', OWNER_UID, userDoc());
  });

  it('owner can update displayName alone', async () => {
    await assertSucceeds(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), { displayName: 'Alice B.' })
    );
  });

  it('owner cannot update shareLibrary — not in whitelist', async () => {
    await assertFails(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), { shareLibrary: true })
    );
  });

  it('owner can update profileComplete alone (onboarding Reveal flip)', async () => {
    await assertSucceeds(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), { profileComplete: true })
    );
  });

  it('owner can update updatedAt alone', async () => {
    await assertSucceeds(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), { updatedAt: new Date() })
    );
  });

  it('owner can update multiple whitelisted fields in one call', async () => {
    await assertSucceeds(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), {
        profileComplete: true,
        updatedAt: new Date(),
      })
    );
  });

  it('owner cannot update createdAt (server-stamped — not in whitelist)', async () => {
    await assertFails(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), { createdAt: new Date() })
    );
  });

  it('owner cannot inject an unknown field (isAdmin) — hasOnly blocks it', async () => {
    await assertFails(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), { isAdmin: true })
    );
  });

  it('owner cannot inject an unknown field (quotaOverride) — hasOnly blocks it', async () => {
    await assertFails(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), { quotaOverride: 999 })
    );
  });

  it('stranger cannot update the doc at all', async () => {
    await assertFails(
      updateDoc(doc(strangerDb(), 'users', OWNER_UID), { displayName: 'Hacker' })
    );
  });
});

// ── Owner-delete coverage ──────────────────────────────────────────────────────

describe('owner-delete — users/{uid}', () => {
  it('stranger cannot delete another user doc', async () => {
    await seedData('users', OWNER_UID, userDoc({ profileComplete: true }));
    await assertFails(deleteDoc(doc(strangerDb(), 'users', OWNER_UID)));
  });

  it('unauthenticated caller cannot delete a user doc', async () => {
    await seedData('users', OWNER_UID, userDoc({ profileComplete: true }));
    await assertFails(deleteDoc(doc(anonDb(), 'users', OWNER_UID)));
  });
});

// ── Default deny — unknown collections ────────────────────────────────────────

describe('default deny', () => {
  it('signed-in user cannot write to an unknown top-level collection', async () => {
    await assertFails(
      setDoc(doc(ownerDb(), 'unknowncollection', 'docid'), { value: 'test' })
    );
  });

  it('unauthenticated user cannot write to an unknown top-level collection', async () => {
    await assertFails(
      setDoc(doc(anonDb(), 'unknowncollection', 'docid'), { value: 'test' })
    );
  });

  it('signed-in user cannot read from an unknown top-level collection', async () => {
    await seedData('unknowncollection', 'docid', { value: 'test' });
    await assertFails(getDoc(doc(ownerDb(), 'unknowncollection', 'docid')));
  });

  it('signed-in user cannot access usernames collection (removed feature)', async () => {
    await assertFails(
      setDoc(doc(ownerDb(), 'usernames', 'alice'), { uid: OWNER_UID })
    );
  });

  it('signed-in user cannot read usernames collection (removed feature)', async () => {
    await seedData('usernames', 'alice', { uid: OWNER_UID });
    await assertFails(getDoc(doc(ownerDb(), 'usernames', 'alice')));
  });
});
