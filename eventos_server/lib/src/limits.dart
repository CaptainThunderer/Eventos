import 'package:serverpod/serverpod.dart';

/// Separate autocommit so a failed request cannot roll back its own limit.
Future<bool> permit(Session session, String subject, int maximum) async {
  final rows = await session.db.unsafeQuery("""
    INSERT INTO event_attempt (subject, since, hits) VALUES (@subject, now(), 1)
    ON CONFLICT (subject) DO UPDATE SET
      hits = CASE WHEN event_attempt.since <= now() - interval '1 minute'
        THEN 1 ELSE event_attempt.hits + 1 END,
      since = CASE WHEN event_attempt.since <= now() - interval '1 minute'
        THEN now() ELSE event_attempt.since END
    RETURNING hits
  """, parameters: QueryParameters.named({'subject': subject}));
  return (rows.single.first as int) <= maximum;
}
