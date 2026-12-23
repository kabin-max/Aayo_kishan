import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/storage/local_store.dart';
import '../../profile/data/profile.dart';
import '../data/auth_repository.dart';
import '../data/phone_number.dart';
import '../../profile/state/locale_controller.dart';
import 'session.dart';

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);

/// Everything that belongs to one user watches this, so it starts empty for
/// the next one.
final userIdProvider = Provider<String?>(
  (ref) => ref.watch(sessionProvider.select((s) => s.profile?.id)),
);

final roleProvider = Provider<UserRole?>(
  (ref) => ref.watch(sessionProvider.select((s) => s.profile?.role)),
);

class SessionController extends Notifier<SessionState> {
  static const _installedMarker = '${StorePrefix.device}installed.json';

  bool _signingOut = false;

  @override
  SessionState build() {
    final expired = ref
        .watch(apiClientProvider)
        .onSessionExpired
        .listen((_) => unawaited(_expire()));
    ref.onDispose(expired.cancel);
    unawaited(Future.microtask(_restore));
    return const SessionLoading();
  }

  Future<void> _restore() async {
    final tokens = ref.read(tokenStoreProvider);
    final auth = ref.read(authRepositoryProvider);
    try {
      await ref.read(localeProvider.notifier).loaded;
    } on Exception {
      // Storage trouble must not keep the app on the loading screen.
    }
    if (!ref.mounted) return;
    if (await _forgetOldInstall()) await tokens.load();
    if (tokens.current == null) {
      if (ref.mounted) state = const SignedOut();
      return;
    }
    final saved = await auth.savedProfile();
    if (!ref.mounted) return;
    if (saved != null) state = SignedIn(saved);
    await reloadProfile();
  }

  /// The iOS keychain outlives the app. After a reinstall, nothing of an
  /// earlier owner may come back. Returns false if it could not be deleted,
  /// and the saved sign in must not be used.
  Future<bool> _forgetOldInstall() async {
    final store = ref.read(localStoreProvider);
    final secure = ref.read(secureStoreProvider);
    try {
      if (await store.readJson(_installedMarker) != null) return true;
    } on Exception {
      return true; // Cannot tell, so keep the user signed in.
    }
    try {
      await secure.deleteAll();
      await store.writeJson(_installedMarker, {'installed': true});
      return true;
    } on Exception {
      return false; // Tried again at the next start.
    }
  }

  /// Fetches the profile again. Without internet, the saved one stays.
  Future<void> reloadProfile() async {
    final tokens = ref.read(tokenStoreProvider);
    final generation = tokens.generation;
    try {
      final profile = await ref.read(profileRepositoryProvider).get();
      await _signedIn(profile);
    } on ApiException {
      if (!ref.mounted || state is SignedIn) return;
      if (tokens.generation != generation) return;
      // No saved profile means setup was never finished. If it was, on
      // another phone, creating it again finds the existing one.
      state = const NeedsProfile();
    }
  }

  /// [phone] must come from `normalizePhone`.
  Future<CodeChallenge> sendCode(String phone) =>
      ref.read(authRepositoryProvider).sendCode(phone);

  /// Takes the challenge from the latest [sendCode].
  Future<void> verify(CodeChallenge challenge, String code) async {
    final digits = toAsciiDigits(code).trim();
    if (!RegExp(r'^\d{6}$').hasMatch(digits)) {
      throw const ApiException(ErrorCode.invalidCode);
    }
    final profile = await ref
        .read(authRepositoryProvider)
        .verify(challenge, digits);
    if (!ref.mounted) return;
    if (profile == null) {
      state = const NeedsProfile();
      return;
    }
    await _signedIn(profile);
    if (!ref.mounted) return;
    await ref.read(localeProvider.notifier).use(profile.language);
  }

  Future<void> createProfile({
    required UserRole role,
    required String fullName,
    required String district,
    required String municipality,
  }) async {
    final profiles = ref.read(profileRepositoryProvider);
    Profile profile;
    try {
      profile = await profiles.create(
        role: role,
        fullName: fullName.trim(),
        district: district.trim(),
        municipality: municipality.trim(),
        language: ref.read(localeProvider).languageCode,
      );
    } on ApiException catch (error) {
      // An earlier try got through, but its answer was lost.
      if (error.code != ErrorCode.profileExists) rethrow;
      profile = await profiles.get();
    }
    await _signedIn(profile);
  }

  Future<void> updateProfile({
    String? fullName,
    String? district,
    String? municipality,
  }) async {
    final profile = await ref
        .read(profileRepositoryProvider)
        .update(
          fullName: fullName?.trim(),
          district: district?.trim(),
          municipality: municipality?.trim(),
        );
    await _signedIn(profile);
  }

  /// Changes the app at once. The server only needs it for notifications, so
  /// a failure there is ignored.
  Future<void> changeLanguage(String language) async {
    await ref.read(localeProvider.notifier).use(language);
    if (!ref.mounted || state is! SignedIn) return;
    try {
      final profile = await ref
          .read(profileRepositoryProvider)
          .update(language: language);
      await _signedIn(profile);
    } on ApiException {
      return;
    }
  }

  /// Signs out this phone at once, even without internet. The server hears
  /// about it in the background, later if it has to.
  Future<void> signOut() async {
    final tokens = ref.read(tokenStoreProvider).current;
    final ending = ref.read(endingSessionsProvider);
    if (tokens != null) unawaited(ending.add(tokens).then((_) => ending.run()));
    _signingOut = true;
    try {
      await _forget(keepUnsent: false);
    } finally {
      _signingOut = false;
      if (ref.mounted) state = const SignedOut();
    }
  }

  /// Throws and stays signed in if the server did not confirm, so nobody
  /// believes a lost phone is signed out when it is not.
  Future<void> signOutEverywhere() async {
    await ref.read(authRepositoryProvider).signOutEverywhere();
    await _forget(keepUnsent: false);
    if (ref.mounted) state = const SignedOut();
  }

  /// Unsent listings and unanswered requests stay, in case the same person
  /// signs in again. Anyone else signing in removes them.
  Future<void> _expire() async {
    if (_signingOut) return;
    await _forget(keepUnsent: true);
    if (ref.mounted) state = const SignedOut(expired: true);
  }

  Future<void> _signedIn(Profile profile) async {
    if (!ref.mounted) return;
    final tokens = ref.read(tokenStoreProvider);
    final auth = ref.read(authRepositoryProvider);
    final requests = ref.read(pendingRequestsProvider);
    final generation = tokens.generation;
    await ref.read(postQueueProvider).keepOnly(profile.id);
    await requests.keepOnly(profile.id);
    if (tokens.generation != generation) return;
    await auth.saveProfile(profile);
    if (tokens.generation != generation) {
      // Signed out while saving.
      await auth.saveProfile(null);
      return;
    }
    if (ref.mounted) state = SignedIn(profile);
  }

  Future<void> _forget({required bool keepUnsent}) async {
    final auth = ref.read(authRepositoryProvider);
    final photos = ref.read(photoPickerProvider);
    final store = ref.read(localStoreProvider);
    // First, so that answers still on their way are dropped.
    final cleared = ref.read(tokenStoreProvider).clear();
    unawaited(ref.read(pushCleanupProvider).start());
    await cleared;
    await auth.saveProfile(null);
    await photos.clearLeftovers();
    await store.deleteWhere(
      (name) =>
          !name.startsWith(StorePrefix.device) &&
          !(keepUnsent &&
              (name.startsWith(StorePrefix.queue) ||
                  name.startsWith(StorePrefix.request))),
    );
  }
}
