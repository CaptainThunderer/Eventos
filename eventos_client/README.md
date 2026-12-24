# eventos_client

Shared generated Serverpod `4.2.0` Dart client package for **EVENTOS**.

This package is **not** a standalone application. It provides the generated protocol models (`Greeting`, `IncidentCooldown`, `RecoveryEvent`) and typed RPC client (`Client`, `EndpointAccount`, `EndpointRecovery`, `EndpointAcknowledgment`, `EndpointGreeting`, `EndpointEmailIdp`, `EndpointJwtRefresh`) consumed by `eventos_flutter` to communicate with `eventos_server`.

## Relationship to Workspace

- Linked via root [../pubspec.yaml](../pubspec.yaml) (`resolution: workspace`).
- Imported as a local path dependency by [../eventos_flutter/pubspec.yaml](../eventos_flutter/pubspec.yaml).
- Runtime server URL and auth session management are configured in [../eventos_flutter/lib/client.dart](../eventos_flutter/lib/client.dart), which reads [../eventos_flutter/assets/config.json](../eventos_flutter/assets/config.json) (`http://localhost:8180`) or `--dart-define=SERVER_URL=...`.

## Regenerating Client Code

**Do not manually edit** files under `lib/src/protocol/`. Whenever endpoints or `.spy.yaml` models change in `eventos_server`, regenerate both server and client protocol files from `D:\Coding\Eventos\eventos_server`:

```powershell
cd D:\Coding\Eventos\eventos_server
serverpod generate
```

To resolve workspace dependencies for all packages including `eventos_client`, run from the repository root:

```powershell
cd D:\Coding\Eventos
flutter pub get --enforce-lockfile
```
