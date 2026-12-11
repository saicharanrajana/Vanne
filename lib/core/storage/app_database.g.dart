// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $FavoriteWallpapersTable extends FavoriteWallpapers
    with TableInfo<$FavoriteWallpapersTable, FavoriteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FavoriteWallpapersTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _wallpaperIdMeta = const VerificationMeta(
    'wallpaperId',
  );
  @override
  late final GeneratedColumn<String> wallpaperId = GeneratedColumn<String>(
    'wallpaper_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _pageUrlMeta = const VerificationMeta(
    'pageUrl',
  );
  @override
  late final GeneratedColumn<String> pageUrl = GeneratedColumn<String>(
    'page_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _imageUrlMeta = const VerificationMeta(
    'imageUrl',
  );
  @override
  late final GeneratedColumn<String> imageUrl = GeneratedColumn<String>(
    'image_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _thumbnailUrlMeta = const VerificationMeta(
    'thumbnailUrl',
  );
  @override
  late final GeneratedColumn<String> thumbnailUrl = GeneratedColumn<String>(
    'thumbnail_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<int> width = GeneratedColumn<int>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<int> height = GeneratedColumn<int>(
    'height',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resolutionMeta = const VerificationMeta(
    'resolution',
  );
  @override
  late final GeneratedColumn<String> resolution = GeneratedColumn<String>(
    'resolution',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ratioMeta = const VerificationMeta('ratio');
  @override
  late final GeneratedColumn<String> ratio = GeneratedColumn<String>(
    'ratio',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileSizeBytesMeta = const VerificationMeta(
    'fileSizeBytes',
  );
  @override
  late final GeneratedColumn<int> fileSizeBytes = GeneratedColumn<int>(
    'file_size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileTypeMeta = const VerificationMeta(
    'fileType',
  );
  @override
  late final GeneratedColumn<String> fileType = GeneratedColumn<String>(
    'file_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMicrosMeta = const VerificationMeta(
    'createdAtMicros',
  );
  @override
  late final GeneratedColumn<int> createdAtMicros = GeneratedColumn<int>(
    'created_at_micros',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    seq,
    wallpaperId,
    pageUrl,
    imageUrl,
    thumbnailUrl,
    width,
    height,
    resolution,
    ratio,
    fileSizeBytes,
    fileType,
    createdAtMicros,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favorite_wallpapers';
  @override
  VerificationContext validateIntegrity(
    Insertable<FavoriteRow> instance, {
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
    if (data.containsKey('wallpaper_id')) {
      context.handle(
        _wallpaperIdMeta,
        wallpaperId.isAcceptableOrUnknown(
          data['wallpaper_id']!,
          _wallpaperIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_wallpaperIdMeta);
    }
    if (data.containsKey('page_url')) {
      context.handle(
        _pageUrlMeta,
        pageUrl.isAcceptableOrUnknown(data['page_url']!, _pageUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_pageUrlMeta);
    }
    if (data.containsKey('image_url')) {
      context.handle(
        _imageUrlMeta,
        imageUrl.isAcceptableOrUnknown(data['image_url']!, _imageUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_imageUrlMeta);
    }
    if (data.containsKey('thumbnail_url')) {
      context.handle(
        _thumbnailUrlMeta,
        thumbnailUrl.isAcceptableOrUnknown(
          data['thumbnail_url']!,
          _thumbnailUrlMeta,
        ),
      );
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    } else if (isInserting) {
      context.missing(_heightMeta);
    }
    if (data.containsKey('resolution')) {
      context.handle(
        _resolutionMeta,
        resolution.isAcceptableOrUnknown(data['resolution']!, _resolutionMeta),
      );
    } else if (isInserting) {
      context.missing(_resolutionMeta);
    }
    if (data.containsKey('ratio')) {
      context.handle(
        _ratioMeta,
        ratio.isAcceptableOrUnknown(data['ratio']!, _ratioMeta),
      );
    } else if (isInserting) {
      context.missing(_ratioMeta);
    }
    if (data.containsKey('file_size_bytes')) {
      context.handle(
        _fileSizeBytesMeta,
        fileSizeBytes.isAcceptableOrUnknown(
          data['file_size_bytes']!,
          _fileSizeBytesMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fileSizeBytesMeta);
    }
    if (data.containsKey('file_type')) {
      context.handle(
        _fileTypeMeta,
        fileType.isAcceptableOrUnknown(data['file_type']!, _fileTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_fileTypeMeta);
    }
    if (data.containsKey('created_at_micros')) {
      context.handle(
        _createdAtMicrosMeta,
        createdAtMicros.isAcceptableOrUnknown(
          data['created_at_micros']!,
          _createdAtMicrosMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {seq};
  @override
  FavoriteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FavoriteRow(
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      wallpaperId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wallpaper_id'],
      )!,
      pageUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}page_url'],
      )!,
      imageUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_url'],
      )!,
      thumbnailUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thumbnail_url'],
      ),
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}width'],
      )!,
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}height'],
      )!,
      resolution: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resolution'],
      )!,
      ratio: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ratio'],
      )!,
      fileSizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}file_size_bytes'],
      )!,
      fileType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_type'],
      )!,
      createdAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_micros'],
      ),
    );
  }

  @override
  $FavoriteWallpapersTable createAlias(String alias) {
    return $FavoriteWallpapersTable(attachedDatabase, alias);
  }
}

