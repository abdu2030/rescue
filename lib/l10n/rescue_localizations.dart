import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'rescue_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of RescueLocalizations
/// returned by `RescueLocalizations.of(context)`.
///
/// Applications need to include `RescueLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/rescue_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: RescueLocalizations.localizationsDelegates,
///   supportedLocales: RescueLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the RescueLocalizations.supportedLocales
/// property.
abstract class RescueLocalizations {
  RescueLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static RescueLocalizations of(BuildContext context) {
    return Localizations.of<RescueLocalizations>(context, RescueLocalizations)!;
  }

  static const LocalizationsDelegate<RescueLocalizations> delegate =
      _RescueLocalizationsDelegate();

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
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'Return home'**
  String get returnHome;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'{percent} %'**
  String percent(int percent);

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'Today, {time}'**
  String timeToday(String time);

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'{date}, {time}'**
  String timeOnDay(String date, String time);

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'Practice version'**
  String get practiceTitle;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'This is marked as an exercise, not as a real emergency.'**
  String get practiceNote;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'Report code'**
  String get reportCode;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'Say this code to help others find your report.'**
  String get reportCodeHint;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'My reports'**
  String get myReports;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'Is this phone ready?'**
  String get readinessTitle;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'Check space, battery, internet, and permissions'**
  String get readinessSubtitle;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get navReport;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get navSafety;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Assignments'**
  String get navAssignments;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get navMap;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get navAlerts;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Mesh'**
  String get navMesh;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Field map'**
  String get navFieldMap;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Incidents'**
  String get navIncidents;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Teams'**
  String get navTeams;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get navReports;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Change role'**
  String get roleChange;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'View as'**
  String get roleViewAs;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Guest reporter'**
  String get roleGuest;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Emergency reporting and safety instructions only.'**
  String get roleGuestNote;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Citizen'**
  String get roleCitizen;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Report emergencies and follow public alerts.'**
  String get roleCitizenNote;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Volunteer'**
  String get roleVolunteer;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Citizen tools with volunteer assistance context.'**
  String get roleVolunteerNote;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Responder'**
  String get roleResponder;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Assignments, field updates, mesh status, and alerts.'**
  String get roleResponderNote;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Field coordinator'**
  String get roleCoordinator;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Field map, incidents, teams, alerts, and coordination.'**
  String get roleCoordinatorNote;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Network and sync status'**
  String get statusLabel;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'check if this phone is ready'**
  String get statusHint;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Internet not checked'**
  String get internetUnknown;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Internet offline'**
  String get internetOffline;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Internet limited'**
  String get internetLimited;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Internet online'**
  String get internetOnline;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Mesh searching'**
  String get meshSearching;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Mesh connected'**
  String get meshConnected;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Mesh unavailable'**
  String get meshUnavailable;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Reports not checked'**
  String get syncUnknown;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'No reports waiting'**
  String get syncIdle;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 report waiting} other{{count} reports waiting}}'**
  String syncQueued(int count);

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Sync running'**
  String get syncRunning;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Reports cannot be saved'**
  String get syncBlocked;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Reports may be missing'**
  String get syncIncomplete;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'Phone almost full'**
  String get spaceLow;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'Works without internet'**
  String get homeOfflineTitle;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'An SOS or a report is saved on this phone first.'**
  String get homeOfflineNote;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'Emergency help'**
  String get homeHeading;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'Use SOS when you cannot safely fill in details. Call official emergency numbers when phone service is available.'**
  String get homeIntro;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'Save SOS now'**
  String get homeSos;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'Report an emergency'**
  String get homeReport;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'See what happened to your SOS and reports'**
  String get homeMyReportsNote;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'People using offline mesh phones during an emergency exercise'**
  String get homePicture;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'Safety instructions'**
  String get homeSafety;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'Flood, fire, and medical basics available offline'**
  String get homeSafetyNote;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'Guest privacy'**
  String get homePrivacy;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'Only emergency report details are prepared from this screen'**
  String get homePrivacyNote;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'RescueMesh does not replace official emergency telephone services. A saved SOS is not an authority acknowledgement.'**
  String get homeNoReplacement;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'SOS'**
  String get sosTitle;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Saving your SOS'**
  String get sosSaving;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'SOS not saved'**
  String get sosNotSaved;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'SOS saved on this phone'**
  String get sosSaved;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'SOS cancelled'**
  String get sosCancelled;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Nothing was stored'**
  String get sosNothingStored;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Call an official emergency number if you can, or try again.'**
  String get sosNothingStoredNote;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Another phone may already have it. A signed cancellation is saved on this phone and will follow it.'**
  String get sosCancellationFollows;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'It was removed from this phone. No other phone has it.'**
  String get sosRemoved;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'The SOS was not cancelled'**
  String get sosCancelFailed;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'It is still saved on this phone. Try again.'**
  String get sosCancelFailedNote;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Not included. This version cannot read the position of the phone.'**
  String get sosNoPlace;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get sosBattery;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Sender'**
  String get sosSender;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Unverified sender'**
  String get sosUnverified;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Cancel SOS'**
  String get sosCancel;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You have 1 second to cancel before it may leave this phone.} other{You have {count} seconds to cancel before it may leave this phone.}}'**
  String sosSecondsLeft(int count);

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Do not wait'**
  String get sosDoNotWait;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Save a new SOS'**
  String get sosSaveNew;

  /// After an SOS or report was saved
  ///
  /// In en, this message translates to:
  /// **'Report saved'**
  String get savedTitle;

  /// After an SOS or report was saved
  ///
  /// In en, this message translates to:
  /// **'Saved securely on this phone.'**
  String get savedHeading;

  /// After an SOS or report was saved
  ///
  /// In en, this message translates to:
  /// **'You can follow, correct, or cancel it under My reports.'**
  String get savedFollow;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Emergency report'**
  String get reportTitle;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get reportLeave;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String reportStep(int step, int total);

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Not saved on this phone'**
  String get reportUnsaved;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'The report could not be stored securely. Keep the app open, and call official emergency numbers if you can.'**
  String get reportUnsavedNote;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get reportBack;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get reportNext;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Encrypting evidence'**
  String get reportEncrypting;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Save emergency report'**
  String get reportSave;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone first'**
  String get typeSavedFirst;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'You can fill in a report without internet.'**
  String get typeSavedFirstNote;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Select the emergency'**
  String get typeHeading;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Choose the closest match. You can add details on the next screen.'**
  String get typeIntro;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Tap to continue'**
  String get typeTap;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'{type, select, medical{Medical emergency} fire{Fire} flood{Flood} buildingCollapse{Building collapse} violence{Violence or security threat} missingOrTrapped{Missing or trapped person} road{Road incident} other{Other emergency}}'**
  String incidentType(String type);

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Where is it?'**
  String get placeHeading;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'The phone does not add its position'**
  String get placeNoPosition;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'This version cannot read it yet. Describe the place so that people can find it.'**
  String get placeNoPositionNote;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Place or landmark'**
  String get placeLabel;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Example: Low crossing behind the school'**
  String get placeExample;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Leave it empty if you do not know.'**
  String get placeHelp;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Essential details'**
  String get detailsHeading;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Capture the minimum useful report first. Extra sharing choices stay available below.'**
  String get detailsIntro;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'What happened?'**
  String get detailsDescription;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Example: A minibus rolled over near the intersection.'**
  String get detailsExample;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'How urgent is it?'**
  String get detailsUrgency;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Life-threatening'**
  String get urgencyLifeThreatening;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'High urgency'**
  String get urgencyHigh;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Needs help soon'**
  String get urgencySoon;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Information only'**
  String get urgencyInformation;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'People affected: {count}'**
  String peopleAffectedCount(int count);

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'People affected: not given'**
  String get peopleAffectedUnknown;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Someone is injured or trapped'**
  String get injuredOrTrapped;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Accessibility or medical needs'**
  String get accessibilityNeeds;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Examples: wheelchair access, medication, child, elder.'**
  String get accessibilityExamples;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Immediate hazard nearby'**
  String get immediateHazard;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Examples: fire, flood water, unstable structure, violence.'**
  String get hazardExamples;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Timestamp and visibility'**
  String get detailsMore;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Optional controls for review before saving'**
  String get detailsMoreNote;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Report timestamp'**
  String get detailsTime;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Captured at {time}'**
  String detailsTimeNote(String time);

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Use current time'**
  String get detailsNow;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Visibility preference'**
  String get visibilityLabel;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Authorised responders only'**
  String get visibilityResponders;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Nearby relay devices'**
  String get visibilityRelay;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Public alert if approved'**
  String get visibilityPublic;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Review and submit'**
  String get reviewHeading;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Privacy notice'**
  String get reviewPrivacy;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Your report is saved securely on this phone and shared only through authorised RescueMesh delivery paths.'**
  String get reviewPrivacyNote;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Incident type'**
  String get reviewType;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get reviewDescription;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'No description added'**
  String get reviewNoDescription;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Urgency'**
  String get reviewUrgency;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Timestamp'**
  String get reviewTime;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Place'**
  String get place;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Not known'**
  String get placeUnknown;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'People affected'**
  String get peopleAffected;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'{count}, injured or trapped: {injured, select, true{yes} other{no}}'**
  String reviewPeople(int count, String injured);

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Accessibility needs'**
  String get reviewAccessibility;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Immediate hazard'**
  String get reviewHazard;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Identity sharing'**
  String get reviewIdentity;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Share minimal identity until authorised help responds'**
  String get reviewIdentityNote;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get reviewAttachments;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get reviewNoAttachments;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Share with authorised responders only'**
  String get reviewVisibilityResponders;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Share with nearby relay devices'**
  String get reviewVisibilityRelay;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Public safety alert if approved'**
  String get reviewVisibilityPublic;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Optional evidence'**
  String get evidenceHeading;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Evidence is unavailable'**
  String get evidenceUnavailable;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'This phone cannot store files securely right now. Continue with the report details.'**
  String get evidenceUnavailableNote;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Emergency details go first'**
  String get evidenceLater;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'You can continue without evidence. Files are encrypted on this phone, and wait until after the report details.'**
  String get evidenceLaterNote;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Added to this report ({count} of {max})'**
  String evidenceAdded(int count, int max);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Add evidence'**
  String get evidenceAdd;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get evidenceTakePhoto;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Uses the camera'**
  String get evidenceTakePhotoNote;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Record a short video'**
  String get evidenceRecordVideo;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Up to {seconds} seconds'**
  String evidenceSeconds(int seconds);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Record a voice note'**
  String get evidenceRecordVoice;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Up to {minutes} minutes'**
  String evidenceMinutes(int minutes);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Choose a photo'**
  String get evidenceChoosePhoto;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Up to {size}'**
  String evidenceUpTo(String size);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Choose a video'**
  String get evidenceChooseVideo;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Up to {size}, or compressed to fit'**
  String evidenceVideoUpTo(String size);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Choose an audio file'**
  String get evidenceChooseAudio;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Choose a document'**
  String get evidenceChooseDocument;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'PDF, text, Word, or spreadsheet up to {size}'**
  String evidenceDocumentUpTo(String size);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Encrypting the file'**
  String get evidenceEncrypting;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'It is not saved yet. Keep the app open.'**
  String get evidenceEncryptingNote;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Evidence was not added'**
  String get evidenceNotAdded;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'This report is full'**
  String get evidenceFull;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'A report can have up to {max} files. Remove one to add another.'**
  String evidenceTooMany(int max);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Recording voice note'**
  String get evidenceRecording;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'{time} of {limit}'**
  String evidenceRecorded(String time, String limit);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Stop and add'**
  String get evidenceStop;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Discard recording'**
  String get evidenceDiscard;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'{kind, select, photo{Photo} video{Video} voiceNote{Voice note} audio{Audio file} other{Document}}'**
  String evidenceKind(String kind);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'{kind}, {size}'**
  String evidenceSummary(String kind, String size);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'{summary}. Encrypted on this phone.'**
  String evidenceStored(String summary);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'{summary}. Compressed copy encrypted on this phone. The original was too large to keep.'**
  String evidenceStoredSmaller(String summary);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'{kind, select, photo{Remove photo} video{Remove video} voiceNote{Remove voice note} audio{Remove audio file} other{Remove document}}'**
  String evidenceRemove(String kind);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'{kind, select, photo{Remove this photo?} video{Remove this video?} voiceNote{Remove this voice note?} audio{Remove this audio file?} other{Remove this document?}}'**
  String evidenceRemoveQuestion(String kind);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'It will be permanently deleted from RescueMesh on this phone.'**
  String get evidenceRemoveNote;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get evidenceKeep;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get evidenceRemoveConfirm;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'RescueMesh does not have permission to use this. Allow it in the phone settings, or continue without it.'**
  String get evidenceNoPermission;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Nothing was added. Try again, or continue without it.'**
  String get evidenceCaptureFailed;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'This type of file cannot be added. Choose a different file.'**
  String get evidenceUnsupported;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'The file is empty, so it was not added. Try again.'**
  String get evidenceEmpty;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'The file is too large, so it was not added. Choose a smaller one.'**
  String get evidenceTooLarge;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'This report has reached its {size} limit. Remove a file to add another.'**
  String evidenceReportFull(String size);

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'RescueMesh has reached its storage limit on this phone. Remove evidence you no longer need.'**
  String get evidenceAppFull;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'This phone is almost full, so the file was not added. The space that is left is kept for an SOS and for reports without files. Free up space, or continue without it.'**
  String get evidencePhoneLow;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'This phone is out of storage, so the file was not added. Free up space, or continue without it.'**
  String get evidencePhoneFull;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'The file could not be stored securely, so it was not added. Your report details are not affected.'**
  String get evidenceStorageFailed;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get stateDraft;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'It is not leaving this phone.'**
  String get stateDraftNote;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone'**
  String get stateQueued;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Only this phone has it. This version cannot pass reports on yet, so call an official emergency number if you can.'**
  String get stateQueuedNote;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 phone nearby is carrying it} other{{count} phones nearby are carrying it}}'**
  String stateRelayed(int count);

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'They try to pass it on. This does not mean that help knows about it.'**
  String get stateRelayedNote;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Uploaded by a phone with internet'**
  String get stateUploaded;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'The coordination centre has not confirmed it yet.'**
  String get stateUploadedNote;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Received by the coordination centre'**
  String get stateReceived;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'No coordinator has confirmed it yet.'**
  String get stateReceivedNote;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Seen by a coordinator'**
  String get stateAcknowledged;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Checked and confirmed'**
  String get stateVerified;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'This is not a promise that help is on the way.'**
  String get stateNoPromise;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Could not be passed on. Trying again.'**
  String get stateFailed;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'It is still saved on this phone.'**
  String get stateFailedNote;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Too old to pass on'**
  String get stateExpired;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Phones no longer pass it on. Save a new report if you still need help.'**
  String get stateExpiredNote;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Cancelled by you'**
  String get stateCancelled;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'You withdrew it.'**
  String get stateCancelledNote;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Refused'**
  String get stateRejected;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'It will not be handled.'**
  String get stateRejectedNote;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Not passed on yet'**
  String get missingRelay;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Not confirmed by the coordination centre yet'**
  String get missingReceipt;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Not seen by a coordinator yet'**
  String get missingAcknowledgement;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'It was already reported.'**
  String get refusalDuplicate;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'There was not enough information.'**
  String get refusalInformation;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'The place is outside the area they cover.'**
  String get refusalArea;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'No reason was given.'**
  String get refusalOther;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'The connection to the other phone was lost. That phone may still have it.'**
  String get failureConnection;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'The other phone did not take it.'**
  String get failureRefused;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'It was a mistake'**
  String get cancelMistake;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'I am safe now'**
  String get cancelSafe;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'Help is no longer needed'**
  String get cancelNotNeeded;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'I reported it twice'**
  String get cancelDuplicate;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Loading reports'**
  String get reportsLoading;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Your reports cannot be read right now'**
  String get reportsUnreadable;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'What you saved is still on this phone.'**
  String get reportsUnreadableNote;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Older reports may be missing'**
  String get reportsMissing;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'The storage of this phone was damaged. Everything that could still be read is listed here. If a report is missing and you still need help, save it again. Found: {time}.'**
  String reportsMissingNote(String time);

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 report is only on this phone} other{{count} reports are only on this phone}}'**
  String reportsOnlyHere(int count);

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'This version cannot pass reports on yet, so call an official emergency number if you can.'**
  String get reportsOnlyHereNote;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Unfinished report'**
  String get reportsUnfinished;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Changed: {time}'**
  String reportsChangedAt(String time);

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Saved: {time}'**
  String reportsSavedAt(String time);

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'SOS and reports that you save appear here.'**
  String get reportsNone;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get reportPageTitle;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'This report is not on this phone any more.'**
  String get reportGone;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'What happened to it'**
  String get reportHistory;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'What it says'**
  String get reportContent;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'What happened'**
  String get reportDescription;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Not described'**
  String get reportNotDescribed;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Your correction has not come as far yet.'**
  String get reportCorrectionBehind;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'A signed cancellation is saved on this phone. It has not been passed on yet, so other phones may still show the report.'**
  String get reportCancellationWaits;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Correct this report'**
  String get reportCorrect;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Correct this SOS'**
  String get reportCorrectSos;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Cancel this report'**
  String get reportCancel;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Cancel this SOS'**
  String get reportCancelSos;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'It was not cancelled'**
  String get reportNotCancelled;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Nothing changed. Try again.'**
  String get reportNotCancelledNote;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Removed from this phone. No other phone has it.'**
  String get reportRemoved;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Delete this report?'**
  String get reportDeleteQuestion;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Delete this SOS?'**
  String get reportDeleteSosQuestion;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Only this phone has it. The report and its photos and recordings cannot be restored.'**
  String get reportDeleteNote;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Only this phone has it. It cannot be restored.'**
  String get reportDeleteSosNote;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get reportKeep;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get reportDelete;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Why do you cancel it?'**
  String get reportCancelReason;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Another phone may already have it. A signed cancellation follows it. This cannot be undone.'**
  String get reportCancelReasonNote;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Do not cancel it'**
  String get reportDoNotCancel;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'You began to write it'**
  String get timelineBegan;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'You corrected it'**
  String get timelineCorrected;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'{reason}.'**
  String timelineReason(String reason);

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Changed: {fields}.'**
  String timelineChanged(String fields);

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'place'**
  String get fieldPlace;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'what happened'**
  String get fieldDescription;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'people affected'**
  String get fieldPeople;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'injured or trapped'**
  String get fieldInjured;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'accessibility or medical needs'**
  String get fieldAccessibility;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'hazard nearby'**
  String get fieldHazard;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'The cancellation has not been passed on yet.'**
  String get cancellationQueued;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'The cancellation was not needed any more.'**
  String get cancellationNotNeeded;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'The cancellation: {state}'**
  String cancellationState(String state);

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'The correction has not been passed on yet.'**
  String get correctionQueued;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'The correction was not needed any more.'**
  String get correctionNotNeeded;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'The correction: {state}'**
  String correctionState(String state);

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Correct report'**
  String get correctionTitle;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Correct SOS'**
  String get correctionSosTitle;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Change only what is wrong or missing. What you saved before stays in the history.'**
  String get correctionIntro;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'One fewer'**
  String get correctionFewer;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'One more'**
  String get correctionMore;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Save correction'**
  String get correctionSave;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'The correction was not saved'**
  String get correctionNotSaved;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'The report did not change. Try again.'**
  String get correctionNotSavedNote;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Checking the phone'**
  String get readinessChecking;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Not known'**
  String get readinessUnknown;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Can this phone save an SOS?'**
  String get readinessSaving;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Is there enough space?'**
  String get readinessSpace;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Is there enough battery?'**
  String get readinessBattery;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Is every report passed on?'**
  String get readinessWaiting;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Is there internet?'**
  String get readinessInternet;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Can you record a voice note?'**
  String get readinessMicrophone;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Free up space'**
  String get fixSpace;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Open battery saver'**
  String get fixBattery;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Open my reports'**
  String get fixWaiting;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Open internet settings'**
  String get fixInternet;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Open app permissions'**
  String get fixMicrophone;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'This page did not open. Look for it in the settings.'**
  String get fixFailed;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'This phone does not say.'**
  String get readinessNoAnswer;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'The storage of this phone was damaged, so older reports may be missing. Look at My reports.'**
  String get readinessDamaged;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'It is stored encrypted on this phone.'**
  String get savingYes;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'The protected storage does not open. Call an official emergency number if you need help.'**
  String get savingNo;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'No report is waiting on this phone.'**
  String get waitingYes;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 report is only on this phone. This version cannot pass reports on yet.} other{{count} reports are only on this phone. This version cannot pass reports on yet.}}'**
  String waitingNo(int count);

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'The phone can reach the internet.'**
  String get internetYes;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'The phone is on a network that does not reach the internet.'**
  String get internetNoAccess;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'The phone has no network. You can still save an SOS or a report.'**
  String get internetNo;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'RescueMesh may use the microphone.'**
  String get microphoneYes;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'RescueMesh may not use the microphone. Only voice notes need it.'**
  String get microphoneNo;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'{size} free.'**
  String spaceFree(String size);

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Photos and videos may be refused.'**
  String get spaceRefused;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Some space is kept for an SOS.'**
  String get spaceReserve;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{RescueMesh keeps 1 file with {size}.} other{RescueMesh keeps {count} files with {size}.}}'**
  String spaceFiles(int count, String size);

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Charging.'**
  String get batteryCharging;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'{percent} %, charging.'**
  String batteryChargingAt(int percent);

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'{percent} %.'**
  String batteryYes(int percent);

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'{percent} %. Battery saver makes it last longer.'**
  String batteryNo(int percent);

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'This phone cannot save an SOS right now'**
  String get phoneCannotSave;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Call an official emergency number if you need help.'**
  String get phoneCannotSaveNote;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Not everything could be checked'**
  String get phoneNotChecked;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'This phone is ready'**
  String get phoneReady;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'You can save an SOS or a report.'**
  String get phoneCanSave;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 thing to look at} other{{count} things to look at}}'**
  String phoneThings(int count);

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'You can still save an SOS or a report.'**
  String get phoneCanStillSave;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Nearby phones'**
  String get nearbyPhones;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'No nearby phones'**
  String get nearbyNone;

  /// Check of the phone. Each question has the answer yes or no
  ///
  /// In en, this message translates to:
  /// **'Passing reports from phone to phone is not in this version yet. Reports stay on this phone.'**
  String get nearbyNote;

  /// Technical report about the phone. The report itself stays in English
  ///
  /// In en, this message translates to:
  /// **'Create a diagnostic report'**
  String get diagnosticCreate;

  /// Technical report about the phone. The report itself stays in English
  ///
  /// In en, this message translates to:
  /// **'Diagnostic report'**
  String get diagnosticTitle;

  /// Technical report about the phone. The report itself stays in English
  ///
  /// In en, this message translates to:
  /// **'Nothing is sent by itself'**
  String get diagnosticNotSent;

  /// Technical report about the phone. The report itself stays in English
  ///
  /// In en, this message translates to:
  /// **'This is the whole report. It has no names, places, keys, or texts from your reports.'**
  String get diagnosticNotSentNote;

  /// Technical report about the phone. The report itself stays in English
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get diagnosticShare;

  /// Technical report about the phone. The report itself stays in English
  ///
  /// In en, this message translates to:
  /// **'There is no app to share with.'**
  String get diagnosticNoApp;

  /// Technical report about the phone. The report itself stays in English
  ///
  /// In en, this message translates to:
  /// **'Save as file'**
  String get diagnosticSave;

  /// Technical report about the phone. The report itself stays in English
  ///
  /// In en, this message translates to:
  /// **'The report is saved as a file.'**
  String get diagnosticSaved;

  /// Technical report about the phone. The report itself stays in English
  ///
  /// In en, this message translates to:
  /// **'That did not work. Nothing was saved.'**
  String get diagnosticFailed;

  /// Safety instructions
  ///
  /// In en, this message translates to:
  /// **'Controlled exercise guidance'**
  String get safetyExercise;

  /// Safety instructions
  ///
  /// In en, this message translates to:
  /// **'Move away from immediate danger if you can do so safely. Call official emergency services when available.'**
  String get safetyExerciseNote;

  /// Safety instructions
  ///
  /// In en, this message translates to:
  /// **'Flood water'**
  String get safetyFlood;

  /// Safety instructions
  ///
  /// In en, this message translates to:
  /// **'Avoid walking or driving through moving water. Move to higher ground and wait for verified instructions.'**
  String get safetyFloodNote;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Secure unlock'**
  String get unlockTitle;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Unlock RescueMesh'**
  String get unlockHeading;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Use your device screen lock or biometric unlock to reopen protected information.'**
  String get unlockIntro;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Use device unlock'**
  String get unlockUse;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Open guest emergency mode'**
  String get unlockGuest;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Authentication'**
  String get accountTitle;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Device registration shell'**
  String get accountShell;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Registration can be prepared offline, but organisation approval must be checked online before protected sync data is trusted.'**
  String get accountShellNote;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Device identity'**
  String get accountDevice;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Preparing device identity'**
  String get accountDevicePreparing;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Generating a local device key in secure storage.'**
  String get accountDevicePreparingNote;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Key {id}'**
  String accountKey(String id);

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get accountPending;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get accountReady;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Local app lock'**
  String get accountLock;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Protected reports and organisation data require device unlock.'**
  String get accountLockNote;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get accountLocked;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Unlocked'**
  String get accountUnlocked;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Guest emergency mode'**
  String get accountGuestOnly;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Guest only'**
  String get accountGuestOnlyShort;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get accountUnlock;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get accountLockNow;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Guest mode'**
  String get accountGuest;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Organisation registration'**
  String get accountRegistration;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Invitation code'**
  String get accountCode;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Prepare registration'**
  String get accountPrepare;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Load exercise snapshot'**
  String get accountExercise;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Offline authorisation'**
  String get accountOffline;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'No offline authorisation snapshot'**
  String get offlineNone;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Authorised for offline use'**
  String get offlineActive;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Grace period active'**
  String get offlineGrace;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Authorisation expired'**
  String get offlineExpired;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Authorisation revoked'**
  String get offlineRevoked;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get offlineNoneShort;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get offlineActiveShort;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Grace'**
  String get offlineGraceShort;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get offlineExpiredShort;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get offlineRevokedShort;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Sign in online before protected sync.'**
  String get offlineSignIn;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Valid until {end} with grace until {graceEnd}.'**
  String offlineValid(String end, String graceEnd);

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get accountStatus;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Device identity ready for registration.'**
  String get messageIdentity;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Protected organisation data unlocked.'**
  String get messageUnlocked;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Unlock was cancelled or failed.'**
  String get messageUnlockFailed;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Guest mode allows emergency reporting only.'**
  String get messageGuest;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Invitation code is too short.'**
  String get messageCode;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Registration request saved. It still needs an online organisation check.'**
  String get messageRegistration;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Offline authorisation snapshot saved with a 24 hour grace period.'**
  String get messageSnapshot;

  /// Unlock, and preparation of an account
  ///
  /// In en, this message translates to:
  /// **'Protected organisation data locked.'**
  String get messageLocked;
}

class _RescueLocalizationsDelegate
    extends LocalizationsDelegate<RescueLocalizations> {
  const _RescueLocalizationsDelegate();

  @override
  Future<RescueLocalizations> load(Locale locale) {
    return SynchronousFuture<RescueLocalizations>(
      lookupRescueLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_RescueLocalizationsDelegate old) => false;
}

RescueLocalizations lookupRescueLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return RescueLocalizationsEn();
  }

  throw FlutterError(
    'RescueLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
