/**
 * Caloriest — Firestore Security Rules Unit Tests
 *
 * Coverage matrix (from CLAUDE.md §8 Rules-unit-testing):
 *
 * ALLOW paths:
 *  - Owner reads/writes own diary, weights, checkins, foods, dishes, private/profile
 *  - Signed-in user reads users/{uid} (public profile)
 *  - Signed-in user reads foods/dishes when shareLibrary == true
 *  - Signed-in user reads usernames/{username}
 *  - Signed-in user creates usernames/{username} (valid, not reserved, not taken)
 *  - Owner creates users/{uid} with required fields
 *  - Owner updates users/{uid} without changing username
 *  - Owner deletes their own users/{uid} doc (GDPR right to erasure / debug reset)
 *  - Owner deletes a usernames/{username} doc they claimed (debug reset)
 *
 * DENY paths:
 *  - Unauthenticated user denied everything
 *  - Stranger cannot read diary / weights / checkins regardless of shareLibrary
 *  - Stranger cannot read foods/dishes when shareLibrary == false
 *  - Flipping shareLibrary to false: same food read now denied
 *  - Username cannot be claimed twice (second create fails)
 *  - Username cannot be changed via users/{uid} update (immutable)
 *  - Reserved usernames are denied on create
 *  - Stranger cannot delete another user's users/{uid} doc
 *  - Unauthenticated caller cannot delete a users/{uid} doc
 *  - usernames/{x} update denied (always — immutable)
 *  - Stranger cannot delete a usernames/{x} doc they do not own
 *  - Unauthenticated caller cannot delete a usernames/{x} doc
 *  - Default deny: unknown top-level collection is denied
 *  - Stranger cannot write to another user's subcollections
 *  - Owner cannot create username doc pointing to another uid
 */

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
  collection,
  addDoc,
} from 'firebase/firestore';

// ── Setup ──────────────────────────────────────────────────────────────────

const __dirname = dirname(fileURLToPath(import.meta.url));
const rulesPath = resolve(__dirname, '..', 'firestore.rules');
const rulesContent = readFileSync(rulesPath, 'utf-8');

const PROJECT_ID = 'caloriest-test';

// UIDs used in tests
const OWNER_UID = 'user_alice';
const STRANGER_UID = 'user_bob';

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

// ── Helpers ────────────────────────────────────────────────────────────────

function ownerCtx() {
  return testEnv.authenticatedContext(OWNER_UID);
}

function strangerCtx() {
  return testEnv.authenticatedContext(STRANGER_UID);
}

function anonCtx() {
  return testEnv.unauthenticatedContext();
}

/**
 * Seed data bypassing rules, used for arrange steps.
 */
async function seedData(
  collPath: string,
  docId: string,
  data: Record<string, unknown>
): Promise<void> {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), collPath, docId), data);
  });
}

// ── users/{uid} ────────────────────────────────────────────────────────────

describe('users/{uid} — public profile', () => {
  it('owner can create their own user doc with required fields', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      setDoc(doc(db, 'users', OWNER_UID), {
        username: 'alice',
        shareLibrary: false,
        profileComplete: false,
        displayName: 'Alice',
      })
    );
  });

  it('signed-in stranger can read a user doc', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
      profileComplete: true,
    });
    const db = strangerCtx().firestore();
    await assertSucceeds(getDoc(doc(db, 'users', OWNER_UID)));
  });

  it('unauthenticated user cannot read a user doc', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
    });
    const db = anonCtx().firestore();
    await assertFails(getDoc(doc(db, 'users', OWNER_UID)));
  });

  it('owner can update profile without touching username', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
      profileComplete: false,
    });
    const db = ownerCtx().firestore();
    await assertSucceeds(
      updateDoc(doc(db, 'users', OWNER_UID), {
        profileComplete: true,
        shareLibrary: true,
      })
    );
  });

  it('owner cannot change username after creation (immutable)', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
      profileComplete: false,
    });
    const db = ownerCtx().firestore();
    await assertFails(
      updateDoc(doc(db, 'users', OWNER_UID), {
        username: 'alice_renamed',
      })
    );
  });

  it('stranger cannot write to another user doc', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
    });
    const db = strangerCtx().firestore();
    await assertFails(
      updateDoc(doc(db, 'users', OWNER_UID), { shareLibrary: true })
    );
  });

  it('owner can delete their own user doc', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
    });
    const db = ownerCtx().firestore();
    await assertSucceeds(deleteDoc(doc(db, 'users', OWNER_UID)));
  });

  it('unauthenticated user cannot create a user doc', async () => {
    const db = anonCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'users', OWNER_UID), {
        username: 'alice',
        shareLibrary: false,
      })
    );
  });
});

