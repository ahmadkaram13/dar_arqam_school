import 'package:flutter/widgets.dart';

class SchoolAccess {
  static const adminRoles = {'owner', 'admin'};

  static const studentRecordRoles = {'owner', 'admin', 'teacher'};

  static const financeRoles = {'owner', 'admin', 'accountant'};

  static const navigationRoles = <String, Set<String>>{
    '/home': adminRoles,
    '/students': studentRecordRoles,
    '/attendance': studentRecordRoles,
    '/teacher-dashboard': {'teacher'},
    '/fees': financeRoles,
    '/reports': financeRoles,
  };

  static bool canOpen(String? role, String path) {
    return navigationRoles[path]?.contains(role) ?? false;
  }

  static String landingPath(String? role) {
    if (adminRoles.contains(role)) return '/home';
    if (role == 'teacher') return '/teacher-dashboard';
    if (role == 'accountant') return '/fees';

    if (role == 'parent' || role == 'student') {
      return '/student-dashboard';
    }

    return '/';
  }
}

class SchoolRoleScope extends InheritedWidget {
  const SchoolRoleScope({super.key, required this.role, required super.child});

  final String role;

  static String? roleOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<SchoolRoleScope>()?.role;
  }

  @override
  bool updateShouldNotify(SchoolRoleScope oldWidget) {
    return role != oldWidget.role;
  }
}
