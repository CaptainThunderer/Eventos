import 'dart:convert';
import 'dart:math';

part 'conflict_policy.dart';

typedef Data = Map<String, dynamic>;

String ticket() {
  final random = Random.secure();
  return base64Url.encode(List.generate(18, (_) => random.nextInt(256)));
}

/// One exclusive room per event. Slot indices are 15 minutes from start.
/// Search the small remaining window, keeping unaffected bookings fixed.
List<int>? optimize(
  List<Data> people,
  int closed, {
  int? repair,
  int earliest = 0,
}) {
  List<int>? best;
  var score = 1 << 30;
  final chosen = <int>[];
  void search(int i, int cost) {
    if (cost >= score) return;
    if (i == people.length) {
      score = cost;
      best = List.of(chosen);
      return;
    }
    final p = people[i];
    if (!p['disrupted']) {
      chosen.add(p['live']);
      search(i + 1, cost);
      chosen.removeLast();
      return;
    }
    for (
      var slot = max(closed, earliest);
      slot < people.length + closed + 2;
      slot++
    ) {
      if (repair != null && i != repair && p['offer'] != slot) continue;
      if (chosen.contains(slot) ||
          people.any((q) => !q['disrupted'] && q['live'] == slot) ||
          (p['blocked'] as List).contains(slot)) {
        continue;
      }
      final delay = max(0, slot - (p['original'] as int));
      final penalty = p['status'] == 'accepted' && p['offer'] != slot
          ? 10000
          : 0;
      chosen.add(slot);
      search(
        i + 1,
        cost +
            delay * delay +
            penalty +
            (p["offer"] != null && p["offer"] != slot ? 1 : 0),
      );
      chosen.removeLast();
    }
  }

  search(0, 0);
  return best;
}

class Recovery {
  Recovery(this.state) {
    state['reports'] ??= [];
    state['official'] ??= phase == 'committed' ? version : 0;
    state['expertPolicy'] ??= false;
    state['closed'] ??= 0;
    for (final p in people) {
      p['role'] ??= 'Participant';
    }
  }
  final Data state;
  List<Data> get people => (state['people'] as List).cast<Data>();
  Iterable<Data> get affected => people.where((p) => p['disrupted']);
  int get version => state['version'];
  String get phase => state['phase'];
  final events = <Data>[];
  static Recovery setup(String name, List<String> names, int start) {
    if (name.trim().isEmpty ||
        name.length > 80 ||
        names.length < 2 ||
        names.length > 5 ||
        names.any((n) => n.trim().isEmpty || n.length > 40) ||
        names.toSet().length != names.length) {
      throw ArgumentError('Check event and participant names');
    }
    return Recovery({
      'name': name,
      'start': start,
      'phase': 'scheduled',
      'version': 0,
      'audit': [],
      'preserved': 0,
      'repeats': 0,
      'delay': 0,
      'people': [
        for (var i = 0; i < names.length; i++)
          <String, dynamic>{
            'name': names[i],
            'original': i,
            'live': i,
            'disrupted': false,
            'invite': ticket(),
            'status': 'scheduled',
            'blocked': [],
            'sent': 0,
          },
      ],
    });
  }

  void record(String kind, int now, {Data? person, String? detail}) {
    final entry = {
      'kind': kind,
      'at': now,
      'version': version,
      if (person != null) 'index': people.indexOf(person),
      'detail': ?detail,
    };
    (state['audit'] as List).add(entry);
    events.add(entry);
  }

  void disrupt(int count, int now) {
    if (phase != 'scheduled' || count < 1 || count > people.length) {
      throw StateError('Invalid disruption');
    }
    closeReviews(now);
    state['closed'] = count;
    state['began'] = now;
    for (final p in people.take(count)) {
      p['disrupted'] = true;
    }
    plan(now);
  }

  void release() {
    state.remove('deadline');
    for (final p in people) {
      p.remove('token');
    }
  }

  void escalate(int now) {
    release();
    state['phase'] = 'intervention';
    record('human_intervention_required', now);
  }

  void plan(int now, {int? repair}) {
    release();
    if (version >= 3) {
      state['problem'] =
          'Three proposals exhausted. Coordinate a replacement session.';
      record('maximum_recovery_attempts_reached', now);
      escalate(now);
      return;
    }
    final earliest = ((now - (state['start'] as int)) / 900000).floor() + 1;
    final slots =
        optimize(people, state['closed'], repair: repair, earliest: earliest) ??
        (repair == null
            ? null
            : optimize(people, state['closed'], earliest: earliest));
    if (slots == null) {
      state['problem'] =
          'No distinct future slots fit the approved availability windows, fixed bookings and room opening within the $horizon-slot schedule. Coordinate a replacement session.';
      record('replanning_infeasible', now);
      escalate(now);
      return;
    }
    state['version'] = version + 1;
    state['phase'] = 'draft';
    for (final p in affected) {
      final next = slots[people.indexOf(p)];
      if (p['status'] == 'accepted' && p['offer'] == next) {
        state['preserved']++;
      } else {
        if (p['status'] == 'accepted') {
          record(
            'acknowledgment_changed',
            now,
            person: p,
            detail: 'No feasible repair kept all confirmed times',
          );
        }
        p['status'] = 'awaiting approval';
      }
      p['offer'] = next;
    }
    state['delay'] = affected.fold<int>(
      0,
      (total, p) =>
          total + 15 * max(0, (p['offer'] as int) - (p['original'] as int)),
    );
    record('proposed', now);
  }

