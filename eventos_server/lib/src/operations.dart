part of 'recovery.dart';

const slotMs = 900000;
Data defaultTask(int i) => {
  'title': 'Activity ${i + 1}',
  'minutes': 15,
  'staff': i,
  'priority': 1,
  'fixed': false,
  'first': 0,
  'last': 99,
  'preferred': null,
  'requires': <int>[],
  'status': 'ready',
  'revision': 0,
};
Data taskOf(Data p) => p['task'] as Data;

bool legalSlot(List<Data> people, int index, int slot, int closed) {
  final p = people[index];
  final t = p['task'] as Data?;
  if (slot < closed || (p['blocked'] as List).contains(slot)) return false;
  if (t == null) return true;
  if ((t['fixed'] || ['completed', 'in progress'].contains(t['status'])) &&
      slot != p['live']) {
    return false;
  }
  if (slot < t['first'] || slot > t['last']) return false;
  return !(people[t['staff']]['blocked'] as List).contains(slot);
}

bool ordered(List<Data> people, List<int> slots) {
  for (final (i, slot) in slots.indexed) {
    if (slot < 0) continue;
    for (final j in people[i]['task']?['requires'] ?? const []) {
      if (j >= slots.length || slots[j] < 0 || slots[j] >= slot) return false;
    }
  }
  return true;
}

Data? objectInput(String raw) {
  if (raw.length > 3000) return null;
  try {
    final x = jsonDecode(raw);
    return x is Data ? x : null;
  } on FormatException {
    return null;
  }
}

extension Operations on Recovery {
  String appendActivity(String contact, int count, String actor, int now) {
    final name = contact.trim();
    if (count != people.length) return 'stale';
    if (phase != 'scheduled' ||
        count >= 5 ||
        startAt(0) <= now ||
        name.isEmpty ||
        name.length > 40 ||
        people.any((p) => p['name'] == name || taskOf(p)['started'] != null)) {
      return 'invalid';
    }
    final person = <String, dynamic>{
      'name': name,
      'original': count,
      'live': count,
      'disrupted': false,
      'invite': ticket(),
      'role': 'Participant',
      'status': 'scheduled',
      'blocked': <int>[],
      'sent': 0,
      'task': defaultTask(count),
    };
    (state['people'] as List).add(person);
    record('activity_added', now, person: person, detail: actor);
    return 'ok';
  }

  /// Rank existing, claimed staff by projected load, mildly preferring continuity.
  /// Assignment always requires an explicit organizer save.
  int? recommendedStaff(int i, List<int> load) {
    final p = people[i], t = taskOf(p);
    int? best;
    var cost = 1 << 30;
    for (final (j, staff) in people.indexed) {
      if (staff['user'] == null ||
          (staff['blocked'] as List).contains(p['live'])) {
        continue;
      }
      final projected =
          load[j] + (j == t['staff'] ? 0 : (t['minutes'] as int) + 3);
      if (projected < cost) {
        best = j;
        cost = projected;
      }
    }
    return best;
  }

  List<Data> get incidents => (state['incidents'] as List).cast<Data>();
  int startAt(int slot) => (state['start'] as int) + slot * slotMs;
  List<int> downstream(int root) {
    final seen = <int>{root};
    for (var i = root + 1; i < people.length; i++) {
      if ((taskOf(people[i])['requires'] as List).any(seen.contains)) {
        seen.add(i);
      }
    }
    return seen.skip(1).toList();
  }

  bool prerequisites(int i) => (taskOf(people[i])['requires'] as List).every(
    (j) => taskOf(people[j])['status'] == 'completed',
  );
  bool assigned(int i, String actor) =>
      people[taskOf(people[i])['staff']]['user'] == actor;
  void refreshReady(int now) {
    for (final (i, p) in people.indexed) {
      final t = taskOf(p);
      if (!['pending', 'ready'].contains(t['status'])) continue;
      final next = prerequisites(i) ? 'ready' : 'pending';
      if (next != t['status']) {
        t['status'] = next;
        t['revision']++;
        record(next == 'ready' ? 'task_ready' : 'task_waiting', now, person: p);
      }
    }
  }

