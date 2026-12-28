import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';

class SchoolColors {
  static const ink = Color(0xFF17345C);
  static const blue = Color(0xFF174A8B);
  static const gold = Color(0xFFF4C542);
  static const paper = Color(0xFFF6F9FE);
  static const white = Color(0xFFFFFFFF);
  static const muted = Color(0xFF66788E);
  static const line = Color(0xFFE3EAF4);
  static const green = Color(0xFF168462);
  static const red = Color(0xFFC6454D);
  static const amber = Color(0xFFB67A08);
}

final schoolTheme = _theme(Brightness.light);
final schoolDarkTheme = _theme(Brightness.dark);

ThemeData _theme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: SchoolColors.blue,
    brightness: brightness,
    primary: dark ? const Color(0xFFA9CDFF) : SchoolColors.blue,
    onPrimary: dark ? const Color(0xFF092D55) : Colors.white,
    secondary: dark ? SchoolColors.gold : const Color(0xFF745100),
    onSecondary: dark ? SchoolColors.ink : Colors.white,
    surface: dark ? const Color(0xFF172436) : Colors.white,
    onSurface: dark ? const Color(0xFFEDF3FF) : SchoolColors.ink,
    onSurfaceVariant: dark ? const Color(0xFFB7C7DD) : const Color(0xFF485D76),
    outlineVariant: dark ? const Color(0xFF384C64) : SchoolColors.line,
  );
  final canvas = dark ? const Color(0xFF0C1625) : SchoolColors.paper;
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final text = base.textTheme;
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: scheme.outline),
  );
  final action = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    textStyle: const WidgetStatePropertyAll(TextStyle(
      fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: .1,
    )),
    animationDuration: const Duration(milliseconds: 110),
    side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
      if (states.contains(WidgetState.focused)) {
        return BorderSide(color: scheme.secondaryContainer, width: 2);
      }
      return null;
    }),
  );
  final raised = action.copyWith(
    shadowColor: WidgetStatePropertyAll(Colors.black.withValues(alpha: .48)),
    elevation: WidgetStateProperty.resolveWith<double>((states) {
      if (states.contains(WidgetState.disabled) ||
          states.contains(WidgetState.pressed)) {
        return 0;
      }
      return states.contains(WidgetState.hovered) ? 6 : 3;
    }),
  );
  return ThemeData(
    useMaterial3: true, colorScheme: scheme,
    scaffoldBackgroundColor: canvas,
    filledButtonTheme: FilledButtonThemeData(style: raised),
    elevatedButtonTheme: ElevatedButtonThemeData(style: raised),
    outlinedButtonTheme: OutlinedButtonThemeData(style: action),
    textButtonTheme: TextButtonThemeData(style: action.copyWith(
      minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
    )),
    iconButtonTheme: IconButtonThemeData(style: ButtonStyle(
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    )),
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      for (final platform in TargetPlatform.values)
        platform: const SchoolTransitions(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: canvas, foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent, elevation: 0, toolbarHeight: 68,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.secondaryContainer,
      height: 72,
    ),
    textTheme: text.copyWith(
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.5),
      titleLarge: text.titleLarge?.copyWith(fontSize: 19, fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      bodyMedium: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: scheme.surface, border: border, enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: BorderSide(color: scheme.primary, width: 2)),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface, elevation: 0, margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1, space: 1),
  );
}

class PageContent extends StatelessWidget {
  const PageContent({
    required this.title,
    this.subtitle,
    required this.children,
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        SchoolEntrance(
          child: Row(children: [
            Container(
              width: 5, height: 26,
              decoration: BoxDecoration(
                color: SchoolColors.gold,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: Theme.of(context).textTheme.headlineSmall)),
          ]),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 5),
          Text(
            subtitle!,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
        const SizedBox(height: 21),
        ...children,
      ],
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(
      this.title, {
        this.trailing,
        super.key,
      });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class StatusTag extends StatelessWidget {
  const StatusTag(
      this.label, {
        this.color = SchoolColors.green,
        super.key,
      });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class MetricTile extends StatelessWidget {
  const MetricTile({
    required this.label,
    required this.value,
    required this.note,
    this.accent = SchoolColors.gold,
    super.key,
  });

  final String label;
  final String value;
  final String note;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 24,
              height: 3,
              color: accent,
            ),
            const SizedBox(height: 13),
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 0.9,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              value,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              note,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// Responsive stat card used across the existing screens.
class SchoolStatCard extends StatelessWidget {
  const SchoolStatCard({super.key, required this.title, required this.value,
    required this.icon, this.note = '', this.color = SchoolColors.blue});
  final String title, value, note;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text(title, maxLines: 2,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12,
          fontWeight: FontWeight.w600))),
        Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(
          color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 19))]),
      const SizedBox(height: 8),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
        child: Text(value, style: TextStyle(color: Theme.of(context).colorScheme.onSurface,
          fontSize: 25, fontWeight: FontWeight.w800))),
      if (note.isNotEmpty) ...[const SizedBox(height: 3),
        Text(note, maxLines: 2, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11))],
    ]),
  );
}

/// Two columns on wide screens, one column on compact phones.
class SchoolStatsGrid extends StatelessWidget {
  const SchoolStatsGrid({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final columns = constraints.maxWidth >= 850 ? 4 : 2;
    final gap = 10.0;
    return Wrap(spacing: gap, runSpacing: gap, children: children.map((child) =>
      SizedBox(width: (constraints.maxWidth - gap * (columns - 1)) / columns,
        child: child)).toList());
  });
}

class SchoolBanner extends StatelessWidget {
  const SchoolBanner({super.key, required this.title, required this.subtitle,
    required this.icon});
  final String title, subtitle;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity, padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: SchoolColors.blue, borderRadius: BorderRadius.circular(18)),
    child: Row(children: [
      Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(
        color: SchoolColors.gold, borderRadius: BorderRadius.circular(13)),
        child: Icon(icon, color: SchoolColors.ink, size: 25)),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 5), Text(subtitle, style: const TextStyle(color: Color(0xFFDCE9F8), fontSize: 12)),
      ])),
    ]),
  );
}
