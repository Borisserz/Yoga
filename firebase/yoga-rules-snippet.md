# Yoga Firestore rules snippet

See `firebase/RULES_CONSOLE_ADD.md` and `firebase/firestore.rules` (lines 889–938) for the current hardened Yoga rules (`isValidYogaStats`, `isServerTimestamp`, bounded `list` query limit `<= 50`, and client-denied `yoga_ai_quota`).

Deployed with: `firebase deploy --only firestore:rules,firestore:indexes --project serzhanovich-ecosystem-ce700`
