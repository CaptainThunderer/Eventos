# EVENTOS policy-controlled recovery

For staff execution, incident recovery, client email and reporting, import **eventos-operations.json** alongside the original policy workflow. See [the operations walkthrough](../OPERATIONS.md).

## Operations webhook

Configure Header Auth on the Operations webhook with the same X-Eventos-Key as the policy feed. Set EVENTOS_OPERATIONS_URL on Serverpod to the production URL ending in eventos-operations. The HTTP response must echo eventId, version and operationId and return the expected action. Events carry only the fields needed by their route. The server rechecks task readiness and version before recording a notice. The workflow cannot commit schedules.

| Event | Decision |
| --- | --- |
| task_completed | Release newly eligible work to the staff view or wait for prerequisites |
| incident_reported | Route downstream impact to organizer review |
| proposed or replanning_infeasible | Request approval, partial review or manual intervention |
| committed | Publish the revision outcome |
| report_generated | Request follow-up for unresolved work or send a completed snapshot for final review |
| email_approved | Submit approved text and classify provider acceptance, permanent refusal or transient failure |

The email node uses Resend. Configure its separate HTTP Header Auth credential with an Authorization bearer value and replace the deliberately invalid sender with a verified sending address. Keep this configuration in n8n. Use a private endpoint and restrict access to the server. Manual runs can expose recipient addresses, so avoid saving execution payloads. An organizer must opt in a recipient and approve each revision. A provider receipt means accepted for processing. Inbox delivery is unknown. The two-attempt limit reuses the [provider idempotency key](https://resend.com/docs/dashboard/emails/idempotency-keys). A repeated explicit send for that revision is refused. A permanent failure records manual escalation. If a server stops between approval and receipt, reconcile a pending item against the provider before sending anything elsewhere.

The local harness evaluates both exported decision paths via loopback, replacing external email with simulated responses. It never contacts Resend. It does not exercise the hosted n8n runtime.

[Run the two decision paths in the demo](../DEMO.md). The app works without n8n. Serverpod owns permissions, constraint creation, version checks, optimization and commit.

## Connect the optional workflow

Import **eventos-recovery.json** in n8n. Set Header Auth credentials on both POST webhooks using the header `X-Eventos-Key`. Use separate credentials for a trusted response provider and the server's event feed. Keep them on trusted systems. Set the HTTP request node to the EVENTOS API address accessible from n8n. The default `http://127.0.0.1:8180/acknowledgment/respond` assumes the same local machine. Use HTTPS for remote deployments. Publish the workflow when ready.

Configure the standalone Serverpod process with `EVENTOS_N8N_URL` pointing to the production **eventos-recovery** webhook and `EVENTOS_N8N_KEY` matching that webhook's credential. Restart with those settings. The export contains no credential values. Avoid retaining execution payloads or recording private tokens.

## Decision contract

Serverpod sends eventId, version, kind and, where applicable, index and reportId. The Switch routes each outcome to a named decision. Reports awaiting review produce a notify-organizer instruction. Approval and denial produce separate decisions. Only the authorized_constraint branch returns replan. This request is made after the server approves the restriction inside the event transaction. The response must match the event and version. The service attempts a repair of that assignment first and expands the search if necessary. If the request fails, times out after two seconds, or returns an unexpected decision, the local solver handles the authorized constraint. The proposal still needs organizer approval.

Other routes distinguish invalid input, unauthorized actions, duplicates, stale revisions, workflow fallback, review and acknowledgment timeouts, delivery failure, infeasibility, manual intervention, the three-proposal limit and commit. These are best-effort operational signals. Serverpod persists review, audit and schedule state and distributes it to open screens by polling. External messages are optional. The export returns routing decisions and has no external email or SMS provider configured. Attach trusted notification actions to the relevant branches if needed.

## External availability confirmation

The notify payload contains the assignment index, name, slot, horizon, proposed start and deadline in Unix milliseconds, version, eventId and a private per-assignment token. A queued response only confirms workflow receipt. Failed handoff marks delivery failure. A later real acknowledgment can still be recorded until the deadline.

Send an authenticated POST to **eventos-response** with the notification fields shown below. The example uses a placeholder token.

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

Times are zero-based 15-minute slots relative to event start. The interval includes from and excludes to. It must cover the assigned slot and fit within the supplied horizon. Categories are Existing commitment, Judge or speaker unavailable, Overlapping responsibility, Accessibility or logistics, and Other. Notes are optional and limited to 200 characters. Avoid personal details.

The relay serializes the report into the existing action argument prefixed with `report:`. External reports always require organizer review, even for judges. The other supported actions are `accept` for explicit acknowledgment and `failed` for delivery failure. The legacy `reject` action returns invalid. The callback cannot set a role, approve, override or commit. Serverpod checks the exact assignment token, revision and active window. Duplicate or stale responses cannot trigger another revision.

## Verification scope

The local check.cjs harness evaluates the exported Switch and Code nodes. Integration mode connects the Serverpod tests to a loopback HTTP service and deliberately returns HTTP 503 for a selected authorized constraint. This checks routing and fallback independently of a live n8n installation. It does not validate hosted credentials, workflow import or external delivery.