class FavoriteRow extends DataClass implements Insertable<FavoriteRow> {
  final int seq;
  final String wallpaperId;
  final String pageUrl;
  final String imageUrl;
  final String? thumbnailUrl;
  final int width;
  final int height;
  final String resolution;
  final String ratio;
  final int fileSizeBytes;
  final String fileType;
  final int? createdAtMicros;
  const FavoriteRow({
    required this.seq,
    required this.wallpaperId,
    required this.pageUrl,
    required this.imageUrl,
    this.thumbnailUrl,
    required this.width,
    required this.height,
    required this.resolution,
    required this.ratio,
    required this.fileSizeBytes,
    required this.fileType,
    this.createdAtMicros,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['seq'] = Variable<int>(seq);
    map['wallpaper_id'] = Variable<String>(wallpaperId);
    map['page_url'] = Variable<String>(pageUrl);
    map['image_url'] = Variable<String>(imageUrl);
    if (!nullToAbsent || thumbnailUrl != null) {
      map['thumbnail_url'] = Variable<String>(thumbnailUrl);
    }
    map['width'] = Variable<int>(width);
    map['height'] = Variable<int>(height);
    map['resolution'] = Variable<String>(resolution);
    map['ratio'] = Variable<String>(ratio);
    map['file_size_bytes'] = Variable<int>(fileSizeBytes);
    map['file_type'] = Variable<String>(fileType);
    if (!nullToAbsent || createdAtMicros != null) {
      map['created_at_micros'] = Variable<int>(createdAtMicros);
    }
    return map;
  }

  FavoriteWallpapersCompanion toCompanion(bool nullToAbsent) {
    return FavoriteWallpapersCompanion(
      seq: Value(seq),
      wallpaperId: Value(wallpaperId),
      pageUrl: Value(pageUrl),
      imageUrl: Value(imageUrl),
      thumbnailUrl: thumbnailUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbnailUrl),
      width: Value(width),
      height: Value(height),
      resolution: Value(resolution),
      ratio: Value(ratio),
      fileSizeBytes: Value(fileSizeBytes),
      fileType: Value(fileType),
      createdAtMicros: createdAtMicros == null && nullToAbsent
          ? const Value.absent()
          : Value(createdAtMicros),
    );
  }

  factory FavoriteRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FavoriteRow(
      seq: serializer.fromJson<int>(json['seq']),
      wallpaperId: serializer.fromJson<String>(json['wallpaperId']),
      pageUrl: serializer.fromJson<String>(json['pageUrl']),
      imageUrl: serializer.fromJson<String>(json['imageUrl']),
      thumbnailUrl: serializer.fromJson<String?>(json['thumbnailUrl']),
      width: serializer.fromJson<int>(json['width']),
      height: serializer.fromJson<int>(json['height']),
      resolution: serializer.fromJson<String>(json['resolution']),
      ratio: serializer.fromJson<String>(json['ratio']),
      fileSizeBytes: serializer.fromJson<int>(json['fileSizeBytes']),
      fileType: serializer.fromJson<String>(json['fileType']),
      createdAtMicros: serializer.fromJson<int?>(json['createdAtMicros']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'seq': serializer.toJson<int>(seq),
      'wallpaperId': serializer.toJson<String>(wallpaperId),
      'pageUrl': serializer.toJson<String>(pageUrl),
      'imageUrl': serializer.toJson<String>(imageUrl),
      'thumbnailUrl': serializer.toJson<String?>(thumbnailUrl),
      'width': serializer.toJson<int>(width),
      'height': serializer.toJson<int>(height),
      'resolution': serializer.toJson<String>(resolution),
      'ratio': serializer.toJson<String>(ratio),
      'fileSizeBytes': serializer.toJson<int>(fileSizeBytes),
      'fileType': serializer.toJson<String>(fileType),
      'createdAtMicros': serializer.toJson<int?>(createdAtMicros),
    };
  }

