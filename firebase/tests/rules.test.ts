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
  doc,
  getDoc,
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
const ALICE = 'alice';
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
    username: ALICE,
    shareLibrary: false,
    profileComplete: false,
    displayName: 'Alice',
    ...over,
  };
}

async function seedOwnerUser(share: boolean): Promise<void> {
  await seedData('users', OWNER_UID, userDoc({ shareLibrary: share }));
}

async function seedUsername(
  name: string = ALICE,
  uid: string = OWNER_UID
): Promise<void> {
  await seedData('usernames', name, { uid });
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

    it(`stranger cannot read ${coll} even when shareLibrary is true`, async () => {
      await seedOwnerUser(true);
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

function sharedLibraryGateSuite(
  coll: string,
  sample: Record<string, unknown>
): void {
  const docId = `${coll}1`;

  describe(`users/{uid}/${coll} — conditionally public`, () => {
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

    it(`stranger can read ${coll} when shareLibrary is true`, async () => {
      await seedOwnerUser(true);
      await seedData(`users/${OWNER_UID}/${coll}`, docId, sample);
      await assertSucceeds(
        getDoc(doc(strangerDb(), `users/${OWNER_UID}/${coll}`, docId))
      );
    });

    it(`stranger cannot read ${coll} when shareLibrary is false`, async () => {
      await seedOwnerUser(false);
      await seedData(`users/${OWNER_UID}/${coll}`, docId, sample);
      await assertFails(
        getDoc(doc(strangerDb(), `users/${OWNER_UID}/${coll}`, docId))
      );
    });

    it(`flipping shareLibrary to false denies previously readable ${coll}`, async () => {
      await seedOwnerUser(true);
      await seedData(`users/${OWNER_UID}/${coll}`, docId, sample);
      await assertSucceeds(
        getDoc(doc(strangerDb(), `users/${OWNER_UID}/${coll}`, docId))
      );
      await seedOwnerUser(false);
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
      await seedOwnerUser(true);
      await seedData(`users/${OWNER_UID}/${coll}`, docId, sample);
      await assertFails(
        getDoc(doc(anonDb(), `users/${OWNER_UID}/${coll}`, docId))
      );
    });
  });
}

// ── users/{uid} ────────────────────────────────────────────────────────────────

describe('users/{uid} — public profile', () => {
  it('owner can create their own user doc with required fields', async () => {
    await assertSucceeds(
      setDoc(doc(ownerDb(), 'users', OWNER_UID), {
        username: ALICE,
        shareLibrary: false,
        profileComplete: false,
        displayName: 'Alice',
      })
    );
  });

  it('signed-in stranger can read a user doc', async () => {
    await seedData('users', OWNER_UID, userDoc({ profileComplete: true }));
    await assertSucceeds(getDoc(doc(strangerDb(), 'users', OWNER_UID)));
  });

  it('unauthenticated user cannot read a user doc', async () => {
    await seedData('users', OWNER_UID, userDoc());
    await assertFails(getDoc(doc(anonDb(), 'users', OWNER_UID)));
  });

  it('owner can update profile without touching username', async () => {
    await seedData('users', OWNER_UID, userDoc());
    await assertSucceeds(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), {
        profileComplete: true,
        shareLibrary: true,
      })
    );
  });

  it('owner cannot change username after creation (immutable)', async () => {
    await seedData('users', OWNER_UID, userDoc());
    await assertFails(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), {
        username: 'alice_renamed',
      })
    );
  });

  it('stranger cannot write to another user doc', async () => {
    await seedData('users', OWNER_UID, userDoc());
    await assertFails(
      updateDoc(doc(strangerDb(), 'users', OWNER_UID), { shareLibrary: true })
    );
  });

  it('owner can delete their own user doc', async () => {
    await seedData('users', OWNER_UID, userDoc());
    await assertSucceeds(deleteDoc(doc(ownerDb(), 'users', OWNER_UID)));
  });

  it('unauthenticated user cannot create a user doc', async () => {
    await assertFails(
      setDoc(doc(anonDb(), 'users', OWNER_UID), {
        username: ALICE,
        shareLibrary: false,
      })
    );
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

privateSubcollectionSuite('checkins', DAY, { hunger: 6, mood: 7 });

privateSubcollectionSuite('ingredients', 'ingredient1', espressoPayload);

// ── Conditionally-public subcollections via generator ─────────────────────────

sharedLibraryGateSuite('foods', oatsPayload);

sharedLibraryGateSuite('dishes', porridgePayload);

// ── usernames/{username} ───────────────────────────────────────────────────────

describe('usernames — uniqueness index', () => {
  it('signed-in user can read a username doc', async () => {
    await seedUsername();
    await assertSucceeds(getDoc(doc(strangerDb(), 'usernames', ALICE)));
  });

  it('unauthenticated user cannot read a username doc', async () => {
    await seedUsername();
    await assertFails(getDoc(doc(anonDb(), 'usernames', ALICE)));
  });

  it('owner can claim a valid username pointing to their uid', async () => {
    await assertSucceeds(
      setDoc(doc(ownerDb(), 'usernames', ALICE), { uid: OWNER_UID })
    );
  });

  it('user cannot create username doc pointing to another uid', async () => {
    await assertFails(
      setDoc(doc(strangerDb(), 'usernames', 'aliasforali'), { uid: OWNER_UID })
    );
  });

  it('username cannot be claimed twice (second create fails)', async () => {
    await seedUsername();
    await assertFails(
      setDoc(doc(strangerDb(), 'usernames', ALICE), { uid: STRANGER_UID })
    );
  });

  const RESERVED_SAMPLES: readonly string[] = [
    'admin', 'caloriest', 'me', 'support', 'system',
    'anonymous', 'deleted', 'owner_',
  ];
  for (const name of RESERVED_SAMPLES) {
    it(`reserved username "${name}" is denied`, async () => {
      await assertFails(
        setDoc(doc(ownerDb(), 'usernames', name), { uid: OWNER_UID })
      );
    });
  }

  const BAD_USERNAMES: [string, string][] = [
    ['1alice',                'starts with digit'],
    ['ab',                    'too short (< 3 chars)'],
    ['abcdefghijklmnopqrstu', 'too long (> 20 chars)'],
    ['Admin',                 'contains uppercase letter'],
    ['abc def',               'contains space'],
    ['abc!',                  'contains special char (!)'],
  ];
  for (const [name, reason] of BAD_USERNAMES) {
    it(`username "${name}" is denied — ${reason}`, async () => {
      await assertFails(
        setDoc(doc(ownerDb(), 'usernames', name), { uid: OWNER_UID })
      );
    });
  }

  it('username update is denied', async () => {
    await seedUsername();
    await assertFails(
      updateDoc(doc(ownerDb(), 'usernames', ALICE), { uid: OWNER_UID })
    );
  });

  it('owner can delete a username doc they claimed', async () => {
    await seedUsername();
    await assertSucceeds(deleteDoc(doc(ownerDb(), 'usernames', ALICE)));
  });

  it('unauthenticated user cannot create a username doc', async () => {
    await assertFails(
      setDoc(doc(anonDb(), 'usernames', 'hacker'), { uid: 'any' })
    );
  });
});

// ── users/{uid} username immutability ─────────────────────────────────────────

describe('users/{uid} username immutability', () => {
  it('owner cannot change username field via users/{uid} update', async () => {
    await seedData('users', OWNER_UID, userDoc({ profileComplete: true }));
    await assertFails(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), { username: 'newname' })
    );
  });

  it('owner can update other fields while leaving username unchanged', async () => {
    await seedData('users', OWNER_UID, userDoc());
    await assertSucceeds(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), {
        profileComplete: true,
      })
    );
  });
});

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

  it('owner can update shareLibrary alone', async () => {
    await assertSucceeds(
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

  it('owner cannot update username (immutable — not in whitelist)', async () => {
    await assertFails(
      updateDoc(doc(ownerDb(), 'users', OWNER_UID), { username: 'alice_new' })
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

describe('owner-delete — usernames/{username}', () => {
  it('stranger cannot delete a username doc they do not own', async () => {
    await seedUsername();
    await assertFails(deleteDoc(doc(strangerDb(), 'usernames', ALICE)));
  });

  it('unauthenticated caller cannot delete a username doc', async () => {
    await seedUsername();
    await assertFails(deleteDoc(doc(anonDb(), 'usernames', ALICE)));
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
});
