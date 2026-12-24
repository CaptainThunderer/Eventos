# EVENTOS

**Policy-controlled event scheduling, live operational coordination, and safe schedule recovery.**

EVENTOS is a multi-user Flutter and Serverpod application built for organizing and recovering single-room, time-slotted events when real-world disruptions occur. When a room becomes unavailable, a judge or speaker has a conflict, or a prerequisite activity runs late, EVENTOS keeps the official schedule intact until the organizer reviews the evidence, validates a feasible recovery plan, collects explicit acknowledgments, and commits the updated revision inside an atomic PostgreSQL transaction.

---

## Table of Contents

- [Overview & Features](#overview--features)
- [Architecture](#architecture)
- [Technology Stack](#technology-stack)
- [Prerequisites](#prerequisites)
- [Installation & Local Setup](#installation--local-setup)
- [Environment Configuration & Secrets](#environment-configuration--secrets)
- [Optional Integrations](#optional-integrations)
- [Running Tests & Validation](#running-tests--validation)
- [Repository Documentation](#repository-documentation)
- [Contributing](#contributing)
- [License](#license)
- [Security](#security)
- [Acknowledgments & Project Status](#acknowledgments--project-status)

---

## Overview & Features

Live events rely on tight coordination between organizers, participants, judges, speakers, and support staff. Ad-hoc spreadsheet edits or chat messages easily break task dependencies, overwrite confirmed slots, or lose track of who actually agreed to a time change.

EVENTOS addresses this by separating **live disruptions**, **conflict observations**, **proposed recovery drafts**, and **official committed schedules** inside a single authoritative backend record (`RecoveryEvent`).

### Implemented Core Features

- **Event setup, organizations & scheduling:** Create private organizations and events with either classic 2–5 seat 15-minute slot schedules or flexible timed activities with custom many-to-many rosters (`RecoveryEndpoint`, `Recovery`, `Timeline`).
- **Private invitations, accounts & role-scoped views:** Sign in with username/password (`AccountEndpoint`) or link existing email-code accounts, and join events via shared codes (pending organizer approval) or per-assignment invite codes to access role-appropriate Organizer or Staff dashboards (`Desk` in `eventos_flutter/lib/main.dart`).
- **Tasks, prerequisites & protection windows:** Configure activity titles, expected durations (1–15 minutes), priorities, staff assignments (with workload recommendations), strictly ordered task dependencies, locked slots, and earliest/latest start bounds (`Operations`).
- **Live execution & incident reporting:** Assigned staff start and finish ready tasks or report delays and blockers, pausing affected tasks for organizer review without mutating the official schedule.
- **Deterministic recovery planning:** Bounded solver (`optimize`) keeps unaffected bookings fixed, respects protected slots/windows and prerequisite order, preserves already-acknowledged offers with a high change penalty, and allows up to three proposal versions before escalating to manual intervention.
- **Conflict reporting, review & delegation:** Staff and participants submit structured half-open unavailability intervals (`ConflictPolicy`). Only the organizer—or an explicitly delegated signed-in `Judge` or `Speaker`—can authorize a hard time constraint; `Coordinator` accounts can view and escalate pending reviews.
- **Controlled circulation, acknowledgment & commit:** Organizers set response deadlines, circulate proposals, track explicit acknowledgments or delivery failures, and commit (or issue a reasoned override when eligible). Silence, delivery, or timeouts never imply consent.
- **Operational snapshot & audit trail:** Deterministic performance metrics (`Performance.summarize`) and full decision history stored on the event record.

### Optional Integrations

- **Gemini operational advice:** Optional server-side advisory interpretation (`gemini-3.1-flash-lite`) for incident analysis and report prioritization.
- **n8n workflow automation:** Optional outbound webhooks for policy routing, operational lifecycle notices, scoped capability-token callbacks (`AcknowledgmentEndpoint`), and organizer-approved client email delivery.

The Serverpod backend remains authoritative for authentication, ownership, roles, revisions, deadlines, scheduling constraints, and commits. Neither Gemini nor n8n is required for normal application operation.

---

## Architecture

```mermaid
flowchart LR
  UI["Flutter Client (eventos_flutter)"] -->|"Typed RPC (port 8180)"| API["Serverpod Backend (eventos_server)"]
  Client["Generated Protocol (eventos_client)"] -.-> UI
  API -->|"Locked Row Transactions (port 8090)"| DB[("PostgreSQL (RecoveryEvent)")]
  API -->|"Optional Advisory JSON"| AI["Gemini Flash-Lite API"]
  API -->|"Optional Webhooks (X-Eventos-Key)"| N8N["n8n Workflows"]
  N8N -->|"Scoped Token Callback"| API
```

### Package & Directory Responsibilities

| Path | Responsibility |
| --- | --- |
| `eventos_flutter/` | Cross-platform Flutter UI (`Desk` workspace, operations dialogs, flexible timelines, print theme, account/email auth, 3-second polling). |
| `eventos_client/` | Generated Serverpod client protocol models and typed endpoint stubs consumed by `eventos_flutter`. |
| `eventos_server/` | Serverpod `4.2.0` backend (`lib/server.dart`), endpoints, PostgreSQL `recovery_event` aggregate, deterministic planner, conflict/task policies, migrations, and unit/integration tests. |
| `n8n/` | Optional n8n workflow exports (`eventos-recovery.json`, `eventos-operations.json`) and Node.js offline contract harnesses. |
| `.github/` | GitHub Actions workflows for server static analysis, formatting, and optional Serverpod Cloud deployment. |

### Entrypoints & Security Boundaries

- **Flutter entrypoints:** `eventos_flutter/lib/main.dart` is the normal interactive entrypoint (`Desk`). `eventos_flutter/lib/driver.dart` enables `flutter_driver` (`enableTextEntryEmulation: false`) for automated testing and Serverpod's `flutter_apps` web-server target.
- **Backend enforcement:** All ownership checks (`RecoveryEvent.owner`), event-scoped role permissions (`Participant`, `Judge`, `Speaker`, `Coordinator`), revision/deadline checks, conflict authorization, and `LockMode.forUpdate` PostgreSQL transactions live in `eventos_server`. External capability tokens on `AcknowledgmentEndpoint` are 24 characters, scoped to one assignment, and can only acknowledge, mark delivery failure, or submit observations for organizer review.

---

## Technology Stack

Verified from [pubspec.yaml](pubspec.yaml), [eventos_server/pubspec.yaml](eventos_server/pubspec.yaml), [eventos_flutter/pubspec.yaml](eventos_flutter/pubspec.yaml), [eventos_client/pubspec.yaml](eventos_client/pubspec.yaml), and `.github/workflows/`:

| Component | Repository Specification |
| --- | --- |
| **Dart Workspace** | Dart SDK `^3.12.2` |
| **Frontend** | Flutter `^3.44.4`, `serverpod_flutter: 4.2.0`, `serverpod_auth_idp_flutter: 4.2.0`, `google_fonts: ^8.1.0` |
| **Backend** | Serverpod `4.2.0`, `serverpod_auth_idp_server: 4.2.0`, `serverpod_cloud_storage: 4.2.0` |
| **Database** | PostgreSQL (embedded development configuration in `eventos_server/config/development.yaml`) |
| **Workflow Checks** | Node.js + n8n workflow JSON exports (`n8n/`) |
| **Optional AI** | Google Gemini (`gemini-3.1-flash-lite`) via server-side REST integration |
| **CI** | GitHub Actions (`eventos_server` analyze & format on `main`; Serverpod Cloud deploy on `deploy`) |

---

## Prerequisites

For Windows 11 development with **Visual Studio Code** and the **standalone Serverpod CLI**:

- **Git** (with Git Credential Manager recommended)
- **Flutter SDK** (`^3.44.4`) and **Dart SDK** (`^3.12.2`, bundled with Flutter)
- **Serverpod CLI `4.2.0`** (must match `eventos_server/pubspec.yaml`)
- **Visual Studio Code** (recommended primary IDE, with Dart & Flutter extensions)
- **Google Chrome** (or another supported Flutter target such as `windows` or `web-server`)
- **Node.js** *(only when running `n8n/` offline contract checks or integration harnesses)*
- **Docker** *(only if you explicitly enable Docker services; local development uses Serverpod's embedded PostgreSQL by default)*

Verify installed tools in PowerShell:

```powershell
git --version
flutter --version
dart --version
serverpod version
```

*(Serverpod App Studio is optional and not required for this workflow.)*

---

## Installation & Local Setup

VS Code and the standalone Serverpod CLI are the primary workflow. Run the backend and frontend in **two separate terminals** so you can view logs and restart each cleanly.

1. **Clone the repository and enter the workspace root:**

   ```powershell
   git clone https://github.com/gorgeousChampion/Eventos.git
   cd Eventos
   ```

   *(If contributing from a fork, clone your fork instead—see [Contributing](#contributing).)*

2. **Resolve workspace dependencies** from the repository root (`Eventos/`):

   ```powershell
   flutter pub get --enforce-lockfile
   ```

3. **Configure local Serverpod credentials:**
   Create gitignored `eventos_server/config/passwords.yaml` with local `development:` and `test:` secrets before starting the server (see [Environment Configuration & Secrets](#environment-configuration--secrets)).

4. **Start the database and Serverpod backend** (Terminal 1, from `eventos_server/`):

   ```powershell
   cd eventos_server
   serverpod runner start --no-flutter
   serverpod runner status
   ```

   The first startup initializes embedded PostgreSQL in `eventos_server/.serverpod/development/eventos_pgdata` on port `8090` and applies migrations. Pass `--no-flutter` so the runner does not auto-launch its companion `web-server` Flutter target. Use `serverpod runner attach` to inspect logs and `serverpod runner stop` to shut down cleanly. *(Alternatively, run `serverpod database start` followed by `dart run bin/main.dart --mode development` for direct server execution without runner IPC sockets.)*

5. **Launch the Flutter application independently** (Terminal 2, from `eventos_flutter/`):

   ```powershell
   cd eventos_flutter
   flutter run -d chrome -t lib/main.dart
   ```

6. **Verify connectivity:**
   The Flutter client reads [eventos_flutter/assets/config.json](eventos_flutter/assets/config.json) (`{"apiUrl": "http://localhost:8180"}`), or accepts `--dart-define=SERVER_URL=http://localhost:8180/`. In development mode, `ServerpodCloudEmailIdpConfig` logs email verification codes to the server console/runner log so you can register and sign in locally.

### Default Local Ports

Configured in [eventos_server/config/development.yaml](eventos_server/config/development.yaml):

| Service | Port | Notes |
| --- | ---: | --- |
| **API** | `8180` | Configured on `8180` to avoid port `8080` conflicts |
| **Insights** | `8081` | Serverpod insights endpoint |
| **Web** | `8082` | Static routes and optional built Flutter web bundle |
| **PostgreSQL** | `8090` | Embedded local database `eventos` (`user: postgres`) |

For detailed migration steps, direct server startup, and setup troubleshooting, see [DEVELOPMENT.md](DEVELOPMENT.md).

---

## Environment Configuration & Secrets

- **`eventos_server/config/passwords.yaml`:** Stores local Serverpod secrets outside Git (ignored by [.gitignore](.gitignore) and [eventos_server/.gitignore](eventos_server/.gitignore)).
  - Include separate `development:` and `test:` sections with `database`, `serviceSecret`, `emailSecretHashPepper`, `jwtHmacSha512PrivateKey`, and `jwtRefreshTokenHashPepper`.
  - Generate fresh local random values for your machine; never copy production credentials or commit `passwords.yaml` (or set equivalent `SERVERPOD_PASSWORD_<key>` environment variables).
- **Optional Gemini credential:** Add `geminiApiKey` under `development:` in `passwords.yaml` (or set `SERVERPOD_PASSWORD_geminiApiKey`).
- **Optional n8n environment variables:** `EVENTOS_N8N_URL`, `EVENTOS_OPERATIONS_URL`, and `EVENTOS_N8N_KEY` (server process only).

**Never commit passwords, API keys, webhook tokens, `.env*` files, or `.serverpod/` database directories, and never place secrets inside `eventos_flutter/assets/` or client code.**

---

## Optional Integrations

### Gemini Operational Advice

- **Purpose:** Optionally interprets incident descriptions (`advise`) or ranks post-event snapshot findings and email tone (`prioritize`) using `gemini-3.1-flash-lite` ([eventos_server/lib/src/adviser.dart](eventos_server/lib/src/adviser.dart)).
- **Configuration:** Enabled when `geminiApiKey` is configured in `session.passwords`.
- **Server-side validation:** Requests enforce `responseMimeType: 'application/json'`, `additionalProperties: false`, and deterministic validation (`validateAdvice`, `validateReview`) checking exact activity indices, intervals, enumerated feasible slots, and known resources. Advice never alters state or grants authority on its own.
- **Fallback:** If unconfigured, unreachable, or returning invalid JSON, Serverpod returns `'unavailable'` and organizers authorize recovery manually.

### n8n Automation

- **Role:** Receives optional best-effort policy/lifecycle events and relays external participant acknowledgments or conflict observations via `AcknowledgmentEndpoint` using scoped per-assignment tokens.
- **Files:** Workflow exports (`n8n/eventos-recovery.json`, `n8n/eventos-operations.json`) and offline contract harnesses live under `n8n/`.
- **Offline verification** (from `n8n/`):

  ```powershell
  node check.cjs
  node check-operations.cjs
  ```

- **Authority & fallback:** n8n cannot approve constraints, set roles, override deadlines, or commit schedules. If n8n is offline, times out (`2s` policy / `10s` email), or returns mismatched correlation fields (`eventId`, `version`, `operationId`), Serverpod falls back to its local `Built-in` solver.

---

## Running Tests & Validation

### Backend (`eventos_server/`)

```powershell
cd eventos_server
dart analyze --fatal-infos
dart test -x integration -r expanded
```

- `-x integration` excludes database/server integration tests under `eventos_server/test/integration/` so fast unit tests run without starting PostgreSQL.
- To run the full suite including integration tests (`dart test`), configure `test:` credentials in `passwords.yaml` so `serverpod_test` can spin up its embedded test database (`eventos_server/config/test.yaml`).

### Flutter (`eventos_flutter/`)

```powershell
cd eventos_flutter
flutter analyze
flutter test
```

### n8n Offline Harnesses (`n8n/`)

```powershell
cd n8n
node check.cjs
node check-operations.cjs
```

### GitHub Actions CI Coverage

Current workflows in `.github/workflows/` ([analyze.yml](.github/workflows/analyze.yml), [format.yml](.github/workflows/format.yml), [verify.yml](.github/workflows/verify.yml)) cover server static analysis, formatting, server/Flutter test suites, and `n8n` offline contract checks (on `verify.yml`). Run all local checks above before opening a pull request.

---

## Repository Documentation

| Document | Purpose |
| --- | --- |
| [DEVELOPMENT.md](DEVELOPMENT.md) | Detailed Windows setup, database/migrations, code generation, runner logs, and troubleshooting |
| [AGENTS.md](AGENTS.md) | Engineering workflow, validation checklist, and backend security/policy invariants |
| [DEMO.md](DEMO.md) | End-to-end policy-controlled recovery walkthrough (approval, denial, delegation, deadlines) |
| [OPERATIONS.md](OPERATIONS.md) | Organizer and staff dashboards, task prerequisites, incidents, AI advice, and reporting walkthrough |
| [eventos_server/README.md](eventos_server/README.md) | Backend endpoints, domain modules, auth, credentials, and server tests |
| [eventos_flutter/README.md](eventos_flutter/README.md) | Frontend architecture, entrypoints, API configuration, and widget tests |
| [eventos_client/README.md](eventos_client/README.md) | Generated Serverpod protocol client usage and regeneration workflow |
| [n8n/README.md](n8n/README.md) | Optional n8n webhook contracts, Resend email setup, and offline harness guide |
| [STATUS.md](STATUS.md) | Verification status and flexible event walkthrough notes |
| [.github/WORKFLOWS.md](.github/WORKFLOWS.md) | Summary of GitHub Actions workflows and local pre-PR verification gaps |

---

## Contributing

1. Fork `https://github.com/gorgeousChampion/Eventos` on GitHub and clone your fork.
2. Add the original repository as `upstream`, fetch it, and branch from `upstream/main`:

   ```powershell
   git remote add upstream https://github.com/gorgeousChampion/Eventos.git
   git fetch upstream
   git switch -c feature/your-change upstream/main
   ```

3. Make focused changes following [AGENTS.md](AGENTS.md).
4. Run the relevant local checks (`dart analyze --fatal-infos`, `dart format`, `dart test -x integration`, `flutter analyze`, `flutter test`, `node check.cjs`, `node check-operations.cjs`).
5. Commit with a clear message, push to your fork (`origin`), and open a Pull Request targeting `gorgeousChampion/Eventos` (`main`).

### Pull Request Checklist

- [ ] PR is focused on a single clear change and targets `gorgeousChampion/Eventos:main`.
- [ ] No credentials (`passwords.yaml`, `.env*`, API keys) or `.serverpod/` database files are staged.
- [ ] Generated files were updated only via `serverpod generate` when endpoints or `.spy.yaml` models changed.
- [ ] Backend authorization, role, revision, deadline, and transaction invariants remain enforced in `eventos_server`.
- [ ] Relevant tests/checks pass and are listed in the PR description alongside any documentation updates.

---

## License

No `LICENSE` file or repository license metadata is currently provided in this repository. Consequently, reuse, modification, and redistribution permissions have not been granted by the repository owners.

---

## Security

- **Server-side enforcement:** Keep authentication, ownership, roles, revisions, deadlines, and policy checks inside `eventos_server` PostgreSQL transactions—never bypass them via Flutter or n8n changes.
- **Secrets & tokens:** Never expose `passwords.yaml`, API keys, webhook keys (`X-Eventos-Key`), or per-assignment capability tokens in logs, screenshots, client assets, or commits.
- **Reporting issues:** No dedicated `SECURITY.md` or security contact email is configured in this repository; report suspected vulnerabilities privately to the repository maintainers directly rather than opening a public issue.

---

## Acknowledgments & Project Status

EVENTOS is an active collaborative hackathon project built with [Flutter](https://flutter.dev), [Dart](https://dart.dev), [Serverpod](https://serverpod.dev), [PostgreSQL](https://www.postgresql.org), optional [n8n](https://n8n.io) workflows, and optional [Google Gemini](https://ai.google.dev) structured output support.
