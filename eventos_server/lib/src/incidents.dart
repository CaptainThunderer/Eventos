part of 'recovery.dart';

String normalized(String text) =>
    text.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

const defaultPolicy = <String, dynamic>{
  'cooldown': 120,
  'threshold': 70,
  'weights': [10, 30, 20, 20, 20],
};

extension IncidentQueue on Recovery {
  Data get incidentPolicy => state['incidentPolicy'] ?? defaultPolicy;

  String setIncidentPolicy(Data? input, String actor, int now) {
    if (input == null) return 'invalid';
    final seconds = input['cooldown'],
        threshold = input['threshold'],
        weights = input['weights'];
    if (seconds is! int ||
        seconds < 1 ||
        seconds > 3600 ||
        threshold is! int ||
        threshold < 1 ||
        threshold > 100 ||
        weights is! List ||
        weights.length != 5 ||
        weights.any((w) => w is! int || w < 0 || w > 100) ||
        weights.cast<int>().reduce((a, b) => a + b) != 100 ||
        weights.first > 20) {
      return 'invalid';
    }
    state['incidentPolicy'] = {
      'cooldown': seconds,
      'threshold': threshold,
      'weights': weights,
    };
    record(
      'incident_policy',
      now,
      detail: '$actor · $seconds seconds · $threshold · $weights',
    );
    refreshPriorities(now);
    return 'ok';
  }

  List<Data> sources(Data issue) =>
      (issue['sources'] as List?)?.cast<Data>() ??
      [
        {
          for (final key in ['actor', 'note', 'at']) key: issue[key],
        },
      ];

  Data priority(Data issue, int now) {
    final i = issue['index'] as int;
    final t = taskOf(people[i]);
    final reports = sources(issue);
    final unique = reports.map((r) => r['actor']).toSet().length;
    final impacted = downstream(
      i,
    ).where((j) => taskOf(people[j])['status'] != 'completed').toList();
    final severity = issue['severity'] as int? ?? 1;
    final due = startAt(issue['slot']) + t['minutes'] * 60000;
    final factors = <String, num>{
      'Reporters': min(1, unique / 4),
      'Severity': severity / 3,
      'Dependencies': impacted.length / max(1, people.length - 1),
      'Urgency': (1 - (due - now) / 3600000).clamp(0, 1),
      'Impact': min(1, (issue['until'] - issue['slot']) / 4),
    };
    final weights = incidentPolicy['weights'] as List;
    var score = 0.0;
    for (final (j, factor) in factors.values.indexed) {
      score += factor * (weights[j] as int);
    }
    final protected = t['fixed'] || t['first'] > 0 || t['last'] != 99;
    return {
      'total': reports.length,
      'unique': unique,
      'factors': factors,
      'score': score.round(),
      'tier':
          (issue['emergency'] == true ? 100 : 0) +
          (protected ? 10 : 0) +
          t['priority'],
      'protected': protected,
      'impact': impacted,
    };
  }

  void refreshPriorities(int now) {
    for (final issue in incidents.where((x) => x['outcome'] == 'review')) {
      final rank = priority(issue, now);
      final score = rank['score'] as int;
      final previous = issue['score'] as int?;
      final p = people[issue['index']];
      issue['score'] = score;
      if (previous != null && previous < score) {
        record(
          'priority_increased',
          now,
          person: p,
          detail: '#${issue["id"]} · $previous → $score',
        );
      }
      if ((score >= incidentPolicy['threshold'] ||
              issue['emergency'] == true) &&
          issue['escalated'] != true) {
        issue['escalated'] = true;
        record(
          'incident_escalated',
          now,
          person: p,
          detail: '#${issue["id"]} · $score',
        );
      }
    }
  }

  String triage(int id, String action, String detail, String actor, int now) {
    if (id < 1 || id > incidents.length) return 'invalid';
    final issue = incidents[id - 1];
    if (issue['outcome'] != 'review') return 'stale';
    if (action == 'emergency') {
      if (detail.trim().isEmpty || detail.length > 200) return 'invalid';
      if (issue['emergency'] == true) return 'duplicate';
      issue['emergency'] = true;
      issue['severity'] = 3;
    } else {
      if (issue['emergency'] == true || !['1', '2', '3'].contains(detail)) {
        return 'invalid';
      }
      issue['severity'] = int.parse(detail);
    }
    record(
      action == 'emergency' ? 'emergency_escalation' : 'severity_verified',
      now,
      person: people[issue['index']],
      detail: '$actor · #$id · $detail',
    );
    refreshPriorities(now);
    return 'ok';
  }

