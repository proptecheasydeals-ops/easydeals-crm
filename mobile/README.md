# EasyDeals mobile app

Flutter app for the Easy Deals team. It uses the same Supabase project, logins and rules as the web CRM in this repository.

- **Native screens:** calling, follow-up, meetings, leads, buyers, properties, team, KPI, WhatsApp messages.
- **Web CRM screens inside the app** (`lib/web.dart`): large admin jobs such as import, zones, bulk transfer, onboarding.
- **Android part** (`android/app/src/main/kotlin`): shows whose number is calling and syncs the call log.

## Test

```
flutter analyze
flutter test                  # WhatsApp texts compared with the web CRM (test/goldens.json)
node tool/mock_server.js 8901 # fake data server, no real leads
flutter run --dart-define=SB_URL=http://10.0.2.2:8901 --dart-define=SB_KEY=test
```

`node tool/make_goldens.js` rebuilds `test/goldens.json` after a message changes in the web CRM.

## Build

```
flutter build apk --release --target-platform android-arm64,android-arm
```

Raise `version` in `pubspec.yaml` for every release. Signing reads `android/key.properties` (not in git).
The key itself is kept by the owner. An update installs over the old app only if it is signed with the same key.
