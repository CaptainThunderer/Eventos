part of 'main.dart';

extension _Operations on _DeskState {
  String when(Data d, int slot) => time(d['start'] + slot * 900000);

  Future<String?> prompt(
    String heading,
    String explanation,
    String field,
    String action, {
    String initial = '',
    int limit = 200,
  }) async {
    var value = initial;
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(heading),
        content: SizedBox(
          width: 380,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(explanation),
              gap,
              if (field.isNotEmpty)
                TextFormField(
                  initialValue: initial,
                  onChanged: (s) => value = s,
                  maxLength: limit,
                  maxLines: 3,
                  minLines: 1,
                  decoration: InputDecoration(labelText: field),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, value.trim()),
            child: Text(action),
          ),
        ],
      ),
    );
  }

  Future<void> editTask(Data d, Data t) async {
    final choices = d['people'] as List;
    final i = t['index'] as int;
    final live = choices[i]['live'] as int;
    final horizon = d['horizon'] as int;
    final input = <String, dynamic>{
      ...t,
      'requires': List<int>.from(t['requires']),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          Widget select(
            String name,
            String key,
            Iterable<int> values,
            String Function(int) display,
          ) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label(name),
              DropdownButton<int>(
                isExpanded: true,
                value: input[key] ?? -1,
                items: [
                  for (final val in values)
                    DropdownMenuItem(
                      value: val,
                      child: Text(
                        display(val),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => update(() => input[key] = v == -1 ? null : v),
              ),
              gap,
            ],
          );
          String clock(int slot) => when(d, slot);
          return AlertDialog(
            scrollable: true,
            title: const Text('Plan activity'),
            content: SizedBox(
              width: 440,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Official start · ${clock(live)}'),
                  gap,
                  TextFormField(
                    initialValue: t['title'],
                    maxLength: 70,
                    decoration: const InputDecoration(
                      labelText: 'Activity and task name',
                    ),
                    onChanged: (s) => input['title'] = s.trim(),
                  ),
                  if (t['recommended'] != null &&
                      t['recommended'] != t['staff'])
                    Text(
                      'Workload suggestion · ${choices[t["recommended"]]["name"]} has a lighter assignment load.',
                    ),
                  select(
                    'Responsible staff',
                    'staff',
                    List.generate(choices.length, (j) => j),
                    (j) =>
                        '${choices[j]["name"]} · ${d["workload"][j]} min assigned',
                  ),
                  select(
                    'Expected duration',
                    'minutes',
                    List.generate(15, (n) => n + 1),
                    (m) => '$m min',
                  ),
                  select('Priority', 'priority', [
                    1,
                    2,
                    3,
                  ], (p) => ['Normal', 'Important', 'Critical'][p - 1]),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: input['fixed'],
                    onChanged: (v) => update(() => input['fixed'] = v),
                    title: const Text('Lock official time'),
                    subtitle: const Text('Recovery must preserve this start.'),
                  ),
                  if (!input['fixed']) ...[
                    select(
                      'Earliest start',
                      'first',
                      List.generate(live + 1, (n) => n),
                      clock,
                    ),
                    select('Latest start', 'last', [
                      for (int n = live; n < horizon; n++) n,
                      99,
                    ], (n) => n == 99 ? 'End of recovery window' : clock(n)),
                    select('Preferred start', 'preferred', [
                      -1,
                      ...List.generate(horizon, (n) => n),
                    ], (n) => n == -1 ? 'No preference' : clock(n)),
                  ],
                  if (i > 0) label('Required before starting'),
                  for (int j = 0; j < i; j++)
                    if (choices[j]['live'] < live)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(d['tasks'][j]['title']),
                        value: input['requires'].contains(j),
                        onChanged: (v) => update(() {
                          if (v == true) {
                            input['requires'].add(j);
                          } else {
                            input['requires'].remove(j);
                          }
                        }),
                      ),
                  const Text(
                    'Changes to protection and staffing are recorded in the decision history.',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save activity'),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true && mounted) {
      await send(
        'configureTask',
        value: i,
        detail: jsonEncode(input),
        version: d['version'],
      );
    }
  }

  Future<void> reportIssue(Data d, Data t, bool delay) async {
    var text = '';
    var units = 1, subject = '', resource = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          scrollable: true,
          title: Text(delay ? 'Report a delay' : 'Report a blocker'),
          content: SizedBox(
            width: 370,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t['title']),
                gap,
                TextField(
                  onChanged: (v) => text = v.trim(),
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 300,
                  decoration: const InputDecoration(
                    labelText: 'What happened?',
                    helperText: 'Keep personal details out of the report.',
                    helperMaxLines: 2,
                  ),
                ),
                TextField(
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Location or resource',
                    hintText: 'e.g. Main stage',
                  ),
                  onChanged: (v) => resource = v.trim(),
                ),
                TextField(
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Issue to share with staff',
                    hintText: 'e.g. Audio outage',
                  ),
                  onChanged: (v) => subject = v.trim(),
                ),
                label('Estimated time affected'),
                DropdownButton<int>(
                  isExpanded: true,
                  value: units,
                  items: [
                    for (
                      int n = 1;
                      n <= d['horizon'] - d['people'][t['index']]['live'];
                      n++
                    )
                      DropdownMenuItem(
                        value: n,
                        child: Text('${15 * n} minutes'),
                      ),
                  ],
                  onChanged: (v) => update(() => units = v!),
                ),
                const Text(
                  'This pauses the task for review. Only an organizer can authorize a new time.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Report issue'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || ok != true) return;
    if (text.isEmpty) {
      message('Describe the issue before reporting it.');
      return;
    }
    await send(
      delay ? 'delayTask' : 'blockTask',
      value: t['index'],
      version: d['version'],
      detail: jsonEncode({
        'note': text,
        'delay': units,
        if (subject.isNotEmpty) 'subject': subject,
        if (resource.isNotEmpty) 'resource': resource,
        'revision': t['revision'],
      }),
    );
  }

  Widget taskCard(Data d, Data t) {
    final i = t['index'] as int, p = d['people'][i], state = t['status'];
    final owner = d['owner'] as bool;
    final canWork = t['assigned'] && !p['disrupted'];
    final disrupted =
        ['blocked', 'requires review'].contains(state) || p['disrupted'];
    final complete = state == 'completed';
    return panel([
      Row(
        children: [
          Expanded(
            child: label(
              'Activity ${i + 1}  /  ${['Normal', 'Important', 'Critical'][t["priority"] - 1]}',
            ),
          ),
          if (t['fixed'])
            const Icon(
              Icons.lock_outline_rounded,
              semanticLabel: 'Protected activity',
            ),
          if (owner &&
              !complete &&
              state != 'in progress' &&
              ['scheduled', 'committed', 'intervention'].contains(d['phase']))
            IconButton(
              tooltip: 'Edit task',
              onPressed: () => editTask(d, t),
              icon: const Icon(Icons.tune_rounded),
            ),
        ],
      ),
      Text(t['title'], style: title.copyWith(fontSize: 23)),
      gap,
      Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: disrupted ? caution : wash,
              border: Border.all(color: ink),
            ),
            child: Text(
              p['disrupted'] ? 'Disrupted' : state,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Text(t['staffName']),
        ],
      ),
      gap,
      Text('Official   ${time(t["planned"])}  ·  ${t["minutes"]} min'),
      Text(
        'Due   ${time(t["due"])}',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      if (t['fixed'])
        const Text('Protected start', style: TextStyle(color: ink)),
      if (t['first'] != 0 || t['last'] != 99)
        Text(
          'Allowed starts   ${when(d, t["first"])} – ${when(d, t["last"] == 99 ? d["horizon"] - 1 : t["last"])}',
        ),
      if (t['dependencies'].isNotEmpty)
        Text('Requires   ${t["dependencies"].join(", ")}'),
      if (t['notice'] != null && state == 'ready') Text(t['notice']),
      if (t['started'] != null) Text('Started   ${time(t["started"])}'),
      if (complete) Text('Finished   ${time(t["finished"])}'),
      if (p['offer'] != null)
        Text(
          'Proposed   ${when(d, p["offer"])}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      if (canWork && !complete && !disrupted) ...[
        gap,
        if (['ready', 'in progress'].contains(state))
          button(
            state == 'ready' ? 'Start task' : 'Mark completed',
            () => send(
              state == 'ready' ? 'startTask' : 'finishTask',
              value: i,
              detail: jsonEncode({'revision': t['revision']}),
              version: d['version'],
            ),
          ),
        if (['scheduled', 'committed'].contains(d['phase']))
          Wrap(
            children: [
              TextButton(
                onPressed: () => reportIssue(d, t, true),
                child: const Text('Report delay'),
              ),
              TextButton(
                onPressed: () => reportIssue(d, t, false),
                child: const Text(
                  'Report blocker',
                  style: TextStyle(color: alert),
                ),
              ),
            ],
          ),
      ],
      if (owner && t['options'].isNotEmpty)
        ExpansionTile(
          title: const Text('Other feasible starts'),
          tilePadding: EdgeInsets.zero,
          children: [
            for (final s in t['options'])
              ListTile(
                title: Text(when(d, s)),
                trailing: const Icon(Icons.arrow_forward),
                onTap: () async {
                  if (await prompt(
                            'Revise this proposal?',
                            'Create a new draft with this start. Prior acknowledgments may need renewal.',
                            '',
                            'Create draft',
                          ) !=
                          null &&
                      mounted) {
                    await send(
                      'alternative',
                      version: d['version'],
                      value: i,
                      detail: '$s',
                    );
                  }
                },
              ),
          ],
        ),
      if (owner &&
          p['disrupted'] &&
          d['phase'] == 'intervention' &&
          d['version'] < 3)
        DropdownButton<int>(
          isExpanded: true,
          hint: const Text('Validate another start'),
          items: [
            for (int n = 0; n < d['horizon']; n++)
              DropdownMenuItem(value: n, child: Text(when(d, n))),
          ],
          onChanged: (s) => send(
            'alternative',
            version: d['version'],
            value: i,
            detail: '$s',
          ),
        ),
    ]);
  }

  Widget incidentCard(Data d, Data issue) {
    final t = d['tasks'][issue['index']], advice = issue['advice'];
    return panel([
      label('${issue["kind"]} · ${issue["outcome"]}', color: alert),
      gap,
      Text(t['title'], style: title.copyWith(fontSize: 22)),
      Text(time(issue['at'])),
      gap,
      if (issue['score'] != null) ...[
        Text(
          'PRIORITY ${issue['score']} / 100  ·  ${issue['unique']} reporters  ·  ${issue['total']} reports',
          style: mono,
        ),
        Text(
          '${issue['resource'] ?? "Event room"} · ${issue['subject'] ?? issue["kind"]}',
        ),
        if (d['owner'] && issue['outcome'] == 'review') ...[
          Wrap(
            spacing: 5,
            children: [
              for (int level = 1; level <= 3; level++)
                ChoiceChip(
                  label: Text(['Low', 'Medium', 'High'][level - 1]),
                  selected: (issue['severity'] ?? 1) == level,
                  onSelected: issue['emergency'] == true
                      ? null
                      : (_) => send(
                          'verifySeverity',
                          value: issue['id'],
                          detail: '$level',
                          version: d['version'],
                        ),
                ),
            ],
          ),
          if (issue['emergency'] != true)
            TextButton(
              onPressed: () async {
                final why = await prompt(
                  'Urgent escalation',
                  'Record the reason for overriding the normal queue.',
                  'Reason',
                  'Escalate',
                );
                if (why != null && mounted) {
                  await send(
                    'emergency',
                    value: issue['id'],
                    detail: why,
                    version: d['version'],
                  );
                }
              },
              child: const Text('Escalate emergency'),
            ),
          if (issue['sources'] != null)
            ExpansionTile(
              title: const Text('Reporter evidence'),
              children: [
                for (final source in issue['sources'])
                  ListTile(
                    title: Text(source['note']),
                    subtitle: Text(time(source['at'])),
                  ),
              ],
            ),
        ],
      ],
      Text(issue['note']),
      Text('Reported impact   ${(issue["until"] - issue["slot"]) * 15} min'),
      if (issue['impact'].isNotEmpty)
        Text(
          'Downstream   ${issue["impact"].map((j) => d["tasks"][j]["title"]).join(", ")}',
        ),
      if (issue['decision'] != null) Text('Decision   ${issue["decision"]}'),
      if (issue['cause'] != null)
        Text('Confirmed cause · ${issue["cause"]}')
      else if (d['owner'])
        TextButton(
          onPressed: () async {
            final reason = await prompt(
              'Confirm a cause',
              'Record verified information only. Leave unknown causes blank.',
              'Confirmed cause',
              'Record cause',
            );
            if (mounted && reason != null && reason.isNotEmpty) {
              await send(
                'confirmCause',
                value: issue['id'],
                version: d['version'],
                detail: reason,
              );
            }
          },
          child: const Text('Record verified cause'),
        ),
      if (d['owner'] && issue['outcome'] == 'review') ...[
        gap,
        if (advice != null) ...[
          label('AI suggestion · verify before acting'),
          Text('Resource   ${advice["resource"]}'),
          Text(
            advice['candidate'] == -1
                ? 'No feasible start found'
                : 'Suggested   ${when(d, advice["candidate"])}',
          ),
          Text(advice['explanation']),
          Text(advice['recommendation']),
          if (advice['candidate'] >= 0)
            button('Validate and use suggestion', () async {
              final text = await prompt(
                'Authorize this constraint?',
                'Block the reported window and validate the suggested time again. The result is a draft.',
                'Decision reason',
                'Create draft',
              );
              if (mounted && text != null && text.isNotEmpty) {
                await send(
                  'useCandidate',
                  value: issue['id'],
                  version: d['version'],
                  detail: text,
                );
              }
            }),
          gap,
        ] else if (d['aiEnabled'] == true)
          OutlinedButton(
            onPressed: busy
                ? null
                : () async {
                    if (await prompt(
                              'Request AI interpretation?',
                              'Send this incident description and activity constraints to the configured AI service. Check for private details first. No schedule will change.',
                              '',
                              'Analyze',
                            ) !=
                            null &&
                        mounted) {
                      await send(
                        'advise',
                        value: issue['id'],
                        version: d['version'],
                      );
                    }
                  },
            child: const Text('Analyze with AI'),
          )
        else
          const Text('AI offline · Deterministic recovery available.'),
        gap,
        for (final recover in [true, false])
          OutlinedButton(
            onPressed: busy
                ? null
                : () async {
                    final text = await prompt(
                      recover ? 'Authorize recovery?' : 'Release this task?',
                      recover
                          ? 'Block the reported time and calculate a draft for review. The official schedule will not change until commit.'
                          : 'Return this task to the current schedule. Confirm the blocker has cleared.',
                      'Verified decision reason',
                      recover ? 'Authorize' : 'Resume',
                    );
                    if (text != null && mounted) {
                      if (text.isEmpty) {
                        message('A reason is required.');
                        return;
                      }
                      await send(
                        recover ? 'recoverTask' : 'resumeTask',
                        value: issue['id'],
                        detail: text,
                        version: d['version'],
                      );
                    }
                  },
            child: Text(recover ? 'Authorize recovery' : 'Resume current task'),
          ),
      ],
    ]);
  }

  Widget clientPanel(Data d) {
    final previous = (d['communications'] as List)
        .where((m) => m['version'] == d['version'])
        .firstOrNull;
    final retry = previous?['status'] == 'failed';
    return panel([
      label('Client updates'),
      gap,
      Text(d['clientEmail'] ?? 'Off · No client email configured'),
      TextButton(
        onPressed: () async {
          final email = await prompt(
            'Client communication',
            'Provide the authorized recipient. Leave blank to opt out. Each email requires your separate approval.',
            'Client email',
            'Save preference',
            initial: d['clientEmail'] ?? '',
          );
          if (mounted && email != null) {
            await send(
              'clientPreference',
              detail: email,
              version: d['version'],
            );
          }
        },
        child: const Text('Edit preference'),
      ),
      if (!d['operationsEnabled'])
        const Text('Email workflow offline · Sending disabled.'),
      if (d['clientCopy'] == null || d['clientCopy'] == '')
        const Text(
          'An official schedule with activities is required. Proposals cannot be sent.',
        ),
      if (d['clientEmail'] == null)
        const Text('Configure a recipient before approval.'),
      if (d['clientCopy'] != null && d['clientCopy'] != '') ...[
        label('Official update preview'),
        Text(d['clientCopy']),
        gap,
        if (d['operationsEnabled'] &&
            d['clientEmail'] != null &&
            (previous == null || retry))
          button(retry ? 'Review and retry' : 'Review and send', () async {
            if (await prompt(
                      'Approve email?',
                      'To ${d["clientEmail"]}\n\n${d["clientCopy"]}',
                      '',
                      'Send approved update',
                    ) !=
                    null &&
                mounted) {
              await send(
                'email',
                version: d['version'],
                detail: jsonEncode({
                  'recipient': d['clientEmail'],
                  if (retry) 'retry': true,
                  'text': d['clientCopy'],
                }),
              );
            }
          }),
      ],
      for (final m in d['communications'])
        Text(
          'Revision ${m["version"]} · ${m["status"].replaceAll("_", " ")} · ${time(m["at"])} ${m["failure"] ?? ""}',
        ),
      if (previous != null)
        const Text(
          'Provider acceptance does not confirm inbox delivery. Failed attempts can retry unchanged within 23 hours.',
        ),
    ]);
  }

  List<Widget> analysisCards(Data d) {
    final Data? r = d['performance'];
    return [
      if (d['finishedAt'] == null) clientPanel(d),
      panel([
        label('Event review'),
        if (r?['editorial'] == null)
          Text(
            'Report calculated from event records. Gemini · ${d["geminiStatus"] ?? "Unavailable"}.',
          ),
        gap,
        Text(
          r == null ? 'Operational report' : 'Snapshot · ${time(r["at"])}',
          style: title,
        ),
        gap,
        if (d['finishedAt'] == null)
          button(
            r == null ? 'Generate report' : 'Refresh report',
            () => send('performance', version: d['version']),
          ),
        if (d['finishedAt'] == null &&
            d['tasks'].every((t) => t['status'] == 'completed'))
          OutlinedButton(
            onPressed: () async {
              if (await prompt(
                        'Complete this event?',
                        'Save the final report, close invitations and make operational records read-only.',
                        '',
                        'Complete event',
                      ) !=
                      null &&
                  mounted) {
                await send('finishEvent', version: d['version']);
              }
            },
            child: const Text('Complete event'),
          ),
        if (d['finishedAt'] == null && d['aiEnabled'] == true && r != null)
          TextButton(
            onPressed: busy
                ? null
                : () async {
                    if (await prompt(
                              'Prioritize this report?',
                              'Share aggregate counts and standard recommendations with the configured AI. It can prioritize a finding and select an email style. Nothing will be sent to clients.',
                              '',
                              'Prioritize',
                            ) !=
                            null &&
                        mounted) {
                      await send(
                        'prioritize',
                        version: d['version'],
                        value: r['at'],
                      );
                    }
                  },
            child: const Text('Prioritize with AI'),
          ),
        if (r?['editorial'] != null) ...[
          gap,
          label('AI-selected focus'),
          Text(r!['editorial']['finding']),
          if (r['editorial']['priority'] != null)
            Text('Recommendation · ${r["editorial"]["priority"]}'),
        ],
      ], tint: wash),
      if (r != null) ...[
        panel([
          label('Observed results'),
          gap,
          Text(
            '${r["completed"]} of ${r["activities"]} completed',
            style: title,
          ),
          gap,
          for (final entry in <String, Object>{
            'Planned duration': '${r["plannedMinutes"]} min',
            'Actual duration': r['actualMinutes'] == null
                ? 'Incomplete'
                : '${r["actualMinutes"]} min',
            'Unresolved tasks': r['unresolved'],
            'Late completions': r['late'],
            'Recorded delay': '${r["delay"]} min',
            'Changed assignments': r['changes'],
            'Recovery proposals': r['attempts'],
            'Latest recovery': r['latency'] == null
                ? d['phase'] == 'draft'
                      ? 'Proposal awaiting approval'
                      : d['phase'] == 'open'
                      ? 'Awaiting responses'
                      : 'No committed recovery'
                : '${r["latency"]} s',
            'Failed communications': r['failures'],
            'Unresolved incidents': r['openIssues'],
          }.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(child: Text(entry.key)),
                  Text(
                    '${entry.value}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          if (r['review'] != null) Text('Workflow · ${r["review"]}'),
        ]),
        panel([
          label('Incident timeline'),
          gap,
          if (r['timeline'].isEmpty)
            const Text('No operational incidents recorded.'),
          for (final e in r['timeline']) ...[
            Text(
              '${time(e["at"])} · ${e["activity"]} · ${e["outcome"]}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text('Staff observation · ${e["note"]}'),
            Text('Confirmed cause · ${e["cause"] ?? "Not recorded"}'),
            if (e['impact'].isNotEmpty)
              Text(
                'Affected · ${e["impact"].map((i) => d["tasks"][i]["title"]).join(", ")}',
              ),
            if (e['decision'] != null)
              Text('Organizer decision · ${e["decision"]}'),
            if (e['advice'] != null)
              Text('AI hypothesis · ${e["advice"]["explanation"]}'),
            gap,
          ],
          for (final e in r['decisions'])
            Text(
              '${time(e["at"])} · ${e["kind"].replaceAll("_", " ")} · Revision ${e["version"]}',
            ),
        ]),
        panel([
          label('Recommendations'),
          gap,
          if (r['recommendations'].isEmpty)
            const Text('No improvement flags in the current records.'),
          for (final line in r['recommendations']) Text('•  $line'),
          for (final incident in r['timeline'])
            if (incident['advice'] != null)
              Text('AI suggestion · ${incident["advice"]["recommendation"]}'),
        ], tint: wash),
      ],
    ];
  }

  List<Widget> dashboard(Data d, bool desktop) {
    final owner = d['owner'] as bool;
    final tasks = (d['tasks'] as List? ?? [])
        .where((t) => owner || t['assigned'])
        .toList();
    final done = tasks.where((t) => t['status'] == 'completed').length;
    final issues = d['incidents'] as List? ?? [];
    final alerts =
        issues.where((i) => i['outcome'] == 'review').length +
        (d['reports'] as List).where((r) => r['status'] == 'review').length;
    final tabs = [
      owner ? 'Tasks' : 'My tasks',
      'Timeline',
      'Issues',
      if (owner) 'Report',
    ];
    final wide = desktop && owner;
    return [
      if (section != 1)
        panel([
          label('Event #$id    /    ${owner ? "Organizer" : "Staff"}'),
          gap,
          Masthead(d['name'], urgent: alerts > 0),
          gap,
          Text(
            '$done of ${tasks.length} tasks complete    ·    ${d['official'] == 0 ? 'Original schedule' : 'Official revision ${d["official"]}'}',
          ),
          gap,
          ClipRRect(
            borderRadius: BorderRadius.zero,
            child: TweenAnimationBuilder<double>(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 250),
              tween: Tween(end: tasks.isEmpty ? 0.0 : done / tasks.length),
              builder: (context, v, _) =>
                  LinearProgressIndicator(value: v, minHeight: 8),
            ),
          ),
          if (d['phase'] != 'scheduled')
            Text('Recovery Revision ${d["version"]} · ${d["phase"]}'),
        ], tint: wash),
      if (!desktop)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (j, item) in tabs.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selected: section == j,
                    showCheckmark: false,
                    shape: const RoundedRectangleBorder(),
                    side: BorderSide.none,
                    selectedColor: ink,
                    backgroundColor: wash,
                    labelStyle: TextStyle(
                      color: section == j ? Colors.white : ink,
                      fontWeight: FontWeight.w600,
                    ),
                    label: Text(
                      j == 2 && alerts > 0 ? 'Issues ($alerts)' : item,
                    ),
                    onSelected: (_) => switchSection(j),
                  ),
                ),
            ],
          ),
        ),
      gap,
      if (section != 1 && d['problem'] != null)
        panel([
          label('Manual review', color: alert),
          Text(d['problem']),
        ], tint: caution),
      if (section == 0) ...[
        if (alerts > 0 || d['phase'] == 'open' || d['phase'] == 'draft')
          panel([
            const Masthead('Needs attention', urgent: true),
            gap,
            if (issues.isNotEmpty && issues.first['outcome'] == 'review')
              Text(
                'Top priority  /  ${issues.first['subject'] ?? issues.first['kind']}  ·  ${issues.first['score'] ?? ''}',
                style: mono,
              ),
            Text('$alerts open reviews · Recovery ${d["phase"]}'),
            TextButton(
              onPressed: () => switchSection(
                issues.any((e) => e['outcome'] == 'review') ? 2 : 1,
              ),
              child: const Text('Review next action'),
            ),
          ], tint: caution),
        if (tasks.isEmpty)
          panel([
            const Text('No tasks assigned. Check Timeline for your schedule.'),
          ]),
        if (wide)
          LayoutBuilder(
            builder: (ctx, box) => Wrap(
              spacing: 18,
              children: [
                for (final t in tasks)
                  SizedBox(
                    width: (box.maxWidth - 18) / 2,
                    child: taskCard(d, t),
                  ),
              ],
            ),
          )
        else
          for (final t in tasks) taskCard(d, t),
        if (owner)
          panel([
            label('Staff workload'),
            if (d['phase'] == 'scheduled' && d['people'].length < 5)
              TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add activity'),
                onPressed: () async {
                  final contact = await prompt(
                    'Add activity',
                    'Append one 15-minute booking, then edit the task and assign staff.',
                    'New assignment contact',
                    'Add',
                  );
                  if (mounted && contact != null && contact.isNotEmpty) {
                    await send(
                      'appendActivity',
                      version: d['version'],
                      value: d['people'].length,
                      detail: contact,
                    );
                  }
                },
              ),
            gap,
            Table(
              columnWidths: const {
                0: FlexColumnWidth(3),
                1: FlexColumnWidth(3),
                2: FlexColumnWidth(2),
              },
              border: const TableBorder(
                horizontalInside: BorderSide(color: muted),
              ),
              children: [
                for (final (i, p) in (d['people'] as List).indexed)
                  TableRow(
                    children: [
                      for (final text in [
                        p['name'],
                        p['inactive'] == true ? 'Inactive' : p['role'],
                        '${d["workload"][i]} min',
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: 3,
                          ),
                          child: Text(text),
                        ),
                    ],
                  ),
              ],
            ),
            gap,
            TextButton(
              onPressed: () => switchSection(1),
              child: const Text('Invitations, roles and timeline'),
            ),
          ], tint: wash),
      ] else if (section == 1)
        ...event(d)
      else if (section == 2) ...[
        if (owner && d['incidentPolicy'] != null)
          panel([
            label('Incident reporting'),
            Text(
              'Gemini · ${d['geminiStatus'] ?? 'Unavailable'}. Priority and scheduling use event rules.',
            ),
            TextButton(
              onPressed: () async {
                final input = await prompt(
                  'Time between reports',
                  'Each staff member can submit one new incident in this interval. Task updates and approvals are unaffected.',
                  'Seconds (1–3600)',
                  'Save',
                  initial: d['incidentPolicy']['cooldown'].toString(),
                );
                if (input == null || !mounted) return;
                final seconds = int.tryParse(input);
                if (seconds == null || seconds < 1 || seconds > 3600) {
                  message('Choose 1–3600 seconds.');
                  return;
                }
                await send(
                  'incidentPolicy',
                  version: d['version'],
                  detail: jsonEncode({
                    ...d['incidentPolicy'],
                    'cooldown': seconds,
                  }),
                );
              },
              child: Text(
                'Report interval · ${d["incidentPolicy"]["cooldown"]} seconds',
              ),
            ),
          ]),
        if (issues.isEmpty && d['reports'].isEmpty)
          panel([
            label('No open issues'),
            gap,
            const Text(
              'Report a blocker from a task or a time conflict from the timeline.',
            ),
          ]),
        for (final observation in d['observations'] ?? [])
          if (!owner)
            panel([
              label('Related issue · ${observation["resource"]}'),
              Text(observation['subject']),
              TextButton(
                onPressed: () async {
                  final note = await prompt(
                    'Add observation',
                    'Your note goes to the organizer for review.',
                    'What did you see?',
                    'Send observation',
                  );
                  if (mounted && note != null && note.isNotEmpty) {
                    await send(
                      'observe',
                      value: observation['index'],
                      version: d['version'],
                      detail: jsonEncode({
                        ...observation,
                        'incident': observation['id'],
                        'note': note,
                        'delay': 1,
                        'revision':
                            d['tasks'][observation['index']]['revision'],
                      }),
                    );
                  }
                },
                child: const Text('I observed this too'),
              ),
            ]),
        for (final issue in issues) incidentCard(d, issue),
        for (final r in d['reports'].reversed)
          requestPanel(d, r, (s) => when(d, s)),
      ] else if (owner)
        ...analysisCards(d),
    ];
  }
}