  FavoriteRow copyWith({
    int? seq,
    String? wallpaperId,
    String? pageUrl,
    String? imageUrl,
    Value<String?> thumbnailUrl = const Value.absent(),
    int? width,
    int? height,
    String? resolution,
    String? ratio,
    int? fileSizeBytes,
    String? fileType,
    Value<int?> createdAtMicros = const Value.absent(),
  }) => FavoriteRow(
    seq: seq ?? this.seq,
    wallpaperId: wallpaperId ?? this.wallpaperId,
    pageUrl: pageUrl ?? this.pageUrl,
    imageUrl: imageUrl ?? this.imageUrl,
    thumbnailUrl: thumbnailUrl.present ? thumbnailUrl.value : this.thumbnailUrl,
    width: width ?? this.width,
    height: height ?? this.height,
    resolution: resolution ?? this.resolution,
    ratio: ratio ?? this.ratio,
    fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
    fileType: fileType ?? this.fileType,
    createdAtMicros: createdAtMicros.present
        ? createdAtMicros.value
        : this.createdAtMicros,
  );
  FavoriteRow copyWithCompanion(FavoriteWallpapersCompanion data) {
    return FavoriteRow(
      seq: data.seq.present ? data.seq.value : this.seq,
      wallpaperId: data.wallpaperId.present
          ? data.wallpaperId.value
          : this.wallpaperId,
      pageUrl: data.pageUrl.present ? data.pageUrl.value : this.pageUrl,
      imageUrl: data.imageUrl.present ? data.imageUrl.value : this.imageUrl,
      thumbnailUrl: data.thumbnailUrl.present
          ? data.thumbnailUrl.value
          : this.thumbnailUrl,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      resolution: data.resolution.present
          ? data.resolution.value
          : this.resolution,
      ratio: data.ratio.present ? data.ratio.value : this.ratio,
      fileSizeBytes: data.fileSizeBytes.present
          ? data.fileSizeBytes.value
          : this.fileSizeBytes,
      fileType: data.fileType.present ? data.fileType.value : this.fileType,
      createdAtMicros: data.createdAtMicros.present
          ? data.createdAtMicros.value
          : this.createdAtMicros,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FavoriteRow(')
          ..write('seq: $seq, ')
          ..write('wallpaperId: $wallpaperId, ')
          ..write('pageUrl: $pageUrl, ')
          ..write('imageUrl: $imageUrl, ')
          ..write('thumbnailUrl: $thumbnailUrl, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('resolution: $resolution, ')
          ..write('ratio: $ratio, ')
          ..write('fileSizeBytes: $fileSizeBytes, ')
          ..write('fileType: $fileType, ')
          ..write('createdAtMicros: $createdAtMicros')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    seq,
    wallpaperId,
    pageUrl,
    imageUrl,
    thumbnailUrl,
    width,
    height,
    resolution,
    ratio,
    fileSizeBytes,
    fileType,
    createdAtMicros,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FavoriteRow &&
          other.seq == this.seq &&
          other.wallpaperId == this.wallpaperId &&
          other.pageUrl == this.pageUrl &&
          other.imageUrl == this.imageUrl &&
          other.thumbnailUrl == this.thumbnailUrl &&
          other.width == this.width &&
          other.height == this.height &&
          other.resolution == this.resolution &&
          other.ratio == this.ratio &&
          other.fileSizeBytes == this.fileSizeBytes &&
          other.fileType == this.fileType &&
          other.createdAtMicros == this.createdAtMicros);
}

class FavoriteWallpapersCompanion extends UpdateCompanion<FavoriteRow> {
  final Value<int> seq;
  final Value<String> wallpaperId;
  final Value<String> pageUrl;
  final Value<String> imageUrl;
  final Value<String?> thumbnailUrl;
  final Value<int> width;
  final Value<int> height;
  final Value<String> resolution;
  final Value<String> ratio;
  final Value<int> fileSizeBytes;
  final Value<String> fileType;
  final Value<int?> createdAtMicros;
  const FavoriteWallpapersCompanion({
    this.seq = const Value.absent(),
    this.wallpaperId = const Value.absent(),
    this.pageUrl = const Value.absent(),
    this.imageUrl = const Value.absent(),
    this.thumbnailUrl = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.resolution = const Value.absent(),
    this.ratio = const Value.absent(),
    this.fileSizeBytes = const Value.absent(),
    this.fileType = const Value.absent(),
    this.createdAtMicros = const Value.absent(),
  });
  FavoriteWallpapersCompanion.insert({
    this.seq = const Value.absent(),
    required String wallpaperId,
    required String pageUrl,
    required String imageUrl,
    this.thumbnailUrl = const Value.absent(),
    required int width,
    required int height,
    required String resolution,
    required String ratio,
    required int fileSizeBytes,
    required String fileType,
    this.createdAtMicros = const Value.absent(),
  }) : wallpaperId = Value(wallpaperId),
       pageUrl = Value(pageUrl),
       imageUrl = Value(imageUrl),
       width = Value(width),
       height = Value(height),
       resolution = Value(resolution),
       ratio = Value(ratio),
       fileSizeBytes = Value(fileSizeBytes),
       fileType = Value(fileType);
  static Insertable<FavoriteRow> custom({
    Expression<int>? seq,
    Expression<String>? wallpaperId,
    Expression<String>? pageUrl,
    Expression<String>? imageUrl,
    Expression<String>? thumbnailUrl,
    Expression<int>? width,
    Expression<int>? height,
    Expression<String>? resolution,
    Expression<String>? ratio,
    Expression<int>? fileSizeBytes,
    Expression<String>? fileType,
    Expression<int>? createdAtMicros,
  }) {
    return RawValuesInsertable({
      if (seq != null) 'seq': seq,
      if (wallpaperId != null) 'wallpaper_id': wallpaperId,
      if (pageUrl != null) 'page_url': pageUrl,
      if (imageUrl != null) 'image_url': imageUrl,
      if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (resolution != null) 'resolution': resolution,
      if (ratio != null) 'ratio': ratio,
      if (fileSizeBytes != null) 'file_size_bytes': fileSizeBytes,
      if (fileType != null) 'file_type': fileType,
      if (createdAtMicros != null) 'created_at_micros': createdAtMicros,
    });
  }

  FavoriteWallpapersCompanion copyWith({
    Value<int>? seq,
    Value<String>? wallpaperId,
    Value<String>? pageUrl,
    Value<String>? imageUrl,
    Value<String?>? thumbnailUrl,
    Value<int>? width,
    Value<int>? height,
    Value<String>? resolution,
    Value<String>? ratio,
    Value<int>? fileSizeBytes,
    Value<String>? fileType,
    Value<int?>? createdAtMicros,
  }) {
    return FavoriteWallpapersCompanion(
      seq: seq ?? this.seq,
      wallpaperId: wallpaperId ?? this.wallpaperId,
      pageUrl: pageUrl ?? this.pageUrl,
      imageUrl: imageUrl ?? this.imageUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      width: width ?? this.width,
      height: height ?? this.height,
      resolution: resolution ?? this.resolution,
      ratio: ratio ?? this.ratio,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      fileType: fileType ?? this.fileType,
      createdAtMicros: createdAtMicros ?? this.createdAtMicros,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (wallpaperId.present) {
      map['wallpaper_id'] = Variable<String>(wallpaperId.value);
    }
    if (pageUrl.present) {
      map['page_url'] = Variable<String>(pageUrl.value);
    }
    if (imageUrl.present) {
      map['image_url'] = Variable<String>(imageUrl.value);
    }
    if (thumbnailUrl.present) {
      map['thumbnail_url'] = Variable<String>(thumbnailUrl.value);
    }
    if (width.present) {
      map['width'] = Variable<int>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<int>(height.value);
    }
    if (resolution.present) {
      map['resolution'] = Variable<String>(resolution.value);
    }
    if (ratio.present) {
      map['ratio'] = Variable<String>(ratio.value);
    }
    if (fileSizeBytes.present) {
      map['file_size_bytes'] = Variable<int>(fileSizeBytes.value);
    }
    if (fileType.present) {
      map['file_type'] = Variable<String>(fileType.value);
    }
    if (createdAtMicros.present) {
      map['created_at_micros'] = Variable<int>(createdAtMicros.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FavoriteWallpapersCompanion(')
          ..write('seq: $seq, ')
          ..write('wallpaperId: $wallpaperId, ')
          ..write('pageUrl: $pageUrl, ')
          ..write('imageUrl: $imageUrl, ')
          ..write('thumbnailUrl: $thumbnailUrl, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('resolution: $resolution, ')
          ..write('ratio: $ratio, ')
          ..write('fileSizeBytes: $fileSizeBytes, ')
          ..write('fileType: $fileType, ')
          ..write('createdAtMicros: $createdAtMicros')
          ..write(')'))
        .toString();
  }
}

class $CollectionsTable extends Collections
    with TableInfo<$CollectionsTable, CollectionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CollectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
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
  static const VerificationMeta _queryMeta = const VerificationMeta('query');
  @override
  late final GeneratedColumn<String> query = GeneratedColumn<String>(
    'query',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<WallhavenCategory>, String>
  kinds = GeneratedColumn<String>(
    'kinds',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  ).withConverter<List<WallhavenCategory>>($CollectionsTable.$converterkinds);
  static const VerificationMeta _sortingMeta = const VerificationMeta(
    'sorting',
  );
  @override
  late final GeneratedColumn<String> sorting = GeneratedColumn<String>(
    'sorting',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('newest'),
  );
  static const VerificationMeta _topRangeMeta = const VerificationMeta(
    'topRange',
  );
  @override
  late final GeneratedColumn<String> topRange = GeneratedColumn<String>(
    'top_range',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _minResolutionMeta = const VerificationMeta(
    'minResolution',
  );
  @override
  late final GeneratedColumn<String> minResolution = GeneratedColumn<String>(
    'min_resolution',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<Set<WallhavenCategory>, String>
  categories =
      GeneratedColumn<String>(
        'categories',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      ).withConverter<Set<WallhavenCategory>>(
        $CollectionsTable.$convertercategories,
      );
  @override
  late final GeneratedColumnWithTypeConverter<List<String>, String> colors =
      GeneratedColumn<String>(
        'colors',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      ).withConverter<List<String>>($CollectionsTable.$convertercolors);
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverAssetMeta = const VerificationMeta(
    'coverAsset',
  );
  @override
  late final GeneratedColumn<String> coverAsset = GeneratedColumn<String>(
    'cover_asset',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<String>, String>
  coverColors = GeneratedColumn<String>(
    'cover_colors',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  ).withConverter<List<String>>($CollectionsTable.$convertercoverColors);
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('unknown'),
  );
  static const VerificationMeta _createdAtMicrosMeta = const VerificationMeta(
    'createdAtMicros',
  );
  @override
  late final GeneratedColumn<int> createdAtMicros = GeneratedColumn<int>(
    'created_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortPositionMeta = const VerificationMeta(
    'sortPosition',
  );
  @override
  late final GeneratedColumn<int> sortPosition = GeneratedColumn<int>(
    'sort_position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    query,
    kinds,
    sorting,
    topRange,
    minResolution,
    categories,
    colors,
    coverUrl,
    coverAsset,
    coverColors,
    origin,
    createdAtMicros,
    sortPosition,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'collections';
  @override
  VerificationContext validateIntegrity(
    Insertable<CollectionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('query')) {
      context.handle(
        _queryMeta,
        query.isAcceptableOrUnknown(data['query']!, _queryMeta),
      );
    } else if (isInserting) {
      context.missing(_queryMeta);
    }
    if (data.containsKey('sorting')) {
      context.handle(
        _sortingMeta,
        sorting.isAcceptableOrUnknown(data['sorting']!, _sortingMeta),
      );
    }
    if (data.containsKey('top_range')) {
      context.handle(
        _topRangeMeta,
        topRange.isAcceptableOrUnknown(data['top_range']!, _topRangeMeta),
      );
    }
    if (data.containsKey('min_resolution')) {
      context.handle(
        _minResolutionMeta,
        minResolution.isAcceptableOrUnknown(
          data['min_resolution']!,
          _minResolutionMeta,
        ),
      );
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('cover_asset')) {
      context.handle(
        _coverAssetMeta,
        coverAsset.isAcceptableOrUnknown(data['cover_asset']!, _coverAssetMeta),
      );
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    }
    if (data.containsKey('created_at_micros')) {
      context.handle(
        _createdAtMicrosMeta,
        createdAtMicros.isAcceptableOrUnknown(
          data['created_at_micros']!,
          _createdAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMicrosMeta);
    }
    if (data.containsKey('sort_position')) {
      context.handle(
        _sortPositionMeta,
        sortPosition.isAcceptableOrUnknown(
          data['sort_position']!,
          _sortPositionMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CollectionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CollectionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      query: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}query'],
      )!,
      kinds: $CollectionsTable.$converterkinds.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kinds'],
        )!,
      ),
      sorting: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sorting'],
      )!,
      topRange: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}top_range'],
      ),
      minResolution: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}min_resolution'],
      ),
      categories: $CollectionsTable.$convertercategories.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}categories'],
        )!,
      ),
      colors: $CollectionsTable.$convertercolors.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}colors'],
        )!,
      ),
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      coverAsset: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_asset'],
      ),
      coverColors: $CollectionsTable.$convertercoverColors.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}cover_colors'],
        )!,
      ),
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      createdAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_micros'],
      )!,
      sortPosition: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_position'],
      )!,
    );
  }

  @override
  $CollectionsTable createAlias(String alias) {
    return $CollectionsTable(attachedDatabase, alias);
  }

  static TypeConverter<List<WallhavenCategory>, String> $converterkinds =
      const CategoryListConverter();
  static TypeConverter<Set<WallhavenCategory>, String> $convertercategories =
      const CategorySetConverter();
  static TypeConverter<List<String>, String> $convertercolors =
      const StringListConverter();
  static TypeConverter<List<String>, String> $convertercoverColors =
      const StringListConverter();
}

