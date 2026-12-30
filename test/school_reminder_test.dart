import 'package:flutter_test/flutter_test.dart';
import 'package:dar_arqam_school/services/school_reminder_service.dart';

void main() {
  test('notification count and persisted read state are parsed', () {
    final inbox = ReminderInbox.fromJson({
      'count': 1,
      'items': [
        {
          'key': 'fee:1',
          'category': 'fee',
          'title': 'Fee overdue',
          'body': 'PKR 2000',
          'day': '2026-12-30',
          'read': false,
        },
        {
          'key': 'homework:1',
          'category': 'homework',
          'title': 'Homework deadline',
          'body': '',
          'day': '2026-12-31',
          'read': true,
        },
      ],
    });
    expect(inbox.count, 1);
    expect(inbox.items.first.category, 'fee');
    expect(inbox.items.first.read, false);
    expect(inbox.items.last.read, true);
  });

  test('empty inbox is valid', () {
    final inbox = ReminderInbox.fromJson({'count': 0, 'items': []});
    expect(inbox.items, isEmpty);
    expect(inbox.count, 0);
  });
}
