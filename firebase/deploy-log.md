# Firebase deployment log

## 2026-07-28 (prior backend agent)

`firebase deploy --only functions:yogaDeleteUserData --config firebase.json --project serzhanovich-ecosystem-ce700 --non-interactive`

Result: not deployed. Firebase CLI reported that no function matched the selector. No remote resources changed.

## 2026-07-28 (verify agent)

Artifacts completed locally:

- `firebase/functions/` — `yogaDeleteUserData` (codebase `yoga`), no Auth delete, only `yoga_users` + `yoga_leaderboard`
- `firebase/firestore.rules` — merged from sister local copies + yoga_* (live rules NOT fetched)
- `firebase/RULES_CONSOLE_ADD.md` — prefer console-only yoga block
- Root `firebase.json` — codebase `yoga` + firestore paths
- Root `.firebaserc` — default `serzhanovich-ecosystem-ce700`

Rules deploy: **SKIPPED** (merge not verified against live).

Function deploy: pending (see later entries).
