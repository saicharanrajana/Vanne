import '../enums/wallhaven_enums.dart';

/// One token in Wallhaven's `q` syntax. [text] keeps the operator prefix
/// verbatim (e.g. `+anime`, `id:123`); nothing is encoded here.
sealed class _QueryToken {
  const _QueryToken();

  /// The raw, unencoded token text as it appears in the `q` parameter.
  String get text;
}

final class _PlainTerm extends _QueryToken {
  const _PlainTerm(this.word);
  final String word;

  @override
  String get text => word;
}

final class _Excluded extends _QueryToken {
  const _Excluded(this.word);
  final String word;

  @override
  String get text => '-$word';
}

final class _Required extends _QueryToken {
  const _Required(this.word);
  final String word;

  @override
  String get text => '+$word';
}

final class _UserUploads extends _QueryToken {
  const _UserUploads(this.username);
  final String username;

  @override
  String get text => '@$username';
}

final class _ExactTag extends _QueryToken {
  const _ExactTag(this.id);
  final int id;

  @override
  String get text => 'id:$id';
}

final class _FileTypeToken extends _QueryToken {
  const _FileTypeToken(this.fileType);
  final WallhavenFileType fileType;

  @override
  String get text => 'type:${fileType.wireName}';
}

final class _SimilarTo extends _QueryToken {
  const _SimilarTo(this.wallpaperId);
  final String wallpaperId;

  @override
  String get text => 'like:$wallpaperId';
}

/// Builds Wallhaven's `q` syntax: plain, `-excluded`, `+required`, `@user`,
/// `id:123`, `type:png`, `like:<id>`. Methods return new instances.
/// [build] returns it unencoded; encode once later in the URL, not here.
final class WallhavenQuery {
  const WallhavenQuery() : _queryTokens = const [];

  const WallhavenQuery._(this._queryTokens);

  final List<_QueryToken> _queryTokens;

  /// Whether any token has been added.
  bool get isEmpty => _queryTokens.isEmpty;

  /// Parses a raw `q` string into tokens. Unknown forms stay plain terms.
  factory WallhavenQuery.parse(String raw) {
    final tokens = <_QueryToken>[];
    for (final rawToken in raw.trim().split(RegExp(r'\s+'))) {
      if (rawToken.isEmpty) continue;
      if (rawToken.startsWith('+') && rawToken.length > 1) {
        tokens.add(_Required(rawToken.substring(1)));
      } else if (rawToken.startsWith('-') && rawToken.length > 1) {
        tokens.add(_Excluded(rawToken.substring(1)));
      } else if (rawToken.startsWith('@') && rawToken.length > 1) {
        tokens.add(_UserUploads(rawToken.substring(1)));
      } else if (rawToken.startsWith('id:')) {
        final id = int.tryParse(rawToken.substring(3));
        if (id != null) {
          tokens.add(_ExactTag(id));
          continue;
        }
        tokens.add(_PlainTerm(rawToken));
      } else if (rawToken.startsWith('type:')) {
        final fileTypeWireName = rawToken.substring(5);
        final fileType = WallhavenFileType.values
            .where((candidate) => candidate.wireName == fileTypeWireName)
            .firstOrNull;
        if (fileType != null) {
          tokens.add(_FileTypeToken(fileType));
          continue;
        }
        tokens.add(_PlainTerm(rawToken));
      } else if (rawToken.startsWith('like:')) {
        tokens.add(_SimilarTo(rawToken.substring(5)));
      } else {
        tokens.add(_PlainTerm(rawToken));
      }
    }
    return WallhavenQuery._(List.unmodifiable(tokens));
  }

  /// Adds a plain (fuzzy) tag/keyword term.
  WallhavenQuery term(String tag) =>
      WallhavenQuery._([..._queryTokens, _PlainTerm(tag)]);

  /// Excludes a tag: `-tag`.
  WallhavenQuery exclude(String tag) =>
      WallhavenQuery._([..._queryTokens, _Excluded(tag)]);

  /// Requires a tag: `+tag`.
  WallhavenQuery require(String tag) =>
      WallhavenQuery._([..._queryTokens, _Required(tag)]);

  /// Restricts results to a user's uploads: `@username`.
  WallhavenQuery fromUser(String username) =>
      WallhavenQuery._([..._queryTokens, _UserUploads(username)]);

  /// Exact tag-id search (`id:123`); the API resolves it on its own.
  WallhavenQuery exactTag(int id) =>
      WallhavenQuery._([..._queryTokens, _ExactTag(id)]);

  /// Filters by file type: `type:png`.
  WallhavenQuery withFileType(WallhavenFileType fileType) =>
      WallhavenQuery._([..._queryTokens, _FileTypeToken(fileType)]);

  /// Finds wallpapers with similar tags: `like:wallpaperId`.
  WallhavenQuery similarTo(String wallpaperId) =>
      WallhavenQuery._([..._queryTokens, _SimilarTo(wallpaperId)]);

  /// The literal `q` string, unencoded.
  String build() => _queryTokens.map((token) => token.text).join(' ');

  @override
  String toString() => 'WallhavenQuery(${build()})';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WallhavenQuery && other.build() == build();

  @override
  int get hashCode => build().hashCode;
}
