import 'package:flutter/foundation.dart';

import '../../profile/data/profile.dart';

@immutable
sealed class SessionState {
  const SessionState();

  Profile? get profile => null;
}

/// The app is starting and does not know yet.
class SessionLoading extends SessionState {
  const SessionLoading();
}

class SignedOut extends SessionState {
  const SignedOut({this.expired = false});

  /// True when the server ended the session, so the screen can say why.
  final bool expired;
}

/// Signed in, but the user has not chosen a role yet.
class NeedsProfile extends SessionState {
  const NeedsProfile();
}

class SignedIn extends SessionState {
  const SignedIn(this.profile);

  @override
  final Profile profile;
}
