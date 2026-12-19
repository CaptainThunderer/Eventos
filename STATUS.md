# EVENTOS status · 20 December 2026

Work is on `review/eventos-operations`. The local web app is served by Serverpod at [localhost:8082](http://localhost:8082/), with the API on port 8180. Development data stays in the original PostgreSQL database.

## What works locally

- Sign in with a username and password. The entry choice grants no role. Existing password users can enter their original email. For an older code-only account, select **Link an existing email-code account**. Linking requires proof through the original address. An optional contact email is unverified.
- Create a private organization, host multiple events and filter history. Each organization has one owner. Employees join individual events. Scheduling assumes an independent room and two to five bookings per event. Shared resources require manual coordination.
- **Join an event** accepts a shared code or a private seat invitation. Shared codes open pending requests. Review the applicant and role under **Timeline** before approving. Rotating or revoking a code clears pending requests. Older events can generate a code there.
- Assign tasks and update names, roles and availability. A time block that affects the schedule goes through recovery approval. Deactivation requires all linked work to be finished. **Report → Complete event** saves the final review and makes operational records read-only.
- Incident priority uses distinct reporters, severity, dependency impact, urgency and operational impact. The default interval is 120 seconds per person per event. Only the organizer can change severity, escalate an emergency or change the interval.

## Verification and remaining setup

The [review workflow](https://github.com/gorgeousChampion/Eventos/actions/workflows/verify.yml) checks formatting, analysis, server tests, Flutter tests and offline workflow contracts. Widget tests exercise five target sizes plus a narrow phone. Session restoration uses a local test service. The runner has no connected Flutter driver. Live browser interaction and deployed-session verification remain outstanding.

1. **Gemini** — The previous key returned `API_KEY_INVALID`. Obtain a replacement in [Google AI Studio](https://aistudio.google.com/apikey). In VS Code open the ignored `eventos_server/config/passwords.yaml` and replace only `geminiApiKey` under `development`. Alternatively, set the server environment variable `SERVERPOD_PASSWORD_geminiApiKey`. Restart the server to pick up the key. Use a project with an authorized free quota. The opt-in probe in `eventos_server/tool/check_gemini.dart` reads the environment variable and validates both an invented incident and an aggregate event review. Neither live request has passed yet.
2. **n8n** — Import and publish [recovery](n8n/eventos-recovery.json) and [operations](n8n/eventos-operations.json). Follow the [credential and callback instructions](n8n/README.md). Set the server's `EVENTOS_N8N_URL` and `EVENTOS_OPERATIONS_URL` to the corresponding production webhook URLs and `EVENTOS_N8N_KEY` to their shared Header Auth value. Use a distinct credential on the response webhook. Verify a real recovery and a task completion in n8n's execution history.
3. **Email** — For approved event messages, configure the n8n Resend credential and verified sender. Check a controlled inbox before claiming delivery. Password recovery stays unavailable until verified recovery destinations and a tested single-use reset flow are connected. A username or unverified contact address cannot reset a password.
4. **Cloud** — Supply an authorized Serverpod Cloud project and its `eventos_server/scloud.yaml`. In GitHub open **Settings → Secrets and variables → Actions → New repository secret** and save `SERVERPOD_CLOUD_TOKEN`. Configure production secrets on the server. The existing **Deploy to Serverpod Cloud** workflow can then target the reviewed branch. Confirm costs before deployment and verify the published URL in a fresh browser session. No Cloud deployment has been verified.

Keep credentials out of Git, screenshots and chat. The [Anton font license](eventos_flutter/assets/fonts/Anton-OFL.txt) accompanies the bundled font.
