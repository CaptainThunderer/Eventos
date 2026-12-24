# EVENTOS Developer Handbook (Windows)

This guide covers setting up, running, testing, and troubleshooting **EVENTOS** on Windows using **Visual Studio Code** and the **standalone Serverpod CLI (`4.2.0`)**.

---

## A. Introduction

EVENTOS is an event scheduling, operational coordination, and policy-controlled recovery application built as a three-package Dart workspace:

- **`eventos_server/`**: Serverpod `4.2.0` backend (`lib/server.dart`), PostgreSQL `recovery_event` aggregate and supporting tables (`Organization`, `Handle`, `Attempt`, `IncidentCooldown`), deterministic recovery planner, flexible timeline & conflict policy, task lifecycle, authentication (`AccountEndpoint` + `ServerpodCloudEmailIdpConfig`), and optional Gemini / n8n integrations.
- **`eventos_client/`**: Shared Serverpod client protocol package generated from server endpoints and `.spy.yaml` models.
- **`eventos_flutter/`**: Flutter frontend (`Desk` UI in `lib/main.dart`, operational dialogs in `lib/operations.dart`, workspaces and flexible timelines in `lib/workspace.dart` and `lib/timeline.dart`, print theme in `lib/print_theme.dart`, Serverpod auth & policy screens in `lib/screens/`).
- **`n8n/`**: Optional workflow exports (`eventos-recovery.json`, `eventos-operations.json`) and Node.js offline contract harnesses.

**Primary workflow:** VS Code + standalone Serverpod CLI (`4.2.0`) + independent Flutter CLI (`flutter run`). **Serverpod App Studio** is optional and is **not** required to develop, run, or test EVENTOS.

---

## B. Prerequisites

Verify these tools on Windows 11 before starting:

| Tool | Required / Constraint | Check Command |
| --- | --- | --- |
| **Git** | Recommended (`git` + Git Credential Manager) | `git --version` |
| **Flutter SDK** | `^3.44.4` ([eventos_flutter/pubspec.yaml](eventos_flutter/pubspec.yaml)) | `flutter --version` |
| **Dart SDK** | `^3.12.2` ([pubspec.yaml](pubspec.yaml), bundled with Flutter) | `dart --version` |
| **Serverpod CLI** | `4.2.0` (must match `serverpod: 4.2.0` in [eventos_server/pubspec.yaml](eventos_server/pubspec.yaml)) | `serverpod version` |
| **Visual Studio Code** | Primary IDE (Dart & Flutter extensions recommended) | `code --version` |
| **Google Chrome** | Required when running the Flutter web target (`-d chrome`) | — |
| **Node.js** | Required only for `n8n/` offline contract checks | `node --version` |

Neither **Serverpod App Studio** nor `serverpod`/`dart` MCP servers are required.

---

## C. Repository Setup

1. Open `D:\Coding\Eventos` in VS Code (`File → Open Folder...` or `code D:\Coding\Eventos`).
2. Verify SDK alignment in a PowerShell terminal:

   ```powershell
   git --version
   flutter --version
   dart --version
   serverpod version
   ```

3. Resolve dependencies **from the workspace root** (`D:\Coding\Eventos`), because root [pubspec.yaml](pubspec.yaml) manages workspace resolution across `eventos_client`, `eventos_server`, and `eventos_flutter`:

   ```powershell
   cd D:\Coding\Eventos
   flutter pub get --enforce-lockfile
   ```

   **Why `--enforce-lockfile`:** It resolves dependencies against the committed `pubspec.lock` without silently upgrading or downgrading package versions across teammates' environments.

---

## D. Local Serverpod Credentials

Serverpod reads database and authentication secrets from `eventos_server/config/passwords.yaml` (or `SERVERPOD_PASSWORD_<key>` environment variables).

- **Git protection:** `eventos_server/config/passwords.yaml` is excluded by both root [.gitignore](.gitignore) (`**/passwords*.yaml`) and [eventos_server/.gitignore](eventos_server/.gitignore) (`config/passwords.yaml`). **Never commit, paste into chat/docs, or share this file.**
- **Sections:**
  - `development:` used by local dev runs (`--mode development`, default).
  - `test:` used by `eventos_server/test/integration/` tests (`config/test.yaml`).
