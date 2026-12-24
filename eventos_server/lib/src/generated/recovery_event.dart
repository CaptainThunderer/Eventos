/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'package:serverpod/serverpod.dart' as _is;

abstract class RecoveryEvent
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  RecoveryEvent._({
    this.id,
    required this.owner,
    required this.data,
    this.expires,
    this.joinCode,
  });

  factory RecoveryEvent({
    int? id,
    required String owner,
    required String data,
    DateTime? expires,
    String? joinCode,
  }) = _RecoveryEventImpl;

  factory RecoveryEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return RecoveryEvent(
      id: jsonSerialization['id'] as int?,
      owner: jsonSerialization['owner'] as String,
      data: jsonSerialization['data'] as String,
      expires: jsonSerialization['expires'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['expires']),
      joinCode: jsonSerialization['joinCode'] as String?,
    );
  }

  static final t = RecoveryEventTable();

  static const db = RecoveryEventRepository._();

  @override
  int? id;

  String owner;

  String data;

  DateTime? expires;

  String? joinCode;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [RecoveryEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  RecoveryEvent copyWith({
    int? id,
    String? owner,
    String? data,
    DateTime? expires = const _is.$UndefinedDateTime(),
    String? joinCode,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RecoveryEvent',
      if (id != null) 'id': id,
      'owner': owner,
      'data': data,
      if (expires != null) 'expires': expires?.toJson(),
      if (joinCode != null) 'joinCode': joinCode,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static RecoveryEventInclude include() {
    return RecoveryEventInclude._();
  }

  static RecoveryEventIncludeList includeList({
    _is.WhereExpressionBuilder<RecoveryEventTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RecoveryEventTable>? orderBy,
    _is.OrderByListBuilder<RecoveryEventTable>? orderByList,
    RecoveryEventInclude? include,
  }) {
    return RecoveryEventIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(RecoveryEvent.t),
      orderByList: orderByList?.call(RecoveryEvent.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RecoveryEventImpl extends RecoveryEvent {
  _RecoveryEventImpl({
    int? id,
    required String owner,
    required String data,
    DateTime? expires,
    String? joinCode,
  }) : super._(
         id: id,
         owner: owner,
         data: data,
         expires: expires,
         joinCode: joinCode,
       );

  /// Returns a shallow copy of this [RecoveryEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  RecoveryEvent copyWith({
    Object? id = _Undefined,
    String? owner,
    String? data,
    DateTime? expires = const _is.$UndefinedDateTime(),
    Object? joinCode = _Undefined,
  }) {
    return RecoveryEvent(
      id: id is int? ? id : this.id,
      owner: owner ?? this.owner,
      data: data ?? this.data,
      expires: expires is _is.UndefinedSentinel ? this.expires : expires,
      joinCode: joinCode is String? ? joinCode : this.joinCode,
    );
  }
}

class RecoveryEventUpdateTable extends _is.UpdateTable<RecoveryEventTable> {
  RecoveryEventUpdateTable(super.table);

  _is.ColumnValue<String, String> owner(String value) => _is.ColumnValue(
    table.owner,
    value,
  );

  _is.ColumnValue<String, String> data(String value) => _is.ColumnValue(
    table.data,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> expires(DateTime? value) =>
      _is.ColumnValue(
        table.expires,
        value,
      );

  _is.ColumnValue<String, String> joinCode(String? value) => _is.ColumnValue(
    table.joinCode,
    value,
  );
}

class RecoveryEventTable extends _is.Table<int?> {
  RecoveryEventTable({super.tableRelation})
    : super(tableName: 'recovery_event') {
    updateTable = RecoveryEventUpdateTable(this);
    owner = _is.ColumnString(
      'owner',
      this,
    );
    data = _is.ColumnString(
      'data',
      this,
    );
    expires = _is.ColumnDateTime(
      'expires',
      this,
    );
    joinCode = _is.ColumnString(
      'joinCode',
      this,
    );
  }

  late final RecoveryEventUpdateTable updateTable;

  late final _is.ColumnString owner;

  late final _is.ColumnString data;

  late final _is.ColumnDateTime expires;

  late final _is.ColumnString joinCode;

  @override
  List<_is.Column> get columns => [
    id,
    owner,
    data,
    expires,
    joinCode,
  ];
}

class RecoveryEventInclude extends _is.IncludeObject {
  RecoveryEventInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => RecoveryEvent.t;
}

class RecoveryEventIncludeList extends _is.IncludeList {
  RecoveryEventIncludeList._({
    _is.WhereExpressionBuilder<RecoveryEventTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(RecoveryEvent.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => RecoveryEvent.t;
}

class RecoveryEventRepository {
  const RecoveryEventRepository._();

  /// Returns a list of [RecoveryEvent]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<RecoveryEvent>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RecoveryEventTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RecoveryEventTable>? orderBy,
    _is.OrderByListBuilder<RecoveryEventTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<RecoveryEvent>(
      where: where?.call(RecoveryEvent.t),
      orderBy: orderBy?.call(RecoveryEvent.t),
      orderByList: orderByList?.call(RecoveryEvent.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [RecoveryEvent]s matching the given query parameters every time the
  /// source tables are modified.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// Use [throttle] to specify the minimum interval between queries. It can
  /// also be set to `null`, in which case the stream will only be throttled
  /// when its subscription is paused.
  ///
  /// Source tables are collected from the queried table, [where], [orderBy],
  /// [orderByList], and the [include] graph. [alsoTriggerOnTables] is added
  /// to that set. Pass [Table] instances such as `RecoveryEvent.t`.
  ///
  /// Raw [Expression] SQL is not inspected. Tables referenced only in raw
  /// SQL must be passed via [alsoTriggerOnTables].
  ///
  /// The stream always reads committed state and never joins an ambient
  /// [Transaction]. Emissions for a write fire after that write commits.
  ///
  /// Currently only supported on SQLite. Calling this method on PostgreSQL
  /// throws an [UnsupportedError].
  ///
  /// ```dart
  /// var subscription = Persons.db.watch(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// ).listen((persons) {
  ///   // Handle the latest matching rows.
  /// });
  /// ```
  _ida.Stream<List<RecoveryEvent>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RecoveryEventTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RecoveryEventTable>? orderBy,
    _is.OrderByListBuilder<RecoveryEventTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<RecoveryEvent>(
      where: where?.call(RecoveryEvent.t),
      orderBy: orderBy?.call(RecoveryEvent.t),
      orderByList: orderByList?.call(RecoveryEvent.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [RecoveryEvent] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<RecoveryEvent?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RecoveryEventTable>? where,
    int? offset,
    _is.OrderByBuilder<RecoveryEventTable>? orderBy,
    _is.OrderByListBuilder<RecoveryEventTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<RecoveryEvent>(
      where: where?.call(RecoveryEvent.t),
      orderBy: orderBy?.call(RecoveryEvent.t),
      orderByList: orderByList?.call(RecoveryEvent.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [RecoveryEvent] by its [id] or null if no such row exists.
  Future<RecoveryEvent?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<RecoveryEvent>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [RecoveryEvent]s in the list and returns the inserted rows.
  ///
  /// The returned [RecoveryEvent]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RecoveryEvent>> insert(
    _is.DatabaseSession session,
    List<RecoveryEvent> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<RecoveryEvent>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [RecoveryEvent] and returns the inserted row.
  ///
  /// The returned [RecoveryEvent] will have its `id` field set.
  Future<RecoveryEvent> insertRow(
    _is.DatabaseSession session,
    RecoveryEvent row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<RecoveryEvent>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [RecoveryEvent]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [RecoveryEvent]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RecoveryEvent>> upsert(
    _is.DatabaseSession session,
    List<RecoveryEvent> rows, {
    required _is.ColumnSelections<RecoveryEventTable> conflictColumns,
    _is.ColumnSelections<RecoveryEventTable>? updateColumns,
    _is.WhereExpressionBuilder<RecoveryEventTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<RecoveryEvent>(
      rows,
      conflictColumns: conflictColumns(RecoveryEvent.t),
      updateColumns: updateColumns?.call(RecoveryEvent.t),
      updateWhere: updateWhere?.call(RecoveryEvent.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [RecoveryEvent] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [RecoveryEvent] will have its `id` field set.
  Future<RecoveryEvent?> upsertRow(
    _is.DatabaseSession session,
    RecoveryEvent row, {
    required _is.ColumnSelections<RecoveryEventTable> conflictColumns,
    _is.ColumnSelections<RecoveryEventTable>? updateColumns,
    _is.WhereExpressionBuilder<RecoveryEventTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<RecoveryEvent>(
      row,
      conflictColumns: conflictColumns(RecoveryEvent.t),
      updateColumns: updateColumns?.call(RecoveryEvent.t),
      updateWhere: updateWhere?.call(RecoveryEvent.t),
      transaction: transaction,
    );
  }

  /// Updates all [RecoveryEvent]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RecoveryEvent>> update(
    _is.DatabaseSession session,
    List<RecoveryEvent> rows, {
    _is.ColumnSelections<RecoveryEventTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<RecoveryEvent>(
      rows,
      columns: columns?.call(RecoveryEvent.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [RecoveryEvent]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<RecoveryEvent> updateRow(
    _is.DatabaseSession session,
    RecoveryEvent row, {
    _is.ColumnSelections<RecoveryEventTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<RecoveryEvent>(
      row,
      columns: columns?.call(RecoveryEvent.t),
      transaction: transaction,
    );
  }

  /// Updates a single [RecoveryEvent] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<RecoveryEvent?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<RecoveryEventUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<RecoveryEvent>(
      id,
      columnValues: columnValues(RecoveryEvent.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [RecoveryEvent]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RecoveryEvent>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<RecoveryEventUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<RecoveryEventTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RecoveryEventTable>? orderBy,
    _is.OrderByListBuilder<RecoveryEventTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<RecoveryEvent>(
      columnValues: columnValues(RecoveryEvent.t.updateTable),
      where: where(RecoveryEvent.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(RecoveryEvent.t),
      orderByList: orderByList?.call(RecoveryEvent.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [RecoveryEvent]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RecoveryEvent>> delete(
    _is.DatabaseSession session,
    List<RecoveryEvent> rows, {
    _is.OrderByBuilder<RecoveryEventTable>? orderBy,
    _is.OrderByListBuilder<RecoveryEventTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<RecoveryEvent>(
      rows,
      orderBy: orderBy?.call(RecoveryEvent.t),
      orderByList: orderByList?.call(RecoveryEvent.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [RecoveryEvent].
  Future<RecoveryEvent> deleteRow(
    _is.DatabaseSession session,
    RecoveryEvent row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<RecoveryEvent>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RecoveryEvent>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<RecoveryEventTable> where,
    _is.OrderByBuilder<RecoveryEventTable>? orderBy,
    _is.OrderByListBuilder<RecoveryEventTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<RecoveryEvent>(
      where: where(RecoveryEvent.t),
      orderBy: orderBy?.call(RecoveryEvent.t),
      orderByList: orderByList?.call(RecoveryEvent.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RecoveryEventTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<RecoveryEvent>(
      where: where?.call(RecoveryEvent.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [RecoveryEvent] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<RecoveryEventTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<RecoveryEvent>(
      where: where(RecoveryEvent.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
