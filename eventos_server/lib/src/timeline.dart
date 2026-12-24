part of 'recovery.dart';

const minute = 60000;
const scopes = ['Event', 'Person', 'Venue', 'Equipment', 'Activity'];

/// All intervals are half-open UTC milliseconds. IDs are append-only offsets.
/// Never remove a seat or activity referenced by a historical decision.
class Timeline {
  final Recovery r;
  final int now;
  Timeline(this.r, this.now);
  Data get s => r.state;
  List<Data> get jobs => (s['activities'] as List).cast<Data>();
  List<Data> get issues => (s['outages'] as List).cast<Data>();
  List<Data> get seats => r.people;
  bool active(Data j) => !['completed', 'cancelled'].contains(j['status']);
  int end(Data j) => j['start'] + (j['remainingMs'] ?? j['minutes'] * minute);
  bool shares(Data a, Data b) =>
      normalized(a['venue']) == normalized(b['venue']) ||
      (a['equipment'] != '' &&
          normalized(a['equipment']) == normalized(b['equipment'])) ||
      (a['staff'] as List).any((i) => b['staff'].contains(i));
  bool applies(Data w, Data j) => switch (w['scope']) {
    'Event' => true,
    'Activity' => w['target'] == j['id'],
    'Person' => j['staff'].contains(w['target']),
    'Venue' => normalized(j['venue']) == normalized(w['target']),
    'Equipment' => normalized(j['equipment']) == normalized(w['target']),
    _ => false,
  };
  bool overlaps(Data w, Data j) =>
      applies(w, j) &&
      w['from'] < end(j) &&
      (w['until'] == null || w['until'] > j['start']);
  bool affected(Data j) =>
      active(j) &&
      (j['status'] == 'paused' ||
          issues.any((w) => w['approved'] == true && overlaps(w, j)));
  bool related(Data a, Data b) =>
      a != b &&
      a['scope'] == b['scope'] &&
      a['target'] == b['target'] &&
      (a['until'] == null || a['until'] > b['from']) &&
      (b['until'] == null || b['until'] > a['from']);
  Data priority(Data w) {
    final root = w['group'] ?? w['id'];
    final reporters = issues
        .where((q) => (q['group'] ?? q['id']) == root)
        .map((q) => q['actor'])
        .toSet()
        .length;
    final impact = jobs.where((j) => active(j) && overlaps(w, j)).length;
    return {
      'group': root,
      'reporters': reporters,
      'score': min(
        100,
        reporters * 10 + impact * 10 + (w['until'] == null ? 30 : 0),
      ),
    };
  }

  bool ready(Data j) =>
      (j['requires'] as List).every((i) => jobs[i]['status'] == 'completed');
  String status(Data j) => !active(j)
      ? j['status']
      : affected(j)
      ? 'disrupted'
      : j['status'] == 'running'
      ? 'running'
      : !ready(j)
      ? 'waiting'
      : j['staff'].isEmpty
      ? 'unassigned'
      : 'ready';
  List<int> get order => [
    for (final j in jobs)
      if (active(j)) j['id'],
  ];
  String? validate(List<Data> all, {bool recovery = false}) {
    for (final a in all) {
      if (!active(a)) continue;
      final old = jobs.elementAtOrNull(a['id']);
      if (old != null &&
          old['fixed'] == true &&
          old['status'] != 'paused' &&
          old['start'] != a['start']) {
        return 'Protected start · ${a["title"]}';
      }
      if (recovery && affected(a)) return 'Unavailable · ${a["title"]}';
      for (final i in a['requires']) {
        final p = all[i];
        if (p['status'] == 'cancelled' ||
            (p['finished'] ?? end(p)) > a['start']) {
          return 'Prerequisite · ${p["title"]}';
        }
      }
      for (final b in all) {
        if (a == b || b['status'] == 'cancelled' || !shares(a, b)) continue;
        if (a['start'] < (b['finished'] ?? end(b)) && b['start'] < end(a)) {
          return 'Staff or resource conflict · ${b["title"]}';
        }
      }
    }
    return null;
  }

