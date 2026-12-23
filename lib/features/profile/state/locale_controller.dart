import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/storage/local_store.dart';

const supportedLanguages = ['ne', 'en'];

final localeProvider = NotifierProvider<LocaleController, Locale>(
  LocaleController.new,
);

/// Nepali until the user chooses otherwise. The choice survives sign out.
class LocaleController extends Notifier<Locale> {
  static const _file = '${StorePrefix.device}language.json';

  /// Done once the saved choice is applied.
  late Future<void> loaded;

  @override
  Locale build() {
    loaded = Future.microtask(_load);
    return const Locale('ne');
  }

  Future<void> _load() async {
    final saved = await ref.read(localStoreProvider).readJson(_file);
    final language = saved?['language'];
    if (ref.mounted && supportedLanguages.contains(language)) {
      state = Locale(language! as String);
    }
  }

  /// Applies a language now and at the next start.
  Future<void> use(String language) async {
    if (!supportedLanguages.contains(language)) return;
    state = Locale(language);
    await ref.read(localStoreProvider).writeJson(_file, {'language': language});
  }
}
