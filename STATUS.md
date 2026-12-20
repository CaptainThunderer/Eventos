# EVENTOS status · 20 December 2026

Work is on `review/eventos-operations`. The local web app is served by Serverpod at [localhost:8082](http://localhost:8082/), with the API on port 8180. Development data stays in the original PostgreSQL database.

## What works locally

- Sign in with a username and password. The entry choice grants no role. Existing password users can enter their original email. For an older code-only account, select **Link an existing email-code account**. Linking requires proof through the original address. An optional contact email is unverified.
- Create a private organization, host multiple events and filter history. Each organization has one owner. Employees join individual events. New events support independent activities and optional many-to-many staffing. The planner checks conflicts within one event. Existing slot-based events retain their original workflow.
- **Join an event** accepts a shared code or a private seat invitation. Shared codes open pending requests. Review the applicant and role under **Timeline** before approving. Rotating or revoking a code clears pending requests. Older events can generate a code there.
- Assign tasks and update names, roles and availability. A time block that affects the schedule goes through recovery approval. Deactivation requires all linked work to be finished. **Report → Complete event** saves the final review and makes operational records read-only.
- For original slot-based events, incident priority uses distinct reporters, severity, dependency impact, urgency and operational impact. The default interval is 120 seconds per person per event. Only the organizer can change severity, escalate an emergency or change the interval.

## Verification and remaining setup

The [review workflow](https://github.com/gorgeousChampion/Eventos/actions/workflows/verify.yml) checks formatting, analysis, server tests, Flutter tests and offline workflow contracts. Widget tests exercise five target sizes plus a narrow phone. Session restoration uses a local test service. The runner has no connected Flutter driver. Live browser interaction and deployed-session verification remain outstanding.

1. **Gemini** — Live calls from local Serverpod using synthetic PostgreSQL records passed with gemini-3.1-flash-lite. The correlated incident took 1,526 ms and referenced report 0. The completed event review took 1,110 ms and referenced the single recorded activity. The incident panel records model, timing, evidence references, validation and fallback. A process status alone does not verify a Cloud execution.
2. **n8n** — Recovery returned HTTP 200 and the expected decision. The combined live test verified the recovery receipt, organizer confirmation, two distinct reporters, staff acknowledgment and publication. Operations returned HTTP 403 with the configured header. Check the Header Auth binding in [the setup instructions](n8n/README.md). The local Operations export now supports activity indexes through 99. Preserve existing credentials and verified sender settings when updating the hosted validator.
3. **Email** — A real approved test returned failed. No Resend acceptance or delivery has been verified. Only an unchanged failed update can retry, using the original idempotency key within 23 hours.
4. **Cloud** — The existing project ID is eventos. GitHub did not list SERVERPOD_CLOUD_TOKEN. Set this repository Actions secret before dispatching Deploy to Serverpod Cloud on the reviewed branch. Keep existing Cloud passwords and verify Gemini, workflow receipts and the deployed release independently.

## Flexible event walkthrough

Host a private BGMI event using the custom roster field, for example `Kai | Referee, Zoe | Network technician`. On Activities, create a match, assign both people and add a later protected ceremony. Staff can report a disruption. An organizer must authorize a staff report before it constrains the schedule. A running activity requires an explicit pause to preserve elapsed work. Resolve unknown windows before rescheduling. Review proposals, collect acknowledgments and publish. An organizer exception requires a reason and cannot bypass scheduling checks.

Use Incidents to interpret reports and confirm related evidence. The priority score counts 10 per distinct reporter, 10 per affected unfinished activity and 30 for an unknown duration, capped at 100. The Report tab contains the client approval flow and audit history. Complete the event after finishing or cancelling work, then use Incidents for post-event interpretation. The planner preserves unaffected reservations and searches forward for up to seven days. Manual intervention can be necessary even if a broader rearrangement would work.

The exported stakeholder notification route returns a queue decision only. A failed handoff can mark delivery failed. No inbox delivery receipt is implied by a successful queue response. New timeline acknowledgments happen in the app.

The timeline lives in the locked RecoveryEvent JSON. No schema change, data reset or bulk conversion was needed. A read-only development check found 13 existing records with readable roster and revision fields.

Keep credentials out of Git, screenshots and chat. The [Anton font license](eventos_flutter/assets/fonts/Anton-OFL.txt) accompanies the bundled font.
