// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $RecordingsTable extends Recordings
    with TableInfo<$RecordingsTable, Recording> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _clientIdMeta = const VerificationMeta(
    'clientId',
  );
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
    'client_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _areaIdMeta = const VerificationMeta('areaId');
  @override
  late final GeneratedColumn<String> areaId = GeneratedColumn<String>(
    'area_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMsMeta = const VerificationMeta(
    'startedAtMs',
  );
  @override
  late final GeneratedColumn<int> startedAtMs = GeneratedColumn<int>(
    'started_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMsMeta = const VerificationMeta(
    'endedAtMs',
  );
  @override
  late final GeneratedColumn<int> endedAtMs = GeneratedColumn<int>(
    'ended_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    clientId,
    areaId,
    startedAtMs,
    endedAtMs,
    source,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recordings';
  @override
  VerificationContext validateIntegrity(
    Insertable<Recording> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('client_id')) {
      context.handle(
        _clientIdMeta,
        clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('area_id')) {
      context.handle(
        _areaIdMeta,
        areaId.isAcceptableOrUnknown(data['area_id']!, _areaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_areaIdMeta);
    }
    if (data.containsKey('started_at_ms')) {
      context.handle(
        _startedAtMsMeta,
        startedAtMs.isAcceptableOrUnknown(
          data['started_at_ms']!,
          _startedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startedAtMsMeta);
    }
    if (data.containsKey('ended_at_ms')) {
      context.handle(
        _endedAtMsMeta,
        endedAtMs.isAcceptableOrUnknown(data['ended_at_ms']!, _endedAtMsMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Recording map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Recording(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      clientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_id'],
      )!,
      areaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}area_id'],
      )!,
      startedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}started_at_ms'],
      )!,
      endedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ended_at_ms'],
      ),
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
    );
  }

  @override
  $RecordingsTable createAlias(String alias) {
    return $RecordingsTable(attachedDatabase, alias);
  }
}

class Recording extends DataClass implements Insertable<Recording> {
  final int id;

  /// Random id, used later to deduplicate uploads (outbox).
  final String clientId;
  final String areaId;
  final int startedAtMs;
  final int? endedAtMs;

  /// gps or replay.
  final String source;
  const Recording({
    required this.id,
    required this.clientId,
    required this.areaId,
    required this.startedAtMs,
    this.endedAtMs,
    required this.source,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['client_id'] = Variable<String>(clientId);
    map['area_id'] = Variable<String>(areaId);
    map['started_at_ms'] = Variable<int>(startedAtMs);
    if (!nullToAbsent || endedAtMs != null) {
      map['ended_at_ms'] = Variable<int>(endedAtMs);
    }
    map['source'] = Variable<String>(source);
    return map;
  }

  RecordingsCompanion toCompanion(bool nullToAbsent) {
    return RecordingsCompanion(
      id: Value(id),
      clientId: Value(clientId),
      areaId: Value(areaId),
      startedAtMs: Value(startedAtMs),
      endedAtMs: endedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAtMs),
      source: Value(source),
    );
  }

  factory Recording.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Recording(
      id: serializer.fromJson<int>(json['id']),
      clientId: serializer.fromJson<String>(json['clientId']),
      areaId: serializer.fromJson<String>(json['areaId']),
      startedAtMs: serializer.fromJson<int>(json['startedAtMs']),
      endedAtMs: serializer.fromJson<int?>(json['endedAtMs']),
      source: serializer.fromJson<String>(json['source']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'clientId': serializer.toJson<String>(clientId),
      'areaId': serializer.toJson<String>(areaId),
      'startedAtMs': serializer.toJson<int>(startedAtMs),
      'endedAtMs': serializer.toJson<int?>(endedAtMs),
      'source': serializer.toJson<String>(source),
    };
  }

  Recording copyWith({
    int? id,
    String? clientId,
    String? areaId,
    int? startedAtMs,
    Value<int?> endedAtMs = const Value.absent(),
    String? source,
  }) => Recording(
    id: id ?? this.id,
    clientId: clientId ?? this.clientId,
    areaId: areaId ?? this.areaId,
    startedAtMs: startedAtMs ?? this.startedAtMs,
    endedAtMs: endedAtMs.present ? endedAtMs.value : this.endedAtMs,
    source: source ?? this.source,
  );
  Recording copyWithCompanion(RecordingsCompanion data) {
    return Recording(
      id: data.id.present ? data.id.value : this.id,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      areaId: data.areaId.present ? data.areaId.value : this.areaId,
      startedAtMs: data.startedAtMs.present
          ? data.startedAtMs.value
          : this.startedAtMs,
      endedAtMs: data.endedAtMs.present ? data.endedAtMs.value : this.endedAtMs,
      source: data.source.present ? data.source.value : this.source,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Recording(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('areaId: $areaId, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('endedAtMs: $endedAtMs, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, clientId, areaId, startedAtMs, endedAtMs, source);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Recording &&
          other.id == this.id &&
          other.clientId == this.clientId &&
          other.areaId == this.areaId &&
          other.startedAtMs == this.startedAtMs &&
          other.endedAtMs == this.endedAtMs &&
          other.source == this.source);
}

class RecordingsCompanion extends UpdateCompanion<Recording> {
  final Value<int> id;
  final Value<String> clientId;
  final Value<String> areaId;
  final Value<int> startedAtMs;
  final Value<int?> endedAtMs;
  final Value<String> source;
  const RecordingsCompanion({
    this.id = const Value.absent(),
    this.clientId = const Value.absent(),
    this.areaId = const Value.absent(),
    this.startedAtMs = const Value.absent(),
    this.endedAtMs = const Value.absent(),
    this.source = const Value.absent(),
  });
  RecordingsCompanion.insert({
    this.id = const Value.absent(),
    required String clientId,
    required String areaId,
    required int startedAtMs,
    this.endedAtMs = const Value.absent(),
    required String source,
  }) : clientId = Value(clientId),
       areaId = Value(areaId),
       startedAtMs = Value(startedAtMs),
       source = Value(source);
  static Insertable<Recording> custom({
    Expression<int>? id,
    Expression<String>? clientId,
    Expression<String>? areaId,
    Expression<int>? startedAtMs,
    Expression<int>? endedAtMs,
    Expression<String>? source,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clientId != null) 'client_id': clientId,
      if (areaId != null) 'area_id': areaId,
      if (startedAtMs != null) 'started_at_ms': startedAtMs,
      if (endedAtMs != null) 'ended_at_ms': endedAtMs,
      if (source != null) 'source': source,
    });
  }

  RecordingsCompanion copyWith({
    Value<int>? id,
    Value<String>? clientId,
    Value<String>? areaId,
    Value<int>? startedAtMs,
    Value<int?>? endedAtMs,
    Value<String>? source,
  }) {
    return RecordingsCompanion(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      areaId: areaId ?? this.areaId,
      startedAtMs: startedAtMs ?? this.startedAtMs,
      endedAtMs: endedAtMs ?? this.endedAtMs,
      source: source ?? this.source,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (areaId.present) {
      map['area_id'] = Variable<String>(areaId.value);
    }
    if (startedAtMs.present) {
      map['started_at_ms'] = Variable<int>(startedAtMs.value);
    }
    if (endedAtMs.present) {
      map['ended_at_ms'] = Variable<int>(endedAtMs.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordingsCompanion(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('areaId: $areaId, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('endedAtMs: $endedAtMs, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }
}

class $TrackPointsTable extends TrackPoints
    with TableInfo<$TrackPointsTable, TrackPointRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackPointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _recordingIdMeta = const VerificationMeta(
    'recordingId',
  );
  @override
  late final GeneratedColumn<int> recordingId = GeneratedColumn<int>(
    'recording_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES recordings (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _timeMsMeta = const VerificationMeta('timeMs');
  @override
  late final GeneratedColumn<int> timeMs = GeneratedColumn<int>(
    'time_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lonMeta = const VerificationMeta('lon');
  @override
  late final GeneratedColumn<double> lon = GeneratedColumn<double>(
    'lon',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _gpsAltMeta = const VerificationMeta('gpsAlt');
  @override
  late final GeneratedColumn<double> gpsAlt = GeneratedColumn<double>(
    'gps_alt',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _baroAltMeta = const VerificationMeta(
    'baroAlt',
  );
  @override
  late final GeneratedColumn<double> baroAlt = GeneratedColumn<double>(
    'baro_alt',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _speedMeta = const VerificationMeta('speed');
  @override
  late final GeneratedColumn<double> speed = GeneratedColumn<double>(
    'speed',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _accuracyMeta = const VerificationMeta(
    'accuracy',
  );
  @override
  late final GeneratedColumn<double> accuracy = GeneratedColumn<double>(
    'accuracy',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileMeta = const VerificationMeta(
    'profile',
  );
  @override
  late final GeneratedColumn<String> profile = GeneratedColumn<String>(
    'profile',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    recordingId,
    timeMs,
    lat,
    lon,
    gpsAlt,
    baroAlt,
    speed,
    accuracy,
    profile,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'track_points';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackPointRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('recording_id')) {
      context.handle(
        _recordingIdMeta,
        recordingId.isAcceptableOrUnknown(
          data['recording_id']!,
          _recordingIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordingIdMeta);
    }
    if (data.containsKey('time_ms')) {
      context.handle(
        _timeMsMeta,
        timeMs.isAcceptableOrUnknown(data['time_ms']!, _timeMsMeta),
      );
    } else if (isInserting) {
      context.missing(_timeMsMeta);
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    } else if (isInserting) {
      context.missing(_latMeta);
    }
    if (data.containsKey('lon')) {
      context.handle(
        _lonMeta,
        lon.isAcceptableOrUnknown(data['lon']!, _lonMeta),
      );
    } else if (isInserting) {
      context.missing(_lonMeta);
    }
    if (data.containsKey('gps_alt')) {
      context.handle(
        _gpsAltMeta,
        gpsAlt.isAcceptableOrUnknown(data['gps_alt']!, _gpsAltMeta),
      );
    }
    if (data.containsKey('baro_alt')) {
      context.handle(
        _baroAltMeta,
        baroAlt.isAcceptableOrUnknown(data['baro_alt']!, _baroAltMeta),
      );
    }
    if (data.containsKey('speed')) {
      context.handle(
        _speedMeta,
        speed.isAcceptableOrUnknown(data['speed']!, _speedMeta),
      );
    }
    if (data.containsKey('accuracy')) {
      context.handle(
        _accuracyMeta,
        accuracy.isAcceptableOrUnknown(data['accuracy']!, _accuracyMeta),
      );
    }
    if (data.containsKey('profile')) {
      context.handle(
        _profileMeta,
        profile.isAcceptableOrUnknown(data['profile']!, _profileMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TrackPointRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackPointRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      recordingId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}recording_id'],
      )!,
      timeMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time_ms'],
      )!,
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      )!,
      lon: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lon'],
      )!,
      gpsAlt: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}gps_alt'],
      ),
      baroAlt: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}baro_alt'],
      ),
      speed: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}speed'],
      ),
      accuracy: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy'],
      ),
      profile: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile'],
      ),
    );
  }

  @override
  $TrackPointsTable createAlias(String alias) {
    return $TrackPointsTable(attachedDatabase, alias);
  }
}

class TrackPointRow extends DataClass implements Insertable<TrackPointRow> {
  final int id;
  final int recordingId;
  final int timeMs;
  final double lat;
  final double lon;
  final double? gpsAlt;
  final double? baroAlt;
  final double? speed;
  final double? accuracy;

