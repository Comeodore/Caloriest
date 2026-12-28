# Caloriest

A calorie tracker for iPhone, SwiftUI, iOS 17 and newer. The repository is public: no secrets, key ids, private
addresses or open weaknesses in code, commits or this file. The file holds only what the code cannot say.

- The server (`caloriest-api`, a separate repository) owns the account's rows and serves the food data.
- The phone holds a full copy in SQLite (`Packages/CaloriestStore`, GRDB). Every screen reads only that copy.
- A write is finished when the phone has it. `SyncScheduler` sends it later, and no screen waits for the server.
- Sign in with Apple is the only sign-in. It asks for the name, never for the e-mail: the app has no use for it.

## Rules

- **Reuse first.** One problem has one solution in the whole app: extend what exists, and merge two ways when you find
  them. Look first at `NumericTextField`, `NumericLimit`, `Quantity`, `MainButtonStyle`, `KeyboardBar`, `hintToast`,
  `focusAfterPush`, `SheetHeader`, `tabHeader`, `SearchField`, `swipeToDelete`, `CollapsingRows`, `discardAlert`,
  `NumberRow`, `FieldsKeyboardBar`, `SwipeDeleteRow`, `TrendChartCard`, `ValueHistoryList`, `UndoableDeletions`,
  `CollapsibleSection`.
- **Native Apple design**, system controls first, bold decisions; the owner judges look and feel on his device. Colours
  come from the asset catalog in light and dark, animations from `AppMotion`. A filled button is `accentCta` with
  `textOnAccent`. `GlassSurface` is a plain card; Liquid Glass (`floatingSurface`) is for controls over content.
- **Honest numbers.** Never guess nutrition. A missing value shows as `—`, never as 0.
- Add a haptic where a system control would give one, through `.sensoryFeedback`, and list it in the report.
- Comments are rare: only where one is critically needed, for a trap or a reason the code cannot show. Rename
  before you comment; Swift has none. No SwiftUI previews.
- One text size: Dynamic Type is not followed or tested. No VoiceOver work. Metric units, English interface. A counted
  text gets its plural in `Localizable.xcstrings`; other texts stay in the code. Punctuation as Apple writes it: a
  button, a label, a title, a caption or a toast ends without a period; the sentences of an alert or an explanation
  keep theirs.
- Log through `Logger.caloriest(_:)` with a `[Tag]` prefix. User data is `privacy: .private`; never log a token.
- No analytics, ads or paywall. Do not build ahead of need.

## Data

- **The day changes at 04:00**: use `CalendarDay.today()` and `AppCalendar`, never `Calendar.current`, and store a day,
  never an instant.
- **A diary entry freezes its grams, calories and macros.** Name, brand and picture are read from the product or the
  recipe, so a rename shows in past entries; a received recipe is renamed only by its author. Corrected nutrition
  reaches past entries only when the user chooses "Update past entries".
- Unknown macros are absent in the store and on the server, all three or none. The screens' models carry them as three
  zeros with calories above 0 (`areMacrosUnknown`). One such ingredient makes a recipe's macros unknown, not its kcal.
- Barcodes are GTIN-14: pad with `BarcodeFormat.gtin14` before comparing, or a scan never matches the library.
- A body measurement that was not taken is absent, never 0. The grey number in an empty field is the last value and
  is saved only when typed.
- `defaultServingG` is a real serving, `packageG` the pack, `lastLoggedGrams` only the prefill of the amount: never
  write one into another. An untouched serving field is not saved; an empty one means no serving, not 0.
- **A daily target changes only by the user's hand.** A manual target wins, never changes goal or pace, and nothing
  automatic touches it. A calculated target is a stored number, the latest row of `dailyTargets`: only a change of
  what the formula uses (goal, pace, activity, sex, height, date of birth) or "Recalculate" on the Daily target screen
  writes a new one, never a new desired weight, a weigh-in, a birthday or a sync. `calculatedForKg` is the weight it
  was calculated for: always the latest weigh-in at that moment, and the screen says so before the number changes.
- No target goes below `KcalFloor`, and the user is told whenever the floor changed the number.
- A product stores its slug and `hasImage`, never a picture address. The server's picture never changes under its slug.
- Text from outside reaches the path of a request only through its gate: `RecipeImageURL` for a recipe photo,
  `RecipeShareLinkBuilder.parseImportToken` for the token of a link, `CatalogPicture` for a product picture,
  `BarcodeFormat.canBeLookedUp` for a scanned code. They are security checks: never loosen them or build a path by hand.
- A new synced field is a `ContractUpgrade` plus the same contract number on the server, which ships first. Never edit a
  migration or an upgrade that phones already have.

## Mechanics that break silently

