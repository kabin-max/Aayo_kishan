// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Nepali (`ne`).
class AppLocalizationsNe extends AppLocalizations {
  AppLocalizationsNe([String locale = 'ne']) : super(locale);

  @override
  String get appName => 'किसान';

  @override
  String get languageNepali => 'नेपाली';

  @override
  String get languageEnglish => 'English';

  @override
  String get actionContinue => 'अगाडि बढ्नुहोस्';

  @override
  String get actionSave => 'सेभ गर्नुहोस्';

  @override
  String get actionAdd => 'थप्नुहोस्';

  @override
  String get actionChange => 'बदल्नुहोस्';

  @override
  String get actionCancel => 'रद्द गर्नुहोस्';

  @override
  String get actionClose => 'बन्द गर्नुहोस्';

  @override
  String get actionBack => 'पछाडि';

  @override
  String get actionRetry => 'फेरि प्रयास गर्नुहोस्';

  @override
  String get actionRefresh => 'ताजा गर्नुहोस्';

  @override
  String get loading => 'लोड हुँदैछ';

  @override
  String get loadFailed => 'खुलेन';

  @override
  String get unitKg => 'के.जी.';

  @override
  String quantityKg(String quantity) {
    return '$quantity के.जी.';
  }

  @override
  String pricePerKg(String price) {
    return '$price प्रति के.जी.';
  }

  @override
  String distanceKm(String distance) {
    return '$distance कि.मी. टाढा';
  }

  @override
  String placeName(String municipality, String district) {
    return '$municipality, $district';
  }

  @override
  String get offlineBanner => 'इन्टरनेट छैन';

  @override
  String savedCached(String time) {
    return 'नयाँ सूची आएन। $time को सूची हो।';
  }

  @override
  String offlineCached(String time) {
    return 'इन्टरनेट छैन। $time को सूची।';
  }

  @override
  String get welcomeTitle => 'किसानबाट सिधै';

  @override
  String get phoneLabel => 'मोबाइल नम्बर';

  @override
  String get phoneInvalid => '९ बाट सुरु हुने १० अंकको नम्बर लेख्नुहोस्।';

  @override
  String get sendCode => 'कोड पठाउनुहोस्';

  @override
  String get codeTitle => 'कोड लेख्नुहोस्';

  @override
  String get codeLabel => 'SMS मा आएको कोड';

  @override
  String codeSentTo(String phone) {
    return '$phone मा कोड पठाइयो';
  }

  @override
  String get verifyCode => 'पुष्टि गर्नुहोस्';

  @override
  String get resendCode => 'फेरि कोड पठाउनुहोस्';

  @override
  String resendCodeIn(String seconds) {
    return '$seconds सेकेन्डपछि फेरि पठाउनुहोस्';
  }

  @override
  String get changePhone => 'नम्बर बदल्नुहोस्';

  @override
  String get sessionExpired => 'फेरि साइन इन गर्नुहोस्।';

  @override
  String get chooseRole => 'के गर्न चाहनुहुन्छ?';

  @override
  String get roleFarmer => 'बेच्ने';

  @override
  String get roleConsumer => 'किन्ने';

  @override
  String get roleFixed => 'यो पछि बदल्न मिल्दैन।';

  @override
  String get roleFarmerName => 'किसान';

  @override
  String get roleConsumerName => 'खरिदकर्ता';

  @override
  String get roleNewOnly => 'पहिलो पटक आउनेका लागि मात्र।';

  @override
  String get roleMissing => 'बेच्ने वा किन्ने छान्नुहोस्।';

  @override
  String get setupTitle => 'आफ्नो विवरण भर्नुहोस्';

  @override
  String get welcomeBody => 'मोबाइल नम्बर राखेर सुरु गर्नुहोस्।';

  @override
  String get phonePrivacy => 'तपाईंको नम्बर अर्डर स्वीकार भएपछि मात्र देखिन्छ।';

  @override
  String get codeIncomplete => '६ अंकको कोड लेख्नुहोस्।';

  @override
  String get codeNewestOnly => 'सबैभन्दा नयाँ कोड मात्र चल्छ।';

  @override
  String get tabProduce => 'मेरो उपज';

  @override
  String get tabRequests => 'अनुरोध';

  @override
  String get tabBrowse => 'खोज्नुहोस्';

  @override
  String get tabOrders => 'मेरा अर्डर';

  @override
  String get tabProfile => 'प्रोफाइल';

