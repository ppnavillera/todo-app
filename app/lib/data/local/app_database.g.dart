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

  /// 항목 종류 (`local_store.dart` 의 `queue…` 상수).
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

class $ChecklistItemsTable extends ChecklistItems
    with TableInfo<$ChecklistItemsTable, ChecklistItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChecklistItemsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _isCheckedMeta = const VerificationMeta(
    'isChecked',
  );
  @override
  late final GeneratedColumn<bool> isChecked = GeneratedColumn<bool>(
    'is_checked',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_checked" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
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
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    createdAt,
    updatedAt,
    changedAt,
    version,
    taskId,
    title,
    isChecked,
    sortOrder,
    isAllDay,
    startLocal,
    timeZone,
    completedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'checklist_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChecklistItem> instance, {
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
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('is_checked')) {
      context.handle(
        _isCheckedMeta,
        isChecked.isAcceptableOrUnknown(data['is_checked']!, _isCheckedMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('is_all_day')) {
      context.handle(
        _isAllDayMeta,
        isAllDay.isAcceptableOrUnknown(data['is_all_day']!, _isAllDayMeta),
      );
    }
    if (data.containsKey('start_local')) {
      context.handle(
        _startLocalMeta,
        startLocal.isAcceptableOrUnknown(data['start_local']!, _startLocalMeta),
      );
    }
    if (data.containsKey('time_zone')) {
      context.handle(
        _timeZoneMeta,
        timeZone.isAcceptableOrUnknown(data['time_zone']!, _timeZoneMeta),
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ChecklistItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChecklistItem(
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
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      isChecked: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_checked'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sort_order'],
      )!,
      isAllDay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_all_day'],
      )!,
      startLocal: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_local'],
      ),
      timeZone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time_zone'],
      ),
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}completed_at'],
      ),
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $ChecklistItemsTable createAlias(String alias) {
    return $ChecklistItemsTable(attachedDatabase, alias);
  }
}

