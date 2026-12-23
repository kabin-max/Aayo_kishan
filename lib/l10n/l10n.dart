import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;

import '../core/api/api_exception.dart';
import '../core/device/coarse_location.dart';
import '../core/device/photo_picker.dart';
import '../features/listings/data/listing.dart';
import '../features/listings/data/produce_type.dart';
import '../features/listings/state/listing_draft.dart';
import '../features/orders/data/order.dart';
import 'app_localizations.dart';

export 'app_localizations.dart';

/// Pass these to `MaterialApp`, not `AppLocalizations.localizationsDelegates`:
/// those hold the texts for Flutter's older Material widgets, not for the
/// `material_ui` package.
const kisanLocalizationsDelegates = <LocalizationsDelegate<Object?>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

extension LocalizedContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Text for values that come from code, so that no screen shows a raw one.
extension KisanTexts on AppLocalizations {
  bool get isNepali => localeName == 'ne';

  String error(ErrorCode code) => switch (code) {
    ErrorCode.validationFailed => errorValidationFailed,
    ErrorCode.unauthenticated => errorUnauthenticated,
    ErrorCode.invalidCode => errorInvalidCode,
    ErrorCode.invalidRefreshToken => errorInvalidRefreshToken,
    ErrorCode.forbidden => errorForbidden,
    ErrorCode.suspended => errorSuspended,
    ErrorCode.wrongRole => errorWrongRole,
    ErrorCode.profileRequired => errorProfileRequired,
    ErrorCode.notFound => errorNotFound,
    ErrorCode.profileExists => errorProfileExists,
    ErrorCode.duplicateRequest => errorDuplicateRequest,
    ErrorCode.invalidStatus => errorInvalidStatus,
    ErrorCode.orderExpired => errorOrderExpired,
    ErrorCode.insufficientStock => errorInsufficientStock,
    ErrorCode.listingUnavailable => errorListingUnavailable,
    ErrorCode.alreadyReviewed => errorAlreadyReviewed,
    ErrorCode.photoTooLarge => errorPhotoTooLarge,
    ErrorCode.photoType => errorPhotoType,
    ErrorCode.otpRateLimited => errorOtpRateLimited,
    ErrorCode.rateLimited => errorRateLimited,
    ErrorCode.internal => errorInternal,
    ErrorCode.offline => errorOffline,
    ErrorCode.timeout => errorTimeout,
    ErrorCode.photoMissing => errorPhotoMissing,
    ErrorCode.datePassed => errorDatePassed,
    ErrorCode.unknown => errorUnknown,
  };

  /// For anything a controller throws.
  String errorFrom(Object thrown) => switch (thrown) {
    ApiException(:final code) => error(code),
    PhotoException(:final problem) => switch (problem) {
      PhotoProblem.permission => photoPermission,
      PhotoProblem.unreadable => photoFailed,
    },
    LocationException(:final problem) => switch (problem) {
      LocationProblem.denied => locationDenied,
      LocationProblem.blocked => locationBlocked,
      LocationProblem.off => locationOff,
      LocationProblem.imprecise => locationImprecise,
      LocationProblem.unavailable => locationUnavailable,
    },
    _ => errorUnknown,
  };

  String orderStatus(OrderStatus status) => switch (status) {
    OrderStatus.requested => statusRequested,
    OrderStatus.accepted => statusAccepted,
    OrderStatus.declined => statusDeclined,
    OrderStatus.expired => statusExpired,
    OrderStatus.completed => statusCompleted,
    OrderStatus.cancelled => statusCancelled,
  };

  String listingStatus(ListingStatus status) => switch (status) {
    ListingStatus.active => listingActive,
    ListingStatus.soldOut => listingSoldOut,
    ListingStatus.closed => listingClosed,
    ListingStatus.hidden => listingHidden,
  };

  String category(ProduceCategory? category) => switch (category) {
    null => categoryAll,
    ProduceCategory.leafy => categoryLeafy,
    ProduceCategory.root => categoryRoot,
    ProduceCategory.fruiting => categoryFruiting,
    ProduceCategory.other => categoryOther,
  };

  String draftProblem(DraftProblem problem) => switch (problem) {
    DraftProblem.photo => draftPhotoMissing,
    DraftProblem.produce => draftProduceMissing,
    DraftProblem.quantity => draftQuantityInvalid,
    DraftProblem.price => draftPriceInvalid,
    DraftProblem.quantityTooHigh || DraftProblem.priceTooHigh => amountTooHigh,
    DraftProblem.date => draftDateInvalid,
    DraftProblem.dateTooFar => draftDateTooFar,
    DraftProblem.place => draftPlaceMissing,
    DraftProblem.placeTooLong => nameTooLong,
  };
}
