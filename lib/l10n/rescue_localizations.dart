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

  /// Button on the page of a saved SOS or report. It ends nothing
  ///
  /// In en, this message translates to:
  /// **'Close this page'**
  String get closePage;

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'{percent} %'**
  String percent(int percent);

  /// Used on several screens
  ///
  /// In en, this message translates to:
  /// **'{date}, {time}'**
  String timeOnDay(String date, String time);

  /// Less than a minute ago. {time} is the clock, such as 14:18.
  ///
  /// In en, this message translates to:
  /// **'Just now ({time})'**
  String timeJustNow(String time);

  /// How long ago first, then the clock, such as "12 min ago (14:18)".
  ///
  /// In en, this message translates to:
  /// **'{count} min ago ({time})'**
  String timeMinutesAgo(int count, String time);

  /// How long ago first, then the clock or the day and the clock.
  ///
  /// In en, this message translates to:
  /// **'{count} h ago ({time})'**
  String timeHoursAgo(int count, String time);

  /// How long ago first, then the day and the clock.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}} ({time})'**
  String timeDaysAgo(int count, String time);

  /// Instead of a time, when the clock of the phone was wrong by years while something was written
  ///
  /// In en, this message translates to:
  /// **'Time not known'**
  String get timeNotKnown;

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
  /// **'Help'**
  String get navHome;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get navSafety;

  /// Name of a page in the bar at the bottom
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get navTasks;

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

  /// Name of a page in the bar at the bottom
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get navNetwork;

  /// Name of a page at the bottom of the screen
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get navMore;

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
  /// **'Tasks, map, alerts, and network.'**
  String get roleResponderNote;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Field coordinator'**
  String get roleCoordinator;

  /// Choice of a role, only in development
  ///
  /// In en, this message translates to:
  /// **'Reports, map, teams, and alerts.'**
  String get roleCoordinatorNote;

  /// State of the phone at the top of the screen, very short
  ///
  /// In en, this message translates to:
  /// **'check if this phone is ready'**
  String get statusHint;

  /// Line at the top of the start screens
  ///
  /// In en, this message translates to:
  /// **'Internet works.'**
  String get statusInternet;

  /// Line at the top of the start screens
  ///
  /// In en, this message translates to:
  /// **'No internet.'**
  String get statusNoInternet;

  /// Line at the top of the start screens
  ///
  /// In en, this message translates to:
  /// **'The internet may not work.'**
  String get statusInternetUnsure;

  /// Line at the top of the start screens
  ///
  /// In en, this message translates to:
  /// **'Internet not checked yet.'**
  String get statusInternetUnknown;

  /// Line at the top of the start screens
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No phones nearby.} =1{1 phone nearby.} other{{count} phones nearby.}}'**
  String statusPhones(int count);

  /// Line at the top of the start screens
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 report waits on this phone.} other{{count} reports wait on this phone.}}'**
  String statusWaiting(int count);

  /// Line at the top of the start screens
  ///
  /// In en, this message translates to:
  /// **'This phone cannot save an SOS right now.'**
  String get statusCannotSave;

  /// Line at the top of the start screens
  ///
  /// In en, this message translates to:
  /// **'Older reports may be missing.'**
  String get statusMissing;

  /// Line at the top of the start screens
  ///
  /// In en, this message translates to:
  /// **'This phone is almost full.'**
  String get statusSpaceLow;

  /// Above the emergency numbers
  ///
  /// In en, this message translates to:
  /// **'Phone working? Call first.'**
  String get callFirst;

  /// Below an emergency number
  ///
  /// In en, this message translates to:
  /// **'Ambulance'**
  String get serviceAmbulance;

  /// Below an emergency number. The fire service
  ///
  /// In en, this message translates to:
  /// **'Fire'**
  String get serviceFire;

  /// Below an emergency number
  ///
  /// In en, this message translates to:
  /// **'Police'**
  String get servicePolice;

  /// Read out for an emergency number
  ///
  /// In en, this message translates to:
  /// **'Call {service}, {number}'**
  String callNumber(String service, String number);

  /// After a tap on an emergency number
  ///
  /// In en, this message translates to:
  /// **'This phone cannot open the dialler. Call {number} from another phone.'**
  String callNotPossible(String number);

  /// Below the emergency numbers. Shows where they come from
  ///
  /// In en, this message translates to:
  /// **'Numbers for {region}'**
  String numbersFor(String region);

  /// Page about the emergency numbers
  ///
  /// In en, this message translates to:
  /// **'Emergency numbers'**
  String get numbersTitle;

  /// Page about the emergency numbers
  ///
  /// In en, this message translates to:
  /// **'These numbers are for {region}. In other places they can be different.'**
  String numbersIntro(String region);

  /// Page about the emergency numbers
  ///
  /// In en, this message translates to:
  /// **'The service itself publishes this number.'**
  String get numberConfirmed;

  /// Page about the emergency numbers
  ///
  /// In en, this message translates to:
  /// **'The service itself has not confirmed this number.'**
  String get numberNotConfirmed;

  /// Page about the emergency numbers
  ///
  /// In en, this message translates to:
  /// **'Source: {source}'**
  String numberSource(String source);

  /// Page about the emergency numbers
  ///
  /// In en, this message translates to:
  /// **'Checked on {date}'**
  String numberChecked(String date);

  /// Page about the emergency numbers
  ///
  /// In en, this message translates to:
  /// **'The app never calls by itself. A saved SOS is not an answer from an authority.'**
  String get numbersNoCall;

  /// First screen, above four signs that begin a report
  ///
  /// In en, this message translates to:
  /// **'Report what you see'**
  String get reportSeen;

  /// First screen, below the sign for a medical emergency
  ///
  /// In en, this message translates to:
  /// **'Injury'**
  String get reportInjury;

  /// First screen, below the sign for every other emergency
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get reportOther;

  /// Below "Save SOS now" in the red field
  ///
  /// In en, this message translates to:
  /// **'It is saved on this phone first.'**
  String get sosNote;

  /// Below "Save SOS now" in the red field, while the phone cannot save an SOS
  ///
  /// In en, this message translates to:
  /// **'Saving may fail. Call an official emergency number if you can.'**
  String get sosNoteCannotSave;

  /// First screen
  ///
  /// In en, this message translates to:
  /// **'RescueMesh does not replace the emergency services.'**
  String get homeNoReplacement;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'SOS'**
  String get sosTitle;

  /// In the red field: how to save an SOS
  ///
  /// In en, this message translates to:
  /// **'Press and hold'**
  String get sosHold;

  /// While somebody holds the red key or field
  ///
  /// In en, this message translates to:
  /// **'Keep holding to save SOS'**
  String get sosKeepHolding;

  /// In the red field after the first tap, for people who cannot hold
  ///
  /// In en, this message translates to:
  /// **'Tap again to save SOS'**
  String get sosTapAgain;

  /// In the red field after a tap on the key
  ///
  /// In en, this message translates to:
  /// **'Tap or hold to save SOS'**
  String get sosTapOrHold;

  /// Read out after "double tap to"
  ///
  /// In en, this message translates to:
  /// **'save an SOS with a second tap'**
  String get sosTapHint;

  /// Read out after "double tap to"
  ///
  /// In en, this message translates to:
  /// **'save an SOS'**
  String get sosTapOnceHint;

  /// Read out after "double tap to"
  ///
  /// In en, this message translates to:
  /// **'open the SOS field'**
  String get sosKeyHint;

  /// Read out after "double tap and hold to"
  ///
  /// In en, this message translates to:
  /// **'save an SOS at once'**
  String get sosHoldHint;

  /// Closes the red field without saving an SOS
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get sosNotNow;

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

  /// SOS, after the 10 seconds in which it can be cancelled
  ///
  /// In en, this message translates to:
  /// **'SOS is active'**
  String get sosActive;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Nobody has confirmed it yet. Keep this phone on.'**
  String get sosActiveNote;

  /// SOS that somebody has confirmed. The state is a text such as: 2 phones nearby are carrying it
  ///
  /// In en, this message translates to:
  /// **'{state}. Keep this phone on.'**
  String sosActiveProven(String state);

  /// SOS, after the person said that they are safe
  ///
  /// In en, this message translates to:
  /// **'Your SOS has ended'**
  String get sosEnded;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Your message that you are safe is saved on this phone. It will follow your SOS.'**
  String get sosEndedNote;

  /// SOS, when ending or cancelling it was not stored
  ///
  /// In en, this message translates to:
  /// **'Your SOS did not change'**
  String get sosChangeFailed;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'It is still saved on this phone. Try again.'**
  String get sosChangeFailedNote;

  /// Before an SOS ends
  ///
  /// In en, this message translates to:
  /// **'Are you safe now?'**
  String get safeQuestion;

  /// Before an SOS ends
  ///
  /// In en, this message translates to:
  /// **'This ends your SOS. You cannot undo it.'**
  String get safeQuestionNote;

  /// Before an SOS ends
  ///
  /// In en, this message translates to:
  /// **'Yes, I am safe'**
  String get safeYes;

  /// Before an SOS ends
  ///
  /// In en, this message translates to:
  /// **'No, keep my SOS'**
  String get safeKeep;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'SOS cancelled'**
  String get sosCancelled;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Nothing was stored. Call an emergency number, or try again.'**
  String get sosNothingStored;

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
  /// **'Cancel SOS'**
  String get sosCancel;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{It may leave this phone in 1 second.} other{It may leave this phone in {count} seconds.}}'**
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

  /// Switch on the SOS screen for people who hide
  ///
  /// In en, this message translates to:
  /// **'Silent mode'**
  String get silentTitle;

  /// Below the switch while it is off
  ///
  /// In en, this message translates to:
  /// **'No sound, dark screen.'**
  String get silentOffNote;

  /// Below the switch while it is on
  ///
  /// In en, this message translates to:
  /// **'Calls and other apps can still make a sound.'**
  String get silentOnNote;

  /// First question after an SOS
  ///
  /// In en, this message translates to:
  /// **'What happened?'**
  String get questionWhat;

  /// Second question after an SOS
  ///
  /// In en, this message translates to:
  /// **'Can you move?'**
  String get questionMove;

  /// Third question after an SOS
  ///
  /// In en, this message translates to:
  /// **'How many people need help?'**
  String get questionPeople;

  /// Fourth question after an SOS
  ///
  /// In en, this message translates to:
  /// **'Is the danger still there?'**
  String get questionDanger;

  /// Question with the answers yes, no, and I do not know.
  ///
  /// In en, this message translates to:
  /// **'Is somebody hurt or trapped?'**
  String get questionInjured;

  /// Question about people who cannot walk, hear, or see well, or who need medicine.
  ///
  /// In en, this message translates to:
  /// **'Does somebody need extra help?'**
  String get questionNeeds;

  /// Answer to a question in a new report. The report then says nothing about it.
  ///
  /// In en, this message translates to:
  /// **'I do not know'**
  String get answerUnknown;

  /// At the bottom of a question in a new report.
  ///
  /// In en, this message translates to:
  /// **'This is optional. Your answer is added to the report.'**
  String get answerOptional;

  /// At the bottom of a question that always has an answer.
  ///
  /// In en, this message translates to:
  /// **'Tap an answer to go back to your report.'**
  String get answerRequired;

  /// Answers to "Can you move?"
  ///
  /// In en, this message translates to:
  /// **'{answer, select, canMove{Yes} canMoveHurt{Yes, but I am hurt} cannotMoveHurt{No, I am hurt} trapped{No, I am trapped} other{Not known}}'**
  String mobility(String answer);

  /// A number of people that can be higher
  ///
  /// In en, this message translates to:
  /// **'{count} or more'**
  String peopleOrMore(int count);

  /// Below a question after an SOS
  ///
  /// In en, this message translates to:
  /// **'Question {number} of {total}. Each answer is added to your SOS.'**
  String questionNumber(int number, int total);

  /// Leaves a question without an answer
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get questionSkip;

  /// What the SOS says about a question that was skipped
  ///
  /// In en, this message translates to:
  /// **'Not answered'**
  String get questionSkipped;

  /// Asks the four questions again
  ///
  /// In en, this message translates to:
  /// **'Change my answers'**
  String get questionsAgain;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Your answer was not saved'**
  String get answerNotSaved;

  /// SOS
  ///
  /// In en, this message translates to:
  /// **'Your SOS is still saved. Try again.'**
  String get answerNotSavedNote;

  /// SOS, above a field for the place
  ///
  /// In en, this message translates to:
  /// **'Where are you?'**
  String get sosWhere;

  /// SOS, below the field for the place
  ///
  /// In en, this message translates to:
  /// **'Words help when the position is not exact.'**
  String get sosPlaceHelp;

  /// Saves the place in the SOS
  ///
  /// In en, this message translates to:
  /// **'Add to my SOS'**
  String get sosPlaceAdd;

  /// Replaces "Add to my SOS" after it was saved
  ///
  /// In en, this message translates to:
  /// **'Added to your SOS'**
  String get sosPlaceAdded;

  /// SOS page. The position below is saved in the SOS. It does not say that anybody has received it.
  ///
  /// In en, this message translates to:
  /// **'Your SOS says where you are'**
  String get sosPositionTold;

  /// SOS page. The person chose that before.
  ///
  /// In en, this message translates to:
  /// **'Your SOS gives no position'**
  String get sosPositionNone;

  /// SOS page. Explains "Your SOS gives no position".
  ///
  /// In en, this message translates to:
  /// **'You can still add one after the questions.'**
  String get sosPositionNoneNote;

  /// SOS, above the answers of the person
  ///
  /// In en, this message translates to:
  /// **'What your SOS says'**
  String get sosSays;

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
  /// **'New report'**
  String get reportTitle;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Finish later'**
  String get reportLeave;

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
  /// **'Continue'**
  String get reportNext;

  /// Button that goes back to the report after a text or photos were added.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get reportDone;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Encrypting evidence'**
  String get reportEncrypting;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Save report'**
  String get reportSave;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'What is happening?'**
  String get typeHeading;

  /// At the bottom of the first question. Says what comes after it.
  ///
  /// In en, this message translates to:
  /// **'Next: where it is.'**
  String get typeNext;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'{type, select, medical{Injury or illness} fire{Fire} flood{Flood} buildingCollapse{Collapse or landslide} violence{Violence or threat} missingOrTrapped{Missing or trapped person} road{Road crash} powerOrGas{Power or gas} other{Other emergency}}'**
  String incidentType(String type);

  /// The last answer to "What is happening?".
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get typeOther;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Where is it?'**
  String get placeHeading;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'This version cannot read the position of your phone. Describe the place so that people can find it.'**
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

  /// Button that goes on without a place.
  ///
  /// In en, this message translates to:
  /// **'I do not know where'**
  String get placeDoNotKnow;

  /// Page on which somebody says where an emergency is. Below the field for their own words.
  ///
  /// In en, this message translates to:
  /// **'Words also help, for example the floor or a shop nearby.'**
  String get placeWordsNote;

  /// Part of an SOS, a report, or the map in which somebody says where they are. One of four buttons. The phone measures its position as well as it can.
  ///
  /// In en, this message translates to:
  /// **'Where I am, exactly'**
  String get positionExact;

  /// Part of an SOS, a report, or the map in which somebody says where they are. One of four buttons. The phone gives only the area, not the exact position.
  ///
  /// In en, this message translates to:
  /// **'Where I am, about 500 m'**
  String get positionRoughly;

  /// Part of an SOS, a report, or the map in which somebody says where they are. One of four buttons. It opens a map. Also the title of a position that somebody chose there.
  ///
  /// In en, this message translates to:
  /// **'A point on the map'**
  String get positionPin;

  /// Part of an SOS, a report, or the map in which somebody says where they are. One of four buttons. The person does not want to give a position.
  ///
  /// In en, this message translates to:
  /// **'No position'**
  String get positionNone;

  /// Part of an SOS, a report, or the map in which somebody says where they are. Below the four buttons, before one of them was pressed.
  ///
  /// In en, this message translates to:
  /// **'The phone measures only after you choose.'**
  String get positionHint;

  /// Part of an SOS, a report, or the map in which somebody says where they are. Title of a position that the phone measured.
  ///
  /// In en, this message translates to:
  /// **'Your position'**
  String get positionYours;

  /// How exact a position is: the person is not further away from it than this.
  ///
  /// In en, this message translates to:
  /// **'Within about {distance}'**
  String positionWithin(String distance);

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. The phone is measuring.
  ///
  /// In en, this message translates to:
  /// **'Finding your position…'**
  String get positionSearching;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. Explains "Finding your position…".
  ///
  /// In en, this message translates to:
  /// **'It is faster outside or at a window.'**
  String get positionSearchingNote;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. There is a position already, and the phone goes on measuring for a moment.
  ///
  /// In en, this message translates to:
  /// **'The phone still makes it more exact.'**
  String get positionBetter;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A button. The phone measures its position once more.
  ///
  /// In en, this message translates to:
  /// **'Measure again'**
  String get positionAgain;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. It measured for a minute.
  ///
  /// In en, this message translates to:
  /// **'The phone did not find your position'**
  String get positionNotFound;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. Explains "The phone did not find your position".
  ///
  /// In en, this message translates to:
  /// **'Try again outside, or describe the place.'**
  String get positionNotFoundNote;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. Android has to ask the person for the permission.
  ///
  /// In en, this message translates to:
  /// **'The app may not find your position yet'**
  String get positionNotAllowed;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. Explains "The app may not find your position yet".
  ///
  /// In en, this message translates to:
  /// **'Android asks you first.'**
  String get positionNotAllowedNote;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A button. Android then asks whether the app may find the position.
  ///
  /// In en, this message translates to:
  /// **'Allow it'**
  String get positionAllow;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. The person said no before, and Android does not ask again.
  ///
  /// In en, this message translates to:
  /// **'Android does not let the app find your position'**
  String get positionBlocked;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. Explains "Android does not let the app find your position".
  ///
  /// In en, this message translates to:
  /// **'You can change that in the settings of the phone.'**
  String get positionBlockedNote;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. The name of the switch in the settings of Android is "Location".
  ///
  /// In en, this message translates to:
  /// **'Location is off on this phone'**
  String get positionOff;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. Explains "Location is off on this phone".
  ///
  /// In en, this message translates to:
  /// **'Turn it on, so that the phone can find itself.'**
  String get positionOffNote;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A button. It opens the page of the phone settings with the switch "Location".
  ///
  /// In en, this message translates to:
  /// **'Open location settings'**
  String get positionOpenSettings;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. It has nothing that can measure it.
  ///
  /// In en, this message translates to:
  /// **'This phone cannot measure its position'**
  String get positionMissing;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. Explains "This phone cannot measure its position".
  ///
  /// In en, this message translates to:
  /// **'Choose a point on the map, or describe the place.'**
  String get positionMissingNote;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. "Precise" is the word that Android uses in its question.
  ///
  /// In en, this message translates to:
  /// **'Android gives this app only a rough position. Allow “Precise” for a better one.'**
  String get positionOnlyRough;

  /// Part of an SOS, a report, or the map in which somebody says where they are. A short message about the position of the phone. The person chose to give no position.
  ///
  /// In en, this message translates to:
  /// **'Describe the place, so that people can find it.'**
  String get positionNoneNote;

  /// Where a position comes from.
  ///
  /// In en, this message translates to:
  /// **'Measured with satellites'**
  String get positionFromGps;

  /// Where a position comes from: from phone masts and Wi-Fi.
  ///
  /// In en, this message translates to:
  /// **'Estimated from networks nearby'**
  String get positionFromNetwork;

  /// Where a position comes from.
  ///
  /// In en, this message translates to:
  /// **'Chosen on the map'**
  String get positionFromPin;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'In your own words'**
  String get detailsDescription;

  /// Question above the field for the description in a new report.
  ///
  /// In en, this message translates to:
  /// **'What do you see?'**
  String get questionSee;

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

  /// Answers to "How urgent is it?".
  ///
  /// In en, this message translates to:
  /// **'{urgency, select, lifeThreatening{Life-threatening} high{High urgency} soon{Needs help soon} other{Information only}}'**
  String urgency(String urgency);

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
  /// **'For example with walking, hearing, seeing, or medicine.'**
  String get accessibilityExamples;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'For example fire, deep water, loose walls, or violence.'**
  String get hazardExamples;

  /// Steps of a new report
  ///
  /// In en, this message translates to:
  /// **'Use the time now'**
  String get detailsNow;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Ready to save'**
  String get reviewHeading;

  /// Below "Ready to save".
  ///
  /// In en, this message translates to:
  /// **'Save it now, or add more. You can also add it later.'**
  String get reviewIntro;

  /// Below "Ready to save", when the person comes back to a report.
  ///
  /// In en, this message translates to:
  /// **'You began this report earlier. Check it, then save it.'**
  String get reviewUnfinished;

  /// Title above what the person has answered.
  ///
  /// In en, this message translates to:
  /// **'Your report says'**
  String get reviewSaid;

  /// Title above the questions that are still open. None of them must be answered.
  ///
  /// In en, this message translates to:
  /// **'You can add'**
  String get reviewOpen;

  /// Title above the time, who may read the report, and what it says about the person.
  ///
  /// In en, this message translates to:
  /// **'It also has'**
  String get reviewAlso;

  /// What the report says.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person needs help} other{{count} people need help}}'**
  String peopleNeedHelp(int count);

  /// What the report says when there can be more people.
  ///
  /// In en, this message translates to:
  /// **'{count} or more people need help'**
  String peopleNeedHelpOrMore(int count);

  /// What the report says.
  ///
  /// In en, this message translates to:
  /// **'Somebody is hurt or trapped'**
  String get injuredYes;

  /// What the report says.
  ///
  /// In en, this message translates to:
  /// **'Nobody is hurt or trapped'**
  String get injuredNo;

  /// What the report says.
  ///
  /// In en, this message translates to:
  /// **'Somebody needs extra help'**
  String get needsYes;

  /// What the report says.
  ///
  /// In en, this message translates to:
  /// **'Nobody needs extra help'**
  String get needsNo;

  /// What the report says.
  ///
  /// In en, this message translates to:
  /// **'The danger is still there'**
  String get dangerYes;

  /// What the report says.
  ///
  /// In en, this message translates to:
  /// **'The danger is over'**
  String get dangerNo;

  /// What was added to the report.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 photo, recording, or file} other{{count} photos, recordings, or files}}'**
  String reviewFiles(int count);

  /// Opens the page where they are added.
  ///
  /// In en, this message translates to:
  /// **'Do you have photos or recordings?'**
  String get questionFiles;

  /// Question about who may read the report.
  ///
  /// In en, this message translates to:
  /// **'Who may read it?'**
  String get questionVisibility;

  /// Answers to "Who may read it?".
  ///
  /// In en, this message translates to:
  /// **'{visibility, select, relayDevices{Also people whose phones carry it} publicIfApproved{Everybody, after a coordinator agrees} other{Only the people who help}}'**
  String visibility(String visibility);

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Time of the report'**
  String get reviewTime;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'Your name is not in it'**
  String get reviewIdentity;

  /// Last step of a new report
  ///
  /// In en, this message translates to:
  /// **'It has a code of this phone, and what you write.'**
  String get reviewIdentityNote;

  /// Photos, videos, recordings and documents for a report
  ///
  /// In en, this message translates to:
  /// **'Photos and recordings'**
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
  /// **'Only this phone has it. This version cannot pass reports on yet. Call an official emergency number if you can.'**
  String get stateQueuedNote;

  /// When this version can pass reports on. Never promise that somebody will carry a report, or that help comes
  ///
  /// In en, this message translates to:
  /// **'Only this phone has it. A phone nearby with RescueMesh can carry it. Call an official emergency number if you can.'**
  String get travelQueuedNote;

  /// When this version can pass reports on. Never promise that somebody will carry a report, or that help comes
  ///
  /// In en, this message translates to:
  /// **'Only this phone has it. It can go over the internet, or a phone nearby with RescueMesh can carry it. Call an official emergency number if you can.'**
  String get onlineQueuedNote;

  /// After the note that only this phone has the report. An SOS never waits for this. Never promise that somebody will carry a report
  ///
  /// In en, this message translates to:
  /// **'This phone may pass on {count} reports in 24 hours. This one waits until {time}. If somebody is in danger now, use SOS.'**
  String reportWaitsTurn(int count, String time);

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

  /// Step on the way of an SOS or report, from hand to hand
  ///
  /// In en, this message translates to:
  /// **'This phone'**
  String get relayPhone;

  /// Below "This phone"
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get relaySaved;

  /// Step on the way of an SOS or report, from hand to hand
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Phones nearby} =1{1 phone nearby} other{{count} phones nearby}}'**
  String relayPhones(int count);

  /// Below the number of phones nearby. They signed that they have it
  ///
  /// In en, this message translates to:
  /// **'Carrying it for you'**
  String get relayCarrying;

  /// Step on the way of an SOS or report, from hand to hand
  ///
  /// In en, this message translates to:
  /// **'A phone with internet'**
  String get relayInternet;

  /// Below "A phone with internet"
  ///
  /// In en, this message translates to:
  /// **'Uploaded for you'**
  String get relayUploaded;

  /// Step on the way of an SOS or report, from hand to hand
  ///
  /// In en, this message translates to:
  /// **'Coordination centre'**
  String get relayCentre;

  /// Below "Coordination centre", which signed that it has the report
  ///
  /// In en, this message translates to:
  /// **'Has received it. Signature checked.'**
  String get relayReceived;

  /// Step on the way of an SOS or report, from hand to hand
  ///
  /// In en, this message translates to:
  /// **'A coordinator'**
  String get relayCoordinator;

  /// Below "A coordinator". It does not mean that help is on the way
  ///
  /// In en, this message translates to:
  /// **'Has seen it'**
  String get relaySeen;

  /// Below "A coordinator". It does not mean that help is on the way
  ///
  /// In en, this message translates to:
  /// **'Checked and confirmed it'**
  String get relayVerified;

  /// Below "A coordinator", followed by the reason
  ///
  /// In en, this message translates to:
  /// **'Refused it'**
  String get relayRefused;

  /// Below a step that nobody has proven
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get relayNotYet;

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
  /// **'The server of the coordination centre did not answer. It may still have it.'**
  String get failureServerSilent;

  /// What is proven about the way of a report. Never say sent, delivered or received unless the English text does
  ///
  /// In en, this message translates to:
  /// **'The server of the coordination centre did not take it.'**
  String get failureServerRefused;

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
  /// **'This version cannot pass reports on yet. Call an official emergency number if you can.'**
  String get reportsOnlyHereNote;

  /// When this version can pass reports on. Never promise that somebody will carry a report, or that help comes
  ///
  /// In en, this message translates to:
  /// **'Phones nearby with RescueMesh can carry reports. Call an official emergency number if you can.'**
  String get travelOnlyHereNote;

  /// When this version can pass reports on. Never promise that somebody will carry a report, or that help comes
  ///
  /// In en, this message translates to:
  /// **'Reports can go over the internet, or phones nearby with RescueMesh can carry them. Call an official emergency number if you can.'**
  String get onlineOnlyHereNote;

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

  /// Shown instead of an empty list.
  ///
  /// In en, this message translates to:
  /// **'There is no alert on this phone.'**
  String get alertsNone;

  /// Below "There is no alert on this phone."
  ///
  /// In en, this message translates to:
  /// **'This version cannot receive alerts yet.'**
  String get alertsNoneNote;

  /// Below the alerts. The time is like "5 min ago (14:12)"
  ///
  /// In en, this message translates to:
  /// **'This phone asked for alerts: {time}'**
  String alertsChecked(String time);

  /// Below the alerts, when the phone could not ask for all of them
  ///
  /// In en, this message translates to:
  /// **'This phone does not know all alerts yet. It needs internet for that.'**
  String get alertsNotChecked;

  /// Below the alerts. Nobody may rely on the phone to ring
  ///
  /// In en, this message translates to:
  /// **'Alerts come only while this app is open and there is internet.'**
  String get alertsOnlyOpen;

  /// Title above the alerts on the first page
  ///
  /// In en, this message translates to:
  /// **'Alerts now'**
  String get alertsActive;

  /// Opens the page with all alerts
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more alert} other{{count} more alerts}}'**
  String alertsMore(int count);

  /// Title above alerts that ended or were replaced.
  ///
  /// In en, this message translates to:
  /// **'Not active any more'**
  String get alertsPast;

  /// Title of the page of one alert.
  ///
  /// In en, this message translates to:
  /// **'Alert'**
  String get alertTitle;

  /// Above an invented alert.
  ///
  /// In en, this message translates to:
  /// **'Example, not a real alert'**
  String get alertExample;

  /// On every alert that was written for an exercise
  ///
  /// In en, this message translates to:
  /// **'Practice, not a real alert'**
  String get alertPractice;

  /// Who an alert is from. It is followed by a sentence about the signature.
  ///
  /// In en, this message translates to:
  /// **'{source, select, authority{Official.} organisation{From an organisation.} other{Passed on by a person.}}'**
  String alertSource(String source);

  /// The phone has checked that nobody changed the alert.
  ///
  /// In en, this message translates to:
  /// **'Signature checked.'**
  String get alertSigned;

  /// Nobody knows if the alert is real.
  ///
  /// In en, this message translates to:
  /// **'Signature not checked.'**
  String get alertUnsigned;

  /// Before "Signature not checked." An alert that names an authority, but this phone could not prove it. It must not sound official.
  ///
  /// In en, this message translates to:
  /// **'Says it is official.'**
  String get alertClaimed;

  /// Where an alert is valid and when it ends, such as "Bole, until 18:00".
  ///
  /// In en, this message translates to:
  /// **'{area}, until {time}'**
  String alertWhere(String area, String time);

  /// Title above two to five short instructions.
  ///
  /// In en, this message translates to:
  /// **'Do this now'**
  String get alertDoNow;

  /// Label. The name of the sender follows.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get alertFrom;

  /// Label. A few words follow about how sure it is, such as "Now, seen by teams".
  ///
  /// In en, this message translates to:
  /// **'Happening'**
  String get alertHappening;

  /// Next to "Happening": how soon it happens
  ///
  /// In en, this message translates to:
  /// **'{urgency, select, immediate{Now} expected{Within the hour} future{Later} past{It is over} other{Not known}}'**
  String alertUrgency(String urgency);

  /// Label in front of how sure an alert is
  ///
  /// In en, this message translates to:
  /// **'How sure'**
  String get alertSure;

  /// Next to "How sure"
  ///
  /// In en, this message translates to:
  /// **'{certainty, select, observed{It was seen} likely{Likely} possible{Possible} unlikely{Not likely} other{Not known}}'**
  String alertCertainty(String certainty);

  /// Label. The time follows.
  ///
  /// In en, this message translates to:
  /// **'Issued'**
  String get alertIssued;

  /// Button that closes the alert.
  ///
  /// In en, this message translates to:
  /// **'I have read this'**
  String get alertRead;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Show safe places on the map'**
  String get alertMap;

  /// The alert is not active any more.
  ///
  /// In en, this message translates to:
  /// **'Replaced by a newer alert: {time}'**
  String alertReplaced(String time);

  /// The alert is not active any more.
  ///
  /// In en, this message translates to:
  /// **'Ended: {time}'**
  String alertEnded(String time);

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get reportPageTitle;

  /// Title of the page of one report. People read the code out on the phone.
  ///
  /// In en, this message translates to:
  /// **'Code {code}'**
  String reportCode(String code);

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'This report is not on this phone any more.'**
  String get reportGone;

  /// Title above the way of an SOS or report
  ///
  /// In en, this message translates to:
  /// **'Where your report is'**
  String get reportWhere;

  /// Title above the way of an SOS.
  ///
  /// In en, this message translates to:
  /// **'Where your SOS is'**
  String get reportWhereSos;

  /// Below a short code. People say it to each other to find the report
  ///
  /// In en, this message translates to:
  /// **'say this code'**
  String get factCode;

  /// Below the battery level, such as 41 %
  ///
  /// In en, this message translates to:
  /// **'battery'**
  String get factBattery;

  /// Below a word such as "Enough"
  ///
  /// In en, this message translates to:
  /// **'free space'**
  String get factSpace;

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

  /// Under the photos and recordings of a report. The state of each one is shown above
  ///
  /// In en, this message translates to:
  /// **'Photos and recordings leave after the text and need more time. A phone counts once it has the whole file. They wait while a phone has less than 20 % battery.'**
  String get reportFilesNote;

  /// Label above the things that the report does not say, such as urgency.
  ///
  /// In en, this message translates to:
  /// **'Not said yet'**
  String get reportUnsaid;

  /// Report page
  ///
  /// In en, this message translates to:
  /// **'Kind of emergency'**
  String get reportKind;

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
  /// **'Correct it'**
  String get reportCorrect;

  /// Button and page title. The person adds something that the report did not say before.
  ///
  /// In en, this message translates to:
  /// **'Add information'**
  String get reportAdd;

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

  /// History of a report
  ///
  /// In en, this message translates to:
  /// **'You added something'**
  String get timelineAdded;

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

  /// History of a report
  ///
  /// In en, this message translates to:
  /// **'Added: {fields}.'**
  String timelineAddedFields(String fields);

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'place'**
  String get fieldPlace;

  /// Part of a list of changes
  ///
  /// In en, this message translates to:
  /// **'kind of emergency'**
  String get fieldType;

  /// In a list, such as "Added: urgency, place".
  ///
  /// In en, this message translates to:
  /// **'urgency'**
  String get fieldUrgency;

  /// Part of a list of changes
  ///
  /// In en, this message translates to:
  /// **'if you can move'**
  String get fieldMobility;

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
  /// **'This change has not been passed on yet.'**
  String get correctionQueued;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'This change was not needed any more.'**
  String get correctionNotNeeded;

  /// My reports, and the page of one report
  ///
  /// In en, this message translates to:
  /// **'This change: {state}'**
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
  /// **'Change only what is wrong. What you saved before stays in the history.'**
  String get correctionIntro;

  /// Top of the page where a person adds information.
  ///
  /// In en, this message translates to:
  /// **'Answer what you know now. You can leave out the rest.'**
  String get additionIntro;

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

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Add to my report'**
  String get additionSave;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Add to my SOS'**
  String get additionSaveSos;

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

  /// Check of the phone. A question with yes or no.
  ///
  /// In en, this message translates to:
  /// **'Can an SOS say where you are?'**
  String get readinessPosition;

  /// Check of the phone. Explains a yes to "Can an SOS say where you are?".
  ///
  /// In en, this message translates to:
  /// **'The app may find your position for it.'**
  String get positionYes;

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

  /// Button that opens the settings of the app, where permissions are changed
  ///
  /// In en, this message translates to:
  /// **'Open app permissions'**
  String get openPermissions;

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

  /// When this version can pass reports on. Never promise that somebody will carry a report, or that help comes
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 report waits on this phone. Nobody has confirmed it yet.} other{{count} reports wait on this phone. Nobody has confirmed them yet.}}'**
  String travelWaitingNo(int count);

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
  /// **'New photos and videos may be refused. This phone takes no photos and recordings of other people now.'**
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
  /// **'{percent} %. Photos and recordings stay on this phone until it has 20 % or is charging. Battery saver makes it last longer.'**
  String batteryNo(int percent);

  /// Check of the phone, below 10 %. Each question has the answer yes or no. Life-threatening is the first choice for how urgent a report is
  ///
  /// In en, this message translates to:
  /// **'{percent} %. To save battery, this phone gives phones nearby only SOS and life-threatening reports now.'**
  String batteryCritical(int percent);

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
  /// **'Passing reports from phone to phone is not in this version yet. Reports stay on this phone.'**
  String get nearbyNote;

  /// When this version can pass reports on. Never promise that somebody will carry a report, or that help comes
  ///
  /// In en, this message translates to:
  /// **'Phones close to each other can carry locked reports for each other.'**
  String get travelNearbyNote;

  /// When this version can pass reports on. Never promise that somebody will carry a report, or that help comes
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{This phone carries 1 locked report for somebody else.} other{This phone carries {count} locked reports for other people.}}'**
  String travelCarried(int count);

  /// How the server of the coordination centre is doing
  ///
  /// In en, this message translates to:
  /// **'Coordination centre over the internet'**
  String get serverTitle;

  /// No report waited yet, or there was no internet
  ///
  /// In en, this message translates to:
  /// **'This phone hands reports over by itself when it has internet.'**
  String get serverNotAsked;

  /// The time is a text such as: 12 min ago (14:18)
  ///
  /// In en, this message translates to:
  /// **'Last answer: {time}.'**
  String serverAnswered(String time);

  /// What happened, and what still works
  ///
  /// In en, this message translates to:
  /// **'It does not answer. Phones nearby can still carry reports.'**
  String get serverSilent;

  /// What happened, and what the person can do. Some networks show a page of their own until people sign in
  ///
  /// In en, this message translates to:
  /// **'Something else answered. If the Wi-Fi network wants you to sign in, do that first.'**
  String get serverNotBelieved;

  /// What happened, and what still works
  ///
  /// In en, this message translates to:
  /// **'It did not take the reports of this phone. Phones nearby can still carry them.'**
  String get serverRefused;

  /// The time is a text such as: 14:18
  ///
  /// In en, this message translates to:
  /// **'This phone tries again by itself. Next try: {time}.'**
  String serverNextTry(String time);

  /// Page about phones nearby. It explains the question of Android before Android asks
  ///
  /// In en, this message translates to:
  /// **'Allow finding phones nearby?'**
  String get nearbyAsk;

  /// Page about phones nearby. It explains the question of Android before Android asks
  ///
  /// In en, this message translates to:
  /// **'Without internet, phones close to each other can pass reports on, by Bluetooth and Wi-Fi. Android asks you to allow this.'**
  String get nearbyAskNote;

  /// Button. After it, Android asks its own question
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get nearbyContinue;

  /// Page about phones nearby. The person said no twice
  ///
  /// In en, this message translates to:
  /// **'Android does not ask again'**
  String get nearbyBlocked;

  /// Page about phones nearby. It explains the question of Android before Android asks
  ///
  /// In en, this message translates to:
  /// **'To allow finding phones nearby, open the permissions of this app.'**
  String get nearbyBlockedNote;

  /// Page about phones nearby. It explains the question of Android before Android asks
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off'**
  String get nearbyBluetooth;

  /// Page about phones nearby. It explains the question of Android before Android asks
  ///
  /// In en, this message translates to:
  /// **'Phones nearby find each other by Bluetooth.'**
  String get nearbyBluetoothNote;

  /// Button. After it, Android asks its own question
  ///
  /// In en, this message translates to:
  /// **'Turn on Bluetooth'**
  String get nearbyBluetoothOn;

  /// Page about phones nearby. It explains the question of Android before Android asks
  ///
  /// In en, this message translates to:
  /// **'This phone cannot find phones nearby'**
  String get nearbyMissing;

  /// Page about phones nearby. It explains the question of Android before Android asks
  ///
  /// In en, this message translates to:
  /// **'It needs Bluetooth and an up-to-date version of Google Play services.'**
  String get nearbyMissingNote;

  /// Read aloud while the search for phones nearby starts
  ///
  /// In en, this message translates to:
  /// **'Starting the search'**
  String get nearbyStarting;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'Looking for phones nearby'**
  String get nearbyLooking;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'It finds phones that have RescueMesh open and allow this too. If a phone next to you does not appear within a minute, turn Bluetooth off and on, on both phones.'**
  String get nearbyLookingNote;

  /// Page about phones nearby. This phone is connected to them
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 phone nearby} other{{count} phones nearby}}'**
  String nearbyConnected(int count);

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'Connected without internet. The connection is encrypted. To be sure who is there, compare the numbers.'**
  String get nearbyConnectedNote;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more phone was found and is not connected yet.} other{{count} more phones were found and are not connected yet.}}'**
  String nearbyWaiting(int count);

  /// Page about phones nearby. The code of the phone follows, such as K7M-4QX
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get nearbyPhone;

  /// Page about phones nearby. Two people compare it
  ///
  /// In en, this message translates to:
  /// **'Number {number}'**
  String nearbyNumber(String number);

  /// Page about phones nearby. State of another phone
  ///
  /// In en, this message translates to:
  /// **'You compared the numbers'**
  String get nearbyCompared;

  /// Page about phones nearby. State of another phone
  ///
  /// In en, this message translates to:
  /// **'Numbers not compared yet'**
  String get nearbyNotCompared;

  /// A phone nearby
  ///
  /// In en, this message translates to:
  /// **'Its battery is low'**
  String get nearbyBatteryLow;

  /// A phone nearby
  ///
  /// In en, this message translates to:
  /// **'Its battery is almost empty'**
  String get nearbyBatteryCritical;

  /// A phone nearby has little free space
  ///
  /// In en, this message translates to:
  /// **'Its storage is almost full'**
  String get nearbySpaceLow;

  /// Page about phones nearby. State of another phone that must not connect
  ///
  /// In en, this message translates to:
  /// **'Turned away'**
  String get nearbyTurnedAway;

  /// Page about phones nearby. For example: Last connected: 12 min ago (14:18)
  ///
  /// In en, this message translates to:
  /// **'Last connected: {time}'**
  String nearbySeenAt(String time);

  /// Page about phones nearby. Title above a list
  ///
  /// In en, this message translates to:
  /// **'Phones you compared'**
  String get nearbyKnown;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'A phone was turned away'**
  String get nearbyRefused;

  /// Page about phones nearby. Why a phone was turned away
  ///
  /// In en, this message translates to:
  /// **'It has another version of RescueMesh. Update the app on both phones.'**
  String get nearbyRefusedVersion;

  /// Page about phones nearby. Why a phone was turned away
  ///
  /// In en, this message translates to:
  /// **'It could not prove which phone it is, or somebody disturbed the connection.'**
  String get nearbyRefusedProof;

  /// Page about phones nearby. Why a phone was turned away
  ///
  /// In en, this message translates to:
  /// **'You turned it away before.'**
  String get nearbyRefusedBlocked;

  /// Page about phones nearby. Why a phone was turned away
  ///
  /// In en, this message translates to:
  /// **'It did not answer in time. The app tries again by itself.'**
  String get nearbyRefusedSilent;

  /// Page about phones nearby. Why a phone was turned away
  ///
  /// In en, this message translates to:
  /// **'This phone could not protect the connection. The app tries again by itself.'**
  String get nearbyRefusedFailed;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'What the phones say is encrypted'**
  String get nearbyEncrypted;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'Other phones nearby cannot read along. Only comparing the numbers shows that no phone is in between. Independent experts have not checked this protection yet.'**
  String get nearbyEncryptedNote;

  /// Page where two people compare the numbers on their phones. Title, with the code of the other phone
  ///
  /// In en, this message translates to:
  /// **'Phone {code}'**
  String compareTitle(String code);

  /// Page where two people compare the numbers on their phones. Step 1
  ///
  /// In en, this message translates to:
  /// **'Go to the person with the other phone.'**
  String get compareGo;

  /// Page where two people compare the numbers on their phones. Step 2
  ///
  /// In en, this message translates to:
  /// **'Open the page “Nearby phones” there.'**
  String get compareOpen;

  /// Page where two people compare the numbers on their phones. Step 3, the number follows
  ///
  /// In en, this message translates to:
  /// **'Look for this number there:'**
  String get compareLook;

  /// Page where two people compare the numbers on their phones. Button
  ///
  /// In en, this message translates to:
  /// **'The same number is there'**
  String get compareSame;

  /// Page where two people compare the numbers on their phones. Button
  ///
  /// In en, this message translates to:
  /// **'The number is not there'**
  String get compareDifferent;

  /// Page where two people compare the numbers on their phones
  ///
  /// In en, this message translates to:
  /// **'If it is there, nobody is between your phones, and this phone recognises the other one again. If it is not there, this phone turns the other one away.'**
  String get compareWhy;

  /// Page where two people compare the numbers on their phones. After the numbers were the same
  ///
  /// In en, this message translates to:
  /// **'You know this phone'**
  String get compareKnown;

  /// Page where two people compare the numbers on their phones. For example: 12 min ago (14:18)
  ///
  /// In en, this message translates to:
  /// **'The numbers were the same: {time}. This does not tell who uses the phone now.'**
  String compareKnownNote(String time);

  /// Page where two people compare the numbers on their phones. After the numbers were different
  ///
  /// In en, this message translates to:
  /// **'This phone is turned away'**
  String get compareAway;

  /// Page where two people compare the numbers on their phones
  ///
  /// In en, this message translates to:
  /// **'The number was not on the other phone. Somebody may have been between your phones. They do not connect any more.'**
  String get compareAwayNote;

  /// Page where two people compare the numbers on their phones
  ///
  /// In en, this message translates to:
  /// **'An organisation blocked this phone'**
  String get compareRevoked;

  /// Page where two people compare the numbers on their phones
  ///
  /// In en, this message translates to:
  /// **'Its SOS and reports still count. Do not trust it with anything else.'**
  String get compareRevokedNote;

  /// Page where two people compare the numbers on their phones
  ///
  /// In en, this message translates to:
  /// **'This phone is not connected'**
  String get compareGone;

  /// Page where two people compare the numbers on their phones
  ///
  /// In en, this message translates to:
  /// **'When it is connected again, there is a new number to compare.'**
  String get compareGoneNote;

  /// Page where two people compare the numbers on their phones. Button
  ///
  /// In en, this message translates to:
  /// **'Forget this phone'**
  String get compareForget;

  /// Page where two people compare the numbers on their phones. Button
  ///
  /// In en, this message translates to:
  /// **'Allow it again'**
  String get compareAllow;

  /// Page where two people compare the numbers on their phones
  ///
  /// In en, this message translates to:
  /// **'Your answer was not kept. Try again.'**
  String get compareNotKept;

  /// Above its battery and free space. It is not proven
  ///
  /// In en, this message translates to:
  /// **'What the other phone says'**
  String get compareSays;

  /// Battery or free space of another phone
  ///
  /// In en, this message translates to:
  /// **'Enough'**
  String get levelEnough;

  /// Battery or free space of another phone
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get levelLow;

  /// Battery or free space of another phone
  ///
  /// In en, this message translates to:
  /// **'Almost none'**
  String get levelCritical;

  /// Battery or free space of another phone
  ///
  /// In en, this message translates to:
  /// **'Not known'**
  String get levelUnknown;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'The search did not start'**
  String get nearbyFailed;

  /// Page about phones nearby. The number is from Google
  ///
  /// In en, this message translates to:
  /// **'The app tries again by itself. If that does not help, turn Bluetooth off and on. Problem number {problem}.'**
  String nearbyFailedNote(int problem);

  /// Page about phones nearby, on Android 12 and older
  ///
  /// In en, this message translates to:
  /// **'Location must also be on for this phone to find others.'**
  String get nearbyFailedLocation;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'The search is off'**
  String get nearbyOff;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'This phone does not look for phones nearby, and they cannot find it.'**
  String get nearbyOffNote;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Turn the search on'**
  String get nearbyTurnOn;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Turn the search off'**
  String get nearbyTurnOff;

  /// Page about phones nearby. It explains the question of Android before Android asks
  ///
  /// In en, this message translates to:
  /// **'SOS and reports work without it'**
  String get nearbyWithout;

  /// Page about phones nearby. It explains the question of Android before Android asks
  ///
  /// In en, this message translates to:
  /// **'They are saved on this phone either way.'**
  String get nearbyWithoutNote;

  /// Up to Android 12, the permission for finding devices is called location
  ///
  /// In en, this message translates to:
  /// **'Android calls it “location”'**
  String get nearbyLocation;

  /// Use the word that Android shows in this language for Precise
  ///
  /// In en, this message translates to:
  /// **'The search does not use it to find out where you are. If Android offers “Precise”, choose it.'**
  String get nearbyLocationNote;

  /// Page about phones nearby. It explains the question of Android before Android asks
  ///
  /// In en, this message translates to:
  /// **'Reports stay on this phone'**
  String get nearbyStays;

  /// Page about phones nearby. It explains the question of Android before Android asks
  ///
  /// In en, this message translates to:
  /// **'This version cannot pass reports on yet.'**
  String get nearbyStaysNote;

  /// Page about phones nearby. Title
  ///
  /// In en, this message translates to:
  /// **'Reports are locked before they leave'**
  String get travelLocked;

  /// Page about phones nearby. Explains "Reports are locked before they leave"
  ///
  /// In en, this message translates to:
  /// **'Other phones can carry them, but cannot read them. They see only whether it is an SOS or a report, when it was written, how urgent it is, by which phone, and how large its photos and recordings are.'**
  String get travelLockedNote;

  /// Page about phones nearby, in a practice version. Title
  ///
  /// In en, this message translates to:
  /// **'No rescue team gets these reports'**
  String get travelPractice;

  /// Page about phones nearby, in a practice version. Explains "No rescue team gets these reports"
  ///
  /// In en, this message translates to:
  /// **'This is a practice version. Only a test centre can open them.'**
  String get travelPracticeNote;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'It works while the app is open'**
  String get nearbyWhen;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'During an SOS it also goes on with the screen off. That needs more battery.'**
  String get nearbyWhenNote;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'Phones close by can notice it'**
  String get nearbySeen;

  /// Page about phones nearby
  ///
  /// In en, this message translates to:
  /// **'They see that somebody uses RescueMesh here, not who. A phone that was connected can recognise this phone again, and knows whether its battery or space is low. If you hide, you can turn the search off.'**
  String get nearbySeenNote;

  /// What Google may learn. It never gets a report
  ///
  /// In en, this message translates to:
  /// **'Google does the radio work'**
  String get nearbyGoogle;

  /// What Google may learn. Use the words that Android shows in this language for Usage & diagnostics
  ///
  /// In en, this message translates to:
  /// **'Google may learn which app and phone use it, in which country, and how well it works, but not your reports. You can switch that off in the phone settings: Google, “Usage & diagnostics”.'**
  String get nearbyGoogleNote;

  /// Name of this kind of notification in the settings of the phone
  ///
  /// In en, this message translates to:
  /// **'Search during an SOS'**
  String get nearbyNoticeKind;

  /// Notification while the app works in the background
  ///
  /// In en, this message translates to:
  /// **'Your SOS is active'**
  String get nearbyNoticeTitle;

  /// Notification while the app works in the background
  ///
  /// In en, this message translates to:
  /// **'Looks for phones nearby while Bluetooth is on. This version cannot pass the SOS on yet.'**
  String get nearbyNoticeText;

  /// Notification while the app works in the background
  ///
  /// In en, this message translates to:
  /// **'Looks for phones nearby that can carry the SOS, while Bluetooth is on.'**
  String get travelNoticeText;

  /// Notification while the app works in the background
  ///
  /// In en, this message translates to:
  /// **'Tries the internet, and looks for phones nearby that can carry the SOS while Bluetooth is on.'**
  String get onlineNoticeText;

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

  /// Title in the menu.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get menuLanguage;

  /// The name of this language, in this language.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get menuLanguageName;

  /// Says why there are no other languages yet.
  ///
  /// In en, this message translates to:
  /// **'Amharic and Afaan Oromo follow after native speakers have approved every text.'**
  String get menuLanguageNote;

  /// Title in the menu, above light, dark, and like the phone.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get menuDisplay;

  /// Bright screen.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get menuDisplayLight;

  /// Dark screen.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get menuDisplayDark;

  /// The screen follows the setting of the phone.
  ///
  /// In en, this message translates to:
  /// **'Like the phone'**
  String get menuDisplayPhone;

  /// Title in the menu. The key moves to the corner of that hand.
  ///
  /// In en, this message translates to:
  /// **'Hand for the SOS key'**
  String get menuHand;

  /// The left hand.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get menuHandLeft;

  /// The right hand.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get menuHandRight;

  /// Shown after a setting could not be stored.
  ///
  /// In en, this message translates to:
  /// **'Your choice was not kept'**
  String get menuNotKept;

  /// Below "Your choice was not kept".
  ///
  /// In en, this message translates to:
  /// **'It is lost when the app closes.'**
  String get menuNotKeptNote;

  /// Title in the menu. Opens the pages for people who have an invitation.
  ///
  /// In en, this message translates to:
  /// **'Access for organisations'**
  String get menuAccess;

  /// Below "Access for organisations".
  ///
  /// In en, this message translates to:
  /// **'For people with an invitation. An SOS or a report needs none.'**
  String get menuAccessNote;

  /// Below "Alerts" in the menu
  ///
  /// In en, this message translates to:
  /// **'Warnings from authorities and organisations'**
  String get menuAlertsNote;

  /// Title of the page about personal data.
  ///
  /// In en, this message translates to:
  /// **'What this phone keeps'**
  String get privacyTitle;

  /// Below "What this phone keeps" in the menu.
  ///
  /// In en, this message translates to:
  /// **'Who can read your reports, and when they are deleted'**
  String get privacySubtitle;

  /// Title about how reports are stored.
  ///
  /// In en, this message translates to:
  /// **'Stored encrypted'**
  String get privacyEncrypted;

  /// Explains "Stored encrypted".
  ///
  /// In en, this message translates to:
  /// **'SOS, reports, photos, and recordings on this phone can only be read with this app.'**
  String get privacyEncryptedNote;

  /// Title about who has the reports.
  ///
  /// In en, this message translates to:
  /// **'Only on this phone'**
  String get privacyOnlyHere;

  /// Explains "Only on this phone".
  ///
  /// In en, this message translates to:
  /// **'This version cannot pass reports on yet. A diagnostic report leaves only when you share it.'**
  String get privacyOnlyHereNote;

  /// Title about who has the reports.
  ///
  /// In en, this message translates to:
  /// **'Locked copies can leave this phone'**
  String get travelPrivacy;

  /// Explains "Locked copies can leave this phone".
  ///
  /// In en, this message translates to:
  /// **'Phones nearby can carry your reports with their photos and recordings. Only the coordination centre can open them. A photo that could not be made smaller can also contain the place where it was taken. A diagnostic report leaves only when you share it.'**
  String get travelPrivacyNote;

  /// Title above what the server of the coordination centre can see
  ///
  /// In en, this message translates to:
  /// **'Over the internet'**
  String get onlinePrivacy;

  /// What the server of the coordination centre can see. What people wrote is locked
  ///
  /// In en, this message translates to:
  /// **'This phone hands reports to the server of the coordination centre, your own and those of others. The server sees when each one was written, by which phone, how urgent it is, and the internet address of the phone that brought it. Photos and recordings do not go this way yet.'**
  String get onlinePrivacyNote;

  /// Title about reports that this phone carries for others.
  ///
  /// In en, this message translates to:
  /// **'Reports of other people'**
  String get travelOthers;

  /// Explains "Reports of other people".
  ///
  /// In en, this message translates to:
  /// **'This phone can carry them, also photos and recordings, with up to 200 MB. Nobody can read them here, and they are deleted after 72 hours.'**
  String get travelOthersNote;

  /// Title about what the server sees when the phone asks for alerts
  ///
  /// In en, this message translates to:
  /// **'Asking for alerts'**
  String get privacyAlerts;

  /// Explains "Asking for alerts"
  ///
  /// In en, this message translates to:
  /// **'While this app is open, the phone asks for alerts and numbers. The server sees its internet address, but not who you are.'**
  String get privacyAlertsNote;

  /// Page about what the phone keeps. Title of a row.
  ///
  /// In en, this message translates to:
  /// **'Loading maps'**
  String get privacyMaps;

  /// Page about what the phone keeps. Below "Loading maps".
  ///
  /// In en, this message translates to:
  /// **'The server sees the internet address of this phone and which map it loads, but not who you are.'**
  String get privacyMapsNote;

  /// Advice to lock the phone.
  ///
  /// In en, this message translates to:
  /// **'Use a screen lock'**
  String get privacyLock;

  /// Explains why a screen lock is needed.
  ///
  /// In en, this message translates to:
  /// **'Whoever unlocks this phone can read, correct, and cancel your reports.'**
  String get privacyLockNote;

  /// Title about what a report says about its author.
  ///
  /// In en, this message translates to:
  /// **'No name, no phone number'**
  String get privacyName;

  /// Explains "No name, no phone number".
  ///
  /// In en, this message translates to:
  /// **'A report has a code of this phone, and what you write. An SOS also has the battery level.'**
  String get privacyNameNote;

  /// What this phone keeps: title above what an account adds.
  ///
  /// In en, this message translates to:
  /// **'Your account'**
  String get privacyAccount;

  /// Below "Your account".
  ///
  /// In en, this message translates to:
  /// **'If you sign in, this phone and the server keep your e-mail address, your organisations, and the name of this phone. The server also sees which reports are yours, and when this phone was online. It can read how long you can help, and what you say about an emergency as a member. Signing out deletes this only from the phone.'**
  String get privacyAccountNote;

  /// Title. The app does not know where the phone is.
  ///
  /// In en, this message translates to:
  /// **'Your position'**
  String get privacyPosition;

  /// Explains "Your position".
  ///
  /// In en, this message translates to:
  /// **'The phone measures it only when you ask for it, or after an SOS. It stops by itself.'**
  String get privacyPositionNote;

  /// Page with the choice how exactly an SOS says where the person is. Its title.
  ///
  /// In en, this message translates to:
  /// **'Position in an SOS'**
  String get sosPositionTitle;

  /// Page "Position in an SOS". Above the choices.
  ///
  /// In en, this message translates to:
  /// **'Your position helps people to find you. Choose now what an SOS says about it.'**
  String get sosPositionIntro;

  /// Page "Position in an SOS". A choice.
  ///
  /// In en, this message translates to:
  /// **'Exactly where I am'**
  String get sosPositionExact;

  /// Page "Position in an SOS". A choice.
  ///
  /// In en, this message translates to:
  /// **'Only the area, about 500 m'**
  String get sosPositionRoughly;

  /// Page "Position in an SOS". A choice: the SOS says nothing about the position.
  ///
  /// In en, this message translates to:
  /// **'Nothing'**
  String get sosPositionNever;

  /// Page "Position in an SOS". Below the choices.
  ///
  /// In en, this message translates to:
  /// **'An SOS first takes the last place that the phone knows. Then the phone measures for up to two minutes, while the app is open.'**
  String get sosPositionHow;

  /// Page about what the phone keeps. The current choice on the page "Position in an SOS".
  ///
  /// In en, this message translates to:
  /// **'In an SOS: {choice}'**
  String sosPositionNow(String choice);

  /// Title above how long things are kept.
  ///
  /// In en, this message translates to:
  /// **'Deleted by itself'**
  String get privacyDeleted;

  /// How long an unfinished report is kept.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{An unfinished report after 1 day.} other{An unfinished report after {count} days.}}'**
  String privacyDeletedDraft(int count);

  /// How long the files of a cancelled report are kept.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Photos and recordings of a cancelled report after 1 day.} other{Photos and recordings of a cancelled report after {count} days.}}'**
  String privacyDeletedFiles(int count);

  /// Account of somebody who helps an organisation. Title above the form for signing in.
  ///
  /// In en, this message translates to:
  /// **'An SOS needs no account'**
  String get accountGuest;

  /// Account of somebody who helps an organisation. Below "An SOS needs no account".
  ///
  /// In en, this message translates to:
  /// **'Everybody can send an SOS or a report. Sign in only if you help an organisation. The server can then see which reports are yours.'**
  String get accountGuestNote;

  /// Account of somebody who helps an organisation. Choice above the form: sign in with e-mail address and password.
  ///
  /// In en, this message translates to:
  /// **'I have an account'**
  String get accountHasPassword;

  /// Account of somebody who helps an organisation. Choice above the form: use the code that an organisation gave.
  ///
  /// In en, this message translates to:
  /// **'I have an invitation'**
  String get accountHasCode;

  /// Account of somebody who helps an organisation. Name of a field.
  ///
  /// In en, this message translates to:
  /// **'Invitation code'**
  String get accountCode;

  /// Account of somebody who helps an organisation. Below the field for the invitation code.
  ///
  /// In en, this message translates to:
  /// **'Your organisation gives it to you. It works once.'**
  String get accountCodeNote;

  /// Account of somebody who helps an organisation. Name of a field.
  ///
  /// In en, this message translates to:
  /// **'E-mail address'**
  String get accountEmail;

  /// Account of somebody who helps an organisation. Below the field for the e-mail address, only with an invitation.
  ///
  /// In en, this message translates to:
  /// **'The one that your organisation invited.'**
  String get accountEmailNote;

  /// Account of somebody who helps an organisation. Name of a field.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get accountPassword;

  /// Account of somebody who helps an organisation. Below the field for the password, only with an invitation.
  ///
  /// In en, this message translates to:
  /// **'At least 12 characters. A few words that you remember are good. If you have an account already, use its password.'**
  String get accountPasswordNote;

  /// Account of somebody who helps an organisation. Button in the field for the password.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get accountShowPassword;

  /// Account of somebody who helps an organisation. Button in the field for the password.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get accountHidePassword;

  /// Account of somebody who helps an organisation. Name of a field.
  ///
  /// In en, this message translates to:
  /// **'Name of this phone'**
  String get accountPhoneName;

  /// Account of somebody who helps an organisation. Below the field for the name of the phone.
  ///
  /// In en, this message translates to:
  /// **'So that you recognise it in the list of your phones.'**
  String get accountPhoneNameNote;

  /// Account of somebody who helps an organisation. What stands in the field for the name of the phone at first. At most 40 characters.
  ///
  /// In en, this message translates to:
  /// **'My phone'**
  String get accountPhoneDefault;

  /// Account of somebody who helps an organisation. Shown above the button when a field is empty.
  ///
  /// In en, this message translates to:
  /// **'Fill in every field first.'**
  String get accountIncomplete;

  /// Account of somebody who helps an organisation. Button.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get accountSignIn;

  /// Account of somebody who helps an organisation. Button.
  ///
  /// In en, this message translates to:
  /// **'Use the invitation'**
  String get accountJoin;

  /// Account of somebody who helps an organisation. On the button while the app waits for an answer.
  ///
  /// In en, this message translates to:
  /// **'Asking the server'**
  String get accountWorking;

  /// Account of somebody who helps an organisation. Its owner or an administrator took away its access to organisations.
  ///
  /// In en, this message translates to:
  /// **'This phone was blocked'**
  String get accountBlockedTitle;

  /// Account of somebody who helps an organisation. Below "This phone was blocked".
  ///
  /// In en, this message translates to:
  /// **'It gets nothing more from organisations. SOS and reports work as without an account.'**
  String get accountBlockedNote;

  /// Account of somebody who helps an organisation. Title of the page until the person unlocks it.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get accountLocked;

  /// Account of somebody who helps an organisation. Below "Locked", or below "It was not unlocked".
  ///
  /// In en, this message translates to:
  /// **'Unlock it like your phone to see your organisations and phones.'**
  String get accountLockedNote;

  /// Account of somebody who helps an organisation. The person stopped unlocking, or it did not work.
  ///
  /// In en, this message translates to:
  /// **'It was not unlocked'**
  String get accountNotUnlocked;

  /// Account of somebody who helps an organisation. Title when the page cannot be unlocked.
  ///
  /// In en, this message translates to:
  /// **'This phone has no screen lock'**
  String get accountNoScreenLock;

  /// Account of somebody who helps an organisation. Below "This phone has no screen lock".
  ///
  /// In en, this message translates to:
  /// **'First set a code, a pattern or a fingerprint in the settings of the phone. Otherwise everybody who holds it could see what your organisation shares.'**
  String get accountNoScreenLockNote;

  /// Account of somebody who helps an organisation. Button.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get accountUnlock;

  /// Account of somebody who helps an organisation. Shown by the phone while it asks for the fingerprint or the code.
  ///
  /// In en, this message translates to:
  /// **'To see your organisations and phones'**
  String get accountUnlockReason;

  /// Account of somebody who helps an organisation. Below the e-mail address.
  ///
  /// In en, this message translates to:
  /// **'Signed in on this phone'**
  String get accountSignedIn;

  /// Account of somebody who helps an organisation. What the organisation shares can be used without internet.
  ///
  /// In en, this message translates to:
  /// **'Works without internet'**
  String get offlineActive;

  /// Account of somebody who helps an organisation. Below "Works without internet".
  ///
  /// In en, this message translates to:
  /// **'Until {time}. With internet, that time moves on by itself.'**
  String offlineActiveNote(String time);

  /// Account of somebody who helps an organisation. The time without internet is almost over.
  ///
  /// In en, this message translates to:
  /// **'Needs internet soon'**
  String get offlineGrace;

  /// Account of somebody who helps an organisation. Below "Needs internet soon".
  ///
  /// In en, this message translates to:
  /// **'What your organisations share is locked from {time}, unless the phone gets internet before.'**
  String offlineGraceNote(String time);

  /// Account of somebody who helps an organisation. The time without internet is over.
  ///
  /// In en, this message translates to:
  /// **'Needs internet now'**
  String get offlineExpired;

  /// Account of somebody who helps an organisation. Below "Needs internet now".
  ///
  /// In en, this message translates to:
  /// **'What your organisations share is locked until then. An SOS and your own reports still work.'**
  String get offlineExpiredNote;

  /// Account of somebody who helps an organisation. Heading of a list.
  ///
  /// In en, this message translates to:
  /// **'Organisations'**
  String get accountOrganisations;

  /// Account of somebody who helps an organisation. Role of somebody who invites people to an organisation and removes them.
  ///
  /// In en, this message translates to:
  /// **'Administrator'**
  String get roleAdministrator;

  /// Account of somebody who helps an organisation. Instead of the list.
  ///
  /// In en, this message translates to:
  /// **'You belong to no organisation'**
  String get accountNoOrganisation;

  /// Account of somebody who helps an organisation. Below "You belong to no organisation".
  ///
  /// In en, this message translates to:
  /// **'Ask yours for a new invitation. To use it, sign out here first.'**
  String get accountNoOrganisationNote;

  /// Account of somebody who helps an organisation. Heading of a list.
  ///
  /// In en, this message translates to:
  /// **'Your phones'**
  String get accountPhones;

  /// Account of somebody who helps an organisation. Instead of the list, for a moment.
  ///
  /// In en, this message translates to:
  /// **'Asking the server for the list'**
  String get accountPhonesLoading;

  /// Account of somebody who helps an organisation. Title when the server did not give the list.
  ///
  /// In en, this message translates to:
  /// **'The list of your phones is missing'**
  String get accountPhonesMissing;

  /// Account of somebody who helps an organisation. State of a phone in the list.
  ///
  /// In en, this message translates to:
  /// **'This phone'**
  String get accountThisPhone;

  /// Account of somebody who helps an organisation. State of a phone in the list.
  ///
  /// In en, this message translates to:
  /// **'Signed out'**
  String get accountPhoneSignedOut;

  /// Account of somebody who helps an organisation. State of a phone in the list.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get accountPhoneBlocked;

  /// Account of somebody who helps an organisation. When a phone in the list spoke with the server last.
  ///
  /// In en, this message translates to:
  /// **'Last online {time}'**
  String accountSeen(String time);

  /// Account of somebody who helps an organisation. Button below a phone in the list.
  ///
  /// In en, this message translates to:
  /// **'Block “{name}”'**
  String accountBlock(String name);

  /// Account of somebody who helps an organisation. Question before a phone is blocked.
  ///
  /// In en, this message translates to:
  /// **'Block “{name}”?'**
  String accountBlockAsk(String name);

  /// Account of somebody who helps an organisation. Below the question.
  ///
  /// In en, this message translates to:
  /// **'The server gives it nothing more, and takes no reports that were written on it. You cannot undo this. Phones nearby do not know it yet.'**
  String get accountBlockNote;

  /// Account of somebody who helps an organisation. Answer.
  ///
  /// In en, this message translates to:
  /// **'Yes, I lost it'**
  String get accountBlockLost;

  /// Account of somebody who helps an organisation. Answer.
  ///
  /// In en, this message translates to:
  /// **'Yes, it was stolen'**
  String get accountBlockStolen;

  /// Account of somebody who helps an organisation. Answer.
  ///
  /// In en, this message translates to:
  /// **'Yes, I use another one now'**
  String get accountBlockReplaced;

  /// Account of somebody who helps an organisation. Answer.
  ///
  /// In en, this message translates to:
  /// **'Do not block it'**
  String get accountBlockNot;

  /// Account of somebody who helps an organisation. Button after the password was typed.
  ///
  /// In en, this message translates to:
  /// **'Block it'**
  String get accountBlockNow;

  /// Account of somebody who helps an organisation. Title of a question before a phone is blocked.
  ///
  /// In en, this message translates to:
  /// **'Type your password again'**
  String get accountPasswordAgain;

  /// Account of somebody who helps an organisation. Below "Type your password again".
  ///
  /// In en, this message translates to:
  /// **'So that nobody else can block your phones.'**
  String get accountPasswordAgainNote;

  /// Account of somebody who helps an organisation. After a phone was blocked.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is blocked'**
  String accountPhoneIsBlocked(String name);

  /// Account of somebody who helps an organisation. After a phone was blocked.
  ///
  /// In en, this message translates to:
  /// **'The server gives it nothing more from now on.'**
  String get accountPhoneIsBlockedNote;

  /// Account of somebody who helps an organisation. Button.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get accountSignOut;

  /// Account of somebody who helps an organisation. Question.
  ///
  /// In en, this message translates to:
  /// **'Sign out on this phone?'**
  String get accountSignOutAsk;

  /// Account of somebody who helps an organisation. Below the question.
  ///
  /// In en, this message translates to:
  /// **'Your reports stay on this phone. To come back you need internet and your password.'**
  String get accountSignOutNote;

  /// Account of somebody who helps an organisation. After the note about signing out, when the server has not confirmed everything.
  ///
  /// In en, this message translates to:
  /// **'Something still waits for your organisation. It goes out only if you sign in here again within 3 days.'**
  String get accountSignOutWaiting;

  /// Account of somebody who helps an organisation. Answer.
  ///
  /// In en, this message translates to:
  /// **'Stay signed in'**
  String get accountStay;

  /// Account of somebody who helps an organisation. The person signed out without internet.
  ///
  /// In en, this message translates to:
  /// **'Signed out here'**
  String get accountSignedOutAlone;

  /// Account of somebody who helps an organisation. Below "Signed out here".
  ///
  /// In en, this message translates to:
  /// **'The server could not be told, so this phone stays in the list of your phones. You can block it there.'**
  String get accountSignedOutAloneNote;

  /// Account of somebody who helps an organisation. The server wants the password again.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get accountSignInNeeded;

  /// Account of somebody who helps an organisation. Below "Sign in again".
  ///
  /// In en, this message translates to:
  /// **'The server asks again after 90 days, or when this phone was not online for 30 days.'**
  String get accountSignInNeededNote;

  /// Account of somebody who helps an organisation. Title of a problem.
  ///
  /// In en, this message translates to:
  /// **'The server did not answer'**
  String get accountNoAnswer;

  /// Account of somebody who helps an organisation. Below "The server did not answer".
  ///
  /// In en, this message translates to:
  /// **'Try again when there is internet.'**
  String get accountNoAnswerNote;

  /// Account of somebody who helps an organisation. Title of a problem: not the real server.
  ///
  /// In en, this message translates to:
  /// **'Something else answered'**
  String get accountNotBelieved;

  /// Account of somebody who helps an organisation. Below "Something else answered".
  ///
  /// In en, this message translates to:
  /// **'Some Wi-Fi networks ask you to sign in with them first. Try another connection.'**
  String get accountNotBelievedNote;

  /// Account of somebody who helps an organisation. Title of a problem.
  ///
  /// In en, this message translates to:
  /// **'E-mail address or password is wrong'**
  String get accountWrong;

  /// Account of somebody who helps an organisation. Below "E-mail address or password is wrong".
  ///
  /// In en, this message translates to:
  /// **'Look at the password with the eye in the field, and try again.'**
  String get accountWrongNote;

  /// Account of somebody who helps an organisation. Title of a problem.
  ///
  /// In en, this message translates to:
  /// **'This invitation does not work'**
  String get accountWrongCode;

  /// Account of somebody who helps an organisation. Below "This invitation does not work".
  ///
  /// In en, this message translates to:
  /// **'Check the code and the e-mail address. A code works once, for seven days. Your organisation can give you a new one.'**
  String get accountWrongCodeNote;

  /// Account of somebody who helps an organisation. Title of a problem.
  ///
  /// In en, this message translates to:
  /// **'This password is easy to guess'**
  String get accountWeakPassword;

  /// Account of somebody who helps an organisation. Below "This password is easy to guess".
  ///
  /// In en, this message translates to:
  /// **'Take 12 characters or more, without your name. A few words that you remember are good.'**
  String get accountWeakPasswordNote;

  /// Account of somebody who helps an organisation. Title of a problem.
  ///
  /// In en, this message translates to:
  /// **'You have 10 phones already'**
  String get accountTooMany;

  /// Account of somebody who helps an organisation. Below "You have 10 phones already".
  ///
  /// In en, this message translates to:
  /// **'Sign out on one of them, or block one that you do not use any more.'**
  String get accountTooManyNote;

  /// Account of somebody who helps an organisation. Title of a problem.
  ///
  /// In en, this message translates to:
  /// **'Too many tries'**
  String get accountBusy;

  /// Account of somebody who helps an organisation. Below "Too many tries".
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =1{Try again in a minute.} other{Try again in {minutes} minutes.}}'**
  String accountBusyNote(int minutes);

  /// Account of somebody who helps an organisation. The invitation was used, but the phone could not be registered.
  ///
  /// In en, this message translates to:
  /// **'Your account is ready'**
  String get accountReady;

  /// Account of somebody who helps an organisation. Below "Your account is ready".
  ///
  /// In en, this message translates to:
  /// **'Only this phone is missing. Sign in with your e-mail address and password.'**
  String get accountReadyNote;

  /// Account of somebody who helps an organisation. Title of a problem that this version does not know.
  ///
  /// In en, this message translates to:
  /// **'The server said no'**
  String get accountRefused;

  /// Account of somebody who helps an organisation. Below "The server said no".
  ///
  /// In en, this message translates to:
  /// **'Try again later, or ask your organisation.'**
  String get accountRefusedNote;

  /// Page for somebody who helps an organisation: what waits and what is new. Title of the page.
  ///
  /// In en, this message translates to:
  /// **'Sending and updates'**
  String get syncTitle;

  /// Page for somebody who helps an organisation: what waits and what is new. Below the link to the page.
  ///
  /// In en, this message translates to:
  /// **'What waits on this phone, and when it was last updated'**
  String get syncTitleNote;

  /// Title above what an organisation asked this person to do
  ///
  /// In en, this message translates to:
  /// **'Your tasks'**
  String get tasksYours;

  /// Who gave a task, and when. The time is like "5 min ago (14:12)"
  ///
  /// In en, this message translates to:
  /// **'{organisation}, {time}'**
  String taskFrom(String organisation, String time);

  /// Below the tasks
  ///
  /// In en, this message translates to:
  /// **'You cannot answer a task in this app yet. Tell your organisation in another way.'**
  String get tasksNoAnswer;

  /// Page for members of an organisation with the emergencies that they work on together. Title of the page
  ///
  /// In en, this message translates to:
  /// **'Emergencies'**
  String get incidentsTitle;

  /// Below "Emergencies" where the page is opened
  ///
  /// In en, this message translates to:
  /// **'What members know, and where they disagree'**
  String get incidentsNote;

  /// The page "Emergencies" is empty
  ///
  /// In en, this message translates to:
  /// **'No emergency here'**
  String get incidentsNone;

  /// Below "No emergency here", for members
  ///
  /// In en, this message translates to:
  /// **'You see one when your organisation gives you a task for it.'**
  String get incidentsNoneNote;

  /// Below "No emergency here", for coordinators
  ///
  /// In en, this message translates to:
  /// **'You see one when a member says something about it.'**
  String get incidentsNoneLeads;

  /// An emergency of which nobody said the kind yet. Its code stands next to it
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get incidentName;

  /// Title of the page of one emergency. The code is like K7M-4QX
  ///
  /// In en, this message translates to:
  /// **'Emergency {code}'**
  String incidentTitle(String code);

  /// In the list of emergencies: members say different things about so many questions
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question is open} other{{count} questions are open}}'**
  String incidentOpenCount(int count);

  /// The page of an emergency, when the task for it ended
  ///
  /// In en, this message translates to:
  /// **'You do not see this emergency any more'**
  String get incidentGone;

  /// Below "You do not see this emergency any more"
  ///
  /// In en, this message translates to:
  /// **'Your task for it is over, or your area changed.'**
  String get incidentGoneNote;

  /// Title above what the person was asked to do about this emergency
  ///
  /// In en, this message translates to:
  /// **'Your task'**
  String get incidentTask;

  /// Below a question with two or more different answers. All of them are shown
  ///
  /// In en, this message translates to:
  /// **'Members say different things'**
  String get incidentDiffer;

  /// Below the different answers, for members who cannot decide
  ///
  /// In en, this message translates to:
  /// **'A coordinator decides which answer counts.'**
  String get incidentDifferNote;

  /// Button for a coordinator, below the different answers to one question
  ///
  /// In en, this message translates to:
  /// **'Decide'**
  String get incidentDecide;

  /// Button for a member, below the different answers to one question
  ///
  /// In en, this message translates to:
  /// **'Say what you know'**
  String get incidentAnswerToo;

  /// Title above the questions on which all agree
  ///
  /// In en, this message translates to:
  /// **'What is known'**
  String get incidentKnown;

  /// Below a question without an answer
  ///
  /// In en, this message translates to:
  /// **'Nobody said it yet.'**
  String get incidentNobody;

  /// Title above the notes of all members
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get incidentNotes;

  /// Below "Notes"
  ///
  /// In en, this message translates to:
  /// **'Nobody wrote a note yet.'**
  String get incidentNoNotes;

  /// Button, and title of the page that it opens
  ///
  /// In en, this message translates to:
  /// **'Write a note'**
  String get incidentAddNote;

  /// Page with every change by every member. Title of the page
  ///
  /// In en, this message translates to:
  /// **'Everything that was said'**
  String get incidentAll;

  /// Below "Everything that was said" where the page is opened
  ///
  /// In en, this message translates to:
  /// **'Also answers that do not count any more'**
  String get incidentAllNote;

  /// The server did not take a change of this person
  ///
  /// In en, this message translates to:
  /// **'Something you said does not count'**
  String get incidentRefused;

  /// Below "Something you said does not count"
  ///
  /// In en, this message translates to:
  /// **'See why, and say it again if it is still true.'**
  String get incidentRefusedNote;

  /// Next to an answer in "Everything that was said"
  ///
  /// In en, this message translates to:
  /// **'Decision of a coordinator'**
  String get incidentDecision;

  /// One answer in "Everything that was said", such as "How many people need help? 5"
  ///
  /// In en, this message translates to:
  /// **'{question} {answer}'**
  String incidentSaid(String question, String answer);

  /// The same after words that are no question, such as "Place or landmark: Bole, near the river"
  ///
  /// In en, this message translates to:
  /// **'{label}: {answer}'**
  String incidentSaidAbout(String label, String answer);

  /// Who said something, and when. The time is like "5 min ago (14:12)"
  ///
  /// In en, this message translates to:
  /// **'{member}, {time}'**
  String incidentBy(String member, String time);

  /// The person who holds the phone, next to what they said
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get memberYou;

  /// Another member. The code has three letters or digits, because accounts have no names
  ///
  /// In en, this message translates to:
  /// **'Member {code}'**
  String memberOther(String code);

  /// On the page for answering a question about an emergency
  ///
  /// In en, this message translates to:
  /// **'Earlier answers stay readable.'**
  String get answerNote;

  /// The same, when members say different things
  ///
  /// In en, this message translates to:
  /// **'Your answer stands next to the others. A coordinator decides.'**
  String get answerNoteDiffer;

  /// The same, for a coordinator who decides
  ///
  /// In en, this message translates to:
  /// **'Your answer counts for everybody. The others stay readable.'**
  String get answerNoteDecide;

  /// Field for a number. The question "How many people need help?" stands above it
  ///
  /// In en, this message translates to:
  /// **'Number of people'**
  String get answerPeople;

  /// Below the field, when it has something else
  ///
  /// In en, this message translates to:
  /// **'Write a number from 0 to {most}.'**
  String answerPeopleWrong(int most);

  /// Button. The answer is stored on this phone and waits for the server
  ///
  /// In en, this message translates to:
  /// **'Save answer'**
  String get answerSave;

  /// The same for a coordinator who decides
  ///
  /// In en, this message translates to:
  /// **'Save decision'**
  String get answerDecide;

  /// Above the field for a note about an emergency
  ///
  /// In en, this message translates to:
  /// **'What should the others know?'**
  String get noteQuestion;

  /// Above the field for a note
  ///
  /// In en, this message translates to:
  /// **'Members with a task for this emergency can read it, and so can whoever runs the server. Write no names.'**
  String get noteReaders;

  /// Button. The note is stored on this phone and waits for the server
  ///
  /// In en, this message translates to:
  /// **'Save note'**
  String get noteSave;

  /// Title above what the server did not confirm yet, or did not take
  ///
  /// In en, this message translates to:
  /// **'What you said about emergencies'**
  String get changesOpen;

  /// Page for somebody who helps an organisation: what waits and what is new. Button. It sends what waits, and fetches what is new.
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get syncNow;

  /// Page for somebody who helps an organisation: what waits and what is new. Button while the phone talks with the server.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get syncStop;

  /// Page for somebody who helps an organisation: what waits and what is new. Title while the phone talks with the server.
  ///
  /// In en, this message translates to:
  /// **'Updating now'**
  String get syncBusy;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "Updating now".
  ///
  /// In en, this message translates to:
  /// **'You can close this page. What you said stays on this phone until the server confirms it.'**
  String get syncBusyNote;

  /// Page for somebody who helps an organisation: what waits and what is new. Title when everything was sent and fetched.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get syncDone;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "Up to date".
  ///
  /// In en, this message translates to:
  /// **'Last update: {time}.'**
  String syncDoneNote(String time);

  /// Page for somebody who helps an organisation: what waits and what is new. Title when only a part was fetched, to save mobile data.
  ///
  /// In en, this message translates to:
  /// **'There is more to fetch'**
  String get syncMore;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "There is more to fetch".
  ///
  /// In en, this message translates to:
  /// **'The rest comes by itself on Wi-Fi. Or press “Update now” again.'**
  String get syncMoreNote;

  /// Page for somebody who helps an organisation: what waits and what is new. Title before the first update.
  ///
  /// In en, this message translates to:
  /// **'No update yet'**
  String get syncNever;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "No update yet".
  ///
  /// In en, this message translates to:
  /// **'This phone updates by itself when there is internet.'**
  String get syncNeverNote;

  /// Page for somebody who helps an organisation: what waits and what is new. Title when the server has not confirmed everything.
  ///
  /// In en, this message translates to:
  /// **'Something still waits here'**
  String get syncWaiting;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "Something still waits here".
  ///
  /// In en, this message translates to:
  /// **'It goes out by itself when there is internet, also when the app is closed.'**
  String get syncWaitingNote;

  /// Page for somebody who helps an organisation: what waits and what is new. Title after the person pressed "Update now".
  ///
  /// In en, this message translates to:
  /// **'No internet'**
  String get syncNoInternet;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "No internet".
  ///
  /// In en, this message translates to:
  /// **'Nothing is lost. This phone tries again by itself as soon as there is internet. You can look for a place with a better signal.'**
  String get syncNoInternetNote;

  /// Page for somebody who helps an organisation: what waits and what is new. Title of a problem.
  ///
  /// In en, this message translates to:
  /// **'The server did not answer'**
  String get syncSilent;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "The server did not answer".
  ///
  /// In en, this message translates to:
  /// **'Nothing is lost. This phone tries again by itself: {time}. Or press “Update now”.'**
  String syncSilentNote(String time);

  /// Page for somebody who helps an organisation: what waits and what is new. Title of a problem: not the real server.
  ///
  /// In en, this message translates to:
  /// **'Something else answered'**
  String get syncNotBelieved;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "Something else answered".
  ///
  /// In en, this message translates to:
  /// **'This phone tries again by itself: {time}. If the Wi-Fi network wants you to sign in, do that first.'**
  String syncNotBelievedNote(String time);

  /// Page for somebody who helps an organisation: what waits and what is new. Title of a problem.
  ///
  /// In en, this message translates to:
  /// **'The server said no'**
  String get syncRefused;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "The server said no".
  ///
  /// In en, this message translates to:
  /// **'This phone tries again by itself: {time}. If it stays like this, look for an update of this app.'**
  String syncRefusedNote(String time);

  /// Page for somebody who helps an organisation: what waits and what is new. Title of a problem: the server wants the password again.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get syncSignIn;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "Sign in again".
  ///
  /// In en, this message translates to:
  /// **'What you said waits on this phone. It goes out after you sign in on the page before this one.'**
  String get syncSignInNote;

  /// Page for somebody who helps an organisation: what waits and what is new. Title of a problem.
  ///
  /// In en, this message translates to:
  /// **'The server has too much to do'**
  String get syncCrowded;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "The server has too much to do".
  ///
  /// In en, this message translates to:
  /// **'This phone goes on by itself: {time}. You need not do anything.'**
  String syncCrowdedNote(String time);

  /// Page for somebody who helps an organisation: what waits and what is new. Title of a problem.
  ///
  /// In en, this message translates to:
  /// **'This phone could not save it'**
  String get syncStorage;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "This phone could not save it".
  ///
  /// In en, this message translates to:
  /// **'It may be full. Delete something that you do not need, then try again.'**
  String get syncStorageNote;

  /// Page for somebody who helps an organisation: what waits and what is new. Title above the organisations.
  ///
  /// In en, this message translates to:
  /// **'Can you help?'**
  String get availabilityTitle;

  /// Page for somebody who helps an organisation: what waits and what is new. Below the name of an organisation.
  ///
  /// In en, this message translates to:
  /// **'You have not said it yet.'**
  String get availabilityUnknown;

  /// Page for somebody who helps an organisation: what waits and what is new. Below the name of an organisation.
  ///
  /// In en, this message translates to:
  /// **'You said: I can help until {time}.'**
  String availabilityUntil(String time);

  /// Page for somebody who helps an organisation: what waits and what is new. Below the name of an organisation. The person could help until a time that has passed.
  ///
  /// In en, this message translates to:
  /// **'The time that you said is over.'**
  String get availabilityOver;

  /// Page for somebody who helps an organisation: what waits and what is new. Below the name of an organisation.
  ///
  /// In en, this message translates to:
  /// **'You said: I cannot help now.'**
  String get availabilityNo;

  /// Page for somebody who helps an organisation: what waits and what is new. Button below the name of an organisation. Opens the choice between some hours.
  ///
  /// In en, this message translates to:
  /// **'Say how long'**
  String get availabilityChange;

  /// Page for somebody who helps an organisation: what waits and what is new. Question with some hours to choose from.
  ///
  /// In en, this message translates to:
  /// **'How long can you help {organisation}?'**
  String availabilityAsk(String organisation);

  /// Page for somebody who helps an organisation: what waits and what is new. Below the question how long somebody can help.
  ///
  /// In en, this message translates to:
  /// **'It counts from now and ends by itself. You can change it at any time.'**
  String get availabilityAskNote;

  /// Page for somebody who helps an organisation: what waits and what is new. Answer to the question how long somebody can help.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String availabilityHours(int count);

  /// Page for somebody who helps an organisation: what waits and what is new. Answer to the question how long somebody can help.
  ///
  /// In en, this message translates to:
  /// **'I cannot help now'**
  String get availabilityNotNow;

  /// Page for somebody who helps an organisation: what waits and what is new. Closes the question how long somebody can help.
  ///
  /// In en, this message translates to:
  /// **'Change nothing'**
  String get availabilityKeep;

  /// Page for somebody who helps an organisation: what waits and what is new. What became of something that the person said. Nobody else has it.
  ///
  /// In en, this message translates to:
  /// **'Only on this phone'**
  String get commandOnlyHere;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "Only on this phone".
  ///
  /// In en, this message translates to:
  /// **'It goes out by itself when there is internet.'**
  String get commandOnlyHereNote;

  /// Page for somebody who helps an organisation: what waits and what is new. What became of something that the person said. The server may have it.
  ///
  /// In en, this message translates to:
  /// **'Not confirmed yet'**
  String get commandOpen;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "Not confirmed yet".
  ///
  /// In en, this message translates to:
  /// **'The server may have it. This phone sends it again until the server confirms it.'**
  String get commandOpenNote;

  /// Page for somebody who helps an organisation: what waits and what is new. What became of something that the person said. The server signed that.
  ///
  /// In en, this message translates to:
  /// **'The server has it'**
  String get commandReceived;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "The server has it".
  ///
  /// In en, this message translates to:
  /// **'Confirmed: {time}.'**
  String commandReceivedNote(String time);

  /// Page for somebody who helps an organisation: what waits and what is new. What became of something that the person said. The server is older than the app.
  ///
  /// In en, this message translates to:
  /// **'The server cannot take it yet'**
  String get commandNotKnown;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "The server cannot take it yet".
  ///
  /// In en, this message translates to:
  /// **'This phone tries again tomorrow. You need not do anything.'**
  String get commandNotKnownNote;

  /// Page for somebody who helps an organisation: what waits and what is new. What became of something that the person said.
  ///
  /// In en, this message translates to:
  /// **'The server did not take it'**
  String get commandNotAllowed;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "The server did not take it".
  ///
  /// In en, this message translates to:
  /// **'Your role or your area may have changed. Say it again, or ask your coordinator.'**
  String get commandNotAllowedNote;

  /// Page for somebody who helps an organisation: what waits and what is new. What became of something that the person said. It expired.
  ///
  /// In en, this message translates to:
  /// **'It came too late'**
  String get commandTooOld;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "It came too late".
  ///
  /// In en, this message translates to:
  /// **'It could not leave within 3 days. Say it again if it is still true.'**
  String get commandTooOldNote;

  /// Page for somebody who helps an organisation: what waits and what is new. What became of something that the person said.
  ///
  /// In en, this message translates to:
  /// **'The server could not read it'**
  String get commandNotValid;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "The server could not read it".
  ///
  /// In en, this message translates to:
  /// **'Say it again. If that happens once more, look for an update of this app.'**
  String get commandNotValidNote;

  /// Page for somebody who helps an organisation: what waits and what is new. Button. Deletes something that only this phone has.
  ///
  /// In en, this message translates to:
  /// **'Do not send it'**
  String get commandTakeBack;

  /// Page for somebody who helps an organisation: what waits and what is new. Title after "Do not send it" came too late.
  ///
  /// In en, this message translates to:
  /// **'It was on its way already'**
  String get commandHasLeft;

  /// Page for somebody who helps an organisation: what waits and what is new. Below "It was on its way already".
  ///
  /// In en, this message translates to:
  /// **'The server may have it. Say something new instead: the later one counts.'**
  String get commandHasLeftNote;

  /// Page for somebody who helps an organisation: what waits and what is new. Title above the choice how much is fetched.
  ///
  /// In en, this message translates to:
  /// **'Mobile data'**
  String get syncData;

  /// Page for somebody who helps an organisation: what waits and what is new. Choice below "Mobile data".
  ///
  /// In en, this message translates to:
  /// **'As needed'**
  String get syncDataUsual;

  /// Page for somebody who helps an organisation: what waits and what is new. Choice below "Mobile data".
  ///
  /// In en, this message translates to:
  /// **'Use little'**
  String get syncDataLittle;

  /// Page for somebody who helps an organisation: what waits and what is new. Below the choice how much is fetched.
  ///
  /// In en, this message translates to:
  /// **'With “Use little”, this phone fetches news by itself only on Wi-Fi. “Update now” then fetches a small part. What you say is always sent.'**
  String get syncDataNote;

  /// Page with the maps that are saved for the time without internet. Its name, also in the menu and on the map.
  ///
  /// In en, this message translates to:
  /// **'Offline maps'**
  String get mapsTitle;

  /// Below "Offline maps" in the menu and on the map.
  ///
  /// In en, this message translates to:
  /// **'Save the map of your area on this phone'**
  String get mapsSubtitle;

  /// Page with the maps that are saved for the time without internet. Above the maps that are saved or loading.
  ///
  /// In en, this message translates to:
  /// **'On this phone'**
  String get mapsOnPhone;

  /// Page with the maps that are saved for the time without internet. Title, when there is none on this phone.
  ///
  /// In en, this message translates to:
  /// **'No map is saved'**
  String get mapsNone;

  /// Page with the maps that are saved for the time without internet. Below "No map is saved".
  ///
  /// In en, this message translates to:
  /// **'Save the map of your area while you have internet.'**
  String get mapsNoneNote;

  /// Page with the maps that are saved for the time without internet. Above the maps that can be saved.
  ///
  /// In en, this message translates to:
  /// **'More areas'**
  String get mapsMore;

  /// Page with the maps that are saved for the time without internet. Title, when it never got the list from the server.
  ///
  /// In en, this message translates to:
  /// **'This phone does not know the maps yet'**
  String get mapsUnknown;

  /// Page with the maps that are saved for the time without internet. Below "This phone does not know the maps yet".
  ///
  /// In en, this message translates to:
  /// **'It asks the server as soon as there is internet.'**
  String get mapsUnknownNote;

  /// Page with the maps that are saved for the time without internet. Instead of more areas, when the server has none.
  ///
  /// In en, this message translates to:
  /// **'No other map is there at the moment'**
  String get mapsNoMore;

  /// Page with the maps that are saved for the time without internet. Title of a problem.
  ///
  /// In en, this message translates to:
  /// **'This phone could not open or save a map'**
  String get mapsStorage;

  /// Page with the maps that are saved for the time without internet. Below "This phone could not open or save a map".
  ///
  /// In en, this message translates to:
  /// **'It may be full. Delete something that you do not need, then try again.'**
  String get mapsStorageNote;

  /// Page with the maps that are saved for the time without internet. About one map.
  ///
  /// In en, this message translates to:
  /// **'{size}, version {version}'**
  String mapsSize(String size, int version);

  /// Page with the maps that are saved for the time without internet. How old the content of a map is.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Made today ({day})} =1{Made 1 day ago ({day})} other{Made {count} days ago ({day})}}'**
  String mapsAge(int count, String day);

  /// Page with the maps that are saved for the time without internet. How old the content of a map is, when the phone does not know which day it is.
  ///
  /// In en, this message translates to:
  /// **'Made on {day}'**
  String mapsMadeOn(String day);

  /// Page with the maps that are saved for the time without internet. The last day on which a map should be used without care.
  ///
  /// In en, this message translates to:
  /// **'Good until {day}'**
  String mapsGoodUntil(String day);

  /// Page with the maps that are saved for the time without internet. State of a map that is complete and checked.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone'**
  String get mapsSaved;

  /// Page with the maps that are saved for the time without internet. State of a saved map. A newer one may be there.
  ///
  /// In en, this message translates to:
  /// **'Older than 30 days. It still works, but update it.'**
  String get mapsOld;

  /// Page with the maps that are saved for the time without internet. State of a saved map after its last day.
  ///
  /// In en, this message translates to:
  /// **'Too old. Roads and places may have changed.'**
  String get mapsEnded;

  /// Page with the maps that are saved for the time without internet. State of a saved map.
  ///
  /// In en, this message translates to:
  /// **'The server took this map back. It may be wrong.'**
  String get mapsWithdrawn;

  /// Page with the maps that are saved for the time without internet. Below "The server took this map back".
  ///
  /// In en, this message translates to:
  /// **'This phone deletes it on {day}.'**
  String mapsWithdrawnNote(String day);

  /// Page with the maps that are saved for the time without internet. Below a saved map.
  ///
  /// In en, this message translates to:
  /// **'A newer map is there: {size}. Made on {day}.'**
  String mapsNewer(String size, String day);

  /// Page with the maps that are saved for the time without internet. How far a map came.
  ///
  /// In en, this message translates to:
  /// **'Loading: {loaded} of {size}'**
  String mapsLoading(String loaded, String size);

  /// Page with the maps that are saved for the time without internet. State of a map after loading. It takes some seconds.
  ///
  /// In en, this message translates to:
  /// **'Checking the whole file'**
  String get mapsChecking;

  /// Page with the maps that are saved for the time without internet. State of a map that somebody paused.
  ///
  /// In en, this message translates to:
  /// **'Paused: {loaded} of {size} are here'**
  String mapsPaused(String loaded, String size);

  /// Page with the maps that are saved for the time without internet. State of a map that should load.
  ///
  /// In en, this message translates to:
  /// **'Waits for internet'**
  String get mapsWaitsInternet;

  /// Page with the maps that are saved for the time without internet. State of a map that should load.
  ///
  /// In en, this message translates to:
  /// **'Waits for Wi-Fi'**
  String get mapsWaitsWifi;

  /// Page with the maps that are saved for the time without internet. State of a map that should load. The battery is low.
  ///
  /// In en, this message translates to:
  /// **'Waits until the phone is charged'**
  String get mapsWaitsBattery;

  /// Page with the maps that are saved for the time without internet. State of a map that should load. The phone is nearly full.
  ///
  /// In en, this message translates to:
  /// **'Waits for free space on this phone'**
  String get mapsWaitsRoom;

  /// Page with the maps that are saved for the time without internet. State of a map that should load.
  ///
  /// In en, this message translates to:
  /// **'The server did not answer. Next try: {time}'**
  String mapsWaitsServer(String time);

  /// Page with the maps that are saved for the time without internet. State of a map that should load. Only one loads at a time.
  ///
  /// In en, this message translates to:
  /// **'Waits for the other map'**
  String get mapsWaitsTurn;

  /// Page with the maps that are saved for the time without internet. Below the reason why a map waits.
  ///
  /// In en, this message translates to:
  /// **'{loaded} of {size} are here. They stay.'**
  String mapsPart(String loaded, String size);

  /// Page with the maps that are saved for the time without internet. Below the state of a map that is loading.
  ///
  /// In en, this message translates to:
  /// **'The last file was damaged. This phone loads it again.'**
  String get mapsRetry;

  /// Page with the maps that are saved for the time without internet. Below the state of a newer map that is loading.
  ///
  /// In en, this message translates to:
  /// **'You keep the saved map until the new one is checked.'**
  String get mapsKeepsOld;

  /// Page with the maps that are saved for the time without internet. About a map that could not be saved.
  ///
  /// In en, this message translates to:
  /// **'The file was damaged twice, so this phone deleted it.'**
  String get mapsDamaged;

  /// Page with the maps that are saved for the time without internet. About a newer map that the person did not want.
  ///
  /// In en, this message translates to:
  /// **'You went back from the newer map.'**
  String get mapsReturned;

  /// Page with the maps that are saved for the time without internet. Button. Begins to load a map.
  ///
  /// In en, this message translates to:
  /// **'Save this map'**
  String get mapsSave;

  /// Page with the maps that are saved for the time without internet. Button. Loads the newer map.
  ///
  /// In en, this message translates to:
  /// **'Update this map'**
  String get mapsUpdate;

  /// Page with the maps that are saved for the time without internet. Button. After a damaged map, or after going back.
  ///
  /// In en, this message translates to:
  /// **'Load it again'**
  String get mapsAgain;

  /// Page with the maps that are saved for the time without internet. Button for a map that is loading.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get mapsPause;

  /// Page with the maps that are saved for the time without internet. Button for a map that is paused.
  ///
  /// In en, this message translates to:
  /// **'Go on'**
  String get mapsGoOn;

  /// Page with the maps that are saved for the time without internet. Button for a map that is not complete.
  ///
  /// In en, this message translates to:
  /// **'Stop and delete this part'**
  String get mapsStop;

  /// Page with the maps that are saved for the time without internet. Button for a map that waits for Wi-Fi.
  ///
  /// In en, this message translates to:
  /// **'Use mobile data'**
  String get mapsUseMobile;

  /// Page with the maps that are saved for the time without internet. Button. Shows the map before the last update again.
  ///
  /// In en, this message translates to:
  /// **'Use the earlier map'**
  String get mapsGoBack;

  /// Page with the maps that are saved for the time without internet. Button for a saved map.
  ///
  /// In en, this message translates to:
  /// **'Delete this map'**
  String get mapsDelete;

  /// Page with the maps that are saved for the time without internet. Question, when there is no Wi-Fi.
  ///
  /// In en, this message translates to:
  /// **'Load {name} over mobile data?'**
  String mapsAskMobile(String name);

  /// Page with the maps that are saved for the time without internet. Below the question about mobile data.
  ///
  /// In en, this message translates to:
  /// **'It has {size}. That may cost money.'**
  String mapsAskMobileNote(String size);

  /// Page with the maps that are saved for the time without internet. Answer to the question about mobile data.
  ///
  /// In en, this message translates to:
  /// **'Use mobile data now'**
  String get mapsAskMobileNow;

  /// Page with the maps that are saved for the time without internet. Answer to the question about mobile data.
  ///
  /// In en, this message translates to:
  /// **'Wait for Wi-Fi'**
  String get mapsAskMobileWait;

  /// Page with the maps that are saved for the time without internet. Answer to the question about mobile data.
  ///
  /// In en, this message translates to:
  /// **'Do nothing'**
  String get mapsAskMobileNo;

  /// Page with the maps that are saved for the time without internet. Question before deleting a saved map.
  ///
  /// In en, this message translates to:
  /// **'Delete the map of {name}?'**
  String mapsAskDelete(String name);

  /// Page with the maps that are saved for the time without internet. Below the question about deleting.
  ///
  /// In en, this message translates to:
  /// **'Without internet you cannot get it back.'**
  String get mapsAskDeleteNote;

  /// Page with the maps that are saved for the time without internet. Answer to the question about deleting.
  ///
  /// In en, this message translates to:
  /// **'Delete it'**
  String get mapsAskDeleteYes;

  /// Page with the maps that are saved for the time without internet. Answer to the question about deleting.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get mapsAskDeleteNo;

  /// Page with the maps that are saved for the time without internet. Question before showing the earlier map again.
  ///
  /// In en, this message translates to:
  /// **'Go back to the map from {day}?'**
  String mapsAskBack(String day);

  /// Page with the maps that are saved for the time without internet. Below the question about going back.
  ///
  /// In en, this message translates to:
  /// **'This phone then deletes the newer map.'**
  String get mapsAskBackNote;

  /// Page with the maps that are saved for the time without internet. Answer to the question about going back.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get mapsAskBackYes;

  /// Page with the maps that are saved for the time without internet. Answer to the question about going back.
  ///
  /// In en, this message translates to:
  /// **'Keep the newer map'**
  String get mapsAskBackNo;

  /// Page with the maps that are saved for the time without internet. At the end.
  ///
  /// In en, this message translates to:
  /// **'Maps load on Wi-Fi. Mobile data is used only if you allow it. Saved maps update by themselves while the app is open. If loading stops, it goes on later from the same place.'**
  String get mapsHow;

  /// A distance in metres.
  ///
  /// In en, this message translates to:
  /// **'{count} m'**
  String distanceMeters(int count);

  /// A distance in kilometres.
  ///
  /// In en, this message translates to:
  /// **'{count} km'**
  String distanceKilometers(double count);

  /// How far something is in a straight line, and in which direction.
  ///
  /// In en, this message translates to:
  /// **'{direction, select, north{{distance} to the north} northEast{{distance} to the north-east} east{{distance} to the east} southEast{{distance} to the south-east} south{{distance} to the south} southWest{{distance} to the south-west} west{{distance} to the west} northWest{{distance} to the north-west} other{{distance} away}}'**
  String distanceWay(String distance, String direction);

  /// Page with the map. Above the map. It is saved on this phone.
  ///
  /// In en, this message translates to:
  /// **'Map of {name}, {count, plural, =0{made today} =1{1 day old} other{{count} days old}}'**
  String mapAge(String name, int count);

  /// Page with the map. Above the map, when the phone does not know which day it is.
  ///
  /// In en, this message translates to:
  /// **'Map of {name}, made on {day}'**
  String mapMadeOn(String name, String day);

  /// Page with the map. Above a map that is older than 30 days. It still works.
  ///
  /// In en, this message translates to:
  /// **'Map of {name}, {count} days old. Update it when you have internet.'**
  String mapOld(String name, int count);

  /// Page with the map. Above a map after its last day.
  ///
  /// In en, this message translates to:
  /// **'Map of {name}, {count} days old. Roads may have changed.'**
  String mapEnded(String name, int count);

  /// Page with the map. Above the map.
  ///
  /// In en, this message translates to:
  /// **'The server took the map of {name} back. It may be wrong.'**
  String mapWithdrawn(String name);

  /// Page with the map. What a tap on the line above the map does. A screen reader says "double tap to" before it.
  ///
  /// In en, this message translates to:
  /// **'open the saved maps'**
  String get mapOpenSaved;

  /// Page with the map. What a screen reader says instead of the picture.
  ///
  /// In en, this message translates to:
  /// **'Map. All places are also in the list.'**
  String get mapPicture;

  /// Page with the map. In the corner of the map. The name of the project that made it. Do not translate it.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap'**
  String get mapCredit;

  /// Page with the map. A button. Everything on the map gets larger.
  ///
  /// In en, this message translates to:
  /// **'Closer'**
  String get mapCloser;

  /// Page with the map. A button. The map shows more around it.
  ///
  /// In en, this message translates to:
  /// **'Further away'**
  String get mapFurther;

  /// Page with the map. A button, when somebody turned the map.
  ///
  /// In en, this message translates to:
  /// **'Turn north to the top'**
  String get mapNorth;

  /// Page with the map. A button, when more than one map is saved.
  ///
  /// In en, this message translates to:
  /// **'Show another area'**
  String get mapAreas;

  /// Page with the map. In the question which area to show.
  ///
  /// In en, this message translates to:
  /// **'These maps are saved on this phone.'**
  String get mapAreasNote;

  /// Page with the map. A button that opens the list of all places, and the title of that page.
  ///
  /// In en, this message translates to:
  /// **'All places'**
  String get mapAllPlaces;

  /// Page with the map. A button. The person then chooses the point on the map.
  ///
  /// In en, this message translates to:
  /// **'Mark where I am'**
  String get mapMark;

  /// Page with the map. The same button, after the person chose a point.
  ///
  /// In en, this message translates to:
  /// **'Change where I am'**
  String get mapMarkAgain;

  /// Page with the map. Below the map, before the person marked anything.
  ///
  /// In en, this message translates to:
  /// **'Mark where you are. Then you see the nearest safe place.'**
  String get mapMarkNote;

  /// Map. How exactly the phone knows where the person is, and since when.
  ///
  /// In en, this message translates to:
  /// **'Your place on the map: {how}'**
  String mapYourPlace(String how);

  /// Page with the map. Above the place, below the map.
  ///
  /// In en, this message translates to:
  /// **'Nearest safe place'**
  String get mapNearest;

  /// Page with the map. Below the map, instead of the nearest safe place.
  ///
  /// In en, this message translates to:
  /// **'This phone knows no open safe place'**
  String get mapNoneOpen;

  /// Page with the map. Below "This phone knows no open safe place".
  ///
  /// In en, this message translates to:
  /// **'Ask people around you, or listen to the radio.'**
  String get mapNoneOpenNote;

  /// Page with the map. Title of a warning below the map.
  ///
  /// In en, this message translates to:
  /// **'You marked a point in a danger area'**
  String get mapInDanger;

  /// Page with the map. Title of a warning, when the person marked only roughly where they are.
  ///
  /// In en, this message translates to:
  /// **'You may be in a danger area'**
  String get mapMaybeInDanger;

  /// Page with the map. Title of a warning about any point that somebody chose.
  ///
  /// In en, this message translates to:
  /// **'This point is in a danger area'**
  String get mapPointInDanger;

  /// With a danger area on the map, which has yellow stripes.
  ///
  /// In en, this message translates to:
  /// **'Keep out of the striped area. The way there may have changed.'**
  String get mapKeepOut;

  /// Page with the map. Title, when somebody pressed a point without a place.
  ///
  /// In en, this message translates to:
  /// **'Chosen point'**
  String get mapPoint;

  /// Page with the map. A button. The chosen place is not marked any more.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get mapEndChoice;

  /// About a position that somebody sent.
  ///
  /// In en, this message translates to:
  /// **'This point is not on your saved maps.'**
  String get mapNotOnMap;

  /// Page with the map. Title of a problem. The list of places is below it.
  ///
  /// In en, this message translates to:
  /// **'This phone cannot draw the map'**
  String get mapCannotDraw;

  /// Page with the map. Below "This phone cannot draw the map".
  ///
  /// In en, this message translates to:
  /// **'The list of places still works. Loading the map again may help.'**
  String get mapCannotDrawNote;

  /// Page with the map. A button, when no map is saved. It opens the page with all maps.
  ///
  /// In en, this message translates to:
  /// **'Choose a map'**
  String get mapChoose;

  /// Page with the map. When no server is known.
  ///
  /// In en, this message translates to:
  /// **'This version cannot load maps or places.'**
  String get mapNoServer;

  /// Page or row about a place on the map. What it is.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, shelter{Shelter} hospital{Hospital} safePoint{Safe point} hazard{Danger area} blockedRoad{Blocked road} emergency{Emergency} other{Place}}'**
  String mapKind(String kind);

  /// Above shelters, hospitals, and safe points in the list of all places.
  ///
  /// In en, this message translates to:
  /// **'Safe places'**
  String get mapSafe;

  /// Above danger areas and blocked roads in the list of all places.
  ///
  /// In en, this message translates to:
  /// **'Dangers'**
  String get mapDangers;

  /// Above the emergencies in the list of all places. Only for members.
  ///
  /// In en, this message translates to:
  /// **'Emergencies of your organisation'**
  String get mapEmergencies;

  /// In the list of all places, for a member whose account is locked.
  ///
  /// In en, this message translates to:
  /// **'Unlock to see emergencies'**
  String get mapLocked;

  /// Below "Unlock to see emergencies".
  ///
  /// In en, this message translates to:
  /// **'Only members may know where they are.'**
  String get mapLockedNote;

  /// In the list of all places.
  ///
  /// In en, this message translates to:
  /// **'No safe place is on this phone yet'**
  String get mapNoPlaces;

  /// Below "No safe place is on this phone yet".
  ///
  /// In en, this message translates to:
  /// **'They come as soon as there is internet.'**
  String get mapNoPlacesNote;

  /// In the list of all places.
  ///
  /// In en, this message translates to:
  /// **'This phone asked for places: {time}'**
  String mapChecked(String time);

  /// In the list of all places.
  ///
  /// In en, this message translates to:
  /// **'This phone does not know all places yet. It needs internet for that.'**
  String get mapNotChecked;

  /// Page or row about a place on the map. State of a shelter.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get mapShelterOpen;

  /// Page or row about a place on the map. State of a shelter, when somebody counted its free places.
  ///
  /// In en, this message translates to:
  /// **'Open, {count, plural, =0{no free place} =1{1 free place} other{{count} free places}}'**
  String mapShelterPlaces(int count);

  /// Page or row about a place on the map. State of a shelter.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get mapShelterFull;

  /// Page or row about a place on the map. State of a shelter.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get mapShelterClosed;

  /// Page or row about a place on the map. Nobody made sure of it in the last 6 hours.
  ///
  /// In en, this message translates to:
  /// **'Not confirmed lately'**
  String get mapNotLately;

  /// Page or row about a place on the map. State of a shelter, when nobody made sure of it in the last 6 hours.
  ///
  /// In en, this message translates to:
  /// **'{state}. Not confirmed lately.'**
  String mapStateNotLately(String state);

  /// Page or row about a place on the map. When somebody made sure of it the last time.
  ///
  /// In en, this message translates to:
  /// **'Confirmed {time}'**
  String mapConfirmed(String time);

  /// Page or row about a place on the map. How far a danger area reaches.
  ///
  /// In en, this message translates to:
  /// **'{distance} around this point'**
  String mapReach(String distance);

  /// Page or row about a place on the map. When a danger area or blocked road ends.
  ///
  /// In en, this message translates to:
  /// **'Until {time}'**
  String mapUntil(String time);

  /// Page or row about a place on the map. Who says it.
  ///
  /// In en, this message translates to:
  /// **'From: {source}'**
  String mapSource(String source);

  /// Page or row about a place on the map. In an exercise.
  ///
  /// In en, this message translates to:
  /// **'Practice, not a real place'**
  String get mapPractice;

  /// Page or row about a place on the map. Only for people who build the app.
  ///
  /// In en, this message translates to:
  /// **'Example, not a real place'**
  String get mapExample;

  /// Page or row about a place on the map. Title, when it ended while the page was open.
  ///
  /// In en, this message translates to:
  /// **'This is not on the map any more'**
  String get mapGone;

  /// Page or row about a place on the map. Below "This is not on the map any more".
  ///
  /// In en, this message translates to:
  /// **'It ended, or somebody took it back.'**
  String get mapGoneNote;

  /// Page or row about a place on the map. Name of an emergency: what happened, and its code.
  ///
  /// In en, this message translates to:
  /// **'{kind}, {code}'**
  String mapEmergency(String kind, String code);

  /// Page or row about a place on the map. About an emergency.
  ///
  /// In en, this message translates to:
  /// **'Members put it at different places'**
  String get mapDiffer;

  /// Page or row about a place on the map. About an emergency.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person was sent here} other{{count} people were sent here}}'**
  String mapSent(int count);

  /// Page or row about a place on the map. Below how many people were sent there.
  ///
  /// In en, this message translates to:
  /// **'The map never shows where they are now.'**
  String get mapSentNote;

  /// Page or row about a place on the map. A button.
  ///
  /// In en, this message translates to:
  /// **'Open this emergency'**
  String get mapOpenEmergency;

  /// A button. It opens the map at this place.
  ///
  /// In en, this message translates to:
  /// **'Show on the map'**
  String get mapShow;

  /// A button. It opens the list of apps that can send a text.
  ///
  /// In en, this message translates to:
  /// **'Share this place'**
  String get mapShare;

  /// A button. It opens the list of apps that can send a text.
  ///
  /// In en, this message translates to:
  /// **'Share where I am'**
  String get mapShareHere;

  /// First line of a text that somebody sends, above the numbers of the place.
  ///
  /// In en, this message translates to:
  /// **'I was here at {time}'**
  String mapSharedHere(String time);

  /// First line of a text that somebody sends, above the numbers of the place. When it is only roughly known where they were.
  ///
  /// In en, this message translates to:
  /// **'I was here at {time}, within about {distance}'**
  String mapSharedHereRoughly(String time, String distance);

  /// Below the button for sharing a place.
  ///
  /// In en, this message translates to:
  /// **'Works without internet. The text opens the same point on another phone.'**
  String get mapShareNote;

  /// Page or row about a place on the map. Above the distance and the direction.
  ///
  /// In en, this message translates to:
  /// **'How to find it'**
  String get mapWayTitle;

  /// Page or row about a place on the map. Below the distance and the direction.
  ///
  /// In en, this message translates to:
  /// **'This is a straight line, not a road. Roads may be blocked.'**
  String get mapWayNote;

  /// Page or row about a place on the map. Instead of the distance and the direction.
  ///
  /// In en, this message translates to:
  /// **'Mark where you are to see distance and direction.'**
  String get mapWayUnknown;

  /// Page or row about a place on the map. When the marked point is the same place.
  ///
  /// In en, this message translates to:
  /// **'You are there'**
  String get mapHere;

  /// Page or row about a place on the map. Instead of the distance and the direction, when the person marked only roughly where they are.
  ///
  /// In en, this message translates to:
  /// **'Less than {distance} away'**
  String mapWayRough(String distance);

  /// Page or row about a place on the map. Below the distance, when the person marked only roughly where they are.
  ///
  /// In en, this message translates to:
  /// **'Mark more exactly where you are to see the direction.'**
  String get mapWayRoughNote;

  /// Page or row about a place on the map. Where the place is, seen from the person who holds the phone.
  ///
  /// In en, this message translates to:
  /// **'{side, select, ahead{Straight ahead} right{To your right} left{To your left} other{Behind you}}'**
  String compassTurn(String side);

  /// Page or row about a place on the map. Next to the arrow of the compass.
  ///
  /// In en, this message translates to:
  /// **'Hold the phone flat. The arrow points to the place.'**
  String get compassHow;

  /// Page or row about a place on the map. Next to the arrow, on a phone without a compass.
  ///
  /// In en, this message translates to:
  /// **'The arrow is right when the top of the phone points north.'**
  String get compassNorth;

  /// Page or row about a place on the map. Next to the arrow of the compass.
  ///
  /// In en, this message translates to:
  /// **'The compass is not exact now. Go away from metal.'**
  String get compassWeak;

  /// Page on which somebody chooses a point on the map. Its title.
  ///
  /// In en, this message translates to:
  /// **'Where are you?'**
  String get pinHere;

  /// Page on which somebody chooses a point on the map. When somebody marks where they are.
  ///
  /// In en, this message translates to:
  /// **'This mark stays on this phone, unless you share it. It is gone when you close the app.'**
  String get pinHereNote;

  /// Page on which somebody chooses a point on the map.
  ///
  /// In en, this message translates to:
  /// **'Move the map until the cross is on the right point.'**
  String get pinHow;

  /// Page on which somebody chooses a point on the map. A button. The phone measures its position, and the map goes there.
  ///
  /// In en, this message translates to:
  /// **'Find my position'**
  String get pinFind;

  /// Page on which somebody chooses a point on the map. Below the map. It depends on how large the map is shown.
  ///
  /// In en, this message translates to:
  /// **'Exact to about {distance}'**
  String pinExact(String distance);

  /// Page on which somebody chooses a point on the map. Below the map, when the map shows a large area.
  ///
  /// In en, this message translates to:
  /// **'Go closer to be more exact.'**
  String get pinCloser;

  /// Page on which somebody chooses a point on the map. A button.
  ///
  /// In en, this message translates to:
  /// **'Use this point'**
  String get pinUse;

  /// Page on which somebody chooses a point on the map. A button, for people who have the numbers of a place.
  ///
  /// In en, this message translates to:
  /// **'Type the numbers instead'**
  String get pinType;

  /// Page on which somebody chooses a point on the map. A button, after somebody marked where they are.
  ///
  /// In en, this message translates to:
  /// **'Remove my mark'**
  String get pinRemove;

  /// Page on which somebody chooses a point on the map. When no map is saved.
  ///
  /// In en, this message translates to:
  /// **'Without a saved map, you can type the numbers of a place.'**
  String get pinNoMap;

  /// Page for finding a position that somebody sent. Its title, and the button that opens it.
  ///
  /// In en, this message translates to:
  /// **'Find a position'**
  String get findTitle;

  /// Page for finding a position that somebody sent.
  ///
  /// In en, this message translates to:
  /// **'Paste what somebody sent you, or type two numbers.'**
  String get findNote;

  /// Page for finding a position that somebody sent. Name of the field.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get findLabel;

  /// Page for finding a position that somebody sent. Below the field.
  ///
  /// In en, this message translates to:
  /// **'Example: 9.01050, 38.76130'**
  String get findExample;

  /// Page for finding a position that somebody sent. Below the field.
  ///
  /// In en, this message translates to:
  /// **'This text has no position in it.'**
  String get findWrong;

  /// Page for finding a position that somebody sent. A button.
  ///
  /// In en, this message translates to:
  /// **'Find it'**
  String get findUse;

  /// Page for finding a position that somebody sent. Title, when somebody pressed a link to a position in another app.
  ///
  /// In en, this message translates to:
  /// **'A position from another app'**
  String get findShared;

  /// Page about an emergency. What members can say about it.
  ///
  /// In en, this message translates to:
  /// **'Point on the map'**
  String get questionPosition;

  /// Page about an emergency. A button that opens the map.
  ///
  /// In en, this message translates to:
  /// **'Choose on the map'**
  String get answerChoosePoint;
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