  String configure(int i, Data input, String actor, int now) {
    if (!['scheduled', 'intervention', 'committed'].contains(phase)) {
      return 'invalid';
    }
    final p = people[i], old = taskOf(p);
    if (input['revision'] != old['revision']) return 'stale';
    if (['completed', 'in progress'].contains(old['status'])) return 'invalid';
    final title = input['title'],
        deps = input['requires'],
        staff = input['staff'],
        preferred = input['preferred'];
    if (title is! String ||
        title.trim().isEmpty ||
        title.length > 70 ||
        deps is! List ||
        deps.any(
          (j) => j is! int || j < 0 || j >= i || people[j]['live'] >= p['live'],
        ) ||
        deps.toSet().length != deps.length ||
        staff is! int ||
        staff < 0 ||
        staff >= people.length ||
        input['fixed'] is! bool ||
        ![
          'minutes',
          'priority',
          'first',
          'last',
        ].every((k) => input[k] is int) ||
        input['minutes'] < 1 ||
        input['minutes'] > 15 ||
        input['priority'] < 1 ||
        input['priority'] > 3 ||
        input['first'] < 0 ||
        input['first'] > p['live'] ||
        input['last'] < p['live'] ||
        (input['last'] != 99 && input['last'] >= horizon) ||
        preferred != null &&
            (preferred is! int || preferred < 0 || preferred >= horizon) ||
        !p['disrupted'] &&
            (people[staff]['blocked'] as List).contains(p['live'])) {
      return 'invalid';
    }
    final next = <String, dynamic>{
      ...old,
      for (final key in [
        'minutes',
        'priority',
        'first',
        'last',
        'fixed',
        'preferred',
        'requires',
        'staff',
      ])
        key: input[key],
      'title': title.trim(),
      'revision': old['revision'] + 1,
    };
    p['task'] = next;
    record(
      'task_configured',
      now,
      person: p,
      detail:
          '$actor · ${next["title"]} · staff ${staff + 1} · requires $deps · priority ${input["priority"]}',
    );
    if (old['fixed'] != next['fixed'] ||
        old['first'] != next['first'] ||
        old['last'] != next['last']) {
      record(
        'protection_changed',
        now,
        person: p,
        detail:
            '$actor · fixed ${old["fixed"]} → ${next["fixed"]} · slots ${old["first"]}–${old["last"]} → ${next["first"]}–${next["last"]}',
      );
    }
    if (old['staff'] != staff) {
      next['notice'] = 'Assigned to ${people[staff]["name"]} by the organizer.';
      record(
        'staff_reassigned',
        now,
        person: p,
        detail: '$actor · ${people[staff]["name"]}',
      );
    }
    refreshReady(now);
    return 'ok';
  }

  String execute(int i, String action, Data input, String actor, int now) {
    final p = people[i], t = taskOf(p);
    if (!assigned(i, actor)) return 'denied';
    if (input['revision'] != t['revision']) return 'stale';
    if (t['status'] == 'completed' || p['disrupted']) return 'invalid';
    if (action == 'startTask') {
      if (t['status'] != 'ready' || !prerequisites(i)) return 'invalid';
      t['started'] ??= now;
      t['status'] = 'in progress';
      record('task_started', now, person: p, detail: actor);
    } else if (action == 'finishTask') {
      if (t['status'] != 'in progress' || !prerequisites(i)) return 'invalid';
      t['finished'] = now;
      t['status'] = 'completed';
      record('task_completed', now, person: p, detail: actor);
      for (final incident in incidents.where(
        (r) => r['index'] == i && r['outcome'] != 'closed',
      )) {
        incident['outcome'] = 'closed';
        incident['resolved'] = now;
      }
      refreshReady(now);
    } else {
      if (!['scheduled', 'committed'].contains(phase) ||
          !['pending', 'ready', 'in progress'].contains(t['status'])) {
        return 'invalid';
      }
      final note = input['note'], delay = input['delay'];
      if (note is! String ||
          note.trim().isEmpty ||
          note.length > 300 ||
          delay is! int ||
          delay < 1 ||
          delay > horizon) {
        return 'invalid';
      }
      final until = min(horizon, (p['live'] as int) + delay);
      final impacted = downstream(i);
      final issue = <String, dynamic>{
        'activity': t['title'],
        'id': incidents.length + 1,
        'index': i,
        'at': now,
        'actor': actor,
        'version': version,
        'slot': p['live'],
        'until': until,
        'note': note.trim(),
        'impact': impacted,
        'kind': action == 'delayTask' ? 'Delay' : 'Blocker',
        'outcome': 'review',
      };
      (state['incidents'] as List).add(issue);
      t['status'] = 'blocked';
      record(
        'incident_reported',
        now,
        person: p,
        detail:
            '$actor · ${issue["kind"]} · ${impacted.length} dependent activities',
      );
    }
    t['revision']++;
    return 'ok';
  }

