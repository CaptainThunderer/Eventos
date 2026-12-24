# EVENTOS · Optional n8n Workflows

`n8n/` contains optional workflow exports and offline contract verification harnesses for **EVENTOS**. The core application works without n8n configured; **Serverpod (`eventos_server`) remains authoritative** for authentication, permissions, constraint creation, revision checks, scheduling optimization, and schedule commits.

The two workflows can also be imported into [EVENTOS n8n Cloud](https://eventos.app.n8n.cloud/). See [../DEMO.md](../DEMO.md), [../OPERATIONS.md](../OPERATIONS.md), [../DEVELOPMENT.md](../DEVELOPMENT.md), and [../STATUS.md](../STATUS.md).

## Workflow Exports

- **`eventos-recovery.json`**: Optional policy decision and external response relay workflow (webhooks `/eventos-recovery` and `/eventos-response`, forwarding scoped participant actions to `/acknowledgment/respond`).
- **`eventos-operations.json`**: Optional operational lifecycle workflow (webhook `/eventos-operations`) for task readiness notices, incident routing, report follow-up, and organizer-approved client email delivery via Resend.

Import either JSON file in n8n via **Workflows → Import from File**, configure credentials inside n8n (never commit secrets into workflow exports), and save and **Publish** both workflows when ready.

## Production setup

Each webhook accepts a JSON POST. Keep the exported **Respond → When Last Node Finishes** and **Response Data → First Entry JSON** settings. Save and **Publish** both workflows after assigning credentials. Importing alone does not register a production route. The [n8n Webhook guide](https://docs.n8n.io/integrations/builtin/core-nodes/n8n-nodes-base.webhook/) explains the two kinds of URLs.

| Webhook node | Production URL | Serverpod URL setting |
| --- | --- | --- |
| `eventos-recovery` | `https://eventos.app.n8n.cloud/webhook/eventos-recovery` | `EVENTOS_N8N_URL` |
| `Operations` | `https://eventos.app.n8n.cloud/webhook/eventos-operations` | `EVENTOS_OPERATIONS_URL` |
| `eventos-response` | `https://eventos.app.n8n.cloud/webhook/eventos-response` | Only the trusted response provider calls this route |

In the editor, **Listen for test event** temporarily enables the corresponding `https://eventos.app.n8n.cloud/webhook-test/eventos-recovery` or `https://eventos.app.n8n.cloud/webhook-test/eventos-operations` route. Keep the production addresses in Serverpod.

1. Open the recovery workflow and select **eventos-recovery → Parameters → Authentication → Header Auth → Create new credential**. Name the credential **EVENTOS Server**. In the credential fields enter `X-Eventos-Key` for **Name** and copy the raw value of `EVENTOS_N8N_KEY` from the local password file into **Value**. Omit YAML quotes and any bearer prefix.
2. In the operations workflow, select **Operations → Authentication → Header Auth** and choose the same **EVENTOS Server** credential. Both workflows must have access to it.
3. On **eventos-response** create **EVENTOS Response**, another Header Auth credential with **Name** `X-Eventos-Key` and **Value** from the separate `EVENTOS_RESPONSE_KEY`. This value is for the provider and n8n only. Serverpod does not read it. On **Send stakeholder decision to Serverpod** replace the loopback URL with `https://<public-serverpod-api-host>/acknowledgment/respond` before using callbacks. The exported loopback address points inside the n8n host when running in Cloud. This callback is independent of the two outbound feeds.
4. For email only, **Approved client email → Authentication → Generic Credential Type → Header Auth** needs a separate HTTP Header Auth credential. Set **Name** to `Authorization` and **Value** to `Bearer <Resend API key>`. Replace `events@example.invalid` with a verified sender. Do not put the provider key into the workflow JSON. The incident, recovery and report checks send no email.

Use the ignored `eventos_server/config/passwords.yaml` under `development` for the two URL settings and `EVENTOS_N8N_KEY`. In [Serverpod Cloud](https://docs.serverpod.dev/cloud/concepts/passwords-secrets-env-vars) configure the same three names as project passwords and restart the deployment to load them. Never store keys as plaintext project variables. The legacy process environment remains supported. If any of those three unprefixed names are present, the server reads the whole set from that environment to avoid mixing credentials and destinations. Use one configuration source per deployment.

## Operations webhook

For flexible timelines, update the **Validate and route** node in the hosted Operations workflow from the current export. The index bound is now 100 instead of 5. Preserve the existing credential bindings and sender configuration, then publish.

Configure Header Auth on the Operations webhook with the same `X-Eventos-Key` as the policy feed. Set `EVENTOS_OPERATIONS_URL` on Serverpod to the production URL ending in `eventos-operations`. The HTTP response must echo `eventId`, `version` and `operationId` and return the expected `action`. Events carry only the fields needed by their route. The server rechecks task readiness and version before recording a notice. The workflow cannot commit schedules.

| Event | Decision |
| --- | --- |
| `task_completed` | Release newly eligible work to the staff view or wait for prerequisites |
| `incident_reported` | Route downstream impact to organizer review |
| `proposed` or `replanning_infeasible` | Request approval, partial review or manual intervention |
| `committed` | Publish the revision outcome |
| `report_generated` | Request follow-up for unresolved work or send a completed snapshot for final review |
| `email_approved` | Submit approved text and classify provider acceptance, permanent refusal or transient failure |

The email node uses Resend. Configure its separate HTTP Header Auth credential with an Authorization bearer value and replace the deliberately invalid sender with a verified sending address. Keep this configuration in n8n. Use a private endpoint and restrict access to the server. Manual runs can expose recipient addresses, so avoid saving execution payloads. An organizer must opt in a recipient and approve each revision. A provider receipt means accepted for processing. Inbox delivery is unknown. The two-attempt limit reuses the [provider idempotency key](https://resend.com/docs/dashboard/emails/idempotency-keys). A repeated explicit send for that revision is refused. A permanent failure records manual escalation. If a server stops between approval and receipt, reconcile a pending item against the provider before sending anything elsewhere.

The local harness evaluates both exported decision paths via loopback, replacing external email with simulated responses. It never contacts Resend. It does not exercise the hosted n8n runtime.

## Connect the optional policy workflow

Import **`eventos-recovery.json`** in n8n. Set Header Auth credentials on both POST webhooks using the header `X-Eventos-Key`. Use separate credentials for a trusted response provider and the server's event feed. Keep them on trusted systems. Set the HTTP request node to the EVENTOS API address accessible from n8n. The default `http://127.0.0.1:8180/acknowledgment/respond` assumes the same local machine. Use HTTPS for remote deployments. Publish the workflow when ready.

Configure the standalone Serverpod process with `EVENTOS_N8N_URL` pointing to the production **eventos-recovery** webhook and `EVENTOS_N8N_KEY` matching that webhook's credential (via `passwords.yaml` or environment variables). Restart with those settings. The export contains no credential values. Avoid retaining execution payloads or recording private tokens.

## Decision contract & fallback behavior

Serverpod sends `eventId`, `version`, `kind` and, where applicable, `index` and `reportId`. The Switch routes each outcome to a named decision. Reports awaiting review produce a notify-organizer instruction. Approval and denial produce separate decisions. Only the `authorized_constraint` branch returns `replan`. This request is made after the server approves the restriction inside the event transaction. The response must match the event, version, assignment index and report ID when supplied. The service attempts a repair of that assignment first and expands the search if necessary. If n8n is unconfigured, unreachable, times out after two seconds, or returns an unexpected decision, the local `Built-in` solver handles the authorized constraint. The proposal still needs organizer approval.

Other routes distinguish invalid input, unauthorized actions, duplicates, stale revisions, workflow fallback, review and acknowledgment timeouts, delivery failure, infeasibility, manual intervention, the three-proposal limit and commit. These are best-effort operational signals. Serverpod persists review, audit and schedule state and distributes it to open screens by polling. External messages are optional. The export returns routing decisions and has no external email or SMS provider configured. Attach trusted notification actions to the relevant branches if needed.

## External availability confirmation

The notify payload contains the assignment index, name, slot, horizon, proposed start and deadline in Unix milliseconds, version, `eventId` and a private per-assignment token. A queued response only confirms workflow receipt. Failed handoff marks delivery failure. A later real acknowledgment can still be recorded until the deadline.

Send an authenticated POST to **`eventos-response`** with the notification fields shown below. The example uses a placeholder token.

```json
{
  "eventId": 17, "version": 1, "index": 1, "token": "<private token>",
  "action": "report",
  "report": {
    "target": "proposal", "slot": 4, "from": 4, "to": 6,
    "category": "Existing commitment", "note": "Overlapping session"
  }
}
```

Times are zero-based 15-minute slots relative to event start. The interval includes `from` and excludes `to`. It must cover the assigned slot and fit within the supplied horizon. Categories are `Existing commitment`, `Judge or speaker unavailable`, `Overlapping responsibility`, `Accessibility or logistics`, and `Other`. Notes are optional and limited to 200 characters. Avoid personal details.

The relay serializes the report into the existing action argument prefixed with `report:`. External reports always require organizer review, even for judges. The other supported actions are `accept` for explicit acknowledgment and `failed` for delivery failure. The legacy `reject` action returns `invalid`. The callback cannot set a role, approve, override or commit. Serverpod checks the exact assignment token, revision and active window. Duplicate or stale responses cannot trigger another revision.

## Offline contract checks & verification scope

Run both offline Node.js harnesses from `D:\Coding\Eventos\n8n` (no live n8n server required):

```powershell
cd D:\Coding\Eventos\n8n
node check.cjs
node check-operations.cjs
```

- `check.cjs` evaluates all Switch and Code nodes in `eventos-recovery.json`.
- `check-operations.cjs` evaluates all Switch and Code nodes in `eventos-operations.json` with simulated Resend HTTP status codes (`200`, `403`, `503`).
- `node check.cjs --integration` starts a loopback HTTP server and runs `eventos_server/test/integration/recovery_test.dart`, deliberately returning HTTP `503` for a selected authorized constraint to verify routing and local fallback. It does not validate hosted credentials, workflow import, or external email delivery.

An authorization decision has one two-second attempt. Non-authorizing plan and intervention notices have five seconds after the database transaction releases its lock. Operations have at most two attempts with the same operation ID and body for timeouts, transport errors, HTTP 408, 429 or 5xx. The deadline is two seconds per attempt, ten for approved email. Redirects, authentication failures, missing routes and invalid decisions stop processing. The server rejects mismatched identifiers, replies over 16 KiB and unexpected actions. Replaying a staff request with the same request ID does not create another incident. The exports do not persist a general deduplication ledger, so a timeout can still cause two n8n executions.

The opt-in integration cases in `eventos_server/test/integration/recovery_test.dart` use synthetic events in the test database. The loopback harness runs the same cases against the exports. For a hosted check, first verify that requests without the header are refused and authorized requests return the expected JSON. With both production URLs and the credential supplied to the test process, select only the tests named `n8n ` with `EVENTOS_N8N_PROBE` set to `live`. For unavailable routes, select only `11 local recovery` with the probe set to `failure`. Keep regular tests isolated from production. The exports disable saving success, error and manual execution data. Avoid retaining invitation tokens, headers or payloads when checking live responses.
