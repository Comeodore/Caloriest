# Manual QA gates — every release

Walk through every item on a fresh simulator + a real device. Fail any one → fix before tagging the build.

## Onboarding & Auth

- [ ] Sign in with Google as a new user → username step (try a taken name → inline error → pick available) → full profile setup → sign out → sign in again on the same sim → land directly on the Diary tab with all data intact.
- [ ] Kill the app mid-profile-setup → relaunch → profile setup resumes at the right step (because `profileComplete: false` is in Firestore).
- [ ] Sign out, then sign in with a **different** Google account → `Firestore.firestore().clearPersistence()` was called, fresh onboarding starts.
- [ ] Username collision: on sim 1 mid-registration, type `vlad`. On sim 2, register first with `vlad`. On sim 1, confirm → transaction fails → inline error → pick another → success.
- [ ] Back button on Username step signs the user out and returns to Welcome (fresh sim: pick wrong Google account → tap back → Welcome appears → re-sign-in with correct account works).
- [ ] Back button on any subsequent step (About / Body / Activity / Goal / Pace) pops to the previous step preserving all values.
- [ ] Username step shows "STEP 1 OF 6" in top-trailing nav area and first progress segment filled.
- [ ] About shows "STEP 2 OF 6" with two segments filled. Each subsequent counted step advances by one (Body=3, Activity=4, Goal=5, Pace=6).
- [ ] Abandon onboarding mid-flow via the DEBUG sign-out OR back-button-on-Username → no orphan docs in Firestore (Console: `users/{uid}` is absent, `usernames/{typed-name}` is absent).
- [ ] Username collision race (Console: manually create `usernames/{typed-name}` between Username step and Reveal) → on Start tracking, user is bounced back to Username step with typed value retained AND red "Already taken" indicator showing. Other draft fields survive (Sex / DOB / Body / Activity / Goal / Pace). Pick a new username → Continue → Reveal → Start tracking → succeeds.

## Diary main screen

- [ ] On today: title is "Today" alone, no trailing date pill.
- [ ] At zero kcal eaten, ring track is clearly visible in both light and dark mode.
- [ ] Tap title → date picker expands in place (animation < 400 ms). Week starts on Monday.
- [ ] Tap a day in the expanded picker → grid collapses, selected day is loaded.
- [ ] Tap title again → grid collapses without changing selection.
- [ ] Swipe left/right on expanded month → month navigation works.
- [ ] Days with logged entries show a muted dot; today shows the accent dot; future days are disabled at 35% opacity.
- [ ] Auto meal-picking: logging at 22:30 routes to "Other", not legacy "Snack".

## Data integrity

- [ ] Airplane mode: add 5 foods, kill app, relaunch, reconnect — all 5 appear in Firestore within seconds.
- [ ] Diary screen 60 fps verified via Instruments during a 90-day scroll. No hitches > 16 ms.
- [ ] Barcode scan against 5 well-known EU products.
- [ ] Timezone: set sim to UTC, log a meal at 23:30 local. Change sim to Tokyo (UTC+9). Meal still shows on its original day.

## Privacy

- [ ] **Library privacy flip:** on sim A, search `@me` → result found, library viewable. On primary sim, Settings → Share my custom library OFF. On sim A, next listener returns empty / `permission-denied`.
- [ ] **Diary never leaks:** on sim A, attempt `db.collection("users/<my-uid>/diary").getDocuments()` — Firestore returns `permission-denied`. Confirmed in the rules-unit-test suite too.

## Library copy + Delete

- [ ] **Library copy:** save a friend's dish to my library. Original friend later edits their dish — my copy is unchanged.
- [ ] **Delete + undo:** add a food to dinner. Trailing-swipe → Delete. Toast appears. Tap Undo within 4 s → row restored. Repeat, wait 4 s, no Undo → row gone from Firestore on every device.

## Macro toggle on the diary

- [ ] Tap the nutrition card toggle: ring morphs to 4-ring stack with matched-geometry continuity, macro detail row slides in below within ~350 ms.
- [ ] Toggle again: reverses. State persists across app launches.
- [ ] Macros that are nil in the source food render as `—`, not `0g`.