class ChecklistItem extends DataClass implements Insertable<ChecklistItem> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final String taskId;
  final String title;
  final bool isChecked;
  final double sortOrder;
  final bool isAllDay;
  final String? startLocal;
  final String? timeZone;
  final String? completedAt;
  final String? deletedAt;
  const ChecklistItem({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.taskId,
    required this.title,
    required this.isChecked,
    required this.sortOrder,
    required this.isAllDay,
    this.startLocal,
    this.timeZone,
    this.completedAt,
    this.deletedAt,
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
    map['task_id'] = Variable<String>(taskId);
    map['title'] = Variable<String>(title);
    map['is_checked'] = Variable<bool>(isChecked);
    map['sort_order'] = Variable<double>(sortOrder);
    map['is_all_day'] = Variable<bool>(isAllDay);
    if (!nullToAbsent || startLocal != null) {
      map['start_local'] = Variable<String>(startLocal);
    }
    if (!nullToAbsent || timeZone != null) {
      map['time_zone'] = Variable<String>(timeZone);
    }
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<String>(completedAt);
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<String>(deletedAt);
    }
    return map;
  }

  ChecklistItemsCompanion toCompanion(bool nullToAbsent) {
    return ChecklistItemsCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      taskId: Value(taskId),
      title: Value(title),
      isChecked: Value(isChecked),
      sortOrder: Value(sortOrder),
      isAllDay: Value(isAllDay),
      startLocal: startLocal == null && nullToAbsent
          ? const Value.absent()
          : Value(startLocal),
      timeZone: timeZone == null && nullToAbsent
          ? const Value.absent()
          : Value(timeZone),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory ChecklistItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChecklistItem(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      taskId: serializer.fromJson<String>(json['taskId']),
      title: serializer.fromJson<String>(json['title']),
      isChecked: serializer.fromJson<bool>(json['isChecked']),
      sortOrder: serializer.fromJson<double>(json['sortOrder']),
      isAllDay: serializer.fromJson<bool>(json['isAllDay']),
      startLocal: serializer.fromJson<String?>(json['startLocal']),
      timeZone: serializer.fromJson<String?>(json['timeZone']),
      completedAt: serializer.fromJson<String?>(json['completedAt']),
      deletedAt: serializer.fromJson<String?>(json['deletedAt']),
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
      'taskId': serializer.toJson<String>(taskId),
      'title': serializer.toJson<String>(title),
      'isChecked': serializer.toJson<bool>(isChecked),
      'sortOrder': serializer.toJson<double>(sortOrder),
      'isAllDay': serializer.toJson<bool>(isAllDay),
      'startLocal': serializer.toJson<String?>(startLocal),
      'timeZone': serializer.toJson<String?>(timeZone),
      'completedAt': serializer.toJson<String?>(completedAt),
      'deletedAt': serializer.toJson<String?>(deletedAt),
    };
  }

  ChecklistItem copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    String? taskId,
    String? title,
    bool? isChecked,
    double? sortOrder,
    bool? isAllDay,
    Value<String?> startLocal = const Value.absent(),
    Value<String?> timeZone = const Value.absent(),
    Value<String?> completedAt = const Value.absent(),
    Value<String?> deletedAt = const Value.absent(),
  }) => ChecklistItem(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    taskId: taskId ?? this.taskId,
    title: title ?? this.title,
    isChecked: isChecked ?? this.isChecked,
    sortOrder: sortOrder ?? this.sortOrder,
    isAllDay: isAllDay ?? this.isAllDay,
    startLocal: startLocal.present ? startLocal.value : this.startLocal,
    timeZone: timeZone.present ? timeZone.value : this.timeZone,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  ChecklistItem copyWithCompanion(ChecklistItemsCompanion data) {
    return ChecklistItem(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      title: data.title.present ? data.title.value : this.title,
      isChecked: data.isChecked.present ? data.isChecked.value : this.isChecked,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      isAllDay: data.isAllDay.present ? data.isAllDay.value : this.isAllDay,
      startLocal: data.startLocal.present
          ? data.startLocal.value
          : this.startLocal,
      timeZone: data.timeZone.present ? data.timeZone.value : this.timeZone,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChecklistItem(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('taskId: $taskId, ')
          ..write('title: $title, ')
          ..write('isChecked: $isChecked, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isAllDay: $isAllDay, ')
          ..write('startLocal: $startLocal, ')
          ..write('timeZone: $timeZone, ')
          ..write('completedAt: $completedAt, ')
          ..write('deletedAt: $deletedAt')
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
    taskId,
    title,
    isChecked,
    sortOrder,
    isAllDay,
    startLocal,
    timeZone,
    completedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChecklistItem &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.taskId == this.taskId &&
          other.title == this.title &&
          other.isChecked == this.isChecked &&
          other.sortOrder == this.sortOrder &&
          other.isAllDay == this.isAllDay &&
          other.startLocal == this.startLocal &&
          other.timeZone == this.timeZone &&
          other.completedAt == this.completedAt &&
          other.deletedAt == this.deletedAt);
}

class ChecklistItemsCompanion extends UpdateCompanion<ChecklistItem> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<String> taskId;
  final Value<String> title;
  final Value<bool> isChecked;
  final Value<double> sortOrder;
  final Value<bool> isAllDay;
  final Value<String?> startLocal;
  final Value<String?> timeZone;
  final Value<String?> completedAt;
  final Value<String?> deletedAt;
  final Value<int> rowid;
  const ChecklistItemsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.taskId = const Value.absent(),
    this.title = const Value.absent(),
    this.isChecked = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.isAllDay = const Value.absent(),
    this.startLocal = const Value.absent(),
    this.timeZone = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChecklistItemsCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    required String taskId,
    this.title = const Value.absent(),
    this.isChecked = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.isAllDay = const Value.absent(),
    this.startLocal = const Value.absent(),
    this.timeZone = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt),
       taskId = Value(taskId);
  static Insertable<ChecklistItem> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<String>? taskId,
    Expression<String>? title,
    Expression<bool>? isChecked,
    Expression<double>? sortOrder,
    Expression<bool>? isAllDay,
    Expression<String>? startLocal,
    Expression<String>? timeZone,
    Expression<String>? completedAt,
    Expression<String>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (changedAt != null) 'changed_at': changedAt,
      if (version != null) 'version': version,
      if (taskId != null) 'task_id': taskId,
      if (title != null) 'title': title,
      if (isChecked != null) 'is_checked': isChecked,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (isAllDay != null) 'is_all_day': isAllDay,
      if (startLocal != null) 'start_local': startLocal,
      if (timeZone != null) 'time_zone': timeZone,
      if (completedAt != null) 'completed_at': completedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChecklistItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<String>? taskId,
    Value<String>? title,
    Value<bool>? isChecked,
    Value<double>? sortOrder,
    Value<bool>? isAllDay,
    Value<String?>? startLocal,
    Value<String?>? timeZone,
    Value<String?>? completedAt,
    Value<String?>? deletedAt,
    Value<int>? rowid,
  }) {
    return ChecklistItemsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      taskId: taskId ?? this.taskId,
      title: title ?? this.title,
      isChecked: isChecked ?? this.isChecked,
      sortOrder: sortOrder ?? this.sortOrder,
      isAllDay: isAllDay ?? this.isAllDay,
      startLocal: startLocal ?? this.startLocal,
      timeZone: timeZone ?? this.timeZone,
      completedAt: completedAt ?? this.completedAt,
      deletedAt: deletedAt ?? this.deletedAt,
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
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (isChecked.present) {
      map['is_checked'] = Variable<bool>(isChecked.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<double>(sortOrder.value);
    }
    if (isAllDay.present) {
      map['is_all_day'] = Variable<bool>(isAllDay.value);
    }
    if (startLocal.present) {
      map['start_local'] = Variable<String>(startLocal.value);
    }
    if (timeZone.present) {
      map['time_zone'] = Variable<String>(timeZone.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<String>(completedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<String>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChecklistItemsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('taskId: $taskId, ')
          ..write('title: $title, ')
          ..write('isChecked: $isChecked, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isAllDay: $isAllDay, ')
          ..write('startLocal: $startLocal, ')
          ..write('timeZone: $timeZone, ')
          ..write('completedAt: $completedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AttachmentsTable extends Attachments
    with TableInfo<$AttachmentsTable, Attachment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AttachmentsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _storagePathMeta = const VerificationMeta(
    'storagePath',
  );
  @override
  late final GeneratedColumn<String> storagePath = GeneratedColumn<String>(
    'storage_path',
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
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    createdAt,
    updatedAt,
    changedAt,
    version,
    taskId,
    fileName,
    mimeType,
    size,
    description,
    storagePath,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'attachments';
  @override
  VerificationContext validateIntegrity(
    Insertable<Attachment> instance, {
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
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('storage_path')) {
      context.handle(
        _storagePathMeta,
        storagePath.isAcceptableOrUnknown(
          data['storage_path']!,
          _storagePathMeta,
        ),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Attachment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Attachment(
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
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      ),
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      storagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}storage_path'],
      ),
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $AttachmentsTable createAlias(String alias) {
    return $AttachmentsTable(attachedDatabase, alias);
  }
}

class Attachment extends DataClass implements Insertable<Attachment> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final String taskId;
  final String fileName;
  final String? mimeType;
  final int? size;
  final String? description;
  final String? storagePath;
  final String? deletedAt;
  const Attachment({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.taskId,
    required this.fileName,
    this.mimeType,
    this.size,
    this.description,
    this.storagePath,
    this.deletedAt,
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
    map['task_id'] = Variable<String>(taskId);
    map['file_name'] = Variable<String>(fileName);
    if (!nullToAbsent || mimeType != null) {
      map['mime_type'] = Variable<String>(mimeType);
    }
    if (!nullToAbsent || size != null) {
      map['size'] = Variable<int>(size);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || storagePath != null) {
      map['storage_path'] = Variable<String>(storagePath);
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<String>(deletedAt);
    }
    return map;
  }

  AttachmentsCompanion toCompanion(bool nullToAbsent) {
    return AttachmentsCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      taskId: Value(taskId),
      fileName: Value(fileName),
      mimeType: mimeType == null && nullToAbsent
          ? const Value.absent()
          : Value(mimeType),
      size: size == null && nullToAbsent ? const Value.absent() : Value(size),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      storagePath: storagePath == null && nullToAbsent
          ? const Value.absent()
          : Value(storagePath),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Attachment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Attachment(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      taskId: serializer.fromJson<String>(json['taskId']),
      fileName: serializer.fromJson<String>(json['fileName']),
      mimeType: serializer.fromJson<String?>(json['mimeType']),
      size: serializer.fromJson<int?>(json['size']),
      description: serializer.fromJson<String?>(json['description']),
      storagePath: serializer.fromJson<String?>(json['storagePath']),
      deletedAt: serializer.fromJson<String?>(json['deletedAt']),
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
      'taskId': serializer.toJson<String>(taskId),
      'fileName': serializer.toJson<String>(fileName),
      'mimeType': serializer.toJson<String?>(mimeType),
      'size': serializer.toJson<int?>(size),
      'description': serializer.toJson<String?>(description),
      'storagePath': serializer.toJson<String?>(storagePath),
      'deletedAt': serializer.toJson<String?>(deletedAt),
    };
  }

  Attachment copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    String? taskId,
    String? fileName,
    Value<String?> mimeType = const Value.absent(),
    Value<int?> size = const Value.absent(),
    Value<String?> description = const Value.absent(),
    Value<String?> storagePath = const Value.absent(),
    Value<String?> deletedAt = const Value.absent(),
  }) => Attachment(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    taskId: taskId ?? this.taskId,
    fileName: fileName ?? this.fileName,
    mimeType: mimeType.present ? mimeType.value : this.mimeType,
    size: size.present ? size.value : this.size,
    description: description.present ? description.value : this.description,
    storagePath: storagePath.present ? storagePath.value : this.storagePath,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Attachment copyWithCompanion(AttachmentsCompanion data) {
    return Attachment(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      size: data.size.present ? data.size.value : this.size,
      description: data.description.present
          ? data.description.value
          : this.description,
      storagePath: data.storagePath.present
          ? data.storagePath.value
          : this.storagePath,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Attachment(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('taskId: $taskId, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('size: $size, ')
          ..write('description: $description, ')
          ..write('storagePath: $storagePath, ')
          ..write('deletedAt: $deletedAt')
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
    taskId,
    fileName,
    mimeType,
    size,
    description,
    storagePath,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Attachment &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.taskId == this.taskId &&
          other.fileName == this.fileName &&
          other.mimeType == this.mimeType &&
          other.size == this.size &&
          other.description == this.description &&
          other.storagePath == this.storagePath &&
          other.deletedAt == this.deletedAt);
}

class AttachmentsCompanion extends UpdateCompanion<Attachment> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<String> taskId;
  final Value<String> fileName;
  final Value<String?> mimeType;
  final Value<int?> size;
  final Value<String?> description;
  final Value<String?> storagePath;
  final Value<String?> deletedAt;
  final Value<int> rowid;
  const AttachmentsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.taskId = const Value.absent(),
    this.fileName = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.size = const Value.absent(),
    this.description = const Value.absent(),
    this.storagePath = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AttachmentsCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    required String taskId,
    required String fileName,
    this.mimeType = const Value.absent(),
    this.size = const Value.absent(),
    this.description = const Value.absent(),
    this.storagePath = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt),
       taskId = Value(taskId),
       fileName = Value(fileName);
  static Insertable<Attachment> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<String>? taskId,
    Expression<String>? fileName,
    Expression<String>? mimeType,
    Expression<int>? size,
    Expression<String>? description,
    Expression<String>? storagePath,
    Expression<String>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (changedAt != null) 'changed_at': changedAt,
      if (version != null) 'version': version,
      if (taskId != null) 'task_id': taskId,
      if (fileName != null) 'file_name': fileName,
      if (mimeType != null) 'mime_type': mimeType,
      if (size != null) 'size': size,
      if (description != null) 'description': description,
      if (storagePath != null) 'storage_path': storagePath,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AttachmentsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<String>? taskId,
    Value<String>? fileName,
    Value<String?>? mimeType,
    Value<int?>? size,
    Value<String?>? description,
    Value<String?>? storagePath,
    Value<String?>? deletedAt,
    Value<int>? rowid,
  }) {
    return AttachmentsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      taskId: taskId ?? this.taskId,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      size: size ?? this.size,
      description: description ?? this.description,
      storagePath: storagePath ?? this.storagePath,
      deletedAt: deletedAt ?? this.deletedAt,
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
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (storagePath.present) {
      map['storage_path'] = Variable<String>(storagePath.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<String>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AttachmentsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('taskId: $taskId, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('size: $size, ')
          ..write('description: $description, ')
          ..write('storagePath: $storagePath, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FocusRecordsTable extends FocusRecords
    with TableInfo<$FocusRecordsTable, FocusRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FocusRecordsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startAtMeta = const VerificationMeta(
    'startAt',
  );
  @override
  late final GeneratedColumn<String> startAt = GeneratedColumn<String>(
    'start_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endAtMeta = const VerificationMeta('endAt');
  @override
  late final GeneratedColumn<String> endAt = GeneratedColumn<String>(
    'end_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pausedMsMeta = const VerificationMeta(
    'pausedMs',
  );
  @override
  late final GeneratedColumn<int> pausedMs = GeneratedColumn<int>(
    'paused_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _adjustMsMeta = const VerificationMeta(
    'adjustMs',
  );
  @override
  late final GeneratedColumn<int> adjustMs = GeneratedColumn<int>(
    'adjust_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _pomoStateMeta = const VerificationMeta(
    'pomoState',
  );
  @override
  late final GeneratedColumn<int> pomoState = GeneratedColumn<int>(
    'pomo_state',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<int> state = GeneratedColumn<int>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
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
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    createdAt,
    updatedAt,
    changedAt,
    version,
    taskId,
    type,
    startAt,
    endAt,
    pausedMs,
    adjustMs,
    note,
    pomoState,
    state,
    durationMs,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'focus_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<FocusRecord> instance, {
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
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('start_at')) {
      context.handle(
        _startAtMeta,
        startAt.isAcceptableOrUnknown(data['start_at']!, _startAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startAtMeta);
    }
    if (data.containsKey('end_at')) {
      context.handle(
        _endAtMeta,
        endAt.isAcceptableOrUnknown(data['end_at']!, _endAtMeta),
      );
    } else if (isInserting) {
      context.missing(_endAtMeta);
    }
    if (data.containsKey('paused_ms')) {
      context.handle(
        _pausedMsMeta,
        pausedMs.isAcceptableOrUnknown(data['paused_ms']!, _pausedMsMeta),
      );
    }
    if (data.containsKey('adjust_ms')) {
      context.handle(
        _adjustMsMeta,
        adjustMs.isAcceptableOrUnknown(data['adjust_ms']!, _adjustMsMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('pomo_state')) {
      context.handle(
        _pomoStateMeta,
        pomoState.isAcceptableOrUnknown(data['pomo_state']!, _pomoStateMeta),
      );
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FocusRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FocusRecord(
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
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      ),
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      startAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_at'],
      )!,
      endAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_at'],
      )!,
      pausedMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paused_ms'],
      )!,
      adjustMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}adjust_ms'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      pomoState: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pomo_state'],
      ),
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}state'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $FocusRecordsTable createAlias(String alias) {
    return $FocusRecordsTable(attachedDatabase, alias);
  }
}

class FocusRecord extends DataClass implements Insertable<FocusRecord> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final String? taskId;
  final String type;
  final String startAt;
  final String endAt;
  final int pausedMs;
  final int? adjustMs;
  final String note;
  final int? pomoState;
  final int state;
  final int? durationMs;
  final String? deletedAt;
  const FocusRecord({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    this.taskId,
    required this.type,
    required this.startAt,
    required this.endAt,
    required this.pausedMs,
    this.adjustMs,
    required this.note,
    this.pomoState,
    required this.state,
    this.durationMs,
    this.deletedAt,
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
    if (!nullToAbsent || taskId != null) {
      map['task_id'] = Variable<String>(taskId);
    }
    map['type'] = Variable<String>(type);
    map['start_at'] = Variable<String>(startAt);
    map['end_at'] = Variable<String>(endAt);
    map['paused_ms'] = Variable<int>(pausedMs);
    if (!nullToAbsent || adjustMs != null) {
      map['adjust_ms'] = Variable<int>(adjustMs);
    }
    map['note'] = Variable<String>(note);
    if (!nullToAbsent || pomoState != null) {
      map['pomo_state'] = Variable<int>(pomoState);
    }
    map['state'] = Variable<int>(state);
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<String>(deletedAt);
    }
    return map;
  }

  FocusRecordsCompanion toCompanion(bool nullToAbsent) {
    return FocusRecordsCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      taskId: taskId == null && nullToAbsent
          ? const Value.absent()
          : Value(taskId),
      type: Value(type),
      startAt: Value(startAt),
      endAt: Value(endAt),
      pausedMs: Value(pausedMs),
      adjustMs: adjustMs == null && nullToAbsent
          ? const Value.absent()
          : Value(adjustMs),
      note: Value(note),
      pomoState: pomoState == null && nullToAbsent
          ? const Value.absent()
          : Value(pomoState),
      state: Value(state),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory FocusRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FocusRecord(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      taskId: serializer.fromJson<String?>(json['taskId']),
      type: serializer.fromJson<String>(json['type']),
      startAt: serializer.fromJson<String>(json['startAt']),
      endAt: serializer.fromJson<String>(json['endAt']),
      pausedMs: serializer.fromJson<int>(json['pausedMs']),
      adjustMs: serializer.fromJson<int?>(json['adjustMs']),
      note: serializer.fromJson<String>(json['note']),
      pomoState: serializer.fromJson<int?>(json['pomoState']),
      state: serializer.fromJson<int>(json['state']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
      deletedAt: serializer.fromJson<String?>(json['deletedAt']),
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
      'taskId': serializer.toJson<String?>(taskId),
      'type': serializer.toJson<String>(type),
      'startAt': serializer.toJson<String>(startAt),
      'endAt': serializer.toJson<String>(endAt),
      'pausedMs': serializer.toJson<int>(pausedMs),
      'adjustMs': serializer.toJson<int?>(adjustMs),
      'note': serializer.toJson<String>(note),
      'pomoState': serializer.toJson<int?>(pomoState),
      'state': serializer.toJson<int>(state),
      'durationMs': serializer.toJson<int?>(durationMs),
      'deletedAt': serializer.toJson<String?>(deletedAt),
    };
  }

  FocusRecord copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    Value<String?> taskId = const Value.absent(),
    String? type,
    String? startAt,
    String? endAt,
    int? pausedMs,
    Value<int?> adjustMs = const Value.absent(),
    String? note,
    Value<int?> pomoState = const Value.absent(),
    int? state,
    Value<int?> durationMs = const Value.absent(),
    Value<String?> deletedAt = const Value.absent(),
  }) => FocusRecord(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    taskId: taskId.present ? taskId.value : this.taskId,
    type: type ?? this.type,
    startAt: startAt ?? this.startAt,
    endAt: endAt ?? this.endAt,
    pausedMs: pausedMs ?? this.pausedMs,
    adjustMs: adjustMs.present ? adjustMs.value : this.adjustMs,
    note: note ?? this.note,
    pomoState: pomoState.present ? pomoState.value : this.pomoState,
    state: state ?? this.state,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  FocusRecord copyWithCompanion(FocusRecordsCompanion data) {
    return FocusRecord(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      type: data.type.present ? data.type.value : this.type,
      startAt: data.startAt.present ? data.startAt.value : this.startAt,
      endAt: data.endAt.present ? data.endAt.value : this.endAt,
      pausedMs: data.pausedMs.present ? data.pausedMs.value : this.pausedMs,
      adjustMs: data.adjustMs.present ? data.adjustMs.value : this.adjustMs,
      note: data.note.present ? data.note.value : this.note,
      pomoState: data.pomoState.present ? data.pomoState.value : this.pomoState,
      state: data.state.present ? data.state.value : this.state,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FocusRecord(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('taskId: $taskId, ')
          ..write('type: $type, ')
          ..write('startAt: $startAt, ')
          ..write('endAt: $endAt, ')
          ..write('pausedMs: $pausedMs, ')
          ..write('adjustMs: $adjustMs, ')
          ..write('note: $note, ')
          ..write('pomoState: $pomoState, ')
          ..write('state: $state, ')
          ..write('durationMs: $durationMs, ')
          ..write('deletedAt: $deletedAt')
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
    taskId,
    type,
    startAt,
    endAt,
    pausedMs,
    adjustMs,
    note,
    pomoState,
    state,
    durationMs,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FocusRecord &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.taskId == this.taskId &&
          other.type == this.type &&
          other.startAt == this.startAt &&
          other.endAt == this.endAt &&
          other.pausedMs == this.pausedMs &&
          other.adjustMs == this.adjustMs &&
          other.note == this.note &&
          other.pomoState == this.pomoState &&
          other.state == this.state &&
          other.durationMs == this.durationMs &&
          other.deletedAt == this.deletedAt);
}

class FocusRecordsCompanion extends UpdateCompanion<FocusRecord> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<String?> taskId;
  final Value<String> type;
  final Value<String> startAt;
  final Value<String> endAt;
  final Value<int> pausedMs;
  final Value<int?> adjustMs;
  final Value<String> note;
  final Value<int?> pomoState;
  final Value<int> state;
  final Value<int?> durationMs;
  final Value<String?> deletedAt;
  final Value<int> rowid;
  const FocusRecordsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.taskId = const Value.absent(),
    this.type = const Value.absent(),
    this.startAt = const Value.absent(),
    this.endAt = const Value.absent(),
    this.pausedMs = const Value.absent(),
    this.adjustMs = const Value.absent(),
    this.note = const Value.absent(),
    this.pomoState = const Value.absent(),
    this.state = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FocusRecordsCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    this.taskId = const Value.absent(),
    required String type,
    required String startAt,
    required String endAt,
    this.pausedMs = const Value.absent(),
    this.adjustMs = const Value.absent(),
    this.note = const Value.absent(),
    this.pomoState = const Value.absent(),
    this.state = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt),
       type = Value(type),
       startAt = Value(startAt),
       endAt = Value(endAt);
  static Insertable<FocusRecord> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<String>? taskId,
    Expression<String>? type,
    Expression<String>? startAt,
    Expression<String>? endAt,
    Expression<int>? pausedMs,
    Expression<int>? adjustMs,
    Expression<String>? note,
    Expression<int>? pomoState,
    Expression<int>? state,
    Expression<int>? durationMs,
    Expression<String>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (changedAt != null) 'changed_at': changedAt,
      if (version != null) 'version': version,
      if (taskId != null) 'task_id': taskId,
      if (type != null) 'type': type,
      if (startAt != null) 'start_at': startAt,
      if (endAt != null) 'end_at': endAt,
      if (pausedMs != null) 'paused_ms': pausedMs,
      if (adjustMs != null) 'adjust_ms': adjustMs,
      if (note != null) 'note': note,
      if (pomoState != null) 'pomo_state': pomoState,
      if (state != null) 'state': state,
      if (durationMs != null) 'duration_ms': durationMs,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FocusRecordsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<String?>? taskId,
    Value<String>? type,
    Value<String>? startAt,
    Value<String>? endAt,
    Value<int>? pausedMs,
    Value<int?>? adjustMs,
    Value<String>? note,
    Value<int?>? pomoState,
    Value<int>? state,
    Value<int?>? durationMs,
    Value<String?>? deletedAt,
    Value<int>? rowid,
  }) {
    return FocusRecordsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      taskId: taskId ?? this.taskId,
      type: type ?? this.type,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      pausedMs: pausedMs ?? this.pausedMs,
      adjustMs: adjustMs ?? this.adjustMs,
      note: note ?? this.note,
      pomoState: pomoState ?? this.pomoState,
      state: state ?? this.state,
      durationMs: durationMs ?? this.durationMs,
      deletedAt: deletedAt ?? this.deletedAt,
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
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (startAt.present) {
      map['start_at'] = Variable<String>(startAt.value);
    }
    if (endAt.present) {
      map['end_at'] = Variable<String>(endAt.value);
    }
    if (pausedMs.present) {
      map['paused_ms'] = Variable<int>(pausedMs.value);
    }
    if (adjustMs.present) {
      map['adjust_ms'] = Variable<int>(adjustMs.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (pomoState.present) {
      map['pomo_state'] = Variable<int>(pomoState.value);
    }
    if (state.present) {
      map['state'] = Variable<int>(state.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<String>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FocusRecordsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('taskId: $taskId, ')
          ..write('type: $type, ')
          ..write('startAt: $startAt, ')
          ..write('endAt: $endAt, ')
          ..write('pausedMs: $pausedMs, ')
          ..write('adjustMs: $adjustMs, ')
          ..write('note: $note, ')
          ..write('pomoState: $pomoState, ')
          ..write('state: $state, ')
          ..write('durationMs: $durationMs, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FocusSegmentsTable extends FocusSegments
    with TableInfo<$FocusSegmentsTable, FocusSegment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FocusSegmentsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _recordIdMeta = const VerificationMeta(
    'recordId',
  );
  @override
  late final GeneratedColumn<String> recordId = GeneratedColumn<String>(
    'record_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startAtMeta = const VerificationMeta(
    'startAt',
  );
  @override
  late final GeneratedColumn<String> startAt = GeneratedColumn<String>(
    'start_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endAtMeta = const VerificationMeta('endAt');
  @override
  late final GeneratedColumn<String> endAt = GeneratedColumn<String>(
    'end_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    createdAt,
    updatedAt,
    changedAt,
    version,
    recordId,
    startAt,
    endAt,
    taskId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'focus_segments';
  @override
  VerificationContext validateIntegrity(
    Insertable<FocusSegment> instance, {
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
    if (data.containsKey('record_id')) {
      context.handle(
        _recordIdMeta,
        recordId.isAcceptableOrUnknown(data['record_id']!, _recordIdMeta),
      );
    } else if (isInserting) {
      context.missing(_recordIdMeta);
    }
    if (data.containsKey('start_at')) {
      context.handle(
        _startAtMeta,
        startAt.isAcceptableOrUnknown(data['start_at']!, _startAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startAtMeta);
    }
    if (data.containsKey('end_at')) {
      context.handle(
        _endAtMeta,
        endAt.isAcceptableOrUnknown(data['end_at']!, _endAtMeta),
      );
    } else if (isInserting) {
      context.missing(_endAtMeta);
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FocusSegment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FocusSegment(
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
      recordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_id'],
      )!,
      startAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_at'],
      )!,
      endAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_at'],
      )!,
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      ),
    );
  }

  @override
  $FocusSegmentsTable createAlias(String alias) {
    return $FocusSegmentsTable(attachedDatabase, alias);
  }
}

class FocusSegment extends DataClass implements Insertable<FocusSegment> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final String recordId;
  final String startAt;
  final String endAt;
  final String? taskId;
  const FocusSegment({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.recordId,
    required this.startAt,
    required this.endAt,
    this.taskId,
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
    map['record_id'] = Variable<String>(recordId);
    map['start_at'] = Variable<String>(startAt);
    map['end_at'] = Variable<String>(endAt);
    if (!nullToAbsent || taskId != null) {
      map['task_id'] = Variable<String>(taskId);
    }
    return map;
  }

  FocusSegmentsCompanion toCompanion(bool nullToAbsent) {
    return FocusSegmentsCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      recordId: Value(recordId),
      startAt: Value(startAt),
      endAt: Value(endAt),
      taskId: taskId == null && nullToAbsent
          ? const Value.absent()
          : Value(taskId),
    );
  }

  factory FocusSegment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FocusSegment(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      recordId: serializer.fromJson<String>(json['recordId']),
      startAt: serializer.fromJson<String>(json['startAt']),
      endAt: serializer.fromJson<String>(json['endAt']),
      taskId: serializer.fromJson<String?>(json['taskId']),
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
      'recordId': serializer.toJson<String>(recordId),
      'startAt': serializer.toJson<String>(startAt),
      'endAt': serializer.toJson<String>(endAt),
      'taskId': serializer.toJson<String?>(taskId),
    };
  }

  FocusSegment copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    String? recordId,
    String? startAt,
    String? endAt,
    Value<String?> taskId = const Value.absent(),
  }) => FocusSegment(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    recordId: recordId ?? this.recordId,
    startAt: startAt ?? this.startAt,
    endAt: endAt ?? this.endAt,
    taskId: taskId.present ? taskId.value : this.taskId,
  );
  FocusSegment copyWithCompanion(FocusSegmentsCompanion data) {
    return FocusSegment(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      recordId: data.recordId.present ? data.recordId.value : this.recordId,
      startAt: data.startAt.present ? data.startAt.value : this.startAt,
      endAt: data.endAt.present ? data.endAt.value : this.endAt,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FocusSegment(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('recordId: $recordId, ')
          ..write('startAt: $startAt, ')
          ..write('endAt: $endAt, ')
          ..write('taskId: $taskId')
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
    recordId,
    startAt,
    endAt,
    taskId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FocusSegment &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.recordId == this.recordId &&
          other.startAt == this.startAt &&
          other.endAt == this.endAt &&
          other.taskId == this.taskId);
}

class FocusSegmentsCompanion extends UpdateCompanion<FocusSegment> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<String> recordId;
  final Value<String> startAt;
  final Value<String> endAt;
  final Value<String?> taskId;
  final Value<int> rowid;
  const FocusSegmentsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.recordId = const Value.absent(),
    this.startAt = const Value.absent(),
    this.endAt = const Value.absent(),
    this.taskId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FocusSegmentsCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    required String recordId,
    required String startAt,
    required String endAt,
    this.taskId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt),
       recordId = Value(recordId),
       startAt = Value(startAt),
       endAt = Value(endAt);
  static Insertable<FocusSegment> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<String>? recordId,
    Expression<String>? startAt,
    Expression<String>? endAt,
    Expression<String>? taskId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (changedAt != null) 'changed_at': changedAt,
      if (version != null) 'version': version,
      if (recordId != null) 'record_id': recordId,
      if (startAt != null) 'start_at': startAt,
      if (endAt != null) 'end_at': endAt,
      if (taskId != null) 'task_id': taskId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FocusSegmentsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<String>? recordId,
    Value<String>? startAt,
    Value<String>? endAt,
    Value<String?>? taskId,
    Value<int>? rowid,
  }) {
    return FocusSegmentsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      recordId: recordId ?? this.recordId,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      taskId: taskId ?? this.taskId,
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
    if (recordId.present) {
      map['record_id'] = Variable<String>(recordId.value);
    }
    if (startAt.present) {
      map['start_at'] = Variable<String>(startAt.value);
    }
    if (endAt.present) {
      map['end_at'] = Variable<String>(endAt.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FocusSegmentsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('recordId: $recordId, ')
          ..write('startAt: $startAt, ')
          ..write('endAt: $endAt, ')
          ..write('taskId: $taskId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SortOrdersTable extends SortOrders
    with TableInfo<$SortOrdersTable, SortOrder> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SortOrdersTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _viewKeyMeta = const VerificationMeta(
    'viewKey',
  );
  @override
  late final GeneratedColumn<String> viewKey = GeneratedColumn<String>(
    'view_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
    viewKey,
    taskId,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sort_orders';
  @override
  VerificationContext validateIntegrity(
    Insertable<SortOrder> instance, {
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
    if (data.containsKey('view_key')) {
      context.handle(
        _viewKeyMeta,
        viewKey.isAcceptableOrUnknown(data['view_key']!, _viewKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_viewKeyMeta);
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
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
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {viewKey, taskId},
  ];
  @override
  SortOrder map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SortOrder(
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
      viewKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}view_key'],
      )!,
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $SortOrdersTable createAlias(String alias) {
    return $SortOrdersTable(attachedDatabase, alias);
  }
}

class SortOrder extends DataClass implements Insertable<SortOrder> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final String viewKey;
  final String taskId;
  final double sortOrder;
  const SortOrder({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.viewKey,
    required this.taskId,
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
    map['view_key'] = Variable<String>(viewKey);
    map['task_id'] = Variable<String>(taskId);
    map['sort_order'] = Variable<double>(sortOrder);
    return map;
  }

  SortOrdersCompanion toCompanion(bool nullToAbsent) {
    return SortOrdersCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      viewKey: Value(viewKey),
      taskId: Value(taskId),
      sortOrder: Value(sortOrder),
    );
  }

  factory SortOrder.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SortOrder(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      viewKey: serializer.fromJson<String>(json['viewKey']),
      taskId: serializer.fromJson<String>(json['taskId']),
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
      'viewKey': serializer.toJson<String>(viewKey),
      'taskId': serializer.toJson<String>(taskId),
      'sortOrder': serializer.toJson<double>(sortOrder),
    };
  }

  SortOrder copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    String? viewKey,
    String? taskId,
    double? sortOrder,
  }) => SortOrder(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    viewKey: viewKey ?? this.viewKey,
    taskId: taskId ?? this.taskId,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  SortOrder copyWithCompanion(SortOrdersCompanion data) {
    return SortOrder(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      viewKey: data.viewKey.present ? data.viewKey.value : this.viewKey,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SortOrder(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('viewKey: $viewKey, ')
          ..write('taskId: $taskId, ')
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
    viewKey,
    taskId,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SortOrder &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.viewKey == this.viewKey &&
          other.taskId == this.taskId &&
          other.sortOrder == this.sortOrder);
}

class SortOrdersCompanion extends UpdateCompanion<SortOrder> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<String> viewKey;
  final Value<String> taskId;
  final Value<double> sortOrder;
  final Value<int> rowid;
  const SortOrdersCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.viewKey = const Value.absent(),
    this.taskId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SortOrdersCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    required String viewKey,
    required String taskId,
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt),
       viewKey = Value(viewKey),
       taskId = Value(taskId);
  static Insertable<SortOrder> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<String>? viewKey,
    Expression<String>? taskId,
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
      if (viewKey != null) 'view_key': viewKey,
      if (taskId != null) 'task_id': taskId,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SortOrdersCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<String>? viewKey,
    Value<String>? taskId,
    Value<double>? sortOrder,
    Value<int>? rowid,
  }) {
    return SortOrdersCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      viewKey: viewKey ?? this.viewKey,
      taskId: taskId ?? this.taskId,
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
    if (viewKey.present) {
      map['view_key'] = Variable<String>(viewKey.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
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
    return (StringBuffer('SortOrdersCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('viewKey: $viewKey, ')
          ..write('taskId: $taskId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PinsTable extends Pins with TableInfo<$PinsTable, Pin> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PinsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _refIdMeta = const VerificationMeta('refId');
  @override
  late final GeneratedColumn<String> refId = GeneratedColumn<String>(
    'ref_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    createdAt,
    updatedAt,
    changedAt,
    version,
    position,
    type,
    refId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pins';
  @override
  VerificationContext validateIntegrity(
    Insertable<Pin> instance, {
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
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('ref_id')) {
      context.handle(
        _refIdMeta,
        refId.isAcceptableOrUnknown(data['ref_id']!, _refIdMeta),
      );
    } else if (isInserting) {
      context.missing(_refIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Pin map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Pin(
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
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      refId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ref_id'],
      )!,
    );
  }

  @override
  $PinsTable createAlias(String alias) {
    return $PinsTable(attachedDatabase, alias);
  }
}

class Pin extends DataClass implements Insertable<Pin> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final int position;
  final String type;
  final String refId;
  const Pin({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.position,
    required this.type,
    required this.refId,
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
    map['position'] = Variable<int>(position);
    map['type'] = Variable<String>(type);
    map['ref_id'] = Variable<String>(refId);
    return map;
  }

  PinsCompanion toCompanion(bool nullToAbsent) {
    return PinsCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      position: Value(position),
      type: Value(type),
      refId: Value(refId),
    );
  }

  factory Pin.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Pin(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      position: serializer.fromJson<int>(json['position']),
      type: serializer.fromJson<String>(json['type']),
      refId: serializer.fromJson<String>(json['refId']),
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
      'position': serializer.toJson<int>(position),
      'type': serializer.toJson<String>(type),
      'refId': serializer.toJson<String>(refId),
    };
  }

  Pin copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    int? position,
    String? type,
    String? refId,
  }) => Pin(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    position: position ?? this.position,
    type: type ?? this.type,
    refId: refId ?? this.refId,
  );
  Pin copyWithCompanion(PinsCompanion data) {
    return Pin(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      position: data.position.present ? data.position.value : this.position,
      type: data.type.present ? data.type.value : this.type,
      refId: data.refId.present ? data.refId.value : this.refId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Pin(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('position: $position, ')
          ..write('type: $type, ')
          ..write('refId: $refId')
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
    position,
    type,
    refId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Pin &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.position == this.position &&
          other.type == this.type &&
          other.refId == this.refId);
}

class PinsCompanion extends UpdateCompanion<Pin> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<int> position;
  final Value<String> type;
  final Value<String> refId;
  final Value<int> rowid;
  const PinsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.position = const Value.absent(),
    this.type = const Value.absent(),
    this.refId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PinsCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    this.position = const Value.absent(),
    required String type,
    required String refId,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt),
       type = Value(type),
       refId = Value(refId);
  static Insertable<Pin> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<int>? position,
    Expression<String>? type,
    Expression<String>? refId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (changedAt != null) 'changed_at': changedAt,
      if (version != null) 'version': version,
      if (position != null) 'position': position,
      if (type != null) 'type': type,
      if (refId != null) 'ref_id': refId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PinsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<int>? position,
    Value<String>? type,
    Value<String>? refId,
    Value<int>? rowid,
  }) {
    return PinsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      position: position ?? this.position,
      type: type ?? this.type,
      refId: refId ?? this.refId,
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
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (refId.present) {
      map['ref_id'] = Variable<String>(refId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PinsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('position: $position, ')
          ..write('type: $type, ')
          ..write('refId: $refId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TagsTable extends Tags with TableInfo<$TagsTable, Tag> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TagsTable(this.attachedDatabase, [this._alias]);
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
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<Tag> instance, {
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
  Tag map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Tag(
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
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $TagsTable createAlias(String alias) {
    return $TagsTable(attachedDatabase, alias);
  }
}

class Tag extends DataClass implements Insertable<Tag> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final String name;
  final String? color;
  final double sortOrder;
  const Tag({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.name,
    this.color,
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
    map['sort_order'] = Variable<double>(sortOrder);
    return map;
  }

  TagsCompanion toCompanion(bool nullToAbsent) {
    return TagsCompanion(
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
      sortOrder: Value(sortOrder),
    );
  }

  factory Tag.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Tag(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      name: serializer.fromJson<String>(json['name']),
      color: serializer.fromJson<String?>(json['color']),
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
      'sortOrder': serializer.toJson<double>(sortOrder),
    };
  }

  Tag copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    String? name,
    Value<String?> color = const Value.absent(),
    double? sortOrder,
  }) => Tag(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    name: name ?? this.name,
    color: color.present ? color.value : this.color,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  Tag copyWithCompanion(TagsCompanion data) {
    return Tag(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      name: data.name.present ? data.name.value : this.name,
      color: data.color.present ? data.color.value : this.color,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Tag(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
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
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Tag &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.name == this.name &&
          other.color == this.color &&
          other.sortOrder == this.sortOrder);
}

class TagsCompanion extends UpdateCompanion<Tag> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<String> name;
  final Value<String?> color;
  final Value<double> sortOrder;
  final Value<int> rowid;
  const TagsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.name = const Value.absent(),
    this.color = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TagsCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    required String name,
    this.color = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt),
       name = Value(name);
  static Insertable<Tag> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<String>? name,
    Expression<String>? color,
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
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TagsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<String>? name,
    Value<String?>? color,
    Value<double>? sortOrder,
    Value<int>? rowid,
  }) {
    return TagsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      name: name ?? this.name,
      color: color ?? this.color,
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
    return (StringBuffer('TagsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ListGroupsTable extends ListGroups
    with TableInfo<$ListGroupsTable, ListGroup> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ListGroupsTable(this.attachedDatabase, [this._alias]);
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
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'list_groups';
  @override
  VerificationContext validateIntegrity(
    Insertable<ListGroup> instance, {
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
  ListGroup map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ListGroup(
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
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $ListGroupsTable createAlias(String alias) {
    return $ListGroupsTable(attachedDatabase, alias);
  }
}

class ListGroup extends DataClass implements Insertable<ListGroup> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final String name;
  final double sortOrder;
  const ListGroup({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.name,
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
    map['sort_order'] = Variable<double>(sortOrder);
    return map;
  }

  ListGroupsCompanion toCompanion(bool nullToAbsent) {
    return ListGroupsCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      name: Value(name),
      sortOrder: Value(sortOrder),
    );
  }

  factory ListGroup.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ListGroup(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      name: serializer.fromJson<String>(json['name']),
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
      'sortOrder': serializer.toJson<double>(sortOrder),
    };
  }

  ListGroup copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    String? name,
    double? sortOrder,
  }) => ListGroup(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    name: name ?? this.name,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  ListGroup copyWithCompanion(ListGroupsCompanion data) {
    return ListGroup(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      name: data.name.present ? data.name.value : this.name,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ListGroup(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('name: $name, ')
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
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ListGroup &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.name == this.name &&
          other.sortOrder == this.sortOrder);
}

class ListGroupsCompanion extends UpdateCompanion<ListGroup> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<String> name;
  final Value<double> sortOrder;
  final Value<int> rowid;
  const ListGroupsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.name = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ListGroupsCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    required String name,
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt),
       name = Value(name);
  static Insertable<ListGroup> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<String>? name,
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
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ListGroupsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<String>? name,
    Value<double>? sortOrder,
    Value<int>? rowid,
  }) {
    return ListGroupsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      name: name ?? this.name,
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
    return (StringBuffer('ListGroupsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UserSettingsTable extends UserSettings
    with TableInfo<$UserSettingsTable, UserSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserSettingsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<String> data = GeneratedColumn<String>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    createdAt,
    updatedAt,
    changedAt,
    version,
    data,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<UserSetting> instance, {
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
    if (data.containsKey('data')) {
      context.handle(
        _dataMeta,
        this.data.isAcceptableOrUnknown(data['data']!, _dataMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {userId},
  ];
  @override
  UserSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserSetting(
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
      data: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}data'],
      )!,
    );
  }

  @override
  $UserSettingsTable createAlias(String alias) {
    return $UserSettingsTable(attachedDatabase, alias);
  }
}

class UserSetting extends DataClass implements Insertable<UserSetting> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final String data;
  const UserSetting({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.data,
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
    map['data'] = Variable<String>(data);
    return map;
  }

  UserSettingsCompanion toCompanion(bool nullToAbsent) {
    return UserSettingsCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      data: Value(data),
    );
  }

  factory UserSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserSetting(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      data: serializer.fromJson<String>(json['data']),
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
      'data': serializer.toJson<String>(data),
    };
  }

  UserSetting copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    String? data,
  }) => UserSetting(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    data: data ?? this.data,
  );
  UserSetting copyWithCompanion(UserSettingsCompanion data) {
    return UserSetting(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      data: data.data.present ? data.data.value : this.data,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserSetting(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('data: $data')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, userId, createdAt, updatedAt, changedAt, version, data);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserSetting &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.data == this.data);
}

class UserSettingsCompanion extends UpdateCompanion<UserSetting> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<String> data;
  final Value<int> rowid;
  const UserSettingsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.data = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserSettingsCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    this.data = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt);
  static Insertable<UserSetting> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<String>? data,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (changedAt != null) 'changed_at': changedAt,
      if (version != null) 'version': version,
      if (data != null) 'data': data,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserSettingsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<String>? data,
    Value<int>? rowid,
  }) {
    return UserSettingsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      data: data ?? this.data,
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
    if (data.present) {
      map['data'] = Variable<String>(data.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserSettingsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('data: $data, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EntitlementsTable extends Entitlements
    with TableInfo<$EntitlementsTable, Entitlement> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EntitlementsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _planMeta = const VerificationMeta('plan');
  @override
  late final GeneratedColumn<String> plan = GeneratedColumn<String>(
    'plan',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('free'),
  );
  static const VerificationMeta _proExpiresAtMeta = const VerificationMeta(
    'proExpiresAt',
  );
  @override
  late final GeneratedColumn<String> proExpiresAt = GeneratedColumn<String>(
    'pro_expires_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _monthGridTrialEndsAtMeta =
      const VerificationMeta('monthGridTrialEndsAt');
  @override
  late final GeneratedColumn<String> monthGridTrialEndsAt =
      GeneratedColumn<String>(
        'month_grid_trial_ends_at',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    createdAt,
    updatedAt,
    changedAt,
    version,
    plan,
    proExpiresAt,
    monthGridTrialEndsAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'entitlements';
  @override
  VerificationContext validateIntegrity(
    Insertable<Entitlement> instance, {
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
    if (data.containsKey('plan')) {
      context.handle(
        _planMeta,
        plan.isAcceptableOrUnknown(data['plan']!, _planMeta),
      );
    }
    if (data.containsKey('pro_expires_at')) {
      context.handle(
        _proExpiresAtMeta,
        proExpiresAt.isAcceptableOrUnknown(
          data['pro_expires_at']!,
          _proExpiresAtMeta,
        ),
      );
    }
    if (data.containsKey('month_grid_trial_ends_at')) {
      context.handle(
        _monthGridTrialEndsAtMeta,
        monthGridTrialEndsAt.isAcceptableOrUnknown(
          data['month_grid_trial_ends_at']!,
          _monthGridTrialEndsAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {userId},
  ];
  @override
  Entitlement map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Entitlement(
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
      plan: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plan'],
      )!,
      proExpiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pro_expires_at'],
      ),
      monthGridTrialEndsAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}month_grid_trial_ends_at'],
      ),
    );
  }

  @override
  $EntitlementsTable createAlias(String alias) {
    return $EntitlementsTable(attachedDatabase, alias);
  }
}

class Entitlement extends DataClass implements Insertable<Entitlement> {
  final String id;
  final String userId;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final String plan;
  final String? proExpiresAt;
  final String? monthGridTrialEndsAt;
  const Entitlement({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.plan,
    this.proExpiresAt,
    this.monthGridTrialEndsAt,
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
    map['plan'] = Variable<String>(plan);
    if (!nullToAbsent || proExpiresAt != null) {
      map['pro_expires_at'] = Variable<String>(proExpiresAt);
    }
    if (!nullToAbsent || monthGridTrialEndsAt != null) {
      map['month_grid_trial_ends_at'] = Variable<String>(monthGridTrialEndsAt);
    }
    return map;
  }

  EntitlementsCompanion toCompanion(bool nullToAbsent) {
    return EntitlementsCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      plan: Value(plan),
      proExpiresAt: proExpiresAt == null && nullToAbsent
          ? const Value.absent()
          : Value(proExpiresAt),
      monthGridTrialEndsAt: monthGridTrialEndsAt == null && nullToAbsent
          ? const Value.absent()
          : Value(monthGridTrialEndsAt),
    );
  }

  factory Entitlement.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Entitlement(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      plan: serializer.fromJson<String>(json['plan']),
      proExpiresAt: serializer.fromJson<String?>(json['proExpiresAt']),
      monthGridTrialEndsAt: serializer.fromJson<String?>(
        json['monthGridTrialEndsAt'],
      ),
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
      'plan': serializer.toJson<String>(plan),
      'proExpiresAt': serializer.toJson<String?>(proExpiresAt),
      'monthGridTrialEndsAt': serializer.toJson<String?>(monthGridTrialEndsAt),
    };
  }

  Entitlement copyWith({
    String? id,
    String? userId,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    String? plan,
    Value<String?> proExpiresAt = const Value.absent(),
    Value<String?> monthGridTrialEndsAt = const Value.absent(),
  }) => Entitlement(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    plan: plan ?? this.plan,
    proExpiresAt: proExpiresAt.present ? proExpiresAt.value : this.proExpiresAt,
    monthGridTrialEndsAt: monthGridTrialEndsAt.present
        ? monthGridTrialEndsAt.value
        : this.monthGridTrialEndsAt,
  );
  Entitlement copyWithCompanion(EntitlementsCompanion data) {
    return Entitlement(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      plan: data.plan.present ? data.plan.value : this.plan,
      proExpiresAt: data.proExpiresAt.present
          ? data.proExpiresAt.value
          : this.proExpiresAt,
      monthGridTrialEndsAt: data.monthGridTrialEndsAt.present
          ? data.monthGridTrialEndsAt.value
          : this.monthGridTrialEndsAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Entitlement(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('plan: $plan, ')
          ..write('proExpiresAt: $proExpiresAt, ')
          ..write('monthGridTrialEndsAt: $monthGridTrialEndsAt')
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
    plan,
    proExpiresAt,
    monthGridTrialEndsAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Entitlement &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.plan == this.plan &&
          other.proExpiresAt == this.proExpiresAt &&
          other.monthGridTrialEndsAt == this.monthGridTrialEndsAt);
}

class EntitlementsCompanion extends UpdateCompanion<Entitlement> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<String> plan;
  final Value<String?> proExpiresAt;
  final Value<String?> monthGridTrialEndsAt;
  final Value<int> rowid;
  const EntitlementsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.plan = const Value.absent(),
    this.proExpiresAt = const Value.absent(),
    this.monthGridTrialEndsAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EntitlementsCompanion.insert({
    required String id,
    required String userId,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    this.plan = const Value.absent(),
    this.proExpiresAt = const Value.absent(),
    this.monthGridTrialEndsAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt);
  static Insertable<Entitlement> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<String>? plan,
    Expression<String>? proExpiresAt,
    Expression<String>? monthGridTrialEndsAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (changedAt != null) 'changed_at': changedAt,
      if (version != null) 'version': version,
      if (plan != null) 'plan': plan,
      if (proExpiresAt != null) 'pro_expires_at': proExpiresAt,
      if (monthGridTrialEndsAt != null)
        'month_grid_trial_ends_at': monthGridTrialEndsAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EntitlementsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<String>? plan,
    Value<String?>? proExpiresAt,
    Value<String?>? monthGridTrialEndsAt,
    Value<int>? rowid,
  }) {
    return EntitlementsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      plan: plan ?? this.plan,
      proExpiresAt: proExpiresAt ?? this.proExpiresAt,
      monthGridTrialEndsAt: monthGridTrialEndsAt ?? this.monthGridTrialEndsAt,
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
    if (plan.present) {
      map['plan'] = Variable<String>(plan.value);
    }
    if (proExpiresAt.present) {
      map['pro_expires_at'] = Variable<String>(proExpiresAt.value);
    }
    if (monthGridTrialEndsAt.present) {
      map['month_grid_trial_ends_at'] = Variable<String>(
        monthGridTrialEndsAt.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EntitlementsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('plan: $plan, ')
          ..write('proExpiresAt: $proExpiresAt, ')
          ..write('monthGridTrialEndsAt: $monthGridTrialEndsAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlanLimitsTable extends PlanLimits
    with TableInfo<$PlanLimitsTable, PlanLimit> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlanLimitsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _planMeta = const VerificationMeta('plan');
  @override
  late final GeneratedColumn<String> plan = GeneratedColumn<String>(
    'plan',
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
  static const VerificationMeta _maxListsMeta = const VerificationMeta(
    'maxLists',
  );
  @override
  late final GeneratedColumn<int> maxLists = GeneratedColumn<int>(
    'max_lists',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maxTasksPerListMeta = const VerificationMeta(
    'maxTasksPerList',
  );
  @override
  late final GeneratedColumn<int> maxTasksPerList = GeneratedColumn<int>(
    'max_tasks_per_list',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maxChecklistItemsMeta = const VerificationMeta(
    'maxChecklistItems',
  );
  @override
  late final GeneratedColumn<int> maxChecklistItems = GeneratedColumn<int>(
    'max_checklist_items',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maxUploadsPerDayMeta = const VerificationMeta(
    'maxUploadsPerDay',
  );
  @override
  late final GeneratedColumn<int> maxUploadsPerDay = GeneratedColumn<int>(
    'max_uploads_per_day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maxRemindersMeta = const VerificationMeta(
    'maxReminders',
  );
  @override
  late final GeneratedColumn<int> maxReminders = GeneratedColumn<int>(
    'max_reminders',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maxAttachmentsMeta = const VerificationMeta(
    'maxAttachments',
  );
  @override
  late final GeneratedColumn<int> maxAttachments = GeneratedColumn<int>(
    'max_attachments',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maxSubtaskDepthMeta = const VerificationMeta(
    'maxSubtaskDepth',
  );
  @override
  late final GeneratedColumn<int> maxSubtaskDepth = GeneratedColumn<int>(
    'max_subtask_depth',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maxAttachmentBytesMeta =
      const VerificationMeta('maxAttachmentBytes');
  @override
  late final GeneratedColumn<int> maxAttachmentBytes = GeneratedColumn<int>(
    'max_attachment_bytes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _allowedAttachmentMimeMeta =
      const VerificationMeta('allowedAttachmentMime');
  @override
  late final GeneratedColumn<String> allowedAttachmentMime =
      GeneratedColumn<String>(
        'allowed_attachment_mime',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    plan,
    createdAt,
    updatedAt,
    changedAt,
    version,
    maxLists,
    maxTasksPerList,
    maxChecklistItems,
    maxUploadsPerDay,
    maxReminders,
    maxAttachments,
    maxSubtaskDepth,
    maxAttachmentBytes,
    allowedAttachmentMime,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plan_limits';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlanLimit> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('plan')) {
      context.handle(
        _planMeta,
        plan.isAcceptableOrUnknown(data['plan']!, _planMeta),
      );
    } else if (isInserting) {
      context.missing(_planMeta);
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
    if (data.containsKey('max_lists')) {
      context.handle(
        _maxListsMeta,
        maxLists.isAcceptableOrUnknown(data['max_lists']!, _maxListsMeta),
      );
    } else if (isInserting) {
      context.missing(_maxListsMeta);
    }
    if (data.containsKey('max_tasks_per_list')) {
      context.handle(
        _maxTasksPerListMeta,
        maxTasksPerList.isAcceptableOrUnknown(
          data['max_tasks_per_list']!,
          _maxTasksPerListMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_maxTasksPerListMeta);
    }
    if (data.containsKey('max_checklist_items')) {
      context.handle(
        _maxChecklistItemsMeta,
        maxChecklistItems.isAcceptableOrUnknown(
          data['max_checklist_items']!,
          _maxChecklistItemsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_maxChecklistItemsMeta);
    }
    if (data.containsKey('max_uploads_per_day')) {
      context.handle(
        _maxUploadsPerDayMeta,
        maxUploadsPerDay.isAcceptableOrUnknown(
          data['max_uploads_per_day']!,
          _maxUploadsPerDayMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_maxUploadsPerDayMeta);
    }
    if (data.containsKey('max_reminders')) {
      context.handle(
        _maxRemindersMeta,
        maxReminders.isAcceptableOrUnknown(
          data['max_reminders']!,
          _maxRemindersMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_maxRemindersMeta);
    }
    if (data.containsKey('max_attachments')) {
      context.handle(
        _maxAttachmentsMeta,
        maxAttachments.isAcceptableOrUnknown(
          data['max_attachments']!,
          _maxAttachmentsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_maxAttachmentsMeta);
    }
    if (data.containsKey('max_subtask_depth')) {
      context.handle(
        _maxSubtaskDepthMeta,
        maxSubtaskDepth.isAcceptableOrUnknown(
          data['max_subtask_depth']!,
          _maxSubtaskDepthMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_maxSubtaskDepthMeta);
    }
    if (data.containsKey('max_attachment_bytes')) {
      context.handle(
        _maxAttachmentBytesMeta,
        maxAttachmentBytes.isAcceptableOrUnknown(
          data['max_attachment_bytes']!,
          _maxAttachmentBytesMeta,
        ),
      );
    }
    if (data.containsKey('allowed_attachment_mime')) {
      context.handle(
        _allowedAttachmentMimeMeta,
        allowedAttachmentMime.isAcceptableOrUnknown(
          data['allowed_attachment_mime']!,
          _allowedAttachmentMimeMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {plan};
  @override
  PlanLimit map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlanLimit(
      plan: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plan'],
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
      maxLists: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_lists'],
      )!,
      maxTasksPerList: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_tasks_per_list'],
      )!,
      maxChecklistItems: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_checklist_items'],
      )!,
      maxUploadsPerDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_uploads_per_day'],
      )!,
      maxReminders: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_reminders'],
      )!,
      maxAttachments: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_attachments'],
      )!,
      maxSubtaskDepth: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_subtask_depth'],
      )!,
      maxAttachmentBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_attachment_bytes'],
      ),
      allowedAttachmentMime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}allowed_attachment_mime'],
      ),
    );
  }

  @override
  $PlanLimitsTable createAlias(String alias) {
    return $PlanLimitsTable(attachedDatabase, alias);
  }
}

class PlanLimit extends DataClass implements Insertable<PlanLimit> {
  final String plan;
  final String createdAt;
  final String updatedAt;
  final String changedAt;
  final int version;
  final int maxLists;
  final int maxTasksPerList;
  final int maxChecklistItems;
  final int maxUploadsPerDay;
  final int maxReminders;
  final int maxAttachments;
  final int maxSubtaskDepth;
  final int? maxAttachmentBytes;
  final String? allowedAttachmentMime;
  const PlanLimit({
    required this.plan,
    required this.createdAt,
    required this.updatedAt,
    required this.changedAt,
    required this.version,
    required this.maxLists,
    required this.maxTasksPerList,
    required this.maxChecklistItems,
    required this.maxUploadsPerDay,
    required this.maxReminders,
    required this.maxAttachments,
    required this.maxSubtaskDepth,
    this.maxAttachmentBytes,
    this.allowedAttachmentMime,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['plan'] = Variable<String>(plan);
    map['created_at'] = Variable<String>(createdAt);
    map['updated_at'] = Variable<String>(updatedAt);
    map['changed_at'] = Variable<String>(changedAt);
    map['version'] = Variable<int>(version);
    map['max_lists'] = Variable<int>(maxLists);
    map['max_tasks_per_list'] = Variable<int>(maxTasksPerList);
    map['max_checklist_items'] = Variable<int>(maxChecklistItems);
    map['max_uploads_per_day'] = Variable<int>(maxUploadsPerDay);
    map['max_reminders'] = Variable<int>(maxReminders);
    map['max_attachments'] = Variable<int>(maxAttachments);
    map['max_subtask_depth'] = Variable<int>(maxSubtaskDepth);
    if (!nullToAbsent || maxAttachmentBytes != null) {
      map['max_attachment_bytes'] = Variable<int>(maxAttachmentBytes);
    }
    if (!nullToAbsent || allowedAttachmentMime != null) {
      map['allowed_attachment_mime'] = Variable<String>(allowedAttachmentMime);
    }
    return map;
  }

  PlanLimitsCompanion toCompanion(bool nullToAbsent) {
    return PlanLimitsCompanion(
      plan: Value(plan),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      changedAt: Value(changedAt),
      version: Value(version),
      maxLists: Value(maxLists),
      maxTasksPerList: Value(maxTasksPerList),
      maxChecklistItems: Value(maxChecklistItems),
      maxUploadsPerDay: Value(maxUploadsPerDay),
      maxReminders: Value(maxReminders),
      maxAttachments: Value(maxAttachments),
      maxSubtaskDepth: Value(maxSubtaskDepth),
      maxAttachmentBytes: maxAttachmentBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(maxAttachmentBytes),
      allowedAttachmentMime: allowedAttachmentMime == null && nullToAbsent
          ? const Value.absent()
          : Value(allowedAttachmentMime),
    );
  }

  factory PlanLimit.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlanLimit(
      plan: serializer.fromJson<String>(json['plan']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      changedAt: serializer.fromJson<String>(json['changedAt']),
      version: serializer.fromJson<int>(json['version']),
      maxLists: serializer.fromJson<int>(json['maxLists']),
      maxTasksPerList: serializer.fromJson<int>(json['maxTasksPerList']),
      maxChecklistItems: serializer.fromJson<int>(json['maxChecklistItems']),
      maxUploadsPerDay: serializer.fromJson<int>(json['maxUploadsPerDay']),
      maxReminders: serializer.fromJson<int>(json['maxReminders']),
      maxAttachments: serializer.fromJson<int>(json['maxAttachments']),
      maxSubtaskDepth: serializer.fromJson<int>(json['maxSubtaskDepth']),
      maxAttachmentBytes: serializer.fromJson<int?>(json['maxAttachmentBytes']),
      allowedAttachmentMime: serializer.fromJson<String?>(
        json['allowedAttachmentMime'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'plan': serializer.toJson<String>(plan),
      'createdAt': serializer.toJson<String>(createdAt),
      'updatedAt': serializer.toJson<String>(updatedAt),
      'changedAt': serializer.toJson<String>(changedAt),
      'version': serializer.toJson<int>(version),
      'maxLists': serializer.toJson<int>(maxLists),
      'maxTasksPerList': serializer.toJson<int>(maxTasksPerList),
      'maxChecklistItems': serializer.toJson<int>(maxChecklistItems),
      'maxUploadsPerDay': serializer.toJson<int>(maxUploadsPerDay),
      'maxReminders': serializer.toJson<int>(maxReminders),
      'maxAttachments': serializer.toJson<int>(maxAttachments),
      'maxSubtaskDepth': serializer.toJson<int>(maxSubtaskDepth),
      'maxAttachmentBytes': serializer.toJson<int?>(maxAttachmentBytes),
      'allowedAttachmentMime': serializer.toJson<String?>(
        allowedAttachmentMime,
      ),
    };
  }

  PlanLimit copyWith({
    String? plan,
    String? createdAt,
    String? updatedAt,
    String? changedAt,
    int? version,
    int? maxLists,
    int? maxTasksPerList,
    int? maxChecklistItems,
    int? maxUploadsPerDay,
    int? maxReminders,
    int? maxAttachments,
    int? maxSubtaskDepth,
    Value<int?> maxAttachmentBytes = const Value.absent(),
    Value<String?> allowedAttachmentMime = const Value.absent(),
  }) => PlanLimit(
    plan: plan ?? this.plan,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    changedAt: changedAt ?? this.changedAt,
    version: version ?? this.version,
    maxLists: maxLists ?? this.maxLists,
    maxTasksPerList: maxTasksPerList ?? this.maxTasksPerList,
    maxChecklistItems: maxChecklistItems ?? this.maxChecklistItems,
    maxUploadsPerDay: maxUploadsPerDay ?? this.maxUploadsPerDay,
    maxReminders: maxReminders ?? this.maxReminders,
    maxAttachments: maxAttachments ?? this.maxAttachments,
    maxSubtaskDepth: maxSubtaskDepth ?? this.maxSubtaskDepth,
    maxAttachmentBytes: maxAttachmentBytes.present
        ? maxAttachmentBytes.value
        : this.maxAttachmentBytes,
    allowedAttachmentMime: allowedAttachmentMime.present
        ? allowedAttachmentMime.value
        : this.allowedAttachmentMime,
  );
  PlanLimit copyWithCompanion(PlanLimitsCompanion data) {
    return PlanLimit(
      plan: data.plan.present ? data.plan.value : this.plan,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      version: data.version.present ? data.version.value : this.version,
      maxLists: data.maxLists.present ? data.maxLists.value : this.maxLists,
      maxTasksPerList: data.maxTasksPerList.present
          ? data.maxTasksPerList.value
          : this.maxTasksPerList,
      maxChecklistItems: data.maxChecklistItems.present
          ? data.maxChecklistItems.value
          : this.maxChecklistItems,
      maxUploadsPerDay: data.maxUploadsPerDay.present
          ? data.maxUploadsPerDay.value
          : this.maxUploadsPerDay,
      maxReminders: data.maxReminders.present
          ? data.maxReminders.value
          : this.maxReminders,
      maxAttachments: data.maxAttachments.present
          ? data.maxAttachments.value
          : this.maxAttachments,
      maxSubtaskDepth: data.maxSubtaskDepth.present
          ? data.maxSubtaskDepth.value
          : this.maxSubtaskDepth,
      maxAttachmentBytes: data.maxAttachmentBytes.present
          ? data.maxAttachmentBytes.value
          : this.maxAttachmentBytes,
      allowedAttachmentMime: data.allowedAttachmentMime.present
          ? data.allowedAttachmentMime.value
          : this.allowedAttachmentMime,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlanLimit(')
          ..write('plan: $plan, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('maxLists: $maxLists, ')
          ..write('maxTasksPerList: $maxTasksPerList, ')
          ..write('maxChecklistItems: $maxChecklistItems, ')
          ..write('maxUploadsPerDay: $maxUploadsPerDay, ')
          ..write('maxReminders: $maxReminders, ')
          ..write('maxAttachments: $maxAttachments, ')
          ..write('maxSubtaskDepth: $maxSubtaskDepth, ')
          ..write('maxAttachmentBytes: $maxAttachmentBytes, ')
          ..write('allowedAttachmentMime: $allowedAttachmentMime')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    plan,
    createdAt,
    updatedAt,
    changedAt,
    version,
    maxLists,
    maxTasksPerList,
    maxChecklistItems,
    maxUploadsPerDay,
    maxReminders,
    maxAttachments,
    maxSubtaskDepth,
    maxAttachmentBytes,
    allowedAttachmentMime,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlanLimit &&
          other.plan == this.plan &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.changedAt == this.changedAt &&
          other.version == this.version &&
          other.maxLists == this.maxLists &&
          other.maxTasksPerList == this.maxTasksPerList &&
          other.maxChecklistItems == this.maxChecklistItems &&
          other.maxUploadsPerDay == this.maxUploadsPerDay &&
          other.maxReminders == this.maxReminders &&
          other.maxAttachments == this.maxAttachments &&
          other.maxSubtaskDepth == this.maxSubtaskDepth &&
          other.maxAttachmentBytes == this.maxAttachmentBytes &&
          other.allowedAttachmentMime == this.allowedAttachmentMime);
}

class PlanLimitsCompanion extends UpdateCompanion<PlanLimit> {
  final Value<String> plan;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<String> changedAt;
  final Value<int> version;
  final Value<int> maxLists;
  final Value<int> maxTasksPerList;
  final Value<int> maxChecklistItems;
  final Value<int> maxUploadsPerDay;
  final Value<int> maxReminders;
  final Value<int> maxAttachments;
  final Value<int> maxSubtaskDepth;
  final Value<int?> maxAttachmentBytes;
  final Value<String?> allowedAttachmentMime;
  final Value<int> rowid;
  const PlanLimitsCompanion({
    this.plan = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.maxLists = const Value.absent(),
    this.maxTasksPerList = const Value.absent(),
    this.maxChecklistItems = const Value.absent(),
    this.maxUploadsPerDay = const Value.absent(),
    this.maxReminders = const Value.absent(),
    this.maxAttachments = const Value.absent(),
    this.maxSubtaskDepth = const Value.absent(),
    this.maxAttachmentBytes = const Value.absent(),
    this.allowedAttachmentMime = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlanLimitsCompanion.insert({
    required String plan,
    required String createdAt,
    required String updatedAt,
    required String changedAt,
    this.version = const Value.absent(),
    required int maxLists,
    required int maxTasksPerList,
    required int maxChecklistItems,
    required int maxUploadsPerDay,
    required int maxReminders,
    required int maxAttachments,
    required int maxSubtaskDepth,
    this.maxAttachmentBytes = const Value.absent(),
    this.allowedAttachmentMime = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : plan = Value(plan),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       changedAt = Value(changedAt),
       maxLists = Value(maxLists),
       maxTasksPerList = Value(maxTasksPerList),
       maxChecklistItems = Value(maxChecklistItems),
       maxUploadsPerDay = Value(maxUploadsPerDay),
       maxReminders = Value(maxReminders),
       maxAttachments = Value(maxAttachments),
       maxSubtaskDepth = Value(maxSubtaskDepth);
  static Insertable<PlanLimit> custom({
    Expression<String>? plan,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<String>? changedAt,
    Expression<int>? version,
    Expression<int>? maxLists,
    Expression<int>? maxTasksPerList,
    Expression<int>? maxChecklistItems,
    Expression<int>? maxUploadsPerDay,
    Expression<int>? maxReminders,
    Expression<int>? maxAttachments,
    Expression<int>? maxSubtaskDepth,
    Expression<int>? maxAttachmentBytes,
    Expression<String>? allowedAttachmentMime,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (plan != null) 'plan': plan,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (changedAt != null) 'changed_at': changedAt,
      if (version != null) 'version': version,
      if (maxLists != null) 'max_lists': maxLists,
      if (maxTasksPerList != null) 'max_tasks_per_list': maxTasksPerList,
      if (maxChecklistItems != null) 'max_checklist_items': maxChecklistItems,
      if (maxUploadsPerDay != null) 'max_uploads_per_day': maxUploadsPerDay,
      if (maxReminders != null) 'max_reminders': maxReminders,
      if (maxAttachments != null) 'max_attachments': maxAttachments,
      if (maxSubtaskDepth != null) 'max_subtask_depth': maxSubtaskDepth,
      if (maxAttachmentBytes != null)
        'max_attachment_bytes': maxAttachmentBytes,
      if (allowedAttachmentMime != null)
        'allowed_attachment_mime': allowedAttachmentMime,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlanLimitsCompanion copyWith({
    Value<String>? plan,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<String>? changedAt,
    Value<int>? version,
    Value<int>? maxLists,
    Value<int>? maxTasksPerList,
    Value<int>? maxChecklistItems,
    Value<int>? maxUploadsPerDay,
    Value<int>? maxReminders,
    Value<int>? maxAttachments,
    Value<int>? maxSubtaskDepth,
    Value<int?>? maxAttachmentBytes,
    Value<String?>? allowedAttachmentMime,
    Value<int>? rowid,
  }) {
    return PlanLimitsCompanion(
      plan: plan ?? this.plan,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      changedAt: changedAt ?? this.changedAt,
      version: version ?? this.version,
      maxLists: maxLists ?? this.maxLists,
      maxTasksPerList: maxTasksPerList ?? this.maxTasksPerList,
      maxChecklistItems: maxChecklistItems ?? this.maxChecklistItems,
      maxUploadsPerDay: maxUploadsPerDay ?? this.maxUploadsPerDay,
      maxReminders: maxReminders ?? this.maxReminders,
      maxAttachments: maxAttachments ?? this.maxAttachments,
      maxSubtaskDepth: maxSubtaskDepth ?? this.maxSubtaskDepth,
      maxAttachmentBytes: maxAttachmentBytes ?? this.maxAttachmentBytes,
      allowedAttachmentMime:
          allowedAttachmentMime ?? this.allowedAttachmentMime,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (plan.present) {
      map['plan'] = Variable<String>(plan.value);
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
    if (maxLists.present) {
      map['max_lists'] = Variable<int>(maxLists.value);
    }
    if (maxTasksPerList.present) {
      map['max_tasks_per_list'] = Variable<int>(maxTasksPerList.value);
    }
    if (maxChecklistItems.present) {
      map['max_checklist_items'] = Variable<int>(maxChecklistItems.value);
    }
    if (maxUploadsPerDay.present) {
      map['max_uploads_per_day'] = Variable<int>(maxUploadsPerDay.value);
    }
    if (maxReminders.present) {
      map['max_reminders'] = Variable<int>(maxReminders.value);
    }
    if (maxAttachments.present) {
      map['max_attachments'] = Variable<int>(maxAttachments.value);
    }
    if (maxSubtaskDepth.present) {
      map['max_subtask_depth'] = Variable<int>(maxSubtaskDepth.value);
    }
    if (maxAttachmentBytes.present) {
      map['max_attachment_bytes'] = Variable<int>(maxAttachmentBytes.value);
    }
    if (allowedAttachmentMime.present) {
      map['allowed_attachment_mime'] = Variable<String>(
        allowedAttachmentMime.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlanLimitsCompanion(')
          ..write('plan: $plan, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('changedAt: $changedAt, ')
          ..write('version: $version, ')
          ..write('maxLists: $maxLists, ')
          ..write('maxTasksPerList: $maxTasksPerList, ')
          ..write('maxChecklistItems: $maxChecklistItems, ')
          ..write('maxUploadsPerDay: $maxUploadsPerDay, ')
          ..write('maxReminders: $maxReminders, ')
          ..write('maxAttachments: $maxAttachments, ')
          ..write('maxSubtaskDepth: $maxSubtaskDepth, ')
          ..write('maxAttachmentBytes: $maxAttachmentBytes, ')
          ..write('allowedAttachmentMime: $allowedAttachmentMime, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DeviceValuesTable extends DeviceValues
    with TableInfo<$DeviceValuesTable, DeviceValue> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DeviceValuesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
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
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'device_values';
  @override
  VerificationContext validateIntegrity(
    Insertable<DeviceValue> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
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
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  DeviceValue map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DeviceValue(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $DeviceValuesTable createAlias(String alias) {
    return $DeviceValuesTable(attachedDatabase, alias);
  }
}

class DeviceValue extends DataClass implements Insertable<DeviceValue> {
  final String key;
  final String value;
  const DeviceValue({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  DeviceValuesCompanion toCompanion(bool nullToAbsent) {
    return DeviceValuesCompanion(key: Value(key), value: Value(value));
  }

  factory DeviceValue.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DeviceValue(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  DeviceValue copyWith({String? key, String? value}) =>
      DeviceValue(key: key ?? this.key, value: value ?? this.value);
  DeviceValue copyWithCompanion(DeviceValuesCompanion data) {
    return DeviceValue(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DeviceValue(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeviceValue &&
          other.key == this.key &&
          other.value == this.value);
}

class DeviceValuesCompanion extends UpdateCompanion<DeviceValue> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const DeviceValuesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DeviceValuesCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<DeviceValue> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DeviceValuesCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return DeviceValuesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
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
    return (StringBuffer('DeviceValuesCompanion(')
          ..write('key: $key, ')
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
  late final $ChecklistItemsTable checklistItems = $ChecklistItemsTable(this);
  late final $AttachmentsTable attachments = $AttachmentsTable(this);
  late final $FocusRecordsTable focusRecords = $FocusRecordsTable(this);
  late final $FocusSegmentsTable focusSegments = $FocusSegmentsTable(this);
  late final $SortOrdersTable sortOrders = $SortOrdersTable(this);
  late final $PinsTable pins = $PinsTable(this);
  late final $TagsTable tags = $TagsTable(this);
  late final $ListGroupsTable listGroups = $ListGroupsTable(this);
  late final $UserSettingsTable userSettings = $UserSettingsTable(this);
  late final $EntitlementsTable entitlements = $EntitlementsTable(this);
  late final $PlanLimitsTable planLimits = $PlanLimitsTable(this);
  late final $DeviceValuesTable deviceValues = $DeviceValuesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    lists,
    tasks,
    writeQueue,
    syncCursors,
    checklistItems,
    attachments,
    focusRecords,
    focusSegments,
    sortOrders,
    pins,
    tags,
    listGroups,
    userSettings,
    entitlements,
    planLimits,
    deviceValues,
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
typedef $$ChecklistItemsTableCreateCompanionBuilder =
    ChecklistItemsCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      required String taskId,
      Value<String> title,
      Value<bool> isChecked,
      Value<double> sortOrder,
      Value<bool> isAllDay,
      Value<String?> startLocal,
      Value<String?> timeZone,
      Value<String?> completedAt,
      Value<String?> deletedAt,
      Value<int> rowid,
    });
typedef $$ChecklistItemsTableUpdateCompanionBuilder =
    ChecklistItemsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<String> taskId,
      Value<String> title,
      Value<bool> isChecked,
      Value<double> sortOrder,
      Value<bool> isAllDay,
      Value<String?> startLocal,
      Value<String?> timeZone,
      Value<String?> completedAt,
      Value<String?> deletedAt,
      Value<int> rowid,
    });

class $$ChecklistItemsTableFilterComposer
    extends Composer<_$AppDatabase, $ChecklistItemsTable> {
  $$ChecklistItemsTableFilterComposer({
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

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isChecked => $composableBuilder(
    column: $table.isChecked,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isAllDay => $composableBuilder(
    column: $table.isAllDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startLocal => $composableBuilder(
    column: $table.startLocal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timeZone => $composableBuilder(
    column: $table.timeZone,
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
}

class $$ChecklistItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $ChecklistItemsTable> {
  $$ChecklistItemsTableOrderingComposer({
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

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isChecked => $composableBuilder(
    column: $table.isChecked,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isAllDay => $composableBuilder(
    column: $table.isAllDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startLocal => $composableBuilder(
    column: $table.startLocal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timeZone => $composableBuilder(
    column: $table.timeZone,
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
}

class $$ChecklistItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChecklistItemsTable> {
  $$ChecklistItemsTableAnnotationComposer({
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

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<bool> get isChecked =>
      $composableBuilder(column: $table.isChecked, builder: (column) => column);

  GeneratedColumn<double> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<bool> get isAllDay =>
      $composableBuilder(column: $table.isAllDay, builder: (column) => column);

  GeneratedColumn<String> get startLocal => $composableBuilder(
    column: $table.startLocal,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timeZone =>
      $composableBuilder(column: $table.timeZone, builder: (column) => column);

  GeneratedColumn<String> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$ChecklistItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChecklistItemsTable,
          ChecklistItem,
          $$ChecklistItemsTableFilterComposer,
          $$ChecklistItemsTableOrderingComposer,
          $$ChecklistItemsTableAnnotationComposer,
          $$ChecklistItemsTableCreateCompanionBuilder,
          $$ChecklistItemsTableUpdateCompanionBuilder,
          (
            ChecklistItem,
            BaseReferences<_$AppDatabase, $ChecklistItemsTable, ChecklistItem>,
          ),
          ChecklistItem,
          PrefetchHooks Function()
        > {
  $$ChecklistItemsTableTableManager(
    _$AppDatabase db,
    $ChecklistItemsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChecklistItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChecklistItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChecklistItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> taskId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<bool> isChecked = const Value.absent(),
                Value<double> sortOrder = const Value.absent(),
                Value<bool> isAllDay = const Value.absent(),
                Value<String?> startLocal = const Value.absent(),
                Value<String?> timeZone = const Value.absent(),
                Value<String?> completedAt = const Value.absent(),
                Value<String?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChecklistItemsCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                taskId: taskId,
                title: title,
                isChecked: isChecked,
                sortOrder: sortOrder,
                isAllDay: isAllDay,
                startLocal: startLocal,
                timeZone: timeZone,
                completedAt: completedAt,
                deletedAt: deletedAt,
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
                required String taskId,
                Value<String> title = const Value.absent(),
                Value<bool> isChecked = const Value.absent(),
                Value<double> sortOrder = const Value.absent(),
                Value<bool> isAllDay = const Value.absent(),
                Value<String?> startLocal = const Value.absent(),
                Value<String?> timeZone = const Value.absent(),
                Value<String?> completedAt = const Value.absent(),
                Value<String?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChecklistItemsCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                taskId: taskId,
                title: title,
                isChecked: isChecked,
                sortOrder: sortOrder,
                isAllDay: isAllDay,
                startLocal: startLocal,
                timeZone: timeZone,
                completedAt: completedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChecklistItemsTable, ChecklistItem>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ChecklistItemsTable,
                    ChecklistItem
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ChecklistItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChecklistItemsTable,
      ChecklistItem,
      $$ChecklistItemsTableFilterComposer,
      $$ChecklistItemsTableOrderingComposer,
      $$ChecklistItemsTableAnnotationComposer,
      $$ChecklistItemsTableCreateCompanionBuilder,
      $$ChecklistItemsTableUpdateCompanionBuilder,
      (
        ChecklistItem,
        BaseReferences<_$AppDatabase, $ChecklistItemsTable, ChecklistItem>,
      ),
      ChecklistItem,
      PrefetchHooks Function()
    >;
typedef $$AttachmentsTableCreateCompanionBuilder =
    AttachmentsCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      required String taskId,
      required String fileName,
      Value<String?> mimeType,
      Value<int?> size,
      Value<String?> description,
      Value<String?> storagePath,
      Value<String?> deletedAt,
      Value<int> rowid,
    });
typedef $$AttachmentsTableUpdateCompanionBuilder =
    AttachmentsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<String> taskId,
      Value<String> fileName,
      Value<String?> mimeType,
      Value<int?> size,
      Value<String?> description,
      Value<String?> storagePath,
      Value<String?> deletedAt,
      Value<int> rowid,
    });

class $$AttachmentsTableFilterComposer
    extends Composer<_$AppDatabase, $AttachmentsTable> {
  $$AttachmentsTableFilterComposer({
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

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get storagePath => $composableBuilder(
    column: $table.storagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AttachmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $AttachmentsTable> {
  $$AttachmentsTableOrderingComposer({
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

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get storagePath => $composableBuilder(
    column: $table.storagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AttachmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AttachmentsTable> {
  $$AttachmentsTableAnnotationComposer({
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

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get storagePath => $composableBuilder(
    column: $table.storagePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$AttachmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AttachmentsTable,
          Attachment,
          $$AttachmentsTableFilterComposer,
          $$AttachmentsTableOrderingComposer,
          $$AttachmentsTableAnnotationComposer,
          $$AttachmentsTableCreateCompanionBuilder,
          $$AttachmentsTableUpdateCompanionBuilder,
          (
            Attachment,
            BaseReferences<_$AppDatabase, $AttachmentsTable, Attachment>,
          ),
          Attachment,
          PrefetchHooks Function()
        > {
  $$AttachmentsTableTableManager(_$AppDatabase db, $AttachmentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AttachmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AttachmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AttachmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> taskId = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String?> mimeType = const Value.absent(),
                Value<int?> size = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> storagePath = const Value.absent(),
                Value<String?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttachmentsCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                taskId: taskId,
                fileName: fileName,
                mimeType: mimeType,
                size: size,
                description: description,
                storagePath: storagePath,
                deletedAt: deletedAt,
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
                required String taskId,
                required String fileName,
                Value<String?> mimeType = const Value.absent(),
                Value<int?> size = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> storagePath = const Value.absent(),
                Value<String?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttachmentsCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                taskId: taskId,
                fileName: fileName,
                mimeType: mimeType,
                size: size,
                description: description,
                storagePath: storagePath,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AttachmentsTable, Attachment>(table),
                  BaseReferences<_$AppDatabase, $AttachmentsTable, Attachment>(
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

typedef $$AttachmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AttachmentsTable,
      Attachment,
      $$AttachmentsTableFilterComposer,
      $$AttachmentsTableOrderingComposer,
      $$AttachmentsTableAnnotationComposer,
      $$AttachmentsTableCreateCompanionBuilder,
      $$AttachmentsTableUpdateCompanionBuilder,
      (
        Attachment,
        BaseReferences<_$AppDatabase, $AttachmentsTable, Attachment>,
      ),
      Attachment,
      PrefetchHooks Function()
    >;
typedef $$FocusRecordsTableCreateCompanionBuilder =
    FocusRecordsCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      Value<String?> taskId,
      required String type,
      required String startAt,
      required String endAt,
      Value<int> pausedMs,
      Value<int?> adjustMs,
      Value<String> note,
      Value<int?> pomoState,
      Value<int> state,
      Value<int?> durationMs,
      Value<String?> deletedAt,
      Value<int> rowid,
    });
typedef $$FocusRecordsTableUpdateCompanionBuilder =
    FocusRecordsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<String?> taskId,
      Value<String> type,
      Value<String> startAt,
      Value<String> endAt,
      Value<int> pausedMs,
      Value<int?> adjustMs,
      Value<String> note,
      Value<int?> pomoState,
      Value<int> state,
      Value<int?> durationMs,
      Value<String?> deletedAt,
      Value<int> rowid,
    });

class $$FocusRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $FocusRecordsTable> {
  $$FocusRecordsTableFilterComposer({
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

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startAt => $composableBuilder(
    column: $table.startAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endAt => $composableBuilder(
    column: $table.endAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pausedMs => $composableBuilder(
    column: $table.pausedMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get adjustMs => $composableBuilder(
    column: $table.adjustMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pomoState => $composableBuilder(
    column: $table.pomoState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FocusRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $FocusRecordsTable> {
  $$FocusRecordsTableOrderingComposer({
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

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startAt => $composableBuilder(
    column: $table.startAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endAt => $composableBuilder(
    column: $table.endAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pausedMs => $composableBuilder(
    column: $table.pausedMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get adjustMs => $composableBuilder(
    column: $table.adjustMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pomoState => $composableBuilder(
    column: $table.pomoState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FocusRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FocusRecordsTable> {
  $$FocusRecordsTableAnnotationComposer({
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

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get startAt =>
      $composableBuilder(column: $table.startAt, builder: (column) => column);

  GeneratedColumn<String> get endAt =>
      $composableBuilder(column: $table.endAt, builder: (column) => column);

  GeneratedColumn<int> get pausedMs =>
      $composableBuilder(column: $table.pausedMs, builder: (column) => column);

  GeneratedColumn<int> get adjustMs =>
      $composableBuilder(column: $table.adjustMs, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<int> get pomoState =>
      $composableBuilder(column: $table.pomoState, builder: (column) => column);

  GeneratedColumn<int> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$FocusRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FocusRecordsTable,
          FocusRecord,
          $$FocusRecordsTableFilterComposer,
          $$FocusRecordsTableOrderingComposer,
          $$FocusRecordsTableAnnotationComposer,
          $$FocusRecordsTableCreateCompanionBuilder,
          $$FocusRecordsTableUpdateCompanionBuilder,
          (
            FocusRecord,
            BaseReferences<_$AppDatabase, $FocusRecordsTable, FocusRecord>,
          ),
          FocusRecord,
          PrefetchHooks Function()
        > {
  $$FocusRecordsTableTableManager(_$AppDatabase db, $FocusRecordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FocusRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FocusRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FocusRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> startAt = const Value.absent(),
                Value<String> endAt = const Value.absent(),
                Value<int> pausedMs = const Value.absent(),
                Value<int?> adjustMs = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int?> pomoState = const Value.absent(),
                Value<int> state = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<String?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusRecordsCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                taskId: taskId,
                type: type,
                startAt: startAt,
                endAt: endAt,
                pausedMs: pausedMs,
                adjustMs: adjustMs,
                note: note,
                pomoState: pomoState,
                state: state,
                durationMs: durationMs,
                deletedAt: deletedAt,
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
                Value<String?> taskId = const Value.absent(),
                required String type,
                required String startAt,
                required String endAt,
                Value<int> pausedMs = const Value.absent(),
                Value<int?> adjustMs = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int?> pomoState = const Value.absent(),
                Value<int> state = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<String?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusRecordsCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                taskId: taskId,
                type: type,
                startAt: startAt,
                endAt: endAt,
                pausedMs: pausedMs,
                adjustMs: adjustMs,
                note: note,
                pomoState: pomoState,
                state: state,
                durationMs: durationMs,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FocusRecordsTable, FocusRecord>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $FocusRecordsTable,
                    FocusRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FocusRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FocusRecordsTable,
      FocusRecord,
      $$FocusRecordsTableFilterComposer,
      $$FocusRecordsTableOrderingComposer,
      $$FocusRecordsTableAnnotationComposer,
      $$FocusRecordsTableCreateCompanionBuilder,
      $$FocusRecordsTableUpdateCompanionBuilder,
      (
        FocusRecord,
        BaseReferences<_$AppDatabase, $FocusRecordsTable, FocusRecord>,
      ),
      FocusRecord,
      PrefetchHooks Function()
    >;
typedef $$FocusSegmentsTableCreateCompanionBuilder =
    FocusSegmentsCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      required String recordId,
      required String startAt,
      required String endAt,
      Value<String?> taskId,
      Value<int> rowid,
    });
typedef $$FocusSegmentsTableUpdateCompanionBuilder =
    FocusSegmentsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<String> recordId,
      Value<String> startAt,
      Value<String> endAt,
      Value<String?> taskId,
      Value<int> rowid,
    });

class $$FocusSegmentsTableFilterComposer
    extends Composer<_$AppDatabase, $FocusSegmentsTable> {
  $$FocusSegmentsTableFilterComposer({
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

  ColumnFilters<String> get recordId => $composableBuilder(
    column: $table.recordId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startAt => $composableBuilder(
    column: $table.startAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endAt => $composableBuilder(
    column: $table.endAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FocusSegmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $FocusSegmentsTable> {
  $$FocusSegmentsTableOrderingComposer({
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

  ColumnOrderings<String> get recordId => $composableBuilder(
    column: $table.recordId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startAt => $composableBuilder(
    column: $table.startAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endAt => $composableBuilder(
    column: $table.endAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FocusSegmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FocusSegmentsTable> {
  $$FocusSegmentsTableAnnotationComposer({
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

  GeneratedColumn<String> get recordId =>
      $composableBuilder(column: $table.recordId, builder: (column) => column);

  GeneratedColumn<String> get startAt =>
      $composableBuilder(column: $table.startAt, builder: (column) => column);

  GeneratedColumn<String> get endAt =>
      $composableBuilder(column: $table.endAt, builder: (column) => column);

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);
}

class $$FocusSegmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FocusSegmentsTable,
          FocusSegment,
          $$FocusSegmentsTableFilterComposer,
          $$FocusSegmentsTableOrderingComposer,
          $$FocusSegmentsTableAnnotationComposer,
          $$FocusSegmentsTableCreateCompanionBuilder,
          $$FocusSegmentsTableUpdateCompanionBuilder,
          (
            FocusSegment,
            BaseReferences<_$AppDatabase, $FocusSegmentsTable, FocusSegment>,
          ),
          FocusSegment,
          PrefetchHooks Function()
        > {
  $$FocusSegmentsTableTableManager(_$AppDatabase db, $FocusSegmentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FocusSegmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FocusSegmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FocusSegmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> recordId = const Value.absent(),
                Value<String> startAt = const Value.absent(),
                Value<String> endAt = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusSegmentsCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                recordId: recordId,
                startAt: startAt,
                endAt: endAt,
                taskId: taskId,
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
                required String recordId,
                required String startAt,
                required String endAt,
                Value<String?> taskId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusSegmentsCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                recordId: recordId,
                startAt: startAt,
                endAt: endAt,
                taskId: taskId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FocusSegmentsTable, FocusSegment>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $FocusSegmentsTable,
                    FocusSegment
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FocusSegmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FocusSegmentsTable,
      FocusSegment,
      $$FocusSegmentsTableFilterComposer,
      $$FocusSegmentsTableOrderingComposer,
      $$FocusSegmentsTableAnnotationComposer,
      $$FocusSegmentsTableCreateCompanionBuilder,
      $$FocusSegmentsTableUpdateCompanionBuilder,
      (
        FocusSegment,
        BaseReferences<_$AppDatabase, $FocusSegmentsTable, FocusSegment>,
      ),
      FocusSegment,
      PrefetchHooks Function()
    >;
typedef $$SortOrdersTableCreateCompanionBuilder =
    SortOrdersCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      required String viewKey,
      required String taskId,
      Value<double> sortOrder,
      Value<int> rowid,
    });
typedef $$SortOrdersTableUpdateCompanionBuilder =
    SortOrdersCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<String> viewKey,
      Value<String> taskId,
      Value<double> sortOrder,
      Value<int> rowid,
    });

class $$SortOrdersTableFilterComposer
    extends Composer<_$AppDatabase, $SortOrdersTable> {
  $$SortOrdersTableFilterComposer({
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

  ColumnFilters<String> get viewKey => $composableBuilder(
    column: $table.viewKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SortOrdersTableOrderingComposer
    extends Composer<_$AppDatabase, $SortOrdersTable> {
  $$SortOrdersTableOrderingComposer({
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

  ColumnOrderings<String> get viewKey => $composableBuilder(
    column: $table.viewKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SortOrdersTableAnnotationComposer
    extends Composer<_$AppDatabase, $SortOrdersTable> {
  $$SortOrdersTableAnnotationComposer({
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

  GeneratedColumn<String> get viewKey =>
      $composableBuilder(column: $table.viewKey, builder: (column) => column);

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<double> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$SortOrdersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SortOrdersTable,
          SortOrder,
          $$SortOrdersTableFilterComposer,
          $$SortOrdersTableOrderingComposer,
          $$SortOrdersTableAnnotationComposer,
          $$SortOrdersTableCreateCompanionBuilder,
          $$SortOrdersTableUpdateCompanionBuilder,
          (
            SortOrder,
            BaseReferences<_$AppDatabase, $SortOrdersTable, SortOrder>,
          ),
          SortOrder,
          PrefetchHooks Function()
        > {
  $$SortOrdersTableTableManager(_$AppDatabase db, $SortOrdersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SortOrdersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SortOrdersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SortOrdersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> viewKey = const Value.absent(),
                Value<String> taskId = const Value.absent(),
                Value<double> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SortOrdersCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                viewKey: viewKey,
                taskId: taskId,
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
                required String viewKey,
                required String taskId,
                Value<double> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SortOrdersCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                viewKey: viewKey,
                taskId: taskId,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SortOrdersTable, SortOrder>(table),
                  BaseReferences<_$AppDatabase, $SortOrdersTable, SortOrder>(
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

typedef $$SortOrdersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SortOrdersTable,
      SortOrder,
      $$SortOrdersTableFilterComposer,
      $$SortOrdersTableOrderingComposer,
      $$SortOrdersTableAnnotationComposer,
      $$SortOrdersTableCreateCompanionBuilder,
      $$SortOrdersTableUpdateCompanionBuilder,
      (SortOrder, BaseReferences<_$AppDatabase, $SortOrdersTable, SortOrder>),
      SortOrder,
      PrefetchHooks Function()
    >;
typedef $$PinsTableCreateCompanionBuilder =
    PinsCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      Value<int> position,
      required String type,
      required String refId,
      Value<int> rowid,
    });
typedef $$PinsTableUpdateCompanionBuilder =
    PinsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<int> position,
      Value<String> type,
      Value<String> refId,
      Value<int> rowid,
    });

class $$PinsTableFilterComposer extends Composer<_$AppDatabase, $PinsTable> {
  $$PinsTableFilterComposer({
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

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get refId => $composableBuilder(
    column: $table.refId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PinsTableOrderingComposer extends Composer<_$AppDatabase, $PinsTable> {
  $$PinsTableOrderingComposer({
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

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get refId => $composableBuilder(
    column: $table.refId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PinsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PinsTable> {
  $$PinsTableAnnotationComposer({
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

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get refId =>
      $composableBuilder(column: $table.refId, builder: (column) => column);
}

class $$PinsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PinsTable,
          Pin,
          $$PinsTableFilterComposer,
          $$PinsTableOrderingComposer,
          $$PinsTableAnnotationComposer,
          $$PinsTableCreateCompanionBuilder,
          $$PinsTableUpdateCompanionBuilder,
          (Pin, BaseReferences<_$AppDatabase, $PinsTable, Pin>),
          Pin,
          PrefetchHooks Function()
        > {
  $$PinsTableTableManager(_$AppDatabase db, $PinsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PinsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PinsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PinsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> refId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PinsCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                position: position,
                type: type,
                refId: refId,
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
                Value<int> position = const Value.absent(),
                required String type,
                required String refId,
                Value<int> rowid = const Value.absent(),
              }) => PinsCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                position: position,
                type: type,
                refId: refId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PinsTable, Pin>(table),
                  BaseReferences<_$AppDatabase, $PinsTable, Pin>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PinsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PinsTable,
      Pin,
      $$PinsTableFilterComposer,
      $$PinsTableOrderingComposer,
      $$PinsTableAnnotationComposer,
      $$PinsTableCreateCompanionBuilder,
      $$PinsTableUpdateCompanionBuilder,
      (Pin, BaseReferences<_$AppDatabase, $PinsTable, Pin>),
      Pin,
      PrefetchHooks Function()
    >;
typedef $$TagsTableCreateCompanionBuilder =
    TagsCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      required String name,
      Value<String?> color,
      Value<double> sortOrder,
      Value<int> rowid,
    });
typedef $$TagsTableUpdateCompanionBuilder =
    TagsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<String> name,
      Value<String?> color,
      Value<double> sortOrder,
      Value<int> rowid,
    });

class $$TagsTableFilterComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableFilterComposer({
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

  ColumnFilters<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TagsTableOrderingComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableOrderingComposer({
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

  ColumnOrderings<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableAnnotationComposer({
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

  GeneratedColumn<double> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$TagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TagsTable,
          Tag,
          $$TagsTableFilterComposer,
          $$TagsTableOrderingComposer,
          $$TagsTableAnnotationComposer,
          $$TagsTableCreateCompanionBuilder,
          $$TagsTableUpdateCompanionBuilder,
          (Tag, BaseReferences<_$AppDatabase, $TagsTable, Tag>),
          Tag,
          PrefetchHooks Function()
        > {
  $$TagsTableTableManager(_$AppDatabase db, $TagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TagsTableAnnotationComposer($db: db, $table: table),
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
                Value<double> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TagsCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                name: name,
                color: color,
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
                Value<double> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TagsCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                name: name,
                color: color,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TagsTable, Tag>(table),
                  BaseReferences<_$AppDatabase, $TagsTable, Tag>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TagsTable,
      Tag,
      $$TagsTableFilterComposer,
      $$TagsTableOrderingComposer,
      $$TagsTableAnnotationComposer,
      $$TagsTableCreateCompanionBuilder,
      $$TagsTableUpdateCompanionBuilder,
      (Tag, BaseReferences<_$AppDatabase, $TagsTable, Tag>),
      Tag,
      PrefetchHooks Function()
    >;
typedef $$ListGroupsTableCreateCompanionBuilder =
    ListGroupsCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      required String name,
      Value<double> sortOrder,
      Value<int> rowid,
    });
typedef $$ListGroupsTableUpdateCompanionBuilder =
    ListGroupsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<String> name,
      Value<double> sortOrder,
      Value<int> rowid,
    });

class $$ListGroupsTableFilterComposer
    extends Composer<_$AppDatabase, $ListGroupsTable> {
  $$ListGroupsTableFilterComposer({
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

  ColumnFilters<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ListGroupsTableOrderingComposer
    extends Composer<_$AppDatabase, $ListGroupsTable> {
  $$ListGroupsTableOrderingComposer({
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

  ColumnOrderings<double> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ListGroupsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ListGroupsTable> {
  $$ListGroupsTableAnnotationComposer({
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

  GeneratedColumn<double> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$ListGroupsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ListGroupsTable,
          ListGroup,
          $$ListGroupsTableFilterComposer,
          $$ListGroupsTableOrderingComposer,
          $$ListGroupsTableAnnotationComposer,
          $$ListGroupsTableCreateCompanionBuilder,
          $$ListGroupsTableUpdateCompanionBuilder,
          (
            ListGroup,
            BaseReferences<_$AppDatabase, $ListGroupsTable, ListGroup>,
          ),
          ListGroup,
          PrefetchHooks Function()
        > {
  $$ListGroupsTableTableManager(_$AppDatabase db, $ListGroupsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ListGroupsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ListGroupsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ListGroupsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<double> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ListGroupsCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                name: name,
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
                Value<double> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ListGroupsCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                name: name,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ListGroupsTable, ListGroup>(table),
                  BaseReferences<_$AppDatabase, $ListGroupsTable, ListGroup>(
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

typedef $$ListGroupsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ListGroupsTable,
      ListGroup,
      $$ListGroupsTableFilterComposer,
      $$ListGroupsTableOrderingComposer,
      $$ListGroupsTableAnnotationComposer,
      $$ListGroupsTableCreateCompanionBuilder,
      $$ListGroupsTableUpdateCompanionBuilder,
      (ListGroup, BaseReferences<_$AppDatabase, $ListGroupsTable, ListGroup>),
      ListGroup,
      PrefetchHooks Function()
    >;
typedef $$UserSettingsTableCreateCompanionBuilder =
    UserSettingsCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      Value<String> data,
      Value<int> rowid,
    });
typedef $$UserSettingsTableUpdateCompanionBuilder =
    UserSettingsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<String> data,
      Value<int> rowid,
    });

class $$UserSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableFilterComposer({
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

  ColumnFilters<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UserSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableOrderingComposer({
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

  ColumnOrderings<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UserSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableAnnotationComposer({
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

  GeneratedColumn<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);
}

class $$UserSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UserSettingsTable,
          UserSetting,
          $$UserSettingsTableFilterComposer,
          $$UserSettingsTableOrderingComposer,
          $$UserSettingsTableAnnotationComposer,
          $$UserSettingsTableCreateCompanionBuilder,
          $$UserSettingsTableUpdateCompanionBuilder,
          (
            UserSetting,
            BaseReferences<_$AppDatabase, $UserSettingsTable, UserSetting>,
          ),
          UserSetting,
          PrefetchHooks Function()
        > {
  $$UserSettingsTableTableManager(_$AppDatabase db, $UserSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UserSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UserSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UserSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> data = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserSettingsCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                data: data,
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
                Value<String> data = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserSettingsCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                data: data,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UserSettingsTable, UserSetting>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $UserSettingsTable,
                    UserSetting
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UserSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UserSettingsTable,
      UserSetting,
      $$UserSettingsTableFilterComposer,
      $$UserSettingsTableOrderingComposer,
      $$UserSettingsTableAnnotationComposer,
      $$UserSettingsTableCreateCompanionBuilder,
      $$UserSettingsTableUpdateCompanionBuilder,
      (
        UserSetting,
        BaseReferences<_$AppDatabase, $UserSettingsTable, UserSetting>,
      ),
      UserSetting,
      PrefetchHooks Function()
    >;
typedef $$EntitlementsTableCreateCompanionBuilder =
    EntitlementsCompanion Function({
      required String id,
      required String userId,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      Value<String> plan,
      Value<String?> proExpiresAt,
      Value<String?> monthGridTrialEndsAt,
      Value<int> rowid,
    });
typedef $$EntitlementsTableUpdateCompanionBuilder =
    EntitlementsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<String> plan,
      Value<String?> proExpiresAt,
      Value<String?> monthGridTrialEndsAt,
      Value<int> rowid,
    });

class $$EntitlementsTableFilterComposer
    extends Composer<_$AppDatabase, $EntitlementsTable> {
  $$EntitlementsTableFilterComposer({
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

  ColumnFilters<String> get plan => $composableBuilder(
    column: $table.plan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get proExpiresAt => $composableBuilder(
    column: $table.proExpiresAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get monthGridTrialEndsAt => $composableBuilder(
    column: $table.monthGridTrialEndsAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EntitlementsTableOrderingComposer
    extends Composer<_$AppDatabase, $EntitlementsTable> {
  $$EntitlementsTableOrderingComposer({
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

  ColumnOrderings<String> get plan => $composableBuilder(
    column: $table.plan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get proExpiresAt => $composableBuilder(
    column: $table.proExpiresAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get monthGridTrialEndsAt => $composableBuilder(
    column: $table.monthGridTrialEndsAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EntitlementsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EntitlementsTable> {
  $$EntitlementsTableAnnotationComposer({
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

  GeneratedColumn<String> get plan =>
      $composableBuilder(column: $table.plan, builder: (column) => column);

  GeneratedColumn<String> get proExpiresAt => $composableBuilder(
    column: $table.proExpiresAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get monthGridTrialEndsAt => $composableBuilder(
    column: $table.monthGridTrialEndsAt,
    builder: (column) => column,
  );
}

class $$EntitlementsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EntitlementsTable,
          Entitlement,
          $$EntitlementsTableFilterComposer,
          $$EntitlementsTableOrderingComposer,
          $$EntitlementsTableAnnotationComposer,
          $$EntitlementsTableCreateCompanionBuilder,
          $$EntitlementsTableUpdateCompanionBuilder,
          (
            Entitlement,
            BaseReferences<_$AppDatabase, $EntitlementsTable, Entitlement>,
          ),
          Entitlement,
          PrefetchHooks Function()
        > {
  $$EntitlementsTableTableManager(_$AppDatabase db, $EntitlementsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EntitlementsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EntitlementsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EntitlementsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> plan = const Value.absent(),
                Value<String?> proExpiresAt = const Value.absent(),
                Value<String?> monthGridTrialEndsAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EntitlementsCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                plan: plan,
                proExpiresAt: proExpiresAt,
                monthGridTrialEndsAt: monthGridTrialEndsAt,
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
                Value<String> plan = const Value.absent(),
                Value<String?> proExpiresAt = const Value.absent(),
                Value<String?> monthGridTrialEndsAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EntitlementsCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                plan: plan,
                proExpiresAt: proExpiresAt,
                monthGridTrialEndsAt: monthGridTrialEndsAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EntitlementsTable, Entitlement>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $EntitlementsTable,
                    Entitlement
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EntitlementsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EntitlementsTable,
      Entitlement,
      $$EntitlementsTableFilterComposer,
      $$EntitlementsTableOrderingComposer,
      $$EntitlementsTableAnnotationComposer,
      $$EntitlementsTableCreateCompanionBuilder,
      $$EntitlementsTableUpdateCompanionBuilder,
      (
        Entitlement,
        BaseReferences<_$AppDatabase, $EntitlementsTable, Entitlement>,
      ),
      Entitlement,
      PrefetchHooks Function()
    >;
typedef $$PlanLimitsTableCreateCompanionBuilder =
    PlanLimitsCompanion Function({
      required String plan,
      required String createdAt,
      required String updatedAt,
      required String changedAt,
      Value<int> version,
      required int maxLists,
      required int maxTasksPerList,
      required int maxChecklistItems,
      required int maxUploadsPerDay,
      required int maxReminders,
      required int maxAttachments,
      required int maxSubtaskDepth,
      Value<int?> maxAttachmentBytes,
      Value<String?> allowedAttachmentMime,
      Value<int> rowid,
    });
typedef $$PlanLimitsTableUpdateCompanionBuilder =
    PlanLimitsCompanion Function({
      Value<String> plan,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<String> changedAt,
      Value<int> version,
      Value<int> maxLists,
      Value<int> maxTasksPerList,
      Value<int> maxChecklistItems,
      Value<int> maxUploadsPerDay,
      Value<int> maxReminders,
      Value<int> maxAttachments,
      Value<int> maxSubtaskDepth,
      Value<int?> maxAttachmentBytes,
      Value<String?> allowedAttachmentMime,
      Value<int> rowid,
    });

class $$PlanLimitsTableFilterComposer
    extends Composer<_$AppDatabase, $PlanLimitsTable> {
  $$PlanLimitsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get plan => $composableBuilder(
    column: $table.plan,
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

  ColumnFilters<int> get maxLists => $composableBuilder(
    column: $table.maxLists,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxTasksPerList => $composableBuilder(
    column: $table.maxTasksPerList,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxChecklistItems => $composableBuilder(
    column: $table.maxChecklistItems,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxUploadsPerDay => $composableBuilder(
    column: $table.maxUploadsPerDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxReminders => $composableBuilder(
    column: $table.maxReminders,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxAttachments => $composableBuilder(
    column: $table.maxAttachments,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxSubtaskDepth => $composableBuilder(
    column: $table.maxSubtaskDepth,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxAttachmentBytes => $composableBuilder(
    column: $table.maxAttachmentBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get allowedAttachmentMime => $composableBuilder(
    column: $table.allowedAttachmentMime,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlanLimitsTableOrderingComposer
    extends Composer<_$AppDatabase, $PlanLimitsTable> {
  $$PlanLimitsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get plan => $composableBuilder(
    column: $table.plan,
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

  ColumnOrderings<int> get maxLists => $composableBuilder(
    column: $table.maxLists,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxTasksPerList => $composableBuilder(
    column: $table.maxTasksPerList,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxChecklistItems => $composableBuilder(
    column: $table.maxChecklistItems,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxUploadsPerDay => $composableBuilder(
    column: $table.maxUploadsPerDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxReminders => $composableBuilder(
    column: $table.maxReminders,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxAttachments => $composableBuilder(
    column: $table.maxAttachments,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxSubtaskDepth => $composableBuilder(
    column: $table.maxSubtaskDepth,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxAttachmentBytes => $composableBuilder(
    column: $table.maxAttachmentBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get allowedAttachmentMime => $composableBuilder(
    column: $table.allowedAttachmentMime,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlanLimitsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlanLimitsTable> {
  $$PlanLimitsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get plan =>
      $composableBuilder(column: $table.plan, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get changedAt =>
      $composableBuilder(column: $table.changedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get maxLists =>
      $composableBuilder(column: $table.maxLists, builder: (column) => column);

  GeneratedColumn<int> get maxTasksPerList => $composableBuilder(
    column: $table.maxTasksPerList,
    builder: (column) => column,
  );

  GeneratedColumn<int> get maxChecklistItems => $composableBuilder(
    column: $table.maxChecklistItems,
    builder: (column) => column,
  );

  GeneratedColumn<int> get maxUploadsPerDay => $composableBuilder(
    column: $table.maxUploadsPerDay,
    builder: (column) => column,
  );

  GeneratedColumn<int> get maxReminders => $composableBuilder(
    column: $table.maxReminders,
    builder: (column) => column,
  );

  GeneratedColumn<int> get maxAttachments => $composableBuilder(
    column: $table.maxAttachments,
    builder: (column) => column,
  );

  GeneratedColumn<int> get maxSubtaskDepth => $composableBuilder(
    column: $table.maxSubtaskDepth,
    builder: (column) => column,
  );

  GeneratedColumn<int> get maxAttachmentBytes => $composableBuilder(
    column: $table.maxAttachmentBytes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get allowedAttachmentMime => $composableBuilder(
    column: $table.allowedAttachmentMime,
    builder: (column) => column,
  );
}

class $$PlanLimitsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlanLimitsTable,
          PlanLimit,
          $$PlanLimitsTableFilterComposer,
          $$PlanLimitsTableOrderingComposer,
          $$PlanLimitsTableAnnotationComposer,
          $$PlanLimitsTableCreateCompanionBuilder,
          $$PlanLimitsTableUpdateCompanionBuilder,
          (
            PlanLimit,
            BaseReferences<_$AppDatabase, $PlanLimitsTable, PlanLimit>,
          ),
          PlanLimit,
          PrefetchHooks Function()
        > {
  $$PlanLimitsTableTableManager(_$AppDatabase db, $PlanLimitsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlanLimitsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlanLimitsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlanLimitsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> plan = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> changedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int> maxLists = const Value.absent(),
                Value<int> maxTasksPerList = const Value.absent(),
                Value<int> maxChecklistItems = const Value.absent(),
                Value<int> maxUploadsPerDay = const Value.absent(),
                Value<int> maxReminders = const Value.absent(),
                Value<int> maxAttachments = const Value.absent(),
                Value<int> maxSubtaskDepth = const Value.absent(),
                Value<int?> maxAttachmentBytes = const Value.absent(),
                Value<String?> allowedAttachmentMime = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlanLimitsCompanion(
                plan: plan,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                maxLists: maxLists,
                maxTasksPerList: maxTasksPerList,
                maxChecklistItems: maxChecklistItems,
                maxUploadsPerDay: maxUploadsPerDay,
                maxReminders: maxReminders,
                maxAttachments: maxAttachments,
                maxSubtaskDepth: maxSubtaskDepth,
                maxAttachmentBytes: maxAttachmentBytes,
                allowedAttachmentMime: allowedAttachmentMime,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String plan,
                required String createdAt,
                required String updatedAt,
                required String changedAt,
                Value<int> version = const Value.absent(),
                required int maxLists,
                required int maxTasksPerList,
                required int maxChecklistItems,
                required int maxUploadsPerDay,
                required int maxReminders,
                required int maxAttachments,
                required int maxSubtaskDepth,
                Value<int?> maxAttachmentBytes = const Value.absent(),
                Value<String?> allowedAttachmentMime = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlanLimitsCompanion.insert(
                plan: plan,
                createdAt: createdAt,
                updatedAt: updatedAt,
                changedAt: changedAt,
                version: version,
                maxLists: maxLists,
                maxTasksPerList: maxTasksPerList,
                maxChecklistItems: maxChecklistItems,
                maxUploadsPerDay: maxUploadsPerDay,
                maxReminders: maxReminders,
                maxAttachments: maxAttachments,
                maxSubtaskDepth: maxSubtaskDepth,
                maxAttachmentBytes: maxAttachmentBytes,
                allowedAttachmentMime: allowedAttachmentMime,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlanLimitsTable, PlanLimit>(table),
                  BaseReferences<_$AppDatabase, $PlanLimitsTable, PlanLimit>(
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

typedef $$PlanLimitsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlanLimitsTable,
      PlanLimit,
      $$PlanLimitsTableFilterComposer,
      $$PlanLimitsTableOrderingComposer,
      $$PlanLimitsTableAnnotationComposer,
      $$PlanLimitsTableCreateCompanionBuilder,
      $$PlanLimitsTableUpdateCompanionBuilder,
      (PlanLimit, BaseReferences<_$AppDatabase, $PlanLimitsTable, PlanLimit>),
      PlanLimit,
      PrefetchHooks Function()
    >;
typedef $$DeviceValuesTableCreateCompanionBuilder =
    DeviceValuesCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$DeviceValuesTableUpdateCompanionBuilder =
    DeviceValuesCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$DeviceValuesTableFilterComposer
    extends Composer<_$AppDatabase, $DeviceValuesTable> {
  $$DeviceValuesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DeviceValuesTableOrderingComposer
    extends Composer<_$AppDatabase, $DeviceValuesTable> {
  $$DeviceValuesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DeviceValuesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DeviceValuesTable> {
  $$DeviceValuesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$DeviceValuesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DeviceValuesTable,
          DeviceValue,
          $$DeviceValuesTableFilterComposer,
          $$DeviceValuesTableOrderingComposer,
          $$DeviceValuesTableAnnotationComposer,
          $$DeviceValuesTableCreateCompanionBuilder,
          $$DeviceValuesTableUpdateCompanionBuilder,
          (
            DeviceValue,
            BaseReferences<_$AppDatabase, $DeviceValuesTable, DeviceValue>,
          ),
          DeviceValue,
          PrefetchHooks Function()
        > {
  $$DeviceValuesTableTableManager(_$AppDatabase db, $DeviceValuesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DeviceValuesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DeviceValuesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DeviceValuesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DeviceValuesCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => DeviceValuesCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DeviceValuesTable, DeviceValue>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DeviceValuesTable,
                    DeviceValue
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DeviceValuesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DeviceValuesTable,
      DeviceValue,
      $$DeviceValuesTableFilterComposer,
      $$DeviceValuesTableOrderingComposer,
      $$DeviceValuesTableAnnotationComposer,
      $$DeviceValuesTableCreateCompanionBuilder,
      $$DeviceValuesTableUpdateCompanionBuilder,
      (
        DeviceValue,
        BaseReferences<_$AppDatabase, $DeviceValuesTable, DeviceValue>,
      ),
      DeviceValue,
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
  $$ChecklistItemsTableTableManager get checklistItems =>
      $$ChecklistItemsTableTableManager(_db, _db.checklistItems);
  $$AttachmentsTableTableManager get attachments =>
      $$AttachmentsTableTableManager(_db, _db.attachments);
  $$FocusRecordsTableTableManager get focusRecords =>
      $$FocusRecordsTableTableManager(_db, _db.focusRecords);
  $$FocusSegmentsTableTableManager get focusSegments =>
      $$FocusSegmentsTableTableManager(_db, _db.focusSegments);
  $$SortOrdersTableTableManager get sortOrders =>
      $$SortOrdersTableTableManager(_db, _db.sortOrders);
  $$PinsTableTableManager get pins => $$PinsTableTableManager(_db, _db.pins);
  $$TagsTableTableManager get tags => $$TagsTableTableManager(_db, _db.tags);
  $$ListGroupsTableTableManager get listGroups =>
      $$ListGroupsTableTableManager(_db, _db.listGroups);
  $$UserSettingsTableTableManager get userSettings =>
      $$UserSettingsTableTableManager(_db, _db.userSettings);
  $$EntitlementsTableTableManager get entitlements =>
      $$EntitlementsTableTableManager(_db, _db.entitlements);
  $$PlanLimitsTableTableManager get planLimits =>
      $$PlanLimitsTableTableManager(_db, _db.planLimits);
  $$DeviceValuesTableTableManager get deviceValues =>
      $$DeviceValuesTableTableManager(_db, _db.deviceValues);
}
