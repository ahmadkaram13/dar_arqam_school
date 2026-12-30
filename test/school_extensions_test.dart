import 'package:dar_arqam_school/screens/school_extensions_screen.dart';
import 'package:dar_arqam_school/services/school_access.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('teacher starts at a protected dashboard and retains attendance', () {
    expect(SchoolAccess.landingPath('teacher'), '/teacher-dashboard');
    expect(SchoolAccess.canOpen('teacher', '/teacher-dashboard'), isTrue);
    expect(SchoolAccess.canOpen('teacher', '/attendance'), isTrue);
    expect(SchoolAccess.canOpen('student', '/teacher-dashboard'), isFalse);
    expect(SchoolAccess.landingPath('admin'), '/home');
    expect(SchoolAccess.landingPath('student'), '/student-dashboard');
  });

  test('role controls only list supported new modules', () {
    for (final allowed in roleModules.values) {
      expect(allowed.toSet().difference(modules.keys.toSet()), isEmpty);
    }
    expect(roleModules['student'], contains('submission'));
    expect(roleModules['student'], isNot(contains('message')));
    expect(roleModules['student'], isNot(contains('staff_attendance')));
    expect(roleModules['parent'], contains('meeting'));
    expect(roleModules['teacher'], contains('homework'));
  });
}
