# GitHub Workflows

Automated checks and deployment workflows under `.github/workflows/`:

| Workflow | Trigger | Scope |
| --- | --- | --- |
| [workflows/analyze.yml](workflows/analyze.yml) | Push / PR to `main` | Runs `flutter pub get` at root and `dart analyze --fatal-infos` in `eventos_server/` |
| [workflows/format.yml](workflows/format.yml) | Push / PR to `main` | Runs `flutter pub get` at root and `dart format --set-exit-if-changed .` in `eventos_server/` |
| [workflows/verify.yml](workflows/verify.yml) | Push to `review/**` or PR to `main` | Runs `flutter pub get`, `dart analyze --fatal-infos`, `dart format` check (`eventos_server`, `eventos_flutter/lib`, `eventos_flutter/test`), `dart test -j 1` (with temporary secrets), `flutter test`, and `n8n` offline contract checks |
| [workflows/deploy.yml](workflows/deploy.yml) | Push to `deploy` or manual dispatch | Deploys `eventos_server` to Serverpod Cloud (requires `eventos_server/scloud.yaml` and `SERVERPOD_CLOUD_TOKEN`) |

## Local Checks Not Covered by `analyze.yml` / `format.yml`

`analyze.yml` and `format.yml` check `eventos_server/` only, while `verify.yml` runs the broader CI verification suite. Before opening a pull request, run the package checks documented in [../DEVELOPMENT.md](../DEVELOPMENT.md):

- `dart test -x integration` (and `dart test` when database integration coverage is needed) in `eventos_server/`
- `flutter analyze` and `flutter test` in `eventos_flutter/`
- `node check.cjs` and `node check-operations.cjs` in `n8n/`
