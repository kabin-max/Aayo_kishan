import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/device/photo_picker.dart';
import '../../../core/format/nepal_time.dart';
import '../../../core/providers.dart';
import '../../../core/state/paged_controller.dart';
import '../../../core/storage/local_store.dart';
import '../../auth/state/session_controller.dart';
import 'listing_draft.dart';
import 'post_queue_controller.dart';

final listingDraftProvider =
    AsyncNotifierProvider<ListingDraftController, ListingDraft>(
      ListingDraftController.new,
      retry: noRetry,
    );

/// The Add produce form. Saved as it changes, because Android may close the
/// app while the camera is open.
class ListingDraftController extends AsyncNotifier<ListingDraft> {
  static const _file = '${StorePrefix.draft}listing.json';
  static const _photoFile = '${StorePrefix.draft}listing.jpg';
  static const _defaultDays = 3;

  bool _submitting = false;

  @override
  Future<ListingDraft> build() async {
    final userId = ref.watch(userIdProvider);
    final store = ref.watch(localStoreProvider);
    final queue = ref.watch(postQueueProvider);
    final fresh = _fresh();
    final json = await store.readJson(_file);
    if (json == null || userId == null) return fresh;
    final ListingDraft saved;
    try {
      saved = ListingDraft.fromJson(json, await store.read(_photoFile));
    } on Object {
      return fresh;
    }
    // The app stopped after posting but before clearing the form.
    final queued = await queue.entries(userId);
    return queued.any((e) => e.id == saved.id) ? fresh : saved;
  }

  ListingDraft _fresh() {
    final today = nepalToday(ref.read(clockProvider)());
    final profile = ref.read(sessionProvider).profile;
    return ListingDraft(
      id: const Uuid().v4(),
      availableUntil: DateTime(
        today.year,
        today.month,
        today.day + _defaultDays,
      ),
      district: profile?.district ?? '',
      municipality: profile?.municipality ?? '',
    );
  }

  Future<void> edit(ListingDraft Function(ListingDraft draft) change) async {
    await future;
    if (!ref.mounted) return;
    final draft = change(state.requireValue);
    state = AsyncData(draft);
    await ref.read(localStoreProvider).writeJson(_file, draft.toJson());
  }

  /// Throws [PhotoException].
  Future<void> addPhoto(PhotoSource source) async =>
      _usePhoto(await ref.read(photoPickerProvider).pick(source));

  /// Call when the form opens.
  Future<void> recoverPhoto() async =>
      _usePhoto(await ref.read(photoPickerProvider).recoverLost());

  Future<void> _usePhoto(Uint8List? original) async {
    if (original == null || !ref.mounted) return;
    final photo = await ref.read(photoCompressorProvider).compress(original);
    if (!ref.mounted) return;
    await ref.read(localStoreProvider).write(_photoFile, photo);
    await edit((draft) => draft.copyWith(photo: photo));
  }

  /// Marks the pickup point where the farmer stands now. Throws
  /// `LocationException`.
  Future<void> addLocation() async {
    final id = (await future).id;
    if (!ref.mounted) return;
    final location = await ref.read(pickupLocationProvider).current();
    if (!ref.mounted) return;
    // Finding the point takes a while. If this listing was posted meanwhile,
    // the point must not end up in the next one.
    await edit(
      (draft) => draft.id == id ? draft.copyWith(location: location) : draft,
    );
  }

  Future<void> removeLocation() => edit((draft) => draft.withoutLocation());

  /// Saves the listing for posting and empties the form. Returns what is
  /// missing, or an empty set. Sending goes on by itself: follow it in
  /// `postQueueStateProvider`.
  Future<Set<DraftProblem>> submit() async {
    final draft = await future;
    final userId = ref.read(userIdProvider);
    if (_submitting || userId == null) return const {};
    final problems = draft.problems(ref.read(clockProvider)());
    if (problems.isNotEmpty) return problems;
    _submitting = true;
    try {
      await ref
          .read(postQueueProvider)
          .add(userId, draft.toListing(), draft.photo!);
      if (!ref.mounted) return const {};
      await clear();
      if (!ref.mounted) return const {};
      unawaited(ref.read(postQueueStateProvider.notifier).sendNow());
      return const {};
    } finally {
      _submitting = false;
    }
  }

  Future<void> clear() async {
    final store = ref.read(localStoreProvider);
    state = AsyncData(_fresh());
    await store.delete(_file);
    await store.delete(_photoFile);
  }
}
