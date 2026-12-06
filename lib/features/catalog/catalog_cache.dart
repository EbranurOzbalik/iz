import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iz/features/catalog/movie.dart';
import 'package:iz/features/catalog/movie_catalog.dart';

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
      return (data['movies'] as List)
          .map((item) => Movie.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(growable: false);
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

  void clearMemory() {
    _lists.clear();
    _details.clear();
  }
}
