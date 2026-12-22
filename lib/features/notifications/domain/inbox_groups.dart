// The inbox's groups (Today / Yesterday / Earlier) and the relative time on
// each card (11.7), on the phone's calendar.

import 'package:flutter/widgets.dart';

import '../../../core/utils/formatters.dart';
import '../../../l10n/app_localizations.dart';
import 'inbox_notification.dart';

enum InboxGroup { today, yesterday, earlier }

/// Whole calendar days from [time] to [now], in local time: 0 today, 1
/// yesterday. A time in the future counts as today.
int calendarDaysAgo(DateTime time, DateTime now) {
  final a = time.toLocal();
  final b = now.toLocal();
  // UTC dates, so a daylight-saving change doesn't skew the difference.
  final days = DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  return days < 0 ? 0 : days;
}

InboxGroup inboxGroupOf(DateTime time, DateTime now) =>
    switch (calendarDaysAgo(time, now)) {
      0 => InboxGroup.today,
      1 => InboxGroup.yesterday,
      _ => InboxGroup.earlier,
    };

/// [items] (newest first) in their groups, in order; empty groups are left
/// out.
List<(InboxGroup, List<InboxNotification>)> groupInbox(
  List<InboxNotification> items,
  DateTime now,
) {
  final groups = <InboxGroup, List<InboxNotification>>{};
  for (final n in items) {
    (groups[inboxGroupOf(n.createdAt, now)] ??= []).add(n);
  }
  return [
    for (final g in InboxGroup.values)
      if (groups[g] case final list?) (g, list),
  ];
}

/// The time on a card: "قبل 15 دقيقة" / "15 minutes ago" today (as
/// [formatTimeAgo]), "أمس" / "Yesterday", "قبل 3 أيام" / "3 days ago" within
/// a week, and the date after that.
String formatInboxTime(DateTime time, Locale locale, DateTime now) {
  final days = calendarDaysAgo(time, now);
  final t = lookupAppLocalizations(locale);
  if (days == 0) return formatTimeAgo(time, locale, now: now);
  if (days == 1) return t.relativeYesterday;
  if (days < 7) return toWesternDigits(t.relativeDaysAgo(days));
  return formatDate(time, locale);
}
