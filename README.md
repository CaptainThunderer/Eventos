# EVENTOS

EVENTOS is a Flutter and Serverpod application for single-room event scheduling, operational task coordination, incident reporting, policy-controlled schedule recovery, and participant communication.

When a room closure, presenter conflict, or task delay disrupts a live schedule, organizers often lose track of downstream dependencies, verbal confirmations, and conflicting change requests. EVENTOS keeps the official schedule, task readiness, conflict reviews, recovery proposals, and audit history inside a single transactional backend record—so disruptions are resolved transparently without silently overwriting confirmed plans.

## Core Capabilities

### Implemented Core Features

- **Event setup & single-room scheduling:** Create events with 2–5 participants/bookings in 15-minute slots (`RecoveryEndpoint`, `Recovery`).
- **Private invitations & role-scoped workspaces:** Invite participants via per-assignment invite codes and provide separate Organizer and Staff views (`Desk` in `eventos_flutter/lib/main.dart`).
- **Tasks, prerequisites & protections:** Define activity titles, durations (1–15 minutes), priorities, staff assignments (with workload suggestions), strictly ordered task dependencies, locked slots, and earliest/latest start windows (`Operations`).
- **Incident & delay reporting:** Assigned staff can start/complete ready tasks or report delays and blockers, pausing affected work for organizer review without mutating the official schedule.
- **Policy-controlled recovery planning:** Bounded deterministic solver (`optimize`) fixes unaffected bookings, respects protected slots/windows and prerequisites, preserves existing acknowledgments with a high change penalty, and allows up to three proposal versions before requiring manual intervention.
- **Conflict review & delegation:** Participants and staff submit structured conflict intervals (`ConflictPolicy`). Only the organizer—or an explicitly delegated signed-in `Judge` or `Speaker`—can authorize a hard unavailability constraint; `Coordinator` accounts can escalate reviews.
- **Controlled circulation, acknowledgment & commit:** Organizers set response cutoffs, circulate proposals, track explicit acknowledgments or delivery failures, and issue final commits (or reasoned overrides when eligible).
- **Operational snapshot & audit trail:** Deterministic performance metrics (`Performance.summarize`) and full decision history stored on `RecoveryEvent`.

### Optional Integrations

- **Gemini Flash-Lite (`gemini-3.1-flash-lite`):** Optional server-side advisory interpretation for incident analysis (`advise`) and snapshot prioritization (`prioritize`). Output is validated against strict JSON schemas and server-enforced constraints; it never grants permissions or modifies schedules directly.
- **n8n Workflow Automation:** Optional outbound webhooks for recovery policy decisions (`n8n/eventos-recovery.json`), operational lifecycle events and Resend client emails (`n8n/eventos-operations.json`), and capability-token callbacks (`AcknowledgmentEndpoint`). The core application works without Gemini or n8n configured.

## Architecture

```mermaid
flowchart LR
  UI["Flutter Client (eventos_flutter)"] -->|"Typed RPC (port 8180)"| API["Serverpod Backend (eventos_server)"]
  Client["Generated Protocol (eventos_client)"] -.-> UI
  API -->|"Locked Row Transactions (port 8090)"| DB[("PostgreSQL (RecoveryEvent)")]
  API -->|"Optional Advisory JSON"| AI["Gemini Flash-Lite API"]
  API -->|"Optional Webhooks (X-Eventos-Key)"| N8N["n8n Workflows"]
  N8N -->|"Capability Token Callback"| API
```

- **Frontend (`eventos_flutter`):** Cross-platform Flutter UI (`Desk` and operations dialogs in `lib/main.dart` and `lib/operations.dart`) authenticated via Serverpod's email/JWT widgets (`lib/screens/sign_in_screen.dart`), polling server state every three seconds.
- **Backend (`eventos_server`):** Serverpod `4.2.0` server (`lib/server.dart`) exposing authenticated `RecoveryEndpoint` (`requireLogin => true`), capability-token `AcknowledgmentEndpoint`, and built-in auth (`JwtConfigFromPasswords`, `ServerpodCloudEmailIdpConfig`), plus a 10-second `startExpirySweep` background timer.
- **Generated Client (`eventos_client`):** Shared protocol models and endpoint client generated from server definitions.
- **Persistence:** PostgreSQL `recovery_event` table (`LockMode.forUpdate` transactions) storing owner identity, JSON schedule/task/incident/audit state, and the earliest active expiry timestamp.

## Technology Stack

