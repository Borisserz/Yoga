# Yoga Firestore rules snippet

Live rules for `serzhanovich-ecosystem-ce700` were fetched via Firebase Rules API
(ruleset `fe62a70f-5835-432c-a0f6-d3756889d984`, release `cloud.firestore`) and
this YOGA block was appended **before** the default-deny `match /{document=**}`
without removing sister app paths.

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

Deployed with: `firebase deploy --only firestore:rules --project serzhanovich-ecosystem-ce700`
