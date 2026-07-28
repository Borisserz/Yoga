# Yoga Firestore rules — console add (preferred)

**Do not** `firebase deploy --only firestore:rules` from this repo until live
rules for `serzhanovich-ecosystem-ce700` are fetched and diffed against
`firebase/firestore.rules`. Local merge is based on sister repo copies
(rpg-fitness is the richest), not a confirmed live snapshot.

## Add in Firebase Console → Firestore → Rules

Insert **before** the final `match /{document=**}` default-deny block:

```
    // YOGA
    match /yoga_users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }

    match /yoga_leaderboard/{entryId} {
      allow read: if request.auth != null;
      allow create, update, delete: if request.auth != null
                                    && request.auth.uid == entryId;
    }
```

Without this, client writes to `yoga_users` / `yoga_leaderboard` fail with
permission-denied (expected until rules are live). Cloud Function
`yogaDeleteUserData` uses Admin SDK and does not need these client rules.