| Layer | Technology / Constraint |
| --- | --- |
| **Language & Workspace** | Dart SDK `^3.12.2` (root workspace in `pubspec.yaml`) |
| **Frontend** | Flutter `^3.44.4`, `serverpod_flutter: 4.2.0`, `serverpod_auth_idp_flutter: 4.2.0`, `google_fonts: ^8.1.0` |
| **Backend** | Serverpod `4.2.0`, `serverpod_auth_idp_server: 4.2.0`, `serverpod_cloud_storage: 4.2.0` |
| **Database** | PostgreSQL (embedded Serverpod development config in `eventos_server/config/development.yaml`) |
| **Optional Automation** | n8n workflow exports (`n8n/`), Node.js (for offline contract checks) |
| **Optional AI** | Google Gemini (`gemini-3.1-flash-lite`) via server-side REST call |
| **Dev Tooling** | Git, Visual Studio Code, standalone Serverpod CLI `4.2.0` |

## Repository Structure

```text
Eventos/
├── .github/           # GitHub Actions workflows (server analyze, format, Cloud deploy)
├── AGENTS.md          # Engineering rules, workflow, and backend policy invariants
├── DEMO.md            # Policy-controlled recovery walkthrough
├── OPERATIONS.md      # Organizer/staff dashboards and jury demonstration walkthrough
├── pubspec.yaml       # Root Dart workspace linking client, server, and flutter packages
├── eventos_server/    # Serverpod 4.2.0 backend, domain planner/policy, migrations, tests
├── eventos_client/    # Generated Serverpod client protocol package
├── eventos_flutter/   # Flutter frontend application, theme, client setup, widget tests
└── n8n/               # Optional n8n workflow JSON exports and Node.js contract harnesses
```

- [DEVELOPMENT.md](DEVELOPMENT.md) holds expanded Windows setup, runner, database, migration, and troubleshooting details.

## Prerequisites (Windows)

- **OS:** Windows 11 (or compatible Windows environment)
- **Git**
- **Flutter SDK** (`^3.44.4`) and **Dart SDK** (`^3.12.2`, bundled with Flutter)
- **Serverpod CLI** (`4.2.0`, matching `eventos_server/pubspec.yaml`)
- **Visual Studio Code** (with Flutter/Dart extensions recommended)
- **Google Chrome** (for running the Flutter web frontend)
- **Node.js** (optional, required for `n8n` offline contract checks)

*(Serverpod App Studio is optional and not required for this workflow.)*

## Quick Start (Windows PowerShell)

1. **Resolve workspace dependencies** from the repository root (`D:\Coding\Eventos` in the examples below):

   ```powershell
   cd D:\Coding\Eventos
   flutter pub get --enforce-lockfile
   ```

2. **Configure local Serverpod credentials:**
   Create gitignored `eventos_server/config/passwords.yaml` with local development (and optional test) secrets before starting the server (`database`, `serviceSecret`, `emailSecretHashPepper`, `jwtHmacSha512PrivateKey`, `jwtRefreshTokenHashPepper`). Never commit or share this file.

3. **Start the standalone Serverpod backend** (with `--no-flutter` so you can run Flutter independently):

   ```powershell
   cd D:\Coding\Eventos\eventos_server
   serverpod runner start --no-flutter
   ```

   Check or stop the background runner:

   ```powershell
   serverpod runner status
   serverpod runner stop
   ```

4. **Launch the Flutter frontend independently** in Chrome:

   ```powershell
   cd D:\Coding\Eventos\eventos_flutter
   flutter run -d chrome -t lib/main.dart
   ```

   - `lib/main.dart` is the normal interactive application entrypoint (`Desk`).
   - `lib/driver.dart` enables `flutter_driver` for companion/automated driver sessions (`eventos_server/pubspec.yaml`).

## Local Services & Ports

Configured in [eventos_server/config/development.yaml](eventos_server/config/development.yaml) and [eventos_flutter/assets/config.json](eventos_flutter/assets/config.json):

| Service | Local Address / Port | Notes |
| --- | --- | --- |
| **Serverpod API** | `http://localhost:8180` | Uses `8180` to avoid conflicts with services on `8080` |
| **Serverpod Insights** | `http://localhost:8081` | Serverpod insights endpoint |
| **Serverpod Web** | `http://localhost:8082` | Web server port |
| **Embedded PostgreSQL** | `localhost:8090` | Database `eventos`, user `postgres` |

