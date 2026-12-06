import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iz/features/books/book.dart';
import 'package:iz/features/books/book_discovery.dart';
import 'package:iz/features/books/book_discovery_cache.dart';
import 'package:iz/features/books/book_language.dart';

void main() {
  test('book shelves survive restart and preserve catalog identity', () async {
    final storage = _MemoryBookCache();
    final online = _ControlledBookDiscovery();
    final first = CachedBookDiscoverySource(online, storage: storage);
    await first.recommendations(
      BookTopic.fiction,
      CancelToken(),
      language: BookLanguage.turkish,
    );

    final offline = _ControlledBookDiscovery()..failure = StateError('offline');
    final restarted = CachedBookDiscoverySource(offline, storage: storage);
    final books = await restarted.recommendations(
      BookTopic.fiction,
      CancelToken(),
      language: BookLanguage.turkish,
    );

    expect(books.single.title, 'Martı');
    expect(books.single.workKey, '/works/OL1W');
    expect(books.single.coverId, 42);
  });

  test('expired and malformed shelves are removed', () async {
    final storage = _MemoryBookCache();
    var now = DateTime.utc(2026, 12, 1);
    final online = CachedBookDiscoverySource(
      _ControlledBookDiscovery(),
      storage: storage,
      clock: () => now,
      maxAge: const Duration(days: 7),
    );
    await online.popular(CancelToken());
    now = DateTime.utc(2026, 12, 9);
    final offline = _ControlledBookDiscovery()..failure = StateError('offline');
    final expired = CachedBookDiscoverySource(
      offline,
      storage: storage,
      clock: () => now,
      maxAge: const Duration(days: 7),
    );
    await expectLater(expired.popular(CancelToken()), throwsStateError);
    expect(storage.values, isEmpty);

    storage.values['popular:turkish:0'] = '{broken';
    await expectLater(expired.popular(CancelToken()), throwsStateError);
    expect(storage.values, isEmpty);
  });
}

class _ControlledBookDiscovery implements BookDiscoverySource {
  Object? failure;
  final book = Book(
    title: 'Martı',
    authors: ['Richard Bach'],
    workKey: '/works/OL1W',
    editionKey: '/books/OL1M',
    coverId: 42,
  );

  List<Book> _result() {
    if (failure case final error?) throw error;
    return [book];
  }

  @override
  Future<List<Book>> popular(
    CancelToken cancelToken, {
    BookLanguage language = BookLanguage.turkish,
    int offset = 0,
  }) async => _result();

  @override
  Future<List<Book>> recommendations(
    BookTopic topic,
    CancelToken cancelToken, {
    BookLanguage language = BookLanguage.turkish,
    int offset = 0,
  }) async => _result();
}

class _MemoryBookCache implements BookDiscoveryCacheStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> remove(String key) async => values.remove(key);

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
