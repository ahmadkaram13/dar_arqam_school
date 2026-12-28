import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:material_ui/material_ui.dart';

final schoolMode = ValueNotifier<ThemeMode>(ThemeMode.system);
const _boxName = 'school_appearance';
const _key = 'theme_mode';

Future<void> restoreSchoolMode() async {
  final box = await Hive.openBox<String>(_boxName);
  schoolMode.value = ThemeMode.values.firstWhere(
    (mode) => mode.name == box.get(_key),
    orElse: () => ThemeMode.system,
  );
}

Future<void> saveSchoolMode(ThemeMode mode) async {
  await Hive.box<String>(_boxName).put(_key, mode.name);
  schoolMode.value = mode;
}

class AppearanceMenu extends StatelessWidget {
  const AppearanceMenu({super.key});

  @override
  Widget build(BuildContext context) => PopupMenuButton<ThemeMode>(
    tooltip: 'Appearance',
    icon: const Icon(Icons.brightness_6_outlined),
    initialValue: schoolMode.value,
    onSelected: (mode) async {
      try {
        await saveSchoolMode(mode);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not save appearance.')),
          );
        }
      }
    },
    itemBuilder: (_) => [
      for (final mode in ThemeMode.values)
        CheckedPopupMenuItem(
          value: mode,
          checked: mode == schoolMode.value,
          child: Text(switch (mode) {
            ThemeMode.system => 'Use device setting',
            ThemeMode.light => 'Light',
            ThemeMode.dark => 'Dark',
          }),
        ),
    ],
  );
}

class SchoolTransitions extends PageTransitionsBuilder {
  const SchoolTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context) || route.isFirst) return child;
    final progress = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: progress,
      child: SlideTransition(
        position: progress.drive(Tween<Offset>(
          begin: const Offset(0, .035),
          end: Offset.zero,
        )),
        child: child,
      ),
    );
  }
}

class SchoolButton extends StatefulWidget {
  const SchoolButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  State<SchoolButton> createState() => _SchoolButtonState();
}

class _SchoolButtonState extends State<SchoolButton> {
  final states = WidgetStatesController();
  final visuals = ValueNotifier((pressed: false, focused: false));
  bool refreshQueued = false;

  @override
  void initState() {
    super.initState();
    states.addListener(_queueVisualRefresh);
  }

  void _queueVisualRefresh() {
    // ButtonStyleButton can notify during didUpdateWidget.
    if (refreshQueued) return;
    refreshQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      refreshQueued = false;
      visuals.value = (
        pressed: states.value.contains(WidgetState.pressed),
        focused: states.value.contains(WidgetState.focused),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    states.removeListener(_queueVisualRefresh);
    visuals.dispose();
    states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final enabled = !widget.busy && widget.onPressed != null;
    final duration = reduced ? Duration.zero : const Duration(milliseconds: 95);
    const radius = BorderRadius.all(Radius.circular(14));
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AnimatedBuilder(
        animation: visuals,
        builder: (_, child) {
          final pressed = enabled && visuals.value.pressed;
          final focused = enabled && visuals.value.focused;
          return AnimatedContainer(
            duration: duration,
            transform: Matrix4.translationValues(0, pressed && !reduced ? 3 : 0, 0),
            foregroundDecoration: const BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)],
                stops: [0, .25],
              ),
            ),
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                if (focused) BoxShadow(color: scheme.primary, spreadRadius: 3),
                if (enabled)
                  BoxShadow(
                    color: pressed ? Colors.transparent : const Color(0xFFA46C08),
                    offset: const Offset(0, 4),
                  ),
              ],
            ),
            child: child,
          );
        },
        child: FilledButton(
          statesController: states,
          onPressed: enabled ? widget.onPressed : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size(96, 48),
            backgroundColor: const Color(0xFFF7CA50),
            foregroundColor: const Color(0xFF102B50),
            disabledBackgroundColor: scheme.surfaceContainerHighest,
            disabledForegroundColor: scheme.onSurfaceVariant,
            shape: const RoundedRectangleBorder(borderRadius: radius),
            animationDuration: duration,
            side: enabled ? const BorderSide(color: Color(0x88FFFFFF)) : BorderSide.none,
          ),
          child: widget.busy
              ? Semantics(
                  liveRegion: true,
                  label: '${widget.label} in progress',
                  child: reduced
                      ? const Text('Please wait…')
                      : SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2, color: scheme.onSurface,
                          ),
                        ),
                )
              : Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}

class SchoolSkeleton extends StatelessWidget {
  const SchoolSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading overview',
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final height in const <double>[28, 140, 86, 86])
          Container(
            height: height,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
      ],
    ),
  );
}

/// A one-shot entrance. Ordinary data refreshes keep the same animation state.
class SchoolEntrance extends StatelessWidget {
  const SchoolEntrance({super.key, required this.child, this.delay = 0});

  final Widget child;
  final int delay;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 300 + delay),
      curve: Interval(delay / (300 + delay), 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (_, value, content) => Transform.translate(
        offset: Offset(0, 14 * (1 - value)),
        child: Opacity(opacity: value, child: content),
      ),
    );
  }
}

class AccessEntrance extends StatelessWidget {
  const AccessEntrance({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final colors = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 720),
      child: child,
      builder: (context, t, content) {
        final reveal = const Interval(.48, 1, curve: Curves.easeOutCubic).transform(t);
        final pop = const Interval(0, .42, curve: Curves.easeOutBack).transform(t);
        return Stack(fit: StackFit.expand, children: [
          IgnorePointer(
            ignoring: t < 1,
            child: Transform.scale(scale: .98 + .02 * reveal, child: content),
          ),
          if (t < 1)
            IgnorePointer(
              child: Opacity(
                opacity: 1 - reveal,
                child: ColoredBox(
                  color: colors.surface,
                  child: Center(
                    child: Transform.scale(
                      scale: .75 + .25 * pop,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const CircleAvatar(
                          radius: 34,
                          backgroundColor: Color(0xFFF7CA50),
                          child: Icon(Icons.check_rounded, size: 44, color: Color(0xFF102B50)),
                        ),
                        const SizedBox(height: 16),
                        Text('Welcome back', style: Theme.of(context).textTheme.headlineSmall),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ]);
      },
    );
  }
}

class SchoolActionCard extends StatefulWidget {
  const SchoolActionCard({super.key, required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  State<SchoolActionCard> createState() => _SchoolActionCardState();
}

class _SchoolActionCardState extends State<SchoolActionCard> {
  bool pressed = false;
  bool hovered = false;
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(16);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        duration: reduced ? Duration.zero : const Duration(milliseconds: 110),
        transform: Matrix4.translationValues(0, reduced ? 0 : pressed ? 2 : hovered ? -1 : 0, 0),
        decoration: BoxDecoration(
          color: pressed ? colors.secondaryContainer : colors.surface,
          borderRadius: radius,
          border: Border.all(
            width: 1.5,
            color: focused || hovered ? colors.primary : colors.outlineVariant,
          ),
          boxShadow: [
            BoxShadow(color: colors.outlineVariant, offset: Offset(0, pressed ? 0 : 3)),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: (v) => setState(() => pressed = v),
            onHover: (v) => setState(() => hovered = v),
            onFocusChange: (v) => setState(() => focused = v),
            borderRadius: radius,
            child: Padding(padding: const EdgeInsets.all(14), child: widget.child),
          ),
        ),
      ),
    );
  }
}