  void approve(int minutes, int now, String actor) {
    if (phase != 'draft' || minutes < 1 || minutes > 60) {
      throw StateError('Invalid approval');
    }
    final first = affected.map<int>((p) => p['offer']).reduce(min);
    final cutoff = (state['start'] as int) + first * 900000;
    if (now >= cutoff) {
      escalate(now);
      return;
    }
    state['phase'] = 'open';
    state['deadline'] = min(now + minutes * 60000, cutoff);
    record('approved', now, detail: actor);
    for (final p in affected.where((p) => p['status'] != 'accepted')) {
      p['status'] = 'pending';
      p['token'] = ticket();
      if (p['sent']++ > 0) state['repeats']++;
      record('notify', now, person: p);
    }
  }

  void expire(int now) {
    closeReviews(now, expired: true);
    if (phase != 'open' || now < state['deadline']) return;
    for (final p in affected.where((p) => p['status'] == 'pending')) {
      p['status'] = 'timeout';
      record('acknowledgment_timeout', now, person: p);
    }
    escalate(now);
  }

  bool respond(Data p, int v, String action, int now) {
    expire(now);
    if (phase != 'open' ||
        v != version ||
        !p['disrupted'] ||
        !['pending', 'delivery failed'].contains(p['status']) ||
        action == 'failed' && p['status'] == 'delivery failed') {
      events.add({'kind': 'stale_response', 'version': v, 'at': now});
      return false;
    }
    switch (action) {
      case 'accept':
        p['status'] = 'accepted';
        record('proposal_accepted', now, person: p);
        break;
      case 'failed':
        p['status'] = 'delivery failed';
        record('notification_failure', now, person: p);
      default:
        return false;
    }
    return true;
  }

  void commit(int now, {String? reason, String? actor}) {
    if (pending.isNotEmpty ||
        state['problem'] != null ||
        phase != 'open' && phase != 'intervention' ||
        !(state['audit'] as List).any(
          (e) => e['kind'] == 'approved' && e['version'] == version,
        ) ||
        affected.any((p) => p['status'] == 'rejected' || p['offer'] == null)) {
      throw StateError('No valid proposal');
    }
    if (reason != null) {
      if (reason.trim().isEmpty || reason.length > 250 || actor == null) {
        throw ArgumentError('Reason required');
      }
      record('override', now, detail: '$actor • $reason');
    } else if (!affected.every((p) => p['status'] == 'accepted')) {
      throw StateError('Not ready');
    }
    // Revalidate even when reacquiring expired holds for an override.
    final used = <int>{};
    final closing = state['closed'] as int;
    for (final p in people) {
      final slot = p['disrupted'] ? p['offer'] : p['live'];
      if (slot < closing ||
          p['disrupted'] && state['start'] + slot * 900000 <= now ||
          !used.add(slot) ||
          (p['blocked'] as List).contains(slot)) {
        throw StateError('Conflict');
      }
    }
    for (final p in affected.toList()) {
      p['live'] = p['offer'];
      p['disrupted'] = false;
    }
    release();
    state['official'] = version;
    state['phase'] = 'committed';
    state['ended'] = now;
    record('committed', now, detail: actor);
  }

  Data view(String user, bool owner, int now) {
    final visible = owner || phase != 'draft';
    final reviewer = owner || coordinator(user);
    return {
      ...state,
      if (!owner) 'audit': [],
      'owner': owner,
      'coordinator': coordinator(user),
      'horizon': horizon,
      'reports': [
        for (final r in reports)
          if (reviewer || people[r['index']]['user'] == user)
            {
              for (final e in r.entries)
                if (owner || !['reporter', 'actor'].contains(e.key))
                  e.key: e.value,
            },
      ],
      'ready':
          owner &&
          phase == 'open' &&
          pending.isEmpty &&
          affected.every((p) => p['status'] == 'accepted'),
      'canOverride':
          owner &&
          pending.isEmpty &&
          state['problem'] == null &&
          (phase == 'open' || phase == 'intervention') &&
          affected.every(
            (p) =>
                p['offer'] != null &&
                p['status'] != 'rejected' &&
                state['start'] + p['offer'] * 900000 > now,
          ),
      'now': now,
      'conflicts': people
          .where(
            (p) =>
                p['disrupted'] && p['status'] != 'accepted' ||
                pending.any((r) => r['index'] == people.indexOf(p)),
          )
          .length,
      'people': [
        for (final p in people)
          {
            'name': p['name'],
            'role': p['role'],
            'live': p['live'],
            'disrupted': p['disrupted'],
            'mine': p['user'] == user,
            if (owner && p['user'] == null) 'invite': p['invite'],
            if (visible && p['disrupted'] && state['problem'] == null)
              'offer': p['offer'],
            'status': visible || !p['disrupted'] || p['status'] == 'accepted'
                ? p['status']
                : 'under review',
          },
      ],
    };
  }
}
