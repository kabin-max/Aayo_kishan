import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';

/// What the server does not record by itself. It logs requests on its own.
enum EventType { search, view }

class EventsRepository {
  const EventsRepository(this._api);

  final ApiClient _api;

  /// Never fails: missing one event must not disturb the user.
  Future<void> log(
    EventType type, {
    required int produceTypeId,
    required String district,
  }) async {
    try {
      await _api.run(
        'POST',
        'v1/events',
        body: {
          'type': type.name,
          'produceTypeId': produceTypeId,
          'district': district,
        },
      );
    } on ApiException {
      return;
    }
  }
}
