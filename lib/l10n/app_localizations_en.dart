// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Kisan';

  @override
  String get languageNepali => 'नेपाली';

  @override
  String get languageEnglish => 'English';

  @override
  String get actionContinue => 'Continue';

  @override
  String get actionSave => 'Save';

  @override
  String get actionAdd => 'Add';

  @override
  String get actionChange => 'Change';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionClose => 'Close';

  @override
  String get actionBack => 'Back';

  @override
  String get actionRetry => 'Try again';

  @override
  String get actionRefresh => 'Refresh';

  @override
  String get loading => 'Loading';

  @override
  String get loadFailed => 'Could not open';

  @override
  String get unitKg => 'kg';

  @override
  String quantityKg(String quantity) {
    return '$quantity kg';
  }

  @override
  String pricePerKg(String price) {
    return '$price per kg';
  }

  @override
  String distanceKm(String distance) {
    return '$distance km away';
  }

  @override
  String placeName(String municipality, String district) {
    return '$municipality, $district';
  }

  @override
  String get offlineBanner => 'No internet';

  @override
  String savedCached(String time) {
    return 'Could not refresh. List from $time.';
  }

  @override
  String offlineCached(String time) {
    return 'No internet. List from $time.';
  }

  @override
  String get welcomeTitle => 'Straight from the farmer';

  @override
  String get phoneLabel => 'Mobile number';

  @override
  String get phoneInvalid => 'Enter a 10-digit number starting with 9.';

  @override
  String get sendCode => 'Send code';

  @override
  String get codeTitle => 'Enter the code';

  @override
  String get codeLabel => 'Code from SMS';

  @override
  String codeSentTo(String phone) {
    return 'Code sent to $phone';
  }

  @override
  String get verifyCode => 'Verify';

  @override
  String get resendCode => 'Send again';

  @override
  String resendCodeIn(String seconds) {
    return 'Send again in $seconds s';
  }

  @override
  String get changePhone => 'Change number';

  @override
  String get sessionExpired => 'Please sign in again.';

  @override
  String get chooseRole => 'What do you want to do?';

  @override
  String get roleFarmer => 'Sell';

  @override
  String get roleConsumer => 'Buy';

  @override
  String get roleFixed => 'This cannot be changed later.';

  @override
  String get roleFarmerName => 'Farmer';

  @override
  String get roleConsumerName => 'Buyer';

  @override
  String get roleNewOnly => 'Only for your first time here.';

  @override
  String get roleMissing => 'Choose Sell or Buy.';

  @override
  String get setupTitle => 'Your details';

  @override
  String get welcomeBody => 'Enter your mobile number to start.';

  @override
  String get phonePrivacy =>
      'Your number is shown only after an order is accepted.';

  @override
  String get codeIncomplete => 'Enter the 6-digit code.';

  @override
  String get codeNewestOnly => 'Only the newest code works.';

  @override
  String get tabProduce => 'My produce';

  @override
  String get tabRequests => 'Requests';

  @override
  String get tabBrowse => 'Browse';

  @override
  String get tabOrders => 'My orders';

  @override
  String get tabProfile => 'Profile';

  @override
  String get profileTitle => 'Profile';

  @override
  String get fullNameLabel => 'Full name';

  @override
  String get districtLabel => 'District';

  @override
  String get municipalityLabel => 'Municipality';

  @override
  String get languageLabel => 'Language';

  @override
  String get fieldRequired => 'Fill this in.';

  @override
  String get profileSaved => 'Saved';

  @override
  String get signOut => 'Sign out';

  @override
  String get signOutConfirm =>
      'Unsent listings will be removed from this phone.';

  @override
  String get signOutEverywhere => 'Sign out on all phones';

  @override
  String get signOutEverywhereConfirm => 'This phone is signed out too.';

  @override
  String get myProduceTitle => 'My produce';

  @override
  String get myProduceEmpty => 'Nothing listed yet';

  @override
  String get myProduceEmptyBody =>
      'Add a photo, the kg and a price to start selling.';

  @override
  String get myProducePast => 'No longer on sale';

  @override
  String onSaleCount(String count) {
    return 'On sale: $count';
  }

  @override
  String get addProduce => 'Add produce';

  @override
  String remainingKg(String quantity) {
    return '$quantity kg left';
  }

  @override
  String pendingRequests(String count) {
    return 'New requests: $count';
  }

  @override
  String get closeListing => 'Stop selling';

  @override
  String get closeListingConfirm =>
      'This removes the listing. It cannot be reopened.';

  @override
  String get listingActive => 'On sale';

  @override
  String get listingSoldOut => 'Sold out';

  @override
  String get listingClosed => 'Closed';

  @override
  String get listingHidden => 'Removed by the Kisan team';

  @override
  String get queueWaiting => 'Posts when you are online';

  @override
  String get queueOfflineForm =>
      'No internet. Fill this in now. It posts when you are back online.';

  @override
  String get queueSending => 'Posting';

  @override
  String get queueFailed => 'Not posted';

  @override
  String get queueDiscard => 'Remove';

  @override
  String get queueDiscardConfirm =>
      'This listing is removed from the phone and will not be posted.';

  @override
  String get queueSavedOffline =>
      'No internet. Your listing is saved and will post when you are back online.';

  @override
  String get photoAdd => 'Add photo';

  @override
  String get photoTake => 'Take photo';

  @override
  String get photoChoose => 'Choose from gallery';

  @override
  String get photoChange => 'Change photo';

  @override
  String get photoLabel => 'Photo of the produce';

  @override
  String get chooseProduce => 'What are you selling?';

  @override
  String get produceShowAll => 'More vegetables';

  @override
  String get quantityLabel => 'How many kg?';

  @override
  String get priceLabel => 'Price per kg';

  @override
  String get priceMore => 'Higher price';

  @override
  String get priceLess => 'Lower price';

  @override
  String get priceType => 'Type the price';

  @override
  String get typeNumberHint => 'You can also tap the number and type it.';

  @override
  String get availableUntilLabel => 'Available until';

  @override
  String get pickupLabel => 'Pickup point';

  @override
  String get placeAndDate => 'Place and date';

  @override
  String get useMyLocation => 'Mark where I am now';

  @override
  String get locationAdded => 'Pickup point marked';

  @override
  String get locationAgain => 'Mark it again';

  @override
  String get locationFinding => 'Finding your location…';

  @override
  String get locationRemove => 'Remove this point';

  @override
  String get locationPrivacy =>
      'A buyer sees this point only after you accept.';

  @override
  String get postListing => 'Post';

  @override
  String get listingPosted => 'Posted';

  @override
  String get draftPhotoMissing => 'Add a photo.';

  @override
  String get draftProduceMissing => 'Choose the produce.';

  @override
  String get draftQuantityInvalid => 'Enter the kg.';

  @override
  String get draftPriceInvalid => 'Enter the price.';

  @override
  String get draftDateInvalid => 'Choose today or a later date.';

  @override
  String get draftPlaceMissing => 'Enter the district and municipality.';

  @override
  String get requestsTitle => 'Requests';

  @override
  String get requestsEmpty => 'No requests yet';

  @override
  String get requestsEmptyBody =>
      'When someone wants to buy your produce, it appears here.';

  @override
  String get requestsHint => 'Answer within 24 hours';

  @override
  String get requestNew => 'New request';

  @override
  String get requestsToHandOver => 'To hand over';

  @override
  String get requestsOlder => 'Older';

  @override
  String get acceptOrder => 'Accept';

  @override
  String get declineOrder => 'Decline';

  @override
  String get declineOrderConfirm =>
      'Decline this request? This cannot be undone.';

  @override
  String answerBefore(String time) {
    return 'Answer by $time';
  }

  @override
  String get browseTitle => 'Fresh produce';

  @override
  String get browseEmpty => 'No produce right now';

  @override
  String get browseNoMatch => 'Nothing found. Try another name or distance.';

  @override
  String get browseEmptyBody =>
      'Produce appears here when farmers add it. Check again later.';

  @override
  String get browseShowAll => 'Show all produce';

  @override
  String get browseDistanceTitle => 'How far away?';

  @override
  String get browseDistanceNote =>
      'Your location is needed to show produce near you.';

  @override
  String get browseLocationDenied =>
      'No location permission. You can still see produce at any distance.';

  @override
  String get searchHint => 'Search vegetables';

  @override
  String get searchClear => 'Clear search';

  @override
  String get categoryAll => 'All';

  @override
  String get categoryLeafy => 'Leafy';

  @override
  String get categoryRoot => 'Root';

  @override
  String get categoryFruiting => 'Fruiting';

  @override
  String get categoryOther => 'Other';

  @override
  String get nearMe => 'Near me';

  @override
  String withinKm(String distance) {
    return 'Within $distance km';
  }

  @override
  String get anyDistance => 'Any distance';

  @override
  String farmerRating(String rating, String count) {
    return '$rating ($count)';
  }

  @override
  String get noRatings => 'No ratings yet';

  @override
  String availableUntilDate(String date) {
    return 'Until $date';
  }

  @override
  String get howMuch => 'How much?';

  @override
  String get buyMore => 'More kg';

  @override
  String get buyLess => 'Fewer kg';

  @override
  String get buyTypeKg => 'Type the kg';

  @override
  String get phoneAfterAccept =>
      'You see the phone number after the farmer accepts.';

  @override
  String get listingGone => 'This produce was removed';

  @override
  String get listingGoneBody =>
      'It can no longer be bought. See other produce.';

  @override
  String get dateToday => 'today';

  @override
  String get dateTomorrow => 'tomorrow';

  @override
  String get dateOther => 'Another date';

  @override
  String get totalLabel => 'Total';

  @override
  String get cashOnHandover => 'Pay cash at handover';

  @override
  String get requestToBuy => 'Request to buy';

  @override
  String get requestSent => 'Request sent';

  @override
  String get requestEarlier =>
      'You already asked for this produce. This is that order.';

  @override
  String quantityTooHigh(String quantity) {
    return 'Only $quantity kg left.';
  }

  @override
  String get myOrdersTitle => 'My orders';

  @override
  String get myOrdersEmpty => 'No orders yet';

  @override
  String get myOrdersEmptyBody =>
      'Choose some produce and send a request to buy.';

  @override
  String ordersCount(String count) {
    return 'Orders: $count';
  }

  @override
  String get orderDetails => 'Details';

  @override
  String hoursLeft(String count) {
    return '$count h left';
  }

  @override
  String minutesLeft(String count) {
    return '$count min left';
  }

  @override
  String get goToBrowse => 'See produce';

  @override
  String get orderTitle => 'Order';

  @override
  String get cancelOrder => 'Cancel request';

  @override
  String get completeOrder => 'Mark done';

  @override
  String get completeOrderConfirm =>
      'Have you handed over the produce and been paid?';

  @override
  String get call => 'Call';

  @override
  String callFailed(String phone) {
    return 'Could not open the phone. Call $phone.';
  }

  @override
  String get pickupPoint => 'Pickup place';

  @override
  String get showOnMap => 'Show on map';

  @override
  String get mapFailed => 'Could not open the map. Call and ask for the place.';

  @override
  String get serviceFeeLabel => 'Service fee';

  @override
  String get statusRequested => 'Waiting for answer';

  @override
  String get statusAccepted => 'Accepted';

  @override
  String get statusDeclined => 'Declined';

  @override
  String get statusExpired => 'Expired';

  @override
  String get statusCompleted => 'Completed';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get orderStatusTitle => 'Order status';

  @override
  String get stepRequested => 'Requested';

  @override
  String farmerAnswersBefore(String time) {
    return 'The farmer answers by $time.';
  }

  @override
  String get rateFarmer => 'Rate';

  @override
  String ratingStars(String rating) {
    return '$rating out of 5';
  }

  @override
  String get commentHint => 'Comment (optional)';

  @override
  String get sendReview => 'Send';

  @override
  String get reviewSent => 'Thank you';

  @override
  String get report => 'Report';

  @override
  String get reportReasonLabel => 'What is wrong?';

  @override
  String get reportFake => 'Fake or wrong';

  @override
  String get reportAbuse => 'Abuse';

  @override
  String get reportNoShow => 'Did not respond or come';

  @override
  String get reportOther => 'Other';

  @override
  String get reportSend => 'Send';

  @override
  String get reportSent => 'Report sent';

  @override
  String get locationDenied =>
      'No location permission. Continue with your district.';

  @override
  String get locationBlocked => 'Allow location in the phone settings.';

  @override
  String get locationOff => 'Turn on location on your phone.';

  @override
  String get locationImprecise =>
      'The point is not exact enough. Allow precise location and try again outside.';

  @override
  String get locationUnavailable => 'Location not found. Try again.';

  @override
  String get photoFailed => 'Could not open the photo. Choose another.';

  @override
  String get photoPermission =>
      'Allow camera and photos in the phone settings.';

  @override
  String get errorOffline =>
      'No internet. Check your connection and try again.';

  @override
  String get errorTimeout => 'The connection is slow. Try again.';

  @override
  String get errorUnknown => 'That did not work. Try again.';

  @override
  String get errorValidationFailed => 'Check what you entered and send again.';

  @override
  String get errorUnauthenticated => 'Please sign in again.';

  @override
  String get errorInvalidCode =>
      'Wrong or old code. Enter it again or get a new one.';

  @override
  String get errorInvalidRefreshToken => 'Please sign in again.';

  @override
  String get errorForbidden => 'You cannot do this. Go back.';

  @override
  String get errorSuspended =>
      'Your account is suspended. Contact the Kisan team.';

  @override
  String get errorWrongRole =>
      'This account cannot do that. Sign in with another number.';

  @override
  String get errorProfileRequired => 'Fill in your profile first.';

  @override
  String get errorNotFound => 'This is no longer here. Refresh the list.';

  @override
  String get errorProfileExists =>
      'You already have a profile. Reopen the app.';

  @override
  String get errorDuplicateRequest =>
      'You already sent a request. See My orders.';

  @override
  String get errorInvalidStatus => 'This order has changed. Refresh to see it.';

  @override
  String get errorOrderExpired => 'This request expired. A new one is needed.';

  @override
  String get errorInsufficientStock =>
      'Not enough left. Check the remaining kg.';

  @override
  String get errorListingUnavailable =>
      'This is no longer on sale. Choose another.';

  @override
  String get errorAlreadyReviewed => 'You already rated this order.';

  @override
  String get errorPhotoTooLarge => 'The photo is too large. Choose another.';

  @override
  String get errorPhotoType => 'This photo type does not work. Take a new one.';

  @override
  String get errorPhotoMissing =>
      'The photo is missing. Remove this and add it again.';

  @override
  String get errorOtpRateLimited => 'Too many codes. Try again in an hour.';

  @override
  String get errorRateLimited => 'Limit reached. Try again later.';

  @override
  String get errorInternal => 'A problem on our side. Try again soon.';

  @override
  String get amountTooHigh => 'The most is 1,00,000.';

  @override
  String get nameTooLong => 'Use at most 80 letters.';

  @override
  String get textTooLong => 'Use at most 1,000 letters.';

  @override
  String get draftDateTooFar => 'Choose a date within a year.';

  @override
  String get listingPast => 'Date passed';

  @override
  String get errorDatePassed =>
      'The date has passed. Remove this and add it with a new date.';
}
