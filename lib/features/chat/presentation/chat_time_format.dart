import 'package:intl/intl.dart';

import '../../listings/presentation/listing_copy.dart';

String formatChatActivity(DateTime? activityAt, {DateTime? now}) {
  if (activityAt == null) return ListingCopy.chatNoMessagesYet;

  final localActivity = activityAt.toLocal();
  final localNow = (now ?? DateTime.now()).toLocal();
  if (_sameCalendarDay(localActivity, localNow)) {
    return _formatTime(localActivity);
  }
  if (_sameCalendarDay(
    localActivity,
    DateTime(localNow.year, localNow.month, localNow.day - 1),
  )) {
    return ListingCopy.chatYesterday;
  }
  return DateFormat.MMMd().format(localActivity);
}

String formatChatMessageTime(DateTime createdAt) =>
    _formatTime(createdAt.toLocal());

String formatChatDateSeparator(DateTime createdAt, {DateTime? now}) {
  final localCreatedAt = createdAt.toLocal();
  final localNow = (now ?? DateTime.now()).toLocal();
  if (_sameCalendarDay(localCreatedAt, localNow)) {
    return ListingCopy.chatToday;
  }
  if (_sameCalendarDay(
    localCreatedAt,
    DateTime(localNow.year, localNow.month, localNow.day - 1),
  )) {
    return ListingCopy.chatYesterday;
  }
  return DateFormat.yMMMd().format(localCreatedAt);
}

bool sameChatCalendarDay(DateTime first, DateTime second) =>
    _sameCalendarDay(first.toLocal(), second.toLocal());

String _formatTime(DateTime dateTime) =>
    DateFormat.jm().format(dateTime).replaceAll('\u202f', ' ');

bool _sameCalendarDay(DateTime first, DateTime second) =>
    first.year == second.year &&
    first.month == second.month &&
    first.day == second.day;
