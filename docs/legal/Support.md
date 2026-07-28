# Yoga: Support

Last updated: 28 July 2026

Yoga is an iOS app for guided yoga practice, on-device pose feedback, mindfulness, and progress tracking. This page explains how to get help with its main features.

## Contact us

Email supportworkouttracker@gmail.com.

Please include your device model, iOS version, Yoga app version, and a short description of the problem. If possible, include the steps that caused it and a screenshot that does not contain sensitive information.

## Frequently asked questions

### Why does Yoga ask for camera access?

Yoga uses the front camera during AI-guided practice to detect body and hand positions and provide pose feedback. Apple's Vision framework processes camera frames on your device. Yoga does not save or upload the camera video.

You can change camera permission in iOS Settings. Pose analysis will not work without camera access, but other parts of the App remain available.

### Why does Yoga ask for Apple Health access?

With your permission, Yoga can read mindful sessions and yoga workouts and save completed mindful sessions, yoga workouts, and related active energy to Apple Health. You control each permission through Apple Health.

You can review Yoga's access in the Health app or iOS Settings. Denying Health access does not prevent you from using Yoga's core practice features.

### Where are my journal and progress stored?

Journal entries, your profile photo or preset avatar, mood, session history, achievements, course progress, and most practice progress are stored locally on your device. Yoga does not upload journal text or profile photos to Firebase.

Your display name, practice minutes, streak, XP, and level are sent to Firebase for the community leaderboard. Your display name and leaderboard statistics may be visible to other Yoga users.

### Do I need to create an account?

No email address or password is required. Yoga uses Firebase Anonymous Authentication in the background to support Firebase features such as the leaderboard.

### Is Yoga free?

Yes. Yoga does not offer in-app purchases or subscriptions.

### How do I delete Yoga data?

Open Profile, then choose "Delete my Yoga data." Yoga requests deletion of its Yoga-specific cloud statistics and leaderboard entry, then clears local progress, journal entries, profile data, sessions, course completion, achievements, and pending Yoga reminders.

The action does not delete the shared Firebase Authentication record or data belonging to other apps in the same Firebase project. Yoga creates a fresh anonymous session after deletion.

If cloud deletion fails, Yoga keeps the current session and local data so you can retry. For help with a data request, email supportworkouttracker@gmail.com.

### How do I remove Yoga data from Apple Health?

Open the Health app to review or delete records written by Yoga. You can also change Yoga's Health permissions in the Health app or iOS Settings. Resetting Yoga does not delete information already stored in Apple Health.

### Pose detection is not working. What should I try?

Check that camera permission is enabled, place the device where your full body is visible, use even lighting, and keep the camera stable. If the problem continues, restart the App and include your device and iOS version in a support email.

### Notifications are not appearing. What should I try?

Check Yoga's notification permission in iOS Settings and review reminder settings in the App. Focus modes and system notification summaries can delay or hide reminders.

### How do I report a bug or request a feature?

Email supportworkouttracker@gmail.com with a short description. For a bug, include the steps to reproduce it and any error message you saw.

## Privacy

Yoga's Privacy Policy explains camera processing, HealthKit, local storage, Firebase, analytics, diagnostics, and data reset behavior.

## Publication target

Publish this page as `Support - Yoga.html` at:

https://borisserz.github.io/workouttracker-privacy/Support%20-%20Yoga.html