// ── users/{uid}/private/{doc} ──────────────────────────────────────────────

describe('users/{uid}/private/{doc} — private profile', () => {
  it('owner can read their private profile', async () => {
    await seedData(`users/${OWNER_UID}/private`, 'profile', {
      sex: 'female',
      heightCm: 165,
    });
    const db = ownerCtx().firestore();
    await assertSucceeds(
      getDoc(doc(db, `users/${OWNER_UID}/private`, 'profile'))
    );
  });

  it('owner can write their private profile', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      setDoc(doc(db, `users/${OWNER_UID}/private`, 'profile'), {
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
    const db = strangerCtx().firestore();
    await assertFails(
      getDoc(doc(db, `users/${OWNER_UID}/private`, 'profile'))
    );
  });

  it('stranger cannot write private profile', async () => {
    const db = strangerCtx().firestore();
    await assertFails(
      setDoc(doc(db, `users/${OWNER_UID}/private`, 'profile'), {
        sex: 'male',
      })
    );
  });

  it('unauthenticated user cannot access private profile', async () => {
    await seedData(`users/${OWNER_UID}/private`, 'profile', { sex: 'female' });
    const db = anonCtx().firestore();
    await assertFails(
      getDoc(doc(db, `users/${OWNER_UID}/private`, 'profile'))
    );
  });
});

// ── users/{uid}/diary/{entryId} ────────────────────────────────────────────

describe('users/{uid}/diary — always private', () => {
  it('owner can read their own diary entry', async () => {
    await seedData(`users/${OWNER_UID}/diary`, 'entry1', {
      day: '2026-05-15',
      meal: 'breakfast',
      grams: 100,
    });
    const db = ownerCtx().firestore();
    await assertSucceeds(
      getDoc(doc(db, `users/${OWNER_UID}/diary`, 'entry1'))
    );
  });

  it('owner can write a diary entry', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      setDoc(doc(db, `users/${OWNER_UID}/diary`, 'entry1'), {
        day: '2026-05-15',
        meal: 'lunch',
        grams: 200,
      })
    );
  });

  it('stranger cannot read diary even when shareLibrary is true', async () => {
    // Arrange: owner has shareLibrary enabled
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: true,
      profileComplete: true,
    });
    await seedData(`users/${OWNER_UID}/diary`, 'entry1', {
      day: '2026-05-15',
      meal: 'breakfast',
      grams: 100,
    });
    const db = strangerCtx().firestore();
    await assertFails(
      getDoc(doc(db, `users/${OWNER_UID}/diary`, 'entry1'))
    );
  });

  it('stranger cannot write a diary entry', async () => {
    const db = strangerCtx().firestore();
    await assertFails(
      setDoc(doc(db, `users/${OWNER_UID}/diary`, 'entry1'), {
        day: '2026-05-15',
        meal: 'dinner',
        grams: 150,
      })
    );
  });

  it('unauthenticated user cannot access diary', async () => {
    await seedData(`users/${OWNER_UID}/diary`, 'entry1', { day: '2026-05-15' });
    const db = anonCtx().firestore();
    await assertFails(
      getDoc(doc(db, `users/${OWNER_UID}/diary`, 'entry1'))
    );
  });
});

// ── users/{uid}/weights/{entryId} ──────────────────────────────────────────

describe('users/{uid}/weights — always private', () => {
  it('owner can read their own weight entry', async () => {
    await seedData(`users/${OWNER_UID}/weights`, '2026-05-15', { kg: 72.5 });
    const db = ownerCtx().firestore();
    await assertSucceeds(
      getDoc(doc(db, `users/${OWNER_UID}/weights`, '2026-05-15'))
    );
  });

  it('owner can write a weight entry', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      setDoc(doc(db, `users/${OWNER_UID}/weights`, '2026-05-15'), { kg: 72.5 })
    );
  });

  it('stranger cannot read weights even when shareLibrary is true', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: true,
    });
    await seedData(`users/${OWNER_UID}/weights`, '2026-05-15', { kg: 72.5 });
    const db = strangerCtx().firestore();
    await assertFails(
      getDoc(doc(db, `users/${OWNER_UID}/weights`, '2026-05-15'))
    );
  });

  it('stranger cannot write a weight entry', async () => {
    const db = strangerCtx().firestore();
    await assertFails(
      setDoc(doc(db, `users/${OWNER_UID}/weights`, '2026-05-15'), { kg: 99.9 })
    );
  });

  it('unauthenticated user cannot access weights', async () => {
    await seedData(`users/${OWNER_UID}/weights`, '2026-05-15', { kg: 72.5 });
    const db = anonCtx().firestore();
    await assertFails(
      getDoc(doc(db, `users/${OWNER_UID}/weights`, '2026-05-15'))
    );
  });
});