  @override
  String get profileTitle => 'प्रोफाइल';

  @override
  String get fullNameLabel => 'पूरा नाम';

  @override
  String get districtLabel => 'जिल्ला';

  @override
  String get municipalityLabel => 'पालिका';

  @override
  String get languageLabel => 'भाषा';

  @override
  String get fieldRequired => 'यो भर्नुहोस्।';

  @override
  String get profileSaved => 'सेभ भयो';

  @override
  String get signOut => 'साइन आउट';

  @override
  String get signOutConfirm => 'नपठाइएका उपज यो फोनबाट हट्छन्।';

  @override
  String get signOutEverywhere => 'सबै फोनबाट साइन आउट';

  @override
  String get signOutEverywhereConfirm => 'यो फोनबाट पनि साइन आउट हुन्छ।';

  @override
  String get myProduceTitle => 'मेरो उपज';

  @override
  String get myProduceEmpty => 'अहिले कुनै उपज छैन';

  @override
  String get myProduceEmptyBody =>
      'फोटो, के.जी. र मूल्य राखेर बेच्न सुरु गर्नुहोस्।';

  @override
  String get myProducePast => 'अब बिक्रीमा छैन';

  @override
  String onSaleCount(String count) {
    return 'बिक्रीमा: $count';
  }

  @override
  String get addProduce => 'उपज थप्नुहोस्';

  @override
  String remainingKg(String quantity) {
    return '$quantity के.जी. बाँकी';
  }

  @override
  String pendingRequests(String count) {
    return 'नयाँ अनुरोध: $count';
  }

  @override
  String get closeListing => 'बिक्री बन्द गर्नुहोस्';

  @override
  String get closeListingConfirm => 'यो उपज सूचीबाट हट्छ। फेरि खोल्न मिल्दैन।';

  @override
  String get listingActive => 'बिक्रीमा';

  @override
  String get listingSoldOut => 'सकियो';

  @override
  String get listingClosed => 'बन्द';

  @override
  String get listingHidden => 'किसान टोलीले हटायो';

  @override
  String get queueWaiting => 'इन्टरनेट आएपछि पोस्ट हुन्छ';

  @override
  String get queueOfflineForm =>
      'इन्टरनेट छैन। अहिले भर्नुहोस्, इन्टरनेट आएपछि पोस्ट हुन्छ।';

  @override
  String get queueSending => 'पोस्ट हुँदैछ';

  @override
  String get queueFailed => 'पोस्ट भएन';

  @override
  String get queueDiscard => 'हटाउनुहोस्';

  @override
  String get queueDiscardConfirm => 'यो उपज फोनबाट हट्छ र पोस्ट हुँदैन।';

  @override
  String get queueSavedOffline =>
      'इन्टरनेट छैन। उपज सेभ भयो, अनलाइन हुँदा पोस्ट हुन्छ।';

  @override
  String get photoAdd => 'फोटो थप्नुहोस्';

  @override
  String get photoTake => 'फोटो खिच्नुहोस्';

  @override
  String get photoChoose => 'ग्यालरीबाट छान्नुहोस्';

  @override
  String get photoChange => 'फोटो बदल्नुहोस्';

  @override
  String get photoLabel => 'उपजको फोटो';

  @override
  String get chooseProduce => 'के बेच्नुहुन्छ?';

  @override
  String get produceShowAll => 'अरू तरकारी';

  @override
  String get quantityLabel => 'कति के.जी.?';

  @override
  String get priceLabel => 'प्रति के.जी. मूल्य';

  @override
  String get priceMore => 'मूल्य बढाउनुहोस्';

  @override
  String get priceLess => 'मूल्य घटाउनुहोस्';

  @override
  String get priceType => 'मूल्य आफैँ लेख्नुहोस्';

  @override
  String get typeNumberHint => 'नम्बर थिचेर आफैँ लेख्न पनि मिल्छ।';

  @override
  String get availableUntilLabel => 'कहिलेसम्म';

  @override
  String get pickupLabel => 'लिने ठाउँ';

  @override
  String get placeAndDate => 'ठाउँ र मिति';

  @override
  String get useMyLocation => 'म अहिले भएको ठाउँ राख्नुहोस्';

  @override
  String get locationAdded => 'लिने ठाउँ राखियो';

  @override
  String get locationAgain => 'ठाउँ फेरि राख्नुहोस्';

  @override
  String get locationFinding => 'तपाईंको स्थान खोज्दै…';

