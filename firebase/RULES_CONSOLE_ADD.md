# Yoga Firestore rules — status

Source of truth locally: `firebase/firestore.rules` (deployed to `serzhanovich-ecosystem-ce700` via `firebase deploy --only firestore:rules`).

Current hardened Yoga rules block (appended inside `match /databases/{database}/documents` without altering sibling apps):

```
    function isYogaAuthenticated() {
      return request.auth != null;
    }

    function isYogaOwner(id) {
      return isYogaAuthenticated() && request.auth.uid == id;
    }

    function isValidYogaStats(data) {
      let allowedKeys = ["displayName", "totalMinutes", "currentStreak", "totalXP", "level", "lastUpdated"];
      return data.keys().hasOnly(allowedKeys)
             && data.keys().hasAll(allowedKeys)
             && data.displayName is string
             && data.displayName.size() >= 1
             && data.displayName.size() <= 64
             && data.displayName.matches('.*\\S.*')
             && data.totalMinutes is int
             && data.totalMinutes >= 0
             && data.totalMinutes <= 500000
             && data.currentStreak is int
             && data.currentStreak >= 0
             && data.currentStreak <= 5000
             && data.totalXP is int
             && data.totalXP >= 0
             && data.totalXP <= 50000000
             && data.totalXP <= data.totalMinutes * 50 + 5000
             && data.level is int
             && data.level >= 1
             && data.level <= 1000
             && (data.level - 1) * (data.level - 1) * 100 <= data.totalXP
             && isServerTimestamp(data, "lastUpdated");
    }

    match /yoga_users/{userId} {
      allow read: if isYogaOwner(userId);
      allow create, update: if isYogaOwner(userId)
                            && isValidYogaStats(request.resource.data);
      allow delete: if isYogaOwner(userId);
    }

    match /yoga_leaderboard/{entryId} {
      allow get: if isYogaAuthenticated();
      allow list: if isYogaAuthenticated() && request.query.limit <= 50;
      allow create, update: if isYogaOwner(entryId)
                            && isValidYogaStats(request.resource.data);
      allow delete: if isYogaOwner(entryId);
    }

    match /yoga_ai_quota/{uid} {
      allow read, write: if false;
    }
```
