# eventos_flutter

Flutter frontend (`flutter: ^3.44.4`) for **EVENTOS**, providing the Organizer and Staff workspaces (`Desk`), task/incident dialogs, and Serverpod email authentication.

## Responsibilities & Structure

- `lib/main.dart`: Application entrypoint (`MyApp` and `Desk`), 3-second polling loop, event creation/join flows, timeline/recovery/conflict views, and backend error-code snackbar mapping.
- `lib/operations.dart`, `lib/workspace.dart`, `lib/timeline.dart`: `part of 'main.dart'` files containing organizer and staff operational dialogs, private organization & event history workspaces, custom rosters, flexible activity timelines, incident intelligence, and client email preview/approval.
- `lib/print_theme.dart`: Editorial print theme (`Anton`, `Outfit`, and `Reenie Beanie` fonts and color tokens).
- `lib/screens/sign_in_screen.dart` & `lib/screens/policy.dart`: `SignInScreen` wrapping `Desk` with username/password login, registration, existing email-code account linking, and client-side input validation.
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

Test suites under `test/` (`widget_test.dart`, `access_test.dart`, `session_test.dart`) exercise Organizer, Staff, responsive viewport sizes, access/session flows, and conflict-reporting UI flows. See [../DEVELOPMENT.md](../DEVELOPMENT.md) for the full developer guide.
