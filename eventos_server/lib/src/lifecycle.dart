import 'recovery.dart';

/// Only explicitly approved, server-rendered public facts can enter this payload.
String clientCopy(Recovery plan) {
  if (plan.state['activities'] != null) {
    final jobs =
        Timeline(plan, 0).jobs.where((j) => j['status'] != 'cancelled').toList()
          ..sort((a, b) => a['start'].compareTo(b['start']));
    if (jobs.isEmpty) return '';
    final finish = jobs
        .map((a) => Timeline(plan, 0).end(a))
        .reduce((a, b) => a > b ? a : b);
    String stamp(int n) =>
        DateTime.fromMillisecondsSinceEpoch(n, isUtc: true).toIso8601String();
    return 'Official schedule · revision ${plan.state["official"]}. ${jobs.length} activities. First start ${stamp(jobs.first["start"])}. Planned finish ${stamp(finish)}.';
  }
  final end = plan.people
      .map(
        (p) => plan.startAt(p['live']) + (taskOf(p)['minutes'] as int) * 60000,
      )
      .reduce((a, b) => a > b ? a : b);
  final date = DateTime.fromMillisecondsSinceEpoch(
    end,
    isUtc: true,
  ).toIso8601String();
  final editorial = plan.state['performance']?['editorial'];
  if (editorial?['version'] == plan.version &&
      editorial?['style'] == 'considerate') {
    return 'Thank you for your flexibility. The organizer has approved revision ${plan.version}. '
        'Please plan for an updated finish at $date. No reply is required. '
        'If this affects your arrangements, please contact the organizer.';
  }
  return 'The organizer has approved a revised schedule (revision ${plan.state["official"]}). '
      'The updated planned finish is $date. No action is required from you. '
      'Please contact the organizer if this affects your arrangements.';
}

Data? operationEvent(Recovery plan, int id, Data event) {
  final kind = event['kind'];
  final index = event['index'];
  final snap = plan.state['performance'];
  if (![
    'task_completed',
    'related_report',
    'priority_increased',
    'staff_reassigned',
    'incident_escalated',
    'incident_reported',
    'report_generated',
    'proposed',
    'replanning_infeasible',
    'committed',
    'email_approved',
  ].contains(kind)) {
    return null;
  }
  return {
    'eventId': id,
    'version': event['version'],
    'kind': kind,
    'index': index,
    'at': event['at'],
    'operationId': '$id-${event["version"]}-$kind-${event["at"]}-$index',
    if (kind == 'task_completed') ...{
      'ready': [
        for (final j in plan.downstream(index))
          if (taskOf(plan.people[j])['status'] == 'ready' &&
              plan.prerequisites(j))
            j,
      ],
      'waiting': [
        for (final j in plan.downstream(index))
          if (!plan.prerequisites(j)) j,
      ],
    },
    if (kind == 'staff_reassigned')
      'staff': taskOf(plan.people[index])['staff'],
    if ([
      'related_report',
      'priority_increased',
      'incident_escalated',
    ].contains(kind))
      'score': plan.incidents.lastWhere(
        (i) => i['index'] == index && i['outcome'] == 'review',
      )['score'],
    if (kind == 'incident_reported') 'impact': plan.incidents.last['impact'],
    if (kind == 'proposed' || kind == 'replanning_infeasible')
      'feasibility': kind == 'proposed'
          ? 'complete'
          : ((plan.state['partial'] as List?)?.indexed.any(
                  (x) => plan.people[x.$1]['disrupted'] && x.$2 >= 0,
                ) ??
                false)
          ? 'partial'
          : 'infeasible',
    if (kind == 'report_generated')
      'metrics': {
        for (final k in [
          'activities',
          'completed',
          'unresolved',
          'late',
          'delay',
          'failures',
          'openIssues',
        ])
          k: snap[k],
      },
    if (kind == 'email_approved') ...{
      'to': plan.state['clientEmail'],
      'message': clientCopy(plan),
      'approved': true,
    },
  };
}

String expectedAction(Data event) => switch (event['kind']) {
  'task_completed' =>
    (event['ready'] as List).isEmpty ? 'wait' : 'release_ready',
  'related_report' => 'append_evidence',
  'priority_increased' => 'refresh_queue',
  'staff_reassigned' => 'notify_assignee',
  'incident_escalated' => 'alert_organizer',
  'incident_reported' => 'request_review',
  'report_generated' =>
    event['metrics']['unresolved'] == 0 && event['metrics']['openIssues'] == 0
        ? 'final_review'
        : 'follow_up',
  'proposed' => 'seek_approval',
  'replanning_infeasible' =>
    event['feasibility'] == 'partial'
        ? 'review_partial'
        : 'manual_intervention',
  'committed' => 'publish_revision',
  'email_approved' => 'provider_accepted',
  _ => 'invalid',
};

Future<String> orchestrate(
  Data event, {
  required Future<String?> Function(Data) send,
}) async {
  final expected = expectedAction(event);
  if (expected == 'invalid') return 'failed';
  for (var i = 0; i < 2; i++) {
    final answer = await send(event);
    if (answer == expected) return expected;
    if (answer != null) break;
  }
  return 'failed';
}