  String submitIncident(
    int i,
    String action,
    Data input,
    String actor,
    int now,
  ) {
    final p = people[i], t = taskOf(p);
    final observing = action == 'observe';
    if (!observing && !assigned(i, actor)) return 'denied';
    if (input['emergency'] == true) return 'denied';
    final note = input['note'],
        delay = input['delay'],
        request = input['request'];
    final resource = input['resource'] ?? 'Event room',
        subject = input['subject'] ?? note;
    final kind = observing
        ? input['kind']
        : action == 'delayTask'
        ? 'Delay'
        : 'Blocker';
    if (note is! String ||
        note.trim().isEmpty ||
        note.length > 300 ||
        resource is! String ||
        resource.trim().isEmpty ||
        resource.length > 60 ||
        subject is! String ||
        subject.trim().isEmpty ||
        subject.length > 300 ||
        !['Delay', 'Blocker'].contains(kind) ||
        request != null &&
            (request is! String || request.isEmpty || request.length > 80) ||
        delay is! int ||
        delay < 1 ||
        delay > horizon) {
      return 'invalid';
    }
    final key = jsonEncode([
      action,
      i,
      input['revision'],
      kind,
      normalized(resource),
      normalized(subject),
      note.trim(),
      delay,
      input['incident'],
    ]);
    for (final issue in incidents) {
      for (final report in sources(issue)) {
        if (report['actor'] != actor) continue;
        if (request != null && report['request'] == request) {
          return report['key'] == key ? 'ok' : 'invalid';
        }
        if (report['key'] == key) return 'ok';
      }
    }
    final last = state['lastIncident']?[actor] as int?;
    if (last != null) {
      final wait = last + (incidentPolicy['cooldown'] as int) * 1000 - now;
      if (wait > 0) {
        throw IncidentCooldown(remainingSeconds: (wait / 1000).ceil());
      }
    }
    if (input['revision'] != t['revision']) return 'stale';
    if (!['scheduled', 'committed'].contains(phase) || p['disrupted']) {
      return 'invalid';
    }
    final related = incidents
        .where(
          (x) =>
              x['outcome'] == 'review' &&
              x['index'] == i &&
              x['version'] == version &&
              x['slot'] == p['live'] &&
              x['kind'] == kind &&
              normalized(x['resource'] ?? 'Event room') ==
                  normalized(resource) &&
              normalized(x['subject'] ?? x['note']) == normalized(subject) &&
              now - x['at'] <= 600000,
        )
        .lastOrNull;
    final source = <String, dynamic>{
      'actor': actor,
      'at': now,
      'note': note.trim(),
      'key': key,
      'request': request,
      'delay': delay,
    };
    if (related != null) {
      if (observing && input['incident'] != related['id']) return 'stale';
      related['sources'] = [...sources(related), source];
      record(
        'related_report',
        now,
        person: p,
        detail: '$actor · #${related["id"]}',
      );
    } else {
      if (observing ||
          !['pending', 'ready', 'in progress'].contains(t['status'])) {
        return 'invalid';
      }
      final issue = <String, dynamic>{
        'activity': t['title'],
        'id': incidents.length + 1,
        'index': i,
        'at': now,
        'actor': actor,
        'version': version,
        'slot': p['live'],
        'until': min(horizon, (p['live'] as int) + delay),
        'note': note.trim(),
        'impact': downstream(i),
        'kind': kind,
        'outcome': 'review',
        'publicSubject': input['subject'] != null,
        'resource': resource.trim(),
        'subject': subject.trim(),
        'sources': [source],
      };
      (state['incidents'] as List).add(issue);
      t['status'] = 'blocked';
      t['revision']++;
      record(
        'incident_reported',
        now,
        person: p,
        detail: '$actor · $kind · #${issue["id"]}',
      );
    }
    (state['lastIncident'] ??= <String, dynamic>{})[actor] = now;
    refreshPriorities(now);
    return 'ok';
  }

  List<Data> queue(String user, bool owner, int now) {
    final items = <Data>[
      for (final issue in incidents)
        if (owner || sources(issue).any((s) => s['actor'] == user))
          {
            for (final e in issue.entries)
              if (e.key != 'sources' &&
                  (owner || !['actor', 'reviewer', 'note'].contains(e.key)))
                e.key: e.value,
            if (!owner)
              'note': sources(
                issue,
              ).firstWhere((s) => s['actor'] == user)['note'],
            if (owner)
              'sources': [
                for (final s in sources(issue))
                  {
                    for (final k in ['actor', 'at', 'note', 'delay']) k: s[k],
                  },
              ],
            ...priority(issue, now),
          },
    ];
    items.sort((a, b) {
      for (final key in ['open', 'tier', 'score']) {
        int value(Data x) =>
            key == 'open' ? (x['outcome'] == 'review' ? 1 : 0) : x[key];
        final diff = value(b) - value(a);
        if (diff != 0) return diff;
      }
      return a['id'] - b['id'];
    });
    return items;
  }
}
