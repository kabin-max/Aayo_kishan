import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../auth/state/session_controller.dart';
import '../data/post_queue.dart';

@immutable
class PostQueueState {
  const PostQueueState({this.entries = const [], this.sendingId});

  /// Oldest first.
  final List<QueuedListing> entries;
  final String? sendingId;
}

final postQueueStateProvider =
    NotifierProvider<PostQueueController, PostQueueState>(
      PostQueueController.new,
    );

/// Runs the queue for the signed-in farmer. Something must listen to this for
/// it to work: `backgroundWorkProvider` does.
class PostQueueController extends Notifier<PostQueueState> {
  Timer? _next;

  @override
  PostQueueState build() {
    final queue = ref.watch(postQueueProvider);
    final userId = ref.watch(userIdProvider);
    if (userId == null) return const PostQueueState();

    final changes = queue.changes.listen((_) => unawaited(_show()));
    final network = ref.watch(networkStatusProvider).changes.listen((online) {
      if (online) unawaited(sendNow());
    });
    ref.onDispose(() {
      _next?.cancel();
      unawaited(changes.cancel());
      unawaited(network.cancel());
    });
    unawaited(Future.microtask(sendNow));
    return const PostQueueState();
  }

  /// Tries everything now, including what is waiting after an error.
  Future<void> sendNow() => _process(ignoreWait: true);

  Future<void> retry(String id) async {
    await ref.read(postQueueProvider).retry(id);
    await _process();
  }

  /// False when it is already being sent.
  Future<bool> discard(String id) => ref.read(postQueueProvider).discard(id);

  Future<void> _process({bool ignoreWait = false}) async {
    if (!ref.mounted) return;
    final queue = ref.read(postQueueProvider);
    final userId = ref.read(userIdProvider);
    if (userId == null) return;
    try {
      await queue.process(userId, ignoreWait: ignoreWait);
      final next = queue.nextAttempt(await queue.entries(userId));
      if (!ref.mounted) return;
      _next?.cancel();
      if (next != null) {
        final wait = next.difference(ref.read(clockProvider)());
        _next = Timer(
          wait.isNegative ? Duration.zero : wait,
          () => unawaited(_process()),
        );
      }
      await _show();
    } on Exception {
      // Storage trouble. The entries stay; the next start tries again.
    }
  }

  Future<void> _show() async {
    if (!ref.mounted) return;
    final queue = ref.read(postQueueProvider);
    final userId = ref.read(userIdProvider);
    if (userId == null) return;
    final entries = await queue.entries(userId);
    if (!ref.mounted || ref.read(userIdProvider) != userId) return;
    state = PostQueueState(entries: entries, sendingId: queue.sendingId);
  }
}
