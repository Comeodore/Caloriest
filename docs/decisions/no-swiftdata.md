# ADR — Why no SwiftData

**Status:** SUPERSEDED (owner, 2026-08-19) — SwiftData/CoreData are allowed as part of the Firebase exit direction (CLAUDE.md, "Direction: phase Firebase out"). Originally accepted May 2026; the rationale below is historical.
**Supersedes:** the long-form rationale that used to live in CLAUDE.md.

## Decision

Caloriest does NOT use SwiftData. Firestore SDK's offline cache is the single source of local state for cloud-synced data; `@State` / `@Observable` / `UserDefaults` cover transient and per-device state.

## Why

**What Firestore SDK already does** (the only thing SwiftData would buy us):
1. ~40 MB persistent on-disk cache. Survives kill-app, reboot, airplane mode.
2. `setData()` / `updateData()` write to local cache synchronously. View listeners republish within the same RunLoop tick.
3. `@FirestoreQuery` is the property-wrapper analogue of `@Query` from SwiftData — same listener lifecycle, same automatic republish.
4. Compound queries cover every Caloriest read.
5. Server-stamped `updatedAt` + automatic LWW conflict resolution.
6. Cross-device sync with zero sync code.

**What adding SwiftData on top would cost:**
- Duplicate models (`@Model` classes alongside the Codable structs Firestore consumes).
- A hand-written sync engine between SwiftData and Firestore — exactly the thing the Firebase decision deleted.
- A custom LWW engine for the two-truth-source case.
- Guaranteed drift between the two layers.

## When SwiftData would have been right (none of these apply)

- Pure-offline app, no cloud sync.
- >40 MB local data per user (Caloriest stores ~10 KB/day, ~36 MB over 10 years).
- Complex local object graphs queried reactively via `#Predicate`.
- Heavy local-only state Firestore can't model.

## Local-only state — what to use

| Use case | Mechanism |
|---|---|
| Transient view state, view-model state | `@State`, `@Observable` |
| Per-device preferences (units, meal windows) | `UserDefaults` |
| 4-second undo coordinator | `@Observable nonisolated` Task dict — `Coordinators/DiaryDeletionCoordinator.swift` |

## When to revisit

If a future feature can't be expressed with Firestore + `@State` + `UserDefaults` — e.g., a fully-offline mode targeting users without accounts, or a feature with >100 MB local cache requirements. Revisit then; not before.
