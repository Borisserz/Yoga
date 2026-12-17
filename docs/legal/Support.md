# Yoga: Support

Last updated: 17 December 2026

Yoga is an iOS app for guided yoga practice, on-device pose feedback, mindfulness, and progress tracking. This page explains how to get help with its main features.

## Contact us

Email supportworkouttracker@gmail.com.

Please include your device model, iOS version, Yoga app version, and a short description of the problem. If possible, include the steps that caused it and a screenshot that does not contain sensitive information.

## Frequently asked questions

### Why does Yoga ask for camera access?

Yoga uses the front camera during AI-guided practice to detect body and hand positions and provide pose feedback. Apple's Vision framework processes camera frames on your device. Yoga does not save or upload the camera video.

You can change camera permission in iOS Settings. Pose analysis will not work without camera access, but other parts of the App remain available.

### Why does Yoga ask for Apple Health access?

With your permission, Yoga saves your completed mindful sessions, yoga workouts, and related active energy to Apple Health. Yoga only writes this data and does not read your existing Health records. You control each permission through Apple Health.

You can review Yoga's access in the Health app or iOS Settings. Denying Health access does not prevent you from using Yoga's core practice features.

### Where are my journal and progress stored?

Journal entries, your profile photo or preset avatar, mood, session history, achievements, course progress, and most practice progress are stored locally on your device. Profile photos are never uploaded by Yoga. If you explicitly opt into optional Cloud AI features, only anonymized practice preferences or short mood and journal excerpts are sent to OpenRouter (routing to AI models such as DeepSeek or Google Gemini) via Firebase Cloud Functions (`yogaAiProxy`). An anonymous Firebase token and device-local Keychain identifier (`X-Device-Install-ID`) are checked only at the proxy for daily rate limiting and never sent to the AI provider. You can switch back to Offline Only anytime in Profile Settings.

Your display name, practice minutes, streak, XP, and level are sent to Firebase for the community leaderboard. Your display name and leaderboard statistics may be visible to other Yoga users.

### Do I need to create an account?

No email address or password is required. Yoga uses Firebase Anonymous Authentication in the background to support Firebase features such as the leaderboard.

### Is Yoga free?

Yes. Yoga does not offer in-app purchases or subscriptions.

### How do I delete Yoga data?

Open Profile, then choose "Delete my Yoga data." Yoga requests deletion of its Yoga-specific cloud statistics and leaderboard entry, then clears local progress, journal entries, profile data, sessions, course completion, achievements, and pending Yoga reminders.

The action deletes Yoga-specific cloud records and Yoga's anonymous Firebase Authentication record, without affecting data belonging to other apps in the same Firebase project. After deletion, Yoga signs out cleanly until you complete onboarding or use cloud features again. Note that the local rate-limiting identifier stays in iOS Keychain until you uninstall the App.

If cloud deletion fails, Yoga keeps the current session and local data so you can retry. For help with a data request, email supportworkouttracker@gmail.com.

### How do I remove Yoga data from Apple Health?

Open the Health app to review or delete records written by Yoga. You can also change Yoga's Health permissions in the Health app or iOS Settings. Resetting Yoga does not delete information already stored in Apple Health.

### Pose detection is not working. What should I try?

Check that camera permission is enabled, place the device where your full body is visible, use even lighting, and keep the camera stable. If the problem continues, restart the App and include your device and iOS version in a support email.

### Notifications are not appearing. What should I try?

Check Yoga's notification permission in iOS Settings and review reminder settings in the App. Focus modes and system notification summaries can delay or hide reminders.

### How do I report a bug or request a feature?

Email supportworkouttracker@gmail.com with a short description. For a bug, include the steps to reproduce it and any error message you saw.

### Is Yoga medical advice?

No. Yoga is a general wellness and fitness app. Consult a healthcare professional before starting new physical activity or if you experience pain or discomfort.

## Privacy

Yoga's Privacy Policy explains camera processing, HealthKit, local storage, Firebase, analytics, diagnostics, and data reset behavior.

## Publication target

Publish this page as `Support - Yoga.html` at:

https://borisserz.github.io/workouttracker-privacy/Support%20-%20Yoga.html
