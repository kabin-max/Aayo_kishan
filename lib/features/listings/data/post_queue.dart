import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/format/nepal_time.dart';
import '../../../core/storage/local_store.dart';
import 'listings_repository.dart';

/// A listing waiting to be posted.
@immutable
class QueuedListing {
  const QueuedListing({
    required this.userId,
    required this.listing,
    required this.addedAt,
    this.photoKey,
    this.attempts = 0,
    this.nextAttemptAt,
    this.failure,
  });

  factory QueuedListing.fromJson(Json json) => QueuedListing(
    userId: json['userId']! as String,
    listing: NewListing.fromJson(json['listing']! as Json),
    addedAt: asTime(json['addedAt']),
    photoKey: json['photoKey'] as String?,
    attempts: json['attempts']! as int,
    nextAttemptAt: json['nextAttemptAt'] == null
        ? null
        : asTime(json['nextAttemptAt']),
    failure: json['failure'] == null
        ? null
        : ErrorCode.fromWire(json['failure']),
  );

  final String userId;
  final NewListing listing;
  final DateTime addedAt;

  /// Set once the photo is uploaded, so a retry does not upload it again.
  final String? photoKey;
  final int attempts;
  final DateTime? nextAttemptAt;

  /// Why it stopped. It then waits for the user to retry or remove it.
  final ErrorCode? failure;

  String get id => listing.id;

  Json toJson() => {
    'userId': userId,
    'listing': listing.toJson(),
    'addedAt': addedAt.toUtc().toIso8601String(),
    'photoKey': photoKey,
    'attempts': attempts,
    'nextAttemptAt': nextAttemptAt?.toUtc().toIso8601String(),
    'failure': failure?.wire,
  };

  QueuedListing _with({
    required String? photoKey,
    int attempts = 0,
    DateTime? nextAttemptAt,
    ErrorCode? failure,
  }) => QueuedListing(
    userId: userId,
    listing: listing,
    addedAt: addedAt,
    photoKey: photoKey,
    attempts: attempts,
    nextAttemptAt: nextAttemptAt,
    failure: failure,
  );
}

/// Keeps new listings on the phone until the server has them.
///
/// An entry is deleted only after the server confirms it. If the app stops in
/// between, the entry is sent again with the same listing id, and the server
/// answers with the listing it already made.
class PostQueue {
  PostQueue({
    required this._store,
    required this._photos,
    required this._listings,
    DateTime Function()? now,
    Random? random,
  }) : _now = now ?? DateTime.now,
       _random = random ?? Random();

  static const _firstWait = Duration(seconds: 10);
  static const _longestWait = Duration(minutes: 30);

  final LocalStore _store;
  final PhotosRepository _photos;
  final ListingsRepository _listings;
  final DateTime Function() _now;
  final Random _random;
  final _changes = StreamController<void>.broadcast();
  final _posted = StreamController<String>.broadcast();
  Future<void>? _running;
  String? _sendingId;

  Stream<void> get changes => _changes.stream;

  /// Ids of listings the server has confirmed.
  Stream<String> get posted => _posted.stream;

  /// The listing being sent now.
  String? get sendingId => _sendingId;

  static String _entryName(String id) => '${StorePrefix.queue}$id.json';
  static String _photoName(String id) => '${StorePrefix.queue}$id.jpg';

  Future<List<QueuedListing>> entries(String userId) async => [
    for (final entry in await _all())
      if (entry.userId == userId) entry,
  ];

  Future<List<QueuedListing>> _all() async {
    final found = <QueuedListing>[];
    for (final name in await _store.names()) {
      if (!name.startsWith(StorePrefix.queue) || !name.endsWith('.json')) {
        continue;
      }
      final json = await _store.readJson(name);
      if (json == null) continue;
      try {
        found.add(QueuedListing.fromJson(json));
      } on Object {
        continue; // Damaged entry: leave the others working.
      }
    }
    return found..sort((a, b) => a.addedAt.compareTo(b.addedAt));
  }

  /// Saves a listing. Adding the same id twice keeps the first.
  Future<void> add(String userId, NewListing listing, Uint8List photo) async {
    if (await _store.read(_entryName(listing.id)) != null) return;
    // The entry goes last: without it, the photo alone means nothing.
    await _store.write(_photoName(listing.id), photo);
    await _store.writeJson(
      _entryName(listing.id),
      QueuedListing(userId: userId, listing: listing, addedAt: _now()).toJson(),
    );
    _changed();
  }