// ── users/{uid}/checkins/{date} ────────────────────────────────────────────

describe('users/{uid}/checkins — always private', () => {
  it('owner can read their own check-in', async () => {
    await seedData(`users/${OWNER_UID}/checkins`, '2026-05-15', {
      hunger: 6,
      mood: 7,
    });
    const db = ownerCtx().firestore();
    await assertSucceeds(
      getDoc(doc(db, `users/${OWNER_UID}/checkins`, '2026-05-15'))
    );
  });

  it('owner can write a check-in', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      setDoc(doc(db, `users/${OWNER_UID}/checkins`, '2026-05-15'), {
        hunger: 5,
        mood: 8,
      })
    );
  });

  it('stranger cannot read checkins even when shareLibrary is true', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: true,
    });
    await seedData(`users/${OWNER_UID}/checkins`, '2026-05-15', { hunger: 5 });
    const db = strangerCtx().firestore();
    await assertFails(
      getDoc(doc(db, `users/${OWNER_UID}/checkins`, '2026-05-15'))
    );
  });

  it('stranger cannot write a check-in', async () => {
    const db = strangerCtx().firestore();
    await assertFails(
      setDoc(doc(db, `users/${OWNER_UID}/checkins`, '2026-05-15'), {
        hunger: 9,
        mood: 1,
      })
    );
  });

  it('unauthenticated user cannot access checkins', async () => {
    await seedData(`users/${OWNER_UID}/checkins`, '2026-05-15', { mood: 7 });
    const db = anonCtx().firestore();
    await assertFails(
      getDoc(doc(db, `users/${OWNER_UID}/checkins`, '2026-05-15'))
    );
  });
});

// ── users/{uid}/foods/{foodId} ─────────────────────────────────────────────

describe('users/{uid}/foods — conditionally public', () => {
  it('owner can read their own food', async () => {
    await seedData(`users/${OWNER_UID}/foods`, 'food1', {
      name: 'Oats',
      per100g: { kcal: 389, p: 17, f: 7, c: 66 },
    });
    const db = ownerCtx().firestore();
    await assertSucceeds(
      getDoc(doc(db, `users/${OWNER_UID}/foods`, 'food1'))
    );
  });

  it('owner can write a food', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      setDoc(doc(db, `users/${OWNER_UID}/foods`, 'food1'), {
        name: 'Oats',
        per100g: { kcal: 389, p: 17, f: 7, c: 66 },
        source: 'userCreated',
      })
    );
  });

  it('stranger can read food when shareLibrary is true', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: true,
    });
    await seedData(`users/${OWNER_UID}/foods`, 'food1', {
      name: 'Oats',
      per100g: { kcal: 389, p: 17, f: 7, c: 66 },
    });
    const db = strangerCtx().firestore();
    await assertSucceeds(
      getDoc(doc(db, `users/${OWNER_UID}/foods`, 'food1'))
    );
  });

  it('stranger cannot read food when shareLibrary is false', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
    });
    await seedData(`users/${OWNER_UID}/foods`, 'food1', {
      name: 'Oats',
      per100g: { kcal: 389, p: 17, f: 7, c: 66 },
    });
    const db = strangerCtx().firestore();
    await assertFails(
      getDoc(doc(db, `users/${OWNER_UID}/foods`, 'food1'))
    );
  });

  it('flipping shareLibrary to false denies previously readable food', async () => {
    // Arrange: shareLibrary starts true
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: true,
    });
    await seedData(`users/${OWNER_UID}/foods`, 'food1', {
      name: 'Oats',
      per100g: { kcal: 389, p: 17, f: 7, c: 66 },
    });

    // Confirm accessible
    const db = strangerCtx().firestore();
    await assertSucceeds(getDoc(doc(db, `users/${OWNER_UID}/foods`, 'food1')));

    // Flip shareLibrary to false (bypass rules to simulate owner toggle)
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
    });

    // Now the same read must fail
    await assertFails(getDoc(doc(db, `users/${OWNER_UID}/foods`, 'food1')));
  });

  it('stranger cannot write to another user foods', async () => {
    const db = strangerCtx().firestore();
    await assertFails(
      setDoc(doc(db, `users/${OWNER_UID}/foods`, 'food_malicious'), {
        name: 'hacked',
        per100g: { kcal: 0, p: 0, f: 0, c: 0 },
      })
    );
  });

  it('unauthenticated user cannot read food', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: true,
    });
    await seedData(`users/${OWNER_UID}/foods`, 'food1', { name: 'Oats' });
    const db = anonCtx().firestore();
    await assertFails(getDoc(doc(db, `users/${OWNER_UID}/foods`, 'food1')));
  });
});

