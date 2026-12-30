import 'package:material_ui/material_ui.dart';
import 'school_theme.dart';

String profileValue(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? 'Not provided' : text;
}

class DirectoryEntry extends StatelessWidget {
  const DirectoryEntry({
    super.key, required this.name, required this.subtitle,
    required this.caption, required this.onOpen, required this.action,
  });

  final String name, subtitle, caption;
  final VoidCallback onOpen;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Row(children: [
        Expanded(child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Monogram(name),
              const SizedBox(width: 12),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: TextStyle(color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Text(caption, style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text('View profile', style: TextStyle(color: scheme.primary)),
                    Icon(Icons.chevron_right, color: scheme.primary, size: 18),
                  ]),
                ],
              )),
            ]),
          ),
        )),
        action,
      ]),
    );
  }
}

class _Monogram extends StatelessWidget {
  const _Monogram(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    final letters = name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty)
        .take(2).map((s) => s.characters.first.toUpperCase()).join();
    return CircleAvatar(
      radius: 22,
      backgroundColor: SchoolColors.gold,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(letters,
          style: const TextStyle(color: Color(0xFF102B50), fontWeight: FontWeight.w900))),
      ),
    );
  }
}

typedef ProfileFields = Map<String, String>;

class DirectoryProfile extends StatefulWidget {
  const DirectoryProfile({
    super.key, required this.title, required this.name, required this.subtitle,
    required this.section, required this.fields, required this.editLabel,
    this.loadContacts,
  });

  final String title, name, subtitle, section, editLabel;
  final ProfileFields fields;
  final Future<ProfileFields> Function()? loadContacts;

  @override
  State<DirectoryProfile> createState() => _DirectoryProfileState();
}

class _DirectoryProfileState extends State<DirectoryProfile> {
  late Future<ProfileFields>? contacts = widget.loadContacts?.call();

  Widget group(String heading, ProfileFields fields) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(heading, style: theme.textTheme.titleMedium),
      const SizedBox(height: 10),
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 520 && MediaQuery.textScalerOf(context).scale(16) <= 21;
            return Wrap(spacing: 20, runSpacing: 18, children: [
              for (final item in fields.entries)
                SizedBox(
                  width: wide ? (box.maxWidth - 20) / 2 : box.maxWidth,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item.key, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 4),
                    Text(profileValue(item.value), style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600,
                    )),
                  ]),
                ),
            ]);
          }),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: SafeArea(child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(colors: [Color(0xFF102B50), Color(0xFF185ABD)]),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Monogram(widget.name),
              const SizedBox(height: 16),
              Text(widget.name, style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800, fontSize: 24,
              )),
              const SizedBox(height: 6),
              Text(widget.subtitle, style: const TextStyle(
                color: SchoolColors.gold, fontWeight: FontWeight.w700,
              )),
            ]),
          ),
          const SizedBox(height: 22),
          group(widget.section, widget.fields),
          if (widget.loadContacts != null) ...[
            const SizedBox(height: 20),
            FutureBuilder<ProfileFields>(
              future: contacts,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator();
                }
                if (snapshot.hasError || !snapshot.hasData) {
                  return Column(children: [
                    const Text('Contact details could not be loaded.'),
                    TextButton.icon(
                      onPressed: () => setState(() { contacts = widget.loadContacts!(); }),
                      icon: const Icon(Icons.refresh), label: const Text('Retry'),
                    ),
                  ]);
                }
                return group('Family & contacts', snapshot.data!);
              },
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(widget.editLabel, textAlign: TextAlign.center),
          ),
        ]),
      )),
    )),
  );
}