- **Required keys** (verified from [eventos_server/lib/server.dart](eventos_server/lib/server.dart) and `development.yaml`):
  - `database` — embedded PostgreSQL password for user `postgres`.
  - `serviceSecret` — secret for Serverpod's Insights server (`8081`).
  - `emailSecretHashPepper` — pepper for `ServerpodCloudEmailIdpConfig`.
  - `jwtHmacSha512PrivateKey` — signing key for `JwtConfigFromPasswords`.
  - `jwtRefreshTokenHashPepper` — pepper for JWT refresh token hashing.
- **Optional Gemini key:** Add `geminiApiKey` under `development:` in `eventos_server/config/passwords.yaml` (or set `SERVERPOD_PASSWORD_geminiApiKey`) if enabling server-side Gemini Flash-Lite advice. Never place `geminiApiKey` in `eventos_flutter/assets/` or client code.

Example structure (replace placeholders with locally generated random values; never commit):

```yaml
development:
  database: '<local-random-value>'
  serviceSecret: '<local-random-value>'
  emailSecretHashPepper: '<local-random-value>'
  jwtHmacSha512PrivateKey: '<local-random-value>'
  jwtRefreshTokenHashPepper: '<local-random-value>'
  # geminiApiKey: '<optional-server-side-key>'

test:
  database: '<local-random-value>'
  serviceSecret: '<local-random-value>'
  emailSecretHashPepper: '<local-random-value>'
  jwtHmacSha512PrivateKey: '<local-random-value>'
  jwtRefreshTokenHashPepper: '<local-random-value>'
```

---

## E. Database

- **Configuration** ([eventos_server/config/development.yaml](eventos_server/config/development.yaml)):
  - Embedded PostgreSQL on `localhost:8090`
  - Database name: `eventos`, user: `postgres`
  - Data directory: `eventos_server/.serverpod/development/eventos_pgdata` (`dataPath: .serverpod/development/eventos_pgdata`, gitignored)
  - Test environment ([eventos_server/config/test.yaml](eventos_server/config/test.yaml)) uses a separate embedded cluster (`eventos_test`, port `0`, `.serverpod/test/pgdata`).
- **Startup & shutdown:** Starting the Serverpod runner initializes `.serverpod/development/eventos_pgdata` if needed, starts embedded PostgreSQL on `8090`, and applies migrations. Stopping the runner shuts it down cleanly. To start only the embedded database manually:

  ```powershell
  cd D:\Coding\Eventos\eventos_server
  serverpod database start
  ```

- **Data preservation:** Never delete `.serverpod/development/eventos_pgdata` or run destructive SQL resets as a routine troubleshooting step. Existing `RecoveryEvent` rows use a single locked table (`recovery_event`) storing owner, JSON state, and expiry (`recovery_expiry` index).
- **When migrations are needed:** Only create/apply migrations when `.spy.yaml` table definitions change. Feature changes inside `RecoveryEvent.data` JSON do **not** require a schema migration or database reset.

---

## F. Starting the Backend

### Option 1: Standalone Serverpod Runner (Recommended)

Run from `D:\Coding\Eventos\eventos_server`. Pass `--no-flutter` so the backend does not auto-launch the companion `web-server` Flutter target (`lib/driver.dart` in [eventos_server/pubspec.yaml](eventos_server/pubspec.yaml)), allowing you to run Flutter independently:

```powershell
cd D:\Coding\Eventos\eventos_server
serverpod runner start --no-flutter
```

Lifecycle management commands:

| Command | Purpose |
| --- | --- |
| `serverpod runner start --no-flutter` | Starts embedded PostgreSQL, compiles/starts Serverpod in background, and returns to shell |
| `serverpod runner status` | Prints whether the runner is active, its PID, and service URLs |
| `serverpod runner attach` | Attaches the interactive TUI/log view to the running background stack |
| `serverpod runner stop` | Stops the background Serverpod runner and embedded services cleanly |

