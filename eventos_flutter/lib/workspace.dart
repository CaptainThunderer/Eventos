part of 'main.dart';

const examples = {
  'Participant': 'e.g. Aarav, Diya, Rohan',
  'Judge': 'e.g. Priya Sharma, Arjun Rao',
  'Speaker': 'e.g. Kavya Reddy, Aditya Kumar',
  'Employee': 'e.g. Shyam, Varshith, Dave',
  'Coordinator': 'e.g. Samira',
};

extension _Workspace on _DeskState {
  Set<String> get organizations => {
    ...ownedOrganizations,
    for (final e in events ?? <Data>[])
      if (e['owner']) e['organization'],
  };
  Future<void> loadEvents() async {
    if (loading) return;
    change(() => loading = true);
    try {
      final rows = (jsonDecode(await client.recovery.overview()) as List)
          .cast<Data>();
      final owned = await client.recovery.organizations();
      change(() {
        ownedOrganizations = owned;
        events = rows;
        if (!organizations.contains(group)) group = 'All organizations';
      });
    } catch (_) {
      change(() => events = null);
    } finally {
      change(() => loading = false);
    }
  }

  Widget joinForm() => panel([
    const Text('JOIN AN EVENT', style: title),
    gap,
    const Text(
      'A shared code requests approval. A private invitation connects your account to its assigned seat.',
    ),
    gap,
    TextField(
      controller: code,
      decoration: const InputDecoration(
        labelText: 'Event code or private invitation',
        hintText: 'EV-…',
      ),
    ),
    gap,
    button('Join event', () {
      final key = code.text.trim();
      if (key.toUpperCase().startsWith('EV-')) {
        send('requestSeat');
        return;
      }
      final parts = key.split('/');
      final target = int.tryParse(parts.first);
      if (target == null || parts.length > 2) {
        message('Enter an event code or private invitation.');
        return;
      }
      send(
        parts.length == 2 ? 'join' : 'read',
        target: target,
        detail: parts.last,
      );
    }),
  ]);