// ── users/{uid}/dishes/{dishId} ────────────────────────────────────────────

describe('users/{uid}/dishes — conditionally public', () => {
  it('owner can read their own dish', async () => {
    await seedData(`users/${OWNER_UID}/dishes`, 'dish1', {
      name: 'Porridge',
      cookedWeightG: 400,
      per100g: { kcal: 80, p: 4, f: 2, c: 12 },
      ingredients: [],
    });
    const db = ownerCtx().firestore();
    await assertSucceeds(
      getDoc(doc(db, `users/${OWNER_UID}/dishes`, 'dish1'))
    );
  });

  it('owner can write a dish', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      setDoc(doc(db, `users/${OWNER_UID}/dishes`, 'dish1'), {
        name: 'Porridge',
        cookedWeightG: 400,
        per100g: { kcal: 80, p: 4, f: 2, c: 12 },
        ingredients: [],
      })
    );
  });

  it('stranger can read dish when shareLibrary is true', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: true,
    });
    await seedData(`users/${OWNER_UID}/dishes`, 'dish1', {
      name: 'Porridge',
      cookedWeightG: 400,
      per100g: { kcal: 80, p: 4, f: 2, c: 12 },
      ingredients: [],
    });
    const db = strangerCtx().firestore();
    await assertSucceeds(
      getDoc(doc(db, `users/${OWNER_UID}/dishes`, 'dish1'))
    );
  });

  it('stranger cannot read dish when shareLibrary is false', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
    });
    await seedData(`users/${OWNER_UID}/dishes`, 'dish1', {
      name: 'Porridge',
    });
    const db = strangerCtx().firestore();
    await assertFails(
      getDoc(doc(db, `users/${OWNER_UID}/dishes`, 'dish1'))
    );
  });

  it('flipping shareLibrary to false denies previously readable dish', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: true,
    });
    await seedData(`users/${OWNER_UID}/dishes`, 'dish1', { name: 'Porridge' });

    const db = strangerCtx().firestore();
    await assertSucceeds(
      getDoc(doc(db, `users/${OWNER_UID}/dishes`, 'dish1'))
    );

    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
    });

    await assertFails(
      getDoc(doc(db, `users/${OWNER_UID}/dishes`, 'dish1'))
    );
  });

  it('stranger cannot write to another user dishes', async () => {
    const db = strangerCtx().firestore();
    await assertFails(
      setDoc(doc(db, `users/${OWNER_UID}/dishes`, 'dish_malicious'), {
        name: 'hacked',
      })
    );
  });

  it('unauthenticated user cannot read dish', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: true,
    });
    await seedData(`users/${OWNER_UID}/dishes`, 'dish1', { name: 'Porridge' });
    const db = anonCtx().firestore();
    await assertFails(getDoc(doc(db, `users/${OWNER_UID}/dishes`, 'dish1')));
  });
});

// ── usernames/{username} ────────────────────────────────────────────────────

