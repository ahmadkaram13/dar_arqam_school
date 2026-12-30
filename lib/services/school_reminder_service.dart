import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

class SchoolReminder {
  const SchoolReminder({
    required this.key,
    required this.category,
    required this.title,
    required this.body,
    required this.day,
    required this.read,
  });

  final String key, category, title, body, day;
  final bool read;

  factory SchoolReminder.fromJson(Map<String, dynamic> json) => SchoolReminder(
    key: json['key'] as String,
    category: json['category'] as String,
    title: json['title'] as String,
    body: json['body']?.toString() ?? '',
    day: json['day']?.toString() ?? '',
    read: json['read'] == true,
  );
}

class ReminderInbox {
  const ReminderInbox({required this.count, required this.items});
  final int count;
  final List<SchoolReminder> items;

  factory ReminderInbox.fromJson(Map<String, dynamic> json) => ReminderInbox(
    count: (json['count'] as num).toInt(),
    items: List.unmodifiable(
      (json['items'] as List? ?? []).map(
        (value) =>
            SchoolReminder.fromJson(Map<String, dynamic>.from(value as Map)),
      ),
    ),
  );
}

class SchoolReminderService {
  SchoolReminderService._();

  static Future<Map<String, dynamic>> _request(
    String action, [
    Map<String, dynamic> data = const {},
  ]) async {
    final SupabaseClient client = SupabaseService.client;
    final user = client.auth.currentUser?.id;
    if (user == null) throw StateError('Sign in required');
    final result = await client.rpc(
      'school_reminders_v1',
      params: {'p_action': action, 'p_data': data},
    );
    if (client.auth.currentUser?.id != user) {
      throw StateError('Session changed');
    }
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<int> count() async => (await _request('count'))['count'] as int;
  static Future<ReminderInbox> inbox() async =>
      ReminderInbox.fromJson(await _request('view'));
  static Future<ReminderInbox> read(String key) async =>
      ReminderInbox.fromJson(await _request('read', {'key': key}));
  static Future<ReminderInbox> readAll() async =>
      ReminderInbox.fromJson(await _request('read_all'));
}
