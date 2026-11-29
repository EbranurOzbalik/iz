import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:iz/core/iz_theme.dart';
import 'package:iz/features/books/book_discovery.dart';
import 'package:iz/features/journal/journal_shell.dart';
import 'package:iz/features/journal/journal_store.dart';
import 'package:iz/features/catalog/movie_catalog.dart';
import 'package:iz/features/journal/reminder_service.dart';

export 'package:iz/features/books/book_search_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final reminders = LocalReminderService();
  await reminders.initialize();
  runApp(IzApp(reminders: reminders));
}

class IzApp extends StatefulWidget {
  const IzApp({
    super.key,
    this.store,
    this.discovery,
    this.movies,
    this.reminders,
  });
  final JournalStore? store;
  final BookDiscoverySource? discovery;
  final MovieCatalog? movies;
  final ReminderService? reminders;
  @override
  State<IzApp> createState() => _IzAppState();
}

class _IzAppState extends State<IzApp> {
  late final store =
      widget.store ?? JournalStore(storage: PreferencesJournalStorage());
  @override
  void dispose() {
    if (widget.store == null) store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'İZ',
    theme: izTheme(Brightness.light),
    darkTheme: izTheme(Brightness.dark),
    locale: const Locale('tr'),
    supportedLocales: const [Locale('tr'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: JournalShell(
      store: store,
      discovery: widget.discovery,
      movies: widget.movies,
      reminders: widget.reminders,
    ),
  );
}
