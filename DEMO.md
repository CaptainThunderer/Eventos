# EVENTOS · Policy-controlled recovery

For the full staff and organizer scenario, start with [the operations walkthrough](OPERATIONS.md). Invitations, availability confirmations, recovery decisions and the audit history are in **Timeline**.

## Prepare the event

Use the standalone Serverpod runner and the Flutter client in the VS Code workspace. The API remains on port 8180. The demonstration works locally. For the n8n path, connect the [workflow](n8n/README.md) first. Open screens refresh about every three seconds.

1. As organizer, create **Design finals** for tomorrow at 10:00 local time. Use **Team A, Team B, Team C** in that order. Save the event number.
2. Share each private invitation with its intended account. Each person uses **Open event** with their invitation. Use separate accounts or sign out and switch accounts. Reopen a claimed event with its number. Keep the teams in the Participant role.
3. The judge is unavailable for the first half hour. The organizer records this shared outage under **Report room or judge outage**, selects the first 30 minutes and chooses **Generate recovery**. A shared judge outage uses the same closed interval as a room outage. A delegated judge's personal report only affects that judge's own assignment.

## Approve a genuine conflict

| Assignment | Official v0 | Proposed v1 | Proposed v2 |
| --- | --- | --- | --- |
| Team A | 10:00 disrupted | 10:45 | 10:45 acknowledged |
| Team B | 10:15 disrupted | 11:00 | 11:30 |
| Team C | 10:30 | Unchanged | Unchanged |

1. The organizer chooses a 15-minute response window and **Approve & circulate**. Team C stays on the official schedule. The first two assignments stay disrupted.
2. Team A taps **Acknowledge assignment**. No new proposal is created.
3. Team B selects **Report scheduling conflict**, chooses **Existing commitment**, sets 11:00 through 11:30 and submits. The unavailable interval excludes its end. The dashboard shows **Conflict under review**. Both v1 reservations and the official revision remain unchanged.
4. Within five minutes the organizer checks the details and selects **Approve constraint**, entering “Verified overlap with another session.” The authorized interval excludes 11:00 and 11:15. The server requests a workflow decision, then calculates v2. Check the displayed engine. Only a matching workflow response shows n8n. Otherwise recovery is local.
5. Confirm Team A kept 10:45 and its acknowledgment. The organizer approves circulation of v2. Team B sees 11:30 and acknowledges. Only then does the organizer choose **Approve & commit schedule**.
6. All screens now show official v2 and recovery committed. Check **Decision history** for the authorization and commit. Expect one replan, one preserved acknowledgment, one repeat request, 120 added participant minutes in total and zero unresolved assignments.

## Deny a request

Create a second event with the same names and leave the official schedule in place. Team B reports an overlap for 10:15–10:30. The organizer selects **Deny request** and records “The overlapping session is optional.” Team B sees the decision and reason. Official v0 remains valid, no window is blocked and no proposal is generated. A participant attempting to authorize a constraint directly is refused by Serverpod.

## Check delegation and deadlines

Assign a signed-in stakeholder the Judge or Speaker role and enable **Delegate judge and speaker availability**. Their own report now authorizes an interval immediately. The resulting draft still needs organizer approval. With the switch off, the report goes to review. Coordinators can see and escalate event requests. They cannot approve, deny, change roles or commit.

Reports expire after five minutes or sooner at the response cutoff or start of the reported official assignment. Expiry never grants a constraint. After an acknowledgment timeout, holds release and the organizer can use a reasoned override if the offer is still feasible. Overrides cannot bypass a pending review, blocked time or past slot.

## Implementation boundaries

- Each event has one dedicated room, 2–5 assignments, 15-minute slots and two spare recovery slots beyond the original count plus closure length. Three proposal versions per event are allowed. No feasible plan or an exhausted limit requires manual coordination.
- The solver fixes unaffected bookings, excludes unavailable slots and minimizes squared positive delay with a change cost and a 10,000-point penalty for changing acknowledged offers. It uses stable slot order. There is no separate workload balancing model for this single-room scenario.
- Each assignment can report once per revision and target type. A superseding version closes outstanding reviews. New availability must be reported against the new version. There is no automatic preference-based rescheduling.
- RecoveryEvent.data contains the role, policy, reports and audit alongside the existing schedule. An approved report is the source of its active interval. Only its projected slots enter the existing blocked list. The existing expiry column tracks the earliest review or response deadline. No new table, migration or database reset is needed.
- Legacy rows default to participant authority with delegation off. Previously stored blocked slots, times and audit history remain in place. Historical restrictions are not reclassified automatically. Upgrade older clients to use the structured report and explicit final commit controls. Old reject requests cannot replan.