`eventos_flutter/lib/client.dart` reads the API URL from `eventos_flutter/assets/config.json` (`http://localhost:8180`) or `--dart-define=SERVER_URL=http://localhost:8180/`.

## Testing & Validation

Run static analysis and unit/widget checks per package:

```powershell
# Backend static analysis and unit tests (excludes database integration tests)
cd D:\Coding\Eventos\eventos_server
dart analyze --fatal-infos
dart test -x integration

# Flutter static analysis and widget tests
cd D:\Coding\Eventos\eventos_flutter
flutter analyze
flutter test

# n8n offline contract checks
cd D:\Coding\Eventos\n8n
node check.cjs
node check-operations.cjs
```

*(Running full server integration tests under `eventos_server/test/integration/` requires a working database/test environment configured in `eventos_server/config/test.yaml` and `passwords.yaml`.)*

## Configuration & Secrets

- Local Serverpod passwords live in gitignored `eventos_server/config/passwords.yaml` (or `SERVERPOD_PASSWORD_*` environment variables).
- Optional Gemini (`geminiApiKey` in `passwords.yaml` or `SERVERPOD_PASSWORD_geminiApiKey`) and n8n settings (`EVENTOS_N8N_URL`, `EVENTOS_OPERATIONS_URL`, `EVENTOS_N8N_KEY`) must stay **server-side only**.
- Never place API keys, webhook secrets, or tokens in `eventos_flutter/assets/` or client code, and never commit `passwords.yaml`, `.env*`, or `.serverpod/` directories.
- Core scheduling, incident handling, and recovery workflows continue working when Gemini and n8n are unconfigured or unreachable.

## Optional Integrations

- **Gemini Flash-Lite:** When `geminiApiKey` is configured on the server, organizers can request advisory incident analysis (`advise`) or report prioritization (`prioritize`). Serverpod validates every field against deterministic rules before presenting or applying a suggestion; model output never grants authority.
- **n8n Automation:** Serverpod remains authoritative for authentication, roles, revision checks, scheduling constraints, and commits. When configured, n8n receives best-effort lifecycle/policy events and may relay external participant acknowledgments or conflict observations via `AcknowledgmentEndpoint` using scoped per-assignment tokens. See [n8n/README.md](n8n/README.md) for payload contracts and offline harness details.

## Documentation

- [AGENTS.md](AGENTS.md) — Engineering workflow, validation checklist, and backend policy invariants
- [DEMO.md](DEMO.md) — Policy-controlled recovery walkthrough
- [OPERATIONS.md](OPERATIONS.md) — Organizer/staff dashboards and jury demonstration
- [DEVELOPMENT.md](DEVELOPMENT.md) — Detailed Windows setup, migration, and developer guide
- [eventos_server/README.md](eventos_server/README.md) — Serverpod backend package notes
- [eventos_flutter/README.md](eventos_flutter/README.md) — Flutter frontend package notes
- [eventos_client/README.md](eventos_client/README.md) — Generated client package notes
- [n8n/README.md](n8n/README.md) — Optional workflow setup and contract verification

## Troubleshooting

- **Missing Serverpod passwords:** If startup reports `Missing password for "database"`, verify `eventos_server/config/passwords.yaml` exists and defines `database`, `serviceSecret`, `emailSecretHashPepper`, `jwtHmacSha512PrivateKey`, and `jwtRefreshTokenHashPepper` under `development:`. Do **not** delete existing `.serverpod/` data if a database was already initialized with another password.
- **Port conflicts (`8180`, `8081`, `8082`, `8090`):** Check if an existing Serverpod runner (`serverpod runner status`) or another local service is listening on those ports before starting a new instance.
- **Dependency resolution failures:** Run `flutter pub get --enforce-lockfile` from the repository root (`D:\Coding\Eventos`), not only inside a subpackage, because workspace resolution is defined in root `pubspec.yaml`.
- **Flutter API connection errors:** Confirm the Serverpod backend is running on port `8180` and `eventos_flutter/assets/config.json` (or `--dart-define=SERVER_URL=...`) points to `http://localhost:8180`.
- **Serverpod runner startup failures:** Inspect `eventos_server/.dart_tool/serverpod/runner.log` for analyzer, migration, or database startup errors, and verify `serverpod version` matches `4.2.0`.
- **Optional Gemini or n8n unavailable:** The UI reports `unavailable` for AI actions or falls back to local recovery (`Built-in` engine) when n8n is unreachable; core scheduling and manual authorization continue normally.
