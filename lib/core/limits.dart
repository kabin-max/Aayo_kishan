import 'api/api_exception.dart';

/// The contract's limits. The app checks them before sending, so the user
/// hears about a problem without waiting for the server.
abstract final class Limits {
  /// Kilograms and rupees.
  static const maxAmount = 100000;

  /// Names of people and places.
  static const nameLength = 80;

  /// Comments and report reasons.
  static const textLength = 1000;
  static const pushTokenLength = 1000;
  static const searchLength = 100;
  static const maxDaysAhead = 365;

  static bool isAmount(double value) =>
      value > 0 && value <= maxAmount && _hasTwoDecimals(value);

  /// Whether a trimmed, required name fits.
  static bool isName(String text) => isText(text, max: nameLength);

  static bool isText(String text, {int max = textLength}) {
    final length = text.trim().runes.length;
    return length >= 1 && length <= max;
  }

  static bool _hasTwoDecimals(double value) =>
      value == (value * 100).round() / 100;

  /// Throws what the server would answer.
  static void check(bool isValid) {
    if (!isValid) throw const ApiException(ErrorCode.validationFailed);
  }
}