  bool attention(Data e) =>
      e['owner'] &&
      (e['requests'] + e['reviews'] + e['open'] > 0 ||
          ['draft', 'open', 'intervention'].contains(e['phase']));
  List<Widget> history() {
    final rows = (events ?? <Data>[])
        .where(
          (e) => group == 'All organizations' || group == e['organization'],
        )
        .toList();
    final owned = rows.where((e) => e['owner']).toList();
    final current = owned.where((e) => e['status'] != 'Completed');
    final visible = rows
        .where(
          (e) =>
              filter == 'All' ||
              filter == e['status'] ||
              filter == 'Needs attention' && attention(e),
        )
        .toList();
    return [
      Row(
        children: [
          const Expanded(child: Masthead('Event history')),
          IconButton(
            onPressed: loadEvents,
            tooltip: 'Refresh events',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      gap,
      if (events == null && !loading)
        panel([
          const Text('Could not load your events.'),
          button('Retry', loadEvents),
        ]),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: loading
              ? null
              : () async {
                  final name = await prompt(
                    'Create organization',
                    'Organization names are private to your account. You can host multiple events under one name.',
                    'Organization name',
                    'Create',
                    limit: 80,
                  );
                  if (!mounted || name == null || name.isEmpty) return;
                  try {
                    final created = await client.recovery.createOrganization(
                      name,
                    );
                    change(() {
                      ownedOrganizations = [...ownedOrganizations, created];
                      group = created;
                      filter = 'All';
                      organization.text = created;
                    });
                  } catch (_) {
                    if (mounted) {
                      message(
                        'Could not create the organization. Check the name and try again.',
                      );
                    }
                  }
                },
          icon: const Icon(Icons.add),
          label: const Text('Create organization'),
        ),
      ),
      if (organizations.isNotEmpty)
        DropdownButton<String>(
          value: group,
          isExpanded: true,
          items: [
            for (final org in {'All organizations', ...organizations})
              DropdownMenuItem(
                value: org,
                child: Text(org, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => change(() {
            group = v!;
            organization.text = group == 'All organizations' ? '' : group;
          }),
        ),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final value in [
            'All',
            'Upcoming',
            'Active',
            'Completed',
            'Needs attention',
          ])
            ChoiceChip(
              shape: const RoundedRectangleBorder(),
              selected: filter == value,
              label: Text(
                '$value  ${value == 'All' ? rows.length : rows.where((e) => value == 'Needs attention' ? attention(e) : e['status'] == value).length}',
              ),
              onSelected: (_) => change(() => filter = value),
            ),
        ],
      ),
      gap,
      if (owned.isNotEmpty)
        panel([
          label('Organization overview'),
          gap,
          Wrap(
            spacing: 24,
            runSpacing: 10,
            children: [
              for (final metric in {
                'Open incidents': current.fold<int>(
                  0,
                  (n, e) => n + (e['open'] as int),
                ),
                'Assigned seats': current.fold<int>(
                  0,
                  (n, e) =>
                      n +
                      (e['staff'] as List).where((p) => p['claimed']).length,
                ),
                'Reports': owned.where((e) => e['reported']).length,
                'Tasks completed': owned.fold<int>(
                  0,
                  (n, e) => n + (e['completed'] as int),
                ),
              }.entries)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${metric.value}', style: title),
                    Text(metric.key, style: mono),
                  ],
                ),
            ],
          ),
          if (current.isNotEmpty)
            ExpansionTile(
              title: const Text('Current assignments'),
              children: [
                for (final e in current)
                  for (final p in e['staff'])
                    if (p['claimed'])
                      ListTile(
                        title: Text(p['name']),
                        subtitle: Text('${p['role']} · ${e['name']}'),
                      ),
              ],
            ),
        ], tint: wash),
      if (rows.isNotEmpty)
        Text(
          'Independent room schedules. Check shared staff and equipment across events manually.',
          style: mono,
        ),
      gap,
      if (visible.isEmpty && !loading && events != null)
        panel([
          Text(
            rows.isEmpty
                ? 'Host an event or join with an invitation.'
                : 'No events match this filter.',
          ),
        ]),
      LayoutBuilder(
        builder: (_, box) {
          final columns = box.maxWidth >= 1250
              ? 3
              : box.maxWidth >= 655
              ? 2
              : 1;
          return Wrap(
            spacing: 18,
            children: [
              for (final e in visible)
                SizedBox(
                  width: (box.maxWidth - 18 * (columns - 1)) / columns,
                  child: panel([
                    label(
                      '${e['organization'] ?? 'Assigned'}   /   ${e['status']}',
                    ),
                    gap,
                    Text(e['name'], style: title),
                    gap,
                    Text(
                      '${time(e['start'])} – ${time(e['end'])}',
                      style: mono,
                    ),
                    Text('${e['completed']} / ${e['tasks']} tasks complete'),
                    if (e['owner']) ...[
                      Text(
                        '${e['incidentCount']} incidents  ·  ${e['open']} pending  ·  ${e['requests']} join requests',
                      ),
                      Text(
                        e['outcome'] == 0
                            ? 'Original schedule  ·  ${e['phase']}'
                            : 'Revision ${e['outcome']}  ·  ${e['phase']}',
                      ),
                      gap,
                      for (final p in e['staff'])
                        Text(
                          '${p['role']}  /  ${p['name']}${p['claimed'] ? '' : '  ·  unclaimed'}',
                        ),
                    ],
                    gap,
                    button(
                      e['status'] == 'Completed'
                          ? 'View history'
                          : 'Open event',
                      () => send('read', target: e['id']),
                    ),
                  ], tint: attention(e) ? caution : stock),
                ),
            ],
          );
        },
      ),
    ];
  }

  Widget approvals(Data d) => panel([
    label('Roster access'),
    gap,
    if (d['joinCode'] != null) ...[
      SelectableText(d['joinCode'], style: mono.copyWith(fontSize: 19)),
      const Text(
        'Requests stay private until you approve a seat. Verify the person and role first.',
      ),
      TextButton.icon(
        icon: const Icon(Icons.copy),
        label: const Text('Copy code'),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: d['joinCode']));
          if (mounted) message('Event code copied.');
        },
      ),
    ],
    Wrap(
      children: [
        for (final rotate in [true, false])
          if (rotate || d['joinCode'] != null)
            OutlinedButton(
              onPressed: () async {
                if (await prompt(
                          rotate ? 'Generate new code?' : 'Revoke code?',
                          'The old code and pending requests will stop working. Existing memberships stay active.',
                          '',
                          'Confirm',
                        ) !=
                        null &&
                    mounted) {
                  await send(
                    rotate ? 'rotateCode' : 'revokeCode',
                    detail: d['joinCode'] ?? '',
                    version: d['version'],
                  );
                }
              },
              child: Text(rotate ? 'Generate code' : 'Revoke'),
            ),
      ],
    ),
    for (final a in d['applicants'] ?? []) ...[
      const Divider(),
      Text(a['name'], style: mono),
      Wrap(
        spacing: 6,
        children: [
          for (final (i, p) in (d['people'] as List).indexed)
            if (p['invite'] != null)
              TextButton(
                onPressed: () async {
                  if (await prompt(
                            'Approve ${a['name']}?',
                            'Grant access to ${p['name']} as ${p['role']}. The private invitation will be invalidated.',
                            '',
                            'Approve assignment',
                          ) !=
                          null &&
                      mounted) {
                    await send(
                      'assignSeat',
                      value: i,
                      detail: a['account'],
                      version: d['version'],
                    );
                  }
                },
                child: Text('Assign ${p['name']} · ${p['role']}'),
              ),
          TextButton(
            onPressed: () => send('declineSeat', detail: a['account']),
            child: const Text('Decline'),
          ),
        ],
      ),
    ],
  ]);

  Widget seatControls(Data d, int i, Data p) {
    final linked = (d['tasks'] as List? ?? []).where(
      (t) => t['staff'] == i || t['index'] == i,
    );
    return Wrap(
      spacing: 8,
      children: [
        if (linked.isNotEmpty &&
            linked.every((t) => t['status'] == 'completed'))
          TextButton(
            onPressed: () async {
              if (await prompt(
                        'Deactivate ${p["name"]}?',
                        'Remove access while preserving their activity and audit records.',
                        '',
                        'Deactivate',
                      ) !=
                      null &&
                  mounted) {
                await send('deactivate', value: i, version: d['version']);
              }
            },
            child: const Text('Deactivate'),
          )
        else ...[
          TextButton(
            onPressed: () async {
              final text = await prompt(
                'Edit name',
                'This changes the roster label only. It does not transfer access.',
                'Name',
                'Save',
                initial: p['name'],
                limit: 40,
              );
              if (text != null && mounted) {
                await send(
                  'rename',
                  value: i,
                  detail: text,
                  version: d['version'],
                );
              }
            },
            child: const Text('Edit name'),
          ),
          PopupMenuButton<int>(
            tooltip: 'Set unavailable time',
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 15),
              child: Text('Block a time ▾'),
            ),
            itemBuilder: (_) => [
              for (int j = 0; j < d['horizon']; j++)
                PopupMenuItem(
                  value: j,
                  enabled: !(p['blocked'] ?? []).contains(j),
                  child: Text(when(d, j)),
                ),
            ],
            onSelected: (slot) async {
              final titles = linked
                  .where((t) => d['people'][t['index']]['live'] == slot)
                  .map((t) => t['title'])
                  .join(', ');
              if (await prompt(
                        'Block ${when(d, slot)}?',
                        titles.isEmpty
                            ? 'Exclude this time from future options.'
                            : 'Affects $titles and dependent tasks. Calculate a draft for approval. Official times stay unchanged until commit.',
                        '',
                        'Authorize block',
                      ) !=
                      null &&
                  mounted) {
                await send(
                  'availability',
                  value: i,
                  detail: '$slot',
                  version: d['version'],
                );
              }
            },
          ),
        ],
      ],
    );
  }

  List<Widget> archive(Data d) => [
    panel([
      label('Completed / Read only'),
      Text(d['name'], style: title),
      gap,
      Text('Closed ${time(d['finishedAt'])}'),
      Text('Official revision ${d['official']}', style: mono),
    ]),
    for (final t in d['tasks'])
      if (d['owner'] || t['assigned'])
        panel([
          label(when(d, d['people'][t['index']]['live'])),
          Text(t['title'], style: title),
          Text('${t['staffName']} · ${t['status']} · ${time(t['finished'])}'),
        ]),
    if (d['owner']) ...[
      ...analysisCards(d),
      panel([
        label('Decision history'),
        for (final a in d['audit'].reversed)
          Text(
            '${time(a['at'])} · ${a['kind'].replaceAll('_', ' ')} · ${a['detail'] ?? ''}',
          ),
      ]),
    ],
  ];

  Widget contextPanel(Data d) => panel([
    label('Live briefing  /  #$id'),
    gap,
    Text(d['name'], style: title),
    gap,
    Text(time(d['start']), style: mono),
    gap,
    for (final t in d['activities'] ?? d['tasks'] ?? [])
      if (d['owner'] || t['assigned']) ...[
        Text(
          '${t['start'] != null ? time(t['start']) : when(d, d['people'][t['index']]['live'])}   ${t['status']}',
          style: mono,
        ),
        Text('${t['title']}  /  ${t['staffName']}'),
        const Divider(),
      ],
    if (d['owner'] && (d['incidents'] ?? []).isNotEmpty)
      TextButton(
        onPressed: () => switchSection(2),
        child: Text('Review incidents (${d['incidents'].length})'),
      ),
  ], tint: wash);

  Widget workspace() => LayoutBuilder(
    builder: (_, box) {
      final d = data,
          desktop = box.maxWidth >= 1024,
          rail = box.maxWidth >= 600;
      final side = box.maxWidth >= 1420 && d != null && d['finishedAt'] == null;
      final pages = {
        'Events': Icons.view_list_outlined,
        'Host an event': Icons.add_box_outlined,
        'Join an event': Icons.key_outlined,
      };
      Widget nav(String page) {
        final selected = home == page && d == null;
        final icon = Icon(pages[page], color: selected ? gold : paper);
        if (rail && !desktop) {
          return IconButton(
            tooltip: page,
            icon: icon,
            onPressed: busy ? null : () => leave(page),
          );
        }
        return TextButton.icon(
          onPressed: busy ? null : () => leave(page),
          icon: icon,
          label: Text(
            page,
            style: TextStyle(
              color: selected ? gold : paper,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      }

      final navigation = ColoredBox(
        color: ink,
        child: rail
            ? ListView(
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: 6,
                ),
                children: [
                  Center(
                    child: Text(
                      desktop ? 'EVENTOS' : 'EV',
                      style: title.copyWith(
                        color: paper,
                        fontSize: desktop ? 42 : 30,
                      ),
                    ),
                  ),
                  gap,
                  const Divider(color: crimson, thickness: 5),
                  gap,
                  for (final page in pages.keys) nav(page),
                  if (desktop && d != null && d['finishedAt'] == null) ...[
                    const Divider(color: paper),
                    gap,
                    for (final (i, item) in [
                      d['activities'] != null
                          ? 'Activities'
                          : d['owner']
                          ? 'Tasks'
                          : 'My tasks',
                      d['activities'] != null ? 'Roster' : 'Timeline',
                      'Issues',
                      if (d['owner']) 'Report',
                    ].indexed)
                      TextButton(
                        onPressed: () => switchSection(i),
                        child: Text(
                          item,
                          style: mono.copyWith(
                            color: section == i ? gold : paper,
                          ),
                        ),
                      ),
                  ],
                  gap,
                  IconButton(
                    tooltip: 'Sign out',
                    onPressed: busy ? null : () => client.auth.signOutDevice(),
                    icon: const Icon(Icons.logout, color: paper),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      if (d != null)
                        IconButton(
                          tooltip: 'Events',
                          onPressed: () => leave(),
                          icon: const Icon(Icons.arrow_back, color: paper),
                        )
                      else
                        const SizedBox(width: 16),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'EVENTOS',
                              style: title.copyWith(color: paper, fontSize: 25),
                            ),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => client.auth.signOutDevice(),
                        child: const Text(
                          'Sign out',
                          style: TextStyle(color: paper),
                        ),
                      ),
                    ],
                  ),
                  if (d == null)
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Events',
                          onPressed: () => leave(),
                          icon: const Icon(
                            Icons.view_list_outlined,
                            color: paper,
                          ),
                        ),
                        for (final page in pages.keys.skip(1))
                          Expanded(
                            child: TextButton(
                              onPressed: busy ? null : () => leave(page),
                              child: Text(
                                page,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: home == page ? gold : paper,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
      );
      final content = ListView(
        key: ValueKey((id, section, home)),
        padding: EdgeInsets.all(desktop ? 26 : 15),
        children: [
          if (busy || loading) const LinearProgressIndicator(),
          if (offline)
            const Text(
              'Connection lost · retrying',
              style: TextStyle(color: alert),
            ),
          if (d != null) ...[
            if (d['activities'] != null) ...[
              if (d['owner'] && section == 1 && d['finishedAt'] == null)
                approvals(d),
              ...timelineBoard(d),
            ] else if (d['finishedAt'] != null)
              ...archive(d)
            else ...[
              if (d['owner'] &&
                  (section == 1 || (d['applicants'] ?? []).isNotEmpty))
                approvals(d),
              ...dashboard(d, desktop),
            ],
          ] else if (home == 'Events')
            ...history()
          else if (desktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: home == 'Host an event' ? hostForm() : joinForm(),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: history(),
                  ),
                ),
              ],
            )
          else if (home == 'Host an event')
            hostForm()
          else
            joinForm(),
        ],
      );
      if (!rail) {
        return Column(
          children: [
            navigation,
            Expanded(child: content),
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: desktop ? 205 : 74, child: navigation),
          Expanded(child: content),
          if (side)
            SizedBox(
              width: 300,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 26, 20, 10),
                children: [contextPanel(d)],
              ),
            ),
        ],
      );
    },
  );
}
