import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/school_reminder_service.dart';
import '../services/supabase_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    this.openAnnouncements,
    this.announcementCount,
  });

  final Future<void> Function(BuildContext)? openAnnouncements;
  final Future<int> Function()? announcementCount;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with WidgetsBindingObserver {
  ReminderInbox? inbox;
  bool loading = false;
  String? error;
  String category = 'all';
  bool unreadOnly = false;
  int? notices;
  late final String? user;
  late final Timer timer;
  StreamSubscription<dynamic>? authSubscription;
  static const categories = {
    'all': 'All',
    'fee': 'Fees',
    'homework': 'Homework',
    'exam': 'Exams & results',
    'calendar': 'Calendar',
  };

  @override
  void initState() {
    super.initState();
    user = SupabaseService.client.auth.currentUser?.id;
    WidgetsBinding.instance.addObserver(this);
    authSubscription = SupabaseService.client.auth.onAuthStateChange.listen((
      _,
    ) {
      if (!mounted || sameSession) return;
      setState(() {
        inbox = null;
        notices = null;
        error = 'Your session has changed. Sign in again.';
      });
    });
    refresh();
    timer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (mounted && ModalRoute.isCurrentOf(context) == true) refresh();
    });
  }

  bool get sameSession =>
      user != null && SupabaseService.client.auth.currentUser?.id == user;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) refresh();
  }

  Future<void> refresh() => update(SchoolReminderService.inbox);
  Future<void> update(Future<ReminderInbox> Function() request) async {
    if (loading || !sameSession) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final next = await request();
      if (!mounted || !sameSession) return;
      setState(() => inbox = next);
    } catch (_) {
      if (mounted) {
        setState(() {
          if (!sameSession) inbox = null;
          error = 'Unable to load or update reminders. Check your connection and retry.';
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
    if (widget.announcementCount != null && sameSession) {
      try {
        final next = await widget.announcementCount!();
        if (mounted && sameSession) setState(() => notices = next);
      } catch (_) {
        // The announcements inbox is still available independently.
      }
    }
  }

  @override
  void dispose() {
    timer.cancel();
    authSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  IconData icon(String value) => switch (value) {
    'fee' => Icons.receipt_long_outlined,
    'homework' => Icons.assignment_outlined,
    'exam' => Icons.school_outlined,
    _ => Icons.event_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final items = (inbox?.items ?? <SchoolReminder>[])
        .where(
          (item) =>
              (category == 'all' || item.category == category) &&
              (!unreadOnly || !item.read),
        )
        .toList();
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Refresh notifications',
            icon: const Icon(Icons.refresh),
            onPressed: loading ? null : refresh,
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: RefreshIndicator(
              onRefresh: refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (widget.openAnnouncements != null)
                    Card(
                      child: ListTile(
                        leading: Badge.count(
                          count: notices ?? 0,
                          isLabelVisible: (notices ?? 0) > 0,
                          child: const Icon(Icons.campaign_outlined),
                        ),
                        title: const Text('School announcements'),
                        subtitle: Text(
                          notices == null
                              ? 'Notices and school broadcasts'
                              : '${notices!} unread announcements',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await widget.openAnnouncements!(context);
                          if (mounted) await refresh();
                        },
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Reminders',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      TextButton(
                        onPressed: loading || (inbox?.count ?? 0) == 0
                            ? null
                            : () => update(SchoolReminderService.readAll),
                        child: const Text('Mark all read'),
                      ),
                    ],
                  ),
                  Text(
                    inbox == null
                        ? 'Fee and academic updates'
                        : '${inbox!.count} unread reminders',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final item in categories.entries)
                        ChoiceChip(
                          label: Text(item.value),
                          selected: category == item.key,
                          onSelected: (_) =>
                              setState(() => category = item.key),
                        ),
                      FilterChip(
                        label: const Text('Unread only'),
                        selected: unreadOnly,
                        onSelected: (v) => setState(() => unreadOnly = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (loading) const LinearProgressIndicator(),
                  if (error != null)
                    Card(
                      child: ListTile(
                        title: Text(error!),
                        trailing: TextButton(
                          onPressed: loading ? null : refresh,
                          child: const Text('Retry'),
                        ),
                      ),
                    ),
                  if (!loading && error == null && items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: Text('No reminders in this view.')),
                    ),
                  for (final item in items)
                    Card(
                      color: item.read ? null : colors.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  icon(item.category),
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ),
                                if (!item.read)
                                  Icon(
                                    Icons.circle,
                                    size: 9,
                                    color: colors.primary,
                                  ),
                              ],
                            ),
                            if (item.body.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(item.body),
                            ],
                            const SizedBox(height: 7),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  item.day,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                if (!item.read)
                                  TextButton(
                                    onPressed: loading
                                        ? null
                                        : () => update(
                                            () => SchoolReminderService.read(
                                              item.key,
                                            ),
                                          ),
                                    child: const Text('Mark read'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