- **View models, coordinators and mocks are `final nonisolated class`** with `@MainActor` on methods. The default is
  the main actor, and a class left with it crashes when a synchronous test frees it (swiftlang/swift#87316).
- No new `nonisolated(unsafe)` and no `@unchecked Sendable`: fix the cause.
- **One store action is one transaction and one queued change.** A save split in two is left half done when the app is
  killed. Only a changed serving is saved apart, after the diary, so that it never fails the entry.
- **Numeric fields** change the first responder only in the async reconcile of `NumericTextField`; doing it inside
  `updateUIView` freezes the keyboard. Their focus is a `@State` Bool, not `@FocusState`. `onCommit` stays synchronous:
  saving reads the clamped value right after `Keyboard.dismiss()`. View models hold text with "." in every locale.
- **Sign-out order:** stop the sync, flip the auth state and await its animation, end the session on the server, erase
  the copy, clear the reminders. Erasing earlier pulls the data from under visible screens.
- A 401 ends the session and keeps the copy, a 410 erases it, both through `SessionEvents` and only when the request
  carried the current token. Erase the copy through `SyncClient.forget`, so that a late answer writes nothing.
- A copy that is not downloaded yet is not a new user: `ProfileGateViewModel` waits and does not open the onboarding.
- `WeighInReminder` keeps its hand-written Codable methods: the synthesized ones recurse through `rawValue` and crash.
- The set of `presentationDetents` is constant while a sheet is open, only `selection` changes. Otherwise touches miss.
- A cover that opens the photo picker hangs on the sheet, not inside its `NavigationStack`, or the picker closes it.
- While a food sheet covers the diary (`isCoveredBySheet`), only removed rows change; the rest waits until it leaves.
- `diaryFoodRefreshTick` rises on every close of a food sheet, Cancel too, or a row's menu shows an old serving.
- **Diary entries and recipes are deleted by a swipe with 4 s to undo**, not from an alert or a long-press menu: those
  act while the system view closes, and the row vanishes without its animation.
- The pace slider uses `RowSwipeRecognizer` as an overlay: a SwiftUI `DragGesture` there stops the page from scrolling.
  In a list row that overlay would swallow the taps; `swipeToDelete` does not.
- A context menu preview gets no touches, so its controls are in the menu. The row needs `contextMenuLiftShape()`, or it
  lifts as a square.
- A recipe photo leaves the server only after the server accepted the deletion and no other recipe shows it.
- The notification delegate is set in `didFinishLaunching`, or a tap that starts the app is lost.
- The launch screen shows baked images: after a change of `OnbBackground` or `LaunchRingGeometry`, update and run
  `scripts/gen-launch-scenery.py` or `scripts/gen-launch-block.py`.

## Product

- Typing never moves the layout. A blocked button stays tappable: it moves the cursor to the field, and `hintToast` says
  what is missing, never naming a product.
- Food data comes only from our server, never from a shop. Online search starts on submit, a Gemini estimate on a tap,
  neither while typing: each is a live request. The app does not repeat a lookup, the screen offers Try again.
- "Not found" and "a shop did not answer" are different messages. Every estimate is labelled as one.

## Commands

```sh
scripts/check.sh                      # build, unit tests, pictures, UI journeys: about 5 minutes
scripts/check.sh quick                # without the UI journeys
scripts/check.sh BMRTests             # only this class or Class/test, of any layer
scripts/snapshots.sh record <Class>   # after an intended change of a screen; look at every new picture
scripts/sync-check.sh                 # the store package against the real server, in Docker; not part of check.sh
python3 scripts/demo-server.py 8099   # food server of the demo mode
xcrun simctl launch <udid> comeodore.Caloriest -demo full -demoSeeded.full NO  # fresh sample data, no account
fastlane asc_check --env appstore groups:Test  # checks the key, uploads nothing
fastlane beta --env appstore internal:true skip_tests:true changelog:"..."  # TestFlight, internal testers
```

- The other demo scenarios and launch arguments are in `DemoMode.swift`.
- Never use the real Sign in with Apple on a simulator: use demo mode, or `tests/serve.sh 8787` of the server repository
  and a debug app launched with `-server http://127.0.0.1:8787 -appleSub anna`.
- TestFlight is for internal testers only; without `internal:true` the lane releases to external ones. Skip the tests
  only when they just passed on the same code.

## Tests and simulators

- A small XCTest set for what a user would feel: a wrong number, lost data, a cut text, a screen that does not open. No
  tests for trifles. Expected values come from the rule or a published formula, never from the output of the code.
- Tests of the data layer use a real store and a stubbed connection (`LocalStoreTestCase`), not a mocked store.
- Run tests through the scripts, not raw `xcodebuild`: they use one simulator without clones.
- Each agent that drives the app has its own simulator and passes its UDID in every call. Sign a build before installing
  it: `codesign --force --deep --sign - <Caloriest.app>`. If a `Toggle` ignores a synthetic tap, drag across it.
- Other sessions work on this Mac: stop processes by PID, simulators by UDID, and delete only your own scratch paths.

## How we work

- **Nothing here is final.** Any rule or decision in this file can be challenged: research current best practice on
  the web, agree the change with the owner, then rewrite the line in place. No history, no dates, no "was / now": the
  file always reads as if it had been this way from the start. The code is the truth; a line that stopped being true is
  rewritten or removed in the same change.
- **Agents with clean contexts do the work.** The main session (latest Fable, high effort) plans, briefs, reviews and
  integrates. Every piece of implementation, review and testing goes to a fresh agent (latest Opus, xhigh effort) with
  a self-contained brief; independent pieces run in parallel.
- **One feature, one commit.** Work in progress is amended into the feature's commit, never stacked as fix-up commits.
  Split into two or three commits only when the pieces differ in meaning and the split makes the history clearer.
  Conventional Commits: `<type>: <imperative summary>` in 72 characters or less, then a line or two of why.
- **Done means shipped.** Once the owner accepts a feature: commit, push to `main`, then upload to TestFlight with the
  internal-testers command above. Nothing is pushed or shipped before that.
- **Language.** Everything written is in English. Chat with the owner, his questions and their buttons included, is in
  Russian.
- **Clean up.** Stop the processes and simulators you started, delete scratch files, and never touch uncommitted work
  that is not yours. No plan, decision, review or notes files in the repository: this file is the only document.
