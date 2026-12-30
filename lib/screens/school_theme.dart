import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';

class SchoolColors {
  static const ink = Color(0xFF102B50);
  static const blue = Color(0xFF185ABD);
  static const gold = Color(0xFFFFCA28);
  static const paper = Color(0xFFF5F7FC);
  static const white = Color(0xFFFFFFFF);
  static const muted = Color(0xFF66788E);
  static const line = Color(0xFFE3EAF4);
  static const green = Color(0xFF16A66A);
  static const red = Color(0xFFE5484D);
  static const amber = Color(0xFFF59E0B);
}

abstract final class SchoolLayout {
  static const gap = 12.0;
  static const radius = 18.0;
  static double gutter(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width < 370
        ? 12
        : width < 700
        ? 18
        : 28;
  }

  static int columns(
    BuildContext context,
    double width, {
    double minWidth = 158,
    int limit = 4,
  }) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return ((width + gap) / (minWidth * scale.clamp(1, 2.5) + gap))
        .floor()
        .clamp(1, limit);
  }
}

// Keep saturated brand colours for decoration and use darker/lighter inks on surfaces.
Color schoolInk(BuildContext context, Color accent) {
  final c = Theme.of(context).colorScheme;
  final dark = c.brightness == Brightness.dark;
  if (accent == SchoolColors.green) {
    return dark ? const Color(0xFF72E8B1) : const Color(0xFF00633F);
  }
  if (accent == SchoolColors.red) {
    return dark ? const Color(0xFFFFB4B4) : const Color(0xFFA21D32);
  }
  if (accent == SchoolColors.gold || accent == SchoolColors.amber) {
    return dark ? SchoolColors.gold : const Color(0xFF704600);
  }
  if (accent == SchoolColors.muted) return c.onSurfaceVariant;
  return accent == SchoolColors.blue ? c.primary : accent;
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
    surface: dark ? const Color(0xFF132238) : Colors.white,
    primaryContainer: dark ? const Color(0xFF193B66) : const Color(0xFFE5EFFF),
    onPrimaryContainer: dark ? const Color(0xFFD4E6FF) : SchoolColors.ink,
    secondaryContainer: dark
        ? const Color(0xFF503D13)
        : const Color(0xFFFFE9A4),
    onSecondaryContainer: dark ? const Color(0xFFFFE9A4) : SchoolColors.ink,
    onSurface: dark ? const Color(0xFFEDF3FF) : SchoolColors.ink,
    onSurfaceVariant: dark ? const Color(0xFFB7C7DD) : const Color(0xFF485D76),
    outlineVariant: dark ? const Color(0xFF384C64) : SchoolColors.line,
  );
  final canvas = dark ? const Color(0xFF091322) : SchoolColors.paper;
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final text = base.textTheme;
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: scheme.outline),
  );
  final panel = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(SchoolLayout.radius),
  );
  final action = ButtonStyle(
    backgroundBuilder: schoolFace,
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    ),
    minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    textStyle: const WidgetStatePropertyAll(
      TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: .1),
    ),
    animationDuration: SchoolMotion.up,
    side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
      if (states.contains(WidgetState.focused)) {
        return BorderSide(color: scheme.primary, width: 2);
      }
      return null;
    }),
  );
  final raised = action.copyWith(
    backgroundBuilder: (context, states, child) =>
        schoolFace(context, states, child, raised: true),
    side: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: scheme.onPrimary, width: 2)
          : BorderSide.none,
    ),
    shadowColor: WidgetStatePropertyAll(Colors.black.withValues(alpha: .26)),
    elevation: WidgetStateProperty.resolveWith<double>((states) {
      if (states.contains(WidgetState.disabled) ||
          states.contains(WidgetState.pressed)) {
        return 0;
      }
      return states.contains(WidgetState.hovered) ? 6 : 3;
    }),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: canvas,
    cardColor: scheme.surface,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    badgeTheme: const BadgeThemeData(
      backgroundColor: SchoolColors.gold,
      textColor: SchoolColors.ink,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      shape: panel,
      backgroundColor: SchoolColors.gold,
      foregroundColor: SchoolColors.ink,
      elevation: 4,
      highlightElevation: 0,
      hoverElevation: 6,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.primary,
      minVerticalPadding: 10,
      titleTextStyle: text.titleSmall?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
      subtitleTextStyle: text.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
        height: 1.4,
      ),
      shape: panel,
    ),
    dataTableTheme: DataTableThemeData(
      headingRowColor: WidgetStatePropertyAll(scheme.primaryContainer),
      headingTextStyle: text.labelLarge?.copyWith(
        color: scheme.onPrimaryContainer,
        fontWeight: FontWeight.w800,
      ),
      dataRowMinHeight: 56,
      dataRowMaxHeight: double.infinity,
      columnSpacing: 24,
      horizontalMargin: 16,
      dividerThickness: 1,
    ),
    popupMenuTheme: PopupMenuThemeData(
      shape: panel, color: scheme.surface, elevation: 5,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      shape: panel,
      actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
      titleTextStyle: text.titleLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w800,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      shape: panel,
      contentTextStyle: text.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: scheme.surface,
      shape: panel,
      headerBackgroundColor: SchoolColors.ink,
      headerForegroundColor: Colors.white,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: scheme.primary,
      unselectedLabelColor: scheme.onSurfaceVariant,
      indicatorColor: scheme.primary,
      dividerColor: scheme.outlineVariant,
    ),
    expansionTileTheme: ExpansionTileThemeData(
      iconColor: scheme.primary,
      collapsedIconColor: scheme.onSurfaceVariant,
      shape: panel,
      collapsedShape: panel,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surface,
      selectedColor: scheme.secondaryContainer,
      checkmarkColor: scheme.onSecondaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      side: BorderSide(color: scheme.outlineVariant),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.primaryContainer,
    ),
    filledButtonTheme: FilledButtonThemeData(style: raised),
    elevatedButtonTheme: ElevatedButtonThemeData(style: raised),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: action.copyWith(
        side: WidgetStateProperty.resolveWith<BorderSide>((states) {
          final focused = states.contains(WidgetState.focused);
          return BorderSide(
            color: states.contains(WidgetState.disabled)
                ? scheme.outlineVariant
                : focused ? scheme.primary : scheme.primary.withValues(alpha: .58),
            width: focused ? 2 : 1,
          );
        }),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: action.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size.square(48)),
        backgroundBuilder: schoolFace,
        side: action.side,
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    ),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final platform in TargetPlatform.values)
          platform: const SchoolTransitions(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      toolbarHeight: 68,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: SchoolColors.gold,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? SchoolColors.ink
              : scheme.onSurfaceVariant,
        ),
      ),
      height: 72,
    ),
    textTheme: text.copyWith(
      headlineSmall: text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.5,
      ),
      titleLarge: text.titleLarge?.copyWith(
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      bodyMedium: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
    ),
    inputDecorationTheme: InputDecorationTheme(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      errorMaxLines: 6,
      helperMaxLines: 4,
      alignLabelWithHint: true,
      floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) {
        final color = states.contains(WidgetState.error)
            ? scheme.error
            : states.contains(WidgetState.focused)
            ? scheme.primary
            : scheme.onSurfaceVariant;
        return TextStyle(color: color, fontWeight: FontWeight.w700);
      }),
      errorBorder: border.copyWith(borderSide: BorderSide(color: scheme.error)),
      focusedErrorBorder: border.copyWith(
        borderSide: BorderSide(color: scheme.error, width: 2),
      ),
      filled: true,
      fillColor: scheme.surface,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 1,
      shadowColor: SchoolColors.ink.withValues(alpha: .12),
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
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
      padding: EdgeInsets.fromLTRB(
        SchoolLayout.gutter(context), 18, SchoolLayout.gutter(context),
        18 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        SchoolEntrance(
          child: Row(
            children: [
              Container(
                width: 5,
                height: 26,
                decoration: BoxDecoration(
                  color: SchoolColors.gold,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ],
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 5),
          Text(subtitle!, style: Theme.of(context).textTheme.bodyMedium),
        ],
        const SizedBox(height: 21),
        ...children,
      ],
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {this.trailing, super.key});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          ?trailing,
        ],
      ),
    );
  }
}