*(If you prefer a foreground TUI directly in one terminal, run `serverpod start --no-flutter` from `D:\Coding\Eventos\eventos_server`.)*

- **Reading logs:** View live logs via `serverpod runner attach`, or inspect `eventos_server/.dart_tool/serverpod/runner.log` directly in VS Code / PowerShell:

  ```powershell
  Get-Content D:\Coding\Eventos\eventos_server\.dart_tool\serverpod\runner.log -Tail 50
  ```

- **Clean shutdown:** Always stop with `serverpod runner stop` (or `Q` inside `serverpod runner attach` / `serverpod start`) rather than force-killing processes.

### Option 2: Direct Server Execution (Without Watch/TUI/MCP Runner)

If you want to run the Serverpod process directly without the runner's watch loop or `tui.sock`/`mcp.sock` IPC sockets, start embedded PostgreSQL first and verify `eventos_server/config/passwords.yaml` (or `SERVERPOD_PASSWORD_*`) is present:

```powershell
cd D:\Coding\Eventos\eventos_server
serverpod database start
dart run bin/main.dart --mode development
```

*(Note: `serverpod database start` requires the `database` password for `development` in `config/passwords.yaml` and leaves PostgreSQL running on port `8090`.)*

---

## G. Starting Flutter

With the backend running on port `8180`, launch the Flutter frontend from `D:\Coding\Eventos\eventos_flutter`:

```powershell
cd D:\Coding\Eventos\eventos_flutter
flutter run -d chrome -t lib/main.dart
```

- **Entrypoints:**
  - `lib/main.dart`: Normal interactive application entrypoint (`Desk` wrapped in `SignInScreen`). Use this for VS Code and Chrome development.
  - `lib/driver.dart`: Automated test entrypoint enabling `flutter_driver` (`enableTextEntryEmulation: false`), referenced by `eventos_server/pubspec.yaml` (`flutter_apps.eventos` on `device: web-server`).
- **API URL configuration:** [eventos_flutter/lib/client.dart](eventos_flutter/lib/client.dart) calls `getServerUrl()`, which reads [eventos_flutter/assets/config.json](eventos_flutter/assets/config.json) (`{"apiUrl": "http://localhost:8180"}`). To target another server URL at launch:

  ```powershell
  flutter run -d chrome -t lib/main.dart --dart-define=SERVER_URL=http://localhost:8180/
  ```

- **Verify connectivity:** On launch, `SignInScreen` connects to `http://localhost:8180`. In development mode, `ServerpodCloudEmailIdpConfig` logs email verification codes to the server console/runner log so you can sign in locally without an external email server.
- **Clean stop:** Press `q` in the `flutter run` terminal.

---

## H. Service Ports & Conflict Checks

Verified in [eventos_server/config/development.yaml](eventos_server/config/development.yaml):

| Service | Port | Notes |
| --- | ---: | --- |
| Serverpod API | `8180` | Uses `8180` so Apache/services on `8080` do not collide |
| Serverpod Insights | `8081` | Diagnostics/insights endpoint (requires `serviceSecret`) |
| Serverpod Web | `8082` | Serves static assets and built Flutter web app if `web/app` exists |
| Embedded PostgreSQL | `8090` | Local `eventos` database |

Check whether any of these ports are occupied in PowerShell:

```powershell
foreach ($p in 8180, 8081, 8082, 8090) {
  $c = Get-NetTCPConnection -LocalPort $p -State Listen -ErrorAction SilentlyContinue
  if ($c) {
    $proc = Get-Process -Id $c[0].OwningProcess -ErrorAction SilentlyContinue
    Write-Output "Port ${p}: IN USE by $($proc.ProcessName) (PID $($c[0].OwningProcess))"
  } else {
    Write-Output "Port ${p}: FREE"
  }
}
```

---

## I. Code Generation

Serverpod generates protocol models, endpoint dispatchers, client stubs, and test helpers into:
- `eventos_server/lib/src/generated/`
- `eventos_client/lib/src/protocol/`
- `eventos_server/test/integration/test_tools/serverpod_test_tools.dart`

