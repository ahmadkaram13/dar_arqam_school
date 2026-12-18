import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_controller.dart';
import '../services/supabase_service.dart';

class AcademicSessionController extends GetxController {
  final sessions = <Map<String, dynamic>>[].obs;

  final loading = false.obs;
  final saving = false.obs;
  final error = ''.obs;

  Map<String, dynamic>? get activeSession {
    for (final session in sessions) {
      if (session['is_active'] == true) {
        return session;
      }
    }

    return null;
  }

  Future<String> _schoolId() {
    return Get.find<AuthController>().getActiveSchoolId();
  }

  static String dateOnly(DateTime date) {
    return date.toIso8601String().split('T').first;
  }

  String message(Object exception) {
    if (exception is PostgrestException) {
      return exception.message;
    }

    return 'Unable to complete the operation. Check your connection and try again.';
  }

  Future<void> loadSessions() async {
    if (loading.value) return;

    loading.value = true;
    error.value = '';

    try {
      final schoolId = await _schoolId();

      final response = await SupabaseService.client
          .from('academic_sessions')
          .select()
          .eq('school_id', schoolId)
          .order('start_date', ascending: false);

      sessions.assignAll(List<Map<String, dynamic>>.from(response));
    } catch (e) {
      error.value = message(e);
    } finally {
      loading.value = false;
    }
  }

  Future<void> createSession({
    required String name,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    if (saving.value) {
      throw StateError('Another operation is in progress');
    }

    saving.value = true;

    try {
      final schoolId = await _schoolId();

      await SupabaseService.client.rpc(
        'create_academic_session',
        params: {
          'p_school_id': schoolId,
          'p_name': name.trim(),
          'p_start_date': dateOnly(startDate),
          'p_end_date': dateOnly(endDate),
        },
      );

      await loadSessions();
    } finally {
      saving.value = false;
    }
  }

  Future<void> activateSession(String sessionId) async {
    if (saving.value) return;

    saving.value = true;

    try {
      final schoolId = await _schoolId();

      await SupabaseService.client.rpc(
        'activate_academic_session',
        params: {'p_school_id': schoolId, 'p_session_id': sessionId},
      );

      await loadSessions();
    } finally {
      saving.value = false;
    }
  }

  @override
  void onInit() {
    super.onInit();
    loadSessions();
  }
}
