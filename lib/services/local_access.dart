import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Legacy boxes belong to a single school account, not all signed-in users.
class LocalAccess {
  static Future<String?> verify(String userId) async {
    final client = Supabase.instance.client;
    final member = await client.from('school_memberships')
        .select('role, school_id').eq('user_id', userId)
        .eq('status', 'active').maybeSingle();
    if (client.auth.currentUser?.id != userId) {
      throw StateError('Account changed. Sign in again.');
    }
    final role = member?['role']?.toString();
    if (!{'owner', 'admin', 'teacher', 'accountant'}.contains(role)) return role;
    final owner = Hive.box('local_data_ownership');
    final existing = owner.get('owner');
    final school = member!['school_id'].toString();
    if (existing == null) {
      final hasLegacy = ['local_students', 'local_attendance', 'local_fees',
        'local_invoices', 'local_payments', 'local_reversals', 'local_sync_queue',
        'local_operations'].any((name) {
        final box = Hive.box(name);
        if (name != 'local_operations') return box.isNotEmpty;
        // The welcome tour runs before login and stores only a preference.
        return box.keys.any((key) =>
            key != 'schoolWelcomeSeenV2' || box.get(key) != true);
      });
      if (hasLegacy && !(const bool.fromEnvironment('ADOPT_LEGACY_LOCAL_DATA') &&
          (role == 'owner' || role == 'admin'))) {
        throw StateError('Unassigned local records require administrator migration.');
      }
      await owner.put('owner', {'userId': userId, 'schoolId': school});
    } else if (existing is! Map || existing['userId'] != userId || existing['schoolId'] != school) {
      throw StateError('This device has records belonging to another account.');
    }
    return role;
  }
}
