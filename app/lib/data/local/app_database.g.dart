// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ListsTable extends Lists with TableInfo<$ListsTable, ListRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ListsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _changedAtMeta = const VerificationMeta(
    'changedAt',
  );
  @override
  late final GeneratedColumn<String> changedAt = GeneratedColumn<String>(
    'changed_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<String> color = GeneratedColumn<String>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _groupIdMeta = const VerificationMeta(
    'groupId',
  );
  @override
  late final GeneratedColumn<String> groupId = GeneratedColumn<String>(
    'group_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isClosedMeta = const VerificationMeta(
    'isClosed',
  );
  @override
  late final GeneratedColumn<bool> isClosed = GeneratedColumn<bool>(
    'is_closed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_closed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isInboxMeta = const VerificationMeta(
    'isInbox',
  );
  @override
  late final GeneratedColumn<bool> isInbox = GeneratedColumn<bool>(
    'is_inbox',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_inbox" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _viewModeMeta = const VerificationMeta(
    'viewMode',
  );
  @override
  late final GeneratedColumn<String> viewMode = GeneratedColumn<String>(
    'view_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('list'),
  );
  static const VerificationMeta _smartListModeMeta = const VerificationMeta(
    'smartListMode',
  );
  @override
  late final GeneratedColumn<int> smartListMode = GeneratedColumn<int>(
    'smart_list_mode',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _groupByMeta = const VerificationMeta(
    'groupBy',
  );
  @override
  late final GeneratedColumn<String> groupBy = GeneratedColumn<String>(
    'group_by',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('none'),
  );
  static const VerificationMeta _sortByMeta = const VerificationMeta('sortBy');
  @override
  late final GeneratedColumn<String> sortBy = GeneratedColumn<String>(
    'sort_by',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('custom'),
  );
  static const VerificationMeta _sortDirMeta = const VerificationMeta(
    'sortDir',
  );
  @override
  late final GeneratedColumn<String> sortDir = GeneratedColumn<String>(
    'sort_dir',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('asc'),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<double> sortOrder = GeneratedColumn<double>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    createdAt,
    updatedAt,
    changedAt,
    version,
    name,
    color,
    groupId,
    isClosed,
    isInbox,
    viewMode,
    smartListMode,
    groupBy,
    sortBy,
    sortDir,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lists';
  @override
  VerificationContext validateIntegrity(
    Insertable<ListRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('changed_at')) {
      context.handle(
        _changedAtMeta,
        changedAt.isAcceptableOrUnknown(data['changed_at']!, _changedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_changedAtMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    if (data.containsKey('group_id')) {
      context.handle(
        _groupIdMeta,
        groupId.isAcceptableOrUnknown(data['group_id']!, _groupIdMeta),
      );
    }
    if (data.containsKey('is_closed')) {
      context.handle(
        _isClosedMeta,
        isClosed.isAcceptableOrUnknown(data['is_closed']!, _isClosedMeta),
      );
    }
    if (data.containsKey('is_inbox')) {
      context.handle(
        _isInboxMeta,
        isInbox.isAcceptableOrUnknown(data['is_inbox']!, _isInboxMeta),
      );
    }
    if (data.containsKey('view_mode')) {
      context.handle(
        _viewModeMeta,
        viewMode.isAcceptableOrUnknown(data['view_mode']!, _viewModeMeta),
      );
    }
    if (data.containsKey('smart_list_mode')) {
      context.handle(
        _smartListModeMeta,
        smartListMode.isAcceptableOrUnknown(
          data['smart_list_mode']!,
          _smartListModeMeta,
        ),
      );
    }
    if (data.containsKey('group_by')) {
      context.handle(
        _groupByMeta,
        groupBy.isAcceptableOrUnknown(data['group_by']!, _groupByMeta),
      );
    }
    if (data.containsKey('sort_by')) {
      context.handle(
        _sortByMeta,
        sortBy.isAcceptableOrUnknown(data['sort_by']!, _sortByMeta),
      );
    }
    if (data.containsKey('sort_dir')) {
      context.handle(
        _sortDirMeta,
        sortDir.isAcceptableOrUnknown(data['sort_dir']!, _sortDirMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ListRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ListRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
      changedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}changed_at'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color'],
      ),
      groupId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_id'],
      ),
      isClosed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_closed'],
      )!,
      isInbox: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_inbox'],
      )!,
      viewMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}view_mode'],
      )!,
      smartListMode: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}smart_list_mode'],
      )!,
      groupBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_by'],
      )!,
      sortBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_by'],
      )!,
      sortDir: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_dir'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $ListsTable createAlias(String alias) {
    return $ListsTable(attachedDatabase, alias);
  }
}

