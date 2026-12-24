part of 'main.dart';

extension _TimelineDesk on _DeskState {
  Future<void> timelineAction(Data d, String op, int i, [Data? fields]) => send(
    'timeline',
    value: i,
    version: d['version'],
    detail: jsonEncode({'op': op, ...?fields}),
  );

  Future<void> editTimeline(Data d, String op, int i, [Data? initial]) async {
    final x = <String, dynamic>{...?initial};
    final people = d['people'] as List, jobs = d['activities'] as List;
    final outage = op == 'outage', activity = op == 'activity';
    if (outage) x.addAll({'scope': 'Event', 'preset': 15});
    if (activity) {
      x['staff'] = [...?x['staff']];
      x['requires'] = [...?x['requires']];
      x['start'] ??= d['start'];
      x['fixed'] ??= false;
      x['equipment'] ??= '';
    }
    final submit = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          Widget field(String key, String name) => TextFormField(
            initialValue: x[key]?.toString(),
            decoration: InputDecoration(labelText: name),
            onChanged: (v) =>
                x[key] = key == 'minutes' ? int.tryParse(v) : v.trim(),
          );
          Widget choice(String key, String name, Map<dynamic, String> values) =>
              DropdownButtonFormField<dynamic>(
                key: ValueKey((key, x['scope'])),
                isExpanded: true,
                initialValue: x[key],
                decoration: InputDecoration(labelText: name),
                items: [
                  for (final e in values.entries)
                    DropdownMenuItem(
                      value: e.key,
                      child: Text(e.value, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => refresh(() {
                  x[key] = v;
                  if (key == 'scope') x.remove('target');
                }),
              );
          Widget stamp(String key, String name) => OutlinedButton.icon(
            icon: const Icon(Icons.calendar_month),
            label: Text(
              '$name · ${x[key] == null ? "Choose local date and time" : DateTime.fromMillisecondsSinceEpoch(x[key]).toString()}',
            ),
            onPressed: () async {
              final old = DateTime.fromMillisecondsSinceEpoch(
                x[key] ?? d['start'],
              );
              final date = await showDatePicker(
                context: ctx,
                initialDate: old,
                firstDate: DateTime(1970),
                lastDate: DateTime(2100),
              );
              if (date == null || !ctx.mounted) return;
              final clock = await showTimePicker(
                context: ctx,
                initialTime: TimeOfDay.fromDateTime(old),
              );
              if (clock == null || !ctx.mounted) return;
              final value = DateTime(
                date.year,
                date.month,
                date.day,
                clock.hour,
                clock.minute,
              );
              if (value.hour != clock.hour || value.minute != clock.minute) {
                message('This local time does not exist.');
                return;
              }
              refresh(() => x[key] = value.millisecondsSinceEpoch);
            },
          );
          Widget check(String key, int id, String name) => CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(name),
            value: x[key].contains(id),
            onChanged: (v) => refresh(() {
              if (v == true) {
                x[key].add(id);
              } else {
                x[key].remove(id);
              }
            }),
          );
          return AlertDialog(
            title: Text(
              outage
                  ? 'Report Disruption'
                  : activity
                  ? 'Schedule activity'
                  : 'Roster member',
            ),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (outage) ...[
                      choice('scope', 'Affected scope', {
                        for (final s in [
                          'Event',
                          'Person',
                          'Activity',
                          'Venue',
                          'Equipment',
                        ])
                          s: s,
                      }),
                      if (x['scope'] != 'Event')
                        choice('target', 'Affected item', switch (x['scope']) {
                          'Person' => {
                            for (final (k, p) in people.indexed)
                              if (p['inactive'] != true) k: p['name'] as String,
                          },
                          'Activity' => {
                            for (final a in jobs) a['id']: a['title'] as String,
                          },
                          _ => {
                            for (final a in jobs)
                              if (a[x['scope'].toLowerCase()] != '')
                                a[x['scope'].toLowerCase()]:
                                    a[x['scope'].toLowerCase()] as String,
                          },
                        }),
                      choice('preset', 'Window', {
                        15: 'Next 15 minutes',
                        30: 'Next 30 minutes',
                        -15: 'Last 15 minutes',
                        -30: 'Last 30 minutes',
                        'custom': 'Custom dates and times',
                        'open': 'Until resolved',
                      }),
                      if (x['preset'] == 'custom') ...[
                        stamp('from', 'From'),
                        stamp('until', 'Until'),
                      ],
                      field('note', 'What happened? Omit personal details'),
                      Text(
                        d['owner']
                            ? 'This will authorize the reported constraint.'
                            : 'The organizer must authorize this report.',
                      ),
                    ] else if (activity) ...[
                      field('title', 'Activity name'),
                      stamp('start', 'Start'),
                      field('minutes', 'Duration in minutes'),
                      field('venue', 'Venue'),
                      field('equipment', 'Equipment (optional)'),
                      CheckboxListTile(
                        title: const Text('Protect start time'),
                        value: x['fixed'],
                        onChanged: (v) => refresh(() => x['fixed'] = v),
                      ),
                      label('Staff · optional'),
                      for (final (k, p) in people.indexed)
                        if (p['inactive'] != true) check('staff', k, p['name']),
                      label('Prerequisites'),
                      for (final a in jobs)
                        if (a['id'] != i && a['status'] != 'cancelled')
                          check('requires', a['id'], a['title']),
                    ] else ...[
                      field('name', 'Name'),
                      field('role', 'Role label · no permissions granted'),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(outage ? 'Report' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
    if (submit == true && mounted) await timelineAction(d, op, i, x);
  }

  List<Widget> timelineBoard(Data d) {
    final owner = d['owner'] as bool, open = d['finishedAt'] == null;
    final jobs = d['activities'] as List,
        people = d['people'] as List,
        issues = d['incidents'] as List;
    final proposal = d['proposal'];
    final sorted = [...jobs]..sort((a, b) => a['start'].compareTo(b['start']));
    Widget link(String text, VoidCallback action) =>
        TextButton(onPressed: busy ? null : action, child: Text(text));
    Widget insight() => panel([
      label('Incident Intelligence'),
      Text('Gemini · ${d["geminiStatus"]}. AI suggestions require review.'),
      for (final t in (d['traces'] as List).reversed) ...[
        const Divider(),
        Text(
          '${t["provider"]} / ${t["model"]} · ${time(t["at"])} · ${t["latencyMs"]} ms',
        ),
        SelectableText(t['id'], style: mono),
        Text('Recorded facts · report #${t["report"]} · ${t["summary"]}'),
        Text(t['validation']),
        if (t['result'] != null) ...[
          label('AI interpretation · hypotheses only'),
          if (open && t['result']['related'] != -1)
            link(
              'Confirm related reports',
              () => timelineAction(d, 'link', t['report'], {
                'related': t['result']['related'],
              }),
            ),
          for (final e in (t['result'] as Map).entries)
            if (e.value != -1 && e.value != '') Text('${e.key} · ${e.value}'),
        ],
      ],
    ]);
    return [
      panel([
        Masthead(d['name']),
        gap,
        Text(
          'Official revision ${d["official"]} · ${jobs.where((a) => a["status"] == "completed").length} of ${jobs.length} complete',
        ),
        Text('${issues.length} incidents · ${d["phase"]}'),
        if (open) ...[
          gap,
          button('Report Disruption', () => editTimeline(d, 'outage', 0)),
          gap,
        ],
        Wrap(
          children: [
            for (final (k, name) in [
              'Activities',
              'Roster',
              'Incidents',
              'Report',
            ].indexed)
              if (owner || k != 3)
                ChoiceChip(
                  label: Text(name),
                  selected: section == k,
                  onSelected: (_) => switchSection(k),
                ),
          ],
        ),
      ]),
      if (proposal != null)
        panel([
          label(
            d['phase'] == 'draft'
                ? 'Proposed · awaiting approval'
                : 'Organizer intervention · partial options only',
          ),
          for (final reason in proposal['reasons']) Text(reason),
          for (final m in proposal['moves'])
            Text('${jobs[m["id"]]["title"]} → ${time(m["start"])}'),
          Text(
            'Acknowledged · ${[for (final k in proposal["acks"]) people[k]["name"]].join(", ")}',
          ),
          if (d['phase'] == 'draft') ...[
            link(
              'Acknowledge my assignments',
              () => timelineAction(d, 'ack', 0),
            ),
            if (owner) ...[
              button(
                'Approve and publish',
                () => timelineAction(d, 'publish', 0),
              ),
              link('Override missing acknowledgments', () async {
                final why = await prompt(
                  'Organizer override',
                  'All scheduling constraints still apply.',
                  'Reason',
                  'Publish',
                );
                if (why != null && mounted) {
                  await timelineAction(d, 'publish', 0, {'reason': why});
                }
              }),
            ],
          ],
        ], tint: caution),
      if (d['lastRecovery'] != null)
        panel([
          Text('Latest committed recovery · ${time(d["lastRecovery"]["at"])}'),
        ]),
      if (owner && open && issues.isNotEmpty)
        button(
          'Generate recovery proposal',
          () => timelineAction(d, 'plan', 0),
        ),
      if (section == 0) ...[
        if (owner && open)
          button(
            'Add activity',
            () => editTimeline(d, 'activity', jobs.length),
          ),
        if (jobs.isEmpty)
          panel([
            const Text(
              'No activities scheduled. Roster members can be assigned to multiple activities.',
            ),
          ]),
        for (final a in sorted)
          panel([
            label(
              '#${a["id"]} · ${a["status"]}${a["fixed"] ? " · Protected" : ""}',
            ),
            Text(a['title'], style: title),
            Text(
              '${time(a["start"])} · ${a["minutes"]} min · ${a["venue"]} · ${a["equipment"]}',
            ),
            Text(
              'Staff · ${a["staffName"] == "" ? "Unassigned" : a["staffName"]}',
            ),
            if (a['requires'].isNotEmpty)
              Text(
                'Requires ${[for (final k in a["requires"]) jobs[k]["title"]].join(", ")}',
              ),
            for (final h in a['segments'] ?? [])
              Text(
                'Started ${time(h["started"])} · paused ${time(h["paused"])}',
              ),
            if (a['remainingMs'] != null)
              Text('Remaining · ${Duration(milliseconds: a["remainingMs"])}'),
            if (owner && a['started'] != null && a['status'] == 'disrupted')
              link(
                'Pause and preserve elapsed work',
                () => timelineAction(d, 'pause', a['id']),
              ),
            if (a['reason'] != null) Text(a['reason']),
            if (a['started'] != null) Text('Started ${time(a["started"])}'),
            if (a['finished'] != null) Text('Completed ${time(a["finished"])}'),
            if (open && !['completed', 'cancelled'].contains(a['status']))
              Wrap(
                children: [
                  if (owner && a['started'] == null) ...[
                    link('Edit', () => editTimeline(d, 'activity', a['id'], a)),
                    link('Cancel activity', () async {
                      final reason = await prompt(
                        'Cancel activity',
                        'This action is recorded.',
                        'Reason',
                        'Confirm cancellation',
                      );
                      if (reason != null && mounted) {
                        await timelineAction(d, 'cancel', a['id'], {
                          'reason': reason,
                        });
                      }
                    }),
                  ],
                  if (owner || a['assigned']) ...[
                    if (a['status'] == 'ready')
                      link('Start', () => timelineAction(d, 'begin', a['id'])),
                    if (a['started'] != null)
                      link(
                        'Mark completed',
                        () => timelineAction(d, 'complete', a['id']),
                      ),
                  ],
                ],
              ),
          ]),
      ] else if (section == 1) ...[
        if (owner && open)
          button('Add member', () => editTimeline(d, 'member', people.length)),
        for (final (k, p) in people.indexed)
          panel([
            Text(p['name'], style: title),
            Text(
              '${p["role"]} · ${p["inactive"] == true
                  ? "Removed"
                  : p["mine"]
                  ? "You"
                  : "Roster"}',
            ),
            if (owner && open && p['inactive'] != true)
              Wrap(
                children: [
                  if (p['invite'] != null)
                    link(
                      'Copy private invite',
                      () => Clipboard.setData(
                        ClipboardData(text: '$id/${p["invite"]}'),
                      ),
                    ),
                  link(
                    'Edit role or name',
                    () => editTimeline(d, 'member', k, p),
                  ),
                  link('Remove', () async {
                    if (await prompt(
                              'Remove member?',
                              'Reassign unfinished work first. Access will be revoked.',
                              '',
                              'Remove',
                            ) !=
                            null &&
                        mounted) {
                      await timelineAction(d, 'remove', k);
                    }
                  }),
                ],
              ),
          ]),
      ] else if (section == 2) ...[
        if (issues.isEmpty) panel([const Text('No disruptions reported.')]),
        for (final w in issues.reversed)
          panel([
            label(
              '#${w["id"]} · ${w["scope"]} ${w["target"] ?? ""} · ${w["approved"] ? "Authorized" : "Pending review"}',
            ),
            Text(
              '${time(w["from"])} → ${w["until"] == null ? "Until resolved" : time(w["until"])}',
            ),
            Text(
              'Group #${w["group"]} · ${w["reporters"]} unique reporters · priority ${w["score"]}/100',
            ),
            if (w['note'] != null) Text(w['note']),
            if (owner) ...[
              if (open && !w['approved'])
                link(
                  'Authorize disruption',
                  () => timelineAction(d, 'authorize', w['id']),
                ),
              if (open && w['approved'] && w['until'] == null)
                link(
                  'Resolve now',
                  () => timelineAction(d, 'resolve', w['id']),
                ),
              link(
                open ? 'Interpret with Gemini' : 'Analyze post-event evidence',
                () =>
                    send('intelligence', value: w['id'], version: d['version']),
              ),
            ],
          ]),
        if (owner) insight(),
      ] else if (owner) ...[
        if (open) clientPanel(d),
        panel([
          label('Recorded outcomes'),
          Text(
            '${jobs.where((a) => a["status"] == "completed").length} completed · ${jobs.where((a) => a["status"] == "cancelled").length} cancelled · ${issues.length} disruptions',
          ),
          for (final w in issues)
            Text(
              '#${w["id"]} · ${w["scope"]} · ${time(w["from"])} · priority ${w["score"]}',
            ),
        ]),
        insight(),
        panel([
          label('Event history'),
          for (final e in (d['audit'] as List).reversed)
            Text('${time(e["at"])} · ${e["kind"]} ${e["detail"] ?? ""}'),
        ]),
        if (open) button('Complete event', () => timelineAction(d, 'close', 0)),
      ],
    ];
  }
}
