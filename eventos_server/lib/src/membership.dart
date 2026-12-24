part of 'recovery.dart';

extension Membership on Recovery {
  List<Data> get applicants => (state['applicants'] ??= <Data>[]).cast<Data>();
  bool get settled =>
      ['scheduled', 'committed'].contains(phase) && pending.isEmpty;
  bool get finished => state['finishedAt'] != null;
  String get status => finished
      ? 'Completed'
      : startAt(0) > DateTime.now().millisecondsSinceEpoch
      ? 'Upcoming'
      : 'Active';

  String decideSeat(
    String action,
    int index,
    String applicant,
    String actor,
    int now,
  ) {
    final request = applicants
        .where((a) => a['account'] == applicant)
        .firstOrNull;
    if (request == null) return 'stale';
    if (action == 'assignSeat') {
      if (!settled ||
          index < 0 ||
          index >= people.length ||
          people.any((p) => p['user'] == applicant)) {
        return 'invalid';
      }
      final seat = people[index];
      if (seat['user'] != null ||
          seat['inactive'] == true ||
          taskOf(seat)['started'] != null) {
        return 'stale';
      }
      seat['user'] = applicant;
      seat['invite'] = ticket();
      record(
        'membership_approved',
        now,
        person: seat,
        detail: '$actor · $applicant · ${seat["role"]}',
      );
    } else {
      record('membership_declined', now, detail: '$actor · $applicant');
    }
    applicants.remove(request);
    return 'ok';
  }

  String editSeat(
    String action,
    int index,
    String detail,
    String actor,
    int now,
  ) {
    if (index < 0 || index >= people.length || (!settled && action != "role")) {
      return 'invalid';
    }
    final p = people[index];
    final linked = people.where((q) => q == p || taskOf(q)['staff'] == index);
    if (linked.any(
      (q) => ['in progress', 'blocked'].contains(taskOf(q)['status']),
    )) {
      return 'invalid';
    }
    final old = '${p["name"]} · ${p["role"]} · ${p["user"] ?? "unclaimed"}';
    if (action == 'deactivate') {
      if (linked.any((q) => taskOf(q)['status'] != 'completed')) {
        return 'invalid';
      }
      p['inactive'] = true;
      p.remove('user');
      p.remove('token');
      p.remove('invite');
    } else {
      if (p['inactive'] == true || taskOf(p)['status'] == 'completed') {
        return 'invalid';
      }
      if (action == 'rename') {
        final name = detail.trim();
        if (name.isEmpty ||
            name.length > 40 ||
            people.any(
              (q) => q != p && normalized(q['name']) == normalized(name),
            )) {
          return 'invalid';
        }
        p['name'] = name;
      } else if (action == 'role') {
        if (!roles.contains(detail)) return 'invalid';
        p['role'] = detail;
        if (p['user'] == null) p['invite'] = ticket();
      } else if (action == 'availability') {
        final slot = int.tryParse(detail);
        if (slot == null ||
            slot < 0 ||
            slot >= horizon ||
            startAt(slot) <= now ||
            p['blocked'].contains(slot)) {
          return 'invalid';
        }
        final affected = linked.where((q) => q['live'] == slot).toList();
        if (affected.any((q) => taskOf(q)['status'] == 'completed')) {
          return 'invalid';
        }
        p['blocked'].add(slot);
        if (affected.isNotEmpty) {
          for (final q in affected) {
            q['disrupted'] = true;
          }
          state['began'] = now;
          state.remove('ended');
          state['phase'] = 'replanning';
          record(
            'authorized_constraint',
            now,
            person: affected.first,
            detail: '$actor · $old · unavailable slot $slot',
          );
        }
      } else {
        return 'invalid';
      }
    }
    record(
      action == 'role' ? 'role_assigned' : 'roster_$action',
      now,
      person: p,
      detail: '$actor · $old · $detail',
    );
    return 'ok';
  }
}