  // Keep unaffected bookings in place. Move only work hit directly or by a
  // prerequisite. A running job retains its original start and execution log.
  Data solve() {
    final copy = [for (final j in jobs) Data.of(j)];
    final pending = order.toSet();
    final reasons = <String>[];
    final moves = <Data>[];
    final blocked = <int>{};
    while (pending.isNotEmpty) {
      final i = pending
          .where((k) => !(jobs[k]['requires'] as List).any(pending.contains))
          .firstOrNull;
      if (i == null) {
        reasons.add('Circular prerequisites');
        break;
      }
      pending.remove(i);
      final a = copy[i];
      final deps = (a['requires'] as List).cast<int>();
      int at = a['start'];
      for (final k in deps) {
        at = max(at, (copy[k]['finished'] ?? end(copy[k])) as int);
      }
      if (at == a['start'] && !affected(a) && !deps.any(blocked.contains)) {
        continue;
      }
      String? reason;
      if (deps.any(blocked.contains)) reason = 'Blocked prerequisite';
      if (a['fixed'] && a['status'] != 'paused') reason = 'Protected start';
      if (a['status'] == 'running') {
        reason = 'In progress · pause or finish before moving';
      }
      at = max(at, now + minute * 5);
      final limit = at + 7 * 24 * 60 * minute;
      while (reason == null) {
        if (a['status'] == 'paused') a['status'] = 'scheduled';
        a['start'] = at;
        int next = at;
        for (final w in issues.where((w) => w['approved'] && overlaps(w, a))) {
          if (w['until'] == null) {
            reason = 'Unresolved ${w["scope"]} outage';
            break;
          }
          next = max(next, w['until'] as int);
        }
        for (final b in copy) {
          if (b == a || b['status'] == 'cancelled' || !shares(a, b)) continue;
          final finish = (b['finished'] ?? end(b)) as int;
          if (at < finish && b['start'] < end(a)) next = max(next, finish);
        }
        if (next == at) break;
        if (next > limit) reason = 'No free interval within seven days';
        at = next;
      }
      if (reason != null) {
        blocked.add(i);
        a['start'] = jobs[i]['start'];
        reasons.add('${a["title"]} · $reason');
      } else {
        moves.add({'id': i, 'start': at});
      }
    }
    final problem = validate(copy, recovery: true);
    if (problem != null && reasons.isEmpty) reasons.add(problem);
    if (validate(copy) != null) {
      moves.clear();
    }
    return {
      'moves': moves,
      'reasons': reasons,
      'created': now,
      'acks': <int>[],
    };
  }

