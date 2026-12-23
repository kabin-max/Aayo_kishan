import '../../../core/api/api_client.dart';
import '../../../core/limits.dart';

enum ReportTarget { listing, user }

class ReportsRepository {
  const ReportsRepository(this._api);

  final ApiClient _api;

  Future<void> send(ReportTarget target, String targetId, String reason) async {
    Limits.check(Limits.isText(reason));
    await _api.run(
      'POST',
      'v1/reports',
      body: {
        'targetType': target.name,
        'targetId': targetId,
        'reason': reason.trim(),
      },
    );
  }
}