  /// Removes an unsent listing. False when it is being sent right now.
  Future<bool> discard(String id) async {
    if (_sendingId == id) return false;
    await _delete(id);
    _changed();
    return true;
  }

  /// Tries a stopped listing again from the start, photo included.
  Future<void> retry(String id) async {
    for (final entry in await _all()) {
      if (entry.id == id) await _save(entry._with(photoKey: null));
    }
    _changed();
  }

  /// Removes what other accounts left on this phone.
  Future<void> keepOnly(String userId) async {
    for (final entry in await _all()) {
      if (entry.userId != userId) await _delete(entry.id);
    }
  }

  DateTime? nextAttempt(List<QueuedListing> entries) {
    DateTime? next;
    for (final entry in entries) {
      final at = entry.nextAttemptAt;
      if (entry.failure != null || at == null) continue;
      if (next == null || at.isBefore(next)) next = at;
    }
    return next;
  }

  /// Sends everything that is due, one at a time. With [ignoreWait], also
  /// what is waiting after an error, for when the internet comes back.
  Future<void> process(String userId, {bool ignoreWait = false}) async {
    if (ignoreWait) {
      for (final entry in await entries(userId)) {
        if (entry.failure == null &&
            entry.nextAttemptAt != null &&
            entry.id != _sendingId) {
          await _save(
            entry._with(photoKey: entry.photoKey, attempts: entry.attempts),
          );
        }
      }
    }
    final running = _running;
    if (running != null) {
      await running;
      // That run may have ended before it saw the newest entry.
      if (_running != null) return _running;
    }
    return _running = _processDue(userId).whenComplete(() {
      _running = null;
    });
  }

  Future<void> _processDue(String userId) async {
    while (true) {
      final now = _now();
      final due = (await entries(userId)).where(
        (e) =>
            e.failure == null &&
            (e.nextAttemptAt == null || !e.nextAttemptAt!.isAfter(now)),
      );
      if (due.isEmpty) return;
      final entry = due.first;
      _sendingId = entry.id;
      _changed();
      var goOn = true;
      try {
        // It may have been discarded just before it was marked as sending.
        if (await _store.read(_entryName(entry.id)) != null) {
          goOn = await _send(entry);
        }
      } finally {
        _sendingId = null;
        _changed();
      }
      if (!goOn) return;
    }
  }

  /// Returns false when the rest of the queue should wait too.
  Future<bool> _send(QueuedListing entry) async {
    var photoKey = entry.photoKey;
    try {
      if (photoKey == null) {
        final photo = await _store.read(_photoName(entry.id));
        if (photo == null) throw const ApiException(ErrorCode.photoMissing);
        // Only before the first try. Afterwards the listing may already exist,
        // and the server still confirms it.
        if (entry.listing.availableUntil.isBefore(nepalToday(_now()))) {
          throw const ApiException(ErrorCode.datePassed);
        }
        photoKey = await _photos.upload(photo);
        await _save(entry._with(photoKey: photoKey, attempts: entry.attempts));
      }
      await _listings.create(entry.listing, photoKey: photoKey);
      await _delete(entry.id);
      if (!_posted.isClosed) _posted.add(entry.id);
      return true;
    } on ApiException catch (error) {
      // Signed out: leave the entry as it is for the next sign in.
      if (error.code == ErrorCode.unauthenticated) return false;
      if (!error.isRetryable) {
        await _save(entry._with(photoKey: photoKey, failure: error.code));
        return true;
      }
      final attempts = entry.attempts + 1;
      await _save(
        entry._with(
          photoKey: photoKey,
          attempts: attempts,
          nextAttemptAt: _now().add(_wait(attempts)),
        ),
      );
      return !error.isConnection;
    }
  }

  /// Doubles each time, with some randomness so phones do not all retry at
  /// once after an outage.
  Duration _wait(int attempts) {
    final base = _firstWait * pow(2, min(attempts - 1, 10));
    final capped = base > _longestWait ? _longestWait : base;
    return capped * (0.8 + _random.nextDouble() * 0.4);
  }

  /// Never brings back an entry that was deleted meanwhile.
  Future<void> _save(QueuedListing entry) => _store.writeJson(
    _entryName(entry.id),
    entry.toJson(),
    onlyIfExists: true,
  );

  Future<void> _delete(String id) async {
    await _store.delete(_entryName(id));
    await _store.delete(_photoName(id));
  }

  void _changed() {
    if (!_changes.isClosed) _changes.add(null);
  }

  void close() {
    unawaited(_changes.close());
    unawaited(_posted.close());
  }
}