**Never edit generated files manually.** Whenever you modify an endpoint signature (e.g., `eventos_server/lib/src/recovery_endpoint.dart`) or a `.spy.yaml` model (`eventos_server/lib/src/recovery_event.spy.yaml`), regenerate both server and `eventos_client` code from `D:\Coding\Eventos\eventos_server`:

```powershell
cd D:\Coding\Eventos\eventos_server
serverpod generate
```

Because `eventos_flutter` depends on `eventos_client` via workspace path (`../eventos_client`), updated client methods become available to Flutter immediately after `serverpod generate`.

---

## J. Database Migrations

1. **Identify schema changes:** Migrations are needed when `.spy.yaml` files with a `table:` declaration change columns or indexes.
2. **Create a migration** (from `D:\Coding\Eventos\eventos_server`):

   ```powershell
   cd D:\Coding\Eventos\eventos_server
   serverpod create-migration
   ```

3. **Apply migrations** to the development database:

   ```powershell
   cd D:\Coding\Eventos\eventos_server
   serverpod migrate
   ```

4. **Preserve migration history:** Commit new directories under `eventos_server/migrations/` and the updated `migration_registry.txt` alongside your `.spy.yaml` changes. Do not delete old migrations or reset `.serverpod/development/eventos_pgdata` as a substitute for migrations.

---

## K. Validation & Testing

Run checks from the exact package directory shown below:

### Server (`D:\Coding\Eventos\eventos_server`)

```powershell
cd D:\Coding\Eventos\eventos_server
dart analyze --fatal-infos
dart format --output=none --set-exit-if-changed .
dart test -x integration
```

- `dart analyze --fatal-infos` and `dart format --output=none --set-exit-if-changed .` match [.github/workflows/analyze.yml](.github/workflows/analyze.yml), [.github/workflows/format.yml](.github/workflows/format.yml), and [.github/workflows/verify.yml](.github/workflows/verify.yml). *(Use `dart format .` on files you edit before re-checking.)*
- `dart test -x integration` runs fast unit tests (`recovery_test.dart`, `operations_test.dart`, `timeline_test.dart`, `webhook_transport_test.dart`, `integrations_test.dart`, `gemini_test.dart`) without starting PostgreSQL or Serverpod.
- `dart test` (without `-x integration`) includes `test/integration/` (`recovery_test.dart`, `account_test.dart`, `membership_test.dart`, `timeline_test.dart`) with embedded test PostgreSQL using `config/test.yaml` and `passwords.yaml` `test:` credentials.

### Flutter (`D:\Coding\Eventos\eventos_flutter`)

```powershell
cd D:\Coding\Eventos\eventos_flutter
flutter analyze
flutter test
```

- `flutter test` runs widget tests in [eventos_flutter/test/widget_test.dart](eventos_flutter/test/widget_test.dart), [eventos_flutter/test/access_test.dart](eventos_flutter/test/access_test.dart), and [eventos_flutter/test/session_test.dart](eventos_flutter/test/session_test.dart).

### n8n Offline Contract Checks (`D:\Coding\Eventos\n8n`)

```powershell
cd D:\Coding\Eventos\n8n
node check.cjs
node check-operations.cjs
```

- Evaluates the exported Switch and Code nodes in `eventos-recovery.json` and `eventos-operations.json` locally in Node.js without needing a live n8n instance.
- `node check.cjs --integration` additionally spawns a loopback HTTP server and runs `eventos_server/test/integration/recovery_test.dart` against simulated workflow and 503-fallback responses.

---

## L. Optional Integrations & Backend Authority

