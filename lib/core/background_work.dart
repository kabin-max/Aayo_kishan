import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/state/session_controller.dart';
import '../features/listings/state/post_queue_controller.dart';
import '../features/orders/state/orders_controller.dart';
import 'api/api_exception.dart';
import '../features/auth/state/session.dart';
import 'providers.dart';

/// Work that runs while the app is open: posting saved listings, finishing
/// sign outs and keeping the push address up to date. The app's root widget must watch this once.
final backgroundWorkProvider = Provider<void>((ref) {
  ref.listen(postQueueStateProvider, (_, _) {});

  void finishSignOuts() {
    if (ref.read(sessionProvider) is SessionLoading) return;
    unawaited(ref.read(endingSessionsProvider).run());
    if (ref.read(sessionProvider) is SignedOut) {
      unawaited(ref.read(pushCleanupProvider).retry());
    }
  }

  final lifecycle = AppLifecycleListener(
    onResume: () {
      unawaited(ref.read(postQueueStateProvider.notifier).sendNow());
      finishSignOuts();
      if (ref.read(serverOrdersProvider.exists) &&
          ref.read(sessionProvider) is SignedIn) {
        unawaited(
          refreshOrdersQuietly(ref.read(serverOrdersProvider.notifier)),
        );
      }
    },
  );
  ref.onDispose(lifecycle.dispose);

  // Until then, an earlier owner's entries may still be there.
  final isLoading = ref.watch(
    sessionProvider.select((s) => s is SessionLoading),
  );
  if (isLoading) return;
  finishSignOuts();
  final online = ref.watch(networkStatusProvider).changes.listen((online) {
    if (online) finishSignOuts();
  });
  ref.onDispose(online.cancel);

  if (ref.watch(userIdProvider) == null) return;
  final push = ref.watch(pushServiceProvider);
  final tokens = ref.watch(deviceTokensRepositoryProvider);
  final cleanup = ref.watch(pushCleanupProvider);
  // Registers at every start: the server ties the address to this sign in and
  // drops old ones.
  String? unsent;
  Future<void> register(String? token) async {
    unsent = token;
    if (token == null) return;
    try {
      await tokens.register(token);
      if (unsent == token) unsent = null;
      await cleanup.notNeeded();
    } on ApiException {
      return; // Tried again when the internet is back, or at the next start.
    }
  }

  unawaited(cleanup.settled.then((_) => push.token()).then(register));
  final changes = push.tokenChanges.listen(
    (token) => unawaited(register(token)),
  );
  final network = ref.watch(networkStatusProvider).changes.listen((online) {
    if (online && unsent != null) unawaited(register(unsent));
  });
  ref.onDispose(() {
    unawaited(changes.cancel());
    unawaited(network.cancel());
  });
});
