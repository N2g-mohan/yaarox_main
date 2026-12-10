# yaarox

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Push notifications

The app's in-app notification feed and authenticated foreground event stream do
not require Firebase. To enable device push, configure a Firebase project and
build with these Dart defines:

```text
FIREBASE_API_KEY
FIREBASE_APP_ID
FIREBASE_MESSAGING_SENDER_ID
FIREBASE_PROJECT_ID
FIREBASE_STORAGE_BUCKET (optional)
```

For example, pass each value with `--dart-define=NAME=value` to your Flutter
build or run command. Configure Firebase Cloud Messaging and APNs for the
platforms you ship. The backend also needs a Firebase service account configured
through `GOOGLE_APPLICATION_CREDENTIALS`; keep its JSON file outside source
control. No Firebase project values or service-account credentials are included
in this repository.
