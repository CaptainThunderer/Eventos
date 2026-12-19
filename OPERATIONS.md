# EVENTOS · Jury walkthrough

EVENTOS has two operational views. The event owner has the organizer workspace. Invited accounts have a staff workspace. An organizer can also claim their own assignment. Clients receive approved updates by email only.

## Run the protected schedule scenario

Use the standalone Serverpod runner and VS Code project. The local API remains on port 8180. No App Studio dependency is required.

1. Create a future event with three contacts. Under **Tasks**, edit the activities in booking order. Name them **Set up**, **Welcome** and **Ceremony**. Select Set up as a prerequisite of Welcome. Lock Ceremony at its original time. Give the contacts their private invitations from **Timeline**. Each invitation binds an assignment to a signed-in account.
2. Staff assigned to Set up choose **Report delay** and enter “The room is occupied for the first 15 minutes.” Select 15 minutes. The task pauses. Welcome is still waiting for setup. The schedule has not changed.
3. In **Issues**, review the staff observation, estimated impact and downstream activities. Record a cause only after verification. Where enabled, **Analyze with AI** sends the description and relevant activity constraints after organizer consent. A model suggestion can be selected for validation. Without a provider use **Authorize recovery**. Enter the verified decision reason.
4. In **Timeline**, compare the official and proposed starts. For an event beginning at 10:00, the standard solver moves Set up to 10:15, keeps Ceremony at 10:30 and places Welcome at 10:45. No protected slot is overwritten. Other feasible starts can be reviewed in Tasks. Approve circulation and have the affected accounts acknowledge their offers. Only the organizer can **Approve & commit schedule**.
5. In the staff view, start and complete Set up. Welcome becomes ready when all its prerequisites have completed. The organizer sees updated progress. Complete the remaining tasks. In **Report**, generate the operational snapshot. Look for the incident, approved recovery, changed assignments, recorded late finishes and outstanding work.
6. A client update is optional. Save only an authorized email address. Review the exact public text before approving it. Delivery requires the configured operations workflow and a sender account. Leaving the address blank opts out.

For an infeasibility example, lock Set up before reporting its unavailability. The solver reports the conflict and displays a partial preview where possible. Partial previews cannot be committed. An organizer can separately edit protection under Tasks and validate another start. Changes are audited. For the original acknowledgment and denial scenario see [the policy demo](DEMO.md).

## Model and decision boundaries

- The event remains a single locked PostgreSQL row. Existing events default to one ready task per booking. No table migration or database reset is required. Each event supports two to five bookings in one room. Organizers can append activities before the event starts. Expected durations of 1–15 minutes fit in 15-minute exclusive reservations.
- Staff responsibility defaults to the booking contact. Reassigning execution does not transfer the contact's schedule acknowledgment or invitation. Suggestions rank claimed, available staff by total minutes and prefer continuity. Staff assignment is an organizer decision.
- Dependencies point to earlier bookings only and must respect the current official order. This excludes cycles. A task needs all prerequisites completed before starting. Actual execution is reported manually. The app does not infer completion from elapsed time.
- Closed slots, authorized availability, fixed starts, start windows, completed or active bookings, prerequisite order and room exclusivity constrain proposals and commit. The solver ranks viable options using priority-weighted squared positive delay, preferred timing, assignment change and a strong acknowledgment-change penalty. A directed repair may try only the affected assignment first. There is no global optimality claim.
- A staff blocker pauses work and opens a review. It cannot authorize a schedule change. An organizer may resume work or approve the affected interval. The bounded planner escalates after three proposals. Review, edits, AI advice, circulation, commit and workflow outcomes are distinct events.
- Actual duration runs from first reported start to last finish only when all tasks are complete. Delay sums positive minutes after each original planned finish, rounded up per completed task. Recovery latency is for the latest committed recovery. Missing observations stay unavailable. Historical changes made before task telemetry was added cannot be reconstructed. Refresh the snapshot after changes.

## Optional integrations

Configure secrets on the server or in the integration provider. Never add them to Flutter assets, workflow exports or version control.

| Setting | Purpose |
| --- | --- |
| `geminiApiKey` in Serverpod passwords | Optional Gemini 3.1 Flash-Lite via generateContent |
| EVENTOS_N8N_KEY | Header credential shared with the outbound workflow webhooks |
| EVENTOS_N8N_URL | Original policy workflow URL |
| EVENTOS_OPERATIONS_URL | Lifecycle workflow URL |

In VS Code add `geminiApiKey` under `development:` in the ignored `eventos_server/config/passwords.yaml` and restart the standalone server. Keep keys out of Flutter and Git. Only enable for events permitted to send activity titles, incident notes and planning facts to Google. A missing key, rejected response or 12-second timeout leaves manual deterministic planning available. One retry is permitted on 429 or server errors.

The [Gemini structured output](https://ai.google.dev/gemini-api/docs/structured-output) schema requires activity, resource, from, until, candidate, explanation and recommendation. The server supplies the affected assignment, reported interval and enumerated feasible starts. The model interprets the description and suggests a resource and a choice. Unknown resources, altered intervals, invalid slots, extra keys and oversized text fail validation. The server rechecks the current record before using a candidate. Advice never grants permission. Reports can include suggestions from incident analysis. Metrics and client text are deterministic. The system does not ask a model to establish causation or send messages.

See [workflow setup](n8n/README.md) for both exports. The local harness runs the exported decision code and simulated provider outcomes. It is not a live n8n installation.

After generating a snapshot, **Prioritize with AI** optionally ranks an observed finding and a recommendation using aggregate data only. Serverpod rejects unknown fields, invalid choices and recommendations absent from the snapshot. The model can choose a brief or considerate style for the organizer's client update. The server renders the actual email from approved facts. If the recipient or rendered text changes after preview, the organizer must review it again.

## Cloud readiness

The repository includes a separate deployment workflow on the deploy branch or manual dispatch. Main runs Analyze and Format only. Deployment requires a provisioned Serverpod Cloud project, its matching eventos_server/scloud.yaml with build and generation hooks, and the SERVERPOD_CLOUD_TOKEN repository secret. Configure the provider settings in the hosted environment and update n8n callback URLs to the hosted API. Verify authentication, database migrations, webhook reachability, sender configuration and a test event before using the hosted service. No Cloud project or live provider was configured for this milestone.
