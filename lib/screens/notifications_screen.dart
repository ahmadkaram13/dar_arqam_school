import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'school_theme.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _Notice {
  _Notice(this.title, this.body, this.category);

  final String title;
  final String body;
  final String category;
  bool read = false;
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _tab = 0;

  final _tabs = ['All', 'Fee reminders', 'Academic alerts', 'Broadcast center'];

  final List<_Notice> _notices = [
    _Notice(
      'October fee due soon',
      'Ayesha Khan · payment due 10 Nov 2026',
      'Fee reminder',
    ),
    _Notice(
      'Mid-term results published',
      'Grade 6 results are now available.',
      'Academic alert',
    ),
    _Notice(
      'Parent-teacher meeting',
      'Meeting scheduled for Friday at 10:00 AM.',
      'Academic alert',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final visibleNotices = _notices.where((notice) {
      return _tab == 0 ||
          (_tab == 1 && notice.category == 'Fee reminder') ||
          (_tab == 2 && notice.category == 'Academic alert');
    }).toList();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'New broadcast',
            onPressed: _createBroadcast,
            icon: const Icon(Icons.campaign_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'Updates & announcements',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(
                _tabs.length,
                (index) => Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: ChoiceChip(
                    label: Text(_tabs[index]),
                    selected: _tab == index,
                    onSelected: (_) {
                      if (index == 3) {
                        _createBroadcast();
                      } else {
                        setState(() => _tab = index);
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_tab == 3)
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.campaign_outlined,
                  color: SchoolColors.gold,
                ),
                title: const Text('Create announcement'),
                subtitle: const Text('Compose a message for an audience.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _createBroadcast,
              ),
            )
          else if (visibleNotices.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'You’re all caught up.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            for (final notice in visibleNotices)
              Card(
                child: SchoolActionTile(
                  onTap: () => setState(() => notice.read = true),
                  leading: Icon(
                    notice.read
                        ? Icons.notifications_none
                        : Icons.notifications_active_outlined,
                    color: notice.read
                        ? Theme.of(context).colorScheme.onSurfaceVariant
                        : SchoolColors.blue,
                  ),
                  title: Text(
                    notice.title,
                    style: TextStyle(
                      fontWeight: notice.read
                          ? FontWeight.normal
                          : FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '${notice.body}\n'
                    '${notice.category} · ${notice.read ? 'Read' : 'Just now'}',
                  ),
                  isThreeLine: true,
                  trailing: TextButton(
                    onPressed: () => context.push(
                      notice.category == 'Fee reminder'
                          ? '/fees/voucher'
                          : '/parent/student',
                    ),
                    child: Text(
                      notice.category == 'Fee reminder'
                          ? 'View voucher'
                          : 'View',
                    ),
                  ),
                ),
              ),
          if (_tab == 3)
            Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Live broadcast delivery requires FCM and/or SMS API credentials.',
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

  Future<void> _createBroadcast() async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final bodyController = TextEditingController();
    String audience = 'All';
    String priority = 'Normal';

    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          actionsOverflowButtonSpacing: 8,
          title: const Text('New broadcast'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    itemHeight: null,
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    isDense: false,
                    isExpanded: true,
                    initialValue: audience,
                    decoration: const InputDecoration(labelText: 'Audience'),
                    items:
                        ['All', 'Specific class', 'All defaulters', 'Teachers']
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                            )
                            .toList(),
                    onChanged: (value) =>
                        setDialogState(() => audience = value ?? audience),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: titleController,
                    decoration: const InputDecoration(labelText: 'Title'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a title'
                        : null,
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: bodyController,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Message'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a message'
                        : null,
                  ),
                  const SizedBox(height: 18),
                  DropdownButtonFormField<String>(
                    itemHeight: null,
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    isDense: false,
                    isExpanded: true,
                    initialValue: priority,
                    decoration: const InputDecoration(labelText: 'Priority'),
                    items: ['Normal', 'High', 'Urgent']
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setDialogState(() => priority = value ?? priority),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Send demo'),
            ),
          ],
        ),
      ),
    );

    final title = titleController.text.trim();
    final body = bodyController.text.trim();
    titleController.dispose();
    bodyController.dispose();

    if (sent == true && mounted) {
      setState(() => _notices.insert(0, _Notice(title, body, 'Broadcast')));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Broadcast added locally. Connect push/SMS delivery for live sending.',
          ),
        ),
      );
    }
  }
}
