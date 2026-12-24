# eventos_server

Serverpod `4.2.0` backend for **EVENTOS**, responsible for all authoritative scheduling, conflict policy enforcement, task execution state, authentication, PostgreSQL transactions, and optional server-side AI/workflow integrations.

## Responsibilities & Structure

- `lib/server.dart`: Bootstraps Serverpod, built-in auth (`JwtConfigFromPasswords`, `ServerpodCloudEmailIdpConfig`), web routes (`/assets/assets/config.json`, optional built Flutter `web/app`), fallback `DatabaseCloudStorage`, and the 10-second `startExpirySweep` background timer.
- `lib/src/recovery_event.spy.yaml` & supporting `.spy.yaml` models (`attempt.spy.yaml`, `handle.spy.yaml`, `incident_cooldown.spy.yaml`, `organization.spy.yaml`): Locked PostgreSQL aggregate (`recovery_event` table with `owner`, JSON `data`, and `expires` index) plus account, handle, rate-limit, cooldown, and private organization tables.
- `lib/src/recovery.dart` (with `part`s `conflict_policy.dart`, `operations.dart`, `performance.dart`):
  - Single-room 15-minute slot planner (`optimize`), 2–5 bookings, up to 3 proposal versions, and `Recovery.view()` field filtering.
  - `ConflictPolicy`: half-open conflict reports, organizer approval/denial, coordinator escalation, optional Judge/Speaker delegation (disabled for external capability tokens), and review/response deadlines.
  - `Operations`: activity tasks, durations, priorities, strictly ordered dependencies, protection windows, workload suggestions, incident review/resolution, and organizer alternatives.
  - `Performance`: deterministic snapshot metrics and recommendations.
- `lib/src/timeline.dart`, `lib/src/incidents.dart`, `lib/src/membership.dart`, `lib/src/limits.dart`: Flexible activity timelines, many-to-many roster & access checks, correlated incident prioritization & cooldowns, and rate limiting.
- `lib/src/auth/email_idp_endpoint.dart` & `lib/src/auth/policy.dart`: `AccountEndpoint` handling username/password sign-in, registration, and OTP-verified linking of existing email-code accounts.
- `lib/src/recovery_endpoint.dart`:
  - `RecoveryEndpoint` (`requireLogin => true`): creates events and executes updates inside `LockMode.forUpdate` PostgreSQL transactions.
  - `AcknowledgmentEndpoint`: public endpoint accepting 24-character per-assignment capability tokens for scoped observations/acknowledgments (never delegated authority or commit).
- `lib/src/adviser.dart`: Optional Gemini Flash-Lite (`gemini-3.1-flash-lite`) integration with strict JSON schema validation; output is strictly advisory.
- `lib/src/workflow.dart` & `lib/src/lifecycle.dart`: Optional n8n webhook dispatch, correlation checks (`eventId`, `version`, `operationId`), and bounded retries.
- `lib/src/greetings/greeting_endpoint.dart`: Sample greeting endpoint (`POST /greeting/hello`).

## Configuration & Credentials

- **Development config:** [config/development.yaml](config/development.yaml) sets API port `8180`, Insights `8081`, Web `8082`, and embedded PostgreSQL on `localhost:8090` (`eventos`, user `postgres`, `dataPath: .serverpod/development/eventos_pgdata`).
- **Local secrets (gitignored):** Provide `config/passwords.yaml` with `development:` and `test:` keys (`database`, `serviceSecret`, `emailSecretHashPepper`, `jwtHmacSha512PrivateKey`, `jwtRefreshTokenHashPepper`, plus optional `geminiApiKey`), or set `SERVERPOD_PASSWORD_*` environment variables. Never commit `passwords.yaml` or `.serverpod/` data.
- **Optional n8n env vars:** `EVENTOS_N8N_URL`, `EVENTOS_OPERATIONS_URL`, `EVENTOS_N8N_KEY`.

## Running the Backend

From the repository root first, resolve workspace dependencies:

```powershell
cd D:\Coding\Eventos
flutter pub get --enforce-lockfile
```

Then manage the standalone Serverpod runner from `D:\Coding\Eventos\eventos_server`:

```powershell
cd D:\Coding\Eventos\eventos_server
serverpod runner start --no-flutter
serverpod runner status
serverpod runner attach
serverpod runner stop
```

*(Direct execution without the runner requires starting embedded PostgreSQL first: `serverpod database start` followed by `dart run bin/main.dart --mode development`.)*

## Generated Code & Migrations

- **Do not manually edit** files under `lib/src/generated/`, `../eventos_client/lib/src/protocol/`, or `test/integration/test_tools/serverpod_test_tools.dart`.
- Regenerate after endpoint or `.spy.yaml` changes:

  ```powershell
  cd D:\Coding\Eventos\eventos_server
  serverpod generate
  ```

- Create and apply migrations **only** when `.spy.yaml` schema changes require them:

  ```powershell
  cd D:\Coding\Eventos\eventos_server
  serverpod create-migration
  serverpod migrate
  ```

## Testing & Validation

```powershell
cd D:\Coding\Eventos\eventos_server
dart analyze --fatal-infos
dart format --output=none --set-exit-if-changed .
dart test -x integration
```

- `dart test -x integration` runs pure unit tests (`recovery_test.dart`, `operations_test.dart`, `timeline_test.dart`, `webhook_transport_test.dart`, `integrations_test.dart`, `gemini_test.dart`) without starting a database.
- `dart test` runs both unit tests and `test/integration/` (`recovery_test.dart`, `account_test.dart`, `membership_test.dart`, `timeline_test.dart`, spinning up an embedded test database using `config/test.yaml` and `config/passwords.yaml` `test:` keys).

See [../DEVELOPMENT.md](../DEVELOPMENT.md) and [../AGENTS.md](../AGENTS.md) for full workflow and backend policy rules.