class ListRow extends DataClass implements Insertable<ListRow> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final String name;
  final String? color;
  final String? groupId;
  final bool isClosed;
  final bool isInbox;
  final String viewMode;
  final int smartListMode;
  final String groupBy;
  final String sortBy;
  final String sortDir;
  final double sortOrder;
  const ListRow({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.name,
    this.color,
    this.groupId,
    required this.isClosed,
    required this.isInbox,
    required this.viewMode,
    required this.smartListMode,
    required this.groupBy,
    required this.sortBy,
    required this.sortDir,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['created_at'] = Variable<String>(createdAt);
    map['updated_at'] = Variable<String>(updatedAt);
    map['changed_at'] = Variable<String>(changedAt);
    map['version'] = Variable<int>(version);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<String>(color);
    }
    if (!nullToAbsent || groupId != null) {
      map['group_id'] = Variable<String>(groupId);
    }
    map['is_closed'] = Variable<bool>(isClosed);
    map['is_inbox'] = Variable<bool>(isInbox);
    map['view_mode'] = Variable<String>(viewMode);
    map['smart_list_mode'] = Variable<int>(smartListMode);
    map['group_by'] = Variable<String>(groupBy);
    map['sort_by'] = Variable<String>(sortBy);
    map['sort_dir'] = Variable<String>(sortDir);
    map['sort_order'] = Variable<double>(sortOrder);
    return map;
  }

  ListsCompanion toCompanion(bool nullToAbsent) {
    return ListsCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      name: Value(name),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
      groupId: groupId == null && nullToAbsent
          ? const Value.absent()
          : Value(groupId),
      isClosed: Value(isClosed),
      isInbox: Value(isInbox),
      viewMode: Value(viewMode),
      smartListMode: Value(smartListMode),
      groupBy: Value(groupBy),
      sortBy: Value(sortBy),
      sortDir: Value(sortDir),
      sortOrder: Value(sortOrder),
    );
  }

  factory ListRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ListRow(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      name: serializer.fromJson<String>(json['name']),
      color: serializer.fromJson<String?>(json['color']),
      groupId: serializer.fromJson<String?>(json['groupId']),
      isClosed: serializer.fromJson<bool>(json['isClosed']),
      isInbox: serializer.fromJson<bool>(json['isInbox']),
      viewMode: serializer.fromJson<String>(json['viewMode']),
      smartListMode: serializer.fromJson<int>(json['smartListMode']),
      groupBy: serializer.fromJson<String>(json['groupBy']),
      sortBy: serializer.fromJson<String>(json['sortBy']),
      sortDir: serializer.fromJson<String>(json['sortDir']),
      sortOrder: serializer.fromJson<double>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String>(userId),
      'createdAt': serializer.toJson<String>(createdAt),
      'updatedAt': serializer.toJson<String>(updatedAt),
      'changedAt': serializer.toJson<String>(changedAt),
      'version': serializer.toJson<int>(version),
      'name': serializer.toJson<String>(name),
      'color': serializer.toJson<String?>(color),
      'groupId': serializer.toJson<String?>(groupId),
      'isClosed': serializer.toJson<bool>(isClosed),
      'isInbox': serializer.toJson<bool>(isInbox),
      'viewMode': serializer.toJson<String>(viewMode),
      'smartListMode': serializer.toJson<int>(smartListMode),
      'groupBy': serializer.toJson<String>(groupBy),
      'sortBy': serializer.toJson<String>(sortBy),
      'sortDir': serializer.toJson<String>(sortDir),
      'sortOrder': serializer.toJson<double>(sortOrder),
    };
  }

  ListRow copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    String? name,
    Value<String?> color = const Value.absent(),
    Value<String?> groupId = const Value.absent(),
    bool? isClosed,
    bool? isInbox,
    String? viewMode,
    int? smartListMode,
    String? groupBy,
    String? sortBy,
    String? sortDir,
    double? sortOrder,
  }) => ListRow(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    name: name ?? this.name,
    color: color.present ? color.value : this.color,
    groupId: groupId.present ? groupId.value : this.groupId,
    isClosed: isClosed ?? this.isClosed,
    isInbox: isInbox ?? this.isInbox,
    viewMode: viewMode ?? this.viewMode,
    smartListMode: smartListMode ?? this.smartListMode,
    groupBy: groupBy ?? this.groupBy,
    sortBy: sortBy ?? this.sortBy,
    sortDir: sortDir ?? this.sortDir,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  ListRow copyWithCompanion(ListsCompanion data) {
    return ListRow(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      name: data.name.present ? data.name.value : this.name,
      color: data.color.present ? data.color.value : this.color,
      groupId: data.groupId.present ? data.groupId.value : this.groupId,
      isClosed: data.isClosed.present ? data.isClosed.value : this.isClosed,
      isInbox: data.isInbox.present ? data.isInbox.value : this.isInbox,
      viewMode: data.viewMode.present ? data.viewMode.value : this.viewMode,
      smartListMode: data.smartListMode.present
          ? data.smartListMode.value
          : this.smartListMode,
      groupBy: data.groupBy.present ? data.groupBy.value : this.groupBy,
      sortBy: data.sortBy.present ? data.sortBy.value : this.sortBy,
      sortDir: data.sortDir.present ? data.sortDir.value : this.sortDir,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ListRow(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('groupId: $groupId, ')
          ..write('isClosed: $isClosed, ')
          ..write('isInbox: $isInbox, ')
          ..write('viewMode: $viewMode, ')
          ..write('smartListMode: $smartListMode, ')
          ..write('groupBy: $groupBy, ')
          ..write('sortBy: $sortBy, ')
          ..write('sortDir: $sortDir, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    createdAt,
    updatedAt,
    changedAt,
    version,
    name,
    color,
    groupId,
    isClosed,
    isInbox,
    viewMode,
    smartListMode,
    groupBy,
    sortBy,
    sortDir,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ListRow &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.name == this.name &&
          other.color == this.color &&
          other.groupId == this.groupId &&
          other.isClosed == this.isClosed &&
          other.isInbox == this.isInbox &&
          other.viewMode == this.viewMode &&
          other.smartListMode == this.smartListMode &&
          other.groupBy == this.groupBy &&
          other.sortBy == this.sortBy &&
          other.sortDir == this.sortDir &&
          other.sortOrder == this.sortOrder);
}

class ListsCompanion extends UpdateCompanion<ListRow> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<String> name;
  final Value<String?> color;
  final Value<String?> groupId;
  final Value<bool> isClosed;
  final Value<bool> isInbox;
  final Value<String> viewMode;
  final Value<int> smartListMode;
  final Value<String> groupBy;
  final Value<String> sortBy;
  final Value<String> sortDir;
  final Value<double> sortOrder;
  final Value<int> rowid;
  const ListsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.name = const Value.absent(),
    this.color = const Value.absent(),
    this.groupId = const Value.absent(),
    this.isClosed = const Value.absent(),
    this.isInbox = const Value.absent(),
    this.viewMode = const Value.absent(),
    this.smartListMode = const Value.absent(),
    this.groupBy = const Value.absent(),
    this.sortBy = const Value.absent(),
    this.sortDir = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ListsCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    required String name,
    this.color = const Value.absent(),
    this.groupId = const Value.absent(),
    this.isClosed = const Value.absent(),
    this.isInbox = const Value.absent(),
    this.viewMode = const Value.absent(),
    this.smartListMode = const Value.absent(),
    this.groupBy = const Value.absent(),
    this.sortBy = const Value.absent(),
    this.sortDir = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt),
       name = Value(name);
  static Insertable<ListRow> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<String>? name,
    Expression<String>? color,
    Expression<String>? groupId,
    Expression<bool>? isClosed,
    Expression<bool>? isInbox,
    Expression<String>? viewMode,
    Expression<int>? smartListMode,
    Expression<String>? groupBy,
    Expression<String>? sortBy,
    Expression<String>? sortDir,
    Expression<double>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (changedAt != null) 'changed_at': changedAt,
      if (version != null) 'version': version,
      if (name != null) 'name': name,
      if (color != null) 'color': color,
      if (groupId != null) 'group_id': groupId,
      if (isClosed != null) 'is_closed': isClosed,
      if (isInbox != null) 'is_inbox': isInbox,
      if (viewMode != null) 'view_mode': viewMode,
      if (smartListMode != null) 'smart_list_mode': smartListMode,
      if (groupBy != null) 'group_by': groupBy,
      if (sortBy != null) 'sort_by': sortBy,
      if (sortDir != null) 'sort_dir': sortDir,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ListsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<String>? name,
    Value<String?>? color,
    Value<String?>? groupId,
    Value<bool>? isClosed,
    Value<bool>? isInbox,
    Value<String>? viewMode,
    Value<int>? smartListMode,
    Value<String>? groupBy,
    Value<String>? sortBy,
    Value<String>? sortDir,
    Value<double>? sortOrder,
    Value<int>? rowid,
  }) {
    return ListsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      name: name ?? this.name,
      color: color ?? this.color,
      groupId: groupId ?? this.groupId,
      isClosed: isClosed ?? this.isClosed,
      isInbox: isInbox ?? this.isInbox,
      viewMode: viewMode ?? this.viewMode,
      smartListMode: smartListMode ?? this.smartListMode,
      groupBy: groupBy ?? this.groupBy,
      sortBy: sortBy ?? this.sortBy,
      sortDir: sortDir ?? this.sortDir,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (changedAt.present) {
      map['changed_at'] = Variable<String>(changedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (groupId.present) {
      map['group_id'] = Variable<String>(groupId.value);
    }
    if (isClosed.present) {
      map['is_closed'] = Variable<bool>(isClosed.value);
    }
    if (isInbox.present) {
      map['is_inbox'] = Variable<bool>(isInbox.value);
    }
    if (viewMode.present) {
      map['view_mode'] = Variable<String>(viewMode.value);
    }
    if (smartListMode.present) {
      map['smart_list_mode'] = Variable<int>(smartListMode.value);
    }
    if (groupBy.present) {
      map['group_by'] = Variable<String>(groupBy.value);
    }
    if (sortBy.present) {
      map['sort_by'] = Variable<String>(sortBy.value);
    }
    if (sortDir.present) {
      map['sort_dir'] = Variable<String>(sortDir.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<double>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ListsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('groupId: $groupId, ')
          ..write('isClosed: $isClosed, ')
          ..write('isInbox: $isInbox, ')
          ..write('viewMode: $viewMode, ')
          ..write('smartListMode: $smartListMode, ')
          ..write('groupBy: $groupBy, ')
          ..write('sortBy: $sortBy, ')
          ..write('sortDir: $sortDir, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TasksTable extends Tasks with TableInfo<$TasksTable, TaskRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _changedAtMeta = const VerificationMeta(
    'changedAt',
  );
  @override
  late final GeneratedColumn<String> changedAt = GeneratedColumn<String>(
    'changed_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _listIdMeta = const VerificationMeta('listId');
  @override
  late final GeneratedColumn<String> listId = GeneratedColumn<String>(
    'list_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _repeatOriginIdMeta = const VerificationMeta(
    'repeatOriginId',
  );
  @override
  late final GeneratedColumn<String> repeatOriginId = GeneratedColumn<String>(
    'repeat_origin_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('text'),
  );
  static const VerificationMeta _tagsMeta = const VerificationMeta('tags');
  @override
  late final GeneratedColumn<String> tags = GeneratedColumn<String>(
    'tags',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta(
    'priority',
  );
  @override
  late final GeneratedColumn<int> priority = GeneratedColumn<int>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _progressMeta = const VerificationMeta(
    'progress',
  );
  @override
  late final GeneratedColumn<int> progress = GeneratedColumn<int>(
    'progress',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _startLocalMeta = const VerificationMeta(
    'startLocal',
  );
  @override
  late final GeneratedColumn<String> startLocal = GeneratedColumn<String>(
    'start_local',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueLocalMeta = const VerificationMeta(
    'dueLocal',
  );
  @override
  late final GeneratedColumn<String> dueLocal = GeneratedColumn<String>(
    'due_local',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timeZoneMeta = const VerificationMeta(
    'timeZone',
  );
  @override
  late final GeneratedColumn<String> timeZone = GeneratedColumn<String>(
    'time_zone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isAllDayMeta = const VerificationMeta(
    'isAllDay',
  );
  @override
  late final GeneratedColumn<bool> isAllDay = GeneratedColumn<bool>(
    'is_all_day',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_all_day" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isFloatingMeta = const VerificationMeta(
    'isFloating',
  );
  @override
  late final GeneratedColumn<bool> isFloating = GeneratedColumn<bool>(
    'is_floating',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_floating" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _repeatRuleMeta = const VerificationMeta(
    'repeatRule',
  );
  @override
  late final GeneratedColumn<String> repeatRule = GeneratedColumn<String>(
    'repeat_rule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _repeatBasisMeta = const VerificationMeta(
    'repeatBasis',
  );
  @override
  late final GeneratedColumn<String> repeatBasis = GeneratedColumn<String>(
    'repeat_basis',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _repeatFirstDateMeta = const VerificationMeta(
    'repeatFirstDate',
  );
  @override
  late final GeneratedColumn<String> repeatFirstDate = GeneratedColumn<String>(
    'repeat_first_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _exDatesMeta = const VerificationMeta(
    'exDates',
  );
  @override
  late final GeneratedColumn<String> exDates = GeneratedColumn<String>(
    'ex_dates',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _remindersMeta = const VerificationMeta(
    'reminders',
  );
  @override
  late final GeneratedColumn<String> reminders = GeneratedColumn<String>(
    'reminders',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _nextOccurrenceAtMeta = const VerificationMeta(
    'nextOccurrenceAt',
  );
  @override
  late final GeneratedColumn<String> nextOccurrenceAt = GeneratedColumn<String>(
    'next_occurrence_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('open'),
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<String> completedAt = GeneratedColumn<String>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<String> deletedAt = GeneratedColumn<String>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isCollapsedMeta = const VerificationMeta(
    'isCollapsed',
  );
  @override
  late final GeneratedColumn<bool> isCollapsed = GeneratedColumn<bool>(
    'is_collapsed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_collapsed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _pinnedAtMeta = const VerificationMeta(
    'pinnedAt',
  );
  @override
  late final GeneratedColumn<String> pinnedAt = GeneratedColumn<String>(
    'pinned_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<double> sortOrder = GeneratedColumn<double>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    createdAt,
    updatedAt,
    changedAt,
    version,
    listId,
    parentId,
    repeatOriginId,
    title,
    content,
    kind,
    tags,
    priority,
    progress,
    startLocal,
    dueLocal,
    timeZone,
    isAllDay,
    isFloating,
    repeatRule,
    repeatBasis,
    repeatFirstDate,
    exDates,
    reminders,
    nextOccurrenceAt,
    status,
    completedAt,
    deletedAt,
    isCollapsed,
    pinnedAt,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tasks';
  @override
  VerificationContext validateIntegrity(
    Insertable<TaskRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('changed_at')) {
      context.handle(
        _changedAtMeta,
        changedAt.isAcceptableOrUnknown(data['changed_at']!, _changedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_changedAtMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('list_id')) {
      context.handle(
        _listIdMeta,
        listId.isAcceptableOrUnknown(data['list_id']!, _listIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listIdMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('repeat_origin_id')) {
      context.handle(
        _repeatOriginIdMeta,
        repeatOriginId.isAcceptableOrUnknown(
          data['repeat_origin_id']!,
          _repeatOriginIdMeta,
        ),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('tags')) {
      context.handle(
        _tagsMeta,
        tags.isAcceptableOrUnknown(data['tags']!, _tagsMeta),
      );
    }
    if (data.containsKey('priority')) {
      context.handle(
        _priorityMeta,
        priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta),
      );
    }
    if (data.containsKey('progress')) {
      context.handle(
        _progressMeta,
        progress.isAcceptableOrUnknown(data['progress']!, _progressMeta),
      );
    }
    if (data.containsKey('start_local')) {
      context.handle(
        _startLocalMeta,
        startLocal.isAcceptableOrUnknown(data['start_local']!, _startLocalMeta),
      );
    }
    if (data.containsKey('due_local')) {
      context.handle(
        _dueLocalMeta,
        dueLocal.isAcceptableOrUnknown(data['due_local']!, _dueLocalMeta),
      );
    }
    if (data.containsKey('time_zone')) {
      context.handle(
        _timeZoneMeta,
        timeZone.isAcceptableOrUnknown(data['time_zone']!, _timeZoneMeta),
      );
    }
    if (data.containsKey('is_all_day')) {
      context.handle(
        _isAllDayMeta,
        isAllDay.isAcceptableOrUnknown(data['is_all_day']!, _isAllDayMeta),
      );
    }
    if (data.containsKey('is_floating')) {
      context.handle(
        _isFloatingMeta,
        isFloating.isAcceptableOrUnknown(data['is_floating']!, _isFloatingMeta),
      );
    }
    if (data.containsKey('repeat_rule')) {
      context.handle(
        _repeatRuleMeta,
        repeatRule.isAcceptableOrUnknown(data['repeat_rule']!, _repeatRuleMeta),
      );
    }
    if (data.containsKey('repeat_basis')) {
      context.handle(
        _repeatBasisMeta,
        repeatBasis.isAcceptableOrUnknown(
          data['repeat_basis']!,
          _repeatBasisMeta,
        ),
      );
    }
    if (data.containsKey('repeat_first_date')) {
      context.handle(
        _repeatFirstDateMeta,
        repeatFirstDate.isAcceptableOrUnknown(
          data['repeat_first_date']!,
          _repeatFirstDateMeta,
        ),
      );
    }
    if (data.containsKey('ex_dates')) {
      context.handle(
        _exDatesMeta,
        exDates.isAcceptableOrUnknown(data['ex_dates']!, _exDatesMeta),
      );
    }
    if (data.containsKey('reminders')) {
      context.handle(
        _remindersMeta,
        reminders.isAcceptableOrUnknown(data['reminders']!, _remindersMeta),
      );
    }
    if (data.containsKey('next_occurrence_at')) {
      context.handle(
        _nextOccurrenceAtMeta,
        nextOccurrenceAt.isAcceptableOrUnknown(
          data['next_occurrence_at']!,
          _nextOccurrenceAtMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('is_collapsed')) {
      context.handle(
        _isCollapsedMeta,
        isCollapsed.isAcceptableOrUnknown(
          data['is_collapsed']!,
          _isCollapsedMeta,
        ),
      );
    }
    if (data.containsKey('pinned_at')) {
      context.handle(
        _pinnedAtMeta,
        pinnedAt.isAcceptableOrUnknown(data['pinned_at']!, _pinnedAtMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TaskRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TaskRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
      changedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}changed_at'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      listId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}list_id'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_id'],
      ),
      repeatOriginId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repeat_origin_id'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      tags: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tags'],
      )!,
      priority: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}priority'],
      )!,
      progress: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}progress'],
      )!,
      startLocal: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_local'],
      ),
      dueLocal: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_local'],
      ),
      timeZone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time_zone'],
      ),
      isAllDay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_all_day'],
      )!,
      isFloating: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_floating'],
      )!,
      repeatRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repeat_rule'],
      ),
      repeatBasis: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repeat_basis'],
      ),
      repeatFirstDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repeat_first_date'],
      ),
      exDates: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ex_dates'],
      )!,
      reminders: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reminders'],
      )!,
      nextOccurrenceAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}next_occurrence_at'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}completed_at'],
      ),
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deleted_at'],
      ),
      isCollapsed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_collapsed'],
      )!,
      pinnedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pinned_at'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $TasksTable createAlias(String alias) {
    return $TasksTable(attachedDatabase, alias);
  }
}

