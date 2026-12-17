# Firebase deployment log

## 2026-07-28 (prior backend agent)

`firebase deploy --only functions:yogaDeleteUserData --config firebase.json --project serzhanovich-ecosystem-ce700 --non-interactive`

Result: not deployed. Firebase CLI reported that no function matched the selector. No remote resources changed.

## 2026-07-28 (verify agent)

### Artifacts

- `firebase/functions/` — `yogaDeleteUserData` (codebase `yoga`), deletes only `yoga_users/{uid}` + `yoga_leaderboard/{uid}`; no Auth delete; no `users/{uid}` wipe
- `firebase/firestore.rules` — live ruleset snapshot + yoga_* only
- `firebase/RULES_CONSOLE_ADD.md` — console snippet (kept for reference)
- Root `firebase.json` — codebase `yoga` + firestore paths
- Root `.firebaserc` — default `serzhanovich-ecosystem-ce700`

### Inventory

- Live function `yogaDeleteUserData` already ACTIVE (codebase `yoga`, us-central1) before this agent’s update attempts
- Live rules (before): Workout + Food + RPG paths, **no** `yoga_*` (ruleset `fe62a70f-…`, updated 2026-06-30)
- Sister collections present in DB (e.g. legendary_routines, premium_recipes, clans)

### Function deploy

```
firebase deploy --only functions:yoga --project serzhanovich-ecosystem-ce700 --non-interactive
```

Attempt 1–2: HTTP **409** unable to queue operation while updating `yoga:yogaDeleteUserData`. Function remained ACTIVE; `updateTime` advanced to `2026-07-28T17:59:38Z` (codebase label `yoga`). Treat as **live**; re-sync may still be needed if 409 left a stale revision.

Unit test: `node --test test/deleteYogaData.test.js` → pass.

### Rules deploy

Verified diff vs live: **only** additive `yoga_users` / `yoga_leaderboard` blocks; Workout/Food/RPG/Stepper(users subcoll) retained.

```
firebase deploy --only firestore:rules --project serzhanovich-ecosystem-ce700 --non-interactive
```

Result: **Deploy complete** (exit 0). Live release now ruleset `6957a29f-…` (`updateTime` 2026-07-28T18:02:00Z). Confirmed `yoga_users` + `yoga_leaderboard` present; legendary/clans retained.

### Client

`FirebaseManager`: `yoga_users`, `yoga_leaderboard`, callable `yogaDeleteUserData` — matches deployed names.

### Build

See later entries / xcodebuild logs under `/tmp/yoga-xcodebuild*.txt`.

## 2026-12-17 (pre-release v2.0 hardening deploy)

```
firebase deploy --only firestore:rules,firestore:indexes,functions:yoga --project serzhanovich-ecosystem-ce700 --non-interactive
```

- Verified 0 diff against live rules outside the `yoga_*` block before editing.
- Deployed hardened `yoga_*` Firestore rules (`isServerTimestamp`, non-whitespace `displayName <= 64`, XP/level consistency bounds, `yoga_leaderboard` `list` limit `<= 50`, `yoga_ai_quota` client deny), `yoga_ai_quota.expiresAt` TTL index, `yoga:yogaDeleteUserData`, and `yoga:yogaAiProxy` (App Check fail-closed by default, mandatory `X-Device-Install-ID` when enforced, 20s overall OpenRouter deadline budget, structured `firebase-functions/logger`).
- Result: **Deploy complete** (exit 0). Unit tests: `cd firebase/functions && npm test` → 14/14 pass.
