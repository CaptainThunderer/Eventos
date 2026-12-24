part of 'recovery.dart';

const categories = [
  'Existing commitment',
  'Judge or speaker unavailable',
  'Overlapping responsibility',
  'Accessibility or logistics',
  'Other',
];
const roles = ['Participant', 'Judge', 'Speaker', 'Employee', 'Coordinator'];

/// Reports and constraints live inside the same locked event as the schedule.
/// Windows are half-open ranges of 15-minute slots from the event start.
extension ConflictPolicy on Recovery {
  List<Data> get reports => (state['reports'] as List).cast<Data>();
  Iterable<Data> get pending => reports.where((r) => r['status'] == 'review');
  bool coordinator(String user) =>
      people.any((p) => p['user'] == user && p['role'] == 'Coordinator');
  int get horizon => people.length + (state['closed'] as int) + 2;
  int? get nextExpiry {
    final times = <int>[
      if (phase == 'open') state['deadline'],
      for (final r in pending) r['due'],
    ];
    return times.isEmpty ? null : times.reduce(min);
  }

  void finishReview(
    Data r,
    String decision,
    String actor,
    String reason,
    int now,
  ) {
    r.addAll({
      'status': decision,
      'actor': actor,
      'reason': reason,
      'decided': now,
    });
    record(
      'conflict_$decision',
      now,
      person: people[r['index']],
      detail: '#${r["id"]} · $actor · $reason',
    );
  }

  void closeReviews(int now, {bool expired = false}) {
    for (final r in pending.toList()) {
      if (expired && r['due'] > now) continue;
      finishReview(
        r,
        expired ? 'timeout' : 'stale',
        'system',
        expired ? 'Review deadline passed' : 'Schedule revision closed',
        now,
      );
      if (expired) {
        record('review_timeout', now, person: people[r['index']]);
        record('manual_escalation', now, person: people[r['index']]);
      }
    }
  }

  String report(
    Data p,
    int v,
    String payload,
    int now,
    String actor, {
    bool external = false,
  }) {
    if (v != version || !['scheduled', 'committed', 'open'].contains(phase)) {
      return 'stale';
    }
    final proposal = phase == 'open';
    if (proposal && !p['disrupted']) return 'invalid';
    if (payload.length > 1000) return 'invalid';
    dynamic input;
    try {
      input = jsonDecode(payload);
    } on FormatException {
      return 'invalid';
    }
    if (input is! Data ||
        input['slot'] is! int ||
        !['proposal', 'official'].contains(input['target'])) {
      return 'invalid';
    }
    final slot = proposal ? p['offer'] : p['live'];
    if (input['target'] != (proposal ? 'proposal' : 'official') ||
        input['slot'] != slot) {
      return 'stale';
    }
    final from = input['from'], to = input['to'], note = input['note'] ?? '';
    if (from is! int ||
        to is! int ||
        from < 0 ||
        from > slot ||
        to <= slot ||
        to > horizon ||
        !categories.contains(input['category']) ||
        note is! String ||
        note.length > 200) {
      return 'invalid';
    }
    final start = (state['start'] as int) + slot * 900000;
    if (start <= now) return 'stale';
    final index = people.indexOf(p);
    if (reports.any(
      (r) =>
          r['index'] == index &&
          r['revision'] == v &&
          r['target'] == input['target'],
    )) {
      return 'duplicate';
    }
    final r = <String, dynamic>{
      'id': reports.length + 1,
      'index': index,
      'revision': v,
      'slot': slot,
      'target': input['target'],
      'reporter': actor,
      'role': p['role'],
      'category': input['category'],
      'note': note.trim(),
      'from': from,
      'to': to,
      'created': now,
      'status': 'review',
      'due': min(
        now + 300000,
        proposal ? state['deadline'] as int : start as int,
      ),
    };
    (state['reports'] as List).add(r);
    record('conflict_reported', now, person: p, detail: '#${r["id"]} · $actor');
    // A delivery token can submit observations, never delegated authority.
    if (!external &&
        state['expertPolicy'] == true &&
        ['Judge', 'Speaker'].contains(p['role'])) {
      authorize(r, actor, 'Organizer delegated availability', now);
    } else {
      record('review_required', now, person: p);
    }
    return 'ok';
  }

  String decide(
    int id,
    int v,
    String action,
    String reason,
    String actor,
    int now,
  ) {
    if (v != version) return 'stale';
    if (id < 1 || id > reports.length) return 'invalid';
    final r = reports[id - 1];
    if (r['status'] != 'review' || r['revision'] != v || now >= r['due']) {
      return 'stale';
    }
    if (action == 'escalate') {
      if (r['escalated'] == true) return 'duplicate';
      r['escalated'] = true;
      record(
        'manual_escalation',
        now,
        person: people[r['index']],
        detail: actor,
      );
      return 'ok';
    }
    if (reason.trim().isEmpty || reason.length > 200) return 'invalid';
    if (action == 'denyConflict') {
      finishReview(r, 'denied', actor, reason.trim(), now);
      record('organizer_denial', now, person: people[r['index']]);
    } else if (action == 'approveConflict') {
      record('organizer_approval', now, person: people[r['index']]);
      authorize(r, actor, reason.trim(), now);
    } else {
      return 'invalid';
    }
    return 'ok';
  }

  void authorize(Data r, String actor, String reason, int now) {
    finishReview(r, 'approved', actor, reason, now);
    final p = people[r['index']];
    // The approved report is the source record. blocked is the solver projection.
    final blocked = p['blocked'] as List;
    for (int i = r['from']; i < r['to']; i++) {
      if (!blocked.contains(i)) blocked.add(i);
    }
    if (phase == 'scheduled' || phase == 'committed') {
      state['began'] = now;
      state.remove('ended');
    }
    p['disrupted'] = true;
    if (p['status'] == 'accepted') {
      record(
        'acknowledgment_changed',
        now,
        person: p,
        detail: 'Approved unavailability covers the acknowledged time',
      );
    }
    p['status'] = 'unavailable';
    record(
      'authorized_constraint',
      now,
      person: p,
      detail: '#${r["id"]} · $actor',
    );
    closeReviews(now);
    release();
    state['phase'] = 'replanning';
  }
}
