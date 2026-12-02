import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iz/core/http_client.dart';
import 'package:iz/features/catalog/movie.dart';
import 'package:iz/core/network_failure.dart';

abstract interface class MovieCatalog {
  bool get isConfigured;
  Future<List<Movie>> featured(
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
    int offset = 0,
  });
  Future<List<Movie>> search(
    String query,
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
  });
  Future<Movie> details(
    int id,
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
  });
}

class IzMovieCatalog implements MovieCatalog {
  IzMovieCatalog({
    Dio? dio,
    String baseUrl = const String.fromEnvironment('IZ_MOVIE_API_URL'),
  }) : _dio = dio ?? createHttpClient(),
       _ownsDio = dio == null,
       _baseUri = _validBaseUri(baseUrl);

  final Dio _dio;
  final bool _ownsDio;
  final Uri? _baseUri;

  static Uri? _validBaseUri(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.host.isEmpty || uri.query.isNotEmpty) return null;
    final local = {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host);
    if (uri.scheme != 'https' && !(local && uri.scheme == 'http')) return null;
    return uri.replace(path: uri.path.replaceFirst(RegExp(r'/$'), ''));
  }

  @override
  bool get isConfigured => _baseUri != null;

  Future<Response<dynamic>> _get(
    String path,
    Map<String, dynamic> query,
    CancelToken token,
  ) {
    if (_baseUri == null) {
      throw StateError('İZ kültür kataloğu yapılandırılmadı');
    }
    return _dio.getUri(
      _baseUri.replace(path: '${_baseUri.path}$path', queryParameters: query),
      options: Options(
        headers: {'Accept': 'application/json'},
        followRedirects: false,
      ),
      cancelToken: token,
    );
  }

  @override
  Future<List<Movie>> featured(
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
    int offset = 0,
  }) async {
    final response = await _get('/v1/${kind.path}/featured', {
      'lang': locale == MovieLocale.english ? 'en' : 'tr',
      'offset': offset,
    }, token);
    return _parseResults(response.data);
  }

  List<Movie> _parseResults(dynamic data) {
    if (data is! Map || data['results'] is! List) {
      throw const FormatException('Katalog yanıtı okunamadı');
    }
    final movies = <Movie>[];
    final seen = <int>{};
    for (final row in data['results'] as List) {
      if (row is! Map<String, dynamic>) continue;
      try {
        final movie = Movie.fromIzApi(row);
        if (seen.add(movie.id)) movies.add(movie);
      } on FormatException {
        continue;
      }
    }
    return movies;
  }

  @override
  Future<List<Movie>> search(
    String query,
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
  }) async {
    if (query.trim().length < 2) return [];
    final response = await _get('/v1/${kind.path}/search', {
      'q': query.trim(),
      'lang': locale == MovieLocale.english ? 'en' : 'tr',
    }, token);
    return _parseResults(response.data);
  }

  @override
  Future<Movie> details(
    int id,
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
  }) async {
    if (id <= 0) throw const FormatException('Geçersiz film');
    final response = await _get('/v1/${kind.path}/$id', {
      'lang': locale == MovieLocale.english ? 'en' : 'tr',
    }, token);
    if (response.data is! Map<String, dynamic>) {
      throw const FormatException('Film bilgisi okunamadı');
    }
    final movie = Movie.fromIzApi(response.data, detailsLoaded: true);
    if (movie.id != id) throw const FormatException('Film bilgisi eşleşmedi');
    return movie;
  }

  void dispose() {
    if (_ownsDio) _dio.close(force: true);
  }
}

class TmdbMovieCatalog implements MovieCatalog {
  TmdbMovieCatalog({
    Dio? dio,
    String token = const String.fromEnvironment('TMDB_READ_ACCESS_TOKEN'),
  }) : _dio = dio ?? createHttpClient(),
       _ownsDio = dio == null,
       _token = token.trim();

  final Dio _dio;
  final bool _ownsDio;
  final String _token;
  @override
  bool get isConfigured => _token.isNotEmpty;

  Future<Response<dynamic>> _get(
    String path,
    Map<String, dynamic> query,
    CancelToken token,
  ) {
    if (!isConfigured) throw StateError('Film kataloğu yapılandırılmadı');
    return _dio.get(
      'https://api.themoviedb.org/3$path',
      queryParameters: query,
      options: Options(
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
        followRedirects: false,
      ),
      cancelToken: token,
    );
  }

  @override
  Future<List<Movie>> featured(
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
    int offset = 0,
  }) async => [];

  @override
  Future<List<Movie>> search(
    String query,
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
  }) async {
    if (kind != CatalogKind.film) return [];
    if (query.trim().length < 2) return [];
    final response = await _get('/search/movie', {
      'query': query.trim(),
      'language': locale.code,
      'include_adult': false,
      'page': 1,
    }, token);
    final data = response.data;
    if (data is! Map || data['results'] is! List) {
      throw const FormatException('Film yanıtı okunamadı');
    }
    final rows = data['results'] as List;
    final movies = <Movie>[];
    final seen = <int>{};
    for (final row in rows) {
      if (row is! Map<String, dynamic> || row['adult'] == true) continue;
      try {
        final movie = Movie.fromApi(row);
        if (seen.add(movie.id)) movies.add(movie);
      } on FormatException {
        continue;
      }
    }
    return movies;
  }

  @override
  Future<Movie> details(
    int id,
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
  }) async {
    if (kind != CatalogKind.film) {
      throw const FormatException('Bu katalog türü desteklenmiyor');
    }
    if (id <= 0) throw const FormatException('Geçersiz film');
    final response = await _get('/movie/$id', {
      'language': locale.code,
      'append_to_response': 'credits',
    }, token);
    if (response.data is! Map<String, dynamic>) {
      throw const FormatException('Film bilgisi okunamadı');
    }
    final movie = Movie.fromApi(response.data, detailsLoaded: true);
    if (movie.id != id) throw const FormatException('Film bilgisi eşleşmedi');
    return movie;
  }

  void dispose() {
    if (_ownsDio) _dio.close(force: true);
  }
}