describe('usernames — uniqueness index', () => {
  it('signed-in user can read a username doc', async () => {
    await seedData('usernames', 'alice', { uid: OWNER_UID });
    const db = strangerCtx().firestore();
    await assertSucceeds(getDoc(doc(db, 'usernames', 'alice')));
  });

  it('unauthenticated user cannot read a username doc', async () => {
    await seedData('usernames', 'alice', { uid: OWNER_UID });
    const db = anonCtx().firestore();
    await assertFails(getDoc(doc(db, 'usernames', 'alice')));
  });

  it('owner can claim a valid username pointing to their uid', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      setDoc(doc(db, 'usernames', 'alice'), { uid: OWNER_UID })
    );
  });

  it('user cannot create username doc pointing to another uid', async () => {
    // Bob tries to point the username doc at Alice's uid
    const db = strangerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'aliasforali'), { uid: OWNER_UID })
    );
  });

  it('username cannot be claimed twice (second create fails)', async () => {
    await seedData('usernames', 'alice', { uid: OWNER_UID });
    // Bob tries to create the same username doc
    const db = strangerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'alice'), { uid: STRANGER_UID })
    );
  });

  it('reserved username "admin" is denied', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'admin'), { uid: OWNER_UID })
    );
  });

  it('reserved username "caloriest" is denied', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'caloriest'), { uid: OWNER_UID })
    );
  });

  it('reserved username "me" is denied', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'me'), { uid: OWNER_UID })
    );
  });

  it('reserved username "support" is denied', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'support'), { uid: OWNER_UID })
    );
  });

  it('reserved username "system" is denied', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'system'), { uid: OWNER_UID })
    );
  });

  it('username starting with a digit is denied (format rule)', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', '1alice'), { uid: OWNER_UID })
    );
  });

  it('username too short (< 3 chars) is denied', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'ab'), { uid: OWNER_UID })
    );
  });

  it('username too long (> 20 chars) is denied', async () => {
    // 21-char string: starts with a letter, only lowercase alphanumeric — violates {2,19} part
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'abcdefghijklmnopqrstu'), { uid: OWNER_UID })
    );
  });

  it('username with uppercase letter is denied (format rule)', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'Admin'), { uid: OWNER_UID })
    );
  });

  it('username with space is denied (format rule)', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'abc def'), { uid: OWNER_UID })
    );
  });

  it('username with special char (!) is denied (format rule)', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'abc!'), { uid: OWNER_UID })
    );
  });

  // Newly-added reserved names (added in the last rules update)
  const RESERVED_NEW_SAMPLES = ['anonymous', 'deleted', 'owner_'] as const;
  for (const name of RESERVED_NEW_SAMPLES) {
    it(`newly-reserved username "${name}" is denied`, async () => {
      const db = ownerCtx().firestore();
      await assertFails(
        setDoc(doc(db, 'usernames', name), { uid: OWNER_UID })
      );
    });
  }

  it('username update is denied', async () => {
    await seedData('usernames', 'alice', { uid: OWNER_UID });
    const db = ownerCtx().firestore();
    await assertFails(
      updateDoc(doc(db, 'usernames', 'alice'), { uid: OWNER_UID })
    );
  });

  it('owner can delete a username doc they claimed', async () => {
    await seedData('usernames', 'alice', { uid: OWNER_UID });
    const db = ownerCtx().firestore();
    await assertSucceeds(deleteDoc(doc(db, 'usernames', 'alice')));
  });

  it('unauthenticated user cannot create a username doc', async () => {
    const db = anonCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'usernames', 'hacker'), { uid: 'any' })
    );
  });
});

// ── users/{uid} username immutability ──────────────────────────────────────

describe('users/{uid} username immutability', () => {
  it('owner cannot change username field via users/{uid} update', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
      profileComplete: true,
    });
    const db = ownerCtx().firestore();
    await assertFails(
      updateDoc(doc(db, 'users', OWNER_UID), { username: 'newname' })
    );
  });

  it('owner can update other fields while leaving username unchanged', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
      profileComplete: false,
    });
    const db = ownerCtx().firestore();
    await assertSucceeds(
      updateDoc(doc(db, 'users', OWNER_UID), {
        profileComplete: true,
      })
    );
  });
});

// ── users/{uid} update whitelist (hasOnly guard) ───────────────────────────
// These tests cover the hasOnly(['displayName','shareLibrary','profileComplete',
// 'updatedAt']) rule that replaced the old !affectedKeys() pattern.
// The key new behaviour: unknown-field injection is denied by default.

