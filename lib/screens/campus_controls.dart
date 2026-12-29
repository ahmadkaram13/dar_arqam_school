import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';

Route<void> campusRoute(Widget screen) => PageRouteBuilder<void>(
  pageBuilder: (_, animation, secondary) => screen,
  transitionDuration: SchoolMotion.page,
  reverseTransitionDuration: SchoolMotion.up,
  transitionsBuilder: (context, animation, secondary, child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: eased,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, .025),
          end: Offset.zero,
        ).animate(eased),
        child: child,
      ),
    );
  },
);

class CampusRetry extends StatelessWidget {
  const CampusRetry(this.message, this.retry, {super.key});
  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) =>
      SchoolNotice(message, error: true, retry: retry);
}

class CampusModules extends StatelessWidget {
  const CampusModules({
    super.key,
    required this.role,
    required this.results,
    required this.operations,
    required this.documents,
  });

  final String role;
  final VoidCallback results;
  final VoidCallback operations;
  final VoidCallback documents;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final admin = role == 'admin' || role == 'owner';
    Widget tile(IconData icon, String title, String detail, VoidCallback tap) {
      return SchoolActionCard(
        onTap: tap,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: colors.primaryContainer,
            foregroundColor: colors.onPrimaryContainer,
            child: Icon(icon),
          ),
          title: Text(title),
          subtitle: Text(detail),
          trailing: const Icon(Icons.chevron_right),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (admin || role == 'teacher')
          tile(
            Icons.school_outlined,
            'Examinations',
            admin
                ? 'Papers, results and parent access'
                : 'Assigned classes and marks',
            results,
          )
        else if (role == 'parent' || role == 'student')
          tile(
            Icons.school_outlined,
            role == 'parent' ? 'Parent portal' : 'My results',
            'View published results',
            results,
          ),
        if (admin) ...[
          tile(
            Icons.inventory_2_outlined,
            'Inventory and payroll',
            'Stock, salaries and activity',
            operations,
          ),
          tile(
            Icons.badge_outlined,
            'Student documents',
            'ID cards, leaving certificates and register',
            documents,
          ),
        ],
      ],
    );
  }
}
