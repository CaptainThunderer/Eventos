# EVENTOS · Flutter & Serverpod Engineering Guide

This project is an existing Flutter application (`eventos_flutter`) backed by a Serverpod `4.2.0` server (`eventos_server`) and shared generated client (`eventos_client`) in a Dart workspace (`pubspec.yaml`), with PostgreSQL storage and optional n8n workflows (`n8n/`).

Primary development uses **VS Code** and the **standalone Serverpod CLI (`4.2.0`)**. **Serverpod App Studio** and MCP servers (`serverpod`, `dart`) are **optional** and must not block local development, testing, or code edits when unavailable. Likewise, optional cloud AI (Gemini) and n8n integrations must never block local development or core workflows.

## Workspace Structure

- `pubspec.yaml`: Root Dart workspace (`sdk: '^3.12.2'`) linking `eventos_client`, `eventos_server`, and `eventos_flutter`.
- `eventos_server/`: Serverpod `4.2.0` backend (`lib/server.dart`, `lib/src/` domain/endpoints/models, `config/*.yaml`, `migrations/`, `test/`).
- `eventos_client/`: Generated Serverpod client protocol package (`lib/src/protocol/`).
- `eventos_flutter/`: Flutter frontend (`flutter: '^3.44.4'`), `Desk` UI in `lib/main.dart`, operations dialogs in `lib/operations.dart`, workspaces and flexible timelines in `lib/workspace.dart` and `lib/timeline.dart`, editorial print theme in `lib/print_theme.dart`, auth/policy screens in `lib/screens/`, client setup in `lib/client.dart`, and driver entrypoint in `lib/driver.dart`.
- `n8n/`: Optional policy (`eventos-recovery.json`) and operations (`eventos-operations.json`) workflow exports plus offline contract harnesses (`check.cjs`, `check-operations.cjs`).

## Development Workflow (VS Code & Standalone Serverpod CLI)

Open `D:\Coding\Eventos` in VS Code and run CLI commands from the directory specified below.

### Dependencies & Generated Code

- Resolve workspace dependencies from the repository root (`D:\Coding\Eventos`):
  ```powershell
  flutter pub get --enforce-lockfile
  ```
- Do **not** manually edit generated files under `eventos_server/lib/src/generated/`, `eventos_client/lib/src/protocol/`, or `eventos_server/test/integration/test_tools/serverpod_test_tools.dart`.
- When Serverpod endpoints or `.spy.yaml` models change, regenerate protocol and client code from `D:\Coding\Eventos\eventos_server`:
  ```powershell
  serverpod generate
  ```
- Only create and apply database migrations when `.spy.yaml` schema changes actually require them (run from `D:\Coding\Eventos\eventos_server`):
  ```powershell
  serverpod create-migration
  serverpod migrate
  ```
- Preserve `eventos_server/.serverpod/development/eventos_pgdata` and `eventos_server/config/passwords.yaml`; never reset or delete local database data without explicit user approval.

### Server Workflow (Standalone Runner & Direct Execution)

Default local ports configured in `eventos_server/config/development.yaml`:
- API server: `http://localhost:8180` (port `8180` is used because Apache may occupy `8080`)
- Insights server: `http://localhost:8081`
- Web server: `http://localhost:8082`
- Embedded PostgreSQL: `localhost:8090` (database `eventos`, user `postgres`, `dataPath: .serverpod/development/eventos_pgdata`)

Manage the standalone Serverpod runner from `D:\Coding\Eventos\eventos_server` (pass `--no-flutter` when running the Flutter client independently):

```powershell
cd D:\Coding\Eventos\eventos_server
serverpod runner start --no-flutter
serverpod runner status
serverpod runner attach
serverpod runner stop
```

*(Alternatively, `serverpod start --no-flutter` runs the interactive TUI in the foreground; `Serverpod App Studio` is an optional alternative.)*

If you need to run the compiled/source server directly without the watch/TUI/MCP runner sockets, ensure local credentials (`eventos_server/config/passwords.yaml` or `SERVERPOD_PASSWORD_*`) and PostgreSQL (`8090`) are running first:

```powershell
cd D:\Coding\Eventos\eventos_server
serverpod database start
dart run bin/main.dart --mode development
```

Check `serverpod version` against `eventos_server/pubspec.yaml` (`4.2.0`) before upgrading; never downgrade Serverpod or alter major dependency versions without approval.

### Flutter Workflow

Run the Flutter app independently from `D:\Coding\Eventos\eventos_flutter`:

```powershell
cd D:\Coding\Eventos\eventos_flutter
flutter run -d chrome -t lib/main.dart
```