  /// GPS profile at the time of the fix (run, lift, slow), for battery analysis.
  final String? profile;
  const TrackPointRow({
    required this.id,
    required this.recordingId,
    required this.timeMs,
    required this.lat,
    required this.lon,
    this.gpsAlt,
    this.baroAlt,
    this.speed,
    this.accuracy,
    this.profile,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['recording_id'] = Variable<int>(recordingId);
    map['time_ms'] = Variable<int>(timeMs);
    map['lat'] = Variable<double>(lat);
    map['lon'] = Variable<double>(lon);
    if (!nullToAbsent || gpsAlt != null) {
      map['gps_alt'] = Variable<double>(gpsAlt);
    }
    if (!nullToAbsent || baroAlt != null) {
      map['baro_alt'] = Variable<double>(baroAlt);
    }
    if (!nullToAbsent || speed != null) {
      map['speed'] = Variable<double>(speed);
    }
    if (!nullToAbsent || accuracy != null) {
      map['accuracy'] = Variable<double>(accuracy);
    }
    if (!nullToAbsent || profile != null) {
      map['profile'] = Variable<String>(profile);
    }
    return map;
  }

  TrackPointsCompanion toCompanion(bool nullToAbsent) {
    return TrackPointsCompanion(
      id: Value(id),
      recordingId: Value(recordingId),
      timeMs: Value(timeMs),
      lat: Value(lat),
      lon: Value(lon),
      gpsAlt: gpsAlt == null && nullToAbsent
          ? const Value.absent()
          : Value(gpsAlt),
      baroAlt: baroAlt == null && nullToAbsent
          ? const Value.absent()
          : Value(baroAlt),
      speed: speed == null && nullToAbsent
          ? const Value.absent()
          : Value(speed),
      accuracy: accuracy == null && nullToAbsent
          ? const Value.absent()
          : Value(accuracy),
      profile: profile == null && nullToAbsent
          ? const Value.absent()
          : Value(profile),
    );
  }

  factory TrackPointRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackPointRow(
      id: serializer.fromJson<int>(json['id']),
      recordingId: serializer.fromJson<int>(json['recordingId']),
      timeMs: serializer.fromJson<int>(json['timeMs']),
      lat: serializer.fromJson<double>(json['lat']),
      lon: serializer.fromJson<double>(json['lon']),
      gpsAlt: serializer.fromJson<double?>(json['gpsAlt']),
      baroAlt: serializer.fromJson<double?>(json['baroAlt']),
      speed: serializer.fromJson<double?>(json['speed']),
      accuracy: serializer.fromJson<double?>(json['accuracy']),
      profile: serializer.fromJson<String?>(json['profile']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'recordingId': serializer.toJson<int>(recordingId),
      'timeMs': serializer.toJson<int>(timeMs),
      'lat': serializer.toJson<double>(lat),
      'lon': serializer.toJson<double>(lon),
      'gpsAlt': serializer.toJson<double?>(gpsAlt),
      'baroAlt': serializer.toJson<double?>(baroAlt),
      'speed': serializer.toJson<double?>(speed),
      'accuracy': serializer.toJson<double?>(accuracy),
      'profile': serializer.toJson<String?>(profile),
    };
  }

  TrackPointRow copyWith({
    int? id,
    int? recordingId,
    int? timeMs,
    double? lat,
    double? lon,
    Value<double?> gpsAlt = const Value.absent(),
    Value<double?> baroAlt = const Value.absent(),
    Value<double?> speed = const Value.absent(),
    Value<double?> accuracy = const Value.absent(),
    Value<String?> profile = const Value.absent(),
  }) => TrackPointRow(
    id: id ?? this.id,
    recordingId: recordingId ?? this.recordingId,
    timeMs: timeMs ?? this.timeMs,
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
    gpsAlt: gpsAlt.present ? gpsAlt.value : this.gpsAlt,
    baroAlt: baroAlt.present ? baroAlt.value : this.baroAlt,
    speed: speed.present ? speed.value : this.speed,
    accuracy: accuracy.present ? accuracy.value : this.accuracy,
    profile: profile.present ? profile.value : this.profile,
  );
  TrackPointRow copyWithCompanion(TrackPointsCompanion data) {
    return TrackPointRow(
      id: data.id.present ? data.id.value : this.id,
      recordingId: data.recordingId.present
          ? data.recordingId.value
          : this.recordingId,
      timeMs: data.timeMs.present ? data.timeMs.value : this.timeMs,
      lat: data.lat.present ? data.lat.value : this.lat,
      lon: data.lon.present ? data.lon.value : this.lon,
      gpsAlt: data.gpsAlt.present ? data.gpsAlt.value : this.gpsAlt,
      baroAlt: data.baroAlt.present ? data.baroAlt.value : this.baroAlt,
      speed: data.speed.present ? data.speed.value : this.speed,
      accuracy: data.accuracy.present ? data.accuracy.value : this.accuracy,
      profile: data.profile.present ? data.profile.value : this.profile,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackPointRow(')
          ..write('id: $id, ')
          ..write('recordingId: $recordingId, ')
          ..write('timeMs: $timeMs, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('gpsAlt: $gpsAlt, ')
          ..write('baroAlt: $baroAlt, ')
          ..write('speed: $speed, ')
          ..write('accuracy: $accuracy, ')
          ..write('profile: $profile')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    recordingId,
    timeMs,
    lat,
    lon,
    gpsAlt,
    baroAlt,
    speed,
    accuracy,
    profile,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackPointRow &&
          other.id == this.id &&
          other.recordingId == this.recordingId &&
          other.timeMs == this.timeMs &&
          other.lat == this.lat &&
          other.lon == this.lon &&
          other.gpsAlt == this.gpsAlt &&
          other.baroAlt == this.baroAlt &&
          other.speed == this.speed &&
          other.accuracy == this.accuracy &&
          other.profile == this.profile);
}

class TrackPointsCompanion extends UpdateCompanion<TrackPointRow> {
  final Value<int> id;
  final Value<int> recordingId;
  final Value<int> timeMs;
  final Value<double> lat;
  final Value<double> lon;
  final Value<double?> gpsAlt;
  final Value<double?> baroAlt;
  final Value<double?> speed;
  final Value<double?> accuracy;
  final Value<String?> profile;
  const TrackPointsCompanion({
    this.id = const Value.absent(),
    this.recordingId = const Value.absent(),
    this.timeMs = const Value.absent(),
    this.lat = const Value.absent(),
    this.lon = const Value.absent(),
    this.gpsAlt = const Value.absent(),
    this.baroAlt = const Value.absent(),
    this.speed = const Value.absent(),
    this.accuracy = const Value.absent(),
    this.profile = const Value.absent(),
  });
  TrackPointsCompanion.insert({
    this.id = const Value.absent(),
    required int recordingId,
    required int timeMs,
    required double lat,
    required double lon,
    this.gpsAlt = const Value.absent(),
    this.baroAlt = const Value.absent(),
    this.speed = const Value.absent(),
    this.accuracy = const Value.absent(),
    this.profile = const Value.absent(),
  }) : recordingId = Value(recordingId),
       timeMs = Value(timeMs),
       lat = Value(lat),
       lon = Value(lon);
  static Insertable<TrackPointRow> custom({
    Expression<int>? id,
    Expression<int>? recordingId,
    Expression<int>? timeMs,
    Expression<double>? lat,
    Expression<double>? lon,
    Expression<double>? gpsAlt,
    Expression<double>? baroAlt,
    Expression<double>? speed,
    Expression<double>? accuracy,
    Expression<String>? profile,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (recordingId != null) 'recording_id': recordingId,
      if (timeMs != null) 'time_ms': timeMs,
      if (lat != null) 'lat': lat,
      if (lon != null) 'lon': lon,
      if (gpsAlt != null) 'gps_alt': gpsAlt,
      if (baroAlt != null) 'baro_alt': baroAlt,
      if (speed != null) 'speed': speed,
      if (accuracy != null) 'accuracy': accuracy,
      if (profile != null) 'profile': profile,
    });
  }

  TrackPointsCompanion copyWith({
    Value<int>? id,
    Value<int>? recordingId,
    Value<int>? timeMs,
    Value<double>? lat,
    Value<double>? lon,
    Value<double?>? gpsAlt,
    Value<double?>? baroAlt,
    Value<double?>? speed,
    Value<double?>? accuracy,
    Value<String?>? profile,
  }) {
    return TrackPointsCompanion(
      id: id ?? this.id,
      recordingId: recordingId ?? this.recordingId,
      timeMs: timeMs ?? this.timeMs,
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      gpsAlt: gpsAlt ?? this.gpsAlt,
      baroAlt: baroAlt ?? this.baroAlt,
      speed: speed ?? this.speed,
      accuracy: accuracy ?? this.accuracy,
      profile: profile ?? this.profile,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (recordingId.present) {
      map['recording_id'] = Variable<int>(recordingId.value);
    }
    if (timeMs.present) {
      map['time_ms'] = Variable<int>(timeMs.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lon.present) {
      map['lon'] = Variable<double>(lon.value);
    }
    if (gpsAlt.present) {
      map['gps_alt'] = Variable<double>(gpsAlt.value);
    }
    if (baroAlt.present) {
      map['baro_alt'] = Variable<double>(baroAlt.value);
    }
    if (speed.present) {
      map['speed'] = Variable<double>(speed.value);
    }
    if (accuracy.present) {
      map['accuracy'] = Variable<double>(accuracy.value);
    }
    if (profile.present) {
      map['profile'] = Variable<String>(profile.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackPointsCompanion(')
          ..write('id: $id, ')
          ..write('recordingId: $recordingId, ')
          ..write('timeMs: $timeMs, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('gpsAlt: $gpsAlt, ')
          ..write('baroAlt: $baroAlt, ')
          ..write('speed: $speed, ')
          ..write('accuracy: $accuracy, ')
          ..write('profile: $profile')
          ..write(')'))
        .toString();
  }
}

class $RunsTable extends Runs with TableInfo<$RunsTable, Run> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RunsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _clientIdMeta = const VerificationMeta(
    'clientId',
  );
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
    'client_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _recordingIdMeta = const VerificationMeta(
    'recordingId',
  );
  @override
  late final GeneratedColumn<int> recordingId = GeneratedColumn<int>(
    'recording_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES recordings (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _startedAtMsMeta = const VerificationMeta(
    'startedAtMs',
  );
  @override
  late final GeneratedColumn<int> startedAtMs = GeneratedColumn<int>(
    'started_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMsMeta = const VerificationMeta(
    'endedAtMs',
  );
  @override
  late final GeneratedColumn<int> endedAtMs = GeneratedColumn<int>(
    'ended_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pisteMeta = const VerificationMeta('piste');
  @override
  late final GeneratedColumn<String> piste = GeneratedColumn<String>(
    'piste',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pisteClassMeta = const VerificationMeta(
    'pisteClass',
  );
  @override
  late final GeneratedColumn<String> pisteClass = GeneratedColumn<String>(
    'piste_class',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _distanceMMeta = const VerificationMeta(
    'distanceM',
  );
  @override
  late final GeneratedColumn<double> distanceM = GeneratedColumn<double>(
    'distance_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _verticalMMeta = const VerificationMeta(
    'verticalM',
  );
  @override
  late final GeneratedColumn<double> verticalM = GeneratedColumn<double>(
    'vertical_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _topSpeedKmhMeta = const VerificationMeta(
    'topSpeedKmh',
  );
  @override
  late final GeneratedColumn<double> topSpeedKmh = GeneratedColumn<double>(
    'top_speed_kmh',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    clientId,
    recordingId,
    startedAtMs,
    endedAtMs,
    piste,
    pisteClass,
    distanceM,
    verticalM,
    topSpeedKmh,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'runs';
  @override
  VerificationContext validateIntegrity(
    Insertable<Run> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('client_id')) {
      context.handle(
        _clientIdMeta,
        clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('recording_id')) {
      context.handle(
        _recordingIdMeta,
        recordingId.isAcceptableOrUnknown(
          data['recording_id']!,
          _recordingIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordingIdMeta);
    }
    if (data.containsKey('started_at_ms')) {
      context.handle(
        _startedAtMsMeta,
        startedAtMs.isAcceptableOrUnknown(
          data['started_at_ms']!,
          _startedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startedAtMsMeta);
    }
    if (data.containsKey('ended_at_ms')) {
      context.handle(
        _endedAtMsMeta,
        endedAtMs.isAcceptableOrUnknown(data['ended_at_ms']!, _endedAtMsMeta),
      );
    } else if (isInserting) {
      context.missing(_endedAtMsMeta);
    }
    if (data.containsKey('piste')) {
      context.handle(
        _pisteMeta,
        piste.isAcceptableOrUnknown(data['piste']!, _pisteMeta),
      );
    }
    if (data.containsKey('piste_class')) {
      context.handle(
        _pisteClassMeta,
        pisteClass.isAcceptableOrUnknown(data['piste_class']!, _pisteClassMeta),
      );
    }
    if (data.containsKey('distance_m')) {
      context.handle(
        _distanceMMeta,
        distanceM.isAcceptableOrUnknown(data['distance_m']!, _distanceMMeta),
      );
    } else if (isInserting) {
      context.missing(_distanceMMeta);
    }
    if (data.containsKey('vertical_m')) {
      context.handle(
        _verticalMMeta,
        verticalM.isAcceptableOrUnknown(data['vertical_m']!, _verticalMMeta),
      );
    } else if (isInserting) {
      context.missing(_verticalMMeta);
    }
    if (data.containsKey('top_speed_kmh')) {
      context.handle(
        _topSpeedKmhMeta,
        topSpeedKmh.isAcceptableOrUnknown(
          data['top_speed_kmh']!,
          _topSpeedKmhMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_topSpeedKmhMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Run map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Run(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      clientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_id'],
      )!,
      recordingId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}recording_id'],
      )!,
      startedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}started_at_ms'],
      )!,
      endedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ended_at_ms'],
      )!,
      piste: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}piste'],
      ),
      pisteClass: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}piste_class'],
      ),
      distanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_m'],
      )!,
      verticalM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}vertical_m'],
      )!,
      topSpeedKmh: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}top_speed_kmh'],
      )!,
    );
  }

