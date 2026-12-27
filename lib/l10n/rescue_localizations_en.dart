// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'rescue_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class RescueLocalizationsEn extends RescueLocalizations {
  RescueLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get ok => 'OK';

  @override
  String get tryAgain => 'Try again';

  @override
  String get closePage => 'Close this page';

  @override
  String percent(int percent) {
    return '$percent %';
  }

  @override
  String timeToday(String time) {
    return 'Today, $time';
  }

  @override
  String timeOnDay(String date, String time) {
    return '$date, $time';
  }

  @override
  String get practiceTitle => 'Practice version';

  @override
  String get practiceNote =>
      'This is marked as an exercise, not as a real emergency.';

  @override
  String get myReports => 'My reports';

  @override
  String get readinessTitle => 'Is this phone ready?';

  @override
  String get readinessSubtitle =>
      'Check space, battery, internet, and permissions';

  @override
  String get navHome => 'Help';

  @override
  String get navSafety => 'Safety';

  @override
  String get navTasks => 'Tasks';

  @override
  String get navMap => 'Map';

  @override
  String get navAlerts => 'Alerts';

  @override
  String get navNetwork => 'Network';

  @override
  String get navMore => 'More';

  @override
  String get navTeams => 'Teams';

  @override
  String get navReports => 'Reports';

  @override
  String get roleChange => 'Change role';

  @override
  String get roleViewAs => 'View as';

  @override
  String get roleGuest => 'Guest reporter';

  @override
  String get roleGuestNote =>
      'Emergency reporting and safety instructions only.';

  @override
  String get roleCitizen => 'Citizen';

  @override
  String get roleCitizenNote => 'Report emergencies and follow public alerts.';

  @override
  String get roleVolunteer => 'Volunteer';

  @override
  String get roleVolunteerNote =>
      'Citizen tools with volunteer assistance context.';

  @override
  String get roleResponder => 'Responder';

  @override
  String get roleResponderNote => 'Tasks, map, alerts, and network.';

  @override
  String get roleCoordinator => 'Field coordinator';

  @override
  String get roleCoordinatorNote => 'Reports, map, teams, and alerts.';

  @override
  String get statusHint => 'check if this phone is ready';

  @override
  String get statusInternet => 'Internet works.';

  @override
  String get statusNoInternet => 'No internet.';

  @override
  String get statusInternetUnsure => 'The internet may not work.';

  @override
  String get statusInternetUnknown => 'Internet not checked yet.';

  @override
  String statusPhones(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count phones nearby.',
      one: '1 phone nearby.',
      zero: 'No phones nearby.',
    );
    return '$_temp0';
  }

  @override
  String statusWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reports wait on this phone.',
      one: '1 report waits on this phone.',
    );
    return '$_temp0';
  }

  @override
  String get statusCannotSave => 'This phone cannot save an SOS right now.';

  @override
  String get statusMissing => 'Older reports may be missing.';

  @override
  String get statusSpaceLow => 'This phone is almost full.';

  @override
  String get callFirst => 'Phone working? Call first.';

  @override
  String get serviceAmbulance => 'Ambulance';

  @override
  String get serviceFire => 'Fire';

  @override
  String get servicePolice => 'Police';

  @override
  String callNumber(String service, String number) {
    return 'Call $service, $number';
  }

  @override
  String callNotPossible(String number) {
    return 'This phone cannot open the dialler. Call $number from another phone.';
  }

  @override
  String numbersFor(String region) {
    return 'Numbers for $region';
  }

  @override
  String get numbersTitle => 'Emergency numbers';

  @override
  String numbersIntro(String region) {
    return 'These numbers are for $region. In other places they can be different.';
  }

  @override
  String get numberConfirmed => 'The service itself publishes this number.';

  @override
  String get numberNotConfirmed =>
      'The service itself has not confirmed this number.';

  @override
  String numberSource(String source) {
    return 'Source: $source';
  }

  @override
  String numberChecked(String date) {
    return 'Checked on $date';
  }

  @override
  String get numbersNoCall =>
      'The app never calls by itself. A saved SOS is not an answer from an authority.';

  @override
  String get reportSeen => 'Report what you see';

  @override
  String get reportInjury => 'Injury';

  @override
  String get reportOther => 'Other';

  @override
  String get sosNote => 'It is saved on this phone first.';

  @override
  String get sosNoteCannotSave =>
      'Saving may fail. Call an official emergency number if you can.';

  @override
  String get homeNoReplacement =>
      'RescueMesh does not replace the emergency services.';

  @override
  String get sosTitle => 'SOS';

  @override
  String get sosHold => 'Press and hold';

  @override
  String get sosKeepHolding => 'Keep holding to save SOS';

  @override
  String get sosTapAgain => 'Tap again to save SOS';

  @override
  String get sosTapOrHold => 'Tap or hold to save SOS';

  @override
  String get sosTapHint => 'save an SOS with a second tap';

  @override
  String get sosTapOnceHint => 'save an SOS';

  @override
  String get sosKeyHint => 'open the SOS field';

  @override
  String get sosHoldHint => 'save an SOS at once';

  @override
  String get sosNotNow => 'Not now';

  @override
  String get sosSaving => 'Saving your SOS';

  @override
  String get sosNotSaved => 'SOS not saved';

  @override
  String get sosSaved => 'SOS saved on this phone';

  @override
  String get sosActive => 'SOS is active';

  @override
  String get sosActiveNote =>
      'Nobody has confirmed it yet. Keep this phone on.';

  @override
  String get sosEnded => 'Your SOS has ended';

  @override
  String get sosEndedNote =>
      'Your message that you are safe is saved on this phone. It will follow your SOS.';

  @override
  String get sosChangeFailed => 'Your SOS did not change';

  @override
  String get sosChangeFailedNote =>
      'It is still saved on this phone. Try again.';

  @override
  String get safeQuestion => 'Are you safe now?';

  @override
  String get safeQuestionNote => 'This ends your SOS. You cannot undo it.';

  @override
  String get safeYes => 'Yes, I am safe';

  @override
  String get safeKeep => 'No, keep my SOS';

  @override
  String get sosCancelled => 'SOS cancelled';

  @override
  String get sosNothingStored =>
      'Nothing was stored. Call an emergency number, or try again.';

  @override
  String get sosCancellationFollows =>
      'Another phone may already have it. A signed cancellation is saved on this phone and will follow it.';

  @override
  String get sosRemoved =>
      'It was removed from this phone. No other phone has it.';

  @override
  String get sosCancel => 'Cancel SOS';

  @override
  String sosSecondsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'It may leave this phone in $count seconds.',
      one: 'It may leave this phone in 1 second.',
    );
    return '$_temp0';
  }

  @override
  String get sosDoNotWait => 'Do not wait';

  @override
  String get sosSaveNew => 'Save a new SOS';

  @override
  String get silentTitle => 'Silent mode';

  @override
  String get silentOffNote => 'No sound, dark screen.';

  @override
  String get silentOnNote => 'Calls and other apps can still make a sound.';

  @override
  String get questionWhat => 'What happened?';

  @override
  String get questionMove => 'Can you move?';

  @override
  String get questionPeople => 'How many people need help?';

  @override
  String get questionDanger => 'Is the danger still there?';

  @override
  String mobility(String answer) {
    String _temp0 = intl.Intl.selectLogic(answer, {
      'canMove': 'Yes',
      'canMoveHurt': 'Yes, but I am hurt',
      'cannotMoveHurt': 'No, I am hurt',
      'trapped': 'No, I am trapped',
      'other': 'Not known',
    });
    return '$_temp0';
  }

  @override
  String peopleOrMore(int count) {
    return '$count or more';
  }

  @override
  String questionNumber(int number, int total) {
    return 'Question $number of $total. Each answer is added to your SOS.';
  }

  @override
  String get questionSkip => 'Skip';

  @override
  String get questionSkipped => 'Not answered';

  @override
  String get questionsAgain => 'Change my answers';

  @override
  String get answerNotSaved => 'Your answer was not saved';

  @override
  String get answerNotSavedNote => 'Your SOS is still saved. Try again.';

  @override
  String get sosWhere => 'Where are you?';

  @override
  String get sosPlaceHelp =>
      'This version cannot read the position of your phone.';

  @override
  String get sosPlaceAdd => 'Add to my SOS';

  @override
  String get sosPlaceAdded => 'Added to your SOS';

  @override
  String get sosSays => 'What your SOS says';

  @override
  String get savedTitle => 'Report saved';

  @override
  String get savedHeading => 'Saved securely on this phone.';

  @override
  String get savedFollow =>
      'You can follow, correct, or cancel it under My reports.';

  @override
  String get reportTitle => 'Emergency report';

  @override
  String get reportLeave => 'Cancel';

  @override
  String reportStep(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get reportUnsaved => 'Not saved on this phone';

  @override
  String get reportUnsavedNote =>
      'The report could not be stored securely. Keep the app open, and call official emergency numbers if you can.';

  @override
  String get reportBack => 'Back';

  @override
  String get reportNext => 'Continue';

  @override
  String get reportEncrypting => 'Encrypting evidence';

  @override
  String get reportSave => 'Save report';

  @override
  String get typeHeading => 'Select the emergency';

  @override
  String get typeIntro =>
      'Choose the closest match. You can add details on the next screen.';

  @override
  String get typeUnfinished =>
      'This is the report you began earlier. Choose what happened.';

  @override
  String incidentType(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'medical': 'Medical emergency',
      'fire': 'Fire',
      'flood': 'Flood',
      'buildingCollapse': 'Building collapse',
      'violence': 'Violence or security threat',
      'missingOrTrapped': 'Missing or trapped person',
      'road': 'Road incident',
      'other': 'Other emergency',
    });
    return '$_temp0';
  }

  @override
  String get placeHeading => 'Where is it?';

  @override
  String get placeNoPosition => 'The phone does not add its position';

  @override
  String get placeNoPositionNote =>
      'This version cannot read it yet. Describe the place so that people can find it.';

  @override
  String get placeLabel => 'Place or landmark';

  @override
  String get placeExample => 'Example: Low crossing behind the school';

  @override
  String get placeHelp => 'Leave it empty if you do not know.';

  @override
  String get detailsHeading => 'Essential details';

  @override
  String get detailsIntro =>
      'Capture the minimum useful report first. Extra sharing choices stay available below.';

  @override
  String get detailsDescription => 'What happened?';

  @override
  String get detailsExample =>
      'Example: A minibus rolled over near the intersection.';

  @override
  String get detailsUrgency => 'How urgent is it?';

  @override
  String get urgencyLifeThreatening => 'Life-threatening';

  @override
  String get urgencyHigh => 'High urgency';

  @override
  String get urgencySoon => 'Needs help soon';

  @override
  String get urgencyInformation => 'Information only';

  @override
  String peopleAffectedCount(int count) {
    return 'People affected: $count';
  }

  @override
  String get peopleAffectedUnknown => 'People affected: not given';

  @override
  String get injuredOrTrapped => 'Someone is injured or trapped';

  @override
  String get accessibilityNeeds => 'Accessibility or medical needs';

  @override
  String get accessibilityExamples =>
      'Examples: wheelchair access, medication, child, elder.';

  @override
  String get immediateHazard => 'Immediate hazard nearby';

  @override
  String get hazardExamples =>
      'Examples: fire, flood water, unstable structure, violence.';

  @override
  String get detailsMore => 'Timestamp and visibility';

  @override
  String get detailsMoreNote => 'Optional controls for review before saving';

  @override
  String get detailsTime => 'Report timestamp';

  @override
  String detailsTimeNote(String time) {
    return 'Captured at $time';
  }

  @override
  String get detailsNow => 'Use current time';

  @override
  String get visibilityLabel => 'Visibility preference';

  @override
  String get visibilityResponders => 'Authorised responders only';

  @override
  String get visibilityRelay => 'Nearby relay devices';

  @override
  String get visibilityPublic => 'Public alert if approved';

  @override
  String get reviewHeading => 'Review and submit';

  @override
  String get reviewPrivacy => 'Privacy notice';

  @override
  String get reviewPrivacyNote =>
      'Your report is saved securely on this phone and shared only through authorised RescueMesh delivery paths.';

  @override
  String get reviewType => 'Incident type';

  @override
  String get reviewDescription => 'Description';

  @override
  String get reviewNoDescription => 'No description added';

  @override
  String get reviewUrgency => 'Urgency';

  @override
  String get reviewTime => 'Timestamp';

  @override
  String get place => 'Place';

  @override
  String get placeUnknown => 'Not known';

  @override
  String get peopleAffected => 'People affected';

  @override
  String reviewPeople(int count, String injured) {
    String _temp0 = intl.Intl.selectLogic(injured, {
      'true': 'yes',
      'other': 'no',
    });
    return '$count, injured or trapped: $_temp0';
  }

  @override
  String get reviewAccessibility => 'Accessibility needs';

  @override
  String get reviewHazard => 'Immediate hazard';

  @override
  String get reviewIdentity => 'Identity sharing';

  @override
  String get reviewIdentityNote =>
      'Share minimal identity until authorised help responds';

  @override
  String get reviewAttachments => 'Attachments';

  @override
  String get reviewNoAttachments => 'None';

  @override
  String get reviewVisibilityResponders =>
      'Share with authorised responders only';

  @override
  String get reviewVisibilityRelay => 'Share with nearby relay devices';

  @override
  String get reviewVisibilityPublic => 'Public safety alert if approved';

  @override
  String get evidenceHeading => 'Optional evidence';

  @override
  String get evidenceUnavailable => 'Evidence is unavailable';

  @override
  String get evidenceUnavailableNote =>
      'This phone cannot store files securely right now. Continue with the report details.';

  @override
  String get evidenceLater => 'Emergency details go first';

  @override
  String get evidenceLaterNote =>
      'You can continue without evidence. Files are encrypted on this phone, and wait until after the report details.';

  @override
  String evidenceAdded(int count, int max) {
    return 'Added to this report ($count of $max)';
  }

  @override
  String get evidenceAdd => 'Add evidence';

  @override
  String get evidenceTakePhoto => 'Take a photo';

  @override
  String get evidenceTakePhotoNote => 'Uses the camera';

  @override
  String get evidenceRecordVideo => 'Record a short video';

  @override
  String evidenceSeconds(int seconds) {
    return 'Up to $seconds seconds';
  }

  @override
  String get evidenceRecordVoice => 'Record a voice note';

  @override
  String evidenceMinutes(int minutes) {
    return 'Up to $minutes minutes';
  }

  @override
  String get evidenceChoosePhoto => 'Choose a photo';

  @override
  String evidenceUpTo(String size) {
    return 'Up to $size';
  }

  @override
  String get evidenceChooseVideo => 'Choose a video';

  @override
  String evidenceVideoUpTo(String size) {
    return 'Up to $size, or compressed to fit';
  }

  @override
  String get evidenceChooseAudio => 'Choose an audio file';

  @override
  String get evidenceChooseDocument => 'Choose a document';

  @override
  String evidenceDocumentUpTo(String size) {
    return 'PDF, text, Word, or spreadsheet up to $size';
  }

  @override
  String get evidenceEncrypting => 'Encrypting the file';

  @override
  String get evidenceEncryptingNote =>
      'It is not saved yet. Keep the app open.';

  @override
  String get evidenceNotAdded => 'Evidence was not added';

  @override
  String get evidenceFull => 'This report is full';

  @override
  String evidenceTooMany(int max) {
    return 'A report can have up to $max files. Remove one to add another.';
  }

  @override
  String get evidenceRecording => 'Recording voice note';

  @override
  String evidenceRecorded(String time, String limit) {
    return '$time of $limit';
  }

  @override
  String get evidenceStop => 'Stop and add';

  @override
  String get evidenceDiscard => 'Discard recording';

  @override
  String evidenceKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Photo',
      'video': 'Video',
      'voiceNote': 'Voice note',
      'audio': 'Audio file',
      'other': 'Document',
    });
    return '$_temp0';
  }

  @override
  String evidenceSummary(String kind, String size) {
    return '$kind, $size';
  }

  @override
  String evidenceStored(String summary) {
    return '$summary. Encrypted on this phone.';
  }

  @override
  String evidenceStoredSmaller(String summary) {
    return '$summary. Compressed copy encrypted on this phone. The original was too large to keep.';
  }

  @override
  String evidenceRemove(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Remove photo',
      'video': 'Remove video',
      'voiceNote': 'Remove voice note',
      'audio': 'Remove audio file',
      'other': 'Remove document',
    });
    return '$_temp0';
  }

  @override
  String evidenceRemoveQuestion(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Remove this photo?',
      'video': 'Remove this video?',
      'voiceNote': 'Remove this voice note?',
      'audio': 'Remove this audio file?',
      'other': 'Remove this document?',
    });
    return '$_temp0';
  }

  @override
  String get evidenceRemoveNote =>
      'It will be permanently deleted from RescueMesh on this phone.';

  @override
  String get evidenceKeep => 'Keep';

  @override
  String get evidenceRemoveConfirm => 'Remove';

  @override
  String get evidenceNoPermission =>
      'RescueMesh does not have permission to use this. Allow it in the phone settings, or continue without it.';

  @override
  String get evidenceCaptureFailed =>
      'Nothing was added. Try again, or continue without it.';

  @override
  String get evidenceUnsupported =>
      'This type of file cannot be added. Choose a different file.';

  @override
  String get evidenceEmpty =>
      'The file is empty, so it was not added. Try again.';

  @override
  String get evidenceTooLarge =>
      'The file is too large, so it was not added. Choose a smaller one.';

  @override
  String evidenceReportFull(String size) {
    return 'This report has reached its $size limit. Remove a file to add another.';
  }

  @override
  String get evidenceAppFull =>
      'RescueMesh has reached its storage limit on this phone. Remove evidence you no longer need.';

  @override
  String get evidencePhoneLow =>
      'This phone is almost full, so the file was not added. The space that is left is kept for an SOS and for reports without files. Free up space, or continue without it.';

  @override
  String get evidencePhoneFull =>
      'This phone is out of storage, so the file was not added. Free up space, or continue without it.';

  @override
  String get evidenceStorageFailed =>
      'The file could not be stored securely, so it was not added. Your report details are not affected.';

  @override
  String get stateDraft => 'Draft';

  @override
  String get stateDraftNote => 'It is not leaving this phone.';

  @override
  String get stateQueued => 'Saved on this phone';

  @override
  String get stateQueuedNote =>
      'Only this phone has it. This version cannot pass reports on yet. Call an official emergency number if you can.';

  @override
  String stateRelayed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count phones nearby are carrying it',
      one: '1 phone nearby is carrying it',
    );
    return '$_temp0';
  }

  @override
  String get stateRelayedNote =>
      'They try to pass it on. This does not mean that help knows about it.';

  @override
  String get stateUploaded => 'Uploaded by a phone with internet';

  @override
  String get stateUploadedNote =>
      'The coordination centre has not confirmed it yet.';

  @override
  String get stateReceived => 'Received by the coordination centre';

  @override
  String get stateReceivedNote => 'No coordinator has confirmed it yet.';

  @override
  String get stateAcknowledged => 'Seen by a coordinator';

  @override
  String get stateVerified => 'Checked and confirmed';

  @override
  String get stateNoPromise => 'This is not a promise that help is on the way.';

  @override
  String get stateFailed => 'Could not be passed on. Trying again.';

  @override
  String get stateFailedNote => 'It is still saved on this phone.';

  @override
  String get stateExpired => 'Too old to pass on';

  @override
  String get stateExpiredNote =>
      'Phones no longer pass it on. Save a new report if you still need help.';

  @override
  String get stateCancelled => 'Cancelled by you';

  @override
  String get stateCancelledNote => 'You withdrew it.';

  @override
  String get stateRejected => 'Refused';

  @override
  String get stateRejectedNote => 'It will not be handled.';

  @override
  String get relayPhone => 'This phone';

  @override
  String get relaySaved => 'Saved';

  @override
  String relayPhones(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count phones nearby',
      one: '1 phone nearby',
      zero: 'Phones nearby',
    );
    return '$_temp0';
  }

  @override
  String get relayCarrying => 'Carrying it for you';

  @override
  String get relayInternet => 'A phone with internet';

  @override
  String get relayUploaded => 'Uploaded for you';

  @override
  String get relayCentre => 'Coordination centre';

  @override
  String get relayReceived => 'Has received it';

  @override
  String get relayCoordinator => 'A coordinator';

  @override
  String get relaySeen => 'Has seen it';

  @override
  String get relayVerified => 'Checked and confirmed it';

  @override
  String get relayRefused => 'Refused it';

  @override
  String get relayNotYet => 'Not yet';

  @override
  String get missingRelay => 'Not passed on yet';

  @override
  String get refusalDuplicate => 'It was already reported.';

  @override
  String get refusalInformation => 'There was not enough information.';

  @override
  String get refusalArea => 'The place is outside the area they cover.';

  @override
  String get refusalOther => 'No reason was given.';

  @override
  String get failureConnection =>
      'The connection to the other phone was lost. That phone may still have it.';

  @override
  String get failureRefused => 'The other phone did not take it.';

  @override
  String get cancelMistake => 'It was a mistake';

  @override
  String get cancelSafe => 'I am safe now';

  @override
  String get cancelNotNeeded => 'Help is no longer needed';

  @override
  String get cancelDuplicate => 'I reported it twice';

  @override
  String get reportsLoading => 'Loading reports';

  @override
  String get reportsUnreadable => 'Your reports cannot be read right now';

  @override
  String get reportsUnreadableNote => 'What you saved is still on this phone.';

  @override
  String get reportsMissing => 'Older reports may be missing';

  @override
  String reportsMissingNote(String time) {
    return 'The storage of this phone was damaged. Everything that could still be read is listed here. If a report is missing and you still need help, save it again. Found: $time.';
  }

  @override
  String reportsOnlyHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reports are only on this phone',
      one: '1 report is only on this phone',
    );
    return '$_temp0';
  }

  @override
  String get reportsOnlyHereNote =>
      'This version cannot pass reports on yet. Call an official emergency number if you can.';

  @override
  String get reportsUnfinished => 'Unfinished report';

  @override
  String reportsChangedAt(String time) {
    return 'Changed: $time';
  }

  @override
  String reportsSavedAt(String time) {
    return 'Saved: $time';
  }

  @override
  String get reportsNone => 'SOS and reports that you save appear here.';

  @override
  String get reportPageTitle => 'Report';

  @override
  String get reportGone => 'This report is not on this phone any more.';

  @override
  String get reportWhere => 'Where it is';

  @override
  String get factCode => 'say this code';

  @override
  String get factBattery => 'battery';

  @override
  String get factPeople => 'people affected';

  @override
  String get reportHistory => 'What happened to it';

  @override
  String get reportContent => 'What it says';

  @override
  String get reportDescription => 'What happened';

  @override
  String get reportKind => 'Kind of emergency';

  @override
  String get reportNotDescribed => 'Not described';

  @override
  String get reportCorrectionBehind =>
      'Your correction has not come as far yet.';

  @override
  String get reportCancellationWaits =>
      'A signed cancellation is saved on this phone. It has not been passed on yet, so other phones may still show the report.';

  @override
  String get reportCorrect => 'Correct this report';

  @override
  String get reportCorrectSos => 'Correct this SOS';

  @override
  String get reportCancel => 'Cancel this report';

  @override
  String get reportCancelSos => 'Cancel this SOS';

  @override
  String get reportNotCancelled => 'It was not cancelled';

  @override
  String get reportNotCancelledNote => 'Nothing changed. Try again.';

  @override
  String get reportRemoved => 'Removed from this phone. No other phone has it.';

  @override
  String get reportDeleteQuestion => 'Delete this report?';

  @override
  String get reportDeleteSosQuestion => 'Delete this SOS?';

  @override
  String get reportDeleteNote =>
      'Only this phone has it. The report and its photos and recordings cannot be restored.';

  @override
  String get reportDeleteSosNote =>
      'Only this phone has it. It cannot be restored.';

  @override
  String get reportKeep => 'Keep it';

  @override
  String get reportDelete => 'Delete';

  @override
  String get reportCancelReason => 'Why do you cancel it?';

  @override
  String get reportCancelReasonNote =>
      'Another phone may already have it. A signed cancellation follows it. This cannot be undone.';

  @override
  String get reportDoNotCancel => 'Do not cancel it';

  @override
  String get timelineBegan => 'You began to write it';

  @override
  String get timelineCorrected => 'You corrected it';

  @override
  String get timelineAdded => 'You added something';

  @override
  String timelineReason(String reason) {
    return '$reason.';
  }

  @override
  String timelineChanged(String fields) {
    return 'Changed: $fields.';
  }

  @override
  String timelineAddedFields(String fields) {
    return 'Added: $fields.';
  }

  @override
  String get fieldPlace => 'place';

  @override
  String get fieldType => 'kind of emergency';

  @override
  String get fieldMobility => 'if you can move';

  @override
  String get fieldDescription => 'what happened';

  @override
  String get fieldPeople => 'people affected';

  @override
  String get fieldInjured => 'injured or trapped';

  @override
  String get fieldAccessibility => 'accessibility or medical needs';

  @override
  String get fieldHazard => 'hazard nearby';

  @override
  String get cancellationQueued =>
      'The cancellation has not been passed on yet.';

  @override
  String get cancellationNotNeeded =>
      'The cancellation was not needed any more.';

  @override
  String cancellationState(String state) {
    return 'The cancellation: $state';
  }

  @override
  String get correctionQueued => 'This change has not been passed on yet.';

  @override
  String get correctionNotNeeded => 'This change was not needed any more.';

  @override
  String correctionState(String state) {
    return 'This change: $state';
  }

  @override
  String get correctionTitle => 'Correct report';

  @override
  String get correctionSosTitle => 'Correct SOS';

  @override
  String get correctionIntro =>
      'Change only what is wrong or missing. What you saved before stays in the history.';

  @override
  String get correctionFewer => 'One fewer';

  @override
  String get correctionMore => 'One more';

  @override
  String get correctionSave => 'Save correction';

  @override
  String get correctionNotSaved => 'The correction was not saved';

  @override
  String get correctionNotSavedNote => 'The report did not change. Try again.';

  @override
  String get readinessChecking => 'Checking the phone';

  @override
  String get readinessUnknown => 'Not known';

  @override
  String get readinessSaving => 'Can this phone save an SOS?';

  @override
  String get readinessSpace => 'Is there enough space?';

  @override
  String get readinessBattery => 'Is there enough battery?';

  @override
  String get readinessWaiting => 'Is every report passed on?';

  @override
  String get readinessInternet => 'Is there internet?';

  @override
  String get readinessMicrophone => 'Can you record a voice note?';

  @override
  String get fixSpace => 'Free up space';

  @override
  String get fixBattery => 'Open battery saver';

  @override
  String get fixWaiting => 'Open my reports';

  @override
  String get fixInternet => 'Open internet settings';

  @override
  String get fixMicrophone => 'Open app permissions';

  @override
  String get fixFailed =>
      'This page did not open. Look for it in the settings.';

  @override
  String get readinessNoAnswer => 'This phone does not say.';

  @override
  String get readinessDamaged =>
      'The storage of this phone was damaged, so older reports may be missing. Look at My reports.';

  @override
  String get savingYes => 'It is stored encrypted on this phone.';

  @override
  String get savingNo =>
      'The protected storage does not open. Call an official emergency number if you need help.';

  @override
  String get waitingYes => 'No report is waiting on this phone.';

  @override
  String waitingNo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count reports are only on this phone. This version cannot pass reports on yet.',
      one:
          '1 report is only on this phone. This version cannot pass reports on yet.',
    );
    return '$_temp0';
  }

  @override
  String get internetYes => 'The phone can reach the internet.';

  @override
  String get internetNoAccess =>
      'The phone is on a network that does not reach the internet.';

  @override
  String get internetNo =>
      'The phone has no network. You can still save an SOS or a report.';

  @override
  String get microphoneYes => 'RescueMesh may use the microphone.';

  @override
  String get microphoneNo =>
      'RescueMesh may not use the microphone. Only voice notes need it.';

  @override
  String spaceFree(String size) {
    return '$size free.';
  }

  @override
  String get spaceRefused => 'Photos and videos may be refused.';

  @override
  String get spaceReserve => 'Some space is kept for an SOS.';

  @override
  String spaceFiles(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'RescueMesh keeps $count files with $size.',
      one: 'RescueMesh keeps 1 file with $size.',
    );
    return '$_temp0';
  }

  @override
  String get batteryCharging => 'Charging.';

  @override
  String batteryChargingAt(int percent) {
    return '$percent %, charging.';
  }

  @override
  String batteryYes(int percent) {
    return '$percent %.';
  }

  @override
  String batteryNo(int percent) {
    return '$percent %. Battery saver makes it last longer.';
  }

  @override
  String get phoneCannotSave => 'This phone cannot save an SOS right now';

  @override
  String get phoneCannotSaveNote =>
      'Call an official emergency number if you need help.';

  @override
  String get phoneNotChecked => 'Not everything could be checked';

  @override
  String get phoneReady => 'This phone is ready';

  @override
  String get phoneCanSave => 'You can save an SOS or a report.';

  @override
  String phoneThings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things to look at',
      one: '1 thing to look at',
    );
    return '$_temp0';
  }

  @override
  String get phoneCanStillSave => 'You can still save an SOS or a report.';

  @override
  String get nearbyPhones => 'Nearby phones';

  @override
  String get nearbyNone => 'No nearby phones';

  @override
  String get nearbyNote =>
      'Passing reports from phone to phone is not in this version yet. Reports stay on this phone.';

  @override
  String get diagnosticCreate => 'Create a diagnostic report';

  @override
  String get diagnosticTitle => 'Diagnostic report';

  @override
  String get diagnosticNotSent => 'Nothing is sent by itself';

  @override
  String get diagnosticNotSentNote =>
      'This is the whole report. It has no names, places, keys, or texts from your reports.';

  @override
  String get diagnosticShare => 'Share';

  @override
  String get diagnosticNoApp => 'There is no app to share with.';

  @override
  String get diagnosticSave => 'Save as file';

  @override
  String get diagnosticSaved => 'The report is saved as a file.';

  @override
  String get diagnosticFailed => 'That did not work. Nothing was saved.';

  @override
  String get safetyExercise => 'Controlled exercise guidance';

  @override
  String get safetyExerciseNote =>
      'Move away from immediate danger if you can do so safely. Call official emergency services when available.';

  @override
  String get safetyFlood => 'Flood water';

  @override
  String get safetyFloodNote =>
      'Avoid walking or driving through moving water. Move to higher ground and wait for verified instructions.';

  @override
  String get unlockTitle => 'Secure unlock';

  @override
  String get unlockHeading => 'Unlock RescueMesh';

  @override
  String get unlockIntro =>
      'Use your device screen lock or biometric unlock to reopen protected information.';

  @override
  String get unlockUse => 'Use device unlock';

  @override
  String get unlockGuest => 'Open guest emergency mode';

  @override
  String get accountTitle => 'Authentication';

  @override
  String get accountShell => 'Device registration shell';

  @override
  String get accountShellNote =>
      'Registration can be prepared offline, but organisation approval must be checked online before protected sync data is trusted.';

  @override
  String get accountDevice => 'Device identity';

  @override
  String get accountDevicePreparing => 'Preparing device identity';

  @override
  String get accountDevicePreparingNote =>
      'Generating a local device key in secure storage.';

  @override
  String accountKey(String id) {
    return 'Key $id';
  }

  @override
  String get accountReady => 'Ready';

  @override
  String get accountLock => 'Local app lock';

  @override
  String get accountLockNote =>
      'Protected reports and organisation data require device unlock.';

  @override
  String get accountLocked => 'Locked';

  @override
  String get accountUnlocked => 'Unlocked';

  @override
  String get accountGuestOnly => 'Guest emergency mode';

  @override
  String get accountUnlock => 'Unlock';

  @override
  String get accountLockNow => 'Lock';

  @override
  String get accountGuest => 'Guest mode';

  @override
  String get accountRegistration => 'Organisation registration';

  @override
  String get accountCode => 'Invitation code';

  @override
  String get accountPrepare => 'Prepare registration';

  @override
  String get accountExercise => 'Load exercise snapshot';

  @override
  String get accountOffline => 'Offline authorisation';

  @override
  String get offlineNone => 'No offline authorisation snapshot';

  @override
  String get offlineActive => 'Authorised for offline use';

  @override
  String get offlineGrace => 'Grace period active';

  @override
  String get offlineExpired => 'Authorisation expired';

  @override
  String get offlineRevoked => 'Authorisation revoked';

  @override
  String get offlineSignIn => 'Sign in online before protected sync.';

  @override
  String offlineValid(String end, String graceEnd) {
    return 'Valid until $end with grace until $graceEnd.';
  }

  @override
  String get accountStatus => 'Status';

  @override
  String get messageIdentity => 'Device identity ready for registration.';

  @override
  String get messageUnlocked => 'Protected organisation data unlocked.';

  @override
  String get messageUnlockFailed => 'Unlock was cancelled or failed.';

  @override
  String get messageGuest => 'Guest mode allows emergency reporting only.';

  @override
  String get messageCode => 'Invitation code is too short.';

  @override
  String get messageRegistration =>
      'Registration request saved. It still needs an online organisation check.';

  @override
  String get messageSnapshot =>
      'Offline authorisation snapshot saved with a 24 hour grace period.';

  @override
  String get messageLocked => 'Protected organisation data locked.';
}
