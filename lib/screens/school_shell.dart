import 'campus_hub.dart';
import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';

import 'school_theme.dart';

import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../services/school_access.dart';

class SchoolPage extends StatelessWidget {
  const SchoolPage({
    required this.title,
    required this.child,
    this.action,
    this.leading,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? action;
  final Widget? leading;

  static const List<String> _paths = [
    '/home',
    '/students',
    '/attendance',
    '/fees',
    '/reports',
  ];

  static const List<String> _labels = [
    'Overview',
    'Students',
    'Attendance',
    'Fees',
    'Reports',
  ];

  static const List<IconData> _icons = [
    Icons.grid_view_rounded,
    Icons.people_alt_outlined,
    Icons.fact_check_outlined,
    Icons.account_balance_wallet_outlined,
    Icons.insert_chart_outlined_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final role = SchoolRoleScope.roleOf(context);

    final destinations = [
      for (var i = 0; i < _paths.length; i++)
        if (SchoolAccess.canOpen(role, _paths[i])) i,
    ];

    final route = ModalRoute.of(context)?.settings.name;

    final currentRoute = route == '/' || route == null
        ? SchoolAccess.landingPath(role)
        : route;

    final selected = destinations.indexWhere(
      (index) => currentRoute == _paths[index],
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: leading,
        titleSpacing: 8,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: SchoolColors.ink,
                  borderRadius: BorderRadius.all(Radius.circular(11)),
                ),
                child: const Text(
                  'د',
                  style: TextStyle(
                    color: SchoolColors.gold,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'DAR-E-ARQAM',
                    style: TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'SCHOOL MANAGEMENT',
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 1.1,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          const CampusBell(),
          const AppearanceMenu(),
          ?action,
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final leave = await showDialog<bool>(
                context: context,
                builder: (dialog) => AlertDialog(
                  icon: const Icon(Icons.logout_rounded),
                  title: const Text('Sign out?'),
                  content: const Text(
                    'You will need to sign in to access your school again.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              );
              if (leave != true || !context.mounted) return;
              try {
                await Get.find<AuthController>().logout();
                if (context.mounted) {
                  Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Sign out failed. Try again.'),
                    ),
                  );
                }
              }
            },
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: Semantics(
        label: title,
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: child,
            ),
          ),
        ),
      ),
      bottomNavigationBar: destinations.length < 2
          ? null
          : NavigationBar(
              labelBehavior:
                  MediaQuery.sizeOf(context).width < 420 ||
                      MediaQuery.textScalerOf(context).scale(14) > 17
                  ? NavigationDestinationLabelBehavior.onlyShowSelected
                  : NavigationDestinationLabelBehavior.alwaysShow,
              selectedIndex: selected < 0 ? 0 : selected,
              onDestinationSelected: (index) {
                final path = _paths[destinations[index]];

                if (currentRoute == path) return;

                Navigator.pushNamedAndRemoveUntil(
                  context,
                  path,
                  (route) => route.settings.name == '/',
                );
              },
              destinations: [
                for (final index in destinations)
                  NavigationDestination(
                    icon: Icon(_icons[index]),
                    label: _labels[index],
                  ),
              ],
            ),
    );
  }
}