  @override
  String get locationRemove => 'यो ठाउँ हटाउनुहोस्';

  @override
  String get locationPrivacy =>
      'स्वीकार गरेपछि मात्र किन्नेले यो ठाउँ देख्छन्।';

  @override
  String get postListing => 'पोस्ट गर्नुहोस्';

  @override
  String get listingPosted => 'पोस्ट भयो';

  @override
  String get draftPhotoMissing => 'फोटो थप्नुहोस्।';

  @override
  String get draftProduceMissing => 'उपज छान्नुहोस्।';

  @override
  String get draftQuantityInvalid => 'के.जी. लेख्नुहोस्।';

  @override
  String get draftPriceInvalid => 'मूल्य लेख्नुहोस्।';

  @override
  String get draftDateInvalid => 'आज वा पछिको मिति छान्नुहोस्।';

  @override
  String get draftPlaceMissing => 'जिल्ला र पालिका लेख्नुहोस्।';

  @override
  String get requestsTitle => 'अनुरोध';

  @override
  String get requestsEmpty => 'अहिले कुनै अनुरोध छैन';

  @override
  String get requestsEmptyBody => 'कसैले तपाईंको उपज किन्न खोजे यहाँ देखिन्छ।';

  @override
  String get requestsHint => '२४ घण्टाभित्र जवाफ दिनुहोस्';

  @override
  String get requestNew => 'नयाँ अनुरोध';

  @override
  String get requestsToHandOver => 'सामान दिन बाँकी';

  @override
  String get requestsOlder => 'पुराना';

  @override
  String get acceptOrder => 'स्वीकार गर्नुहोस्';

  @override
  String get declineOrder => 'अस्वीकार गर्नुहोस्';

  @override
  String get declineOrderConfirm =>
      'यो अनुरोध अस्वीकार गर्ने? पछि फिर्ता गर्न मिल्दैन।';

  @override
  String answerBefore(String time) {
    return '$time सम्म जवाफ दिनुहोस्';
  }

  @override
  String get browseTitle => 'ताजा उपज';

  @override
  String get browseEmpty => 'अहिले कुनै उपज छैन';

  @override
  String get browseNoMatch => 'केही भेटिएन। अर्को नाम वा दूरी छान्नुहोस्।';

  @override
  String get browseEmptyBody =>
      'किसानले उपज थपेपछि यहाँ देखिन्छ। पछि फेरि हेर्नुहोस्।';

  @override
  String get browseShowAll => 'सबै उपज हेर्नुहोस्';

  @override
  String get browseDistanceTitle => 'कति टाढासम्म?';

  @override
  String get browseDistanceNote => 'नजिकैको उपज देखाउन तपाईंको स्थान चाहिन्छ।';

  @override
  String get browseLocationDenied =>
      'स्थानको अनुमति छैन। जुनसुकै दूरीको उपज हेर्न सकिन्छ।';

  @override
  String get searchHint => 'तरकारी खोज्नुहोस्';

  @override
  String get searchClear => 'खोज मेटाउनुहोस्';

  @override
  String get categoryAll => 'सबै';

  @override
  String get categoryLeafy => 'सागपात';

  @override
  String get categoryRoot => 'जरे तरकारी';

  @override
  String get categoryFruiting => 'फल लाग्ने तरकारी';

  @override
  String get categoryOther => 'अन्य';

  @override
  String get nearMe => 'नजिकै';

  @override
  String withinKm(String distance) {
    return '$distance कि.मी. भित्र';
  }

  @override
  String get anyDistance => 'जुनसुकै दूरी';

  @override
  String farmerRating(String rating, String count) {
    return '$rating ($count)';
  }

  @override
  String get noRatings => 'अहिलेसम्म मूल्याङ्कन छैन';

  @override
  String availableUntilDate(String date) {
    return '$date सम्म';
  }

  @override
  String get howMuch => 'कति चाहियो?';

  @override
  String get buyMore => 'के.जी. बढाउनुहोस्';

  @override
  String get buyLess => 'के.जी. घटाउनुहोस्';

  @override
  String get buyTypeKg => 'के.जी. आफैँ लेख्नुहोस्';

  @override
  String get phoneAfterAccept => 'किसानले स्वीकार गरेपछि फोन नम्बर देखिन्छ।';

  @override
  String get listingGone => 'यो उपज हटाइयो';

  @override
  String get listingGoneBody => 'अब किन्न मिल्दैन। अर्को उपज हेर्नुहोस्।';