  String resolveIncident(
    int id,
    String action,
    String reason,
    String actor,
    int now,
  ) {
    if (id < 1 ||
        id > incidents.length ||
        reason.trim().isEmpty ||
        reason.length > 200) {
      return 'invalid';
    }
    final issue = incidents[id - 1];
    if (issue['outcome'] != 'review' ||
        !['scheduled', 'committed'].contains(phase)) {
      return 'stale';
    }
    final p = people[issue['index']], t = taskOf(p);
    if (t['status'] != 'blocked') return 'stale';
    issue.addAll({
      'decision': reason.trim(),
      'decided': now,
      'reviewer': actor,
    });
    if (action == 'resumeTask') {
      issue['outcome'] = 'resume';
      t['status'] = prerequisites(issue['index']) ? 'ready' : 'pending';
      record('incident_released', now, person: p, detail: '$actor · $reason');
    } else {
      issue['outcome'] = 'recovery';
      final until = issue['until'] as int;
      for (int j = issue['slot']; j < until; j++) {
        if (!(p['blocked'] as List).contains(j)) p['blocked'].add(j);
      }
      t['status'] = 'requires review';
      p['disrupted'] = true;
      state['began'] = now;
      state.remove('ended');
      closeReviews(now);
      record(
        'authorized_constraint',
        now,
        person: p,
        detail: '$actor · incident $id · $reason',
      );
      state['phase'] = 'replanning';
    }
    t['revision']++;
    return 'ok';
  }

  void includeDependents() {
    for (final (i, p) in people.indexed) {
      final t = taskOf(p);
      if (['completed', 'in progress'].contains(t['status'])) continue;
      if ((people[t['staff']]['blocked'] as List).contains(p['live'])) {
        p['disrupted'] = true;
      }
      if (!p['disrupted']) continue;
      for (final j in downstream(i)) {
        final child = taskOf(people[j]);
        if (!child['fixed'] &&
            !['completed', 'in progress'].contains(child['status'])) {
          people[j]['disrupted'] = true;
        }
      }
    }
  }

  List<int>? alternative(int i, int slot, int now) {
    if (i < 0 ||
        i >= people.length ||
        !people[i]['disrupted'] ||
        slot < 0 ||
        slot >= horizon) {
      return null;
    }
    return optimize(
      people,
      state['closed'],
      earliest: ((now - (state['start'] as int)) / slotMs).floor() + 1,
      forceIndex: i,
      forceSlot: slot,
    );
  }

  String propose(int i, int slot, String actor, int now) {
    if (!['draft', 'intervention'].contains(phase) || version >= 3) {
      return 'invalid';
    }
    final slots = alternative(i, slot, now);
    if (slots == null) return 'infeasible';
    if (phase == 'draft' &&
        affected.every((p) => p['offer'] == slots[people.indexOf(p)])) {
      return 'duplicate';
    }
    record(
      'organizer_alternative',
      now,
      person: people[i],
      detail: '$actor · slot $slot',
    );
    plan(now, selected: slots);
    return 'ok';
  }

  Data operationsView(String user, bool owner) {
    final load = List<int>.filled(people.length, 0);
    for (final p in people) {
      final t = taskOf(p);
      load[t['staff']] += t['minutes'] as int;
    }
    return {
      'tasks': [
        for (final (i, p) in people.indexed)
          {
            ...taskOf(p),
            'index': i,
            'assigned': assigned(i, user),
            if (owner) 'recommended': recommendedStaff(i, load),
            'staffName': people[taskOf(p)['staff']]['name'],
            'planned': startAt(p['live']),
            'due': startAt(p['live']) + taskOf(p)['minutes'] * 60000,
            'dependencies': [
              for (final j in taskOf(p)['requires']) taskOf(people[j])['title'],
            ],
            'options': owner && phase == 'draft' && state['options'] != null
                ? state['options'][i]
                : <int>[],
          },
      ],
      'workload': load,
      'incidents': [
        for (final issue in incidents)
          if (owner || issue['actor'] == user)
            {
              for (final e in issue.entries)
                if (owner || !['actor', 'reviewer'].contains(e.key))
                  e.key: e.value,
            },
      ],
    };
  }
}
