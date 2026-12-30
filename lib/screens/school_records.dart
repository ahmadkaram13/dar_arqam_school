
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';

/// Student model used by the existing Students, Attendance,
/// Reports and Home screens.
class SchoolStudent {
  const SchoolStudent({
    required this.id,
    required this.name,
    required this.grade,
  });

  final String id;
  final String name;
  final String grade;
}

class SchoolRecords {
  static Box get _students => Hive.box('local_students');
  static Box get _attendance => Hive.box('local_attendance');
  static Box get _syncQueue => Hive.box('local_sync_queue');

  static SupabaseClient get _client => SupabaseService.client;

  static Stream<List<SchoolStudent>>? _studentsStream;

  static final Map<String, Stream<Map<String, String>>>
  _attendanceStreams = {};

  static bool _syncInProgress = false;
  static bool _syncRequestedWhileRunning = false;

  static String _attendanceSyncKey(String key) => 'attendance:$key';

  static String dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';

  static String _normalizeStatus(Object? raw) =>
      switch (raw?.toString().toLowerCase()) {
        'present' => 'present',
        'absent' => 'absent',
        'late' => 'late',
        'leave' || 'onleave' || 'on leave' => 'leave',
        _ => 'unmarked',
      };

  // Attendance queue helpers.
  // Older queue entries stored strings, so both formats are supported.

  static String _attendanceQueueState(Object? value) {
    if (value is Map) {
      return (value['state'] ?? '').toString();
    }
    return value?.toString() ?? '';
  }

  static int? _attendanceQueueVersion(Object? value) {
    if (value is Map && value['version'] is num) {
      return (value['version'] as num).toInt();
    }
    return null;
  }

  static Map<String, dynamic> _attendanceQueueEntry(
      String state, {
        int? version,
      }) {
    return {
      'state': state,
      'version': version,
    };
  }

  static List<SchoolStudent> _snapshotStudents() {
    final records = <SchoolStudent>[];

    for (final key in _students.keys) {
      final raw = _students.get(key);
      if (raw is! Map) continue;

      final data = Map<dynamic, dynamic>.from(raw);

      if (data['archived'] == true) continue;

      final id = (data['admission'] ?? data['id'] ?? key).toString();
      final name = (data['name'] ?? '').toString();
      final grade = (data['grade'] ?? data['class'] ?? '').toString();

      if (id.isNotEmpty) {
        records.add(
          SchoolStudent(id: id, name: name, grade: grade),
        );
      }
    }

    records.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );

