import 'package:material_ui/material_ui.dart';

import 'school_shell.dart';
import 'design_foundation.dart';
import 'school_theme.dart';

class SystemSettingsScreen extends StatefulWidget {
  const SystemSettingsScreen({super.key});

  @override
  State<SystemSettingsScreen> createState() => _SystemSettingsScreenState();
}

class _SystemSettingsScreenState extends State<SystemSettingsScreen> {
  bool _notifications = true;

  @override
  Widget build(BuildContext context) {
    return SchoolPage(
      title: 'System settings',
      child: PageContent(
        title: 'System settings',
        subtitle: 'Preferences for this device',
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Notifications'),
                  subtitle: const Text('Receive school announcements'),
                  value: _notifications,
                  secondary: const Icon(Icons.notifications_outlined),
                  onChanged: (value) {
                    setState(() => _notifications = value);
                  },
                ),
                const Divider(indent: 14, endIndent: 14),
                const ListTile(
                  leading: Icon(Icons.palette_outlined),
                  trailing: AppearanceMenu(),
                  title: Text('Appearance'),
                  subtitle: Text('School theme'),
                ),
                const Divider(indent: 14, endIndent: 14),
                const ListTile(
                  leading: Icon(Icons.shield_outlined),
                  title: Text('Account security'),
                  subtitle: Text('Managed by your school administrator'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