describe('users/{uid} update — hasOnly whitelist', () => {
  beforeEach(async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
      profileComplete: false,
      displayName: 'Alice',
    });
  });

  // ── Allow paths ──────────────────────────────────────────────────────────

  it('owner can update displayName alone', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      updateDoc(doc(db, 'users', OWNER_UID), { displayName: 'Alice B.' })
    );
  });

  it('owner can update shareLibrary alone', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      updateDoc(doc(db, 'users', OWNER_UID), { shareLibrary: true })
    );
  });

  it('owner can update profileComplete alone (onboarding Reveal flip)', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      updateDoc(doc(db, 'users', OWNER_UID), { profileComplete: true })
    );
  });

  it('owner can update updatedAt alone', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      updateDoc(doc(db, 'users', OWNER_UID), { updatedAt: new Date() })
    );
  });

  it('owner can update multiple whitelisted fields in one call', async () => {
    const db = ownerCtx().firestore();
    await assertSucceeds(
      updateDoc(doc(db, 'users', OWNER_UID), {
        profileComplete: true,
        updatedAt: new Date(),
      })
    );
  });

  // ── Deny paths ───────────────────────────────────────────────────────────

  it('owner cannot update username (immutable — not in whitelist)', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      updateDoc(doc(db, 'users', OWNER_UID), { username: 'alice_new' })
    );
  });

  it('owner cannot update createdAt (server-stamped — not in whitelist)', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      updateDoc(doc(db, 'users', OWNER_UID), { createdAt: new Date() })
    );
  });

  it('owner cannot inject an unknown field (isAdmin) — hasOnly blocks it', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      updateDoc(doc(db, 'users', OWNER_UID), { isAdmin: true })
    );
  });

  it('owner cannot inject an unknown field (quotaOverride) — hasOnly blocks it', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      updateDoc(doc(db, 'users', OWNER_UID), { quotaOverride: 999 })
    );
  });

  it('stranger cannot update the doc at all', async () => {
    const db = strangerCtx().firestore();
    await assertFails(
      updateDoc(doc(db, 'users', OWNER_UID), { displayName: 'Hacker' })
    );
  });
});

// ── Owner-delete coverage ───────────────────────────────────────────────────
// Verifies the two owner-delete paths added for the debug "Reset onboarding"
// affordance: users/{uid} and usernames/{username}.

describe('owner-delete — users/{uid}', () => {
  it('owner can delete their own user doc', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
      profileComplete: true,
    });
    const db = ownerCtx().firestore();
    await assertSucceeds(deleteDoc(doc(db, 'users', OWNER_UID)));
  });

  it('stranger cannot delete another user doc', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
      profileComplete: true,
    });
    const db = strangerCtx().firestore();
    await assertFails(deleteDoc(doc(db, 'users', OWNER_UID)));
  });

  it('unauthenticated caller cannot delete a user doc', async () => {
    await seedData('users', OWNER_UID, {
      username: 'alice',
      shareLibrary: false,
      profileComplete: true,
    });
    const db = anonCtx().firestore();
    await assertFails(deleteDoc(doc(db, 'users', OWNER_UID)));
  });
});

describe('owner-delete — usernames/{username}', () => {
  it('owner can delete a username doc they claimed', async () => {
    await seedData('usernames', 'alice', { uid: OWNER_UID });
    const db = ownerCtx().firestore();
    await assertSucceeds(deleteDoc(doc(db, 'usernames', 'alice')));
  });

  it('stranger cannot delete a username doc they do not own', async () => {
    await seedData('usernames', 'alice', { uid: OWNER_UID });
    const db = strangerCtx().firestore();
    await assertFails(deleteDoc(doc(db, 'usernames', 'alice')));
  });

  it('unauthenticated caller cannot delete a username doc', async () => {
    await seedData('usernames', 'alice', { uid: OWNER_UID });
    const db = anonCtx().firestore();
    await assertFails(deleteDoc(doc(db, 'usernames', 'alice')));
  });

  it('username update remains denied even when owner requests it', async () => {
    await seedData('usernames', 'alice', { uid: OWNER_UID });
    const db = ownerCtx().firestore();
    await assertFails(
      updateDoc(doc(db, 'usernames', 'alice'), { uid: OWNER_UID })
    );
  });
});

// ── Default deny — unknown collections ─────────────────────────────────────

describe('default deny', () => {
  it('signed-in user cannot write to an unknown top-level collection', async () => {
    const db = ownerCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'unknowncollection', 'docid'), { value: 'test' })
    );
  });

  it('unauthenticated user cannot write to an unknown top-level collection', async () => {
    const db = anonCtx().firestore();
    await assertFails(
      setDoc(doc(db, 'unknowncollection', 'docid'), { value: 'test' })
    );
  });

  it('signed-in user cannot read from an unknown top-level collection', async () => {
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'unknowncollection', 'docid'), {
        value: 'test',
      });
    });
    const db = ownerCtx().firestore();
    await assertFails(getDoc(doc(db, 'unknowncollection', 'docid')));
  });
});