- **Gemini Flash-Lite (`gemini-3.1-flash-lite`):** Configured in [eventos_server/lib/src/adviser.dart](eventos_server/lib/src/adviser.dart) and invoked only when `geminiApiKey` is set in `session.passwords` (`passwords.yaml` or `SERVERPOD_PASSWORD_geminiApiKey`). Serverpod validates strict JSON schemas and deterministic slot/resource bounds (`validateAdvice`, `validateReview`). AI output is strictly advisory and can never authorize constraints or commit schedules.
- **n8n Workflows:** Configured via server environment variables `EVENTOS_N8N_URL`, `EVENTOS_OPERATIONS_URL`, and `EVENTOS_N8N_KEY`.
  - Policy workflow (`n8n/eventos-recovery.json`) receives event signals and can relay scoped participant observations/acknowledgments to `/acknowledgment/respond`.
  - Operations workflow (`n8n/eventos-operations.json`) handles task/incident/report lifecycle notifications and optional approved client email delivery via Resend.
  - **Fallback & Authority:** If n8n is unconfigured, unreachable, times out (`2s` policy / `10s` email), or returns mismatched `eventId`/`version`/`operationId`, Serverpod falls back to its local `Built-in` solver or marks delivery status cleanly. All ownership, role, revision, deadline, and transaction rules remain enforced inside Serverpod PostgreSQL transactions (`RecoveryEndpoint`).

---

## M. Troubleshooting

- **Missing Serverpod password (`Missing password for "database"`):** Ensure `eventos_server/config/passwords.yaml` exists with `development:` keys (`database`, `serviceSecret`, `emailSecretHashPepper`, `jwtHmacSha512PrivateKey`, `jwtRefreshTokenHashPepper`).
- **Serverpod runner fails to start:** Run `serverpod runner status`, inspect `eventos_server/.dart_tool/serverpod/runner.log`, verify `serverpod version` is `4.2.0`, and check for lingering processes or occupied ports.
- **Database startup failure:** Confirm port `8090` is free and that `database` in `passwords.yaml` matches the password used when `.serverpod/development/eventos_pgdata` was initialized. Do not delete `eventos_pgdata` unless intentionally resetting local dev state.
- **Port conflicts (`8180`, `8081`, `8082`, `8090`):** Run the PowerShell `Get-NetTCPConnection` check in Section H and stop the conflicting runner (`serverpod runner stop`) or service.
- **Flutter cannot reach API:** Confirm the server is listening on `8180`, check [eventos_flutter/assets/config.json](eventos_flutter/assets/config.json), and ensure no stale `--dart-define=SERVER_URL` points to the wrong port.
- **Chrome launch issues:** Verify Chrome is installed and visible to `flutter devices`. You can also test `-d web-server` or `-d windows` if Chrome is unavailable.
- **Dependency lockfile mismatch:** Always run `flutter pub get --enforce-lockfile` from `D:\Coding\Eventos` (workspace root). If a teammate legitimately updated `pubspec.lock`, pull `upstream/main` first before running `pub get`.
- **Dart analyzer warnings/errors:** Run `dart analyze --fatal-infos` in `eventos_server` and `flutter analyze` in `eventos_flutter`; fix lints/info diagnostics (especially before pushing, since CI uses `--fatal-infos` on `eventos_server`).
- **Generated code out of sync:** Run `serverpod generate` in `D:\Coding\Eventos\eventos_server` after any `.spy.yaml` or endpoint change.
- **Optional Gemini/n8n unavailable:** Expect `unavailable` in the UI for AI advice or `Built-in` fallback recovery when n8n is offline; core scheduling, review, and commit continue working normally.

---

## N. Recommended Daily Development Workflow

1. Open `D:\Coding\Eventos` in VS Code.
2. Check Git state (`git status --short`, `git branch --show-current`) on your feature branch.
3. Start the backend (`cd D:\Coding\Eventos\eventos_server` → `serverpod runner start --no-flutter`).
4. Start Flutter (`cd D:\Coding\Eventos\eventos_flutter` → `flutter run -d chrome -t lib/main.dart`).
5. Make focused changes (preserving backend transaction and policy boundaries).
6. Run targeted unit/widget tests (`dart test -x integration`, `flutter test`).
7. Run complete validation (`dart analyze --fatal-infos`, `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `node check.cjs`, `node check-operations.cjs`).
8. Review `git diff` and `git status --short` (ensuring no secrets or `.serverpod/` files are staged).
9. Stop Flutter (`q`) and stop the Serverpod runner (`serverpod runner stop`).

*(Optional alternative: [Serverpod App Studio](https://docs.serverpod.dev) can open `D:\Coding\Eventos` to view logs and preview if preferred, though it is not required.)*
