import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _channel = MethodChannel('school/announcements');
bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<bool?> _invoke(String method) async {
  if (!_android) return null;
  try {
    return await _channel.invokeMethod<bool>(method);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

Future<void> showAnnouncementAlert() async {
  await _invoke('show');
}

class AnnouncementAlerts extends StatefulWidget {
  const AnnouncementAlerts({super.key});

  @override
  State<AnnouncementAlerts> createState() => _AnnouncementAlertsState();
}

class _AnnouncementAlertsState extends State<AnnouncementAlerts>
    with WidgetsBindingObserver {
  bool? enabled;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh([String method = 'status']) async {
    final id = ++generation;
    final value = await _invoke(method);
    if (mounted && id == generation) setState(() => enabled = value);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_android) return const SizedBox.shrink();
    return ListTile(
      leading: const Icon(Icons.notifications_outlined),
      title: const Text('Announcement alerts'),
      subtitle: Text(enabled == true
          ? 'On · Tap to manage in Android settings'
          : enabled == false
              ? 'Off · Tap to enable. Notices remain available here.'
              : 'Tap to check Android settings'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => refresh('configure'),
    );
  }
}
