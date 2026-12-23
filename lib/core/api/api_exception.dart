/// The contract's error codes, plus the ones that start in the app.
enum ErrorCode {
  validationFailed('validation_failed'),
  unauthenticated('unauthenticated'),
  invalidCode('invalid_code'),
  invalidRefreshToken('invalid_refresh_token'),
  forbidden('forbidden'),
  suspended('suspended'),
  wrongRole('wrong_role'),
  profileRequired('profile_required'),
  notFound('not_found'),
  profileExists('profile_exists'),
  duplicateRequest('duplicate_request'),
  invalidStatus('invalid_status'),
  orderExpired('order_expired'),
  insufficientStock('insufficient_stock'),
  listingUnavailable('listing_unavailable'),
  alreadyReviewed('already_reviewed'),
  photoTooLarge('photo_too_large'),
  photoType('photo_type'),
  otpRateLimited('otp_rate_limited'),
  rateLimited('rate_limited'),
  internal('internal'),

  // Never sent by the server.
  offline('app_offline'),
  timeout('app_timeout'),
  photoMissing('app_photo_missing'),
  datePassed('app_date_passed'),
  unknown('app_unknown');

  const ErrorCode(this.wire);

  final String wire;

  static ErrorCode fromWire(Object? wire) =>
      values.firstWhere((c) => c.wire == wire, orElse: () => unknown);
}

class ApiException implements Exception {
  const ApiException(this.code, {this.status});

  final ErrorCode code;
  final int? status;

  /// Whether sending the same thing again later could work.
  bool get isRetryable => switch (code) {
    ErrorCode.offline ||
    ErrorCode.timeout ||
    ErrorCode.rateLimited ||
    ErrorCode.internal => true,
    ErrorCode.unknown => status == null || status! < 400 || status! >= 500,
    _ => false,
  };

  bool get isConnection =>
      code == ErrorCode.offline || code == ErrorCode.timeout;

  /// Leaves out the server's message, which could hold personal data.
  @override
  String toString() => 'ApiException(${code.name}, $status)';
}