abstract interface class CatalogCacheStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

class PreferencesCatalogCacheStore implements CatalogCacheStore {
  static const _prefix = 'iz.catalog.v1.';
  SharedPreferencesAsync get _preferences => SharedPreferencesAsync();

  @override
  Future<String?> read(String key) => _preferences.getString('$_prefix$key');

  @override
  Future<void> write(String key, String value) =>
      _preferences.setString('$_prefix$key', value);

  @override
  Future<void> remove(String key) => _preferences.remove('$_prefix$key');
}

/// Keeps successful catalog responses available across short outages and app
/// restarts. Search queries stay memory-only so the user's searches are not
/// written to device storage.
class CachedMovieCatalog implements MovieCatalog {
  CachedMovieCatalog(
    this.delegate, {
    CatalogCacheStore? storage,
    DateTime Function()? clock,
    this.maxAge = const Duration(days: 7),
  }) : storage = storage ?? PreferencesCatalogCacheStore(),
       clock = clock ?? DateTime.now;

  final MovieCatalog delegate;
  final CatalogCacheStore storage;
  final DateTime Function() clock;
  final Duration maxAge;
  final Map<String, List<Movie>> _lists = {};
  final Map<String, Movie> _details = {};

  @override
  bool get isConfigured => delegate.isConfigured;

  String _listKey(
    String operation,
    MovieLocale locale,
    CatalogKind kind,
    Object value,
  ) => '$operation:${locale.name}:${kind.name}:$value';

  String _encode(Iterable<Movie> movies) => jsonEncode({
    'savedAt': clock().toUtc().toIso8601String(),
    'movies': movies.map((movie) => movie.toJson()).toList(),
  });

  Future<List<Movie>?> _readList(String key) async {
    try {
      final source = await storage.read(key);
      if (source == null) return null;
      final data = jsonDecode(source);
      if (data is! Map ||
          data['savedAt'] is! String ||
          data['movies'] is! List) {
        throw const FormatException('Geçersiz katalog önbelleği');
      }
      final savedAt = DateTime.parse(data['savedAt'] as String);
      if (clock().toUtc().difference(savedAt) > maxAge) {
        await storage.remove(key);
        return null;
      }
      final movies = (data['movies'] as List)
          .map((item) => Movie.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(growable: false);
      return movies;
    } catch (_) {
      await storage.remove(key);
      return null;
    }
  }

  Future<void> _write(String key, Iterable<Movie> movies) async {
    try {
      await storage.write(key, _encode(movies));
    } catch (_) {
      // A cache write must never turn a successful network request into an
      // application error.
    }
  }

  @override
  Future<List<Movie>> featured(
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
    int offset = 0,
  }) async {
    final key = _listKey('featured', locale, kind, offset);
    try {
      final result = await delegate.featured(
        locale,
        token,
        kind: kind,
        offset: offset,
      );
      final cached = _lists[key] = List.unmodifiable(result);
      await _write(key, cached);
      return cached;
    } catch (_) {
      if (token.isCancelled) rethrow;
      final cached = _lists[key] ?? await _readList(key);
      if (cached != null) return _lists[key] = List.unmodifiable(cached);
      rethrow;
    }
  }

  @override
  Future<List<Movie>> search(
    String query,
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
  }) async {
    final normalized = query.trim().toLowerCase();
    final key = _listKey('search', locale, kind, normalized);
    try {
      final result = await delegate.search(query, locale, token, kind: kind);
      return _lists[key] = List.unmodifiable(result);
    } catch (_) {
      if (token.isCancelled) rethrow;
      final cached = _lists[key];
      if (cached != null) return cached;
      rethrow;
    }
  }

  @override
  Future<Movie> details(
    int id,
    MovieLocale locale,
    CancelToken token, {
    CatalogKind kind = CatalogKind.film,
  }) async {
    final key = '${locale.name}:${kind.name}:$id';
    try {
      final result = await delegate.details(id, locale, token, kind: kind);
      _details[key] = result;
      await _write('details:$key', [result]);
      return result;
    } catch (_) {
      if (token.isCancelled) rethrow;
      final cached =
          _details[key] ?? (await _readList('details:$key'))?.firstOrNull;
      if (cached != null) return _details[key] = cached;
      rethrow;
    }
  }

  void clear() {
    _lists.clear();
    _details.clear();
  }
}

String movieErrorMessage(Object error) {
  return NetworkFailure.from(error).message(resource: 'Film bilgileri');
}
