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

abstract class Handle implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Handle._({
    this.id,
    required this.username,
    required this.account,
    required this.loginAddress,
    required this.fullName,
    this.contact,
  });

  factory Handle({
    int? id,
    required String username,
    required String account,
    required String loginAddress,
    required String fullName,
    String? contact,
  }) = _HandleImpl;

  factory Handle.fromJson(Map<String, dynamic> jsonSerialization) {
    return Handle(
      id: jsonSerialization['id'] as int?,
      username: jsonSerialization['username'] as String,
      account: jsonSerialization['account'] as String,
      loginAddress: jsonSerialization['loginAddress'] as String,
      fullName: jsonSerialization['fullName'] as String,
      contact: jsonSerialization['contact'] as String?,
    );
  }

  static final t = HandleTable();

  static const db = HandleRepository._();

  @override
  int? id;

  String username;

  String account;

  String loginAddress;

  String fullName;

  String? contact;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Handle]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Handle copyWith({
    int? id,
    String? username,
    String? account,
    String? loginAddress,
    String? fullName,
    String? contact,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Handle',
      if (id != null) 'id': id,
      'username': username,
      'account': account,
      'loginAddress': loginAddress,
      'fullName': fullName,
      if (contact != null) 'contact': contact,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static HandleInclude include() {
    return HandleInclude._();
  }

  static HandleIncludeList includeList({
    _is.WhereExpressionBuilder<HandleTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HandleTable>? orderBy,
    _is.OrderByListBuilder<HandleTable>? orderByList,
    HandleInclude? include,
  }) {
    return HandleIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Handle.t),
      orderByList: orderByList?.call(Handle.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _HandleImpl extends Handle {
  _HandleImpl({
    int? id,
    required String username,
    required String account,
    required String loginAddress,
    required String fullName,
    String? contact,
  }) : super._(
         id: id,
         username: username,
         account: account,
         loginAddress: loginAddress,
         fullName: fullName,
         contact: contact,
       );

  /// Returns a shallow copy of this [Handle]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Handle copyWith({
    Object? id = _Undefined,
    String? username,
    String? account,
    String? loginAddress,
    String? fullName,
    Object? contact = _Undefined,
  }) {
    return Handle(
      id: id is int? ? id : this.id,
      username: username ?? this.username,
      account: account ?? this.account,
      loginAddress: loginAddress ?? this.loginAddress,
      fullName: fullName ?? this.fullName,
      contact: contact is String? ? contact : this.contact,
    );
  }
}

class HandleUpdateTable extends _is.UpdateTable<HandleTable> {
  HandleUpdateTable(super.table);

  _is.ColumnValue<String, String> username(String value) => _is.ColumnValue(
    table.username,
    value,
  );

  _is.ColumnValue<String, String> account(String value) => _is.ColumnValue(
    table.account,
    value,
  );

  _is.ColumnValue<String, String> loginAddress(String value) => _is.ColumnValue(
    table.loginAddress,
    value,
  );

  _is.ColumnValue<String, String> fullName(String value) => _is.ColumnValue(
    table.fullName,
    value,
  );

  _is.ColumnValue<String, String> contact(String? value) => _is.ColumnValue(
    table.contact,
    value,
  );
}

class HandleTable extends _is.Table<int?> {
  HandleTable({super.tableRelation}) : super(tableName: 'event_handle') {
    updateTable = HandleUpdateTable(this);
    username = _is.ColumnString(
      'username',
      this,
    );
    account = _is.ColumnString(
      'account',
      this,
    );
    loginAddress = _is.ColumnString(
      'loginAddress',
      this,
    );
    fullName = _is.ColumnString(
      'fullName',
      this,
    );
    contact = _is.ColumnString(
      'contact',
      this,
    );
  }

  late final HandleUpdateTable updateTable;

  late final _is.ColumnString username;

  late final _is.ColumnString account;

  late final _is.ColumnString loginAddress;

  late final _is.ColumnString fullName;

  late final _is.ColumnString contact;

  @override
  List<_is.Column> get columns => [
    id,
    username,
    account,
    loginAddress,
    fullName,
    contact,
  ];
}

class HandleInclude extends _is.IncludeObject {
  HandleInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Handle.t;
}

class HandleIncludeList extends _is.IncludeList {
  HandleIncludeList._({
    _is.WhereExpressionBuilder<HandleTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Handle.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Handle.t;
}

class HandleRepository {
  const HandleRepository._();

  /// Returns a list of [Handle]s matching the given query parameters.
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
  Future<List<Handle>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HandleTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HandleTable>? orderBy,
    _is.OrderByListBuilder<HandleTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Handle>(
      where: where?.call(Handle.t),
      orderBy: orderBy?.call(Handle.t),
      orderByList: orderByList?.call(Handle.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [Handle]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `Handle.t`.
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
  _ida.Stream<List<Handle>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HandleTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HandleTable>? orderBy,
    _is.OrderByListBuilder<HandleTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<Handle>(
      where: where?.call(Handle.t),
      orderBy: orderBy?.call(Handle.t),
      orderByList: orderByList?.call(Handle.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [Handle] matching the given query parameters.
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
  Future<Handle?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HandleTable>? where,
    int? offset,
    _is.OrderByBuilder<HandleTable>? orderBy,
    _is.OrderByListBuilder<HandleTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Handle>(
      where: where?.call(Handle.t),
      orderBy: orderBy?.call(Handle.t),
      orderByList: orderByList?.call(Handle.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Handle] by its [id] or null if no such row exists.
  Future<Handle?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Handle>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Handle]s in the list and returns the inserted rows.
  ///
  /// The returned [Handle]s will have their `id` fields set.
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
  Future<List<Handle>> insert(
    _is.DatabaseSession session,
    List<Handle> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Handle>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Handle] and returns the inserted row.
  ///
  /// The returned [Handle] will have its `id` field set.
  Future<Handle> insertRow(
    _is.DatabaseSession session,
    Handle row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Handle>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Handle]s in the list and returns the resulting rows.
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
  /// The returned [Handle]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Handle>> upsert(
    _is.DatabaseSession session,
    List<Handle> rows, {
    required _is.ColumnSelections<HandleTable> conflictColumns,
    _is.ColumnSelections<HandleTable>? updateColumns,
    _is.WhereExpressionBuilder<HandleTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Handle>(
      rows,
      conflictColumns: conflictColumns(Handle.t),
      updateColumns: updateColumns?.call(Handle.t),
      updateWhere: updateWhere?.call(Handle.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Handle] and returns the resulting row.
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
  /// The returned [Handle] will have its `id` field set.
  Future<Handle?> upsertRow(
    _is.DatabaseSession session,
    Handle row, {
    required _is.ColumnSelections<HandleTable> conflictColumns,
    _is.ColumnSelections<HandleTable>? updateColumns,
    _is.WhereExpressionBuilder<HandleTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Handle>(
      row,
      conflictColumns: conflictColumns(Handle.t),
      updateColumns: updateColumns?.call(Handle.t),
      updateWhere: updateWhere?.call(Handle.t),
      transaction: transaction,
    );
  }

  /// Updates all [Handle]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Handle>> update(
    _is.DatabaseSession session,
    List<Handle> rows, {
    _is.ColumnSelections<HandleTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Handle>(
      rows,
      columns: columns?.call(Handle.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Handle]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Handle> updateRow(
    _is.DatabaseSession session,
    Handle row, {
    _is.ColumnSelections<HandleTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Handle>(
      row,
      columns: columns?.call(Handle.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Handle] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Handle?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<HandleUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Handle>(
      id,
      columnValues: columnValues(Handle.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Handle]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Handle>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<HandleUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<HandleTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HandleTable>? orderBy,
    _is.OrderByListBuilder<HandleTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Handle>(
      columnValues: columnValues(Handle.t.updateTable),
      where: where(Handle.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Handle.t),
      orderByList: orderByList?.call(Handle.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Handle]s in the list and returns the deleted rows.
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
  Future<List<Handle>> delete(
    _is.DatabaseSession session,
    List<Handle> rows, {
    _is.OrderByBuilder<HandleTable>? orderBy,
    _is.OrderByListBuilder<HandleTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Handle>(
      rows,
      orderBy: orderBy?.call(Handle.t),
      orderByList: orderByList?.call(Handle.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Handle].
  Future<Handle> deleteRow(
    _is.DatabaseSession session,
    Handle row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Handle>(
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
  Future<List<Handle>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<HandleTable> where,
    _is.OrderByBuilder<HandleTable>? orderBy,
    _is.OrderByListBuilder<HandleTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Handle>(
      where: where(Handle.t),
      orderBy: orderBy?.call(Handle.t),
      orderByList: orderByList?.call(Handle.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HandleTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Handle>(
      where: where?.call(Handle.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Handle] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<HandleTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Handle>(
      where: where(Handle.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
