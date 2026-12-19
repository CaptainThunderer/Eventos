# eventos_flutter

Flutter frontend (`flutter: ^3.44.4`) for **EVENTOS**, providing the Organizer and Staff workspaces (`Desk`), task/incident dialogs, and Serverpod email authentication.

## Responsibilities & Structure

- `lib/main.dart`: Application entrypoint (`MyApp` and `Desk`), 3-second polling loop, event creation/join flows, timeline/recovery/conflict views, and backend error-code snackbar mapping.
- `lib/operations.dart`: `part of 'main.dart'` containing organizer and staff operational dialogs (task configuration, prerequisite selection, delay/blocker reporting, AI/manual recovery actions, performance reporting, and client email preview/approval).
- `lib/softly.dart`: Softly theme (`Outfit` and `Reenie Beanie` fonts, color tokens, `PaperGrain`, `Brand`).
- `lib/screens/sign_in_screen.dart`: `SignInScreen` wrapping `Desk` with `serverpod_auth_idp_flutter`'s `SignInWidget`.
- `lib/client.dart`: Initializes the global `eventos_client` `Client` with `FlutterConnectivityMonitor` and `FlutterAuthSessionManager`.
- `lib/driver.dart`: `flutter_driver` entrypoint (`enableTextEntryEmulation: false`), configured in `../eventos_server/pubspec.yaml` (`serverpod.flutter_apps.eventos` on `web-server`).
- `assets/config.json`: Default local API URL (`{"apiUrl": "http://localhost:8180"}`).

All authorization, role checks, conflict validation, and scheduling commits live on `eventos_server`, never in Flutter.

## Running Independently

1. Resolve dependencies from the workspace root (`D:\Coding\Eventos`):

   ```powershell
   cd D:\Coding\Eventos
   flutter pub get --enforce-lockfile
   ```

2. Ensure `eventos_server` is running on port `8180` (for example via `serverpod runner start --no-flutter` in `eventos_server`).
3. Launch the normal interactive entrypoint (`lib/main.dart`) in Chrome:

   ```powershell
   cd D:\Coding\Eventos\eventos_flutter
   flutter run -d chrome -t lib/main.dart
   ```

   To override the API address at launch:

   ```powershell
   flutter run -d chrome -t lib/main.dart --dart-define=SERVER_URL=http://localhost:8180/
   ```

- Use `lib/main.dart` for normal development and VS Code runs; use `lib/driver.dart` only for `flutter_driver` / Serverpod `flutter_apps` web-server automation.
- Never place API keys, passwords, or webhook secrets inside `assets/`.

## Analysis & Widget Tests

```powershell
cd D:\Coding\Eventos\eventos_flutter
flutter analyze
flutter test
```

[test/widget_test.dart](test/widget_test.dart) exercises Organizer, Staff mobile, and conflict-reporting UI flows against a fake `Client`. See [../DEVELOPMENT.md](../DEVELOPMENT.md) for the full developer guide.