  @override
  String get dateToday => 'आज';

  @override
  String get dateTomorrow => 'भोलि';

  @override
  String get dateOther => 'अर्को मिति';

  @override
  String get totalLabel => 'जम्मा';

  @override
  String get cashOnHandover => 'लिँदा नगद तिर्नुहोस्';

  @override
  String get requestToBuy => 'किन्न अनुरोध गर्नुहोस्';

  @override
  String get requestSent => 'अनुरोध पठाइयो';

  @override
  String get requestEarlier =>
      'यो उपजको अनुरोध पहिले नै पठाउनुभएको थियो। त्यही अर्डर यहाँ छ।';

  @override
  String quantityTooHigh(String quantity) {
    return '$quantity के.जी. मात्र बाँकी छ।';
  }

  @override
  String get myOrdersTitle => 'मेरा अर्डर';

  @override
  String get myOrdersEmpty => 'अहिले कुनै अर्डर छैन';

  @override
  String get myOrdersEmptyBody => 'उपज छानेर किन्न अनुरोध गर्नुहोस्।';

  @override
  String ordersCount(String count) {
    return '$count अर्डर';
  }

  @override
  String get orderDetails => 'विवरण';

  @override
  String hoursLeft(String count) {
    return '$count घण्टा बाँकी';
  }

  @override
  String minutesLeft(String count) {
    return '$count मिनेट बाँकी';
  }

  @override
  String get goToBrowse => 'उपज हेर्नुहोस्';

  @override
  String get orderTitle => 'अर्डर';

  @override
  String get cancelOrder => 'अनुरोध रद्द गर्नुहोस्';

  @override
  String get completeOrder => 'सामान दिइयो';

  @override
  String get completeOrderConfirm => 'सामान दिएर नगद लिनुभयो?';

  @override
  String get call => 'फोन गर्नुहोस्';

  @override
  String callFailed(String phone) {
    return 'फोन खुलेन। $phone मा फोन गर्नुहोस्।';
  }

  @override
  String get pickupPoint => 'लिने ठाउँ';

  @override
  String get showOnMap => 'नक्सामा हेर्नुहोस्';

  @override
  String get mapFailed => 'नक्सा खुलेन। फोन गरेर ठाउँ सोध्नुहोस्।';

  @override
  String get serviceFeeLabel => 'सेवा शुल्क';

  @override
  String get statusRequested => 'जवाफ आउन बाँकी';

  @override
  String get statusAccepted => 'स्वीकृत';

  @override
  String get statusDeclined => 'अस्वीकृत';

  @override
  String get statusExpired => 'समय सकियो';

  @override
  String get statusCompleted => 'पूरा भयो';

  @override
  String get statusCancelled => 'रद्द भयो';

  @override
  String get orderStatusTitle => 'अर्डरको अवस्था';

  @override
  String get stepRequested => 'अनुरोध';

  @override
  String farmerAnswersBefore(String time) {
    return 'किसानले $time सम्म जवाफ दिन्छन्।';
  }

  @override
  String get rateFarmer => 'मूल्याङ्कन गर्नुहोस्';

  @override
  String ratingStars(String rating) {
    return '५ मध्ये $rating';
  }

  @override
  String get commentHint => 'टिप्पणी (ऐच्छिक)';

  @override
  String get sendReview => 'पठाउनुहोस्';

  @override
  String get reviewSent => 'धन्यवाद';

  @override
  String get report => 'उजुरी गर्नुहोस्';

  @override
  String get reportReasonLabel => 'के समस्या छ?';

  @override
  String get reportFake => 'नक्कली वा गलत';

  @override
  String get reportAbuse => 'दुर्व्यवहार';

  @override
  String get reportNoShow => 'सम्पर्क वा भेट भएन';

  @override
  String get reportOther => 'अन्य';

  @override
  String get reportSend => 'पठाउनुहोस्';

  @override
  String get reportSent => 'उजुरी पठाइयो';

  @override
  String get locationDenied =>
      'स्थानको अनुमति छैन। जिल्ला लेखेर अगाडि बढ्नुहोस्।';

  @override
  String get locationBlocked => 'फोनको सेटिङबाट स्थानको अनुमति दिनुहोस्।';

  @override
  String get locationOff => 'फोनको लोकेसन खोल्नुहोस्।';