  String apply(String op, int i, Data x, String user, bool owner) {
    final j = jobs.elementAtOrNull(i);
    final members = [
      for (final (k, p) in seats.indexed)
        if (p['user'] == user && p['inactive'] != true) k,
    ];
    if (!owner && !['outage', 'begin', 'complete', 'ack'].contains(op)) {
      return 'denied';
    }
    bool text(dynamic t, [int size = 80]) =>
        t is String && t.trim().isNotEmpty && t.length <= size;
    bool ids(dynamic v, int length) =>
        v is List &&
        v.length <= length &&
        v.toSet().length == v.length &&
        v.every((k) => k is int && k >= 0 && k < length);
    bool reset = true;
    switch (op) {
      case 'member':
        if (!text(x['role'], 40) ||
            !text(x['name'], 40) ||
            i < 0 ||
            i > seats.length ||
            seats.indexed.any(
              (e) =>
                  e.$1 != i &&
                  normalized(e.$2['name']) == normalized(x['name']),
            )) {
          return 'invalid';
        }
        if (i == seats.length) {
          if (i >= 100) return 'invalid';
          seats.add(<String, dynamic>{
            'invite': ticket(),
            'live': i,
            'original': i,
            'disrupted': false,
            'blocked': [],
            'role': 'Participant',
            'task': defaultTask(i),
            'status': 'scheduled',
            'sent': 0,
          });
        }
        if (seats[i]['inactive'] == true) return 'invalid';
        seats[i]['name'] = x['name'].trim();
        seats[i]['label'] = x['role'].trim();
      case 'remove':
        if (i < 0 ||
            i >= seats.length ||
            seats[i]['inactive'] == true ||
            jobs.any((a) => active(a) && a['staff'].contains(i))) {
          return 'invalid';
        }
        final p = seats[i];
        p['inactive'] = true;
        p['formerUser'] = p.remove('user');
        p.remove('invite');
      case 'activity':
        if (i < 0 ||
            i > jobs.length ||
            i >= 100 ||
            !text(x['title']) ||
            !text(x['venue']) ||
            x['equipment'] is! String ||
            x['equipment'].length > 80 ||
            x['fixed'] is! bool ||
            x['start'] is! int ||
            x['start'] < s['start'] ||
            x['start'] < now ||
            x['start'] > now + minute * 5256000 ||
            x['minutes'] is! int ||
            x['minutes'] < 1 ||
            x['minutes'] > 1440 ||
            !ids(x['staff'], seats.length) ||
            !ids(x['requires'], jobs.length) ||
            x['requires'].contains(i) ||
            x['staff'].any((k) => seats[k]['inactive'] == true)) {
          return 'invalid';
        }
        if (j != null &&
            (!active(j) ||
                j['started'] != null ||
                j['segments'] != null ||
                j['start'] < now ||
                j['fixed'] && (!x['fixed'] || j['start'] != x['start']))) {
          return 'invalid';
        }
        final a = <String, dynamic>{
          'id': i,
          'status': 'scheduled',
          for (final key in [
            'title',
            'start',
            'minutes',
            'venue',
            'equipment',
            'fixed',
            'staff',
            'requires',
          ])
            key: x[key],
        };
        if (j == null) {
          jobs.add(a);
        } else {
          jobs[i] = a;
        }
        if (validate(jobs) != null || affected(a)) return 'invalid';
      case 'cancel':
        if (j == null ||
            !active(j) ||
            j['started'] != null ||
            !text(x['reason'], 200) ||
            jobs.any((a) => active(a) && a['requires'].contains(i))) {
          return 'invalid';
        }
        j['status'] = 'cancelled';
        j['reason'] = x['reason'];
      case 'pause':
        if (j == null || j['status'] != 'running' || !affected(j)) {
          return 'invalid';
        }
        final stop = issues
            .where(
              (w) =>
                  w['approved'] &&
                  overlaps(w, j) &&
                  w['from'] <= now &&
                  (w['until'] == null || w['until'] > j['started']),
            )
            .map((w) => max<int>(w['from'], j['started']))
            .fold<int>(now, min);
        final duration = (j['remainingMs'] ?? j['minutes'] * minute) as int;
        final remaining = duration - (stop - j['started']);
        if (remaining <= 0) return 'invalid';
        (j['segments'] ??= []).add({
          'planned': j['start'],
          'started': j['started'],
          'paused': stop,
          'recorded': now,
        });
        j.remove('started');
        j['remainingMs'] = remaining;
        j['status'] = 'paused';
      case 'link':
        final other = x['related'];
        if (!ids([i, other], issues.length)) return 'invalid';
        final w = issues[i], ref = issues[other];
        if (!related(w, ref) ||
            w['group'] != null ||
            ref['group'] != null ||
            issues.any((q) => q['group'] == i)) {
          return 'invalid';
        }
        w['group'] = other;
      case 'begin':
      case 'complete':
        if (j == null ||
            !owner && !members.any((k) => j['staff'].contains(k))) {
          return 'denied';
        }
        if (op == 'begin') {
          if (status(j) != 'ready' ||
              now < j['start'] ||
              now >= end(j) ||
              jobs.any((a) => a['status'] == 'running' && shares(a, j))) {
            return 'invalid';
          }
          j['started'] = now;
          j['status'] = 'running';
        } else {
          if (j['status'] != 'running' ||
              issues.any(
                (w) =>
                    w['approved'] &&
                    applies(w, j) &&
                    w['from'] <= now &&
                    (w['until'] == null || w['until'] > now),
              )) {
            return 'invalid';
          }
          j['finished'] = now;
          j['status'] = 'completed';
        }
      case 'outage':
        final target = x['target'], scope = x['scope'];
        if (!scopes.contains(scope) ||
            !text(x['note'], 400) ||
            issues.length >= 500) {
          return 'invalid';
        }
        if (scope == 'Person' && !ids([target], seats.length) ||
            scope == 'Activity' && !ids([target], jobs.length) ||
            ['Venue', 'Equipment'].contains(scope) &&
                (!text(target) || !jobs.any((a) => applies(x, a))) ||
            scope == 'Event' && target != null) {
          return 'invalid';
        }
        final preset = x['preset'];
        final from = preset == 'custom'
            ? x['from']
            : now + ([-15, -30].contains(preset) ? preset * minute : 0);
        final until = preset == 'custom'
            ? x['until']
            : preset == 'open'
            ? null
            : [15, 30].contains(preset)
            ? now + preset * minute
            : now;
        if (!['custom', 'open', 15, 30, -15, -30].contains(preset) ||
            from is! int ||
            from < 0 ||
            from > now + minute * 5256000 ||
            until == null && preset != 'open' ||
            until != null &&
                (until is! int ||
                    until <= from ||
                    until > now + minute * 5256000)) {
          return 'invalid';
        }
        if (issues.any(
          (w) =>
              w['actor'] == user &&
              w['note'] == x['note'] &&
              w['target'] == target &&
              w['scope'] == scope &&
              now - w['at'] < 30000,
        )) {
          return 'duplicate';
        }
        issues.add({
          'id': issues.length,
          'scope': scope,
          'target': target,
          'from': from,
          'until': until,
          'note': x['note'],
          'actor': user,
          'approved': owner,
          'at': now,
        });
      case 'authorize':
      case 'resolve':
        if (i < 0 || i >= issues.length) return 'invalid';
        final w = issues[i];
        if (op == 'authorize') {
          if (w['approved']) return 'duplicate';
          w['approved'] = true;
        } else {
          if (!w['approved'] || w['until'] != null || now <= w['from']) {
            return 'invalid';
          }
          w['until'] = now;
        }
      case 'plan':
        final p = solve();
        if (p['moves'].isEmpty && p['reasons'].isEmpty) return 'invalid';
        s['proposal'] = p;
        s['phase'] = p['reasons'].isEmpty ? 'draft' : 'intervention';
        reset = false;
      case 'ack':
      case 'publish':
        final Data? p = s['proposal'];
        if (p == null || r.phase != 'draft') return 'stale';
        final copy = [for (final a in jobs) Data.of(a)];
        final required = <int>{};
        for (final move in p['moves']) {
          final a = copy[move['id']];
          if (!active(a) || a['started'] != null || move['start'] < now) {
            return 'stale';
          }
          if (a['status'] == 'paused') a['status'] = 'scheduled';
          (a['previousStarts'] ??= []).add(a['start']);
          a['start'] = move['start'];
          required.addAll((a['staff'] as List).cast<int>());
        }
        if (validate(copy, recovery: true) != null) return 'invalid';
        if (op == 'ack') {
          final mine = members.where(required.contains).toList();
          if (mine.isEmpty) return 'denied';
          if (mine.every((k) => p['acks'].contains(k))) return 'duplicate';
          p['acks'] = {...(p['acks'] as List), ...mine}.toList();
          reset = false;
        } else {
          if (!required.every((k) => p['acks'].contains(k)) &&
              !text(x['reason'], 200)) {
            return 'invalid';
          }
          s['activities'] = copy;
          s['lastRecovery'] = {
            'at': now,
            'moves': p['moves'],
            'reason': x['reason'],
            'acks': p['acks'],
          };
        }
      case 'close':
        if (jobs.isEmpty ||
            jobs.any(active) ||
            issues.any(
              (w) => !w['approved'] || w['until'] == null || w['until'] > now,
            )) {
          return 'invalid';
        }
        s['finishedAt'] = now;
      default:
        return 'invalid';
    }
    s['version'] = r.version + 1;
    if (reset) {
      s.remove('proposal');
      s['phase'] = 'committed';
      s['official'] = r.version;
    }
    r.record('timeline_$op', now, detail: '$user · $i');
    return 'ok';
  }