class TaskRow extends DataClass implements Insertable<TaskRow> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final String listId;
  final String? parentId;
  final String? repeatOriginId;
  final String title;
  final String content;
  final String kind;
  final String tags;
  final int priority;
  final int progress;
  final String? startLocal;
  final String? dueLocal;
  final String? timeZone;
  final bool isAllDay;
  final bool isFloating;
  final String? repeatRule;
  final String? repeatBasis;
  final String? repeatFirstDate;
  final String exDates;
  final String reminders;
  final String? nextOccurrenceAt;
  final String status;
  final String? completedAt;
  final String? deletedAt;
  final bool isCollapsed;
  final String? pinnedAt;
  final double sortOrder;
  const TaskRow({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.listId,
    this.parentId,
    this.repeatOriginId,
    required this.title,
    required this.content,
    required this.kind,
    required this.tags,
    required this.priority,
    required this.progress,
    this.startLocal,
    this.dueLocal,
    this.timeZone,
    required this.isAllDay,
    required this.isFloating,
    this.repeatRule,
    this.repeatBasis,
    this.repeatFirstDate,
    required this.exDates,
    required this.reminders,
    this.nextOccurrenceAt,
    required this.status,
    this.completedAt,
    this.deletedAt,
    required this.isCollapsed,
    this.pinnedAt,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['created_at'] = Variable<String>(createdAt);
    map['updated_at'] = Variable<String>(updatedAt);
    map['changed_at'] = Variable<String>(changedAt);
    map['version'] = Variable<int>(version);
    map['list_id'] = Variable<String>(listId);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    if (!nullToAbsent || repeatOriginId != null) {
      map['repeat_origin_id'] = Variable<String>(repeatOriginId);
    }
    map['title'] = Variable<String>(title);
    map['content'] = Variable<String>(content);
    map['kind'] = Variable<String>(kind);
    map['tags'] = Variable<String>(tags);
    map['priority'] = Variable<int>(priority);
    map['progress'] = Variable<int>(progress);
    if (!nullToAbsent || startLocal != null) {
      map['start_local'] = Variable<String>(startLocal);
    }
    if (!nullToAbsent || dueLocal != null) {
      map['due_local'] = Variable<String>(dueLocal);
    }
    if (!nullToAbsent || timeZone != null) {
      map['time_zone'] = Variable<String>(timeZone);
    }
    map['is_all_day'] = Variable<bool>(isAllDay);
    map['is_floating'] = Variable<bool>(isFloating);
    if (!nullToAbsent || repeatRule != null) {
      map['repeat_rule'] = Variable<String>(repeatRule);
    }
    if (!nullToAbsent || repeatBasis != null) {
      map['repeat_basis'] = Variable<String>(repeatBasis);
    }
    if (!nullToAbsent || repeatFirstDate != null) {
      map['repeat_first_date'] = Variable<String>(repeatFirstDate);
    }
    map['ex_dates'] = Variable<String>(exDates);
    map['reminders'] = Variable<String>(reminders);
    if (!nullToAbsent || nextOccurrenceAt != null) {
      map['next_occurrence_at'] = Variable<String>(nextOccurrenceAt);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<String>(completedAt);
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<String>(deletedAt);
    }
    map['is_collapsed'] = Variable<bool>(isCollapsed);
    if (!nullToAbsent || pinnedAt != null) {
      map['pinned_at'] = Variable<String>(pinnedAt);
    }
    map['sort_order'] = Variable<double>(sortOrder);
    return map;
  }

  TasksCompanion toCompanion(bool nullToAbsent) {
    return TasksCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      listId: Value(listId),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      repeatOriginId: repeatOriginId == null && nullToAbsent
          ? const Value.absent()
          : Value(repeatOriginId),
      title: Value(title),
      content: Value(content),
      kind: Value(kind),
      tags: Value(tags),
      priority: Value(priority),
      progress: Value(progress),
      startLocal: startLocal == null && nullToAbsent
          ? const Value.absent()
          : Value(startLocal),
      dueLocal: dueLocal == null && nullToAbsent
          ? const Value.absent()
          : Value(dueLocal),
      timeZone: timeZone == null && nullToAbsent
          ? const Value.absent()
          : Value(timeZone),
      isAllDay: Value(isAllDay),
      isFloating: Value(isFloating),
      repeatRule: repeatRule == null && nullToAbsent
          ? const Value.absent()
          : Value(repeatRule),
      repeatBasis: repeatBasis == null && nullToAbsent
          ? const Value.absent()
          : Value(repeatBasis),
      repeatFirstDate: repeatFirstDate == null && nullToAbsent
          ? const Value.absent()
          : Value(repeatFirstDate),
      exDates: Value(exDates),
      reminders: Value(reminders),
      nextOccurrenceAt: nextOccurrenceAt == null && nullToAbsent
          ? const Value.absent()
          : Value(nextOccurrenceAt),
      status: Value(status),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      isCollapsed: Value(isCollapsed),
      pinnedAt: pinnedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(pinnedAt),
      sortOrder: Value(sortOrder),
    );
  }

  factory TaskRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TaskRow(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      listId: serializer.fromJson<String>(json['listId']),
      parentId: serializer.fromJson<String?>(json['parentId']),
      repeatOriginId: serializer.fromJson<String?>(json['repeatOriginId']),
      title: serializer.fromJson<String>(json['title']),
      content: serializer.fromJson<String>(json['content']),
      kind: serializer.fromJson<String>(json['kind']),
      tags: serializer.fromJson<String>(json['tags']),
      priority: serializer.fromJson<int>(json['priority']),
      progress: serializer.fromJson<int>(json['progress']),
      startLocal: serializer.fromJson<String?>(json['startLocal']),
      dueLocal: serializer.fromJson<String?>(json['dueLocal']),
      timeZone: serializer.fromJson<String?>(json['timeZone']),
      isAllDay: serializer.fromJson<bool>(json['isAllDay']),
      isFloating: serializer.fromJson<bool>(json['isFloating']),
      repeatRule: serializer.fromJson<String?>(json['repeatRule']),
      repeatBasis: serializer.fromJson<String?>(json['repeatBasis']),
      repeatFirstDate: serializer.fromJson<String?>(json['repeatFirstDate']),
      exDates: serializer.fromJson<String>(json['exDates']),
      reminders: serializer.fromJson<String>(json['reminders']),
      nextOccurrenceAt: serializer.fromJson<String?>(json['nextOccurrenceAt']),
      status: serializer.fromJson<String>(json['status']),
      completedAt: serializer.fromJson<String?>(json['completedAt']),
      deletedAt: serializer.fromJson<String?>(json['deletedAt']),
      isCollapsed: serializer.fromJson<bool>(json['isCollapsed']),
      pinnedAt: serializer.fromJson<String?>(json['pinnedAt']),
      sortOrder: serializer.fromJson<double>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String>(userId),
      'createdAt': serializer.toJson<String>(createdAt),
      'updatedAt': serializer.toJson<String>(updatedAt),
      'changedAt': serializer.toJson<String>(changedAt),
      'version': serializer.toJson<int>(version),
      'listId': serializer.toJson<String>(listId),
      'parentId': serializer.toJson<String?>(parentId),
      'repeatOriginId': serializer.toJson<String?>(repeatOriginId),
      'title': serializer.toJson<String>(title),
      'content': serializer.toJson<String>(content),
      'kind': serializer.toJson<String>(kind),
      'tags': serializer.toJson<String>(tags),
      'priority': serializer.toJson<int>(priority),
      'progress': serializer.toJson<int>(progress),
      'startLocal': serializer.toJson<String?>(startLocal),
      'dueLocal': serializer.toJson<String?>(dueLocal),
      'timeZone': serializer.toJson<String?>(timeZone),
      'isAllDay': serializer.toJson<bool>(isAllDay),
      'isFloating': serializer.toJson<bool>(isFloating),
      'repeatRule': serializer.toJson<String?>(repeatRule),
      'repeatBasis': serializer.toJson<String?>(repeatBasis),
      'repeatFirstDate': serializer.toJson<String?>(repeatFirstDate),
      'exDates': serializer.toJson<String>(exDates),
      'reminders': serializer.toJson<String>(reminders),
      'nextOccurrenceAt': serializer.toJson<String?>(nextOccurrenceAt),
      'status': serializer.toJson<String>(status),
      'completedAt': serializer.toJson<String?>(completedAt),
      'deletedAt': serializer.toJson<String?>(deletedAt),
      'isCollapsed': serializer.toJson<bool>(isCollapsed),
      'pinnedAt': serializer.toJson<String?>(pinnedAt),
      'sortOrder': serializer.toJson<double>(sortOrder),
    };
  }

  TaskRow copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    String? listId,
    Value<String?> parentId = const Value.absent(),
    Value<String?> repeatOriginId = const Value.absent(),
    String? title,
    String? content,
    String? kind,
    String? tags,
    int? priority,
    int? progress,
    Value<String?> startLocal = const Value.absent(),
    Value<String?> dueLocal = const Value.absent(),
    Value<String?> timeZone = const Value.absent(),
    bool? isAllDay,
    bool? isFloating,
    Value<String?> repeatRule = const Value.absent(),
    Value<String?> repeatBasis = const Value.absent(),
    Value<String?> repeatFirstDate = const Value.absent(),
    String? exDates,
    String? reminders,
    Value<String?> nextOccurrenceAt = const Value.absent(),
    String? status,
    Value<String?> completedAt = const Value.absent(),
    Value<String?> deletedAt = const Value.absent(),
    bool? isCollapsed,
    Value<String?> pinnedAt = const Value.absent(),
    double? sortOrder,
  }) => TaskRow(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    listId: listId ?? this.listId,
    parentId: parentId.present ? parentId.value : this.parentId,
    repeatOriginId: repeatOriginId.present
        ? repeatOriginId.value
        : this.repeatOriginId,
    title: title ?? this.title,
    content: content ?? this.content,
    kind: kind ?? this.kind,
    tags: tags ?? this.tags,
    priority: priority ?? this.priority,
    progress: progress ?? this.progress,
    startLocal: startLocal.present ? startLocal.value : this.startLocal,
    dueLocal: dueLocal.present ? dueLocal.value : this.dueLocal,
    timeZone: timeZone.present ? timeZone.value : this.timeZone,
    isAllDay: isAllDay ?? this.isAllDay,
    isFloating: isFloating ?? this.isFloating,
    repeatRule: repeatRule.present ? repeatRule.value : this.repeatRule,
    repeatBasis: repeatBasis.present ? repeatBasis.value : this.repeatBasis,
    repeatFirstDate: repeatFirstDate.present
        ? repeatFirstDate.value
        : this.repeatFirstDate,
    exDates: exDates ?? this.exDates,
    reminders: reminders ?? this.reminders,
    nextOccurrenceAt: nextOccurrenceAt.present
        ? nextOccurrenceAt.value
        : this.nextOccurrenceAt,
    status: status ?? this.status,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    isCollapsed: isCollapsed ?? this.isCollapsed,
    pinnedAt: pinnedAt.present ? pinnedAt.value : this.pinnedAt,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  TaskRow copyWithCompanion(TasksCompanion data) {
    return TaskRow(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      listId: data.listId.present ? data.listId.value : this.listId,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      repeatOriginId: data.repeatOriginId.present
          ? data.repeatOriginId.value
          : this.repeatOriginId,
      title: data.title.present ? data.title.value : this.title,
      content: data.content.present ? data.content.value : this.content,
      kind: data.kind.present ? data.kind.value : this.kind,
      tags: data.tags.present ? data.tags.value : this.tags,
      priority: data.priority.present ? data.priority.value : this.priority,
      progress: data.progress.present ? data.progress.value : this.progress,
      startLocal: data.startLocal.present
          ? data.startLocal.value
          : this.startLocal,
      dueLocal: data.dueLocal.present ? data.dueLocal.value : this.dueLocal,
      timeZone: data.timeZone.present ? data.timeZone.value : this.timeZone,
      isAllDay: data.isAllDay.present ? data.isAllDay.value : this.isAllDay,
      isFloating: data.isFloating.present
          ? data.isFloating.value
          : this.isFloating,
      repeatRule: data.repeatRule.present
          ? data.repeatRule.value
          : this.repeatRule,
      repeatBasis: data.repeatBasis.present
          ? data.repeatBasis.value
          : this.repeatBasis,
      repeatFirstDate: data.repeatFirstDate.present
          ? data.repeatFirstDate.value
          : this.repeatFirstDate,
      exDates: data.exDates.present ? data.exDates.value : this.exDates,
      reminders: data.reminders.present ? data.reminders.value : this.reminders,
      nextOccurrenceAt: data.nextOccurrenceAt.present
          ? data.nextOccurrenceAt.value
          : this.nextOccurrenceAt,
      status: data.status.present ? data.status.value : this.status,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      isCollapsed: data.isCollapsed.present
          ? data.isCollapsed.value
          : this.isCollapsed,
      pinnedAt: data.pinnedAt.present ? data.pinnedAt.value : this.pinnedAt,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TaskRow(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('listId: $listId, ')
          ..write('parentId: $parentId, ')
          ..write('repeatOriginId: $repeatOriginId, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('kind: $kind, ')
          ..write('tags: $tags, ')
          ..write('priority: $priority, ')
          ..write('progress: $progress, ')
          ..write('startLocal: $startLocal, ')
          ..write('dueLocal: $dueLocal, ')
          ..write('timeZone: $timeZone, ')
          ..write('isAllDay: $isAllDay, ')
          ..write('isFloating: $isFloating, ')
          ..write('repeatRule: $repeatRule, ')
          ..write('repeatBasis: $repeatBasis, ')
          ..write('repeatFirstDate: $repeatFirstDate, ')
          ..write('exDates: $exDates, ')
          ..write('reminders: $reminders, ')
          ..write('nextOccurrenceAt: $nextOccurrenceAt, ')
          ..write('status: $status, ')
          ..write('completedAt: $completedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('isCollapsed: $isCollapsed, ')
          ..write('pinnedAt: $pinnedAt, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    userId,
    createdAt,
    updatedAt,
    changedAt,
    version,
    listId,
    parentId,
    repeatOriginId,
    title,
    content,
    kind,
    tags,
    priority,
    progress,
    startLocal,
    dueLocal,
    timeZone,
    isAllDay,
    isFloating,
    repeatRule,
    repeatBasis,
    repeatFirstDate,
    exDates,
    reminders,
    nextOccurrenceAt,
    status,
    completedAt,
    deletedAt,
    isCollapsed,
    pinnedAt,
    sortOrder,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TaskRow &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.listId == this.listId &&
          other.parentId == this.parentId &&
          other.repeatOriginId == this.repeatOriginId &&
          other.title == this.title &&
          other.content == this.content &&
          other.kind == this.kind &&
          other.tags == this.tags &&
          other.priority == this.priority &&
          other.progress == this.progress &&
          other.startLocal == this.startLocal &&
          other.dueLocal == this.dueLocal &&
          other.timeZone == this.timeZone &&
          other.isAllDay == this.isAllDay &&
          other.isFloating == this.isFloating &&
          other.repeatRule == this.repeatRule &&
          other.repeatBasis == this.repeatBasis &&
          other.repeatFirstDate == this.repeatFirstDate &&
          other.exDates == this.exDates &&
          other.reminders == this.reminders &&
          other.nextOccurrenceAt == this.nextOccurrenceAt &&
          other.status == this.status &&
          other.completedAt == this.completedAt &&
          other.deletedAt == this.deletedAt &&
          other.isCollapsed == this.isCollapsed &&
          other.pinnedAt == this.pinnedAt &&
          other.sortOrder == this.sortOrder);
}

class TasksCompanion extends UpdateCompanion<TaskRow> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<String> listId;
  final Value<String?> parentId;
  final Value<String?> repeatOriginId;
  final Value<String> title;
  final Value<String> content;
  final Value<String> kind;
  final Value<String> tags;
  final Value<int> priority;
  final Value<int> progress;
  final Value<String?> startLocal;
  final Value<String?> dueLocal;
  final Value<String?> timeZone;
  final Value<bool> isAllDay;
  final Value<bool> isFloating;
  final Value<String?> repeatRule;
  final Value<String?> repeatBasis;
  final Value<String?> repeatFirstDate;
  final Value<String> exDates;
  final Value<String> reminders;
  final Value<String?> nextOccurrenceAt;
  final Value<String> status;
  final Value<String?> completedAt;
  final Value<String?> deletedAt;
  final Value<bool> isCollapsed;
  final Value<String?> pinnedAt;
  final Value<double> sortOrder;
  final Value<int> rowid;
  const TasksCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.listId = const Value.absent(),
    this.parentId = const Value.absent(),
    this.repeatOriginId = const Value.absent(),
    this.title = const Value.absent(),
    this.content = const Value.absent(),
    this.kind = const Value.absent(),
    this.tags = const Value.absent(),
    this.priority = const Value.absent(),
    this.progress = const Value.absent(),
    this.startLocal = const Value.absent(),
    this.dueLocal = const Value.absent(),
    this.timeZone = const Value.absent(),
    this.isAllDay = const Value.absent(),
    this.isFloating = const Value.absent(),
    this.repeatRule = const Value.absent(),
    this.repeatBasis = const Value.absent(),
    this.repeatFirstDate = const Value.absent(),
    this.exDates = const Value.absent(),
    this.reminders = const Value.absent(),
    this.nextOccurrenceAt = const Value.absent(),
    this.status = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.isCollapsed = const Value.absent(),
    this.pinnedAt = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TasksCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    required String listId,
    this.parentId = const Value.absent(),
    this.repeatOriginId = const Value.absent(),
    this.title = const Value.absent(),
    this.content = const Value.absent(),
    this.kind = const Value.absent(),
    this.tags = const Value.absent(),
    this.priority = const Value.absent(),
    this.progress = const Value.absent(),
    this.startLocal = const Value.absent(),
    this.dueLocal = const Value.absent(),
    this.timeZone = const Value.absent(),
    this.isAllDay = const Value.absent(),
    this.isFloating = const Value.absent(),
    this.repeatRule = const Value.absent(),
    this.repeatBasis = const Value.absent(),
    this.repeatFirstDate = const Value.absent(),
    this.exDates = const Value.absent(),
    this.reminders = const Value.absent(),
    this.nextOccurrenceAt = const Value.absent(),
    this.status = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.isCollapsed = const Value.absent(),
    this.pinnedAt = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt),
       listId = Value(listId);
  static Insertable<TaskRow> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<String>? listId,
    Expression<String>? parentId,
    Expression<String>? repeatOriginId,
    Expression<String>? title,
    Expression<String>? content,
    Expression<String>? kind,
    Expression<String>? tags,
    Expression<int>? priority,
    Expression<int>? progress,
    Expression<String>? startLocal,
    Expression<String>? dueLocal,
    Expression<String>? timeZone,
    Expression<bool>? isAllDay,
    Expression<bool>? isFloating,
    Expression<String>? repeatRule,
    Expression<String>? repeatBasis,
    Expression<String>? repeatFirstDate,
    Expression<String>? exDates,
    Expression<String>? reminders,
    Expression<String>? nextOccurrenceAt,
    Expression<String>? status,
    Expression<String>? completedAt,
    Expression<String>? deletedAt,
    Expression<bool>? isCollapsed,
    Expression<String>? pinnedAt,
    Expression<double>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (changedAt != null) 'changed_at': changedAt,
      if (version != null) 'version': version,
      if (listId != null) 'list_id': listId,
      if (parentId != null) 'parent_id': parentId,
      if (repeatOriginId != null) 'repeat_origin_id': repeatOriginId,
      if (title != null) 'title': title,
      if (content != null) 'content': content,
      if (kind != null) 'kind': kind,
      if (tags != null) 'tags': tags,
      if (priority != null) 'priority': priority,
      if (progress != null) 'progress': progress,
      if (startLocal != null) 'start_local': startLocal,
      if (dueLocal != null) 'due_local': dueLocal,
      if (timeZone != null) 'time_zone': timeZone,
      if (isAllDay != null) 'is_all_day': isAllDay,
      if (isFloating != null) 'is_floating': isFloating,
      if (repeatRule != null) 'repeat_rule': repeatRule,
      if (repeatBasis != null) 'repeat_basis': repeatBasis,
      if (repeatFirstDate != null) 'repeat_first_date': repeatFirstDate,
      if (exDates != null) 'ex_dates': exDates,
      if (reminders != null) 'reminders': reminders,
      if (nextOccurrenceAt != null) 'next_occurrence_at': nextOccurrenceAt,
      if (status != null) 'status': status,
      if (completedAt != null) 'completed_at': completedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (isCollapsed != null) 'is_collapsed': isCollapsed,
      if (pinnedAt != null) 'pinned_at': pinnedAt,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TasksCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<String>? listId,
    Value<String?>? parentId,
    Value<String?>? repeatOriginId,
    Value<String>? title,
    Value<String>? content,
    Value<String>? kind,
    Value<String>? tags,
    Value<int>? priority,
    Value<int>? progress,
    Value<String?>? startLocal,
    Value<String?>? dueLocal,
    Value<String?>? timeZone,
    Value<bool>? isAllDay,
    Value<bool>? isFloating,
    Value<String?>? repeatRule,
    Value<String?>? repeatBasis,
    Value<String?>? repeatFirstDate,
    Value<String>? exDates,
    Value<String>? reminders,
    Value<String?>? nextOccurrenceAt,
    Value<String>? status,
    Value<String?>? completedAt,
    Value<String?>? deletedAt,
    Value<bool>? isCollapsed,
    Value<String?>? pinnedAt,
    Value<double>? sortOrder,
    Value<int>? rowid,
  }) {
    return TasksCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      listId: listId ?? this.listId,
      parentId: parentId ?? this.parentId,
      repeatOriginId: repeatOriginId ?? this.repeatOriginId,
      title: title ?? this.title,
      content: content ?? this.content,
      kind: kind ?? this.kind,
      tags: tags ?? this.tags,
      priority: priority ?? this.priority,
      progress: progress ?? this.progress,
      startLocal: startLocal ?? this.startLocal,
      dueLocal: dueLocal ?? this.dueLocal,
      timeZone: timeZone ?? this.timeZone,
      isAllDay: isAllDay ?? this.isAllDay,
      isFloating: isFloating ?? this.isFloating,
      repeatRule: repeatRule ?? this.repeatRule,
      repeatBasis: repeatBasis ?? this.repeatBasis,
      repeatFirstDate: repeatFirstDate ?? this.repeatFirstDate,
      exDates: exDates ?? this.exDates,
      reminders: reminders ?? this.reminders,
      nextOccurrenceAt: nextOccurrenceAt ?? this.nextOccurrenceAt,
      status: status ?? this.status,
      completedAt: completedAt ?? this.completedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      isCollapsed: isCollapsed ?? this.isCollapsed,
      pinnedAt: pinnedAt ?? this.pinnedAt,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (changedAt.present) {
      map['changed_at'] = Variable<String>(changedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (listId.present) {
      map['list_id'] = Variable<String>(listId.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (repeatOriginId.present) {
      map['repeat_origin_id'] = Variable<String>(repeatOriginId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (tags.present) {
      map['tags'] = Variable<String>(tags.value);
    }
    if (priority.present) {
      map['priority'] = Variable<int>(priority.value);
    }
    if (progress.present) {
      map['progress'] = Variable<int>(progress.value);
    }
    if (startLocal.present) {
      map['start_local'] = Variable<String>(startLocal.value);
    }
    if (dueLocal.present) {
      map['due_local'] = Variable<String>(dueLocal.value);
    }
    if (timeZone.present) {
      map['time_zone'] = Variable<String>(timeZone.value);
    }
    if (isAllDay.present) {
      map['is_all_day'] = Variable<bool>(isAllDay.value);
    }
    if (isFloating.present) {
      map['is_floating'] = Variable<bool>(isFloating.value);
    }
    if (repeatRule.present) {
      map['repeat_rule'] = Variable<String>(repeatRule.value);
    }
    if (repeatBasis.present) {
      map['repeat_basis'] = Variable<String>(repeatBasis.value);
    }
    if (repeatFirstDate.present) {
      map['repeat_first_date'] = Variable<String>(repeatFirstDate.value);
    }
    if (exDates.present) {
      map['ex_dates'] = Variable<String>(exDates.value);
    }
    if (reminders.present) {
      map['reminders'] = Variable<String>(reminders.value);
    }
    if (nextOccurrenceAt.present) {
      map['next_occurrence_at'] = Variable<String>(nextOccurrenceAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<String>(completedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<String>(deletedAt.value);
    }
    if (isCollapsed.present) {
      map['is_collapsed'] = Variable<bool>(isCollapsed.value);
    }
    if (pinnedAt.present) {
      map['pinned_at'] = Variable<String>(pinnedAt.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<double>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TasksCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('listId: $listId, ')
          ..write('parentId: $parentId, ')
          ..write('repeatOriginId: $repeatOriginId, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('kind: $kind, ')
          ..write('tags: $tags, ')
          ..write('priority: $priority, ')
          ..write('progress: $progress, ')
          ..write('startLocal: $startLocal, ')
          ..write('dueLocal: $dueLocal, ')
          ..write('timeZone: $timeZone, ')
          ..write('isAllDay: $isAllDay, ')
          ..write('isFloating: $isFloating, ')
          ..write('repeatRule: $repeatRule, ')
          ..write('repeatBasis: $repeatBasis, ')
          ..write('repeatFirstDate: $repeatFirstDate, ')
          ..write('exDates: $exDates, ')
          ..write('reminders: $reminders, ')
          ..write('nextOccurrenceAt: $nextOccurrenceAt, ')
          ..write('status: $status, ')
          ..write('completedAt: $completedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('isCollapsed: $isCollapsed, ')
          ..write('pinnedAt: $pinnedAt, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WriteQueueTable extends WriteQueue
    with TableInfo<$WriteQueueTable, WriteQueueData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WriteQueueTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowIdsMeta = const VerificationMeta('rowIds');
  @override
  late final GeneratedColumn<String> rowIds = GeneratedColumn<String>(
    'row_ids',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _errorCodeMeta = const VerificationMeta(
    'errorCode',
  );
  @override
  late final GeneratedColumn<String> errorCode = GeneratedColumn<String>(
    'error_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    seq,
    kind,
    rowIds,
    payload,
    status,
    errorCode,
    attempts,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'write_queue';
  @override
  VerificationContext validateIntegrity(
    Insertable<WriteQueueData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('row_ids')) {
      context.handle(
        _rowIdsMeta,
        rowIds.isAcceptableOrUnknown(data['row_ids']!, _rowIdsMeta),
      );
    } else if (isInserting) {
      context.missing(_rowIdsMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('error_code')) {
      context.handle(
        _errorCodeMeta,
        errorCode.isAcceptableOrUnknown(data['error_code']!, _errorCodeMeta),
      );
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {seq};
  @override
  WriteQueueData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WriteQueueData(
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      rowIds: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}row_ids'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      errorCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_code'],
      ),
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
    );
  }

  @override
  $WriteQueueTable createAlias(String alias) {
    return $WriteQueueTable(attachedDatabase, alias);
  }
}

class WriteQueueData extends DataClass implements Insertable<WriteQueueData> {
  final int seq;

  /// `insert_task` 또는 `trash_tasks`.
  final String kind;

  /// 대상 행 ID 들 (JSON 배열).
  final String rowIds;

  /// 보낼 내용 (JSON).
  final String payload;

  /// `pending` 또는 `failed`.
  final String status;

  /// 서버 오류 코드 문자열 (spec §7.1). 실패했을 때만.
  final String? errorCode;
  final int attempts;
  const WriteQueueData({
    required this.seq,
    required this.kind,
    required this.rowIds,
    required this.payload,
    required this.status,
    this.errorCode,
    required this.attempts,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['seq'] = Variable<int>(seq);
    map['kind'] = Variable<String>(kind);
    map['row_ids'] = Variable<String>(rowIds);
    map['payload'] = Variable<String>(payload);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || errorCode != null) {
      map['error_code'] = Variable<String>(errorCode);
    }
    map['attempts'] = Variable<int>(attempts);
    return map;
  }

  WriteQueueCompanion toCompanion(bool nullToAbsent) {
    return WriteQueueCompanion(
      seq: Value(seq),
      kind: Value(kind),
      rowIds: Value(rowIds),
      payload: Value(payload),
      status: Value(status),
      errorCode: errorCode == null && nullToAbsent
          ? const Value.absent()
          : Value(errorCode),
      attempts: Value(attempts),
    );
  }

  factory WriteQueueData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WriteQueueData(
      seq: serializer.fromJson<int>(json['seq']),
      kind: serializer.fromJson<String>(json['kind']),
      rowIds: serializer.fromJson<String>(json['rowIds']),
      payload: serializer.fromJson<String>(json['payload']),
      status: serializer.fromJson<String>(json['status']),
      errorCode: serializer.fromJson<String?>(json['errorCode']),
      attempts: serializer.fromJson<int>(json['attempts']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'seq': serializer.toJson<int>(seq),
      'kind': serializer.toJson<String>(kind),
      'rowIds': serializer.toJson<String>(rowIds),
      'payload': serializer.toJson<String>(payload),
      'status': serializer.toJson<String>(status),
      'errorCode': serializer.toJson<String?>(errorCode),
      'attempts': serializer.toJson<int>(attempts),
    };
  }

  WriteQueueData copyWith({
    int? seq,
    String? kind,
    String? rowIds,
    String? payload,
    String? status,
    Value<String?> errorCode = const Value.absent(),
    int? attempts,
  }) => WriteQueueData(
    seq: seq ?? this.seq,
    kind: kind ?? this.kind,
    rowIds: rowIds ?? this.rowIds,
    payload: payload ?? this.payload,
    status: status ?? this.status,
    errorCode: errorCode.present ? errorCode.value : this.errorCode,
    attempts: attempts ?? this.attempts,
  );
  WriteQueueData copyWithCompanion(WriteQueueCompanion data) {
    return WriteQueueData(
      seq: data.seq.present ? data.seq.value : this.seq,
      kind: data.kind.present ? data.kind.value : this.kind,
      rowIds: data.rowIds.present ? data.rowIds.value : this.rowIds,
      payload: data.payload.present ? data.payload.value : this.payload,
      status: data.status.present ? data.status.value : this.status,
      errorCode: data.errorCode.present ? data.errorCode.value : this.errorCode,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WriteQueueData(')
          ..write('seq: $seq, ')
          ..write('kind: $kind, ')
          ..write('rowIds: $rowIds, ')
          ..write('payload: $payload, ')
          ..write('status: $status, ')
          ..write('errorCode: $errorCode, ')
          ..write('attempts: $attempts')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(seq, kind, rowIds, payload, status, errorCode, attempts);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WriteQueueData &&
          other.seq == this.seq &&
          other.kind == this.kind &&
          other.rowIds == this.rowIds &&
          other.payload == this.payload &&
          other.status == this.status &&
          other.errorCode == this.errorCode &&
          other.attempts == this.attempts);
}

class WriteQueueCompanion extends UpdateCompanion<WriteQueueData> {
  final Value<int> seq;
  final Value<String> kind;
  final Value<String> rowIds;
  final Value<String> payload;
  final Value<String> status;
  final Value<String?> errorCode;
  final Value<int> attempts;
  const WriteQueueCompanion({
    this.seq = const Value.absent(),
    this.kind = const Value.absent(),
    this.rowIds = const Value.absent(),
    this.payload = const Value.absent(),
    this.status = const Value.absent(),
    this.errorCode = const Value.absent(),
    this.attempts = const Value.absent(),
  });
  WriteQueueCompanion.insert({
    this.seq = const Value.absent(),
    required String kind,
    required String rowIds,
    required String payload,
    this.status = const Value.absent(),
    this.errorCode = const Value.absent(),
    this.attempts = const Value.absent(),
  }) : kind = Value(kind),
       rowIds = Value(rowIds),
       payload = Value(payload);
  static Insertable<WriteQueueData> custom({
    Expression<int>? seq,
    Expression<String>? kind,
    Expression<String>? rowIds,
    Expression<String>? payload,
    Expression<String>? status,
    Expression<String>? errorCode,
    Expression<int>? attempts,
  }) {
    return RawValuesInsertable({
      if (seq != null) 'seq': seq,
      if (kind != null) 'kind': kind,
      if (rowIds != null) 'row_ids': rowIds,
      if (payload != null) 'payload': payload,
      if (status != null) 'status': status,
      if (errorCode != null) 'error_code': errorCode,
      if (attempts != null) 'attempts': attempts,
    });
  }

  WriteQueueCompanion copyWith({
    Value<int>? seq,
    Value<String>? kind,
    Value<String>? rowIds,
    Value<String>? payload,
    Value<String>? status,
    Value<String?>? errorCode,
    Value<int>? attempts,
  }) {
    return WriteQueueCompanion(
      seq: seq ?? this.seq,
      kind: kind ?? this.kind,
      rowIds: rowIds ?? this.rowIds,
      payload: payload ?? this.payload,
      status: status ?? this.status,
      errorCode: errorCode ?? this.errorCode,
      attempts: attempts ?? this.attempts,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (rowIds.present) {
      map['row_ids'] = Variable<String>(rowIds.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (errorCode.present) {
      map['error_code'] = Variable<String>(errorCode.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WriteQueueCompanion(')
          ..write('seq: $seq, ')
          ..write('kind: $kind, ')
          ..write('rowIds: $rowIds, ')
          ..write('payload: $payload, ')
          ..write('status: $status, ')
          ..write('errorCode: $errorCode, ')
          ..write('attempts: $attempts')
          ..write(')'))
        .toString();
  }
}

class $SyncCursorsTable extends SyncCursors
    with TableInfo<$SyncCursorsTable, SyncCursor> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncCursorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _syncTableMeta = const VerificationMeta(
    'syncTable',
  );
  @override
  late final GeneratedColumn<String> syncTable = GeneratedColumn<String>(
    'sync_table',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [syncTable, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_cursors';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncCursor> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('sync_table')) {
      context.handle(
        _syncTableMeta,
        syncTable.isAcceptableOrUnknown(data['sync_table']!, _syncTableMeta),
      );
    } else if (isInserting) {
      context.missing(_syncTableMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {syncTable};
  @override
  SyncCursor map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncCursor(
      syncTable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_table'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SyncCursorsTable createAlias(String alias) {
    return $SyncCursorsTable(attachedDatabase, alias);
  }
}

class SyncCursor extends DataClass implements Insertable<SyncCursor> {
  final String syncTable;
  final String value;
  const SyncCursor({required this.syncTable, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['sync_table'] = Variable<String>(syncTable);
    map['value'] = Variable<String>(value);
    return map;
  }

  SyncCursorsCompanion toCompanion(bool nullToAbsent) {
    return SyncCursorsCompanion(
      syncTable: Value(syncTable),
      value: Value(value),
    );
  }

  factory SyncCursor.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncCursor(
      syncTable: serializer.fromJson<String>(json['syncTable']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'syncTable': serializer.toJson<String>(syncTable),
      'value': serializer.toJson<String>(value),
    };
  }

  SyncCursor copyWith({String? syncTable, String? value}) => SyncCursor(
    syncTable: syncTable ?? this.syncTable,
    value: value ?? this.value,
  );
  SyncCursor copyWithCompanion(SyncCursorsCompanion data) {
    return SyncCursor(
      syncTable: data.syncTable.present ? data.syncTable.value : this.syncTable,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursor(')
          ..write('syncTable: $syncTable, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(syncTable, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncCursor &&
          other.syncTable == this.syncTable &&
          other.value == this.value);
}

class SyncCursorsCompanion extends UpdateCompanion<SyncCursor> {
  final Value<String> syncTable;
  final Value<String> value;
  final Value<int> rowid;
  const SyncCursorsCompanion({
    this.syncTable = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncCursorsCompanion.insert({
    required String syncTable,
    required String value,
    this.rowid = const Value.absent(),
  }) : syncTable = Value(syncTable),
       value = Value(value);
  static Insertable<SyncCursor> custom({
    Expression<String>? syncTable,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (syncTable != null) 'sync_table': syncTable,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncCursorsCompanion copyWith({
    Value<String>? syncTable,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return SyncCursorsCompanion(
      syncTable: syncTable ?? this.syncTable,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (syncTable.present) {
      map['sync_table'] = Variable<String>(syncTable.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursorsCompanion(')
          ..write('syncTable: $syncTable, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ListsTable lists = $ListsTable(this);
  late final $TasksTable tasks = $TasksTable(this);
  late final $WriteQueueTable writeQueue = $WriteQueueTable(this);
  late final $SyncCursorsTable syncCursors = $SyncCursorsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    lists,
    tasks,
    writeQueue,
    syncCursors,
  ];
}

typedef $$ListsTableCreateCompanionBuilder =
    ListsCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      required String name,
      Value<String?> color,
      Value<String?> groupId,
      Value<bool> isClosed,
      Value<bool> isInbox,
      Value<String> viewMode,
      Value<int> smartListMode,
      Value<String> groupBy,
      Value<String> sortBy,
      Value<String> sortDir,
      Value<double> sortOrder,
      Value<int> rowid,
    });
typedef $$ListsTableUpdateCompanionBuilder =
    ListsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<String> name,
      Value<String?> color,
      Value<String?> groupId,
      Value<bool> isClosed,
      Value<bool> isInbox,
      Value<String> viewMode,
      Value<int> smartListMode,
      Value<String> groupBy,
      Value<String> sortBy,
      Value<String> sortDir,
      Value<double> sortOrder,
      Value<int> rowid,
    });

class $$ListsTableFilterComposer extends Composer<_$AppDatabase, $ListsTable> {
  $$ListsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get changedAt => $composableBuilder(
    column: $table.changedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isClosed => $composableBuilder(
    column: $table.isClosed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isInbox => $composableBuilder(
    column: $table.isInbox,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get viewMode => $composableBuilder(
    column: $table.viewMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get smartListMode => $composableBuilder(
    column: $table.smartListMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get groupBy => $composableBuilder(
    column: $table.groupBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortBy => $composableBuilder(
    column: $table.sortBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortDir => $composableBuilder(
    column: $table.sortDir,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ListsTableOrderingComposer
    extends Composer<_$AppDatabase, $ListsTable> {
  $$ListsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get changedAt => $composableBuilder(
    column: $table.changedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isClosed => $composableBuilder(
    column: $table.isClosed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isInbox => $composableBuilder(
    column: $table.isInbox,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get viewMode => $composableBuilder(
    column: $table.viewMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get smartListMode => $composableBuilder(
    column: $table.smartListMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get groupBy => $composableBuilder(
    column: $table.groupBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortBy => $composableBuilder(
    column: $table.sortBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortDir => $composableBuilder(
    column: $table.sortDir,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ListsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ListsTable> {
  $$ListsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get changedAt =>
      $composableBuilder(column: $table.changedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<String> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => column);

  GeneratedColumn<bool> get isClosed =>
      $composableBuilder(column: $table.isClosed, builder: (column) => column);

  GeneratedColumn<bool> get isInbox =>
      $composableBuilder(column: $table.isInbox, builder: (column) => column);

  GeneratedColumn<String> get viewMode =>
      $composableBuilder(column: $table.viewMode, builder: (column) => column);

  GeneratedColumn<int> get smartListMode => $composableBuilder(
    column: $table.smartListMode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get groupBy =>
      $composableBuilder(column: $table.groupBy, builder: (column) => column);

  GeneratedColumn<String> get sortBy =>
      $composableBuilder(column: $table.sortBy, builder: (column) => column);

  GeneratedColumn<String> get sortDir =>
      $composableBuilder(column: $table.sortDir, builder: (column) => column);

  GeneratedColumn<double> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$ListsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ListsTable,
          ListRow,
          $$ListsTableFilterComposer,
          $$ListsTableOrderingComposer,
          $$ListsTableAnnotationComposer,
          $$ListsTableCreateCompanionBuilder,
          $$ListsTableUpdateCompanionBuilder,
          (ListRow, BaseReferences<_$AppDatabase, $ListsTable, ListRow>),
          ListRow,
          PrefetchHooks Function()
        > {
  $$ListsTableTableManager(_$AppDatabase db, $ListsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ListsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ListsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ListsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<String?> groupId = const Value.absent(),
                Value<bool> isClosed = const Value.absent(),
                Value<bool> isInbox = const Value.absent(),
                Value<String> viewMode = const Value.absent(),
                Value<int> smartListMode = const Value.absent(),
                Value<String> groupBy = const Value.absent(),
                Value<String> sortBy = const Value.absent(),
                Value<String> sortDir = const Value.absent(),
                Value<double> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ListsCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                name: name,
                color: color,
                groupId: groupId,
                isClosed: isClosed,
                isInbox: isInbox,
                viewMode: viewMode,
                smartListMode: smartListMode,
                groupBy: groupBy,
                sortBy: sortBy,
                sortDir: sortDir,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String createdAt,
                required String updatedAt,
                required String changedAt,
                Value<int> version = const Value.absent(),
                required String name,
                Value<String?> color = const Value.absent(),
                Value<String?> groupId = const Value.absent(),
                Value<bool> isClosed = const Value.absent(),
                Value<bool> isInbox = const Value.absent(),
                Value<String> viewMode = const Value.absent(),
                Value<int> smartListMode = const Value.absent(),
                Value<String> groupBy = const Value.absent(),
                Value<String> sortBy = const Value.absent(),
                Value<String> sortDir = const Value.absent(),
                Value<double> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ListsCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                name: name,
                color: color,
                groupId: groupId,
                isClosed: isClosed,
                isInbox: isInbox,
                viewMode: viewMode,
                smartListMode: smartListMode,
                groupBy: groupBy,
                sortBy: sortBy,
                sortDir: sortDir,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ListsTable, ListRow>(table),
                  BaseReferences<_$AppDatabase, $ListsTable, ListRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ListsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ListsTable,
      ListRow,
      $$ListsTableFilterComposer,
      $$ListsTableOrderingComposer,
      $$ListsTableAnnotationComposer,
      $$ListsTableCreateCompanionBuilder,
      $$ListsTableUpdateCompanionBuilder,
      (ListRow, BaseReferences<_$AppDatabase, $ListsTable, ListRow>),
      ListRow,
      PrefetchHooks Function()
    >;
typedef $$TasksTableCreateCompanionBuilder =
    TasksCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      required String listId,
      Value<String?> parentId,
      Value<String?> repeatOriginId,
      Value<String> title,
      Value<String> content,
      Value<String> kind,
      Value<String> tags,
      Value<int> priority,
      Value<int> progress,
      Value<String?> startLocal,
      Value<String?> dueLocal,
      Value<String?> timeZone,
      Value<bool> isAllDay,
      Value<bool> isFloating,
      Value<String?> repeatRule,
      Value<String?> repeatBasis,
      Value<String?> repeatFirstDate,
      Value<String> exDates,
      Value<String> reminders,
      Value<String?> nextOccurrenceAt,
      Value<String> status,
      Value<String?> completedAt,
      Value<String?> deletedAt,
      Value<bool> isCollapsed,
      Value<String?> pinnedAt,
      Value<double> sortOrder,
      Value<int> rowid,
    });
typedef $$TasksTableUpdateCompanionBuilder =
    TasksCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<String> listId,
      Value<String?> parentId,
      Value<String?> repeatOriginId,
      Value<String> title,
      Value<String> content,
      Value<String> kind,
      Value<String> tags,
      Value<int> priority,
      Value<int> progress,
      Value<String?> startLocal,
      Value<String?> dueLocal,
      Value<String?> timeZone,
      Value<bool> isAllDay,
      Value<bool> isFloating,
      Value<String?> repeatRule,
      Value<String?> repeatBasis,
      Value<String?> repeatFirstDate,
      Value<String> exDates,
      Value<String> reminders,
      Value<String?> nextOccurrenceAt,
      Value<String> status,
      Value<String?> completedAt,
      Value<String?> deletedAt,
      Value<bool> isCollapsed,
      Value<String?> pinnedAt,
      Value<double> sortOrder,
      Value<int> rowid,
    });

class $$TasksTableFilterComposer extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get changedAt => $composableBuilder(
    column: $table.changedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get listId => $composableBuilder(
    column: $table.listId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repeatOriginId => $composableBuilder(
    column: $table.repeatOriginId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tags => $composableBuilder(
    column: $table.tags,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startLocal => $composableBuilder(
    column: $table.startLocal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueLocal => $composableBuilder(
    column: $table.dueLocal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timeZone => $composableBuilder(
    column: $table.timeZone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isAllDay => $composableBuilder(
    column: $table.isAllDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isFloating => $composableBuilder(
    column: $table.isFloating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repeatRule => $composableBuilder(
    column: $table.repeatRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repeatBasis => $composableBuilder(
    column: $table.repeatBasis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repeatFirstDate => $composableBuilder(
    column: $table.repeatFirstDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exDates => $composableBuilder(
    column: $table.exDates,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reminders => $composableBuilder(
    column: $table.reminders,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nextOccurrenceAt => $composableBuilder(
    column: $table.nextOccurrenceAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCollapsed => $composableBuilder(
    column: $table.isCollapsed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pinnedAt => $composableBuilder(
    column: $table.pinnedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TasksTableOrderingComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get changedAt => $composableBuilder(
    column: $table.changedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get listId => $composableBuilder(
    column: $table.listId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repeatOriginId => $composableBuilder(
    column: $table.repeatOriginId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tags => $composableBuilder(
    column: $table.tags,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startLocal => $composableBuilder(
    column: $table.startLocal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueLocal => $composableBuilder(
    column: $table.dueLocal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timeZone => $composableBuilder(
    column: $table.timeZone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isAllDay => $composableBuilder(
    column: $table.isAllDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isFloating => $composableBuilder(
    column: $table.isFloating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repeatRule => $composableBuilder(
    column: $table.repeatRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repeatBasis => $composableBuilder(
    column: $table.repeatBasis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repeatFirstDate => $composableBuilder(
    column: $table.repeatFirstDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exDates => $composableBuilder(
    column: $table.exDates,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reminders => $composableBuilder(
    column: $table.reminders,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nextOccurrenceAt => $composableBuilder(
    column: $table.nextOccurrenceAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCollapsed => $composableBuilder(
    column: $table.isCollapsed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pinnedAt => $composableBuilder(
    column: $table.pinnedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get changedAt =>
      $composableBuilder(column: $table.changedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get listId =>
      $composableBuilder(column: $table.listId, builder: (column) => column);

  GeneratedColumn<String> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<String> get repeatOriginId => $composableBuilder(
    column: $table.repeatOriginId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get tags =>
      $composableBuilder(column: $table.tags, builder: (column) => column);

  GeneratedColumn<int> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<int> get progress =>
      $composableBuilder(column: $table.progress, builder: (column) => column);

  GeneratedColumn<String> get startLocal => $composableBuilder(
    column: $table.startLocal,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dueLocal =>
      $composableBuilder(column: $table.dueLocal, builder: (column) => column);

  GeneratedColumn<String> get timeZone =>
      $composableBuilder(column: $table.timeZone, builder: (column) => column);

  GeneratedColumn<bool> get isAllDay =>
      $composableBuilder(column: $table.isAllDay, builder: (column) => column);

  GeneratedColumn<bool> get isFloating => $composableBuilder(
    column: $table.isFloating,
    builder: (column) => column,
  );

  GeneratedColumn<String> get repeatRule => $composableBuilder(
    column: $table.repeatRule,
    builder: (column) => column,
  );

  GeneratedColumn<String> get repeatBasis => $composableBuilder(
    column: $table.repeatBasis,
    builder: (column) => column,
  );

  GeneratedColumn<String> get repeatFirstDate => $composableBuilder(
    column: $table.repeatFirstDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get exDates =>
      $composableBuilder(column: $table.exDates, builder: (column) => column);

  GeneratedColumn<String> get reminders =>
      $composableBuilder(column: $table.reminders, builder: (column) => column);

  GeneratedColumn<String> get nextOccurrenceAt => $composableBuilder(
    column: $table.nextOccurrenceAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<bool> get isCollapsed => $composableBuilder(
    column: $table.isCollapsed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pinnedAt =>
      $composableBuilder(column: $table.pinnedAt, builder: (column) => column);

  GeneratedColumn<double> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$TasksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TasksTable,
          TaskRow,
          $$TasksTableFilterComposer,
          $$TasksTableOrderingComposer,
          $$TasksTableAnnotationComposer,
          $$TasksTableCreateCompanionBuilder,
          $$TasksTableUpdateCompanionBuilder,
          (TaskRow, BaseReferences<_$AppDatabase, $TasksTable, TaskRow>),
          TaskRow,
          PrefetchHooks Function()
        > {
  $$TasksTableTableManager(_$AppDatabase db, $TasksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> listId = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<String?> repeatOriginId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> tags = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<int> progress = const Value.absent(),
                Value<String?> startLocal = const Value.absent(),
                Value<String?> dueLocal = const Value.absent(),
                Value<String?> timeZone = const Value.absent(),
                Value<bool> isAllDay = const Value.absent(),
                Value<bool> isFloating = const Value.absent(),
                Value<String?> repeatRule = const Value.absent(),
                Value<String?> repeatBasis = const Value.absent(),
                Value<String?> repeatFirstDate = const Value.absent(),
                Value<String> exDates = const Value.absent(),
                Value<String> reminders = const Value.absent(),
                Value<String?> nextOccurrenceAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> completedAt = const Value.absent(),
                Value<String?> deletedAt = const Value.absent(),
                Value<bool> isCollapsed = const Value.absent(),
                Value<String?> pinnedAt = const Value.absent(),
                Value<double> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TasksCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                listId: listId,
                parentId: parentId,
                repeatOriginId: repeatOriginId,
                title: title,
                content: content,
                kind: kind,
                tags: tags,
                priority: priority,
                progress: progress,
                startLocal: startLocal,
                dueLocal: dueLocal,
                timeZone: timeZone,
                isAllDay: isAllDay,
                isFloating: isFloating,
                repeatRule: repeatRule,
                repeatBasis: repeatBasis,
                repeatFirstDate: repeatFirstDate,
                exDates: exDates,
                reminders: reminders,
                nextOccurrenceAt: nextOccurrenceAt,
                status: status,
                completedAt: completedAt,
                deletedAt: deletedAt,
                isCollapsed: isCollapsed,
                pinnedAt: pinnedAt,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String createdAt,
                required String updatedAt,
                required String changedAt,
                Value<int> version = const Value.absent(),
                required String listId,
                Value<String?> parentId = const Value.absent(),
                Value<String?> repeatOriginId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> tags = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<int> progress = const Value.absent(),
                Value<String?> startLocal = const Value.absent(),
                Value<String?> dueLocal = const Value.absent(),
                Value<String?> timeZone = const Value.absent(),
                Value<bool> isAllDay = const Value.absent(),
                Value<bool> isFloating = const Value.absent(),
                Value<String?> repeatRule = const Value.absent(),
                Value<String?> repeatBasis = const Value.absent(),
                Value<String?> repeatFirstDate = const Value.absent(),
                Value<String> exDates = const Value.absent(),
                Value<String> reminders = const Value.absent(),
                Value<String?> nextOccurrenceAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> completedAt = const Value.absent(),
                Value<String?> deletedAt = const Value.absent(),
                Value<bool> isCollapsed = const Value.absent(),
                Value<String?> pinnedAt = const Value.absent(),
                Value<double> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TasksCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                listId: listId,
                parentId: parentId,
                repeatOriginId: repeatOriginId,
                title: title,
                content: content,
                kind: kind,
                tags: tags,
                priority: priority,
                progress: progress,
                startLocal: startLocal,
                dueLocal: dueLocal,
                timeZone: timeZone,
                isAllDay: isAllDay,
                isFloating: isFloating,
                repeatRule: repeatRule,
                repeatBasis: repeatBasis,
                repeatFirstDate: repeatFirstDate,
                exDates: exDates,
                reminders: reminders,
                nextOccurrenceAt: nextOccurrenceAt,
                status: status,
                completedAt: completedAt,
                deletedAt: deletedAt,
                isCollapsed: isCollapsed,
                pinnedAt: pinnedAt,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TasksTable, TaskRow>(table),
                  BaseReferences<_$AppDatabase, $TasksTable, TaskRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TasksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TasksTable,
      TaskRow,
      $$TasksTableFilterComposer,
      $$TasksTableOrderingComposer,
      $$TasksTableAnnotationComposer,
      $$TasksTableCreateCompanionBuilder,
      $$TasksTableUpdateCompanionBuilder,
      (TaskRow, BaseReferences<_$AppDatabase, $TasksTable, TaskRow>),
      TaskRow,
      PrefetchHooks Function()
    >;
typedef $$WriteQueueTableCreateCompanionBuilder =
    WriteQueueCompanion Function({
      Value<int> seq,
      required String kind,
      required String rowIds,
      required String payload,
      Value<String> status,
      Value<String?> errorCode,
      Value<int> attempts,
    });
typedef $$WriteQueueTableUpdateCompanionBuilder =
    WriteQueueCompanion Function({
      Value<int> seq,
      Value<String> kind,
      Value<String> rowIds,
      Value<String> payload,
      Value<String> status,
      Value<String?> errorCode,
      Value<int> attempts,
    });

class $$WriteQueueTableFilterComposer
    extends Composer<_$AppDatabase, $WriteQueueTable> {
  $$WriteQueueTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rowIds => $composableBuilder(
    column: $table.rowIds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorCode => $composableBuilder(
    column: $table.errorCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WriteQueueTableOrderingComposer
    extends Composer<_$AppDatabase, $WriteQueueTable> {
  $$WriteQueueTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rowIds => $composableBuilder(
    column: $table.rowIds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorCode => $composableBuilder(
    column: $table.errorCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WriteQueueTableAnnotationComposer
    extends Composer<_$AppDatabase, $WriteQueueTable> {
  $$WriteQueueTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get rowIds =>
      $composableBuilder(column: $table.rowIds, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get errorCode =>
      $composableBuilder(column: $table.errorCode, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);
}

class $$WriteQueueTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WriteQueueTable,
          WriteQueueData,
          $$WriteQueueTableFilterComposer,
          $$WriteQueueTableOrderingComposer,
          $$WriteQueueTableAnnotationComposer,
          $$WriteQueueTableCreateCompanionBuilder,
          $$WriteQueueTableUpdateCompanionBuilder,
          (
            WriteQueueData,
            BaseReferences<_$AppDatabase, $WriteQueueTable, WriteQueueData>,
          ),
          WriteQueueData,
          PrefetchHooks Function()
        > {
  $$WriteQueueTableTableManager(_$AppDatabase db, $WriteQueueTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WriteQueueTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WriteQueueTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WriteQueueTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> rowIds = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> errorCode = const Value.absent(),
                Value<int> attempts = const Value.absent(),
              }) => WriteQueueCompanion(
                seq: seq,
                kind: kind,
                rowIds: rowIds,
                payload: payload,
                status: status,
                errorCode: errorCode,
                attempts: attempts,
              ),
          createCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                required String kind,
                required String rowIds,
                required String payload,
                Value<String> status = const Value.absent(),
                Value<String?> errorCode = const Value.absent(),
                Value<int> attempts = const Value.absent(),
              }) => WriteQueueCompanion.insert(
                seq: seq,
                kind: kind,
                rowIds: rowIds,
                payload: payload,
                status: status,
                errorCode: errorCode,
                attempts: attempts,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WriteQueueTable, WriteQueueData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $WriteQueueTable,
                    WriteQueueData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WriteQueueTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WriteQueueTable,
      WriteQueueData,
      $$WriteQueueTableFilterComposer,
      $$WriteQueueTableOrderingComposer,
      $$WriteQueueTableAnnotationComposer,
      $$WriteQueueTableCreateCompanionBuilder,
      $$WriteQueueTableUpdateCompanionBuilder,
      (
        WriteQueueData,
        BaseReferences<_$AppDatabase, $WriteQueueTable, WriteQueueData>,
      ),
      WriteQueueData,
      PrefetchHooks Function()
    >;
typedef $$SyncCursorsTableCreateCompanionBuilder =
    SyncCursorsCompanion Function({
      required String syncTable,
      required String value,
      Value<int> rowid,
    });
typedef $$SyncCursorsTableUpdateCompanionBuilder =
    SyncCursorsCompanion Function({
      Value<String> syncTable,
      Value<String> value,
      Value<int> rowid,
    });

class $$SyncCursorsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get syncTable => $composableBuilder(
    column: $table.syncTable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncCursorsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get syncTable => $composableBuilder(
    column: $table.syncTable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncCursorsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get syncTable =>
      $composableBuilder(column: $table.syncTable, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SyncCursorsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncCursorsTable,
          SyncCursor,
          $$SyncCursorsTableFilterComposer,
          $$SyncCursorsTableOrderingComposer,
          $$SyncCursorsTableAnnotationComposer,
          $$SyncCursorsTableCreateCompanionBuilder,
          $$SyncCursorsTableUpdateCompanionBuilder,
          (
            SyncCursor,
            BaseReferences<_$AppDatabase, $SyncCursorsTable, SyncCursor>,
          ),
          SyncCursor,
          PrefetchHooks Function()
        > {
  $$SyncCursorsTableTableManager(_$AppDatabase db, $SyncCursorsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncCursorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncCursorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncCursorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> syncTable = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion(
                syncTable: syncTable,
                value: value,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String syncTable,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion.insert(
                syncTable: syncTable,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncCursorsTable, SyncCursor>(table),
                  BaseReferences<_$AppDatabase, $SyncCursorsTable, SyncCursor>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncCursorsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncCursorsTable,
      SyncCursor,
      $$SyncCursorsTableFilterComposer,
      $$SyncCursorsTableOrderingComposer,
      $$SyncCursorsTableAnnotationComposer,
      $$SyncCursorsTableCreateCompanionBuilder,
      $$SyncCursorsTableUpdateCompanionBuilder,
      (
        SyncCursor,
        BaseReferences<_$AppDatabase, $SyncCursorsTable, SyncCursor>,
      ),
      SyncCursor,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ListsTableTableManager get lists =>
      $$ListsTableTableManager(_db, _db.lists);
  $$TasksTableTableManager get tasks =>
      $$TasksTableTableManager(_db, _db.tasks);
  $$WriteQueueTableTableManager get writeQueue =>
      $$WriteQueueTableTableManager(_db, _db.writeQueue);
  $$SyncCursorsTableTableManager get syncCursors =>
      $$SyncCursorsTableTableManager(_db, _db.syncCursors);
}
