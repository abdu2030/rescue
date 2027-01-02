import 'package:material_ui/material_ui.dart';

import '../core/protocol/unknown_time.dart';
import 'texts.dart';

/// How long ago first, then the clock of the phone: "12 min ago (14:18)".
///
/// A time that has not come yet, for example from a phone with a wrong clock, is
/// shown without "ago".
String timeText(BuildContext context, DateTime time, DateTime now) {
  final texts = context.texts;
  if (isUnknownTime(time) && !isUnknownTime(now)) return texts.timeNotKnown;
  final clock = clockText(context, time, now);
  final age = now.difference(time);
  if (age.inMinutes < 0) return clock;
  if (age.inMinutes < 1) return texts.timeJustNow(clock);
  if (age.inHours < 1) return texts.timeMinutesAgo(age.inMinutes, clock);
  if (age.inDays < 1) return texts.timeHoursAgo(age.inHours, clock);
  return texts.timeDaysAgo(age.inDays, clock);
}

/// The clock, and also the day when it is not today. "6:14 PM" stays on one line.
String clockText(BuildContext context, DateTime time, DateTime now) {
  final formats = MaterialLocalizations.of(context);
  final local = time.toLocal();
  final clock = formats
      .formatTimeOfDay(
        TimeOfDay.fromDateTime(local),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      )
      .replaceAll(' ', '\u00a0');
  return DateUtils.isSameDay(local, now.toLocal())
      ? clock
      : context.texts.timeOnDay(formats.formatMediumDate(local), clock);
}
