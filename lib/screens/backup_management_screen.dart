import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'school_theme.dart';

class BackupManagementScreen extends StatefulWidget {
  const BackupManagementScreen({super.key});

  @override
  State<BackupManagementScreen> createState() => _BackupManagementScreenState();
}

class _BackupManagementScreenState extends State<BackupManagementScreen> {
  bool _scheduled = true;
  bool _working = false;
  String _frequency = 'Daily';
  int _retentionDays = 30;

  final List<String> _backups = [
    'dar_backup_2026-10-28.zip · 18.4 MB · Local demo',
    'dar_backup_2026-10-21.zip · 18.1 MB · Local demo',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/settings');
            }
          },
        ),
        title: const Text('Backup management'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Data protection',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 5),
          Text(
            'Review backup status and local demo history.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.health_and_safety_outlined,
                        color: SchoolColors.green,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'System health',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Spacer(),
                      StatusTag('HEALTHY'),
                    ],
                  ),
                  const Divider(height: 24),
                  _statusLine('Database', 'Connected · demo'),
                  _statusLine('Last backup', '28 Oct 2026, 02:00 AM'),
                  _statusLine('Storage used', '18.4 MB'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _working ? null : _createBackup,
            icon: _working
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: SchoolProgress(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.backup_outlined),
            label: Text(_working ? 'Creating backup…' : 'Create full backup'),
          ),
          const SizedBox(height: 18),
          const SectionHeading('Automatic schedule'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Enable automatic backup'),
                  subtitle: const Text(
                    'Schedule requires a backend integration',
                  ),
                  value: _scheduled,
                  onChanged: (value) => setState(() => _scheduled = value),
                ),
                if (_scheduled)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            itemHeight: null,
                            menuMaxHeight: 360,
                            borderRadius: const BorderRadius.all(Radius.circular(14)),
                            isDense: false,
                            isExpanded: true,
                            initialValue: _frequency,
                            decoration: const InputDecoration(
                              labelText: 'Frequency',
                            ),
                            items: ['Daily', 'Weekly', 'Monthly']
                                .map(
                                  (value) => DropdownMenuItem(
                                    value: value,
                                    child: Text(value),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) => setState(
                              () => _frequency = value ?? _frequency,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            itemHeight: null,
                            menuMaxHeight: 360,
                            borderRadius: const BorderRadius.all(Radius.circular(14)),
                            isDense: false,
                            isExpanded: true,
                            initialValue: _retentionDays,
                            decoration: const InputDecoration(
                              labelText: 'Retention',
                            ),
                            items: [7, 14, 30, 60, 90]
                                .map(
                                  (days) => DropdownMenuItem(
                                    value: days,
                                    child: Text('$days days'),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) =>
                                setState(() => _retentionDays = value ?? 30),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeading('Backup history · ${_backups.length}'),
          if (_backups.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No backups are available.'),
              ),
            )
          else
            for (final backup in _backups)
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.archive_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(backup, style: const TextStyle(fontSize: 13)),
                  subtitle: const Text(
                    'Demo entry. No database file is stored.',
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) {
                      if (action == 'Restore') {
                        _confirmRestore();
                      } else {
                        _showMessage(
                          'Downloading requires a cloud storage integration.',
                        );
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'Download', child: Text('Download')),
                      PopupMenuItem(value: 'Restore', child: Text('Restore')),
                    ],
                  ),
                ),
              ),
          Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Cloud backups and actual database restoration require secure backend and storage integrations.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Future<void> _createBackup() async {
    setState(() => _working = true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;

    setState(() {
      _working = false;
      _backups.insert(
        0,
        'Local demo backup · ${DateTime.now().toIso8601String().substring(0, 10)}',
      );
    });
    _showMessage('Demo entry added. No database file was exported.');
  }

  Future<void> _confirmRestore() async {
    final passwordController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        scrollable: true,
        title: const Text('Confirm restore'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Enter the administrator password to confirm this demo action.',
            ),
            const SizedBox(height: 18),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Administrator password',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              passwordController.text.isNotEmpty,
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    passwordController.dispose();

    if (confirmed == true && mounted) {
      _showMessage(
        'Demo confirmed. Connect a secured restore API to restore data.',
      );
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
