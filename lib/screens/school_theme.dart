
import 'package:flutter/material.dart';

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

final schoolTheme = ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: SchoolColors.paper,
  colorScheme: ColorScheme.fromSeed(
    seedColor: SchoolColors.blue,
    primary: SchoolColors.blue,
    secondary: SchoolColors.gold,
    surface: SchoolColors.white,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: SchoolColors.paper,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    toolbarHeight: 68,
  ),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: SchoolColors.white,
    indicatorColor: const Color(0xFFFFE9A6),
    height: 68,
    labelTextStyle: WidgetStateProperty.resolveWith((states) {
      return TextStyle(
        fontSize: 10,
        fontWeight: states.contains(WidgetState.selected)
            ? FontWeight.w700
            : FontWeight.w500,
        color: states.contains(WidgetState.selected)
            ? SchoolColors.ink
            : SchoolColors.muted,
      );
    }),
  ),
  textTheme: const TextTheme(
    headlineMedium: TextStyle(
      color: SchoolColors.ink,
      fontSize: 29,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.7,
    ),
    headlineSmall: TextStyle(
      color: SchoolColors.ink,
      fontSize: 23,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
    ),
    titleLarge: TextStyle(
      color: SchoolColors.ink,
      fontSize: 18,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: TextStyle(
      color: SchoolColors.ink,
      fontSize: 15,
      fontWeight: FontWeight.w700,
    ),
    bodyLarge: TextStyle(
      color: SchoolColors.ink,
      fontSize: 15,
    ),
    bodyMedium: TextStyle(
      color: SchoolColors.muted,
      fontSize: 13,
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: SchoolColors.white,
    hintStyle: const TextStyle(color: SchoolColors.muted),
    contentPadding: const EdgeInsets.symmetric(
      horizontal: 15,
      vertical: 13,
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: SchoolColors.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: SchoolColors.line),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(
        color: SchoolColors.blue,
        width: 1.3,
      ),
    ),
  ),
  cardTheme: CardThemeData(
    color: SchoolColors.white,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: SchoolColors.line),
    ),
  ),
  dividerTheme: const DividerThemeData(
    color: SchoolColors.line,
    thickness: 1,
    space: 1,
  ),
);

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
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall,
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
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 0.9,
                color: SchoolColors.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              value,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w700,
                color: SchoolColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              note,
              style: const TextStyle(
                fontSize: 11,
                color: SchoolColors.muted,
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
    decoration: BoxDecoration(color: SchoolColors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: SchoolColors.line)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text(title, maxLines: 2,
        style: const TextStyle(color: SchoolColors.muted, fontSize: 12,
          fontWeight: FontWeight.w600))),
        Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(
          color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 19))]),
      const SizedBox(height: 8),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
        child: Text(value, style: const TextStyle(color: SchoolColors.ink,
          fontSize: 25, fontWeight: FontWeight.w800))),
      if (note.isNotEmpty) ...[const SizedBox(height: 3),
        Text(note, maxLines: 2, style: const TextStyle(color: SchoolColors.muted, fontSize: 11))],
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
