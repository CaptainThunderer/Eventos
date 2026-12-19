import 'dart:async';
import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';
import 'client.dart';
import 'screens/sign_in_screen.dart';
import 'softly.dart';
part 'operations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeClient();
  runApp(const MyApp());
}

typedef Data = Map<String, dynamic>;

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'EVENTOS',
    theme: softly(),
    home: Scaffold(
      appBar: AppBar(title: const Brand(), centerTitle: true),
      body: const SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(painter: PaperGrain()),
                ),
              ),
            ),
            Positioned.fill(child: SignInScreen(child: Desk())),
          ],
        ),
      ),
    ),
  );
}

class Desk extends StatefulWidget {
  const Desk({super.key});
  @override
  State<Desk> createState() => _DeskState();
}

class _DeskState extends State<Desk> {
  final name = TextEditingController(text: 'Design finals');
  final roster = TextEditingController(text: 'Asha, Ravi, Mira');
  final code = TextEditingController();
  final reason = TextEditingController();
  DateTime start = DateTime.now()
      .add(const Duration(days: 1))
      .copyWith(hour: 10, minute: 0, second: 0, millisecond: 0, microsecond: 0);
  Data? data;
  int section = 0;
  void switchSection(int j) => setState(() => section = j);
  int? id;
  int count = 2, minutes = 5;
  bool busy = false, offline = false;
  int generation = 0;
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (data != null && !busy) send('read', quiet: true);
    });
  }

  @override
  void dispose() {
    timer.cancel();
    for (final c in [name, roster, code, reason]) {
      c.dispose();
    }
    super.dispose();
  }

  void message(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  Future<void> send(
    String action, {
    int value = 0,
    String detail = '',
    bool quiet = false,
    int? target,
    int? version,
  }) async {
    if (busy) return;
    final request = ++generation;
    if (!quiet) setState(() => busy = true);
    try {
      if (action == 'create') {
        final names = roster.text.split(',').map((s) => s.trim()).toList();
        if (names.length < 2 ||
            names.length > 5 ||
            names.toSet().length != names.length ||
            names.contains('') ||
            name.text.trim().isEmpty ||
            !start.isAfter(DateTime.now())) {
          message('Enter 2–5 unique names and a future start time.');
          return;
        }
        target = await client.recovery.create(
          name.text.trim(),
          names,
          start.toUtc(),
        );
        action = 'read';
      }
      final result = await client.recovery.update(
        target ?? id!,
        action,
        version ?? data?['version'] ?? 0,
        value,
        detail,
      );
      if (!mounted || request != generation) return;
      if (!result.startsWith('{')) {
        message(
          result == 'unavailable'
              ? 'Service unavailable. You can continue manually.'
              : result == 'infeasible'
              ? 'No feasible recovery at that time. Check protected windows and dependencies.'
              : result == 'duplicate'
              ? 'This conflict is already recorded.'
              : result == 'denied'
              ? 'You do not have permission for that action.'
              : result == 'invalid' && data != null
              ? 'This action is unavailable. Check the request and timing.'
              : result == 'stale'
              ? 'This offer is closed or has changed. Your response was ignored.'
              : 'Check the event number or private invitation.',
        );
        return;
      }
      setState(() {
        id = target ?? id;
        final entering = data == null;
        data = jsonDecode(result);
        if (entering) {
          section = data!['phase'] == 'open' || data!['tasks'] == null ? 1 : 0;
        }
        if ([
          'recoverTask',
          'useCandidate',
          'alternative',
          'commit',
          'disrupt',
        ].contains(action)) {
          section = 1;
        }
        if (['delayTask', 'blockTask'].contains(action)) section = 2;
        count = count.clamp(1, (data!['people'] as List).length);
        offline = false;
        if (action == 'override') reason.clear();
        code.clear();
      });
    } catch (_) {
      if (mounted && request == generation) {
        if (quiet) {
          setState(() => offline = true);
        } else {
          message(
            'Could not complete that action. Check the event and try again.',
          );
        }
      }
    } finally {
      if (mounted && !quiet) setState(() => busy = false);
    }
  }

  String time(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day}/${d.month}  ${d.hour.toString().padLeft(2, "0")}:${d.minute.toString().padLeft(2, "0")}';
  }

  Widget panel(List<Widget> children, {bool dark = false, Color? tint}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: tint ?? (dark ? sage : Colors.white),
          boxShadow: const [
            BoxShadow(
              blurRadius: 22,
              offset: Offset(0, 6),
              color: Color(0x09292524),
            ),
          ],
          borderRadius: BorderRadius.circular(28),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: ink,
            fontFamily: 'Outfit',
            fontSize: 15,
            height: 1.4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );
  Widget label(String s, {Color color = green}) => Text(
    s.toUpperCase(),
    style: TextStyle(
      fontWeight: FontWeight.w800,
      letterSpacing: 1.5,
      fontSize: 11,
      color: color,
    ),
  );
  Widget button(String s, VoidCallback tap) =>
      FilledButton(onPressed: busy ? null : tap, child: Text(s));
  List<Widget> setup() => [
    panel([
      const Text(
        'Behind the scenes',
        style: TextStyle(
          fontFamily: 'Reenie Beanie',
          fontSize: 32,
          color: green,
        ),
      ),
      gap,
      const Text('Your event workspace', style: title),
      const Text('Set the timeline, assign tasks and respond to changes.'),
    ], dark: true),
    panel([
      label('Join or reopen'),
      gap,
      TextField(
        controller: code,
        decoration: const InputDecoration(
          labelText: 'Invitation or event number',
        ),
      ),
      gap,
      button('Open event', () {
        final parts = code.text.trim().split('/');
        final target = int.tryParse(parts.first);
        if (target == null || parts.length > 2) {
          message('Enter an event number or invitation.');
          return;
        }
        send(
          parts.length == 2 ? 'join' : 'read',
          target: target,
          detail: parts.last,
        );
      }),
    ]),
    panel([
      label('Create event'),
      gap,
      const Text(
        'One room · 2–5 activities · 15-minute bookings. Enter one contact per activity. Assign staff after setup.',
      ),
      gap,
      TextField(
        controller: name,
        decoration: const InputDecoration(labelText: 'Event name'),
      ),
      gap,
      TextField(
        controller: roster,
        decoration: const InputDecoration(
          labelText: 'Names, separated by commas',
        ),
      ),
      gap,
      OutlinedButton.icon(
        icon: const Icon(Icons.calendar_month),
        label: Text('Starts ${time(start.millisecondsSinceEpoch)}'),
        onPressed: () async {
          final date = await showDatePicker(
            context: context,
            initialDate: start,
            firstDate: DateTime.now(),
            lastDate: DateTime.now().add(const Duration(days: 365)),
          );
          if (date == null || !mounted) return;
          final t = await showTimePicker(
            context: context,
            initialTime: TimeOfDay.fromDateTime(start),
          );
          if (t != null && mounted) {
            setState(
              () => start = date.copyWith(hour: t.hour, minute: t.minute),
            );
          }
        },
      ),
      gap,
      button('Create schedule', () => send('create')),
    ]),
  ];

  Future<void> reportTime(Data d, int index, String Function(int) slot) async {
    final p = d['people'][index];
    final proposed = d['phase'] == 'open';
    final int assigned = proposed ? p['offer'] : p['live'];
    var from = assigned, to = assigned + 1;
    const categories = [
      'Existing commitment',
      'Judge or speaker unavailable',
      'Overlapping responsibility',
      'Accessibility or logistics',
      'Other',
    ];
    var category = categories.first, note = '';
    final body = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => AlertDialog(
          title: const Text('Report scheduling conflict'),
          scrollable: true,
          content: SizedBox(
            width: 360,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${p["name"]} · ${proposed ? "Proposal" : "Official"} v${d["version"]}\n${slot(assigned)}',
                ),
                gap,
                const Text('Conflict category'),
                DropdownButton<String>(
                  isExpanded: true,
                  value: category,
                  items: [
                    for (final item in categories)
                      DropdownMenuItem(
                        value: item,
                        child: Text(item, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (s) => change(() => category = s!),
                ),
                const Text('Unavailable from'),
                DropdownButton<int>(
                  isExpanded: true,
                  value: from,
                  items: [
                    for (var i = 0; i <= assigned; i++)
                      DropdownMenuItem(value: i, child: Text(slot(i))),
                  ],
                  onChanged: (n) => change(() => from = n!),
                ),
                const Text('Until'),
                DropdownButton<int>(
                  isExpanded: true,
                  value: to,
                  items: [
                    for (var i = assigned + 1; i <= d['horizon']; i++)
                      DropdownMenuItem(value: i, child: Text(slot(i))),
                  ],
                  onChanged: (n) => change(() => to = n!),
                ),
                gap,
                TextField(
                  maxLength: 200,
                  onChanged: (s) => note = s,
                  decoration: const InputDecoration(
                    labelText: 'Optional explanation',
                    helperText: 'Omit sensitive personal details.',
                    helperMaxLines: 2,
                  ),
                ),
                Text(
                  d['expertPolicy'] == true &&
                          ['Judge', 'Speaker'].contains(p['role'])
                      ? 'Your delegated availability will trigger recovery.'
                      : 'The organizer reviews this request. Your time stays in place until a decision.',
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
              onPressed: () => Navigator.pop(
                ctx,
                jsonEncode({
                  'target': proposed ? 'proposal' : 'official',
                  'slot': assigned,
                  'category': category,
                  'from': from,
                  'to': to,
                  'note': note,
                }),
              ),
              child: const Text('Submit report'),
            ),
          ],
        ),
      ),
    );
    if (mounted && body != null) {
      await send('report', value: index, version: d['version'], detail: body);
    }
  }

  Future<void> decide(Data r, bool approve) async {
    var text = '';
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(
          approve
              ? 'Approve constraint and replan?'
              : 'Deny and keep the schedule?',
        ),
        content: TextField(
          maxLength: 200,
          onChanged: (v) => text = v,
          decoration: const InputDecoration(
            labelText: 'Reason shared with reporter',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, text.trim()),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;
    if (result.isEmpty) {
      message('Enter a decision reason.');
      return;
    }
    await send(
      approve ? 'approveConflict' : 'denyConflict',
      value: r['id'],
      version: r['revision'],
      detail: result,
    );
  }

  Widget requestPanel(Data d, Data r, String Function(int) slot) {
    final p = d['people'][r['index']];
    final review = r['status'] == 'review';
    return panel([
      label(
        {
          'review': 'Conflict under review',
          'approved': 'Approved constraint',
          'denied': 'Conflict denied',
          'timeout': 'Review timed out',
          'stale': 'Superseded request',
        }[r['status']]!,
        color: review ? coral : green,
      ),
      gap,
      Text('${p["name"]} · ${r["role"]} · ${r["target"]} v${r["revision"]}'),
      Text('Reported time   ${slot(r["slot"])}'),
      Text(
        'Official   ${slot(p["live"])}${p["disrupted"] ? " · disrupted" : ""}',
      ),
      Text(r['category']),
      Text('Unavailable   ${slot(r["from"])} – ${slot(r["to"])}'),
      if (r['note'] != '') Text(r['note']),
      if (r['reason'] != null) Text('Decision · ${r["reason"]}'),
      if (review) Text('Review by ${time(r["due"])}'),
      if (r['escalated'] == true) const Text('Escalated to organizer'),
      if (review && d['owner'])
        Wrap(
          spacing: 8,
          children: [
            button('Approve constraint', () => decide(r, true)),
            TextButton(
              onPressed: () => decide(r, false),
              child: const Text('Deny request'),
            ),
          ],
        )
      else if (review && d['coordinator'] == true && r['escalated'] != true)
        button(
          'Escalate to organizer',
          () => send('escalate', value: r['id'], version: r['revision']),
        ),
    ]);
  }

  List<Widget> event(Data d) {
    final people = d['people'] as List;
    final owner = d['owner'] as bool;
    final phase = d['phase'];
    final v = d['version'] as int;
    String slot(int i) => time(d['start'] + i * 900000);
    final open = phase == 'open';
    final reports = d['reports'] as List;
    final pending = reports.any((r) => r['status'] == 'review');
    return [
      panel([
        label(
          'Event #$id   /   ${owner ? "Organizer" : "Staff"}',
          color: mint,
        ),
        gap,
        Text(d['name'], style: title),
        Text('Official schedule · v${d["official"]}'),
        Text(
          {
                'scheduled': 'Live schedule',
                'draft': 'Proposal v$v · Awaiting approval',
                'open': 'Proposal v$v · Collecting responses',
                'committed': 'Recovery v$v · Committed',
                'intervention': 'Intervention required',
              }[phase] ??
              phase,
        ),
        if (open)
          Text(
            'Slots held until ${time(d["deadline"])}',
            style: const TextStyle(color: mint),
          ),
        if (d['engine'] != null) Text('Replanned via ${d["engine"]}'),
      ], dark: true),
      if (d['problem'] != null)
        panel([
          label('Manual recovery required', color: coral),
          Text(d['problem']),
          if (d['partial'] != null) ...[
            gap,
            label('Partial option · preview only'),
            for (final (i, s) in (d['partial'] as List).indexed)
              Text(
                '${d["tasks"][i]["title"]} · ${s < 0 ? "Unresolved" : slot(s)}',
              ),
          ],
          const Text('Review protection or validate another start in Tasks.'),
        ]),
      for (final r in reports.reversed) requestPanel(d, r, slot),
      if (owner)
        panel([
          label('Event policy'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Delegate judge and speaker availability'),
            subtitle: const Text(
              'Allow signed-in judges and speakers to block their own times. All schedule changes still need your approval.',
            ),
            value: d['expertPolicy'],
            onChanged: busy
                ? null
                : (x) => send('policy', value: x ? 1 : 0, version: v),
          ),
        ]),
      if (owner && phase == 'scheduled')
        panel([
          label('Report room or judge outage'),
          gap,
          DropdownButton<int>(
            isExpanded: true,
            value: count,
            items: [
              for (var i = 1; i <= people.length; i++)
                DropdownMenuItem(
                  value: i,
                  child: Text('First ${15 * i} minutes unavailable'),
                ),
            ],
            onChanged: (n) => setState(() => count = n!),
          ),
          gap,
          button('Generate recovery', () => send('disrupt', value: count)),
        ]),
      for (final (i, p) in people.indexed)
        panel([
          Row(
            children: [
              Expanded(
                child: Text(
                  p['name'],
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                  ),
                ),
              ),
              if (p['mine']) label('You'),
            ],
          ),
          if (d['tasks'] != null)
            Text(
              '${d["tasks"][i]["title"]}${d["tasks"][i]["fixed"] ? " · Protected" : ""}',
            ),
          if (owner)
            DropdownButton<String>(
              isExpanded: true,
              value: p['role'],
              items: [
                for (final role in [
                  'Participant',
                  'Judge',
                  'Speaker',
                  'Coordinator',
                ])
                  DropdownMenuItem(value: role, child: Text(role)),
              ],
              onChanged: busy
                  ? null
                  : (role) => send('role', value: i, detail: role!, version: v),
            )
          else
            Text(p['role']),
          Text(
            '${p["disrupted"] ? "Disrupted" : "Official"}   ${slot(p["live"])}',
            style: TextStyle(
              color: p['disrupted'] ? coral : green,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (p['offer'] != null && phase != 'committed')
            Text('Proposed recovery   ${slot(p["offer"])}'),
          if (p['status'] != 'scheduled')
            Text(
              'Availability confirmation · ${p["status"] == "accepted" ? "acknowledged" : p["status"]}',
            ),
          if (p['invite'] != null)
            Wrap(
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copy private invite'),
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: '$id/${p["invite"]}'),
                    );
                    if (mounted) {
                      message(
                        'Invitation copied. Share privately with ${p["name"]}.',
                      );
                    }
                  },
                ),
                TextButton(
                  onPressed: () => send('join', detail: p['invite']),
                  child: const Text('This is me'),
                ),
              ],
            ),
          if (p['mine'] &&
              (phase == 'scheduled' || phase == 'committed') &&
              p['status'] != 'accepted')
            button(
              'Acknowledge assignment',
              () => send(
                'ackOfficial',
                value: i,
                version: v,
                detail: p['live'].toString(),
              ),
            ),
          if (open &&
              p['disrupted'] &&
              p['mine'] &&
              ['pending', 'delivery failed'].contains(p['status'])) ...[
            gap,
            button(
              'Acknowledge assignment',
              () => send('accept', value: i, version: v),
            ),
          ],
          if (p['mine'] &&
              (open && p['disrupted'] ||
                  phase == 'scheduled' ||
                  phase == 'committed') &&
              !reports.any(
                (r) =>
                    r['revision'] == v &&
                    r['index'] == i &&
                    r['target'] == (open ? 'proposal' : 'official'),
              ))
            TextButton(
              onPressed: busy ? null : () => reportTime(d, i, slot),
              child: const Text('Report scheduling conflict'),
            ),
        ]),
      if (owner && phase == 'draft')
        panel([
          label('Approval · v$v'),
          gap,
          const Text(
            'Circulate for acknowledgment. Review any conflicts before committing the schedule.',
          ),
          DropdownButton<int>(
            isExpanded: true,
            value: minutes,
            items: [
              for (final m in [1, 5, 15, 30, 60])
                DropdownMenuItem(
                  value: m,
                  child: Text('Response window · $m min'),
                ),
            ],
            onChanged: (n) => setState(() => minutes = n!),
          ),
          gap,
          button(
            'Approve & circulate',
            () => send('approve', value: minutes, version: v),
          ),
        ]),
      if (d['ready'] == true)
        panel([
          label('Ready for organizer decision'),
          gap,
          button('Approve & commit schedule', () => send('commit', version: v)),
        ]),
      if (owner &&
          d['ready'] != true &&
          !pending &&
          d['problem'] == null &&
          (open || phase == 'intervention'))
        panel([
          if (d['canOverride'] != true)
            const Text(
              'No valid offer remains. Coordinate a new session with the affected people. Rejected or past times cannot be committed.',
            )
          else ...[
            label('Organizer override', color: coral),
            gap,
            const Text(
              'Commit despite missing responses. The reason and your account ID will be recorded.',
            ),
            gap,
            TextField(
              controller: reason,
              decoration: const InputDecoration(
                labelText: 'Reason for override',
              ),
            ),
            gap,
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () {
                      if (reason.text.trim().isEmpty) {
                        message('Enter a reason first.');
                        return;
                      }
                      send('override', detail: reason.text, version: v);
                    },
              child: const Text('Override & commit'),
            ),
          ],
        ]),
      if (owner)
        panel([
          if (d['began'] != null) ...[
            label('Recovery metrics'),
            gap,
            Text(
              '${phase == "committed" ? "Converged" : "Unresolved"} · ${((d["ended"] ?? d["now"]) - d["began"]) ~/ 1000}s',
            ),
            Text(
              '${v > 0 ? v - 1 : 0} replans · ${d["preserved"]} accepted slots preserved',
            ),
            Text('+${d["delay"]} participant minutes total'),
            Text(
              '${d["conflicts"]} unresolved · ${d["repeats"]} repeat notices',
            ),
          ],
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Decision history'),
            children: [
              for (final e in (d['audit'] as List).reversed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'v${e["version"]} · ${e["kind"].replaceAll("_", " ")}',
                  ),
                  subtitle: Text(
                    [
                      time(e['at']),
                      if (e['index'] != null) people[e['index']]['name'],
                      if (e['detail'] != null) e['detail'],
                    ].join(' · '),
                  ),
                ),
            ],
          ),
        ]),
    ];
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: data?['owner'] == true && section == 0 ? 1080 : 660,
      ),
      child: ListView(
        key: ValueKey((id, section)),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
        children: [
          Row(
            children: [
              if (data != null)
                TextButton.icon(
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Events'),
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          generation++;
                          id = null;
                          data = null;
                          offline = false;
                          reason.clear();
                        }),
                ),
              const Spacer(),
              TextButton(
                onPressed: busy ? null : () => client.auth.signOutDevice(),
                child: const Text('Sign out'),
              ),
            ],
          ),
          if (busy) const LinearProgressIndicator(),
          if (offline)
            const Text(
              'Connection lost · retrying',
              style: TextStyle(color: coral),
            ),
          if (data == null) ...setup() else ...dashboard(data!),
        ],
      ),
    ),
  );
}
