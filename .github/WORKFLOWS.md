# GitHub Workflows

Automated checks and deployment workflows under `.github/workflows/`:

| Workflow | Trigger | Scope |
| --- | --- | --- |
| [workflows/analyze.yml](workflows/analyze.yml) | Push / PR to `main` | Runs `flutter pub get` at root and `dart analyze --fatal-infos` in `eventos_server/` |
| [workflows/format.yml](workflows/format.yml) | Push / PR to `main` | Runs `flutter pub get` at root and `dart format --set-exit-if-changed .` in `eventos_server/` |
| [workflows/deploy.yml](workflows/deploy.yml) | Push to `deploy` or manual dispatch | Deploys `eventos_server` to Serverpod Cloud (requires `eventos_server/scloud.yaml` and `SERVERPOD_CLOUD_TOKEN`) |

## Local Checks Not Covered by CI

`analyze.yml` and `format.yml` currently check `eventos_server/` only. Before opening a pull request, also run the remaining package checks documented in [../DEVELOPMENT.md](../DEVELOPMENT.md):

- `dart test -x integration` (and `dart test` when database integration coverage is needed) in `eventos_server/`
- `flutter analyze` and `flutter test` in `eventos_flutter/`
- `node check.cjs` and `node check-operations.cjs` in `n8n/`