  Data view(String user, bool owner) {
    return {
      'name': s['name'],
      'start': s['start'],
      'version': r.version,
      'phase': r.phase,
      'official': s['official'],
      'owner': owner,
      'finishedAt': s['finishedAt'],
      'proposal': s['proposal'],
      'lastRecovery': owner ? s['lastRecovery'] : null,
      'people': [
        for (final p in seats)
          {
            'name': p['name'],
            'role': p['label'],
            'inactive': p['inactive'],
            'mine': p['user'] == user,
            if (owner && p['user'] == null) 'invite': p['invite'],
          },
      ],
      'activities': [
        for (final j in jobs)
          {
            ...j,
            'status': status(j),
            'assigned': (j['staff'] as List).any(
              (k) => seats[k]['user'] == user,
            ),
            'staffName': [
              for (final k in j['staff']) seats[k]['name'],
            ].join(', '),
          },
      ],
      'incidents': [
        for (final w in issues)
          {
            for (final key in [
              'id',
              'scope',
              'target',
              'from',
              'until',
              'approved',
              'at',
            ])
              key: w[key],
            ...priority(w),
            if (owner || w['actor'] == user) 'note': w['note'],
          },
      ],
      if (owner) ...{
        'communications': s['communications'],
        'clientEmail': s['clientEmail'],
        'audit': s['audit'],
        'traces': s['traces'] ?? [],
      },
    };
  }
}
