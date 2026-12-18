import 'package:flutter/material.dart';

import 'school_theme.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';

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

  int _selectedIndex(BuildContext context) {
    final currentRoute = ModalRoute.of(context)?.settings.name;

    if (currentRoute == null) return 0;

    final index = _paths.indexWhere(
          (path) =>
      currentRoute == path ||
          (path != '/home' && currentRoute.startsWith('$path/')),
    );

    return index < 0 ? 0 : index;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedIndex(context);

    return Scaffold(
      backgroundColor: SchoolColors.paper,
      appBar: AppBar(
        leading: leading,
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: SchoolColors.ink,
                shape: BoxShape.circle,
              ),
              child: const Text(
                'د',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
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
                    color: SchoolColors.muted,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          ?action,
          IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout), onPressed: () async {
            try {
              await Get.find<AuthController>().logout();
              if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
            } catch (_) {
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign out failed. Try again.')));
            }
          }),
          const SizedBox(width: 10),
        ],
      ),
      body: Semantics(
        label: title,
        child: SafeArea(child: child),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (index) {
          if (index == selected) return;

          Navigator.pushNamedAndRemoveUntil(
            context,
            _paths[index],
                (route) => route.settings.name == '/',
          );
        },
        destinations: List.generate(
          _labels.length,
              (index) => NavigationDestination(
            icon: Icon(_icons[index]),
            label: _labels[index],
          ),
        ),
      ),
    );
  }
}