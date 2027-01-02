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
  String timeOnDay(String date, String time) {
    return '$date, $time';
  }

  @override
  String timeJustNow(String time) {
    return 'Just now ($time)';
  }

  @override
  String timeMinutesAgo(int count, String time) {
    return '$count min ago ($time)';
  }

  @override
  String timeHoursAgo(int count, String time) {
    return '$count h ago ($time)';
  }

  @override
  String timeDaysAgo(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0 ($time)';
  }

  @override
  String get timeNotKnown => 'Time not known';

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
  String get navMore => 'Menu';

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
  String sosActiveProven(String state) {
    return '$state. Keep this phone on.';
  }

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
  String get questionInjured => 'Is somebody hurt or trapped?';

  @override
  String get questionNeeds => 'Does somebody need extra help?';

  @override
  String get answerUnknown => 'I do not know';

  @override
  String get answerOptional =>
      'This is optional. Your answer is added to the report.';

  @override
  String get answerRequired => 'Tap an answer to go back to your report.';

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
  String get sosPlaceHelp => 'Words help when the position is not exact.';

  @override
  String get sosPlaceAdd => 'Add to my SOS';

  @override
  String get sosPlaceAdded => 'Added to your SOS';

  @override
  String get sosPositionTold => 'Your SOS says where you are';

  @override
  String get sosPositionNone => 'Your SOS gives no position';

  @override
  String get sosPositionNoneNote =>
      'You can still add one after the questions.';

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
  String get reportTitle => 'New report';

  @override
  String get reportLeave => 'Finish later';

  @override
  String get reportUnsaved => 'Not saved on this phone';

  @override
  String get reportUnsavedNote =>
      'The report could not be stored securely. Keep the app open, and call official emergency numbers if you can.';

  @override
  String get reportNext => 'Continue';

  @override
  String get reportDone => 'Done';

  @override
  String get reportEncrypting => 'Encrypting evidence';

  @override
  String get reportSave => 'Save report';

  @override
  String get typeHeading => 'What is happening?';

  @override
  String get typeNext => 'Next: where it is.';

  @override
  String incidentType(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'medical': 'Injury or illness',
      'fire': 'Fire',
      'flood': 'Flood',
      'buildingCollapse': 'Collapse or landslide',
      'violence': 'Violence or threat',
      'missingOrTrapped': 'Missing or trapped person',
      'road': 'Road crash',
      'powerOrGas': 'Power or gas',
      'other': 'Other emergency',
    });
    return '$_temp0';
  }

  @override
  String get typeOther => 'Something else';

  @override
  String get placeHeading => 'Where is it?';

  @override
  String get placeNoPositionNote =>
      'This version cannot read the position of your phone. Describe the place so that people can find it.';

  @override
  String get placeLabel => 'Place or landmark';

  @override
  String get placeExample => 'Example: Low crossing behind the school';

  @override
  String get placeDoNotKnow => 'I do not know where';

  @override
  String get placeWordsNote =>
      'Words also help, for example the floor or a shop nearby.';

  @override
  String get positionExact => 'Where I am, exactly';

  @override
  String get positionRoughly => 'Where I am, about 500 m';

  @override
  String get positionPin => 'A point on the map';

  @override
  String get positionNone => 'No position';

  @override
  String get positionHint => 'The phone measures only after you choose.';

  @override
  String get positionYours => 'Your position';

  @override
  String positionWithin(String distance) {
    return 'Within about $distance';
  }

  @override
  String get positionSearching => 'Finding your position…';

  @override
  String get positionSearchingNote => 'It is faster outside or at a window.';

  @override
  String get positionBetter => 'The phone still makes it more exact.';

  @override
  String get positionAgain => 'Measure again';

  @override
  String get positionNotFound => 'The phone did not find your position';

  @override
  String get positionNotFoundNote =>
      'Try again outside, or describe the place.';

  @override
  String get positionNotAllowed => 'The app may not find your position yet';

  @override
  String get positionNotAllowedNote => 'Android asks you first.';

  @override
  String get positionAllow => 'Allow it';

  @override
  String get positionBlocked =>
      'Android does not let the app find your position';

  @override
  String get positionBlockedNote =>
      'You can change that in the settings of the phone.';

  @override
  String get positionOff => 'Location is off on this phone';

  @override
  String get positionOffNote =>
      'Turn it on, so that the phone can find itself.';

  @override
  String get positionOpenSettings => 'Open location settings';

  @override
  String get positionMissing => 'This phone cannot measure its position';

  @override
  String get positionMissingNote =>
      'Choose a point on the map, or describe the place.';

  @override
  String get positionOnlyRough =>
      'Android gives this app only a rough position. Allow “Precise” for a better one.';

  @override
  String get positionNoneNote =>
      'Describe the place, so that people can find it.';

  @override
  String get positionFromGps => 'Measured with satellites';

  @override
  String get positionFromNetwork => 'Estimated from networks nearby';

  @override
  String get positionFromPin => 'Chosen on the map';

  @override
  String get detailsDescription => 'In your own words';

  @override
  String get questionSee => 'What do you see?';

  @override
  String get detailsExample =>
      'Example: A minibus rolled over near the intersection.';

  @override
  String get detailsUrgency => 'How urgent is it?';

  @override
  String urgency(String urgency) {
    String _temp0 = intl.Intl.selectLogic(urgency, {
      'lifeThreatening': 'Life-threatening',
      'high': 'High urgency',
      'soon': 'Needs help soon',
      'other': 'Information only',
    });
    return '$_temp0';
  }

  @override
  String peopleAffectedCount(int count) {
    return 'People affected: $count';
  }

  @override
  String get peopleAffectedUnknown => 'People affected: not given';

  @override
  String get accessibilityExamples =>
      'For example with walking, hearing, seeing, or medicine.';

  @override
  String get hazardExamples =>
      'For example fire, deep water, loose walls, or violence.';

  @override
  String get detailsNow => 'Use the time now';

  @override
  String get reviewHeading => 'Ready to save';

  @override
  String get reviewIntro =>
      'Save it now, or add more. You can also add it later.';

  @override
  String get reviewUnfinished =>
      'You began this report earlier. Check it, then save it.';

  @override
  String get reviewSaid => 'Your report says';

  @override
  String get reviewOpen => 'You can add';

  @override
  String get reviewAlso => 'It also has';

  @override
  String peopleNeedHelp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people need help',
      one: '1 person needs help',
    );
    return '$_temp0';
  }

  @override
  String peopleNeedHelpOrMore(int count) {
    return '$count or more people need help';
  }

  @override
  String get injuredYes => 'Somebody is hurt or trapped';

  @override
  String get injuredNo => 'Nobody is hurt or trapped';

  @override
  String get needsYes => 'Somebody needs extra help';

  @override
  String get needsNo => 'Nobody needs extra help';

  @override
  String get dangerYes => 'The danger is still there';

  @override
  String get dangerNo => 'The danger is over';

  @override
  String reviewFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos, recordings, or files',
      one: '1 photo, recording, or file',
    );
    return '$_temp0';
  }

  @override
  String get questionFiles => 'Do you have photos or recordings?';

  @override
  String get questionVisibility => 'Who may read it?';

  @override
  String visibility(String visibility) {
    String _temp0 = intl.Intl.selectLogic(visibility, {
      'relayDevices': 'Also people whose phones carry it',
      'publicIfApproved': 'Everybody, after a coordinator agrees',
      'other': 'Only the people who help',
    });
    return '$_temp0';
  }

  @override
  String get reviewTime => 'Time of the report';

  @override
  String get reviewIdentity => 'Your name is not in it';

  @override
  String get reviewIdentityNote =>
      'It has a code of this phone, and what you write.';

  @override
  String get evidenceHeading => 'Photos and recordings';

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
  String get travelQueuedNote =>
      'Only this phone has it. A phone nearby with RescueMesh can carry it. Call an official emergency number if you can.';

  @override
  String get onlineQueuedNote =>
      'Only this phone has it. It can go over the internet, or a phone nearby with RescueMesh can carry it. Call an official emergency number if you can.';

  @override
  String reportWaitsTurn(int count, String time) {
    return 'This phone may pass on $count reports in 24 hours. This one waits until $time. If somebody is in danger now, use SOS.';
  }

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
  String get relayReceived => 'Has received it. Signature checked.';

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
  String get failureServerSilent =>
      'The server of the coordination centre did not answer. It may still have it.';

  @override
  String get failureServerRefused =>
      'The server of the coordination centre did not take it.';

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
  String get travelOnlyHereNote =>
      'Phones nearby with RescueMesh can carry reports. Call an official emergency number if you can.';

  @override
  String get onlineOnlyHereNote =>
      'Reports can go over the internet, or phones nearby with RescueMesh can carry them. Call an official emergency number if you can.';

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
  String get alertsNone => 'There is no alert on this phone.';

  @override
  String get alertsNoneNote => 'This version cannot receive alerts yet.';

  @override
  String alertsChecked(String time) {
    return 'This phone asked for alerts: $time';
  }

  @override
  String get alertsNotChecked =>
      'This phone does not know all alerts yet. It needs internet for that.';

  @override
  String get alertsOnlyOpen =>
      'Alerts come only while this app is open and there is internet.';

  @override
  String get alertsActive => 'Alerts now';

  @override
  String alertsMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more alerts',
      one: '1 more alert',
    );
    return '$_temp0';
  }

  @override
  String get alertsPast => 'Not active any more';

  @override
  String get alertTitle => 'Alert';

  @override
  String get alertExample => 'Example, not a real alert';

  @override
  String get alertPractice => 'Practice, not a real alert';

  @override
  String alertSource(String source) {
    String _temp0 = intl.Intl.selectLogic(source, {
      'authority': 'Official.',
      'organisation': 'From an organisation.',
      'other': 'Passed on by a person.',
    });
    return '$_temp0';
  }

  @override
  String get alertSigned => 'Signature checked.';

  @override
  String get alertUnsigned => 'Signature not checked.';

  @override
  String get alertClaimed => 'Says it is official.';

  @override
  String alertWhere(String area, String time) {
    return '$area, until $time';
  }

  @override
  String get alertDoNow => 'Do this now';

  @override
  String get alertFrom => 'From';

  @override
  String get alertHappening => 'Happening';

  @override
  String alertUrgency(String urgency) {
    String _temp0 = intl.Intl.selectLogic(urgency, {
      'immediate': 'Now',
      'expected': 'Within the hour',
      'future': 'Later',
      'past': 'It is over',
      'other': 'Not known',
    });
    return '$_temp0';
  }

  @override
  String get alertSure => 'How sure';

  @override
  String alertCertainty(String certainty) {
    String _temp0 = intl.Intl.selectLogic(certainty, {
      'observed': 'It was seen',
      'likely': 'Likely',
      'possible': 'Possible',
      'unlikely': 'Not likely',
      'other': 'Not known',
    });
    return '$_temp0';
  }

  @override
  String get alertIssued => 'Issued';

  @override
  String get alertRead => 'I have read this';

  @override
  String get alertMap => 'Show safe places on the map';

  @override
  String alertReplaced(String time) {
    return 'Replaced by a newer alert: $time';
  }

  @override
  String alertEnded(String time) {
    return 'Ended: $time';
  }

  @override
  String get reportPageTitle => 'Report';

  @override
  String reportCode(String code) {
    return 'Code $code';
  }

  @override
  String get reportGone => 'This report is not on this phone any more.';

  @override
  String get reportWhere => 'Where your report is';

  @override
  String get reportWhereSos => 'Where your SOS is';

  @override
  String get factCode => 'say this code';

  @override
  String get factBattery => 'battery';

  @override
  String get factSpace => 'free space';

  @override
  String get reportHistory => 'What happened to it';

  @override
  String get reportContent => 'What it says';

  @override
  String get reportFilesNote =>
      'Photos and recordings leave after the text and need more time. A phone counts once it has the whole file. They wait while a phone has less than 20 % battery.';

  @override
  String get reportUnsaid => 'Not said yet';

  @override
  String get reportKind => 'Kind of emergency';

  @override
  String get reportCorrectionBehind =>
      'Your correction has not come as far yet.';

  @override
  String get reportCancellationWaits =>
      'A signed cancellation is saved on this phone. It has not been passed on yet, so other phones may still show the report.';

  @override
  String get reportCorrect => 'Correct it';

  @override
  String get reportAdd => 'Add information';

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
  String get fieldUrgency => 'urgency';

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
      'Change only what is wrong. What you saved before stays in the history.';

  @override
  String get additionIntro =>
      'Answer what you know now. You can leave out the rest.';

  @override
  String get correctionFewer => 'One fewer';

  @override
  String get correctionMore => 'One more';

  @override
  String get correctionSave => 'Save correction';

  @override
  String get additionSave => 'Add to my report';

  @override
  String get additionSaveSos => 'Add to my SOS';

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
  String get readinessPosition => 'Can an SOS say where you are?';

  @override
  String get positionYes => 'The app may find your position for it.';

  @override
  String get fixSpace => 'Free up space';

  @override
  String get fixBattery => 'Open battery saver';

  @override
  String get fixWaiting => 'Open my reports';

  @override
  String get fixInternet => 'Open internet settings';

  @override
  String get openPermissions => 'Open app permissions';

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
  String travelWaitingNo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count reports wait on this phone. Nobody has confirmed them yet.',
      one: '1 report waits on this phone. Nobody has confirmed it yet.',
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
  String get spaceRefused =>
      'New photos and videos may be refused. This phone takes no photos and recordings of other people now.';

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
    return '$percent %. Photos and recordings stay on this phone until it has 20 % or is charging. Battery saver makes it last longer.';
  }

  @override
  String batteryCritical(int percent) {
    return '$percent %. To save battery, this phone gives phones nearby only SOS and life-threatening reports now.';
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
  String get nearbyNote =>
      'Passing reports from phone to phone is not in this version yet. Reports stay on this phone.';

  @override
  String get travelNearbyNote =>
      'Phones close to each other can carry locked reports for each other.';

  @override
  String travelCarried(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This phone carries $count locked reports for other people.',
      one: 'This phone carries 1 locked report for somebody else.',
    );
    return '$_temp0';
  }

  @override
  String get serverTitle => 'Coordination centre over the internet';

  @override
  String get serverNotAsked =>
      'This phone hands reports over by itself when it has internet.';

  @override
  String serverAnswered(String time) {
    return 'Last answer: $time.';
  }

  @override
  String get serverSilent =>
      'It does not answer. Phones nearby can still carry reports.';

  @override
  String get serverNotBelieved =>
      'Something else answered. If the Wi-Fi network wants you to sign in, do that first.';

  @override
  String get serverRefused =>
      'It did not take the reports of this phone. Phones nearby can still carry them.';

  @override
  String serverNextTry(String time) {
    return 'This phone tries again by itself. Next try: $time.';
  }

  @override
  String get nearbyAsk => 'Allow finding phones nearby?';

  @override
  String get nearbyAskNote =>
      'Without internet, phones close to each other can pass reports on, by Bluetooth and Wi-Fi. Android asks you to allow this.';

  @override
  String get nearbyContinue => 'Continue';

  @override
  String get nearbyBlocked => 'Android does not ask again';

  @override
  String get nearbyBlockedNote =>
      'To allow finding phones nearby, open the permissions of this app.';

  @override
  String get nearbyBluetooth => 'Bluetooth is off';

  @override
  String get nearbyBluetoothNote =>
      'Phones nearby find each other by Bluetooth.';

  @override
  String get nearbyBluetoothOn => 'Turn on Bluetooth';

  @override
  String get nearbyMissing => 'This phone cannot find phones nearby';

  @override
  String get nearbyMissingNote =>
      'It needs Bluetooth and an up-to-date version of Google Play services.';

  @override
  String get nearbyStarting => 'Starting the search';

  @override
  String get nearbyLooking => 'Looking for phones nearby';

  @override
  String get nearbyLookingNote =>
      'It finds phones that have RescueMesh open and allow this too. If a phone next to you does not appear within a minute, turn Bluetooth off and on, on both phones.';

  @override
  String nearbyConnected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count phones nearby',
      one: '1 phone nearby',
    );
    return '$_temp0';
  }

  @override
  String get nearbyConnectedNote =>
      'Connected without internet. The connection is encrypted. To be sure who is there, compare the numbers.';

  @override
  String nearbyWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more phones were found and are not connected yet.',
      one: '1 more phone was found and is not connected yet.',
    );
    return '$_temp0';
  }

  @override
  String get nearbyPhone => 'Phone';

  @override
  String nearbyNumber(String number) {
    return 'Number $number';
  }

  @override
  String get nearbyCompared => 'You compared the numbers';

  @override
  String get nearbyNotCompared => 'Numbers not compared yet';

  @override
  String get nearbyBatteryLow => 'Its battery is low';

  @override
  String get nearbyBatteryCritical => 'Its battery is almost empty';

  @override
  String get nearbySpaceLow => 'Its storage is almost full';

  @override
  String get nearbyTurnedAway => 'Turned away';

  @override
  String nearbySeenAt(String time) {
    return 'Last connected: $time';
  }

  @override
  String get nearbyKnown => 'Phones you compared';

  @override
  String get nearbyRefused => 'A phone was turned away';

  @override
  String get nearbyRefusedVersion =>
      'It has another version of RescueMesh. Update the app on both phones.';

  @override
  String get nearbyRefusedProof =>
      'It could not prove which phone it is, or somebody disturbed the connection.';

  @override
  String get nearbyRefusedBlocked => 'You turned it away before.';

  @override
  String get nearbyRefusedSilent =>
      'It did not answer in time. The app tries again by itself.';

  @override
  String get nearbyRefusedFailed =>
      'This phone could not protect the connection. The app tries again by itself.';

  @override
  String get nearbyEncrypted => 'What the phones say is encrypted';

  @override
  String get nearbyEncryptedNote =>
      'Other phones nearby cannot read along. Only comparing the numbers shows that no phone is in between. Independent experts have not checked this protection yet.';

  @override
  String compareTitle(String code) {
    return 'Phone $code';
  }

  @override
  String get compareGo => 'Go to the person with the other phone.';

  @override
  String get compareOpen => 'Open the page “Nearby phones” there.';

  @override
  String get compareLook => 'Look for this number there:';

  @override
  String get compareSame => 'The same number is there';

  @override
  String get compareDifferent => 'The number is not there';

  @override
  String get compareWhy =>
      'If it is there, nobody is between your phones, and this phone recognises the other one again. If it is not there, this phone turns the other one away.';

  @override
  String get compareKnown => 'You know this phone';

  @override
  String compareKnownNote(String time) {
    return 'The numbers were the same: $time. This does not tell who uses the phone now.';
  }

  @override
  String get compareAway => 'This phone is turned away';

  @override
  String get compareAwayNote =>
      'The number was not on the other phone. Somebody may have been between your phones. They do not connect any more.';

  @override
  String get compareRevoked => 'An organisation blocked this phone';

  @override
  String get compareRevokedNote =>
      'Its SOS and reports still count. Do not trust it with anything else.';

  @override
  String get compareGone => 'This phone is not connected';

  @override
  String get compareGoneNote =>
      'When it is connected again, there is a new number to compare.';

  @override
  String get compareForget => 'Forget this phone';

  @override
  String get compareAllow => 'Allow it again';

  @override
  String get compareNotKept => 'Your answer was not kept. Try again.';

  @override
  String get compareSays => 'What the other phone says';

  @override
  String get levelEnough => 'Enough';

  @override
  String get levelLow => 'Low';

  @override
  String get levelCritical => 'Almost none';

  @override
  String get levelUnknown => 'Not known';

  @override
  String get nearbyFailed => 'The search did not start';

  @override
  String nearbyFailedNote(int problem) {
    return 'The app tries again by itself. If that does not help, turn Bluetooth off and on. Problem number $problem.';
  }

  @override
  String get nearbyFailedLocation =>
      'Location must also be on for this phone to find others.';

  @override
  String get nearbyOff => 'The search is off';

  @override
  String get nearbyOffNote =>
      'This phone does not look for phones nearby, and they cannot find it.';

  @override
  String get nearbyTurnOn => 'Turn the search on';

  @override
  String get nearbyTurnOff => 'Turn the search off';

  @override
  String get nearbyWithout => 'SOS and reports work without it';

  @override
  String get nearbyWithoutNote => 'They are saved on this phone either way.';

  @override
  String get nearbyLocation => 'Android calls it “location”';

  @override
  String get nearbyLocationNote =>
      'The search does not use it to find out where you are. If Android offers “Precise”, choose it.';

  @override
  String get nearbyStays => 'Reports stay on this phone';

  @override
  String get nearbyStaysNote => 'This version cannot pass reports on yet.';

  @override
  String get travelLocked => 'Reports are locked before they leave';

  @override
  String get travelLockedNote =>
      'Other phones can carry them, but cannot read them. They see only whether it is an SOS or a report, when it was written, how urgent it is, by which phone, and how large its photos and recordings are.';

  @override
  String get travelPractice => 'No rescue team gets these reports';

  @override
  String get travelPracticeNote =>
      'This is a practice version. Only a test centre can open them.';

  @override
  String get nearbyWhen => 'It works while the app is open';

  @override
  String get nearbyWhenNote =>
      'During an SOS it also goes on with the screen off. That needs more battery.';

  @override
  String get nearbySeen => 'Phones close by can notice it';

  @override
  String get nearbySeenNote =>
      'They see that somebody uses RescueMesh here, not who. A phone that was connected can recognise this phone again, and knows whether its battery or space is low. If you hide, you can turn the search off.';

  @override
  String get nearbyGoogle => 'Google does the radio work';

  @override
  String get nearbyGoogleNote =>
      'Google may learn which app and phone use it, in which country, and how well it works, but not your reports. You can switch that off in the phone settings: Google, “Usage & diagnostics”.';

  @override
  String get nearbyNoticeKind => 'Search during an SOS';

  @override
  String get nearbyNoticeTitle => 'Your SOS is active';

  @override
  String get nearbyNoticeText =>
      'Looks for phones nearby while Bluetooth is on. This version cannot pass the SOS on yet.';

  @override
  String get travelNoticeText =>
      'Looks for phones nearby that can carry the SOS, while Bluetooth is on.';

  @override
  String get onlineNoticeText =>
      'Tries the internet, and looks for phones nearby that can carry the SOS while Bluetooth is on.';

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
  String get menuLanguage => 'Language';

  @override
  String get menuLanguageName => 'English';

  @override
  String get menuLanguageNote =>
      'Amharic and Afaan Oromo follow after native speakers have approved every text.';

  @override
  String get menuDisplay => 'Display';

  @override
  String get menuDisplayLight => 'Light';

  @override
  String get menuDisplayDark => 'Dark';

  @override
  String get menuDisplayPhone => 'Like the phone';

  @override
  String get menuHand => 'Hand for the SOS key';

  @override
  String get menuHandLeft => 'Left';

  @override
  String get menuHandRight => 'Right';

  @override
  String get menuNotKept => 'Your choice was not kept';

  @override
  String get menuNotKeptNote => 'It is lost when the app closes.';

  @override
  String get menuAccess => 'Access for organisations';

  @override
  String get menuAccessNote =>
      'For people with an invitation. An SOS or a report needs none.';

  @override
  String get menuAlertsNote => 'Warnings from authorities and organisations';

  @override
  String get privacyTitle => 'What this phone keeps';

  @override
  String get privacySubtitle =>
      'Who can read your reports, and when they are deleted';

  @override
  String get privacyEncrypted => 'Stored encrypted';

  @override
  String get privacyEncryptedNote =>
      'SOS, reports, photos, and recordings on this phone can only be read with this app.';

  @override
  String get privacyOnlyHere => 'Only on this phone';

  @override
  String get privacyOnlyHereNote =>
      'This version cannot pass reports on yet. A diagnostic report leaves only when you share it.';

  @override
  String get travelPrivacy => 'Locked copies can leave this phone';

  @override
  String get travelPrivacyNote =>
      'Phones nearby can carry your reports with their photos and recordings. Only the coordination centre can open them. A photo that could not be made smaller can also contain the place where it was taken. A diagnostic report leaves only when you share it.';

  @override
  String get onlinePrivacy => 'Over the internet';

  @override
  String get onlinePrivacyNote =>
      'This phone hands reports to the server of the coordination centre, your own and those of others. The server sees when each one was written, by which phone, how urgent it is, and the internet address of the phone that brought it. Photos and recordings do not go this way yet.';

  @override
  String get travelOthers => 'Reports of other people';

  @override
  String get travelOthersNote =>
      'This phone can carry them, also photos and recordings, with up to 200 MB. Nobody can read them here, and they are deleted after 72 hours.';

  @override
  String get privacyAlerts => 'Asking for alerts';

  @override
  String get privacyAlertsNote =>
      'While this app is open, the phone asks for alerts and numbers. The server sees its internet address, but not who you are.';

  @override
  String get privacyMaps => 'Loading maps';

  @override
  String get privacyMapsNote =>
      'The server sees the internet address of this phone and which map it loads, but not who you are.';

  @override
  String get privacyLock => 'Use a screen lock';

  @override
  String get privacyLockNote =>
      'Whoever unlocks this phone can read, correct, and cancel your reports.';

  @override
  String get privacyName => 'No name, no phone number';

  @override
  String get privacyNameNote =>
      'A report has a code of this phone, and what you write. An SOS also has the battery level.';

  @override
  String get privacyAccount => 'Your account';

  @override
  String get privacyAccountNote =>
      'If you sign in, this phone and the server keep your e-mail address, your organisations, and the name of this phone. The server also sees which reports are yours, and when this phone was online. It can read how long you can help, and what you say about an emergency as a member. Signing out deletes this only from the phone.';

  @override
  String get privacyPosition => 'Your position';

  @override
  String get privacyPositionNote =>
      'The phone measures it only when you ask for it, or after an SOS. It stops by itself.';

  @override
  String get sosPositionTitle => 'Position in an SOS';

  @override
  String get sosPositionIntro =>
      'Your position helps people to find you. Choose now what an SOS says about it.';

  @override
  String get sosPositionExact => 'Exactly where I am';

  @override
  String get sosPositionRoughly => 'Only the area, about 500 m';

  @override
  String get sosPositionNever => 'Nothing';

  @override
  String get sosPositionHow =>
      'An SOS first takes the last place that the phone knows. Then the phone measures for up to two minutes, while the app is open.';

  @override
  String sosPositionNow(String choice) {
    return 'In an SOS: $choice';
  }

  @override
  String get privacyDeleted => 'Deleted by itself';

  @override
  String privacyDeletedDraft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'An unfinished report after $count days.',
      one: 'An unfinished report after 1 day.',
    );
    return '$_temp0';
  }

  @override
  String privacyDeletedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Photos and recordings of a cancelled report after $count days.',
      one: 'Photos and recordings of a cancelled report after 1 day.',
    );
    return '$_temp0';
  }

  @override
  String get accountGuest => 'An SOS needs no account';

  @override
  String get accountGuestNote =>
      'Everybody can send an SOS or a report. Sign in only if you help an organisation. The server can then see which reports are yours.';

  @override
  String get accountHasPassword => 'I have an account';

  @override
  String get accountHasCode => 'I have an invitation';

  @override
  String get accountCode => 'Invitation code';

  @override
  String get accountCodeNote =>
      'Your organisation gives it to you. It works once.';

  @override
  String get accountEmail => 'E-mail address';

  @override
  String get accountEmailNote => 'The one that your organisation invited.';

  @override
  String get accountPassword => 'Password';

  @override
  String get accountPasswordNote =>
      'At least 12 characters. A few words that you remember are good. If you have an account already, use its password.';

  @override
  String get accountShowPassword => 'Show password';

  @override
  String get accountHidePassword => 'Hide password';

  @override
  String get accountPhoneName => 'Name of this phone';

  @override
  String get accountPhoneNameNote =>
      'So that you recognise it in the list of your phones.';

  @override
  String get accountPhoneDefault => 'My phone';

  @override
  String get accountIncomplete => 'Fill in every field first.';

  @override
  String get accountSignIn => 'Sign in';

  @override
  String get accountJoin => 'Use the invitation';

  @override
  String get accountWorking => 'Asking the server';

  @override
  String get accountBlockedTitle => 'This phone was blocked';

  @override
  String get accountBlockedNote =>
      'It gets nothing more from organisations. SOS and reports work as without an account.';

  @override
  String get accountLocked => 'Locked';

  @override
  String get accountLockedNote =>
      'Unlock it like your phone to see your organisations and phones.';

  @override
  String get accountNotUnlocked => 'It was not unlocked';

  @override
  String get accountNoScreenLock => 'This phone has no screen lock';

  @override
  String get accountNoScreenLockNote =>
      'First set a code, a pattern or a fingerprint in the settings of the phone. Otherwise everybody who holds it could see what your organisation shares.';

  @override
  String get accountUnlock => 'Unlock';

  @override
  String get accountUnlockReason => 'To see your organisations and phones';

  @override
  String get accountSignedIn => 'Signed in on this phone';

  @override
  String get offlineActive => 'Works without internet';

  @override
  String offlineActiveNote(String time) {
    return 'Until $time. With internet, that time moves on by itself.';
  }

  @override
  String get offlineGrace => 'Needs internet soon';

  @override
  String offlineGraceNote(String time) {
    return 'What your organisations share is locked from $time, unless the phone gets internet before.';
  }

  @override
  String get offlineExpired => 'Needs internet now';

  @override
  String get offlineExpiredNote =>
      'What your organisations share is locked until then. An SOS and your own reports still work.';

  @override
  String get accountOrganisations => 'Organisations';

  @override
  String get roleAdministrator => 'Administrator';

  @override
  String get accountNoOrganisation => 'You belong to no organisation';

  @override
  String get accountNoOrganisationNote =>
      'Ask yours for a new invitation. To use it, sign out here first.';

  @override
  String get accountPhones => 'Your phones';

  @override
  String get accountPhonesLoading => 'Asking the server for the list';

  @override
  String get accountPhonesMissing => 'The list of your phones is missing';

  @override
  String get accountThisPhone => 'This phone';

  @override
  String get accountPhoneSignedOut => 'Signed out';

  @override
  String get accountPhoneBlocked => 'Blocked';

  @override
  String accountSeen(String time) {
    return 'Last online $time';
  }

  @override
  String accountBlock(String name) {
    return 'Block “$name”';
  }

  @override
  String accountBlockAsk(String name) {
    return 'Block “$name”?';
  }

  @override
  String get accountBlockNote =>
      'The server gives it nothing more, and takes no reports that were written on it. You cannot undo this. Phones nearby do not know it yet.';

  @override
  String get accountBlockLost => 'Yes, I lost it';

  @override
  String get accountBlockStolen => 'Yes, it was stolen';

  @override
  String get accountBlockReplaced => 'Yes, I use another one now';

  @override
  String get accountBlockNot => 'Do not block it';

  @override
  String get accountBlockNow => 'Block it';

  @override
  String get accountPasswordAgain => 'Type your password again';

  @override
  String get accountPasswordAgainNote =>
      'So that nobody else can block your phones.';

  @override
  String accountPhoneIsBlocked(String name) {
    return '“$name” is blocked';
  }

  @override
  String get accountPhoneIsBlockedNote =>
      'The server gives it nothing more from now on.';

  @override
  String get accountSignOut => 'Sign out';

  @override
  String get accountSignOutAsk => 'Sign out on this phone?';

  @override
  String get accountSignOutNote =>
      'Your reports stay on this phone. To come back you need internet and your password.';

  @override
  String get accountSignOutWaiting =>
      'Something still waits for your organisation. It goes out only if you sign in here again within 3 days.';

  @override
  String get accountStay => 'Stay signed in';

  @override
  String get accountSignedOutAlone => 'Signed out here';

  @override
  String get accountSignedOutAloneNote =>
      'The server could not be told, so this phone stays in the list of your phones. You can block it there.';

  @override
  String get accountSignInNeeded => 'Sign in again';

  @override
  String get accountSignInNeededNote =>
      'The server asks again after 90 days, or when this phone was not online for 30 days.';

  @override
  String get accountNoAnswer => 'The server did not answer';

  @override
  String get accountNoAnswerNote => 'Try again when there is internet.';

  @override
  String get accountNotBelieved => 'Something else answered';

  @override
  String get accountNotBelievedNote =>
      'Some Wi-Fi networks ask you to sign in with them first. Try another connection.';

  @override
  String get accountWrong => 'E-mail address or password is wrong';

  @override
  String get accountWrongNote =>
      'Look at the password with the eye in the field, and try again.';

  @override
  String get accountWrongCode => 'This invitation does not work';

  @override
  String get accountWrongCodeNote =>
      'Check the code and the e-mail address. A code works once, for seven days. Your organisation can give you a new one.';

  @override
  String get accountWeakPassword => 'This password is easy to guess';

  @override
  String get accountWeakPasswordNote =>
      'Take 12 characters or more, without your name. A few words that you remember are good.';

  @override
  String get accountTooMany => 'You have 10 phones already';

  @override
  String get accountTooManyNote =>
      'Sign out on one of them, or block one that you do not use any more.';

  @override
  String get accountBusy => 'Too many tries';

  @override
  String accountBusyNote(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Try again in $minutes minutes.',
      one: 'Try again in a minute.',
    );
    return '$_temp0';
  }

  @override
  String get accountReady => 'Your account is ready';

  @override
  String get accountReadyNote =>
      'Only this phone is missing. Sign in with your e-mail address and password.';

  @override
  String get accountRefused => 'The server said no';

  @override
  String get accountRefusedNote => 'Try again later, or ask your organisation.';

  @override
  String get syncTitle => 'Sending and updates';

  @override
  String get syncTitleNote =>
      'What waits on this phone, and when it was last updated';

  @override
  String get tasksYours => 'Your tasks';

  @override
  String taskFrom(String organisation, String time) {
    return '$organisation, $time';
  }

  @override
  String get tasksNoAnswer =>
      'You cannot answer a task in this app yet. Tell your organisation in another way.';

  @override
  String get incidentsTitle => 'Emergencies';

  @override
  String get incidentsNote => 'What members know, and where they disagree';

  @override
  String get incidentsNone => 'No emergency here';

  @override
  String get incidentsNoneNote =>
      'You see one when your organisation gives you a task for it.';

  @override
  String get incidentsNoneLeads =>
      'You see one when a member says something about it.';

  @override
  String get incidentName => 'Emergency';

  @override
  String incidentTitle(String code) {
    return 'Emergency $code';
  }

  @override
  String incidentOpenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions are open',
      one: '1 question is open',
    );
    return '$_temp0';
  }

  @override
  String get incidentGone => 'You do not see this emergency any more';

  @override
  String get incidentGoneNote =>
      'Your task for it is over, or your area changed.';

  @override
  String get incidentTask => 'Your task';

  @override
  String get incidentDiffer => 'Members say different things';

  @override
  String get incidentDifferNote => 'A coordinator decides which answer counts.';

  @override
  String get incidentDecide => 'Decide';

  @override
  String get incidentAnswerToo => 'Say what you know';

  @override
  String get incidentKnown => 'What is known';

  @override
  String get incidentNobody => 'Nobody said it yet.';

  @override
  String get incidentNotes => 'Notes';

  @override
  String get incidentNoNotes => 'Nobody wrote a note yet.';

  @override
  String get incidentAddNote => 'Write a note';

  @override
  String get incidentAll => 'Everything that was said';

  @override
  String get incidentAllNote => 'Also answers that do not count any more';

  @override
  String get incidentRefused => 'Something you said does not count';

  @override
  String get incidentRefusedNote =>
      'See why, and say it again if it is still true.';

  @override
  String get incidentDecision => 'Decision of a coordinator';

  @override
  String incidentSaid(String question, String answer) {
    return '$question $answer';
  }

  @override
  String incidentSaidAbout(String label, String answer) {
    return '$label: $answer';
  }

  @override
  String incidentBy(String member, String time) {
    return '$member, $time';
  }

  @override
  String get memberYou => 'You';

  @override
  String memberOther(String code) {
    return 'Member $code';
  }

  @override
  String get answerNote => 'Earlier answers stay readable.';

  @override
  String get answerNoteDiffer =>
      'Your answer stands next to the others. A coordinator decides.';

  @override
  String get answerNoteDecide =>
      'Your answer counts for everybody. The others stay readable.';

  @override
  String get answerPeople => 'Number of people';

  @override
  String answerPeopleWrong(int most) {
    return 'Write a number from 0 to $most.';
  }

  @override
  String get answerSave => 'Save answer';

  @override
  String get answerDecide => 'Save decision';

  @override
  String get noteQuestion => 'What should the others know?';

  @override
  String get noteReaders =>
      'Members with a task for this emergency can read it, and so can whoever runs the server. Write no names.';

  @override
  String get noteSave => 'Save note';

  @override
  String get changesOpen => 'What you said about emergencies';

  @override
  String get syncNow => 'Update now';

  @override
  String get syncStop => 'Stop';

  @override
  String get syncBusy => 'Updating now';

  @override
  String get syncBusyNote =>
      'You can close this page. What you said stays on this phone until the server confirms it.';

  @override
  String get syncDone => 'Up to date';

  @override
  String syncDoneNote(String time) {
    return 'Last update: $time.';
  }

  @override
  String get syncMore => 'There is more to fetch';

  @override
  String get syncMoreNote =>
      'The rest comes by itself on Wi-Fi. Or press “Update now” again.';

  @override
  String get syncNever => 'No update yet';

  @override
  String get syncNeverNote =>
      'This phone updates by itself when there is internet.';

  @override
  String get syncWaiting => 'Something still waits here';

  @override
  String get syncWaitingNote =>
      'It goes out by itself when there is internet, also when the app is closed.';

  @override
  String get syncNoInternet => 'No internet';

  @override
  String get syncNoInternetNote =>
      'Nothing is lost. This phone tries again by itself as soon as there is internet. You can look for a place with a better signal.';

  @override
  String get syncSilent => 'The server did not answer';

  @override
  String syncSilentNote(String time) {
    return 'Nothing is lost. This phone tries again by itself: $time. Or press “Update now”.';
  }

  @override
  String get syncNotBelieved => 'Something else answered';

  @override
  String syncNotBelievedNote(String time) {
    return 'This phone tries again by itself: $time. If the Wi-Fi network wants you to sign in, do that first.';
  }

  @override
  String get syncRefused => 'The server said no';

  @override
  String syncRefusedNote(String time) {
    return 'This phone tries again by itself: $time. If it stays like this, look for an update of this app.';
  }

  @override
  String get syncSignIn => 'Sign in again';

  @override
  String get syncSignInNote =>
      'What you said waits on this phone. It goes out after you sign in on the page before this one.';

  @override
  String get syncCrowded => 'The server has too much to do';

  @override
  String syncCrowdedNote(String time) {
    return 'This phone goes on by itself: $time. You need not do anything.';
  }

  @override
  String get syncStorage => 'This phone could not save it';

  @override
  String get syncStorageNote =>
      'It may be full. Delete something that you do not need, then try again.';

  @override
  String get availabilityTitle => 'Can you help?';

  @override
  String get availabilityUnknown => 'You have not said it yet.';

  @override
  String availabilityUntil(String time) {
    return 'You said: I can help until $time.';
  }

  @override
  String get availabilityOver => 'The time that you said is over.';

  @override
  String get availabilityNo => 'You said: I cannot help now.';

  @override
  String get availabilityChange => 'Say how long';

  @override
  String availabilityAsk(String organisation) {
    return 'How long can you help $organisation?';
  }

  @override
  String get availabilityAskNote =>
      'It counts from now and ends by itself. You can change it at any time.';

  @override
  String availabilityHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String get availabilityNotNow => 'I cannot help now';

  @override
  String get availabilityKeep => 'Change nothing';

  @override
  String get commandOnlyHere => 'Only on this phone';

  @override
  String get commandOnlyHereNote =>
      'It goes out by itself when there is internet.';

  @override
  String get commandOpen => 'Not confirmed yet';

  @override
  String get commandOpenNote =>
      'The server may have it. This phone sends it again until the server confirms it.';

  @override
  String get commandReceived => 'The server has it';

  @override
  String commandReceivedNote(String time) {
    return 'Confirmed: $time.';
  }

  @override
  String get commandNotKnown => 'The server cannot take it yet';

  @override
  String get commandNotKnownNote =>
      'This phone tries again tomorrow. You need not do anything.';

  @override
  String get commandNotAllowed => 'The server did not take it';

  @override
  String get commandNotAllowedNote =>
      'Your role or your area may have changed. Say it again, or ask your coordinator.';

  @override
  String get commandTooOld => 'It came too late';

  @override
  String get commandTooOldNote =>
      'It could not leave within 3 days. Say it again if it is still true.';

  @override
  String get commandNotValid => 'The server could not read it';

  @override
  String get commandNotValidNote =>
      'Say it again. If that happens once more, look for an update of this app.';

  @override
  String get commandTakeBack => 'Do not send it';

  @override
  String get commandHasLeft => 'It was on its way already';

  @override
  String get commandHasLeftNote =>
      'The server may have it. Say something new instead: the later one counts.';

  @override
  String get syncData => 'Mobile data';

  @override
  String get syncDataUsual => 'As needed';

  @override
  String get syncDataLittle => 'Use little';

  @override
  String get syncDataNote =>
      'With “Use little”, this phone fetches news by itself only on Wi-Fi. “Update now” then fetches a small part. What you say is always sent.';

  @override
  String get mapsTitle => 'Offline maps';

  @override
  String get mapsSubtitle => 'Save the map of your area on this phone';

  @override
  String get mapsOnPhone => 'On this phone';

  @override
  String get mapsNone => 'No map is saved';

  @override
  String get mapsNoneNote =>
      'Save the map of your area while you have internet.';

  @override
  String get mapsMore => 'More areas';

  @override
  String get mapsUnknown => 'This phone does not know the maps yet';

  @override
  String get mapsUnknownNote =>
      'It asks the server as soon as there is internet.';

  @override
  String get mapsNoMore => 'No other map is there at the moment';

  @override
  String get mapsStorage => 'This phone could not open or save a map';

  @override
  String get mapsStorageNote =>
      'It may be full. Delete something that you do not need, then try again.';

  @override
  String mapsSize(String size, int version) {
    return '$size, version $version';
  }

  @override
  String mapsAge(int count, String day) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Made $count days ago ($day)',
      one: 'Made 1 day ago ($day)',
      zero: 'Made today ($day)',
    );
    return '$_temp0';
  }

  @override
  String mapsMadeOn(String day) {
    return 'Made on $day';
  }

  @override
  String mapsGoodUntil(String day) {
    return 'Good until $day';
  }

  @override
  String get mapsSaved => 'Saved on this phone';

  @override
  String get mapsOld => 'Older than 30 days. It still works, but update it.';

  @override
  String get mapsEnded => 'Too old. Roads and places may have changed.';

  @override
  String get mapsWithdrawn => 'The server took this map back. It may be wrong.';

  @override
  String mapsWithdrawnNote(String day) {
    return 'This phone deletes it on $day.';
  }

  @override
  String mapsNewer(String size, String day) {
    return 'A newer map is there: $size. Made on $day.';
  }

  @override
  String mapsLoading(String loaded, String size) {
    return 'Loading: $loaded of $size';
  }

  @override
  String get mapsChecking => 'Checking the whole file';

  @override
  String mapsPaused(String loaded, String size) {
    return 'Paused: $loaded of $size are here';
  }

  @override
  String get mapsWaitsInternet => 'Waits for internet';

  @override
  String get mapsWaitsWifi => 'Waits for Wi-Fi';

  @override
  String get mapsWaitsBattery => 'Waits until the phone is charged';

  @override
  String get mapsWaitsRoom => 'Waits for free space on this phone';

  @override
  String mapsWaitsServer(String time) {
    return 'The server did not answer. Next try: $time';
  }

  @override
  String get mapsWaitsTurn => 'Waits for the other map';

  @override
  String mapsPart(String loaded, String size) {
    return '$loaded of $size are here. They stay.';
  }

  @override
  String get mapsRetry =>
      'The last file was damaged. This phone loads it again.';

  @override
  String get mapsKeepsOld =>
      'You keep the saved map until the new one is checked.';

  @override
  String get mapsDamaged =>
      'The file was damaged twice, so this phone deleted it.';

  @override
  String get mapsReturned => 'You went back from the newer map.';

  @override
  String get mapsSave => 'Save this map';

  @override
  String get mapsUpdate => 'Update this map';

  @override
  String get mapsAgain => 'Load it again';

  @override
  String get mapsPause => 'Pause';

  @override
  String get mapsGoOn => 'Go on';

  @override
  String get mapsStop => 'Stop and delete this part';

  @override
  String get mapsUseMobile => 'Use mobile data';

  @override
  String get mapsGoBack => 'Use the earlier map';

  @override
  String get mapsDelete => 'Delete this map';

  @override
  String mapsAskMobile(String name) {
    return 'Load $name over mobile data?';
  }

  @override
  String mapsAskMobileNote(String size) {
    return 'It has $size. That may cost money.';
  }

  @override
  String get mapsAskMobileNow => 'Use mobile data now';

  @override
  String get mapsAskMobileWait => 'Wait for Wi-Fi';

  @override
  String get mapsAskMobileNo => 'Do nothing';

  @override
  String mapsAskDelete(String name) {
    return 'Delete the map of $name?';
  }

  @override
  String get mapsAskDeleteNote => 'Without internet you cannot get it back.';

  @override
  String get mapsAskDeleteYes => 'Delete it';

  @override
  String get mapsAskDeleteNo => 'Keep it';

  @override
  String mapsAskBack(String day) {
    return 'Go back to the map from $day?';
  }

  @override
  String get mapsAskBackNote => 'This phone then deletes the newer map.';

  @override
  String get mapsAskBackYes => 'Go back';

  @override
  String get mapsAskBackNo => 'Keep the newer map';

  @override
  String get mapsHow =>
      'Maps load on Wi-Fi. Mobile data is used only if you allow it. Saved maps update by themselves while the app is open. If loading stops, it goes on later from the same place.';

  @override
  String distanceMeters(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString m';
  }

  @override
  String distanceKilometers(double count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString km';
  }

  @override
  String distanceWay(String distance, String direction) {
    String _temp0 = intl.Intl.selectLogic(direction, {
      'north': '$distance to the north',
      'northEast': '$distance to the north-east',
      'east': '$distance to the east',
      'southEast': '$distance to the south-east',
      'south': '$distance to the south',
      'southWest': '$distance to the south-west',
      'west': '$distance to the west',
      'northWest': '$distance to the north-west',
      'other': '$distance away',
    });
    return '$_temp0';
  }

  @override
  String mapAge(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days old',
      one: '1 day old',
      zero: 'made today',
    );
    return 'Map of $name, $_temp0';
  }

  @override
  String mapMadeOn(String name, String day) {
    return 'Map of $name, made on $day';
  }

  @override
  String mapOld(String name, int count) {
    return 'Map of $name, $count days old. Update it when you have internet.';
  }

  @override
  String mapEnded(String name, int count) {
    return 'Map of $name, $count days old. Roads may have changed.';
  }

  @override
  String mapWithdrawn(String name) {
    return 'The server took the map of $name back. It may be wrong.';
  }

  @override
  String get mapOpenSaved => 'open the saved maps';

  @override
  String get mapPicture => 'Map. All places are also in the list.';

  @override
  String get mapCredit => '© OpenStreetMap';

  @override
  String get mapCloser => 'Closer';

  @override
  String get mapFurther => 'Further away';

  @override
  String get mapNorth => 'Turn north to the top';

  @override
  String get mapAreas => 'Show another area';

  @override
  String get mapAreasNote => 'These maps are saved on this phone.';

  @override
  String get mapAllPlaces => 'All places';

  @override
  String get mapMark => 'Mark where I am';

  @override
  String get mapMarkAgain => 'Change where I am';

  @override
  String get mapMarkNote =>
      'Mark where you are. Then you see the nearest safe place.';

  @override
  String mapYourPlace(String how) {
    return 'Your place on the map: $how';
  }

  @override
  String get mapNearest => 'Nearest safe place';

  @override
  String get mapNoneOpen => 'This phone knows no open safe place';

  @override
  String get mapNoneOpenNote =>
      'Ask people around you, or listen to the radio.';

  @override
  String get mapInDanger => 'You marked a point in a danger area';

  @override
  String get mapMaybeInDanger => 'You may be in a danger area';

  @override
  String get mapPointInDanger => 'This point is in a danger area';

  @override
  String get mapKeepOut =>
      'Keep out of the striped area. The way there may have changed.';

  @override
  String get mapPoint => 'Chosen point';

  @override
  String get mapEndChoice => 'Close';

  @override
  String get mapNotOnMap => 'This point is not on your saved maps.';

  @override
  String get mapCannotDraw => 'This phone cannot draw the map';

  @override
  String get mapCannotDrawNote =>
      'The list of places still works. Loading the map again may help.';

  @override
  String get mapChoose => 'Choose a map';

  @override
  String get mapNoServer => 'This version cannot load maps or places.';

  @override
  String mapKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'shelter': 'Shelter',
      'hospital': 'Hospital',
      'safePoint': 'Safe point',
      'hazard': 'Danger area',
      'blockedRoad': 'Blocked road',
      'emergency': 'Emergency',
      'other': 'Place',
    });
    return '$_temp0';
  }

  @override
  String get mapSafe => 'Safe places';

  @override
  String get mapDangers => 'Dangers';

  @override
  String get mapEmergencies => 'Emergencies of your organisation';

  @override
  String get mapLocked => 'Unlock to see emergencies';

  @override
  String get mapLockedNote => 'Only members may know where they are.';

  @override
  String get mapNoPlaces => 'No safe place is on this phone yet';

  @override
  String get mapNoPlacesNote => 'They come as soon as there is internet.';

  @override
  String mapChecked(String time) {
    return 'This phone asked for places: $time';
  }

  @override
  String get mapNotChecked =>
      'This phone does not know all places yet. It needs internet for that.';

  @override
  String get mapShelterOpen => 'Open';

  @override
  String mapShelterPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count free places',
      one: '1 free place',
      zero: 'no free place',
    );
    return 'Open, $_temp0';
  }

  @override
  String get mapShelterFull => 'Full';

  @override
  String get mapShelterClosed => 'Closed';

  @override
  String get mapNotLately => 'Not confirmed lately';

  @override
  String mapStateNotLately(String state) {
    return '$state. Not confirmed lately.';
  }

  @override
  String mapConfirmed(String time) {
    return 'Confirmed $time';
  }

  @override
  String mapReach(String distance) {
    return '$distance around this point';
  }

  @override
  String mapUntil(String time) {
    return 'Until $time';
  }

  @override
  String mapSource(String source) {
    return 'From: $source';
  }

  @override
  String get mapPractice => 'Practice, not a real place';

  @override
  String get mapExample => 'Example, not a real place';

  @override
  String get mapGone => 'This is not on the map any more';

  @override
  String get mapGoneNote => 'It ended, or somebody took it back.';

  @override
  String mapEmergency(String kind, String code) {
    return '$kind, $code';
  }

  @override
  String get mapDiffer => 'Members put it at different places';

  @override
  String mapSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people were sent here',
      one: '1 person was sent here',
    );
    return '$_temp0';
  }

  @override
  String get mapSentNote => 'The map never shows where they are now.';

  @override
  String get mapOpenEmergency => 'Open this emergency';

  @override
  String get mapShow => 'Show on the map';

  @override
  String get mapShare => 'Share this place';

  @override
  String get mapShareHere => 'Share where I am';

  @override
  String mapSharedHere(String time) {
    return 'I was here at $time';
  }

  @override
  String mapSharedHereRoughly(String time, String distance) {
    return 'I was here at $time, within about $distance';
  }

  @override
  String get mapShareNote =>
      'Works without internet. The text opens the same point on another phone.';

  @override
  String get mapWayTitle => 'How to find it';

  @override
  String get mapWayNote =>
      'This is a straight line, not a road. Roads may be blocked.';

  @override
  String get mapWayUnknown =>
      'Mark where you are to see distance and direction.';

  @override
  String get mapHere => 'You are there';

  @override
  String mapWayRough(String distance) {
    return 'Less than $distance away';
  }

  @override
  String get mapWayRoughNote =>
      'Mark more exactly where you are to see the direction.';

  @override
  String compassTurn(String side) {
    String _temp0 = intl.Intl.selectLogic(side, {
      'ahead': 'Straight ahead',
      'right': 'To your right',
      'left': 'To your left',
      'other': 'Behind you',
    });
    return '$_temp0';
  }

  @override
  String get compassHow =>
      'Hold the phone flat. The arrow points to the place.';

  @override
  String get compassNorth =>
      'The arrow is right when the top of the phone points north.';

  @override
  String get compassWeak => 'The compass is not exact now. Go away from metal.';

  @override
  String get pinHere => 'Where are you?';

  @override
  String get pinHereNote =>
      'This mark stays on this phone, unless you share it. It is gone when you close the app.';

  @override
  String get pinHow => 'Move the map until the cross is on the right point.';

  @override
  String get pinFind => 'Find my position';

  @override
  String pinExact(String distance) {
    return 'Exact to about $distance';
  }

  @override
  String get pinCloser => 'Go closer to be more exact.';

  @override
  String get pinUse => 'Use this point';

  @override
  String get pinType => 'Type the numbers instead';

  @override
  String get pinRemove => 'Remove my mark';

  @override
  String get pinNoMap =>
      'Without a saved map, you can type the numbers of a place.';

  @override
  String get findTitle => 'Find a position';

  @override
  String get findNote => 'Paste what somebody sent you, or type two numbers.';

  @override
  String get findLabel => 'Position';

  @override
  String get findExample => 'Example: 9.01050, 38.76130';

  @override
  String get findWrong => 'This text has no position in it.';

  @override
  String get findUse => 'Find it';

  @override
  String get findShared => 'A position from another app';

  @override
  String get questionPosition => 'Point on the map';

  @override
  String get answerChoosePoint => 'Choose on the map';
}