/// A ListTile limits the height of trailing widgets. Give text actions
/// their own line on compact layouts, outside that height constraint.
class SchoolActionTile extends StatelessWidget {
  const SchoolActionTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.onTap,
    this.isThreeLine = false,
    this.trailing,
  });
  final Widget title;
  final Widget? subtitle, leading, trailing;
  final VoidCallback? onTap;
  final bool isThreeLine;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final stack = trailing != null && (bounds.maxWidth < 480 || scale > 1.2);
      final tile = ListTile(
        title: title,
        subtitle: subtitle,
        leading: leading,
        onTap: onTap,
        isThreeLine: isThreeLine,
        trailing: stack ? null : trailing,
      );
      if (!stack) return tile;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          tile,
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: trailing!,
          ),
        ],
      );
    },
  );
}

class StatusTag extends StatelessWidget {
  const StatusTag(this.label, {this.color = SchoolColors.green, super.key});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: schoolInk(context, color),
          fontSize: 12,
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
            Container(width: 24, height: 3, color: accent),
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
  const SchoolStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.note = '',
    this.color = SchoolColors.blue,
  });
  final String title, value, note;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: .10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: schoolInk(context, color), size: 19),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            note,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ],
      ],
    ),
  );
}

/// Two columns on wide screens, one column on compact phones.
class SchoolStatsGrid extends StatelessWidget {
  const SchoolStatsGrid({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = SchoolLayout.columns(
        context,
        constraints.maxWidth,
        limit: constraints.maxWidth >= 850 ? 4 : 2,
      );
      const gap = SchoolLayout.gap;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: children
            .map(
              (child) => SizedBox(
                width: (constraints.maxWidth - gap * (columns - 1)) / columns,
                child: child,
              ),
            )
            .toList(),
      );
    },
  );
}

class SchoolBanner extends StatelessWidget {
  const SchoolBanner({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
  final String title, subtitle;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: SchoolColors.blue,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: SchoolColors.gold,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: SchoolColors.ink, size: 25),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: const TextStyle(color: Color(0xFFDCE9F8), fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class SchoolLinkGrid extends StatelessWidget {
  const SchoolLinkGrid({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final n = SchoolLayout.columns(
        context,
        box.maxWidth,
        minWidth: 290,
        limit: 3,
      );
      final width = (box.maxWidth - SchoolLayout.gap * (n - 1)) / n;
      return Wrap(
        spacing: SchoolLayout.gap,
        runSpacing: 4,
        children: [
          for (var i = 0; i < children.length; i++)
            SizedBox(
              width: width,
              child: SchoolEntrance(delay: 35 * (i % 4), child: children[i]),
            ),
        ],
      );
    },
  );
}
