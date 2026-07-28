# Yoga Firestore rules — status

**Deployed** 2026-07-28 to `serzhanovich-ecosystem-ce700` (ruleset `6957a29f-…`).

Live release was verified as prior Workout+Food+RPG rules **plus** additive:

```
    match /yoga_users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }

    match /yoga_leaderboard/{entryId} {
      allow read: if request.auth != null;
      allow create, update, delete: if request.auth != null
                                    && request.auth.uid == entryId;
    }
```

Source of truth locally: `firebase/firestore.rules` (exact live snapshot + yoga block).