- **Entrypoints:** `lib/main.dart` is the normal interactive entrypoint (`Desk`). `lib/driver.dart` enables `flutter_driver` (`enableTextEntryEmulation: false`) and is used by `eventos_server/pubspec.yaml` (`serverpod.flutter_apps.eventos` on `device: web-server`) or automated driver testing.
- **API URL:** `lib/client.dart` reads `eventos_flutter/assets/config.json` (`{"apiUrl": "http://localhost:8180"}`) or `--dart-define=SERVER_URL=http://localhost:8180/`.

## Validation Checklist

Run the applicable checks after changes (from the package directory shown):

- `D:\Coding\Eventos\eventos_server`:
  - `dart analyze --fatal-infos`
  - `dart format --output=none --set-exit-if-changed .` (or `dart format .` when formatting edited server files)
  - `dart test -x integration` (fast unit tests without starting a DB/server; run `dart test` when integration database coverage is required)
- `D:\Coding\Eventos\eventos_flutter`:
  - `flutter analyze`
  - `flutter test`
- `D:\Coding\Eventos\n8n`:
  - `node check.cjs`
  - `node check-operations.cjs`

## Security, Secrets & Integrations

- Built-in Serverpod authentication (`JwtConfigFromPasswords`, `ServerpodCloudEmailIdpConfig`) is configured in `eventos_server/lib/server.dart`.
- **Never commit secrets or local runtime data:** keep `eventos_server/config/passwords.yaml`, `.env*`, API keys, tokens, and `.serverpod/` out of version control, and never place secrets in `eventos_flutter/assets/` or client code.
- **Optional server-side integrations:**
  - Gemini (`gemini-3.1-flash-lite` in `eventos_server/lib/src/adviser.dart`) reads `session.passwords['geminiApiKey']` (`passwords.yaml` or `SERVERPOD_PASSWORD_geminiApiKey`). Model output is strictly advisory and must pass deterministic schema, authorization, and scheduling checks.
  - n8n webhooks (`EVENTOS_N8N_URL`, `EVENTOS_OPERATIONS_URL`, `EVENTOS_N8N_KEY`) are optional; the core app must continue working when Gemini and n8n are unconfigured or unreachable.

## EVENTOS Domain & Backend Policy Rules

- **Walkthroughs:** See `DEMO.md` (policy-controlled recovery) and `OPERATIONS.md` (organizer & staff dashboards and jury demonstration).
- **Locked Aggregate & Models:** `RecoveryEvent` (`eventos_server/lib/src/recovery_event.spy.yaml`) stores owner identity (`owner`), schedule/task/incident/communication/performance/timeline state (`data`), and earliest active deadline (`expires`). Supporting `.spy.yaml` models cover `Organization`, `Handle`, `Attempt`, and `IncidentCooldown`.
- **Core Modules:**
  - `eventos_server/lib/src/recovery.dart` (with `part`s `conflict_policy.dart`, `operations.dart`, `performance.dart`): single-room 15-minute slot planner, 2–5 participants, max 3 proposal versions, protection windows, task prerequisites, and metrics.
  - `eventos_server/lib/src/timeline.dart`, `incidents.dart`, `membership.dart`, and `limits.dart`: flexible timelines, correlated incident priority & cooldowns, organization/event membership checks, and rate limits.
  - `eventos_server/lib/src/recovery_endpoint.dart`: `LockMode.forUpdate` PostgreSQL transactions, `RecoveryEndpoint` (`requireLogin => true`), and `AcknowledgmentEndpoint` (24-character per-assignment capability token).
  - `eventos_server/lib/src/auth/email_idp_endpoint.dart` & `policy.dart`: `AccountEndpoint` for username/password login, registration, and linking existing email-code accounts without granting default event roles.
  - `eventos_server/lib/src/workflow.dart` & `lifecycle.dart`: outbound n8n dispatch and retry correlation.
  - `n8n/eventos-operations.json` (operations workflow) and `n8n/eventos-recovery.json` (policy workflow); see `n8n/README.md`.
- **Non-negotiable backend invariants (never weaken or move to Flutter):**
  - Keep actor, ownership, role (`Participant`, `Judge`, `Speaker`, `Coordinator` scoped to event assignments), revision, deadline, and assignment validation inside the event PostgreSQL transaction.
  - Acknowledgment never approves a conflict or publishes a schedule.
  - Only the organizer—or an explicitly delegated signed-in `Judge`/`Speaker`—can authorize a hard time window.
  - External capability tokens (`AcknowledgmentEndpoint`) are scoped to one assignment and always submit observations for organizer review (never delegated authority).
  - Preserve the live disruption until commit, and never infer consent from delivery, silence, or timeout.
