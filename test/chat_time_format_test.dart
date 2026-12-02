import 'package:arua_rentals/features/chat/presentation/chat_time_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats message timestamps in local time', () {
    final localTime = DateTime(2026, 11, 30, 13, 5);

    expect(formatChatMessageTime(localTime.toUtc()), '1:05 PM');
  });

  test(
    'formats inbox activity with empty, today, yesterday and older states',
    () {
      final now = DateTime(2026, 11, 30, 10);

      expect(formatChatActivity(null, now: now), 'No messages yet');
      expect(
        formatChatActivity(DateTime(2026, 11, 30, 9), now: now),
        '9:00 AM',
      );
      expect(
        formatChatActivity(DateTime(2026, 11, 29, 9), now: now),
        'Yesterday',
      );
      expect(formatChatActivity(DateTime(2026, 11, 20, 9), now: now), 'Nov 20');
    },
  );

  test('labels message date separators using local calendar dates', () {
    final now = DateTime(2026, 11, 30, 10);

    expect(
      formatChatDateSeparator(DateTime(2026, 11, 30, 9), now: now),
      'Today',
    );
    expect(
      formatChatDateSeparator(DateTime(2026, 11, 29, 9), now: now),
      'Yesterday',
    );
    expect(
      formatChatDateSeparator(DateTime(2026, 11, 20, 9), now: now),
      'Nov 20, 2026',
    );
  });
}