class CollectionRow extends DataClass implements Insertable<CollectionRow> {
  final String id;
  final String name;
  final String query;
  final List<WallhavenCategory> kinds;
  final String sorting;
  final String? topRange;
  final String? minResolution;
  final Set<WallhavenCategory> categories;
  final List<String> colors;
  final String? coverUrl;
  final String? coverAsset;
  final List<String> coverColors;
  final String origin;
  final int createdAtMicros;
  final int sortPosition;
  const CollectionRow({
    required this.id,
    required this.name,
    required this.query,
    required this.kinds,
    required this.sorting,
    this.topRange,
    this.minResolution,
    required this.categories,
    required this.colors,
    this.coverUrl,
    this.coverAsset,
    required this.coverColors,
    required this.origin,
    required this.createdAtMicros,
    required this.sortPosition,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['query'] = Variable<String>(query);
    {
      map['kinds'] = Variable<String>(
        $CollectionsTable.$converterkinds.toSql(kinds),
      );
    }
    map['sorting'] = Variable<String>(sorting);
    if (!nullToAbsent || topRange != null) {
      map['top_range'] = Variable<String>(topRange);
    }
    if (!nullToAbsent || minResolution != null) {
      map['min_resolution'] = Variable<String>(minResolution);
    }
    {
      map['categories'] = Variable<String>(
        $CollectionsTable.$convertercategories.toSql(categories),
      );
    }
    {
      map['colors'] = Variable<String>(
        $CollectionsTable.$convertercolors.toSql(colors),
      );
    }
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    if (!nullToAbsent || coverAsset != null) {
      map['cover_asset'] = Variable<String>(coverAsset);
    }
    {
      map['cover_colors'] = Variable<String>(
        $CollectionsTable.$convertercoverColors.toSql(coverColors),
      );
    }
    map['origin'] = Variable<String>(origin);
    map['created_at_micros'] = Variable<int>(createdAtMicros);
    map['sort_position'] = Variable<int>(sortPosition);
    return map;
  }

  CollectionsCompanion toCompanion(bool nullToAbsent) {
    return CollectionsCompanion(
      id: Value(id),
      name: Value(name),
      query: Value(query),
      kinds: Value(kinds),
      sorting: Value(sorting),
      topRange: topRange == null && nullToAbsent
          ? const Value.absent()
          : Value(topRange),
      minResolution: minResolution == null && nullToAbsent
          ? const Value.absent()
          : Value(minResolution),
      categories: Value(categories),
      colors: Value(colors),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      coverAsset: coverAsset == null && nullToAbsent
          ? const Value.absent()
          : Value(coverAsset),
      coverColors: Value(coverColors),
      origin: Value(origin),
      createdAtMicros: Value(createdAtMicros),
      sortPosition: Value(sortPosition),
    );
  }

  factory CollectionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CollectionRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      query: serializer.fromJson<String>(json['query']),
      kinds: serializer.fromJson<List<WallhavenCategory>>(json['kinds']),
      sorting: serializer.fromJson<String>(json['sorting']),
      topRange: serializer.fromJson<String?>(json['topRange']),
      minResolution: serializer.fromJson<String?>(json['minResolution']),
      categories: serializer.fromJson<Set<WallhavenCategory>>(
        json['categories'],
      ),
      colors: serializer.fromJson<List<String>>(json['colors']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      coverAsset: serializer.fromJson<String?>(json['coverAsset']),
      coverColors: serializer.fromJson<List<String>>(json['coverColors']),
      origin: serializer.fromJson<String>(json['origin']),
      createdAtMicros: serializer.fromJson<int>(json['createdAtMicros']),
      sortPosition: serializer.fromJson<int>(json['sortPosition']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'query': serializer.toJson<String>(query),
      'kinds': serializer.toJson<List<WallhavenCategory>>(kinds),
      'sorting': serializer.toJson<String>(sorting),
      'topRange': serializer.toJson<String?>(topRange),
      'minResolution': serializer.toJson<String?>(minResolution),
      'categories': serializer.toJson<Set<WallhavenCategory>>(categories),
      'colors': serializer.toJson<List<String>>(colors),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'coverAsset': serializer.toJson<String?>(coverAsset),
      'coverColors': serializer.toJson<List<String>>(coverColors),
      'origin': serializer.toJson<String>(origin),
      'createdAtMicros': serializer.toJson<int>(createdAtMicros),
      'sortPosition': serializer.toJson<int>(sortPosition),
    };
  }

  CollectionRow copyWith({
    String? id,
    String? name,
    String? query,
    List<WallhavenCategory>? kinds,
    String? sorting,
    Value<String?> topRange = const Value.absent(),
    Value<String?> minResolution = const Value.absent(),
    Set<WallhavenCategory>? categories,
    List<String>? colors,
    Value<String?> coverUrl = const Value.absent(),
    Value<String?> coverAsset = const Value.absent(),
    List<String>? coverColors,
    String? origin,
    int? createdAtMicros,
    int? sortPosition,
  }) => CollectionRow(
    id: id ?? this.id,
    name: name ?? this.name,
    query: query ?? this.query,
    kinds: kinds ?? this.kinds,
    sorting: sorting ?? this.sorting,
    topRange: topRange.present ? topRange.value : this.topRange,
    minResolution: minResolution.present
        ? minResolution.value
        : this.minResolution,
    categories: categories ?? this.categories,
    colors: colors ?? this.colors,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    coverAsset: coverAsset.present ? coverAsset.value : this.coverAsset,
    coverColors: coverColors ?? this.coverColors,
    origin: origin ?? this.origin,
    createdAtMicros: createdAtMicros ?? this.createdAtMicros,
    sortPosition: sortPosition ?? this.sortPosition,
  );
  CollectionRow copyWithCompanion(CollectionsCompanion data) {
    return CollectionRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      query: data.query.present ? data.query.value : this.query,
      kinds: data.kinds.present ? data.kinds.value : this.kinds,
      sorting: data.sorting.present ? data.sorting.value : this.sorting,
      topRange: data.topRange.present ? data.topRange.value : this.topRange,
      minResolution: data.minResolution.present
          ? data.minResolution.value
          : this.minResolution,
      categories: data.categories.present
          ? data.categories.value
          : this.categories,
      colors: data.colors.present ? data.colors.value : this.colors,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      coverAsset: data.coverAsset.present
          ? data.coverAsset.value
          : this.coverAsset,
      coverColors: data.coverColors.present
          ? data.coverColors.value
          : this.coverColors,
      origin: data.origin.present ? data.origin.value : this.origin,
      createdAtMicros: data.createdAtMicros.present
          ? data.createdAtMicros.value
          : this.createdAtMicros,
      sortPosition: data.sortPosition.present
          ? data.sortPosition.value
          : this.sortPosition,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CollectionRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('query: $query, ')
          ..write('kinds: $kinds, ')
          ..write('sorting: $sorting, ')
          ..write('topRange: $topRange, ')
          ..write('minResolution: $minResolution, ')
          ..write('categories: $categories, ')
          ..write('colors: $colors, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('coverAsset: $coverAsset, ')
          ..write('coverColors: $coverColors, ')
          ..write('origin: $origin, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('sortPosition: $sortPosition')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    query,
    kinds,
    sorting,
    topRange,
    minResolution,
    categories,
    colors,
    coverUrl,
    coverAsset,
    coverColors,
    origin,
    createdAtMicros,
    sortPosition,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CollectionRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.query == this.query &&
          other.kinds == this.kinds &&
          other.sorting == this.sorting &&
          other.topRange == this.topRange &&
          other.minResolution == this.minResolution &&
          other.categories == this.categories &&
          other.colors == this.colors &&
          other.coverUrl == this.coverUrl &&
          other.coverAsset == this.coverAsset &&
          other.coverColors == this.coverColors &&
          other.origin == this.origin &&
          other.createdAtMicros == this.createdAtMicros &&
          other.sortPosition == this.sortPosition);
}

class CollectionsCompanion extends UpdateCompanion<CollectionRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> query;
  final Value<List<WallhavenCategory>> kinds;
  final Value<String> sorting;
  final Value<String?> topRange;
  final Value<String?> minResolution;
  final Value<Set<WallhavenCategory>> categories;
  final Value<List<String>> colors;
  final Value<String?> coverUrl;
  final Value<String?> coverAsset;
  final Value<List<String>> coverColors;
  final Value<String> origin;
  final Value<int> createdAtMicros;
  final Value<int> sortPosition;
  final Value<int> rowid;
  const CollectionsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.query = const Value.absent(),
    this.kinds = const Value.absent(),
    this.sorting = const Value.absent(),
    this.topRange = const Value.absent(),
    this.minResolution = const Value.absent(),
    this.categories = const Value.absent(),
    this.colors = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.coverAsset = const Value.absent(),
    this.coverColors = const Value.absent(),
    this.origin = const Value.absent(),
    this.createdAtMicros = const Value.absent(),
    this.sortPosition = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CollectionsCompanion.insert({
    required String id,
    required String name,
    required String query,
    this.kinds = const Value.absent(),
    this.sorting = const Value.absent(),
    this.topRange = const Value.absent(),
    this.minResolution = const Value.absent(),
    this.categories = const Value.absent(),
    this.colors = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.coverAsset = const Value.absent(),
    this.coverColors = const Value.absent(),
    this.origin = const Value.absent(),
    required int createdAtMicros,
    this.sortPosition = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       query = Value(query),
       createdAtMicros = Value(createdAtMicros);
  static Insertable<CollectionRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? query,
    Expression<String>? kinds,
    Expression<String>? sorting,
    Expression<String>? topRange,
    Expression<String>? minResolution,
    Expression<String>? categories,
    Expression<String>? colors,
    Expression<String>? coverUrl,
    Expression<String>? coverAsset,
    Expression<String>? coverColors,
    Expression<String>? origin,
    Expression<int>? createdAtMicros,
    Expression<int>? sortPosition,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (query != null) 'query': query,
      if (kinds != null) 'kinds': kinds,
      if (sorting != null) 'sorting': sorting,
      if (topRange != null) 'top_range': topRange,
      if (minResolution != null) 'min_resolution': minResolution,
      if (categories != null) 'categories': categories,
      if (colors != null) 'colors': colors,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (coverAsset != null) 'cover_asset': coverAsset,
      if (coverColors != null) 'cover_colors': coverColors,
      if (origin != null) 'origin': origin,
      if (createdAtMicros != null) 'created_at_micros': createdAtMicros,
      if (sortPosition != null) 'sort_position': sortPosition,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CollectionsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? query,
    Value<List<WallhavenCategory>>? kinds,
    Value<String>? sorting,
    Value<String?>? topRange,
    Value<String?>? minResolution,
    Value<Set<WallhavenCategory>>? categories,
    Value<List<String>>? colors,
    Value<String?>? coverUrl,
    Value<String?>? coverAsset,
    Value<List<String>>? coverColors,
    Value<String>? origin,
    Value<int>? createdAtMicros,
    Value<int>? sortPosition,
    Value<int>? rowid,
  }) {
    return CollectionsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      query: query ?? this.query,
      kinds: kinds ?? this.kinds,
      sorting: sorting ?? this.sorting,
      topRange: topRange ?? this.topRange,
      minResolution: minResolution ?? this.minResolution,
      categories: categories ?? this.categories,
      colors: colors ?? this.colors,
      coverUrl: coverUrl ?? this.coverUrl,
      coverAsset: coverAsset ?? this.coverAsset,
      coverColors: coverColors ?? this.coverColors,
      origin: origin ?? this.origin,
      createdAtMicros: createdAtMicros ?? this.createdAtMicros,
      sortPosition: sortPosition ?? this.sortPosition,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (query.present) {
      map['query'] = Variable<String>(query.value);
    }
    if (kinds.present) {
      map['kinds'] = Variable<String>(
        $CollectionsTable.$converterkinds.toSql(kinds.value),
      );
    }
    if (sorting.present) {
      map['sorting'] = Variable<String>(sorting.value);
    }
    if (topRange.present) {
      map['top_range'] = Variable<String>(topRange.value);
    }
    if (minResolution.present) {
      map['min_resolution'] = Variable<String>(minResolution.value);
    }
    if (categories.present) {
      map['categories'] = Variable<String>(
        $CollectionsTable.$convertercategories.toSql(categories.value),
      );
    }
    if (colors.present) {
      map['colors'] = Variable<String>(
        $CollectionsTable.$convertercolors.toSql(colors.value),
      );
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (coverAsset.present) {
      map['cover_asset'] = Variable<String>(coverAsset.value);
    }
    if (coverColors.present) {
      map['cover_colors'] = Variable<String>(
        $CollectionsTable.$convertercoverColors.toSql(coverColors.value),
      );
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (createdAtMicros.present) {
      map['created_at_micros'] = Variable<int>(createdAtMicros.value);
    }
    if (sortPosition.present) {
      map['sort_position'] = Variable<int>(sortPosition.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CollectionsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('query: $query, ')
          ..write('kinds: $kinds, ')
          ..write('sorting: $sorting, ')
          ..write('topRange: $topRange, ')
          ..write('minResolution: $minResolution, ')
          ..write('categories: $categories, ')
          ..write('colors: $colors, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('coverAsset: $coverAsset, ')
          ..write('coverColors: $coverColors, ')
          ..write('origin: $origin, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('sortPosition: $sortPosition, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $FavoriteWallpapersTable favoriteWallpapers =
      $FavoriteWallpapersTable(this);
  late final $CollectionsTable collections = $CollectionsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    favoriteWallpapers,
    collections,
  ];
}

typedef $$FavoriteWallpapersTableCreateCompanionBuilder =
    FavoriteWallpapersCompanion Function({
      Value<int> seq,
      required String wallpaperId,
      required String pageUrl,
      required String imageUrl,
      Value<String?> thumbnailUrl,
      required int width,
      required int height,
      required String resolution,
      required String ratio,
      required int fileSizeBytes,
      required String fileType,
      Value<int?> createdAtMicros,
    });
typedef $$FavoriteWallpapersTableUpdateCompanionBuilder =
    FavoriteWallpapersCompanion Function({
      Value<int> seq,
      Value<String> wallpaperId,
      Value<String> pageUrl,
      Value<String> imageUrl,
      Value<String?> thumbnailUrl,
      Value<int> width,
      Value<int> height,
      Value<String> resolution,
      Value<String> ratio,
      Value<int> fileSizeBytes,
      Value<String> fileType,
      Value<int?> createdAtMicros,
    });

class $$FavoriteWallpapersTableFilterComposer
    extends Composer<_$AppDatabase, $FavoriteWallpapersTable> {
  $$FavoriteWallpapersTableFilterComposer({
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

  ColumnFilters<String> get wallpaperId => $composableBuilder(
    column: $table.wallpaperId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pageUrl => $composableBuilder(
    column: $table.pageUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imageUrl => $composableBuilder(
    column: $table.imageUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get thumbnailUrl => $composableBuilder(
    column: $table.thumbnailUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ratio => $composableBuilder(
    column: $table.ratio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileType => $composableBuilder(
    column: $table.fileType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FavoriteWallpapersTableOrderingComposer
    extends Composer<_$AppDatabase, $FavoriteWallpapersTable> {
  $$FavoriteWallpapersTableOrderingComposer({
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

  ColumnOrderings<String> get wallpaperId => $composableBuilder(
    column: $table.wallpaperId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pageUrl => $composableBuilder(
    column: $table.pageUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imageUrl => $composableBuilder(
    column: $table.imageUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get thumbnailUrl => $composableBuilder(
    column: $table.thumbnailUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ratio => $composableBuilder(
    column: $table.ratio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileType => $composableBuilder(
    column: $table.fileType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FavoriteWallpapersTableAnnotationComposer
    extends Composer<_$AppDatabase, $FavoriteWallpapersTable> {
  $$FavoriteWallpapersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get wallpaperId => $composableBuilder(
    column: $table.wallpaperId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pageUrl =>
      $composableBuilder(column: $table.pageUrl, builder: (column) => column);

  GeneratedColumn<String> get imageUrl =>
      $composableBuilder(column: $table.imageUrl, builder: (column) => column);

  GeneratedColumn<String> get thumbnailUrl => $composableBuilder(
    column: $table.thumbnailUrl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ratio =>
      $composableBuilder(column: $table.ratio, builder: (column) => column);

  GeneratedColumn<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fileType =>
      $composableBuilder(column: $table.fileType, builder: (column) => column);

  GeneratedColumn<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => column,
  );
}

class $$FavoriteWallpapersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FavoriteWallpapersTable,
          FavoriteRow,
          $$FavoriteWallpapersTableFilterComposer,
          $$FavoriteWallpapersTableOrderingComposer,
          $$FavoriteWallpapersTableAnnotationComposer,
          $$FavoriteWallpapersTableCreateCompanionBuilder,
          $$FavoriteWallpapersTableUpdateCompanionBuilder,
          (
            FavoriteRow,
            BaseReferences<
              _$AppDatabase,
              $FavoriteWallpapersTable,
              FavoriteRow
            >,
          ),
          FavoriteRow,
          PrefetchHooks Function()
        > {
  $$FavoriteWallpapersTableTableManager(
    _$AppDatabase db,
    $FavoriteWallpapersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FavoriteWallpapersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FavoriteWallpapersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FavoriteWallpapersTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                Value<String> wallpaperId = const Value.absent(),
                Value<String> pageUrl = const Value.absent(),
                Value<String> imageUrl = const Value.absent(),
                Value<String?> thumbnailUrl = const Value.absent(),
                Value<int> width = const Value.absent(),
                Value<int> height = const Value.absent(),
                Value<String> resolution = const Value.absent(),
                Value<String> ratio = const Value.absent(),
                Value<int> fileSizeBytes = const Value.absent(),
                Value<String> fileType = const Value.absent(),
                Value<int?> createdAtMicros = const Value.absent(),
              }) => FavoriteWallpapersCompanion(
                seq: seq,
                wallpaperId: wallpaperId,
                pageUrl: pageUrl,
                imageUrl: imageUrl,
                thumbnailUrl: thumbnailUrl,
                width: width,
                height: height,
                resolution: resolution,
                ratio: ratio,
                fileSizeBytes: fileSizeBytes,
                fileType: fileType,
                createdAtMicros: createdAtMicros,
              ),
          createCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                required String wallpaperId,
                required String pageUrl,
                required String imageUrl,
                Value<String?> thumbnailUrl = const Value.absent(),
                required int width,
                required int height,
                required String resolution,
                required String ratio,
                required int fileSizeBytes,
                required String fileType,
                Value<int?> createdAtMicros = const Value.absent(),
              }) => FavoriteWallpapersCompanion.insert(
                seq: seq,
                wallpaperId: wallpaperId,
                pageUrl: pageUrl,
                imageUrl: imageUrl,
                thumbnailUrl: thumbnailUrl,
                width: width,
                height: height,
                resolution: resolution,
                ratio: ratio,
                fileSizeBytes: fileSizeBytes,
                fileType: fileType,
                createdAtMicros: createdAtMicros,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FavoriteWallpapersTable, FavoriteRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $FavoriteWallpapersTable,
                    FavoriteRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FavoriteWallpapersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FavoriteWallpapersTable,
      FavoriteRow,
      $$FavoriteWallpapersTableFilterComposer,
      $$FavoriteWallpapersTableOrderingComposer,
      $$FavoriteWallpapersTableAnnotationComposer,
      $$FavoriteWallpapersTableCreateCompanionBuilder,
      $$FavoriteWallpapersTableUpdateCompanionBuilder,
      (
        FavoriteRow,
        BaseReferences<_$AppDatabase, $FavoriteWallpapersTable, FavoriteRow>,
      ),
      FavoriteRow,
      PrefetchHooks Function()
    >;
typedef $$CollectionsTableCreateCompanionBuilder =
    CollectionsCompanion Function({
      required String id,
      required String name,
      required String query,
      Value<List<WallhavenCategory>> kinds,
      Value<String> sorting,
      Value<String?> topRange,
      Value<String?> minResolution,
      Value<Set<WallhavenCategory>> categories,
      Value<List<String>> colors,
      Value<String?> coverUrl,
      Value<String?> coverAsset,
      Value<List<String>> coverColors,
      Value<String> origin,
      required int createdAtMicros,
      Value<int> sortPosition,
      Value<int> rowid,
    });
typedef $$CollectionsTableUpdateCompanionBuilder =
    CollectionsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> query,
      Value<List<WallhavenCategory>> kinds,
      Value<String> sorting,
      Value<String?> topRange,
      Value<String?> minResolution,
      Value<Set<WallhavenCategory>> categories,
      Value<List<String>> colors,
      Value<String?> coverUrl,
      Value<String?> coverAsset,
      Value<List<String>> coverColors,
      Value<String> origin,
      Value<int> createdAtMicros,
      Value<int> sortPosition,
      Value<int> rowid,
    });

class $$CollectionsTableFilterComposer
    extends Composer<_$AppDatabase, $CollectionsTable> {
  $$CollectionsTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get query => $composableBuilder(
    column: $table.query,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<
    List<WallhavenCategory>,
    List<WallhavenCategory>,
    String
  >
  get kinds => $composableBuilder(
    column: $table.kinds,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get sorting => $composableBuilder(
    column: $table.sorting,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get topRange => $composableBuilder(
    column: $table.topRange,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get minResolution => $composableBuilder(
    column: $table.minResolution,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<
    Set<WallhavenCategory>,
    Set<WallhavenCategory>,
    String
  >
  get categories => $composableBuilder(
    column: $table.categories,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<List<String>, List<String>, String>
  get colors => $composableBuilder(
    column: $table.colors,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverAsset => $composableBuilder(
    column: $table.coverAsset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<String>, List<String>, String>
  get coverColors => $composableBuilder(
    column: $table.coverColors,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortPosition => $composableBuilder(
    column: $table.sortPosition,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CollectionsTableOrderingComposer
    extends Composer<_$AppDatabase, $CollectionsTable> {
  $$CollectionsTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get query => $composableBuilder(
    column: $table.query,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kinds => $composableBuilder(
    column: $table.kinds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sorting => $composableBuilder(
    column: $table.sorting,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get topRange => $composableBuilder(
    column: $table.topRange,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get minResolution => $composableBuilder(
    column: $table.minResolution,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categories => $composableBuilder(
    column: $table.categories,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get colors => $composableBuilder(
    column: $table.colors,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverAsset => $composableBuilder(
    column: $table.coverAsset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverColors => $composableBuilder(
    column: $table.coverColors,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortPosition => $composableBuilder(
    column: $table.sortPosition,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CollectionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CollectionsTable> {
  $$CollectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get query =>
      $composableBuilder(column: $table.query, builder: (column) => column);

  GeneratedColumnWithTypeConverter<List<WallhavenCategory>, String> get kinds =>
      $composableBuilder(column: $table.kinds, builder: (column) => column);

  GeneratedColumn<String> get sorting =>
      $composableBuilder(column: $table.sorting, builder: (column) => column);

  GeneratedColumn<String> get topRange =>
      $composableBuilder(column: $table.topRange, builder: (column) => column);

  GeneratedColumn<String> get minResolution => $composableBuilder(
    column: $table.minResolution,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<Set<WallhavenCategory>, String>
  get categories => $composableBuilder(
    column: $table.categories,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<List<String>, String> get colors =>
      $composableBuilder(column: $table.colors, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get coverAsset => $composableBuilder(
    column: $table.coverAsset,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<List<String>, String> get coverColors =>
      $composableBuilder(
        column: $table.coverColors,
        builder: (column) => column,
      );

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortPosition => $composableBuilder(
    column: $table.sortPosition,
    builder: (column) => column,
  );
}

class $$CollectionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CollectionsTable,
          CollectionRow,
          $$CollectionsTableFilterComposer,
          $$CollectionsTableOrderingComposer,
          $$CollectionsTableAnnotationComposer,
          $$CollectionsTableCreateCompanionBuilder,
          $$CollectionsTableUpdateCompanionBuilder,
          (
            CollectionRow,
            BaseReferences<_$AppDatabase, $CollectionsTable, CollectionRow>,
          ),
          CollectionRow,
          PrefetchHooks Function()
        > {
  $$CollectionsTableTableManager(_$AppDatabase db, $CollectionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CollectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CollectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CollectionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> query = const Value.absent(),
                Value<List<WallhavenCategory>> kinds = const Value.absent(),
                Value<String> sorting = const Value.absent(),
                Value<String?> topRange = const Value.absent(),
                Value<String?> minResolution = const Value.absent(),
                Value<Set<WallhavenCategory>> categories = const Value.absent(),
                Value<List<String>> colors = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> coverAsset = const Value.absent(),
                Value<List<String>> coverColors = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<int> createdAtMicros = const Value.absent(),
                Value<int> sortPosition = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionsCompanion(
                id: id,
                name: name,
                query: query,
                kinds: kinds,
                sorting: sorting,
                topRange: topRange,
                minResolution: minResolution,
                categories: categories,
                colors: colors,
                coverUrl: coverUrl,
                coverAsset: coverAsset,
                coverColors: coverColors,
                origin: origin,
                createdAtMicros: createdAtMicros,
                sortPosition: sortPosition,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String query,
                Value<List<WallhavenCategory>> kinds = const Value.absent(),
                Value<String> sorting = const Value.absent(),
                Value<String?> topRange = const Value.absent(),
                Value<String?> minResolution = const Value.absent(),
                Value<Set<WallhavenCategory>> categories = const Value.absent(),
                Value<List<String>> colors = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> coverAsset = const Value.absent(),
                Value<List<String>> coverColors = const Value.absent(),
                Value<String> origin = const Value.absent(),
                required int createdAtMicros,
                Value<int> sortPosition = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionsCompanion.insert(
                id: id,
                name: name,
                query: query,
                kinds: kinds,
                sorting: sorting,
                topRange: topRange,
                minResolution: minResolution,
                categories: categories,
                colors: colors,
                coverUrl: coverUrl,
                coverAsset: coverAsset,
                coverColors: coverColors,
                origin: origin,
                createdAtMicros: createdAtMicros,
                sortPosition: sortPosition,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CollectionsTable, CollectionRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CollectionsTable,
                    CollectionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CollectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CollectionsTable,
      CollectionRow,
      $$CollectionsTableFilterComposer,
      $$CollectionsTableOrderingComposer,
      $$CollectionsTableAnnotationComposer,
      $$CollectionsTableCreateCompanionBuilder,
      $$CollectionsTableUpdateCompanionBuilder,
      (
        CollectionRow,
        BaseReferences<_$AppDatabase, $CollectionsTable, CollectionRow>,
      ),
      CollectionRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$FavoriteWallpapersTableTableManager get favoriteWallpapers =>
      $$FavoriteWallpapersTableTableManager(_db, _db.favoriteWallpapers);
  $$CollectionsTableTableManager get collections =>
      $$CollectionsTableTableManager(_db, _db.collections);
}
