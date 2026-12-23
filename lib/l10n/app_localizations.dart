import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ne.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ne'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In ne, this message translates to:
  /// **'किसान'**
  String get appName;

  /// No description provided for @languageNepali.
  ///
  /// In ne, this message translates to:
  /// **'नेपाली'**
  String get languageNepali;

  /// No description provided for @languageEnglish.
  ///
  /// In ne, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @actionContinue.
  ///
  /// In ne, this message translates to:
  /// **'अगाडि बढ्नुहोस्'**
  String get actionContinue;

  /// No description provided for @actionSave.
  ///
  /// In ne, this message translates to:
  /// **'सेभ गर्नुहोस्'**
  String get actionSave;

  /// No description provided for @actionAdd.
  ///
  /// In ne, this message translates to:
  /// **'थप्नुहोस्'**
  String get actionAdd;

  /// No description provided for @actionChange.
  ///
  /// In ne, this message translates to:
  /// **'बदल्नुहोस्'**
  String get actionChange;

  /// No description provided for @actionCancel.
  ///
  /// In ne, this message translates to:
  /// **'रद्द गर्नुहोस्'**
  String get actionCancel;

  /// No description provided for @actionClose.
  ///
  /// In ne, this message translates to:
  /// **'बन्द गर्नुहोस्'**
  String get actionClose;

  /// No description provided for @actionBack.
  ///
  /// In ne, this message translates to:
  /// **'पछाडि'**
  String get actionBack;

  /// No description provided for @actionRetry.
  ///
  /// In ne, this message translates to:
  /// **'फेरि प्रयास गर्नुहोस्'**
  String get actionRetry;

  /// No description provided for @actionRefresh.
  ///
  /// In ne, this message translates to:
  /// **'ताजा गर्नुहोस्'**
  String get actionRefresh;

  /// No description provided for @loading.
  ///
  /// In ne, this message translates to:
  /// **'लोड हुँदैछ'**
  String get loading;

  /// No description provided for @loadFailed.
  ///
  /// In ne, this message translates to:
  /// **'खुलेन'**
  String get loadFailed;

  /// No description provided for @unitKg.
  ///
  /// In ne, this message translates to:
  /// **'के.जी.'**
  String get unitKg;

  /// No description provided for @quantityKg.
  ///
  /// In ne, this message translates to:
  /// **'{quantity} के.जी.'**
  String quantityKg(String quantity);

  /// No description provided for @pricePerKg.
  ///
  /// In ne, this message translates to:
  /// **'{price} प्रति के.जी.'**
  String pricePerKg(String price);

  /// No description provided for @distanceKm.
  ///
  /// In ne, this message translates to:
  /// **'{distance} कि.मी. टाढा'**
  String distanceKm(String distance);

  /// No description provided for @placeName.
  ///
  /// In ne, this message translates to:
  /// **'{municipality}, {district}'**
  String placeName(String municipality, String district);

  /// No description provided for @offlineBanner.
  ///
  /// In ne, this message translates to:
  /// **'इन्टरनेट छैन'**
  String get offlineBanner;

  /// No description provided for @savedCached.
  ///
  /// In ne, this message translates to:
  /// **'नयाँ सूची आएन। {time} को सूची हो।'**
  String savedCached(String time);

  /// No description provided for @offlineCached.
  ///
  /// In ne, this message translates to:
  /// **'इन्टरनेट छैन। {time} को सूची।'**
  String offlineCached(String time);

  /// No description provided for @welcomeTitle.
  ///
  /// In ne, this message translates to:
  /// **'किसानबाट सिधै'**
  String get welcomeTitle;

  /// No description provided for @phoneLabel.
  ///
  /// In ne, this message translates to:
  /// **'मोबाइल नम्बर'**
  String get phoneLabel;

  /// No description provided for @phoneInvalid.
  ///
  /// In ne, this message translates to:
  /// **'९ बाट सुरु हुने १० अंकको नम्बर लेख्नुहोस्।'**
  String get phoneInvalid;

  /// No description provided for @sendCode.
  ///
  /// In ne, this message translates to:
  /// **'कोड पठाउनुहोस्'**
  String get sendCode;

  /// No description provided for @codeTitle.
  ///
  /// In ne, this message translates to:
  /// **'कोड लेख्नुहोस्'**
  String get codeTitle;

  /// No description provided for @codeLabel.
  ///
  /// In ne, this message translates to:
  /// **'SMS मा आएको कोड'**
  String get codeLabel;

  /// No description provided for @codeSentTo.
  ///
  /// In ne, this message translates to:
  /// **'{phone} मा कोड पठाइयो'**
  String codeSentTo(String phone);

  /// No description provided for @verifyCode.
  ///
  /// In ne, this message translates to:
  /// **'पुष्टि गर्नुहोस्'**
  String get verifyCode;

  /// No description provided for @resendCode.
  ///
  /// In ne, this message translates to:
  /// **'फेरि कोड पठाउनुहोस्'**
  String get resendCode;

  /// No description provided for @resendCodeIn.
  ///
  /// In ne, this message translates to:
  /// **'{seconds} सेकेन्डपछि फेरि पठाउनुहोस्'**
  String resendCodeIn(String seconds);

  /// No description provided for @changePhone.
  ///
  /// In ne, this message translates to:
  /// **'नम्बर बदल्नुहोस्'**
  String get changePhone;

  /// No description provided for @sessionExpired.
  ///
  /// In ne, this message translates to:
  /// **'फेरि साइन इन गर्नुहोस्।'**
  String get sessionExpired;

  /// No description provided for @chooseRole.
  ///
  /// In ne, this message translates to:
  /// **'के गर्न चाहनुहुन्छ?'**
  String get chooseRole;

  /// No description provided for @roleFarmer.
  ///
  /// In ne, this message translates to:
  /// **'बेच्ने'**
  String get roleFarmer;

  /// No description provided for @roleConsumer.
  ///
  /// In ne, this message translates to:
  /// **'किन्ने'**
  String get roleConsumer;

  /// No description provided for @roleFixed.
  ///
  /// In ne, this message translates to:
  /// **'यो पछि बदल्न मिल्दैन।'**
  String get roleFixed;

  /// No description provided for @roleFarmerName.
  ///
  /// In ne, this message translates to:
  /// **'किसान'**
  String get roleFarmerName;

  /// No description provided for @roleConsumerName.
  ///
  /// In ne, this message translates to:
  /// **'खरिदकर्ता'**
  String get roleConsumerName;

  /// No description provided for @roleNewOnly.
  ///
  /// In ne, this message translates to:
  /// **'पहिलो पटक आउनेका लागि मात्र।'**
  String get roleNewOnly;

  /// No description provided for @roleMissing.
  ///
  /// In ne, this message translates to:
  /// **'बेच्ने वा किन्ने छान्नुहोस्।'**
  String get roleMissing;

  /// No description provided for @setupTitle.
  ///
  /// In ne, this message translates to:
  /// **'आफ्नो विवरण भर्नुहोस्'**
  String get setupTitle;

  /// No description provided for @welcomeBody.
  ///
  /// In ne, this message translates to:
  /// **'मोबाइल नम्बर राखेर सुरु गर्नुहोस्।'**
  String get welcomeBody;

  /// No description provided for @phonePrivacy.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको नम्बर अर्डर स्वीकार भएपछि मात्र देखिन्छ।'**
  String get phonePrivacy;

  /// No description provided for @codeIncomplete.
  ///
  /// In ne, this message translates to:
  /// **'६ अंकको कोड लेख्नुहोस्।'**
  String get codeIncomplete;

  /// No description provided for @codeNewestOnly.
  ///
  /// In ne, this message translates to:
  /// **'सबैभन्दा नयाँ कोड मात्र चल्छ।'**
  String get codeNewestOnly;

  /// No description provided for @tabProduce.
  ///
  /// In ne, this message translates to:
  /// **'मेरो उपज'**
  String get tabProduce;

  /// No description provided for @tabRequests.
  ///
  /// In ne, this message translates to:
  /// **'अनुरोध'**
  String get tabRequests;

  /// No description provided for @tabBrowse.
  ///
  /// In ne, this message translates to:
  /// **'खोज्नुहोस्'**
  String get tabBrowse;

  /// No description provided for @tabOrders.
  ///
  /// In ne, this message translates to:
  /// **'मेरा अर्डर'**
  String get tabOrders;

  /// No description provided for @tabProfile.
  ///
  /// In ne, this message translates to:
  /// **'प्रोफाइल'**
  String get tabProfile;

  /// No description provided for @profileTitle.
  ///
  /// In ne, this message translates to:
  /// **'प्रोफाइल'**
  String get profileTitle;

  /// No description provided for @fullNameLabel.
  ///
  /// In ne, this message translates to:
  /// **'पूरा नाम'**
  String get fullNameLabel;

  /// No description provided for @districtLabel.
  ///
  /// In ne, this message translates to:
  /// **'जिल्ला'**
  String get districtLabel;

  /// No description provided for @municipalityLabel.
  ///
  /// In ne, this message translates to:
  /// **'पालिका'**
  String get municipalityLabel;

  /// No description provided for @languageLabel.
  ///
  /// In ne, this message translates to:
  /// **'भाषा'**
  String get languageLabel;

  /// No description provided for @fieldRequired.
  ///
  /// In ne, this message translates to:
  /// **'यो भर्नुहोस्।'**
  String get fieldRequired;

  /// No description provided for @profileSaved.
  ///
  /// In ne, this message translates to:
  /// **'सेभ भयो'**
  String get profileSaved;

  /// No description provided for @signOut.
  ///
  /// In ne, this message translates to:
  /// **'साइन आउट'**
  String get signOut;

  /// No description provided for @signOutConfirm.
  ///
  /// In ne, this message translates to:
  /// **'नपठाइएका उपज यो फोनबाट हट्छन्।'**
  String get signOutConfirm;

  /// No description provided for @signOutEverywhere.
  ///
  /// In ne, this message translates to:
  /// **'सबै फोनबाट साइन आउट'**
  String get signOutEverywhere;

  /// No description provided for @signOutEverywhereConfirm.
  ///
  /// In ne, this message translates to:
  /// **'यो फोनबाट पनि साइन आउट हुन्छ।'**
  String get signOutEverywhereConfirm;

  /// No description provided for @myProduceTitle.
  ///
  /// In ne, this message translates to:
  /// **'मेरो उपज'**
  String get myProduceTitle;

  /// No description provided for @myProduceEmpty.
  ///
  /// In ne, this message translates to:
  /// **'अहिले कुनै उपज छैन'**
  String get myProduceEmpty;

  /// No description provided for @myProduceEmptyBody.
  ///
  /// In ne, this message translates to:
  /// **'फोटो, के.जी. र मूल्य राखेर बेच्न सुरु गर्नुहोस्।'**
  String get myProduceEmptyBody;

  /// No description provided for @myProducePast.
  ///
  /// In ne, this message translates to:
  /// **'अब बिक्रीमा छैन'**
  String get myProducePast;

  /// No description provided for @onSaleCount.
  ///
  /// In ne, this message translates to:
  /// **'बिक्रीमा: {count}'**
  String onSaleCount(String count);

  /// No description provided for @addProduce.
  ///
  /// In ne, this message translates to:
  /// **'उपज थप्नुहोस्'**
  String get addProduce;

  /// No description provided for @remainingKg.
  ///
  /// In ne, this message translates to:
  /// **'{quantity} के.जी. बाँकी'**
  String remainingKg(String quantity);

  /// No description provided for @pendingRequests.
  ///
  /// In ne, this message translates to:
  /// **'नयाँ अनुरोध: {count}'**
  String pendingRequests(String count);

  /// No description provided for @closeListing.
  ///
  /// In ne, this message translates to:
  /// **'बिक्री बन्द गर्नुहोस्'**
  String get closeListing;

  /// No description provided for @closeListingConfirm.
  ///
  /// In ne, this message translates to:
  /// **'यो उपज सूचीबाट हट्छ। फेरि खोल्न मिल्दैन।'**
  String get closeListingConfirm;

  /// No description provided for @listingActive.
  ///
  /// In ne, this message translates to:
  /// **'बिक्रीमा'**
  String get listingActive;

  /// No description provided for @listingSoldOut.
  ///
  /// In ne, this message translates to:
  /// **'सकियो'**
  String get listingSoldOut;

  /// No description provided for @listingClosed.
  ///
  /// In ne, this message translates to:
  /// **'बन्द'**
  String get listingClosed;

  /// No description provided for @listingHidden.
  ///
  /// In ne, this message translates to:
  /// **'किसान टोलीले हटायो'**
  String get listingHidden;

  /// No description provided for @queueWaiting.
  ///
  /// In ne, this message translates to:
  /// **'इन्टरनेट आएपछि पोस्ट हुन्छ'**
  String get queueWaiting;

  /// No description provided for @queueOfflineForm.
  ///
  /// In ne, this message translates to:
  /// **'इन्टरनेट छैन। अहिले भर्नुहोस्, इन्टरनेट आएपछि पोस्ट हुन्छ।'**
  String get queueOfflineForm;

  /// No description provided for @queueSending.
  ///
  /// In ne, this message translates to:
  /// **'पोस्ट हुँदैछ'**
  String get queueSending;

  /// No description provided for @queueFailed.
  ///
  /// In ne, this message translates to:
  /// **'पोस्ट भएन'**
  String get queueFailed;

  /// No description provided for @queueDiscard.
  ///
  /// In ne, this message translates to:
  /// **'हटाउनुहोस्'**
  String get queueDiscard;

  /// No description provided for @queueDiscardConfirm.
  ///
  /// In ne, this message translates to:
  /// **'यो उपज फोनबाट हट्छ र पोस्ट हुँदैन।'**
  String get queueDiscardConfirm;

  /// No description provided for @queueSavedOffline.
  ///
  /// In ne, this message translates to:
  /// **'इन्टरनेट छैन। उपज सेभ भयो, अनलाइन हुँदा पोस्ट हुन्छ।'**
  String get queueSavedOffline;

  /// No description provided for @photoAdd.
  ///
  /// In ne, this message translates to:
  /// **'फोटो थप्नुहोस्'**
  String get photoAdd;

  /// No description provided for @photoTake.
  ///
  /// In ne, this message translates to:
  /// **'फोटो खिच्नुहोस्'**
  String get photoTake;

  /// No description provided for @photoChoose.
  ///
  /// In ne, this message translates to:
  /// **'ग्यालरीबाट छान्नुहोस्'**
  String get photoChoose;

  /// No description provided for @photoChange.
  ///
  /// In ne, this message translates to:
  /// **'फोटो बदल्नुहोस्'**
  String get photoChange;

  /// No description provided for @photoLabel.
  ///
  /// In ne, this message translates to:
  /// **'उपजको फोटो'**
  String get photoLabel;

  /// No description provided for @chooseProduce.
  ///
  /// In ne, this message translates to:
  /// **'के बेच्नुहुन्छ?'**
  String get chooseProduce;

  /// No description provided for @produceShowAll.
  ///
  /// In ne, this message translates to:
  /// **'अरू तरकारी'**
  String get produceShowAll;

  /// No description provided for @quantityLabel.
  ///
  /// In ne, this message translates to:
  /// **'कति के.जी.?'**
  String get quantityLabel;

  /// No description provided for @priceLabel.
  ///
  /// In ne, this message translates to:
  /// **'प्रति के.जी. मूल्य'**
  String get priceLabel;

  /// No description provided for @priceMore.
  ///
  /// In ne, this message translates to:
  /// **'मूल्य बढाउनुहोस्'**
  String get priceMore;

  /// No description provided for @priceLess.
  ///
  /// In ne, this message translates to:
  /// **'मूल्य घटाउनुहोस्'**
  String get priceLess;

  /// No description provided for @priceType.
  ///
  /// In ne, this message translates to:
  /// **'मूल्य आफैँ लेख्नुहोस्'**
  String get priceType;

  /// No description provided for @typeNumberHint.
  ///
  /// In ne, this message translates to:
  /// **'नम्बर थिचेर आफैँ लेख्न पनि मिल्छ।'**
  String get typeNumberHint;

  /// No description provided for @availableUntilLabel.
  ///
  /// In ne, this message translates to:
  /// **'कहिलेसम्म'**
  String get availableUntilLabel;

  /// No description provided for @pickupLabel.
  ///
  /// In ne, this message translates to:
  /// **'लिने ठाउँ'**
  String get pickupLabel;

  /// No description provided for @placeAndDate.
  ///
  /// In ne, this message translates to:
  /// **'ठाउँ र मिति'**
  String get placeAndDate;

  /// No description provided for @useMyLocation.
  ///
  /// In ne, this message translates to:
  /// **'म अहिले भएको ठाउँ राख्नुहोस्'**
  String get useMyLocation;

  /// No description provided for @locationAdded.
  ///
  /// In ne, this message translates to:
  /// **'लिने ठाउँ राखियो'**
  String get locationAdded;

  /// No description provided for @locationAgain.
  ///
  /// In ne, this message translates to:
  /// **'ठाउँ फेरि राख्नुहोस्'**
  String get locationAgain;

  /// No description provided for @locationFinding.
  ///
  /// In ne, this message translates to:
  /// **'तपाईंको स्थान खोज्दै…'**
  String get locationFinding;

  /// No description provided for @locationRemove.
  ///
  /// In ne, this message translates to:
  /// **'यो ठाउँ हटाउनुहोस्'**
  String get locationRemove;

  /// No description provided for @locationPrivacy.
  ///
  /// In ne, this message translates to:
  /// **'स्वीकार गरेपछि मात्र किन्नेले यो ठाउँ देख्छन्।'**
  String get locationPrivacy;

  /// No description provided for @postListing.
  ///
  /// In ne, this message translates to:
  /// **'पोस्ट गर्नुहोस्'**
  String get postListing;

  /// No description provided for @listingPosted.
  ///
  /// In ne, this message translates to:
  /// **'पोस्ट भयो'**
  String get listingPosted;

  /// No description provided for @draftPhotoMissing.
  ///
  /// In ne, this message translates to:
  /// **'फोटो थप्नुहोस्।'**
  String get draftPhotoMissing;

  /// No description provided for @draftProduceMissing.
  ///
  /// In ne, this message translates to:
  /// **'उपज छान्नुहोस्।'**
  String get draftProduceMissing;

  /// No description provided for @draftQuantityInvalid.
  ///
  /// In ne, this message translates to:
  /// **'के.जी. लेख्नुहोस्।'**
  String get draftQuantityInvalid;

  /// No description provided for @draftPriceInvalid.
  ///
  /// In ne, this message translates to:
  /// **'मूल्य लेख्नुहोस्।'**
  String get draftPriceInvalid;

  /// No description provided for @draftDateInvalid.
  ///
  /// In ne, this message translates to:
  /// **'आज वा पछिको मिति छान्नुहोस्।'**
  String get draftDateInvalid;

  /// No description provided for @draftPlaceMissing.
  ///
  /// In ne, this message translates to:
  /// **'जिल्ला र पालिका लेख्नुहोस्।'**
  String get draftPlaceMissing;

  /// No description provided for @requestsTitle.
  ///
  /// In ne, this message translates to:
  /// **'अनुरोध'**
  String get requestsTitle;

  /// No description provided for @requestsEmpty.
  ///
  /// In ne, this message translates to:
  /// **'अहिले कुनै अनुरोध छैन'**
  String get requestsEmpty;

  /// No description provided for @requestsEmptyBody.
  ///
  /// In ne, this message translates to:
  /// **'कसैले तपाईंको उपज किन्न खोजे यहाँ देखिन्छ।'**
  String get requestsEmptyBody;

  /// No description provided for @requestsHint.
  ///
  /// In ne, this message translates to:
  /// **'२४ घण्टाभित्र जवाफ दिनुहोस्'**
  String get requestsHint;

  /// No description provided for @requestNew.
  ///
  /// In ne, this message translates to:
  /// **'नयाँ अनुरोध'**
  String get requestNew;

  /// No description provided for @requestsToHandOver.
  ///
  /// In ne, this message translates to:
  /// **'सामान दिन बाँकी'**
  String get requestsToHandOver;

  /// No description provided for @requestsOlder.
  ///
  /// In ne, this message translates to:
  /// **'पुराना'**
  String get requestsOlder;

  /// No description provided for @acceptOrder.
  ///
  /// In ne, this message translates to:
  /// **'स्वीकार गर्नुहोस्'**
  String get acceptOrder;

  /// No description provided for @declineOrder.
  ///
  /// In ne, this message translates to:
  /// **'अस्वीकार गर्नुहोस्'**
  String get declineOrder;

  /// No description provided for @declineOrderConfirm.
  ///
  /// In ne, this message translates to:
  /// **'यो अनुरोध अस्वीकार गर्ने? पछि फिर्ता गर्न मिल्दैन।'**
  String get declineOrderConfirm;

  /// No description provided for @answerBefore.
  ///
  /// In ne, this message translates to:
  /// **'{time} सम्म जवाफ दिनुहोस्'**
  String answerBefore(String time);

  /// No description provided for @browseTitle.
  ///
  /// In ne, this message translates to:
  /// **'ताजा उपज'**
  String get browseTitle;

  /// No description provided for @browseEmpty.
  ///
  /// In ne, this message translates to:
  /// **'अहिले कुनै उपज छैन'**
  String get browseEmpty;

  /// No description provided for @browseNoMatch.
  ///
  /// In ne, this message translates to:
  /// **'केही भेटिएन। अर्को नाम वा दूरी छान्नुहोस्।'**
  String get browseNoMatch;

  /// No description provided for @browseEmptyBody.
  ///
  /// In ne, this message translates to:
  /// **'किसानले उपज थपेपछि यहाँ देखिन्छ। पछि फेरि हेर्नुहोस्।'**
  String get browseEmptyBody;

  /// No description provided for @browseShowAll.
  ///
  /// In ne, this message translates to:
  /// **'सबै उपज हेर्नुहोस्'**
  String get browseShowAll;

  /// No description provided for @browseDistanceTitle.
  ///
  /// In ne, this message translates to:
  /// **'कति टाढासम्म?'**
  String get browseDistanceTitle;

  /// No description provided for @browseDistanceNote.
  ///
  /// In ne, this message translates to:
  /// **'नजिकैको उपज देखाउन तपाईंको स्थान चाहिन्छ।'**
  String get browseDistanceNote;

  /// No description provided for @browseLocationDenied.
  ///
  /// In ne, this message translates to:
  /// **'स्थानको अनुमति छैन। जुनसुकै दूरीको उपज हेर्न सकिन्छ।'**
  String get browseLocationDenied;

  /// No description provided for @searchHint.
  ///
  /// In ne, this message translates to:
  /// **'तरकारी खोज्नुहोस्'**
  String get searchHint;

  /// No description provided for @searchClear.
  ///
  /// In ne, this message translates to:
  /// **'खोज मेटाउनुहोस्'**
  String get searchClear;

  /// No description provided for @categoryAll.
  ///
  /// In ne, this message translates to:
  /// **'सबै'**
  String get categoryAll;

  /// No description provided for @categoryLeafy.
  ///
  /// In ne, this message translates to:
  /// **'सागपात'**
  String get categoryLeafy;

  /// No description provided for @categoryRoot.
  ///
  /// In ne, this message translates to:
  /// **'जरे तरकारी'**
  String get categoryRoot;

  /// No description provided for @categoryFruiting.
  ///
  /// In ne, this message translates to:
  /// **'फल लाग्ने तरकारी'**
  String get categoryFruiting;

  /// No description provided for @categoryOther.
  ///
  /// In ne, this message translates to:
  /// **'अन्य'**
  String get categoryOther;

  /// No description provided for @nearMe.
  ///
  /// In ne, this message translates to:
  /// **'नजिकै'**
  String get nearMe;

  /// No description provided for @withinKm.
  ///
  /// In ne, this message translates to:
  /// **'{distance} कि.मी. भित्र'**
  String withinKm(String distance);

  /// No description provided for @anyDistance.
  ///
  /// In ne, this message translates to:
  /// **'जुनसुकै दूरी'**
  String get anyDistance;

  /// No description provided for @farmerRating.
  ///
  /// In ne, this message translates to:
  /// **'{rating} ({count})'**
  String farmerRating(String rating, String count);

  /// No description provided for @noRatings.
  ///
  /// In ne, this message translates to:
  /// **'अहिलेसम्म मूल्याङ्कन छैन'**
  String get noRatings;

  /// No description provided for @availableUntilDate.
  ///
  /// In ne, this message translates to:
  /// **'{date} सम्म'**
  String availableUntilDate(String date);

  /// No description provided for @howMuch.
  ///
  /// In ne, this message translates to:
  /// **'कति चाहियो?'**
  String get howMuch;

  /// No description provided for @buyMore.
  ///
  /// In ne, this message translates to:
  /// **'के.जी. बढाउनुहोस्'**
  String get buyMore;

  /// No description provided for @buyLess.
  ///
  /// In ne, this message translates to:
  /// **'के.जी. घटाउनुहोस्'**
  String get buyLess;

  /// No description provided for @buyTypeKg.
  ///
  /// In ne, this message translates to:
  /// **'के.जी. आफैँ लेख्नुहोस्'**
  String get buyTypeKg;

  /// No description provided for @phoneAfterAccept.
  ///
  /// In ne, this message translates to:
  /// **'किसानले स्वीकार गरेपछि फोन नम्बर देखिन्छ।'**
  String get phoneAfterAccept;

  /// No description provided for @listingGone.
  ///
  /// In ne, this message translates to:
  /// **'यो उपज हटाइयो'**
  String get listingGone;

  /// No description provided for @listingGoneBody.
  ///
  /// In ne, this message translates to:
  /// **'अब किन्न मिल्दैन। अर्को उपज हेर्नुहोस्।'**
  String get listingGoneBody;

  /// No description provided for @dateToday.
  ///
  /// In ne, this message translates to:
  /// **'आज'**
  String get dateToday;

  /// No description provided for @dateTomorrow.
  ///
  /// In ne, this message translates to:
  /// **'भोलि'**
  String get dateTomorrow;

  /// No description provided for @dateOther.
  ///
  /// In ne, this message translates to:
  /// **'अर्को मिति'**
  String get dateOther;

  /// No description provided for @totalLabel.
  ///
  /// In ne, this message translates to:
  /// **'जम्मा'**
  String get totalLabel;

  /// No description provided for @cashOnHandover.
  ///
  /// In ne, this message translates to:
  /// **'लिँदा नगद तिर्नुहोस्'**
  String get cashOnHandover;

  /// No description provided for @requestToBuy.
  ///
  /// In ne, this message translates to:
  /// **'किन्न अनुरोध गर्नुहोस्'**
  String get requestToBuy;

  /// No description provided for @requestSent.
  ///
  /// In ne, this message translates to:
  /// **'अनुरोध पठाइयो'**
  String get requestSent;

  /// No description provided for @requestEarlier.
  ///
  /// In ne, this message translates to:
  /// **'यो उपजको अनुरोध पहिले नै पठाउनुभएको थियो। त्यही अर्डर यहाँ छ।'**
  String get requestEarlier;

  /// No description provided for @quantityTooHigh.
  ///
  /// In ne, this message translates to:
  /// **'{quantity} के.जी. मात्र बाँकी छ।'**
  String quantityTooHigh(String quantity);

  /// No description provided for @myOrdersTitle.
  ///
  /// In ne, this message translates to:
  /// **'मेरा अर्डर'**
  String get myOrdersTitle;

  /// No description provided for @myOrdersEmpty.
  ///
  /// In ne, this message translates to:
  /// **'अहिले कुनै अर्डर छैन'**
  String get myOrdersEmpty;

  /// No description provided for @myOrdersEmptyBody.
  ///
  /// In ne, this message translates to:
  /// **'उपज छानेर किन्न अनुरोध गर्नुहोस्।'**
  String get myOrdersEmptyBody;

  /// No description provided for @ordersCount.
  ///
  /// In ne, this message translates to:
  /// **'{count} अर्डर'**
  String ordersCount(String count);

  /// No description provided for @orderDetails.
  ///
  /// In ne, this message translates to:
  /// **'विवरण'**
  String get orderDetails;

  /// No description provided for @hoursLeft.
  ///
  /// In ne, this message translates to:
  /// **'{count} घण्टा बाँकी'**
  String hoursLeft(String count);

  /// No description provided for @minutesLeft.
  ///
  /// In ne, this message translates to:
  /// **'{count} मिनेट बाँकी'**
  String minutesLeft(String count);

  /// No description provided for @goToBrowse.
  ///
  /// In ne, this message translates to:
  /// **'उपज हेर्नुहोस्'**
  String get goToBrowse;

  /// No description provided for @orderTitle.
  ///
  /// In ne, this message translates to:
  /// **'अर्डर'**
  String get orderTitle;

  /// No description provided for @cancelOrder.
  ///
  /// In ne, this message translates to:
  /// **'अनुरोध रद्द गर्नुहोस्'**
  String get cancelOrder;

  /// No description provided for @completeOrder.
  ///
  /// In ne, this message translates to:
  /// **'सामान दिइयो'**
  String get completeOrder;

  /// No description provided for @completeOrderConfirm.
  ///
  /// In ne, this message translates to:
  /// **'सामान दिएर नगद लिनुभयो?'**
  String get completeOrderConfirm;

  /// No description provided for @call.
  ///
  /// In ne, this message translates to:
  /// **'फोन गर्नुहोस्'**
  String get call;

  /// No description provided for @callFailed.
  ///
  /// In ne, this message translates to:
  /// **'फोन खुलेन। {phone} मा फोन गर्नुहोस्।'**
  String callFailed(String phone);

  /// No description provided for @pickupPoint.
  ///
  /// In ne, this message translates to:
  /// **'लिने ठाउँ'**
  String get pickupPoint;

  /// No description provided for @showOnMap.
  ///
  /// In ne, this message translates to:
  /// **'नक्सामा हेर्नुहोस्'**
  String get showOnMap;

  /// No description provided for @mapFailed.
  ///
  /// In ne, this message translates to:
  /// **'नक्सा खुलेन। फोन गरेर ठाउँ सोध्नुहोस्।'**
  String get mapFailed;

  /// No description provided for @serviceFeeLabel.
  ///
  /// In ne, this message translates to:
  /// **'सेवा शुल्क'**
  String get serviceFeeLabel;

  /// No description provided for @statusRequested.
  ///
  /// In ne, this message translates to:
  /// **'जवाफ आउन बाँकी'**
  String get statusRequested;

  /// No description provided for @statusAccepted.
  ///
  /// In ne, this message translates to:
  /// **'स्वीकृत'**
  String get statusAccepted;

  /// No description provided for @statusDeclined.
  ///
  /// In ne, this message translates to:
  /// **'अस्वीकृत'**
  String get statusDeclined;

  /// No description provided for @statusExpired.
  ///
  /// In ne, this message translates to:
  /// **'समय सकियो'**
  String get statusExpired;

  /// No description provided for @statusCompleted.
  ///
  /// In ne, this message translates to:
  /// **'पूरा भयो'**
  String get statusCompleted;

  /// No description provided for @statusCancelled.
  ///
  /// In ne, this message translates to:
  /// **'रद्द भयो'**
  String get statusCancelled;

  /// No description provided for @orderStatusTitle.
  ///
  /// In ne, this message translates to:
  /// **'अर्डरको अवस्था'**
  String get orderStatusTitle;

  /// No description provided for @stepRequested.
  ///
  /// In ne, this message translates to:
  /// **'अनुरोध'**
  String get stepRequested;

  /// No description provided for @farmerAnswersBefore.
  ///
  /// In ne, this message translates to:
  /// **'किसानले {time} सम्म जवाफ दिन्छन्।'**
  String farmerAnswersBefore(String time);

  /// No description provided for @rateFarmer.
  ///
  /// In ne, this message translates to:
  /// **'मूल्याङ्कन गर्नुहोस्'**
  String get rateFarmer;

  /// No description provided for @ratingStars.
  ///
  /// In ne, this message translates to:
  /// **'५ मध्ये {rating}'**
  String ratingStars(String rating);

  /// No description provided for @commentHint.
  ///
  /// In ne, this message translates to:
  /// **'टिप्पणी (ऐच्छिक)'**
  String get commentHint;

  /// No description provided for @sendReview.
  ///
  /// In ne, this message translates to:
  /// **'पठाउनुहोस्'**
  String get sendReview;

  /// No description provided for @reviewSent.
  ///
  /// In ne, this message translates to:
  /// **'धन्यवाद'**
  String get reviewSent;

  /// No description provided for @report.
  ///
  /// In ne, this message translates to:
  /// **'उजुरी गर्नुहोस्'**
  String get report;

  /// No description provided for @reportReasonLabel.
  ///
  /// In ne, this message translates to:
  /// **'के समस्या छ?'**
  String get reportReasonLabel;

  /// No description provided for @reportFake.
  ///
  /// In ne, this message translates to:
  /// **'नक्कली वा गलत'**
  String get reportFake;

  /// No description provided for @reportAbuse.
  ///
  /// In ne, this message translates to:
  /// **'दुर्व्यवहार'**
  String get reportAbuse;

  /// No description provided for @reportNoShow.
  ///
  /// In ne, this message translates to:
  /// **'सम्पर्क वा भेट भएन'**
  String get reportNoShow;

  /// No description provided for @reportOther.
  ///
  /// In ne, this message translates to:
  /// **'अन्य'**
  String get reportOther;

  /// No description provided for @reportSend.
  ///
  /// In ne, this message translates to:
  /// **'पठाउनुहोस्'**
  String get reportSend;

  /// No description provided for @reportSent.
  ///
  /// In ne, this message translates to:
  /// **'उजुरी पठाइयो'**
  String get reportSent;

  /// No description provided for @locationDenied.
  ///
  /// In ne, this message translates to:
  /// **'स्थानको अनुमति छैन। जिल्ला लेखेर अगाडि बढ्नुहोस्।'**
  String get locationDenied;

  /// No description provided for @locationBlocked.
  ///
  /// In ne, this message translates to:
  /// **'फोनको सेटिङबाट स्थानको अनुमति दिनुहोस्।'**
  String get locationBlocked;

  /// No description provided for @locationOff.
  ///
  /// In ne, this message translates to:
  /// **'फोनको लोकेसन खोल्नुहोस्।'**
  String get locationOff;

  /// No description provided for @locationImprecise.
  ///
  /// In ne, this message translates to:
  /// **'ठाउँ ठ्याक्कै भेटिएन। सही स्थानको अनुमति दिएर बाहिर गई फेरि प्रयास गर्नुहोस्।'**
  String get locationImprecise;

  /// No description provided for @locationUnavailable.
  ///
  /// In ne, this message translates to:
  /// **'स्थान भेटिएन। फेरि प्रयास गर्नुहोस्।'**
  String get locationUnavailable;

  /// No description provided for @photoFailed.
  ///
  /// In ne, this message translates to:
  /// **'फोटो खुलेन। अर्को फोटो छान्नुहोस्।'**
  String get photoFailed;

  /// No description provided for @photoPermission.
  ///
  /// In ne, this message translates to:
  /// **'फोनको सेटिङबाट क्यामेरा र फोटोको अनुमति दिनुहोस्।'**
  String get photoPermission;

  /// No description provided for @errorOffline.
  ///
  /// In ne, this message translates to:
  /// **'इन्टरनेट छैन। जडान जाँचेर फेरि प्रयास गर्नुहोस्।'**
  String get errorOffline;

  /// No description provided for @errorTimeout.
  ///
  /// In ne, this message translates to:
  /// **'इन्टरनेट ढिलो छ। फेरि प्रयास गर्नुहोस्।'**
  String get errorTimeout;

  /// No description provided for @errorUnknown.
  ///
  /// In ne, this message translates to:
  /// **'काम भएन। फेरि प्रयास गर्नुहोस्।'**
  String get errorUnknown;

  /// No description provided for @errorValidationFailed.
  ///
  /// In ne, this message translates to:
  /// **'भरेको विवरण जाँचेर फेरि पठाउनुहोस्।'**
  String get errorValidationFailed;

  /// No description provided for @errorUnauthenticated.
  ///
  /// In ne, this message translates to:
  /// **'फेरि साइन इन गर्नुहोस्।'**
  String get errorUnauthenticated;

  /// No description provided for @errorInvalidCode.
  ///
  /// In ne, this message translates to:
  /// **'कोड मिलेन। फेरि लेख्नुहोस् वा नयाँ कोड लिनुहोस्।'**
  String get errorInvalidCode;

  /// No description provided for @errorInvalidRefreshToken.
  ///
  /// In ne, this message translates to:
  /// **'फेरि साइन इन गर्नुहोस्।'**
  String get errorInvalidRefreshToken;

  /// No description provided for @errorForbidden.
  ///
  /// In ne, this message translates to:
  /// **'यो गर्न मिल्दैन। पछाडि जानुहोस्।'**
  String get errorForbidden;

  /// No description provided for @errorSuspended.
  ///
  /// In ne, this message translates to:
  /// **'खाता रोकिएको छ। किसान टोलीलाई सम्पर्क गर्नुहोस्।'**
  String get errorSuspended;

  /// No description provided for @errorWrongRole.
  ///
  /// In ne, this message translates to:
  /// **'यो खाताबाट मिल्दैन। अर्को नम्बरले साइन इन गर्नुहोस्।'**
  String get errorWrongRole;

  /// No description provided for @errorProfileRequired.
  ///
  /// In ne, this message translates to:
  /// **'पहिले प्रोफाइल भर्नुहोस्।'**
  String get errorProfileRequired;

  /// No description provided for @errorNotFound.
  ///
  /// In ne, this message translates to:
  /// **'यो अब छैन। सूची ताजा गर्नुहोस्।'**
  String get errorNotFound;

  /// No description provided for @errorProfileExists.
  ///
  /// In ne, this message translates to:
  /// **'प्रोफाइल बनिसकेको छ। एप फेरि खोल्नुहोस्।'**
  String get errorProfileExists;

  /// No description provided for @errorDuplicateRequest.
  ///
  /// In ne, this message translates to:
  /// **'अनुरोध पठाइसकिएको छ। मेरा अर्डर हेर्नुहोस्।'**
  String get errorDuplicateRequest;

  /// No description provided for @errorInvalidStatus.
  ///
  /// In ne, this message translates to:
  /// **'यो अर्डर बदलिसकेको छ। ताजा गरेर हेर्नुहोस्।'**
  String get errorInvalidStatus;

  /// No description provided for @errorOrderExpired.
  ///
  /// In ne, this message translates to:
  /// **'अनुरोधको समय सकियो। नयाँ अनुरोध चाहिन्छ।'**
  String get errorOrderExpired;

  /// No description provided for @errorInsufficientStock.
  ///
  /// In ne, this message translates to:
  /// **'त्यति बाँकी छैन। बाँकी के.जी. हेर्नुहोस्।'**
  String get errorInsufficientStock;

  /// No description provided for @errorListingUnavailable.
  ///
  /// In ne, this message translates to:
  /// **'यो उपज अब बिक्रीमा छैन। अर्को छान्नुहोस्।'**
  String get errorListingUnavailable;

  /// No description provided for @errorAlreadyReviewed.
  ///
  /// In ne, this message translates to:
  /// **'मूल्याङ्कन भइसकेको छ।'**
  String get errorAlreadyReviewed;

  /// No description provided for @errorPhotoTooLarge.
  ///
  /// In ne, this message translates to:
  /// **'फोटो ठूलो छ। अर्को फोटो छान्नुहोस्।'**
  String get errorPhotoTooLarge;

  /// No description provided for @errorPhotoType.
  ///
  /// In ne, this message translates to:
  /// **'यो फोटो मिल्दैन। नयाँ फोटो खिच्नुहोस्।'**
  String get errorPhotoType;

  /// No description provided for @errorPhotoMissing.
  ///
  /// In ne, this message translates to:
  /// **'फोटो हरायो। हटाएर फेरि थप्नुहोस्।'**
  String get errorPhotoMissing;

  /// No description provided for @errorOtpRateLimited.
  ///
  /// In ne, this message translates to:
  /// **'धेरै कोड मागियो। एक घण्टापछि प्रयास गर्नुहोस्।'**
  String get errorOtpRateLimited;

  /// No description provided for @errorRateLimited.
  ///
  /// In ne, this message translates to:
  /// **'अहिलेको सीमा पुग्यो। पछि प्रयास गर्नुहोस्।'**
  String get errorRateLimited;

  /// No description provided for @errorInternal.
  ///
  /// In ne, this message translates to:
  /// **'हाम्रो तर्फ समस्या छ। केही बेरपछि प्रयास गर्नुहोस्।'**
  String get errorInternal;

  /// No description provided for @amountTooHigh.
  ///
  /// In ne, this message translates to:
  /// **'१,००,००० सम्म मात्र मिल्छ।'**
  String get amountTooHigh;

  /// No description provided for @nameTooLong.
  ///
  /// In ne, this message translates to:
  /// **'८० अक्षरसम्म मात्र लेख्नुहोस्।'**
  String get nameTooLong;

  /// No description provided for @textTooLong.
  ///
  /// In ne, this message translates to:
  /// **'१,००० अक्षरसम्म मात्र लेख्नुहोस्।'**
  String get textTooLong;

  /// No description provided for @draftDateTooFar.
  ///
  /// In ne, this message translates to:
  /// **'एक वर्षभित्रको मिति छान्नुहोस्।'**
  String get draftDateTooFar;

  /// No description provided for @listingPast.
  ///
  /// In ne, this message translates to:
  /// **'मिति सकियो'**
  String get listingPast;

  /// No description provided for @errorDatePassed.
  ///
  /// In ne, this message translates to:
  /// **'मिति सकियो। हटाएर नयाँ मितिसहित थप्नुहोस्।'**
  String get errorDatePassed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ne'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ne':
      return AppLocalizationsNe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