  @override
  $RunsTable createAlias(String alias) {
    return $RunsTable(attachedDatabase, alias);
  }
}

class Run extends DataClass implements Insertable<Run> {
  final int id;
  final String clientId;
  final int recordingId;
  final int startedAtMs;
  final int endedAtMs;
  final String? piste;
  final String? pisteClass;
  final double distanceM;
  final double verticalM;
  final double topSpeedKmh;
  const Run({
    required this.id,
    required this.clientId,
    required this.recordingId,
    required this.startedAtMs,
    required this.endedAtMs,
    this.piste,
    this.pisteClass,
    required this.distanceM,
    required this.verticalM,
    required this.topSpeedKmh,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['client_id'] = Variable<String>(clientId);
    map['recording_id'] = Variable<int>(recordingId);
    map['started_at_ms'] = Variable<int>(startedAtMs);
    map['ended_at_ms'] = Variable<int>(endedAtMs);
    if (!nullToAbsent || piste != null) {
      map['piste'] = Variable<String>(piste);
    }
    if (!nullToAbsent || pisteClass != null) {
      map['piste_class'] = Variable<String>(pisteClass);
    }
    map['distance_m'] = Variable<double>(distanceM);
    map['vertical_m'] = Variable<double>(verticalM);
    map['top_speed_kmh'] = Variable<double>(topSpeedKmh);
    return map;
  }

  RunsCompanion toCompanion(bool nullToAbsent) {
    return RunsCompanion(
      id: Value(id),
      clientId: Value(clientId),
      recordingId: Value(recordingId),
      startedAtMs: Value(startedAtMs),
      endedAtMs: Value(endedAtMs),
      piste: piste == null && nullToAbsent
          ? const Value.absent()
          : Value(piste),
      pisteClass: pisteClass == null && nullToAbsent
          ? const Value.absent()
          : Value(pisteClass),
      distanceM: Value(distanceM),
      verticalM: Value(verticalM),
      topSpeedKmh: Value(topSpeedKmh),
    );
  }

  factory Run.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Run(
      id: serializer.fromJson<int>(json['id']),
      clientId: serializer.fromJson<String>(json['clientId']),
      recordingId: serializer.fromJson<int>(json['recordingId']),
      startedAtMs: serializer.fromJson<int>(json['startedAtMs']),
      endedAtMs: serializer.fromJson<int>(json['endedAtMs']),
      piste: serializer.fromJson<String?>(json['piste']),
      pisteClass: serializer.fromJson<String?>(json['pisteClass']),
      distanceM: serializer.fromJson<double>(json['distanceM']),
      verticalM: serializer.fromJson<double>(json['verticalM']),
      topSpeedKmh: serializer.fromJson<double>(json['topSpeedKmh']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'clientId': serializer.toJson<String>(clientId),
      'recordingId': serializer.toJson<int>(recordingId),
      'startedAtMs': serializer.toJson<int>(startedAtMs),
      'endedAtMs': serializer.toJson<int>(endedAtMs),
      'piste': serializer.toJson<String?>(piste),
      'pisteClass': serializer.toJson<String?>(pisteClass),
      'distanceM': serializer.toJson<double>(distanceM),
      'verticalM': serializer.toJson<double>(verticalM),
      'topSpeedKmh': serializer.toJson<double>(topSpeedKmh),
    };
  }

  Run copyWith({
    int? id,
    String? clientId,
    int? recordingId,
    int? startedAtMs,
    int? endedAtMs,
    Value<String?> piste = const Value.absent(),
    Value<String?> pisteClass = const Value.absent(),
    double? distanceM,
    double? verticalM,
    double? topSpeedKmh,
  }) => Run(
    id: id ?? this.id,
    clientId: clientId ?? this.clientId,
    recordingId: recordingId ?? this.recordingId,
    startedAtMs: startedAtMs ?? this.startedAtMs,
    endedAtMs: endedAtMs ?? this.endedAtMs,
    piste: piste.present ? piste.value : this.piste,
    pisteClass: pisteClass.present ? pisteClass.value : this.pisteClass,
    distanceM: distanceM ?? this.distanceM,
    verticalM: verticalM ?? this.verticalM,
    topSpeedKmh: topSpeedKmh ?? this.topSpeedKmh,
  );
  Run copyWithCompanion(RunsCompanion data) {
    return Run(
      id: data.id.present ? data.id.value : this.id,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      recordingId: data.recordingId.present
          ? data.recordingId.value
          : this.recordingId,
      startedAtMs: data.startedAtMs.present
          ? data.startedAtMs.value
          : this.startedAtMs,
      endedAtMs: data.endedAtMs.present ? data.endedAtMs.value : this.endedAtMs,
      piste: data.piste.present ? data.piste.value : this.piste,
      pisteClass: data.pisteClass.present
          ? data.pisteClass.value
          : this.pisteClass,
      distanceM: data.distanceM.present ? data.distanceM.value : this.distanceM,
      verticalM: data.verticalM.present ? data.verticalM.value : this.verticalM,
      topSpeedKmh: data.topSpeedKmh.present
          ? data.topSpeedKmh.value
          : this.topSpeedKmh,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Run(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('recordingId: $recordingId, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('endedAtMs: $endedAtMs, ')
          ..write('piste: $piste, ')
          ..write('pisteClass: $pisteClass, ')
          ..write('distanceM: $distanceM, ')
          ..write('verticalM: $verticalM, ')
          ..write('topSpeedKmh: $topSpeedKmh')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    clientId,
    recordingId,
    startedAtMs,
    endedAtMs,
    piste,
    pisteClass,
    distanceM,
    verticalM,
    topSpeedKmh,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Run &&
          other.id == this.id &&
          other.clientId == this.clientId &&
          other.recordingId == this.recordingId &&
          other.startedAtMs == this.startedAtMs &&
          other.endedAtMs == this.endedAtMs &&
          other.piste == this.piste &&
          other.pisteClass == this.pisteClass &&
          other.distanceM == this.distanceM &&
          other.verticalM == this.verticalM &&
          other.topSpeedKmh == this.topSpeedKmh);
}

class RunsCompanion extends UpdateCompanion<Run> {
  final Value<int> id;
  final Value<String> clientId;
  final Value<int> recordingId;
  final Value<int> startedAtMs;
  final Value<int> endedAtMs;
  final Value<String?> piste;
  final Value<String?> pisteClass;
  final Value<double> distanceM;
  final Value<double> verticalM;
  final Value<double> topSpeedKmh;
  const RunsCompanion({
    this.id = const Value.absent(),
    this.clientId = const Value.absent(),
    this.recordingId = const Value.absent(),
    this.startedAtMs = const Value.absent(),
    this.endedAtMs = const Value.absent(),
    this.piste = const Value.absent(),
    this.pisteClass = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.verticalM = const Value.absent(),
    this.topSpeedKmh = const Value.absent(),
  });
  RunsCompanion.insert({
    this.id = const Value.absent(),
    required String clientId,
    required int recordingId,
    required int startedAtMs,
    required int endedAtMs,
    this.piste = const Value.absent(),
    this.pisteClass = const Value.absent(),
    required double distanceM,
    required double verticalM,
    required double topSpeedKmh,
  }) : clientId = Value(clientId),
       recordingId = Value(recordingId),
       startedAtMs = Value(startedAtMs),
       endedAtMs = Value(endedAtMs),
       distanceM = Value(distanceM),
       verticalM = Value(verticalM),
       topSpeedKmh = Value(topSpeedKmh);
  static Insertable<Run> custom({
    Expression<int>? id,
    Expression<String>? clientId,
    Expression<int>? recordingId,
    Expression<int>? startedAtMs,
    Expression<int>? endedAtMs,
    Expression<String>? piste,
    Expression<String>? pisteClass,
    Expression<double>? distanceM,
    Expression<double>? verticalM,
    Expression<double>? topSpeedKmh,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clientId != null) 'client_id': clientId,
      if (recordingId != null) 'recording_id': recordingId,
      if (startedAtMs != null) 'started_at_ms': startedAtMs,
      if (endedAtMs != null) 'ended_at_ms': endedAtMs,
      if (piste != null) 'piste': piste,
      if (pisteClass != null) 'piste_class': pisteClass,
      if (distanceM != null) 'distance_m': distanceM,
      if (verticalM != null) 'vertical_m': verticalM,
      if (topSpeedKmh != null) 'top_speed_kmh': topSpeedKmh,
    });
  }

  RunsCompanion copyWith({
    Value<int>? id,
    Value<String>? clientId,
    Value<int>? recordingId,
    Value<int>? startedAtMs,
    Value<int>? endedAtMs,
    Value<String?>? piste,
    Value<String?>? pisteClass,
    Value<double>? distanceM,
    Value<double>? verticalM,
    Value<double>? topSpeedKmh,
  }) {
    return RunsCompanion(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      recordingId: recordingId ?? this.recordingId,
      startedAtMs: startedAtMs ?? this.startedAtMs,
      endedAtMs: endedAtMs ?? this.endedAtMs,
      piste: piste ?? this.piste,
      pisteClass: pisteClass ?? this.pisteClass,
      distanceM: distanceM ?? this.distanceM,
      verticalM: verticalM ?? this.verticalM,
      topSpeedKmh: topSpeedKmh ?? this.topSpeedKmh,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (recordingId.present) {
      map['recording_id'] = Variable<int>(recordingId.value);
    }
    if (startedAtMs.present) {
      map['started_at_ms'] = Variable<int>(startedAtMs.value);
    }
    if (endedAtMs.present) {
      map['ended_at_ms'] = Variable<int>(endedAtMs.value);
    }
    if (piste.present) {
      map['piste'] = Variable<String>(piste.value);
    }
    if (pisteClass.present) {
      map['piste_class'] = Variable<String>(pisteClass.value);
    }
    if (distanceM.present) {
      map['distance_m'] = Variable<double>(distanceM.value);
    }
    if (verticalM.present) {
      map['vertical_m'] = Variable<double>(verticalM.value);
    }
    if (topSpeedKmh.present) {
      map['top_speed_kmh'] = Variable<double>(topSpeedKmh.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RunsCompanion(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('recordingId: $recordingId, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('endedAtMs: $endedAtMs, ')
          ..write('piste: $piste, ')
          ..write('pisteClass: $pisteClass, ')
          ..write('distanceM: $distanceM, ')
          ..write('verticalM: $verticalM, ')
          ..write('topSpeedKmh: $topSpeedKmh')
          ..write(')'))
        .toString();
  }
}

class $OutboxTable extends Outbox with TableInfo<$OutboxTable, OutboxItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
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
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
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
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    key,
    payload,
    attempts,
    createdAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<OutboxItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {kind, key},
  ];
  @override
  OutboxItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $OutboxTable createAlias(String alias) {
    return $OutboxTable(attachedDatabase, alias);
  }
}

class OutboxItem extends DataClass implements Insertable<OutboxItem> {
  final int id;

  /// run_upsert, run_delete, schnaps, sharing.
  final String kind;

  /// What the message is about, e.g. the run's client id. Unique per kind.
  final String key;
  final String payload;
  final int attempts;
  final int createdAtMs;
  const OutboxItem({
    required this.id,
    required this.kind,
    required this.key,
    required this.payload,
    required this.attempts,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['kind'] = Variable<String>(kind);
    map['key'] = Variable<String>(key);
    map['payload'] = Variable<String>(payload);
    map['attempts'] = Variable<int>(attempts);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  OutboxCompanion toCompanion(bool nullToAbsent) {
    return OutboxCompanion(
      id: Value(id),
      kind: Value(kind),
      key: Value(key),
      payload: Value(payload),
      attempts: Value(attempts),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory OutboxItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxItem(
      id: serializer.fromJson<int>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      key: serializer.fromJson<String>(json['key']),
      payload: serializer.fromJson<String>(json['payload']),
      attempts: serializer.fromJson<int>(json['attempts']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'kind': serializer.toJson<String>(kind),
      'key': serializer.toJson<String>(key),
      'payload': serializer.toJson<String>(payload),
      'attempts': serializer.toJson<int>(attempts),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  OutboxItem copyWith({
    int? id,
    String? kind,
    String? key,
    String? payload,
    int? attempts,
    int? createdAtMs,
  }) => OutboxItem(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    key: key ?? this.key,
    payload: payload ?? this.payload,
    attempts: attempts ?? this.attempts,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  OutboxItem copyWithCompanion(OutboxCompanion data) {
    return OutboxItem(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      key: data.key.present ? data.key.value : this.key,
      payload: data.payload.present ? data.payload.value : this.payload,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxItem(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('key: $key, ')
          ..write('payload: $payload, ')
          ..write('attempts: $attempts, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, kind, key, payload, attempts, createdAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxItem &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.key == this.key &&
          other.payload == this.payload &&
          other.attempts == this.attempts &&
          other.createdAtMs == this.createdAtMs);
}

class OutboxCompanion extends UpdateCompanion<OutboxItem> {
  final Value<int> id;
  final Value<String> kind;
  final Value<String> key;
  final Value<String> payload;
  final Value<int> attempts;
  final Value<int> createdAtMs;
  const OutboxCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.key = const Value.absent(),
    this.payload = const Value.absent(),
    this.attempts = const Value.absent(),
    this.createdAtMs = const Value.absent(),
  });
  OutboxCompanion.insert({
    this.id = const Value.absent(),
    required String kind,
    required String key,
    required String payload,
    this.attempts = const Value.absent(),
    required int createdAtMs,
  }) : kind = Value(kind),
       key = Value(key),
       payload = Value(payload),
       createdAtMs = Value(createdAtMs);
  static Insertable<OutboxItem> custom({
    Expression<int>? id,
    Expression<String>? kind,
    Expression<String>? key,
    Expression<String>? payload,
    Expression<int>? attempts,
    Expression<int>? createdAtMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (key != null) 'key': key,
      if (payload != null) 'payload': payload,
      if (attempts != null) 'attempts': attempts,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
    });
  }

  OutboxCompanion copyWith({
    Value<int>? id,
    Value<String>? kind,
    Value<String>? key,
    Value<String>? payload,
    Value<int>? attempts,
    Value<int>? createdAtMs,
  }) {
    return OutboxCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      key: key ?? this.key,
      payload: payload ?? this.payload,
      attempts: attempts ?? this.attempts,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('key: $key, ')
          ..write('payload: $payload, ')
          ..write('attempts: $attempts, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }
}

class $SyncedRunsTable extends SyncedRuns
    with TableInfo<$SyncedRunsTable, SyncedRun> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncedRunsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _clientIdMeta = const VerificationMeta(
    'clientId',
  );
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
    'client_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordingIdMeta = const VerificationMeta(
    'recordingId',
  );
  @override
  late final GeneratedColumn<int> recordingId = GeneratedColumn<int>(
    'recording_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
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
  @override
  List<GeneratedColumn> get $columns => [clientId, recordingId, payload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'synced_runs';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncedRun> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('client_id')) {
      context.handle(
        _clientIdMeta,
        clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('recording_id')) {
      context.handle(
        _recordingIdMeta,
        recordingId.isAcceptableOrUnknown(
          data['recording_id']!,
          _recordingIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordingIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {clientId};
  @override
  SyncedRun map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncedRun(
      clientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_id'],
      )!,
      recordingId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}recording_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $SyncedRunsTable createAlias(String alias) {
    return $SyncedRunsTable(attachedDatabase, alias);
  }
}

class SyncedRun extends DataClass implements Insertable<SyncedRun> {
  final String clientId;
  final int recordingId;

  /// The exact payload that was accepted by the server.
  final String payload;
  const SyncedRun({
    required this.clientId,
    required this.recordingId,
    required this.payload,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['client_id'] = Variable<String>(clientId);
    map['recording_id'] = Variable<int>(recordingId);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  SyncedRunsCompanion toCompanion(bool nullToAbsent) {
    return SyncedRunsCompanion(
      clientId: Value(clientId),
      recordingId: Value(recordingId),
      payload: Value(payload),
    );
  }

  factory SyncedRun.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncedRun(
      clientId: serializer.fromJson<String>(json['clientId']),
      recordingId: serializer.fromJson<int>(json['recordingId']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'clientId': serializer.toJson<String>(clientId),
      'recordingId': serializer.toJson<int>(recordingId),
      'payload': serializer.toJson<String>(payload),
    };
  }

  SyncedRun copyWith({String? clientId, int? recordingId, String? payload}) =>
      SyncedRun(
        clientId: clientId ?? this.clientId,
        recordingId: recordingId ?? this.recordingId,
        payload: payload ?? this.payload,
      );
  SyncedRun copyWithCompanion(SyncedRunsCompanion data) {
    return SyncedRun(
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      recordingId: data.recordingId.present
          ? data.recordingId.value
          : this.recordingId,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncedRun(')
          ..write('clientId: $clientId, ')
          ..write('recordingId: $recordingId, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(clientId, recordingId, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncedRun &&
          other.clientId == this.clientId &&
          other.recordingId == this.recordingId &&
          other.payload == this.payload);
}

class SyncedRunsCompanion extends UpdateCompanion<SyncedRun> {
  final Value<String> clientId;
  final Value<int> recordingId;
  final Value<String> payload;
  final Value<int> rowid;
  const SyncedRunsCompanion({
    this.clientId = const Value.absent(),
    this.recordingId = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncedRunsCompanion.insert({
    required String clientId,
    required int recordingId,
    required String payload,
    this.rowid = const Value.absent(),
  }) : clientId = Value(clientId),
       recordingId = Value(recordingId),
       payload = Value(payload);
  static Insertable<SyncedRun> custom({
    Expression<String>? clientId,
    Expression<int>? recordingId,
    Expression<String>? payload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (clientId != null) 'client_id': clientId,
      if (recordingId != null) 'recording_id': recordingId,
      if (payload != null) 'payload': payload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncedRunsCompanion copyWith({
    Value<String>? clientId,
    Value<int>? recordingId,
    Value<String>? payload,
    Value<int>? rowid,
  }) {
    return SyncedRunsCompanion(
      clientId: clientId ?? this.clientId,
      recordingId: recordingId ?? this.recordingId,
      payload: payload ?? this.payload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (recordingId.present) {
      map['recording_id'] = Variable<int>(recordingId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncedRunsCompanion(')
          ..write('clientId: $clientId, ')
          ..write('recordingId: $recordingId, ')
          ..write('payload: $payload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FriendsCacheTable extends FriendsCache
    with TableInfo<$FriendsCacheTable, FriendRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FriendsCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _groupIdMeta = const VerificationMeta(
    'groupId',
  );
  @override
  late final GeneratedColumn<String> groupId = GeneratedColumn<String>(
    'group_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lonMeta = const VerificationMeta('lon');
  @override
  late final GeneratedColumn<double> lon = GeneratedColumn<double>(
    'lon',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _speedKmhMeta = const VerificationMeta(
    'speedKmh',
  );
  @override
  late final GeneratedColumn<double> speedKmh = GeneratedColumn<double>(
    'speed_kmh',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _recordedAtMsMeta = const VerificationMeta(
    'recordedAtMs',
  );
  @override
  late final GeneratedColumn<int> recordedAtMs = GeneratedColumn<int>(
    'recorded_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    groupId,
    name,
    color,
    lat,
    lon,
    status,
    speedKmh,
    recordedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'friends_cache';
  @override
  VerificationContext validateIntegrity(
    Insertable<FriendRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('group_id')) {
      context.handle(
        _groupIdMeta,
        groupId.isAcceptableOrUnknown(data['group_id']!, _groupIdMeta),
      );
    } else if (isInserting) {
      context.missing(_groupIdMeta);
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
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    }
    if (data.containsKey('lon')) {
      context.handle(
        _lonMeta,
        lon.isAcceptableOrUnknown(data['lon']!, _lonMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('speed_kmh')) {
      context.handle(
        _speedKmhMeta,
        speedKmh.isAcceptableOrUnknown(data['speed_kmh']!, _speedKmhMeta),
      );
    }
    if (data.containsKey('recorded_at_ms')) {
      context.handle(
        _recordedAtMsMeta,
        recordedAtMs.isAcceptableOrUnknown(
          data['recorded_at_ms']!,
          _recordedAtMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  FriendRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FriendRow(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      groupId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color'],
      )!,
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      ),
      lon: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lon'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      ),
      speedKmh: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}speed_kmh'],
      ),
      recordedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}recorded_at_ms'],
      ),
    );
  }

  @override
  $FriendsCacheTable createAlias(String alias) {
    return $FriendsCacheTable(attachedDatabase, alias);
  }
}

class FriendRow extends DataClass implements Insertable<FriendRow> {
  final String userId;
  final String groupId;
  final String name;
  final String color;
  final double? lat;
  final double? lon;
  final String? status;
  final double? speedKmh;
  final int? recordedAtMs;
  const FriendRow({
    required this.userId,
    required this.groupId,
    required this.name,
    required this.color,
    this.lat,
    this.lon,
    this.status,
    this.speedKmh,
    this.recordedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['group_id'] = Variable<String>(groupId);
    map['name'] = Variable<String>(name);
    map['color'] = Variable<String>(color);
    if (!nullToAbsent || lat != null) {
      map['lat'] = Variable<double>(lat);
    }
    if (!nullToAbsent || lon != null) {
      map['lon'] = Variable<double>(lon);
    }
    if (!nullToAbsent || status != null) {
      map['status'] = Variable<String>(status);
    }
    if (!nullToAbsent || speedKmh != null) {
      map['speed_kmh'] = Variable<double>(speedKmh);
    }
    if (!nullToAbsent || recordedAtMs != null) {
      map['recorded_at_ms'] = Variable<int>(recordedAtMs);
    }
    return map;
  }

  FriendsCacheCompanion toCompanion(bool nullToAbsent) {
    return FriendsCacheCompanion(
      userId: Value(userId),
      groupId: Value(groupId),
      name: Value(name),
      color: Value(color),
      lat: lat == null && nullToAbsent ? const Value.absent() : Value(lat),
      lon: lon == null && nullToAbsent ? const Value.absent() : Value(lon),
      status: status == null && nullToAbsent
          ? const Value.absent()
          : Value(status),
      speedKmh: speedKmh == null && nullToAbsent
          ? const Value.absent()
          : Value(speedKmh),
      recordedAtMs: recordedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(recordedAtMs),
    );
  }

  factory FriendRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FriendRow(
      userId: serializer.fromJson<String>(json['userId']),
      groupId: serializer.fromJson<String>(json['groupId']),
      name: serializer.fromJson<String>(json['name']),
      color: serializer.fromJson<String>(json['color']),
      lat: serializer.fromJson<double?>(json['lat']),
      lon: serializer.fromJson<double?>(json['lon']),
      status: serializer.fromJson<String?>(json['status']),
      speedKmh: serializer.fromJson<double?>(json['speedKmh']),
      recordedAtMs: serializer.fromJson<int?>(json['recordedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'groupId': serializer.toJson<String>(groupId),
      'name': serializer.toJson<String>(name),
      'color': serializer.toJson<String>(color),
      'lat': serializer.toJson<double?>(lat),
      'lon': serializer.toJson<double?>(lon),
      'status': serializer.toJson<String?>(status),
      'speedKmh': serializer.toJson<double?>(speedKmh),
      'recordedAtMs': serializer.toJson<int?>(recordedAtMs),
    };
  }

  FriendRow copyWith({
    String? userId,
    String? groupId,
    String? name,
    String? color,
    Value<double?> lat = const Value.absent(),
    Value<double?> lon = const Value.absent(),
    Value<String?> status = const Value.absent(),
    Value<double?> speedKmh = const Value.absent(),
    Value<int?> recordedAtMs = const Value.absent(),
  }) => FriendRow(
    userId: userId ?? this.userId,
    groupId: groupId ?? this.groupId,
    name: name ?? this.name,
    color: color ?? this.color,
    lat: lat.present ? lat.value : this.lat,
    lon: lon.present ? lon.value : this.lon,
    status: status.present ? status.value : this.status,
    speedKmh: speedKmh.present ? speedKmh.value : this.speedKmh,
    recordedAtMs: recordedAtMs.present ? recordedAtMs.value : this.recordedAtMs,
  );
  FriendRow copyWithCompanion(FriendsCacheCompanion data) {
    return FriendRow(
      userId: data.userId.present ? data.userId.value : this.userId,
      groupId: data.groupId.present ? data.groupId.value : this.groupId,
      name: data.name.present ? data.name.value : this.name,
      color: data.color.present ? data.color.value : this.color,
      lat: data.lat.present ? data.lat.value : this.lat,
      lon: data.lon.present ? data.lon.value : this.lon,
      status: data.status.present ? data.status.value : this.status,
      speedKmh: data.speedKmh.present ? data.speedKmh.value : this.speedKmh,
      recordedAtMs: data.recordedAtMs.present
          ? data.recordedAtMs.value
          : this.recordedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FriendRow(')
          ..write('userId: $userId, ')
          ..write('groupId: $groupId, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('status: $status, ')
          ..write('speedKmh: $speedKmh, ')
          ..write('recordedAtMs: $recordedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    groupId,
    name,
    color,
    lat,
    lon,
    status,
    speedKmh,
    recordedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FriendRow &&
          other.userId == this.userId &&
          other.groupId == this.groupId &&
          other.name == this.name &&
          other.color == this.color &&
          other.lat == this.lat &&
          other.lon == this.lon &&
          other.status == this.status &&
          other.speedKmh == this.speedKmh &&
          other.recordedAtMs == this.recordedAtMs);
}

class FriendsCacheCompanion extends UpdateCompanion<FriendRow> {
  final Value<String> userId;
  final Value<String> groupId;
  final Value<String> name;
  final Value<String> color;
  final Value<double?> lat;
  final Value<double?> lon;
  final Value<String?> status;
  final Value<double?> speedKmh;
  final Value<int?> recordedAtMs;
  final Value<int> rowid;
  const FriendsCacheCompanion({
    this.userId = const Value.absent(),
    this.groupId = const Value.absent(),
    this.name = const Value.absent(),
    this.color = const Value.absent(),
    this.lat = const Value.absent(),
    this.lon = const Value.absent(),
    this.status = const Value.absent(),
    this.speedKmh = const Value.absent(),
    this.recordedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FriendsCacheCompanion.insert({
    required String userId,
    required String groupId,
    required String name,
    required String color,
    this.lat = const Value.absent(),
    this.lon = const Value.absent(),
    this.status = const Value.absent(),
    this.speedKmh = const Value.absent(),
    this.recordedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       groupId = Value(groupId),
       name = Value(name),
       color = Value(color);
  static Insertable<FriendRow> custom({
    Expression<String>? userId,
    Expression<String>? groupId,
    Expression<String>? name,
    Expression<String>? color,
    Expression<double>? lat,
    Expression<double>? lon,
    Expression<String>? status,
    Expression<double>? speedKmh,
    Expression<int>? recordedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (groupId != null) 'group_id': groupId,
      if (name != null) 'name': name,
      if (color != null) 'color': color,
      if (lat != null) 'lat': lat,
      if (lon != null) 'lon': lon,
      if (status != null) 'status': status,
      if (speedKmh != null) 'speed_kmh': speedKmh,
      if (recordedAtMs != null) 'recorded_at_ms': recordedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FriendsCacheCompanion copyWith({
    Value<String>? userId,
    Value<String>? groupId,
    Value<String>? name,
    Value<String>? color,
    Value<double?>? lat,
    Value<double?>? lon,
    Value<String?>? status,
    Value<double?>? speedKmh,
    Value<int?>? recordedAtMs,
    Value<int>? rowid,
  }) {
    return FriendsCacheCompanion(
      userId: userId ?? this.userId,
      groupId: groupId ?? this.groupId,
      name: name ?? this.name,
      color: color ?? this.color,
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      status: status ?? this.status,
      speedKmh: speedKmh ?? this.speedKmh,
      recordedAtMs: recordedAtMs ?? this.recordedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (groupId.present) {
      map['group_id'] = Variable<String>(groupId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lon.present) {
      map['lon'] = Variable<double>(lon.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (speedKmh.present) {
      map['speed_kmh'] = Variable<double>(speedKmh.value);
    }
    if (recordedAtMs.present) {
      map['recorded_at_ms'] = Variable<int>(recordedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FriendsCacheCompanion(')
          ..write('userId: $userId, ')
          ..write('groupId: $groupId, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('status: $status, ')
          ..write('speedKmh: $speedKmh, ')
          ..write('recordedAtMs: $recordedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SchnapsLogTable extends SchnapsLog
    with TableInfo<$SchnapsLogTable, SchnapsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SchnapsLogTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _clientIdMeta = const VerificationMeta(
    'clientId',
  );
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
    'client_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _atMsMeta = const VerificationMeta('atMs');
  @override
  late final GeneratedColumn<int> atMs = GeneratedColumn<int>(
    'at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hutOsmIdMeta = const VerificationMeta(
    'hutOsmId',
  );
  @override
  late final GeneratedColumn<String> hutOsmId = GeneratedColumn<String>(
    'hut_osm_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hutNameMeta = const VerificationMeta(
    'hutName',
  );
  @override
  late final GeneratedColumn<String> hutName = GeneratedColumn<String>(
    'hut_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, clientId, atMs, hutOsmId, hutName];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'schnaps_log';
  @override
  VerificationContext validateIntegrity(
    Insertable<SchnapsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('client_id')) {
      context.handle(
        _clientIdMeta,
        clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('at_ms')) {
      context.handle(
        _atMsMeta,
        atMs.isAcceptableOrUnknown(data['at_ms']!, _atMsMeta),
      );
    } else if (isInserting) {
      context.missing(_atMsMeta);
    }
    if (data.containsKey('hut_osm_id')) {
      context.handle(
        _hutOsmIdMeta,
        hutOsmId.isAcceptableOrUnknown(data['hut_osm_id']!, _hutOsmIdMeta),
      );
    }
    if (data.containsKey('hut_name')) {
      context.handle(
        _hutNameMeta,
        hutName.isAcceptableOrUnknown(data['hut_name']!, _hutNameMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SchnapsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SchnapsRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      clientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_id'],
      )!,
      atMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}at_ms'],
      )!,
      hutOsmId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hut_osm_id'],
      ),
      hutName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hut_name'],
      ),
    );
  }

  @override
  $SchnapsLogTable createAlias(String alias) {
    return $SchnapsLogTable(attachedDatabase, alias);
  }
}

class SchnapsRow extends DataClass implements Insertable<SchnapsRow> {
  final int id;
  final String clientId;
  final int atMs;
  final String? hutOsmId;
  final String? hutName;
  const SchnapsRow({
    required this.id,
    required this.clientId,
    required this.atMs,
    this.hutOsmId,
    this.hutName,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['client_id'] = Variable<String>(clientId);
    map['at_ms'] = Variable<int>(atMs);
    if (!nullToAbsent || hutOsmId != null) {
      map['hut_osm_id'] = Variable<String>(hutOsmId);
    }
    if (!nullToAbsent || hutName != null) {
      map['hut_name'] = Variable<String>(hutName);
    }
    return map;
  }

  SchnapsLogCompanion toCompanion(bool nullToAbsent) {
    return SchnapsLogCompanion(
      id: Value(id),
      clientId: Value(clientId),
      atMs: Value(atMs),
      hutOsmId: hutOsmId == null && nullToAbsent
          ? const Value.absent()
          : Value(hutOsmId),
      hutName: hutName == null && nullToAbsent
          ? const Value.absent()
          : Value(hutName),
    );
  }

  factory SchnapsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SchnapsRow(
      id: serializer.fromJson<int>(json['id']),
      clientId: serializer.fromJson<String>(json['clientId']),
      atMs: serializer.fromJson<int>(json['atMs']),
      hutOsmId: serializer.fromJson<String?>(json['hutOsmId']),
      hutName: serializer.fromJson<String?>(json['hutName']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'clientId': serializer.toJson<String>(clientId),
      'atMs': serializer.toJson<int>(atMs),
      'hutOsmId': serializer.toJson<String?>(hutOsmId),
      'hutName': serializer.toJson<String?>(hutName),
    };
  }

  SchnapsRow copyWith({
    int? id,
    String? clientId,
    int? atMs,
    Value<String?> hutOsmId = const Value.absent(),
    Value<String?> hutName = const Value.absent(),
  }) => SchnapsRow(
    id: id ?? this.id,
    clientId: clientId ?? this.clientId,
    atMs: atMs ?? this.atMs,
    hutOsmId: hutOsmId.present ? hutOsmId.value : this.hutOsmId,
    hutName: hutName.present ? hutName.value : this.hutName,
  );
  SchnapsRow copyWithCompanion(SchnapsLogCompanion data) {
    return SchnapsRow(
      id: data.id.present ? data.id.value : this.id,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      atMs: data.atMs.present ? data.atMs.value : this.atMs,
      hutOsmId: data.hutOsmId.present ? data.hutOsmId.value : this.hutOsmId,
      hutName: data.hutName.present ? data.hutName.value : this.hutName,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SchnapsRow(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('atMs: $atMs, ')
          ..write('hutOsmId: $hutOsmId, ')
          ..write('hutName: $hutName')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, clientId, atMs, hutOsmId, hutName);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SchnapsRow &&
          other.id == this.id &&
          other.clientId == this.clientId &&
          other.atMs == this.atMs &&
          other.hutOsmId == this.hutOsmId &&
          other.hutName == this.hutName);
}

class SchnapsLogCompanion extends UpdateCompanion<SchnapsRow> {
  final Value<int> id;
  final Value<String> clientId;
  final Value<int> atMs;
  final Value<String?> hutOsmId;
  final Value<String?> hutName;
  const SchnapsLogCompanion({
    this.id = const Value.absent(),
    this.clientId = const Value.absent(),
    this.atMs = const Value.absent(),
    this.hutOsmId = const Value.absent(),
    this.hutName = const Value.absent(),
  });
  SchnapsLogCompanion.insert({
    this.id = const Value.absent(),
    required String clientId,
    required int atMs,
    this.hutOsmId = const Value.absent(),
    this.hutName = const Value.absent(),
  }) : clientId = Value(clientId),
       atMs = Value(atMs);
  static Insertable<SchnapsRow> custom({
    Expression<int>? id,
    Expression<String>? clientId,
    Expression<int>? atMs,
    Expression<String>? hutOsmId,
    Expression<String>? hutName,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clientId != null) 'client_id': clientId,
      if (atMs != null) 'at_ms': atMs,
      if (hutOsmId != null) 'hut_osm_id': hutOsmId,
      if (hutName != null) 'hut_name': hutName,
    });
  }

  SchnapsLogCompanion copyWith({
    Value<int>? id,
    Value<String>? clientId,
    Value<int>? atMs,
    Value<String?>? hutOsmId,
    Value<String?>? hutName,
  }) {
    return SchnapsLogCompanion(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      atMs: atMs ?? this.atMs,
      hutOsmId: hutOsmId ?? this.hutOsmId,
      hutName: hutName ?? this.hutName,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (atMs.present) {
      map['at_ms'] = Variable<int>(atMs.value);
    }
    if (hutOsmId.present) {
      map['hut_osm_id'] = Variable<String>(hutOsmId.value);
    }
    if (hutName.present) {
      map['hut_name'] = Variable<String>(hutName.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SchnapsLogCompanion(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('atMs: $atMs, ')
          ..write('hutOsmId: $hutOsmId, ')
          ..write('hutName: $hutName')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $RecordingsTable recordings = $RecordingsTable(this);
  late final $TrackPointsTable trackPoints = $TrackPointsTable(this);
  late final $RunsTable runs = $RunsTable(this);
  late final $OutboxTable outbox = $OutboxTable(this);
  late final $SyncedRunsTable syncedRuns = $SyncedRunsTable(this);
  late final $FriendsCacheTable friendsCache = $FriendsCacheTable(this);
  late final $SchnapsLogTable schnapsLog = $SchnapsLogTable(this);
  late final Index trackPointsRecordingTime = Index(
    'track_points_recording_time',
    'CREATE INDEX track_points_recording_time ON track_points (recording_id, time_ms)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    recordings,
    trackPoints,
    runs,
    outbox,
    syncedRuns,
    friendsCache,
    schnapsLog,
    trackPointsRecordingTime,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'recordings',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('track_points', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'recordings',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('runs', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$RecordingsTableCreateCompanionBuilder = RecordingsCompanion Function({
  Value<int> id,
  required String clientId,
  required String areaId,
  required int startedAtMs,
  Value<int?> endedAtMs,
  required String source,
});
typedef $$RecordingsTableUpdateCompanionBuilder = RecordingsCompanion Function({
  Value<int> id,
  Value<String> clientId,
  Value<String> areaId,
  Value<int> startedAtMs,
  Value<int?> endedAtMs,
  Value<String> source,
});

final class $$RecordingsTableReferences
    extends BaseReferences<_$AppDatabase, $RecordingsTable, Recording> {
  $$RecordingsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TrackPointsTable, List<TrackPointRow>>
  _trackPointsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.trackPoints,
    aliasName: 'recordings__id__track_points__recording_id',
  );

  $$TrackPointsTableProcessedTableManager get trackPointsRefs {
    final manager = $$TrackPointsTableTableManager(
      $_db,
      $_db.trackPoints,
    ).filter((f) => f.recordingId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_trackPointsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$RunsTable, List<Run>> _runsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.runs,
    aliasName: 'recordings__id__runs__recording_id',
  );

  $$RunsTableProcessedTableManager get runsRefs {
    final manager = $$RunsTableTableManager(
      $_db,
      $_db.runs,
    ).filter((f) => f.recordingId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_runsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RecordingsTableFilterComposer
    extends Composer<_$AppDatabase, $RecordingsTable> {
  $$RecordingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get areaId => $composableBuilder(
    column: $table.areaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endedAtMs => $composableBuilder(
    column: $table.endedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> trackPointsRefs(
    Expression<bool> Function($$TrackPointsTableFilterComposer f) f,
  ) {
    final $$TrackPointsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.trackPoints,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackPointsTableFilterComposer(
            $db: $db,
            $table: $db.trackPoints,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> runsRefs(
    Expression<bool> Function($$RunsTableFilterComposer f) f,
  ) {
    final $$RunsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.runs,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RunsTableFilterComposer(
            $db: $db,
            $table: $db.runs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecordingsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecordingsTable> {
  $$RecordingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get areaId => $composableBuilder(
    column: $table.areaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endedAtMs => $composableBuilder(
    column: $table.endedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecordingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecordingsTable> {
  $$RecordingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<String> get areaId =>
      $composableBuilder(column: $table.areaId, builder: (column) => column);

  GeneratedColumn<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get endedAtMs =>
      $composableBuilder(column: $table.endedAtMs, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  Expression<T> trackPointsRefs<T extends Object>(
    Expression<T> Function($$TrackPointsTableAnnotationComposer a) f,
  ) {
    final $$TrackPointsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.trackPoints,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackPointsTableAnnotationComposer(
            $db: $db,
            $table: $db.trackPoints,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> runsRefs<T extends Object>(
    Expression<T> Function($$RunsTableAnnotationComposer a) f,
  ) {
    final $$RunsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.runs,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RunsTableAnnotationComposer(
            $db: $db,
            $table: $db.runs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecordingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecordingsTable,
          Recording,
          $$RecordingsTableFilterComposer,
          $$RecordingsTableOrderingComposer,
          $$RecordingsTableAnnotationComposer,
          $$RecordingsTableCreateCompanionBuilder,
          $$RecordingsTableUpdateCompanionBuilder,
          (Recording, $$RecordingsTableReferences),
          Recording,
          PrefetchHooks Function({bool trackPointsRefs, bool runsRefs})
        > {
  $$RecordingsTableTableManager(_$AppDatabase db, $RecordingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> clientId = const Value.absent(),
                Value<String> areaId = const Value.absent(),
                Value<int> startedAtMs = const Value.absent(),
                Value<int?> endedAtMs = const Value.absent(),
                Value<String> source = const Value.absent(),
              }) => RecordingsCompanion(
                id: id,
                clientId: clientId,
                areaId: areaId,
                startedAtMs: startedAtMs,
                endedAtMs: endedAtMs,
                source: source,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String clientId,
                required String areaId,
                required int startedAtMs,
                Value<int?> endedAtMs = const Value.absent(),
                required String source,
              }) => RecordingsCompanion.insert(
                id: id,
                clientId: clientId,
                areaId: areaId,
                startedAtMs: startedAtMs,
                endedAtMs: endedAtMs,
                source: source,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecordingsTable, Recording>(table),
                  $$RecordingsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackPointsRefs = false, runsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (trackPointsRefs) db.trackPoints,
                if (runsRefs) db.runs,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (trackPointsRefs)
                    await $_getPrefetchedDataByColumns<
                      Recording,
                      $RecordingsTable,
                      TrackPointRow,
                      $TrackPointsTable
                    >(
                      currentTable: table,
                      referencedTable: $$RecordingsTableReferences
                          ._trackPointsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$RecordingsTableReferences(
                            db,
                            table,
                            p0,
                          ).trackPointsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'recording_id',
                      typedResults: items,
                    ),
                  if (runsRefs)
                    await $_getPrefetchedDataByColumns<
                      Recording,
                      $RecordingsTable,
                      Run,
                      $RunsTable
                    >(
                      currentTable: table,
                      referencedTable: $$RecordingsTableReferences
                          ._runsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$RecordingsTableReferences(db, table, p0).runsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'recording_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$RecordingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecordingsTable,
      Recording,
      $$RecordingsTableFilterComposer,
      $$RecordingsTableOrderingComposer,
      $$RecordingsTableAnnotationComposer,
      $$RecordingsTableCreateCompanionBuilder,
      $$RecordingsTableUpdateCompanionBuilder,
      (Recording, $$RecordingsTableReferences),
      Recording,
      PrefetchHooks Function({bool trackPointsRefs, bool runsRefs})
    >;
typedef $$TrackPointsTableCreateCompanionBuilder =
    TrackPointsCompanion Function({
      Value<int> id,
      required int recordingId,
      required int timeMs,
      required double lat,
      required double lon,
      Value<double?> gpsAlt,
      Value<double?> baroAlt,
      Value<double?> speed,
      Value<double?> accuracy,
      Value<String?> profile,
    });
typedef $$TrackPointsTableUpdateCompanionBuilder =
    TrackPointsCompanion Function({
      Value<int> id,
      Value<int> recordingId,
      Value<int> timeMs,
      Value<double> lat,
      Value<double> lon,
      Value<double?> gpsAlt,
      Value<double?> baroAlt,
      Value<double?> speed,
      Value<double?> accuracy,
      Value<String?> profile,
    });

final class $$TrackPointsTableReferences
    extends BaseReferences<_$AppDatabase, $TrackPointsTable, TrackPointRow> {
  $$TrackPointsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RecordingsTable _recordingIdTable(_$AppDatabase db) =>
      db.recordings.createAlias('track_points__recording_id__recordings__id');

  $$RecordingsTableProcessedTableManager get recordingId {
    final $_column = $_itemColumn<int>('recording_id')!;

    final manager = $$RecordingsTableTableManager(
      $_db,
      $_db.recordings,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TrackPointsTableFilterComposer
    extends Composer<_$AppDatabase, $TrackPointsTable> {
  $$TrackPointsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timeMs => $composableBuilder(
    column: $table.timeMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get gpsAlt => $composableBuilder(
    column: $table.gpsAlt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get baroAlt => $composableBuilder(
    column: $table.baroAlt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get speed => $composableBuilder(
    column: $table.speed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracy => $composableBuilder(
    column: $table.accuracy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get profile => $composableBuilder(
    column: $table.profile,
    builder: (column) => ColumnFilters(column),
  );

  $$RecordingsTableFilterComposer get recordingId {
    final $$RecordingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableFilterComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackPointsTableOrderingComposer
    extends Composer<_$AppDatabase, $TrackPointsTable> {
  $$TrackPointsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timeMs => $composableBuilder(
    column: $table.timeMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get gpsAlt => $composableBuilder(
    column: $table.gpsAlt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get baroAlt => $composableBuilder(
    column: $table.baroAlt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get speed => $composableBuilder(
    column: $table.speed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracy => $composableBuilder(
    column: $table.accuracy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get profile => $composableBuilder(
    column: $table.profile,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecordingsTableOrderingComposer get recordingId {
    final $$RecordingsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableOrderingComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackPointsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrackPointsTable> {
  $$TrackPointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get timeMs =>
      $composableBuilder(column: $table.timeMs, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lon =>
      $composableBuilder(column: $table.lon, builder: (column) => column);

  GeneratedColumn<double> get gpsAlt =>
      $composableBuilder(column: $table.gpsAlt, builder: (column) => column);

  GeneratedColumn<double> get baroAlt =>
      $composableBuilder(column: $table.baroAlt, builder: (column) => column);

  GeneratedColumn<double> get speed =>
      $composableBuilder(column: $table.speed, builder: (column) => column);

  GeneratedColumn<double> get accuracy =>
      $composableBuilder(column: $table.accuracy, builder: (column) => column);

  GeneratedColumn<String> get profile =>
      $composableBuilder(column: $table.profile, builder: (column) => column);

  $$RecordingsTableAnnotationComposer get recordingId {
    final $$RecordingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableAnnotationComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackPointsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TrackPointsTable,
          TrackPointRow,
          $$TrackPointsTableFilterComposer,
          $$TrackPointsTableOrderingComposer,
          $$TrackPointsTableAnnotationComposer,
          $$TrackPointsTableCreateCompanionBuilder,
          $$TrackPointsTableUpdateCompanionBuilder,
          (TrackPointRow, $$TrackPointsTableReferences),
          TrackPointRow,
          PrefetchHooks Function({bool recordingId})
        > {
  $$TrackPointsTableTableManager(_$AppDatabase db, $TrackPointsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackPointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrackPointsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrackPointsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> recordingId = const Value.absent(),
                Value<int> timeMs = const Value.absent(),
                Value<double> lat = const Value.absent(),
                Value<double> lon = const Value.absent(),
                Value<double?> gpsAlt = const Value.absent(),
                Value<double?> baroAlt = const Value.absent(),
                Value<double?> speed = const Value.absent(),
                Value<double?> accuracy = const Value.absent(),
                Value<String?> profile = const Value.absent(),
              }) => TrackPointsCompanion(
                id: id,
                recordingId: recordingId,
                timeMs: timeMs,
                lat: lat,
                lon: lon,
                gpsAlt: gpsAlt,
                baroAlt: baroAlt,
                speed: speed,
                accuracy: accuracy,
                profile: profile,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int recordingId,
                required int timeMs,
                required double lat,
                required double lon,
                Value<double?> gpsAlt = const Value.absent(),
                Value<double?> baroAlt = const Value.absent(),
                Value<double?> speed = const Value.absent(),
                Value<double?> accuracy = const Value.absent(),
                Value<String?> profile = const Value.absent(),
              }) => TrackPointsCompanion.insert(
                id: id,
                recordingId: recordingId,
                timeMs: timeMs,
                lat: lat,
                lon: lon,
                gpsAlt: gpsAlt,
                baroAlt: baroAlt,
                speed: speed,
                accuracy: accuracy,
                profile: profile,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TrackPointsTable, TrackPointRow>(table),
                  $$TrackPointsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({recordingId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (recordingId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.recordingId,
                        referencedTable: $$TrackPointsTableReferences
                            ._recordingIdTable(db),
                        referencedColumn: $$TrackPointsTableReferences
                            ._recordingIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$TrackPointsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TrackPointsTable,
      TrackPointRow,
      $$TrackPointsTableFilterComposer,
      $$TrackPointsTableOrderingComposer,
      $$TrackPointsTableAnnotationComposer,
      $$TrackPointsTableCreateCompanionBuilder,
      $$TrackPointsTableUpdateCompanionBuilder,
      (TrackPointRow, $$TrackPointsTableReferences),
      TrackPointRow,
      PrefetchHooks Function({bool recordingId})
    >;
typedef $$RunsTableCreateCompanionBuilder = RunsCompanion Function({
  Value<int> id,
  required String clientId,
  required int recordingId,
  required int startedAtMs,
  required int endedAtMs,
  Value<String?> piste,
  Value<String?> pisteClass,
  required double distanceM,
  required double verticalM,
  required double topSpeedKmh,
});
typedef $$RunsTableUpdateCompanionBuilder = RunsCompanion Function({
  Value<int> id,
  Value<String> clientId,
  Value<int> recordingId,
  Value<int> startedAtMs,
  Value<int> endedAtMs,
  Value<String?> piste,
  Value<String?> pisteClass,
  Value<double> distanceM,
  Value<double> verticalM,
  Value<double> topSpeedKmh,
});

final class $$RunsTableReferences
    extends BaseReferences<_$AppDatabase, $RunsTable, Run> {
  $$RunsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RecordingsTable _recordingIdTable(_$AppDatabase db) =>
      db.recordings.createAlias('runs__recording_id__recordings__id');

  $$RecordingsTableProcessedTableManager get recordingId {
    final $_column = $_itemColumn<int>('recording_id')!;

    final manager = $$RecordingsTableTableManager(
      $_db,
      $_db.recordings,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$RunsTableFilterComposer extends Composer<_$AppDatabase, $RunsTable> {
  $$RunsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endedAtMs => $composableBuilder(
    column: $table.endedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get piste => $composableBuilder(
    column: $table.piste,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pisteClass => $composableBuilder(
    column: $table.pisteClass,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get verticalM => $composableBuilder(
    column: $table.verticalM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get topSpeedKmh => $composableBuilder(
    column: $table.topSpeedKmh,
    builder: (column) => ColumnFilters(column),
  );

  $$RecordingsTableFilterComposer get recordingId {
    final $$RecordingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableFilterComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RunsTableOrderingComposer extends Composer<_$AppDatabase, $RunsTable> {
  $$RunsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endedAtMs => $composableBuilder(
    column: $table.endedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get piste => $composableBuilder(
    column: $table.piste,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pisteClass => $composableBuilder(
    column: $table.pisteClass,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get verticalM => $composableBuilder(
    column: $table.verticalM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get topSpeedKmh => $composableBuilder(
    column: $table.topSpeedKmh,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecordingsTableOrderingComposer get recordingId {
    final $$RecordingsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableOrderingComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RunsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RunsTable> {
  $$RunsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get endedAtMs =>
      $composableBuilder(column: $table.endedAtMs, builder: (column) => column);

  GeneratedColumn<String> get piste =>
      $composableBuilder(column: $table.piste, builder: (column) => column);

  GeneratedColumn<String> get pisteClass => $composableBuilder(
    column: $table.pisteClass,
    builder: (column) => column,
  );

  GeneratedColumn<double> get distanceM =>
      $composableBuilder(column: $table.distanceM, builder: (column) => column);

  GeneratedColumn<double> get verticalM =>
      $composableBuilder(column: $table.verticalM, builder: (column) => column);

  GeneratedColumn<double> get topSpeedKmh => $composableBuilder(
    column: $table.topSpeedKmh,
    builder: (column) => column,
  );

  $$RecordingsTableAnnotationComposer get recordingId {
    final $$RecordingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableAnnotationComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RunsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RunsTable,
          Run,
          $$RunsTableFilterComposer,
          $$RunsTableOrderingComposer,
          $$RunsTableAnnotationComposer,
          $$RunsTableCreateCompanionBuilder,
          $$RunsTableUpdateCompanionBuilder,
          (Run, $$RunsTableReferences),
          Run,
          PrefetchHooks Function({bool recordingId})
        > {
  $$RunsTableTableManager(_$AppDatabase db, $RunsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RunsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RunsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RunsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> clientId = const Value.absent(),
                Value<int> recordingId = const Value.absent(),
                Value<int> startedAtMs = const Value.absent(),
                Value<int> endedAtMs = const Value.absent(),
                Value<String?> piste = const Value.absent(),
                Value<String?> pisteClass = const Value.absent(),
                Value<double> distanceM = const Value.absent(),
                Value<double> verticalM = const Value.absent(),
                Value<double> topSpeedKmh = const Value.absent(),
              }) => RunsCompanion(
                id: id,
                clientId: clientId,
                recordingId: recordingId,
                startedAtMs: startedAtMs,
                endedAtMs: endedAtMs,
                piste: piste,
                pisteClass: pisteClass,
                distanceM: distanceM,
                verticalM: verticalM,
                topSpeedKmh: topSpeedKmh,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String clientId,
                required int recordingId,
                required int startedAtMs,
                required int endedAtMs,
                Value<String?> piste = const Value.absent(),
                Value<String?> pisteClass = const Value.absent(),
                required double distanceM,
                required double verticalM,
                required double topSpeedKmh,
              }) => RunsCompanion.insert(
                id: id,
                clientId: clientId,
                recordingId: recordingId,
                startedAtMs: startedAtMs,
                endedAtMs: endedAtMs,
                piste: piste,
                pisteClass: pisteClass,
                distanceM: distanceM,
                verticalM: verticalM,
                topSpeedKmh: topSpeedKmh,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RunsTable, Run>(table),
                  $$RunsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({recordingId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (recordingId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.recordingId,
                        referencedTable: $$RunsTableReferences
                            ._recordingIdTable(db),
                        referencedColumn: $$RunsTableReferences
                            ._recordingIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$RunsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RunsTable,
      Run,
      $$RunsTableFilterComposer,
      $$RunsTableOrderingComposer,
      $$RunsTableAnnotationComposer,
      $$RunsTableCreateCompanionBuilder,
      $$RunsTableUpdateCompanionBuilder,
      (Run, $$RunsTableReferences),
      Run,
      PrefetchHooks Function({bool recordingId})
    >;
typedef $$OutboxTableCreateCompanionBuilder = OutboxCompanion Function({
  Value<int> id,
  required String kind,
  required String key,
  required String payload,
  Value<int> attempts,
  required int createdAtMs,
});
typedef $$OutboxTableUpdateCompanionBuilder = OutboxCompanion Function({
  Value<int> id,
  Value<String> kind,
  Value<String> key,
  Value<String> payload,
  Value<int> attempts,
  Value<int> createdAtMs,
});

class $$OutboxTableFilterComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );
}

class $$OutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OutboxTable,
          OutboxItem,
          $$OutboxTableFilterComposer,
          $$OutboxTableOrderingComposer,
          $$OutboxTableAnnotationComposer,
          $$OutboxTableCreateCompanionBuilder,
          $$OutboxTableUpdateCompanionBuilder,
          (OutboxItem, BaseReferences<_$AppDatabase, $OutboxTable, OutboxItem>),
          OutboxItem,
          PrefetchHooks Function()
        > {
  $$OutboxTableTableManager(_$AppDatabase db, $OutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
              }) => OutboxCompanion(
                id: id,
                kind: kind,
                key: key,
                payload: payload,
                attempts: attempts,
                createdAtMs: createdAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String kind,
                required String key,
                required String payload,
                Value<int> attempts = const Value.absent(),
                required int createdAtMs,
              }) => OutboxCompanion.insert(
                id: id,
                kind: kind,
                key: key,
                payload: payload,
                attempts: attempts,
                createdAtMs: createdAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OutboxTable, OutboxItem>(table),
                  BaseReferences<_$AppDatabase, $OutboxTable, OutboxItem>(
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

typedef $$OutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OutboxTable,
      OutboxItem,
      $$OutboxTableFilterComposer,
      $$OutboxTableOrderingComposer,
      $$OutboxTableAnnotationComposer,
      $$OutboxTableCreateCompanionBuilder,
      $$OutboxTableUpdateCompanionBuilder,
      (OutboxItem, BaseReferences<_$AppDatabase, $OutboxTable, OutboxItem>),
      OutboxItem,
      PrefetchHooks Function()
    >;
typedef $$SyncedRunsTableCreateCompanionBuilder = SyncedRunsCompanion Function({
  required String clientId,
  required int recordingId,
  required String payload,
  Value<int> rowid,
});
typedef $$SyncedRunsTableUpdateCompanionBuilder = SyncedRunsCompanion Function({
  Value<String> clientId,
  Value<int> recordingId,
  Value<String> payload,
  Value<int> rowid,
});

class $$SyncedRunsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncedRunsTable> {
  $$SyncedRunsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get recordingId => $composableBuilder(
    column: $table.recordingId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncedRunsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncedRunsTable> {
  $$SyncedRunsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get recordingId => $composableBuilder(
    column: $table.recordingId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncedRunsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncedRunsTable> {
  $$SyncedRunsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<int> get recordingId => $composableBuilder(
    column: $table.recordingId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$SyncedRunsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncedRunsTable,
          SyncedRun,
          $$SyncedRunsTableFilterComposer,
          $$SyncedRunsTableOrderingComposer,
          $$SyncedRunsTableAnnotationComposer,
          $$SyncedRunsTableCreateCompanionBuilder,
          $$SyncedRunsTableUpdateCompanionBuilder,
          (
            SyncedRun,
            BaseReferences<_$AppDatabase, $SyncedRunsTable, SyncedRun>,
          ),
          SyncedRun,
          PrefetchHooks Function()
        > {
  $$SyncedRunsTableTableManager(_$AppDatabase db, $SyncedRunsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncedRunsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncedRunsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncedRunsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> clientId = const Value.absent(),
                Value<int> recordingId = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncedRunsCompanion(
                clientId: clientId,
                recordingId: recordingId,
                payload: payload,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String clientId,
                required int recordingId,
                required String payload,
                Value<int> rowid = const Value.absent(),
              }) => SyncedRunsCompanion.insert(
                clientId: clientId,
                recordingId: recordingId,
                payload: payload,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncedRunsTable, SyncedRun>(table),
                  BaseReferences<_$AppDatabase, $SyncedRunsTable, SyncedRun>(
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

typedef $$SyncedRunsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncedRunsTable,
      SyncedRun,
      $$SyncedRunsTableFilterComposer,
      $$SyncedRunsTableOrderingComposer,
      $$SyncedRunsTableAnnotationComposer,
      $$SyncedRunsTableCreateCompanionBuilder,
      $$SyncedRunsTableUpdateCompanionBuilder,
      (SyncedRun, BaseReferences<_$AppDatabase, $SyncedRunsTable, SyncedRun>),
      SyncedRun,
      PrefetchHooks Function()
    >;
typedef $$FriendsCacheTableCreateCompanionBuilder =
    FriendsCacheCompanion Function({
      required String userId,
      required String groupId,
      required String name,
      required String color,
      Value<double?> lat,
      Value<double?> lon,
      Value<String?> status,
      Value<double?> speedKmh,
      Value<int?> recordedAtMs,
      Value<int> rowid,
    });
typedef $$FriendsCacheTableUpdateCompanionBuilder =
    FriendsCacheCompanion Function({
      Value<String> userId,
      Value<String> groupId,
      Value<String> name,
      Value<String> color,
      Value<double?> lat,
      Value<double?> lon,
      Value<String?> status,
      Value<double?> speedKmh,
      Value<int?> recordedAtMs,
      Value<int> rowid,
    });

class $$FriendsCacheTableFilterComposer
    extends Composer<_$AppDatabase, $FriendsCacheTable> {
  $$FriendsCacheTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get groupId => $composableBuilder(
    column: $table.groupId,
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

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get speedKmh => $composableBuilder(
    column: $table.speedKmh,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get recordedAtMs => $composableBuilder(
    column: $table.recordedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FriendsCacheTableOrderingComposer
    extends Composer<_$AppDatabase, $FriendsCacheTable> {
  $$FriendsCacheTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get groupId => $composableBuilder(
    column: $table.groupId,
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

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get speedKmh => $composableBuilder(
    column: $table.speedKmh,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get recordedAtMs => $composableBuilder(
    column: $table.recordedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FriendsCacheTableAnnotationComposer
    extends Composer<_$AppDatabase, $FriendsCacheTable> {
  $$FriendsCacheTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lon =>
      $composableBuilder(column: $table.lon, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<double> get speedKmh =>
      $composableBuilder(column: $table.speedKmh, builder: (column) => column);

  GeneratedColumn<int> get recordedAtMs => $composableBuilder(
    column: $table.recordedAtMs,
    builder: (column) => column,
  );
}

class $$FriendsCacheTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FriendsCacheTable,
          FriendRow,
          $$FriendsCacheTableFilterComposer,
          $$FriendsCacheTableOrderingComposer,
          $$FriendsCacheTableAnnotationComposer,
          $$FriendsCacheTableCreateCompanionBuilder,
          $$FriendsCacheTableUpdateCompanionBuilder,
          (
            FriendRow,
            BaseReferences<_$AppDatabase, $FriendsCacheTable, FriendRow>,
          ),
          FriendRow,
          PrefetchHooks Function()
        > {
  $$FriendsCacheTableTableManager(_$AppDatabase db, $FriendsCacheTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FriendsCacheTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FriendsCacheTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FriendsCacheTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> groupId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> color = const Value.absent(),
                Value<double?> lat = const Value.absent(),
                Value<double?> lon = const Value.absent(),
                Value<String?> status = const Value.absent(),
                Value<double?> speedKmh = const Value.absent(),
                Value<int?> recordedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FriendsCacheCompanion(
                userId: userId,
                groupId: groupId,
                name: name,
                color: color,
                lat: lat,
                lon: lon,
                status: status,
                speedKmh: speedKmh,
                recordedAtMs: recordedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String groupId,
                required String name,
                required String color,
                Value<double?> lat = const Value.absent(),
                Value<double?> lon = const Value.absent(),
                Value<String?> status = const Value.absent(),
                Value<double?> speedKmh = const Value.absent(),
                Value<int?> recordedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FriendsCacheCompanion.insert(
                userId: userId,
                groupId: groupId,
                name: name,
                color: color,
                lat: lat,
                lon: lon,
                status: status,
                speedKmh: speedKmh,
                recordedAtMs: recordedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FriendsCacheTable, FriendRow>(table),
                  BaseReferences<_$AppDatabase, $FriendsCacheTable, FriendRow>(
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

typedef $$FriendsCacheTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FriendsCacheTable,
      FriendRow,
      $$FriendsCacheTableFilterComposer,
      $$FriendsCacheTableOrderingComposer,
      $$FriendsCacheTableAnnotationComposer,
      $$FriendsCacheTableCreateCompanionBuilder,
      $$FriendsCacheTableUpdateCompanionBuilder,
      (FriendRow, BaseReferences<_$AppDatabase, $FriendsCacheTable, FriendRow>),
      FriendRow,
      PrefetchHooks Function()
    >;
typedef $$SchnapsLogTableCreateCompanionBuilder = SchnapsLogCompanion Function({
  Value<int> id,
  required String clientId,
  required int atMs,
  Value<String?> hutOsmId,
  Value<String?> hutName,
});
typedef $$SchnapsLogTableUpdateCompanionBuilder = SchnapsLogCompanion Function({
  Value<int> id,
  Value<String> clientId,
  Value<int> atMs,
  Value<String?> hutOsmId,
  Value<String?> hutName,
});

class $$SchnapsLogTableFilterComposer
    extends Composer<_$AppDatabase, $SchnapsLogTable> {
  $$SchnapsLogTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get atMs => $composableBuilder(
    column: $table.atMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hutOsmId => $composableBuilder(
    column: $table.hutOsmId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hutName => $composableBuilder(
    column: $table.hutName,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SchnapsLogTableOrderingComposer
    extends Composer<_$AppDatabase, $SchnapsLogTable> {
  $$SchnapsLogTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get atMs => $composableBuilder(
    column: $table.atMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hutOsmId => $composableBuilder(
    column: $table.hutOsmId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hutName => $composableBuilder(
    column: $table.hutName,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SchnapsLogTableAnnotationComposer
    extends Composer<_$AppDatabase, $SchnapsLogTable> {
  $$SchnapsLogTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<int> get atMs =>
      $composableBuilder(column: $table.atMs, builder: (column) => column);

  GeneratedColumn<String> get hutOsmId =>
      $composableBuilder(column: $table.hutOsmId, builder: (column) => column);

  GeneratedColumn<String> get hutName =>
      $composableBuilder(column: $table.hutName, builder: (column) => column);
}

class $$SchnapsLogTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SchnapsLogTable,
          SchnapsRow,
          $$SchnapsLogTableFilterComposer,
          $$SchnapsLogTableOrderingComposer,
          $$SchnapsLogTableAnnotationComposer,
          $$SchnapsLogTableCreateCompanionBuilder,
          $$SchnapsLogTableUpdateCompanionBuilder,
          (
            SchnapsRow,
            BaseReferences<_$AppDatabase, $SchnapsLogTable, SchnapsRow>,
          ),
          SchnapsRow,
          PrefetchHooks Function()
        > {
  $$SchnapsLogTableTableManager(_$AppDatabase db, $SchnapsLogTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SchnapsLogTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SchnapsLogTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SchnapsLogTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> clientId = const Value.absent(),
                Value<int> atMs = const Value.absent(),
                Value<String?> hutOsmId = const Value.absent(),
                Value<String?> hutName = const Value.absent(),
              }) => SchnapsLogCompanion(
                id: id,
                clientId: clientId,
                atMs: atMs,
                hutOsmId: hutOsmId,
                hutName: hutName,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String clientId,
                required int atMs,
                Value<String?> hutOsmId = const Value.absent(),
                Value<String?> hutName = const Value.absent(),
              }) => SchnapsLogCompanion.insert(
                id: id,
                clientId: clientId,
                atMs: atMs,
                hutOsmId: hutOsmId,
                hutName: hutName,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SchnapsLogTable, SchnapsRow>(table),
                  BaseReferences<_$AppDatabase, $SchnapsLogTable, SchnapsRow>(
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

typedef $$SchnapsLogTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SchnapsLogTable,
      SchnapsRow,
      $$SchnapsLogTableFilterComposer,
      $$SchnapsLogTableOrderingComposer,
      $$SchnapsLogTableAnnotationComposer,
      $$SchnapsLogTableCreateCompanionBuilder,
      $$SchnapsLogTableUpdateCompanionBuilder,
      (SchnapsRow, BaseReferences<_$AppDatabase, $SchnapsLogTable, SchnapsRow>),
      SchnapsRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$RecordingsTableTableManager get recordings =>
      $$RecordingsTableTableManager(_db, _db.recordings);
  $$TrackPointsTableTableManager get trackPoints =>
      $$TrackPointsTableTableManager(_db, _db.trackPoints);
  $$RunsTableTableManager get runs => $$RunsTableTableManager(_db, _db.runs);
  $$OutboxTableTableManager get outbox =>
      $$OutboxTableTableManager(_db, _db.outbox);
  $$SyncedRunsTableTableManager get syncedRuns =>
      $$SyncedRunsTableTableManager(_db, _db.syncedRuns);
  $$FriendsCacheTableTableManager get friendsCache =>
      $$FriendsCacheTableTableManager(_db, _db.friendsCache);
  $$SchnapsLogTableTableManager get schnapsLog =>
      $$SchnapsLogTableTableManager(_db, _db.schnapsLog);
}
