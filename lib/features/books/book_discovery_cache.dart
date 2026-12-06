import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iz/features/books/book.dart';
import 'package:iz/features/books/book_discovery.dart';
import 'package:iz/features/books/book_language.dart';

abstract interface class BookDiscoveryCacheStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

class PreferencesBookDiscoveryCacheStore implements BookDiscoveryCacheStore {
  static const _prefix = 'iz.books.discovery.v1.';
  SharedPreferencesAsync get _preferences => SharedPreferencesAsync();

  @override
  Future<String?> read(String key) => _preferences.getString('$_prefix$key');

  @override
  Future<void> write(String key, String value) =>
      _preferences.setString('$_prefix$key', value);

  @override
  Future<void> remove(String key) => _preferences.remove('$_prefix$key');
}

class CachedBookDiscoverySource implements BookDiscoverySource {
  CachedBookDiscoverySource(
    this.delegate, {
    BookDiscoveryCacheStore? storage,
    DateTime Function()? clock,
    this.maxAge = const Duration(days: 7),
  }) : storage = storage ?? PreferencesBookDiscoveryCacheStore(),
       clock = clock ?? DateTime.now;

  final BookDiscoverySource delegate;
  final BookDiscoveryCacheStore storage;
  final DateTime Function() clock;
  final Duration maxAge;
  final Map<String, List<Book>> _memory = {};

  Map<String, Object?> _bookJson(Book book) => {
    'title': book.title,
    'authors': book.authors,
    'firstPublishYear': book.firstPublishYear,
    'editionCount': book.editionCount,
    'coverId': book.coverId,
    'subtitle': book.subtitle,
    'editionKey': book.editionKey,
    'workKey': book.workKey,
  };

  Book _book(Object? value) {
    if (value is! Map) throw const FormatException('Geçersiz kitap önbelleği');
    final data = Map<String, dynamic>.from(value);
    final title = data['title'];
    if (title is! String || title.trim().isEmpty || data['authors'] is! List) {
      throw const FormatException('Geçersiz kitap önbelleği');
    }
    return Book(
      title: title.trim(),
      authors: (data['authors'] as List).whereType<String>().toList(),
      firstPublishYear: data['firstPublishYear'] as int?,
      editionCount: data['editionCount'] as int?,
      coverId: data['coverId'] as int?,
      subtitle: data['subtitle'] as String?,
      editionKey: data['editionKey'] as String?,
      workKey: data['workKey'] as String?,
    );
  }

  String _encode(List<Book> books) => jsonEncode({
    'savedAt': clock().toUtc().toIso8601String(),
    'books': books.map(_bookJson).toList(),
  });

  Future<void> _write(String key, List<Book> books) async {
    try {
      await storage.write(key, _encode(books));
    } catch (_) {
      // Discovery remains usable even when the optional cache cannot be saved.
    }
  }

  Future<List<Book>?> _read(String key) async {
    try {
      final source = await storage.read(key);
      if (source == null) return null;
      final data = jsonDecode(source);
      if (data is! Map ||
          data['savedAt'] is! String ||
          data['books'] is! List) {
        throw const FormatException('Geçersiz kitap önbelleği');
      }
      final savedAt = DateTime.parse(data['savedAt'] as String);
      if (clock().toUtc().difference(savedAt) > maxAge) {
        await storage.remove(key);
        return null;
      }
      return (data['books'] as List).map(_book).toList(growable: false);
    } catch (_) {
      await storage.remove(key);
      return null;
    }
  }

  Future<List<Book>> _load(
    String key,
    CancelToken token,
    Future<List<Book>> Function() request,
  ) async {
    try {
      final books = List<Book>.unmodifiable(await request());
      _memory[key] = books;
      await _write(key, books);
      return books;
    } catch (_) {
      if (token.isCancelled) rethrow;
      final cached = _memory[key] ?? await _read(key);
      if (cached != null) return _memory[key] = List.unmodifiable(cached);
      rethrow;
    }
  }

  @override
  Future<List<Book>> popular(
    CancelToken cancelToken, {
    BookLanguage language = BookLanguage.turkish,
    int offset = 0,
  }) => _load(
    'popular:${language.name}:$offset',
    cancelToken,
    () => delegate.popular(cancelToken, language: language, offset: offset),
  );

  @override
  Future<List<Book>> recommendations(
    BookTopic topic,
    CancelToken cancelToken, {
    BookLanguage language = BookLanguage.turkish,
    int offset = 0,
  }) => _load(
    'recommendations:${language.name}:${topic.name}:$offset',
    cancelToken,
    () => delegate.recommendations(
      topic,
      cancelToken,
      language: language,
      offset: offset,
    ),
  );
}
