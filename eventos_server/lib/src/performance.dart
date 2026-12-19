part of 'recovery.dart';

extension Performance on Recovery {
  Data summarize(int now) {
    final tasks = people.map(taskOf).toList();
    final starts = tasks.map((t) => t['started']).whereType<int>().toList();
    final ends = tasks.map((t) => t['finished']).whereType<int>().toList();
    final late = <int>[];
    for (final (i, t) in tasks.indexed) {
      if (t['finished'] == null) continue;
      final due = startAt(people[i]['original']) + t['minutes'] * 60000;
      late.add(max(0, ((t['finished'] - due) / 60000).ceil() as int));
    }
    final audit = (state['audit'] as List).cast<Data>();
    final failures = (state['communications'] as List)
        .where((m) => m['status'] == 'failed')
        .length;
    final failedNotices = audit
        .where((a) => a['kind'] == 'notification_failure')
        .length;
    return {
      'at': now,
      'plannedMinutes': (tasks.length - 1) * 15 + tasks.last['minutes'],
      'actualMinutes': starts.isNotEmpty && ends.length == tasks.length
          ? ((ends.reduce(max) - starts.reduce(min)) / 60000).ceil()
          : null,
      'activities': tasks.length,
      'completed': ends.length,
      'unresolved': tasks.length - ends.length,
      'late': late.where((n) => n > 0).length,
      'delay': late.fold<int>(0, (a, b) => a + b),
      'changes': audit.where((a) => a['kind'] == 'assignment_changed').length,
      'attempts': version,
      'latency': state['ended'] == null
          ? null
          : (state['ended'] - state['began']) ~/ 1000,
      'failures': failures + failedNotices,
      'openIssues': incidents.where((r) => r['outcome'] != 'closed').length,
      'timeline': [
        for (final issue in incidents)
          {
            ...issue,
            'activity': issue['activity'] ?? tasks[issue['index']]['title'],
          },
      ],
      'decisions': [
        for (final a in audit)
          if ([
            'committed',
            'override',
            'approved',
            'authorized_constraint',
            'organizer_denial',
            'protection_changed',
            'incident_released',
            'replanning_infeasible',
          ].contains(a['kind']))
            a,
      ],
      'recommendations': <String>[
        if (late.any((n) => n > 0))
          'Add a buffer before the next dependent activity.',
        if (incidents.any((r) => (r['impact'] as List).isNotEmpty))
          'Review prerequisite handoffs with the affected staff.',
        if (failures + failedNotices > 0)
          'Verify delivery settings and maintain a backup contact channel.',
        if (incidents.isNotEmpty)
          'Assign a backup operator for activities with recorded incidents.',
        if (ends.length != tasks.length)
          'Collect missing completion records before drawing timing conclusions.',
      ],
    };
  }
}