  @override
  String get locationImprecise =>
      'ठाउँ ठ्याक्कै भेटिएन। सही स्थानको अनुमति दिएर बाहिर गई फेरि प्रयास गर्नुहोस्।';

  @override
  String get locationUnavailable => 'स्थान भेटिएन। फेरि प्रयास गर्नुहोस्।';

  @override
  String get photoFailed => 'फोटो खुलेन। अर्को फोटो छान्नुहोस्।';

  @override
  String get photoPermission =>
      'फोनको सेटिङबाट क्यामेरा र फोटोको अनुमति दिनुहोस्।';

  @override
  String get errorOffline => 'इन्टरनेट छैन। जडान जाँचेर फेरि प्रयास गर्नुहोस्।';

  @override
  String get errorTimeout => 'इन्टरनेट ढिलो छ। फेरि प्रयास गर्नुहोस्।';

  @override
  String get errorUnknown => 'काम भएन। फेरि प्रयास गर्नुहोस्।';

  @override
  String get errorValidationFailed => 'भरेको विवरण जाँचेर फेरि पठाउनुहोस्।';

  @override
  String get errorUnauthenticated => 'फेरि साइन इन गर्नुहोस्।';

  @override
  String get errorInvalidCode =>
      'कोड मिलेन। फेरि लेख्नुहोस् वा नयाँ कोड लिनुहोस्।';

  @override
  String get errorInvalidRefreshToken => 'फेरि साइन इन गर्नुहोस्।';

  @override
  String get errorForbidden => 'यो गर्न मिल्दैन। पछाडि जानुहोस्।';

  @override
  String get errorSuspended =>
      'खाता रोकिएको छ। किसान टोलीलाई सम्पर्क गर्नुहोस्।';

  @override
  String get errorWrongRole =>
      'यो खाताबाट मिल्दैन। अर्को नम्बरले साइन इन गर्नुहोस्।';

  @override
  String get errorProfileRequired => 'पहिले प्रोफाइल भर्नुहोस्।';

  @override
  String get errorNotFound => 'यो अब छैन। सूची ताजा गर्नुहोस्।';

  @override
  String get errorProfileExists => 'प्रोफाइल बनिसकेको छ। एप फेरि खोल्नुहोस्।';

  @override
  String get errorDuplicateRequest =>
      'अनुरोध पठाइसकिएको छ। मेरा अर्डर हेर्नुहोस्।';

  @override
  String get errorInvalidStatus =>
      'यो अर्डर बदलिसकेको छ। ताजा गरेर हेर्नुहोस्।';

  @override
  String get errorOrderExpired => 'अनुरोधको समय सकियो। नयाँ अनुरोध चाहिन्छ।';

  @override
  String get errorInsufficientStock =>
      'त्यति बाँकी छैन। बाँकी के.जी. हेर्नुहोस्।';

  @override
  String get errorListingUnavailable =>
      'यो उपज अब बिक्रीमा छैन। अर्को छान्नुहोस्।';

  @override
  String get errorAlreadyReviewed => 'मूल्याङ्कन भइसकेको छ।';

  @override
  String get errorPhotoTooLarge => 'फोटो ठूलो छ। अर्को फोटो छान्नुहोस्।';

  @override
  String get errorPhotoType => 'यो फोटो मिल्दैन। नयाँ फोटो खिच्नुहोस्।';

  @override
  String get errorPhotoMissing => 'फोटो हरायो। हटाएर फेरि थप्नुहोस्।';

  @override
  String get errorOtpRateLimited =>
      'धेरै कोड मागियो। एक घण्टापछि प्रयास गर्नुहोस्।';

  @override
  String get errorRateLimited => 'अहिलेको सीमा पुग्यो। पछि प्रयास गर्नुहोस्।';

  @override
  String get errorInternal =>
      'हाम्रो तर्फ समस्या छ। केही बेरपछि प्रयास गर्नुहोस्।';

  @override
  String get amountTooHigh => '१,००,००० सम्म मात्र मिल्छ।';

  @override
  String get nameTooLong => '८० अक्षरसम्म मात्र लेख्नुहोस्।';

  @override
  String get textTooLong => '१,००० अक्षरसम्म मात्र लेख्नुहोस्।';

  @override
  String get draftDateTooFar => 'एक वर्षभित्रको मिति छान्नुहोस्।';

  @override
  String get listingPast => 'मिति सकियो';

  @override
  String get errorDatePassed => 'मिति सकियो। हटाएर नयाँ मितिसहित थप्नुहोस्।';
}