    return records;
  }

  static Stream<List<SchoolStudent>> students() =>
      _studentsStream ??= Stream<List<SchoolStudent>>.multi((controller) {
        controller.add(_snapshotStudents());

        final subscription = _students.watch().listen((_) {
          controller.add(_snapshotStudents());
        });

        controller.onCancel = subscription.cancel;

        unawaited(_trySync());
      });

  static Object? _findStudentKey(String id) {
    if (_students.containsKey(id)) return id;

    for (final key in _students.keys) {
      final item = _students.get(key);

      if (item is Map &&
          (item['admission'] ?? item['id'] ?? key).toString() == id) {
        return key;
      }
    }

    return null;
  }

  static Future<String> _getSchoolId() async {
    if (!Get.isRegistered<AuthController>()) {
      throw StateError('Authentication is not initialized.');
    }

    final userId = _client.auth.currentUser?.id;

    if (userId == null) {
      throw StateError('Please log in first.');
    }

    final schoolId =
    await Get.find<AuthController>().getActiveSchoolId();

    if (_client.auth.currentUser?.id != userId) {
      throw StateError('Account changed during synchronization.');
    }

    final ownership = await Hive.openBox('local_data_ownership');

    final savedOwner = ownership.get('owner');

    if (savedOwner == null) {
      await ownership.put('owner', {
        'schoolId': schoolId,
        'userId': userId,
      });
    } else if (savedOwner is! Map ||
        savedOwner['schoolId'] != schoolId ||
        savedOwner['userId'] != userId) {
      throw StateError(
        'Local records belong to another school account. '
            'Synchronization has been blocked to protect your data.',
      );
    }

    return schoolId;
  }

  // STUDENT OPERATIONS

  static Future<void> addStudent(SchoolStudent student) async {
    if (_findStudentKey(student.id) != null) {
      throw StateError('This admission number already exists.');
    }

    await _students.put(student.id, {
      'admission': student.id,
      'name': student.name,
      'grade': student.grade,
      'class': student.grade,
      'createdAt': DateTime.now().toIso8601String(),
      'syncStatus': 'pending',
    });

    unawaited(_trySync());
  }

  static Future<void> updateStudent(SchoolStudent student) async {
    final key = _findStudentKey(student.id);

    if (key == null) {
      throw StateError('Student not found.');
    }

    final old = Map<dynamic, dynamic>.from(
      _students.get(key) as Map,
    );

    await _students.put(key, {
      ...old,
      'admission': student.id,
      'name': student.name,
      'grade': student.grade,
      'class': student.grade,
      'updatedAt': DateTime.now().toIso8601String(),
      'syncStatus': 'pending',
    });

    unawaited(_trySync());
  }

  static Future<void> archiveStudent(SchoolStudent student) async {
    final key = _findStudentKey(student.id);

    if (key == null) {
      throw StateError('Student not found.');
    }

    final old = Map<dynamic, dynamic>.from(
      _students.get(key) as Map,
    );

    await _students.put(key, {
      ...old,
      'archived': true,
      'updatedAt': DateTime.now().toIso8601String(),
      'syncStatus': 'pending',
    });

    unawaited(_trySync());
  }

  // ATTENDANCE OPERATIONS

  static Map<String, String> _snapshotAttendance(String date) {
    final values = <String, String>{};

    for (final key in _attendance.keys) {
      final text = key.toString();

      if (!text.startsWith('$date|')) continue;

      final studentKey = text.substring(date.length + 1);

      if (studentKey.contains('|')) continue;

      values[studentKey] = _normalizeStatus(_attendance.get(key));
    }

    // Support older automatically numbered student keys.
    for (final key in _students.keys) {
      final raw = _students.get(key);

      if (raw is! Map) continue;

      final id = (raw['admission'] ?? raw['id'] ?? key).toString();

      if (!values.containsKey(id) &&
          _attendance.containsKey('$date|$key')) {
        values[id] = _normalizeStatus(
          _attendance.get('$date|$key'),
        );
      }
    }

    return values;
  }

  static Stream<Map<String, String>> attendance(DateTime date) {
    final dateText = dateKey(date);

    return _attendanceStreams.putIfAbsent(
      dateText,
          () => Stream<Map<String, String>>.multi((controller) {
        controller.add(_snapshotAttendance(dateText));

        final subscription = _attendance.watch().listen((_) {
          controller.add(_snapshotAttendance(dateText));
        });

        controller.onCancel = subscription.cancel;
      }),
    );
  }

  static Stream<bool> uploadStatus(DateTime date, List<String> ids) {
    final day = dateKey(date);
    bool confirmed() => ids.isNotEmpty && ids.every((id) {
      final entry = _syncQueue.get(_attendanceSyncKey('$day|$id'));
      return _attendanceQueueState(entry) == 'synced' &&
          _attendanceQueueVersion(entry) != null;
    });
    return Stream<bool>.multi((controller) {
      final sub = _syncQueue.watch().listen((_) => controller.add(confirmed()));
      controller.onCancel = sub.cancel;
      controller.add(confirmed());
    }).distinct();
  }

  /// Saves attendance locally and queues changes for Supabase.
  ///
  /// Unmarked entries are queued for deletion from Supabase.
  static Future<void> saveAttendance(
      DateTime date,
      Map<String, String> statuses,
      ) async {
    final day = dateKey(date);
    final entries = <dynamic, dynamic>{};

    for (final item in statuses.entries) {
      final attendanceKey = '$day|${item.key}';
      final status = _normalizeStatus(item.value);
      final queueKey = _attendanceSyncKey(attendanceKey);

      final oldQueue = _syncQueue.get(queueKey);
      final version = _attendanceQueueVersion(oldQueue);

      entries[attendanceKey] = status;

      await _syncQueue.put(
        queueKey,
        _attendanceQueueEntry(
          status == 'unmarked' ? 'delete_pending' : 'pending',
          version: version,
        ),
      );
    }

    await _attendance.putAll(entries);

    unawaited(_trySync());
  }

  /// Manually retry synchronization.
  static Future<void> syncNow() async {
    await _syncWithSupabase();
  }

  static Future<void> _trySync() async {
    try {
      await _syncWithSupabase();
    } catch (error) {
      debugPrint('School data sync postponed: $error');
    }
  }

  // MAIN SYNCHRONIZATION

  static Future<void> _syncWithSupabase() async {
    if (_client.auth.currentSession == null) return;

    if (_syncInProgress) {
      _syncRequestedWhileRunning = true;
      return;
    }

    _syncInProgress = true;

    try {
      do {
        _syncRequestedWhileRunning = false;

        final schoolId = await _getSchoolId();

        // Migrate older student records.
        for (final key in _students.keys.toList()) {
          final raw = _students.get(key);
          if (raw is! Map) continue;

          final data = Map<dynamic, dynamic>.from(raw);

          if (!data.containsKey('syncStatus')) {
            await _students.put(key, {
              ...data,
              'syncStatus': 'pending',
            });
          }
        }

        await _pullStudents(schoolId);
        await _pushPendingStudents(schoolId);

        // Migrate older attendance records.
        for (final key in _attendance.keys.toList()) {
          final text = key.toString();
          final separator = text.indexOf('|');

          if (separator <= 0) continue;

          final admission = text.substring(separator + 1);
          if (admission.contains('|')) continue;

          final queueKey = _attendanceSyncKey(text);

          if (_syncQueue.get(queueKey) == null) {
            final status = _normalizeStatus(_attendance.get(key));

            if (status != 'unmarked') {
              await _syncQueue.put(
                queueKey,
                _attendanceQueueEntry('pending'),
              );
            }
          }
        }

        await _pullAttendance(schoolId);
        await _pushAttendance(schoolId);
      } while (_syncRequestedWhileRunning);
    } finally {
      _syncInProgress = false;

      if (_syncRequestedWhileRunning) {
        _syncRequestedWhileRunning = false;
        unawaited(_trySync());
      }
    }
  }

  // PULL STUDENTS FROM SUPABASE

  static Future<void> _pullStudents(String schoolId) async {
    final remoteRows = await _client
        .from('students')
        .select(
      'id, admission_no, full_name, grade, version, updated_at, deleted_at',
    )
        .eq('school_id', schoolId);

    for (final remote in remoteRows) {
      final admission = remote['admission_no'].toString();
      final existingKey = _findStudentKey(admission);

      if (existingKey != null) {
        final old = Map<dynamic, dynamic>.from(
          _students.get(existingKey) as Map,
        );

        if (old['syncStatus'] == 'pending') continue;

        await _students.put(existingKey, {
          ...old,
          'admission': admission,
          'name': remote['full_name'].toString(),
          'grade': remote['grade'].toString(),
          'class': remote['grade'].toString(),
          'supabaseId': remote['id'].toString(),
          'version': remote['version'],
          'archived': remote['deleted_at'] != null,
          'syncStatus': 'synced',
          'updatedAt': remote['updated_at'],
        });
      } else {
        await _students.put(admission, {
          'admission': admission,
          'name': remote['full_name'].toString(),
          'grade': remote['grade'].toString(),
          'class': remote['grade'].toString(),
          'supabaseId': remote['id'].toString(),
          'version': remote['version'],
          'archived': remote['deleted_at'] != null,
          'syncStatus': 'synced',
          'updatedAt': remote['updated_at'],
        });
      }
    }
  }

  // PUSH STUDENTS TO SUPABASE

  static Future<void> _pushPendingStudents(String schoolId) async {
    for (final key in _students.keys.toList()) {
      final raw = _students.get(key);
      if (raw is! Map) continue;

      final snapshot = Map<dynamic, dynamic>.from(raw);

      if (snapshot['syncStatus'] != 'pending') continue;

      final admission = (snapshot['admission'] ?? key).toString();
      final archived = snapshot['archived'] == true;

      if (archived && snapshot['supabaseId'] == null) {
        final latestRaw = _students.get(key);

        if (latestRaw is Map &&
            latestRaw['updatedAt'] == snapshot['updatedAt'] &&
            latestRaw['archived'] == true) {
          await _students.put(key, {
            ...Map<dynamic, dynamic>.from(latestRaw),
            'syncStatus': 'synced',
          });
        }

        continue;
      }

      final now = DateTime.now().toUtc().toIso8601String();

      final payload = <String, dynamic>{
        'school_id': schoolId,
        'admission_no': admission,
        'full_name': (snapshot['name'] ?? '').toString(),
        'grade': (snapshot['grade'] ?? snapshot['class'] ?? '').toString(),
        'deleted_at': archived ? now : null,
      };

      Map<String, dynamic> saved;
      final knownRemoteId = snapshot['supabaseId']?.toString();

      if (knownRemoteId == null || knownRemoteId.isEmpty) {
        final existing = await _client
            .from('students')
            .select('id, full_name, grade, version, updated_at, deleted_at')
            .eq('school_id', schoolId)
            .eq('admission_no', admission)
            .maybeSingle();

        if (existing != null) {
          final sameRecord =
              existing['full_name']?.toString() == payload['full_name'] &&
                  existing['grade']?.toString() == payload['grade'] &&
                  (existing['deleted_at'] != null) == archived;

          if (!sameRecord) {
            throw StateError(
              'Admission number "$admission" already exists in Supabase '
                  'with different data. Local changes were kept.',
            );
          }

          saved = Map<String, dynamic>.from(existing);
        } else {
          saved = await _client
              .from('students')
              .insert(payload)
              .select('id, version, updated_at')
              .single();
        }
      } else {
        final existing = await _client
            .from('students')
            .select('id, version')
            .eq('id', knownRemoteId)
            .eq('school_id', schoolId)
            .maybeSingle();

        if (existing == null) {
          throw StateError(
            'Student "$admission" no longer exists in Supabase. '
                'Local data was kept for review.',
          );
        }

        final localVersion = (snapshot['version'] as num?)?.toInt();
        final remoteVersion = (existing['version'] as num).toInt();

        if (localVersion == null || localVersion != remoteVersion) {
          throw StateError(
            'Student "$admission" was changed on another device. '
                'Local changes were kept.',
          );
        }

        final updatedRows = await _client
            .from('students')
            .update({
          ...payload,
          'version': remoteVersion + 1,
        })
            .eq('id', knownRemoteId)
            .eq('school_id', schoolId)
            .eq('version', remoteVersion)
            .select('id, version, updated_at');

        if (updatedRows.isEmpty) {
          throw StateError(
            'Student "$admission" changed during synchronization. '
                'Local changes were kept.',
          );
        }

        saved = Map<String, dynamic>.from(updatedRows.first);
      }

      final latestRaw = _students.get(key);
      if (latestRaw is! Map) continue;

      final latest = Map<dynamic, dynamic>.from(latestRaw);

      final unchanged =
          latest['name'] == snapshot['name'] &&
              latest['grade'] == snapshot['grade'] &&
              latest['class'] == snapshot['class'] &&
              latest['archived'] == snapshot['archived'] &&
              latest['updatedAt'] == snapshot['updatedAt'];

      await _students.put(key, {
        ...latest,
        'supabaseId': saved['id'].toString(),
        'version': saved['version'],
        'updatedAt': saved['updated_at'] ?? latest['updatedAt'],
        'syncStatus': unchanged ? 'synced' : 'pending',
      });
    }
  }

  // PULL ATTENDANCE FROM SUPABASE

  static Future<void> _pullAttendance(String schoolId) async {
    final remoteRows = await _client
        .from('attendance')
        .select(
      'id, student_id, attendance_date, status, version',
    )
        .eq('school_id', schoolId);

    final admissionByUuid = <String, String>{};

    for (final key in _students.keys) {
      final raw = _students.get(key);
      if (raw is! Map) continue;

      final data = Map<dynamic, dynamic>.from(raw);
      final uuid = data['supabaseId'];

      if (uuid != null) {
        admissionByUuid[uuid.toString()] =
            (data['admission'] ?? key).toString();
      }
    }

    for (final remote in remoteRows) {
      final admission =
      admissionByUuid[remote['student_id'].toString()];

      if (admission == null) continue;

      final date = remote['attendance_date'].toString();
      final localKey = '$date|$admission';
      final queueKey = _attendanceSyncKey(localKey);

      final queueValue = _syncQueue.get(queueKey);
      final queueState = _attendanceQueueState(queueValue);

      if (queueState == 'pending' ||
          queueState == 'delete_pending') {
        continue;
      }

      await _attendance.put(
        localKey,
        _normalizeStatus(remote['status']),
      );

      await _syncQueue.put(
        queueKey,
        _attendanceQueueEntry(
          'synced',
          version: (remote['version'] as num).toInt(),
        ),
      );
    }
  }

  // PUSH ATTENDANCE AND PROCESS OFFLINE DELETIONS

  static Future<void> _pushAttendance(String schoolId) async {
    final uuidByAdmission = <String, String>{};

    for (final key in _students.keys) {
      final raw = _students.get(key);
      if (raw is! Map) continue;

      final data = Map<dynamic, dynamic>.from(raw);
      final uuid = data['supabaseId'];

      if (uuid == null || data['archived'] == true) continue;

      final admission = (data['admission'] ?? key).toString();
      uuidByAdmission[admission] = uuid.toString();
    }

    for (final key in _attendance.keys.toList()) {
      final text = key.toString();
      final separator = text.indexOf('|');

      if (separator <= 0) continue;

      final date = text.substring(0, separator);
      final admission = text.substring(separator + 1);

      if (admission.contains('|')) continue;

      final queueKey = _attendanceSyncKey(text);
      final queueValue = _syncQueue.get(queueKey);
      final queueState = _attendanceQueueState(queueValue);

      if (queueState != 'pending' &&
          queueState != 'delete_pending') {
        continue;
      }

      final studentUuid = uuidByAdmission[admission];

      if (studentUuid == null) continue;

      final baseVersion = _attendanceQueueVersion(queueValue);

      final remote = await _client
          .from('attendance')
          .select('id, version')
          .eq('school_id', schoolId)
          .eq('student_id', studentUuid)
          .eq('attendance_date', date)
          .maybeSingle();

      // PROCESS RESET / DELETE
      if (queueState == 'delete_pending') {
        if (remote == null) {
          await _syncQueue.put(
            queueKey,
            _attendanceQueueEntry('synced'),
          );
          continue;
        }

        final remoteVersion = (remote['version'] as num).toInt();

        if (baseVersion == null || baseVersion != remoteVersion) {
          throw StateError(
            'Attendance for $admission on $date was changed '
                'on another device. The local reset was kept for review.',
          );
        }

        final deleted = await _client
            .from('attendance')
            .delete()
            .eq('id', remote['id'].toString())
            .eq('school_id', schoolId)
            .eq('version', remoteVersion)
            .select('id');

        if (deleted.isEmpty) {
          throw StateError(
            'Attendance changed during deletion. Please retry.',
          );
        }

        await _syncQueue.put(
          queueKey,
          _attendanceQueueEntry('synced'),
        );

        continue;
      }

      final status = _normalizeStatus(_attendance.get(key));

      // A local unmarked value must be deleted remotely.
      if (status == 'unmarked') {
        await _syncQueue.put(
          queueKey,
          _attendanceQueueEntry(
            'delete_pending',
            version: baseVersion,
          ),
        );

        // Process the deletion on the next sync pass.
        _syncRequestedWhileRunning = true;
        continue;
      }

      // CREATE NEW REMOTE ATTENDANCE
      if (remote == null) {
        final latestStatus =
        _normalizeStatus(_attendance.get(key));

        if (latestStatus != status) continue;

        final inserted = await _client
            .from('attendance')
            .insert({
          'school_id': schoolId,
          'student_id': studentUuid,
          'attendance_date': date,
          'status': status,
          'version': 1,
        })
            .select('version')
            .single();

        final currentStatus =
        _normalizeStatus(_attendance.get(key));

        await _syncQueue.put(
          queueKey,
          _attendanceQueueEntry(
            currentStatus == status ? 'synced' : 'pending',
            version: (inserted['version'] as num).toInt(),
          ),
        );

        continue;
      }

      // UPDATE EXISTING REMOTE ATTENDANCE
      final remoteVersion = (remote['version'] as num).toInt();

      if (baseVersion == null || baseVersion != remoteVersion) {
        throw StateError(
          'Attendance for $admission on $date was changed '
              'on another device. Local changes were kept for review.',
        );
      }

      final updated = await _client
          .from('attendance')
          .update({
        'status': status,
        'version': remoteVersion + 1,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      })
          .eq('id', remote['id'].toString())
          .eq('school_id', schoolId)
          .eq('version', remoteVersion)
          .select('version');

      if (updated.isEmpty) {
        throw StateError(
          'Attendance changed during synchronization. '
              'Local changes were kept.',
        );
      }

      final latestStatus =
      _normalizeStatus(_attendance.get(key));

      await _syncQueue.put(
        queueKey,
        _attendanceQueueEntry(
          latestStatus == status ? 'synced' : 'pending',
          version: (updated.first['version'] as num).toInt(),
        ),
      );
    }
  }
}

/// Legacy offline evaluation wrapper.
/// This is not a secure authentication mechanism.
class SchoolAuthGate extends StatelessWidget {
  const SchoolAuthGate({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
