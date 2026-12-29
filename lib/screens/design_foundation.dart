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
        position: progress.drive(
          Tween<Offset>(begin: const Offset(0, .035), end: Offset.zero),
        ),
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
    final duration = reduced ? Duration.zero : SchoolMotion.down;
    const radius = BorderRadius.all(Radius.circular(14));
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AnimatedBuilder(
        animation: visuals,
        builder: (_, child) {
          final pressed = enabled && visuals.value.pressed;
          final focused = enabled && visuals.value.focused;
          return AnimatedContainer(
            duration: pressed
                ? duration
                : SchoolMotion.duration(context, SchoolMotion.up),
            transform: Matrix4.translationValues(
              0,
              pressed && !reduced ? 3 : 0,
              0,
            ),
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
                    color: pressed
                        ? Colors.transparent
                        : const Color(0xFFA46C08),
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
            backgroundColor: const Color(0xFFFFCA28),
            foregroundColor: const Color(0xFF102B50),
            disabledBackgroundColor: scheme.surfaceContainerHighest,
            disabledForegroundColor: scheme.onSurfaceVariant,
            shape: const RoundedRectangleBorder(borderRadius: radius),
            animationDuration: duration,
            side: enabled
                ? const BorderSide(color: Color(0x88FFFFFF))
                : BorderSide.none,
          ).copyWith(backgroundBuilder: (_, states, child) => child!),
          child: widget.busy
              ? Semantics(
                  liveRegion: true,
                  label: '${widget.label} in progress',
                  child: reduced
                      ? const Text('Please wait…')
                      : SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: scheme.onSurface,
                          ),
                        ),
                )
              : Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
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
      duration: SchoolMotion.feedback,
      child: child,
      builder: (context, t, content) {
        final reveal = const Interval(
          .48,
          1,
          curve: Curves.easeOutCubic,
        ).transform(t);
        final pop = const Interval(
          0,
          .42,
          curve: Curves.easeOutBack,
        ).transform(t);
        return Stack(
          fit: StackFit.expand,
          children: [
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
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircleAvatar(
                              radius: 34,
                              backgroundColor: Color(0xFFFFCA28),
                              child: Icon(
                                Icons.check_rounded,
                                size: 44,
                                color: Color(0xFF102B50),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Welcome back',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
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
        duration: reduced
            ? Duration.zero
            : pressed
            ? SchoolMotion.down
            : SchoolMotion.up,
        transform: Matrix4.translationValues(
          0,
          reduced
              ? 0
              : pressed
              ? 2
              : hovered
              ? -1
              : 0,
          0,
        ),
        decoration: BoxDecoration(
          color: pressed ? colors.secondaryContainer : colors.surface,
          borderRadius: radius,
          border: Border.all(
            width: 1.5,
            color: focused || hovered ? colors.primary : colors.outlineVariant,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.outlineVariant,
              offset: Offset(0, pressed ? 0 : 3),
            ),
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
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

abstract final class SchoolMotion {
  static const down = Duration(milliseconds: 95);
  static const up = Duration(milliseconds: 155);
  static const page = Duration(milliseconds: 265);
  static const feedback = Duration(milliseconds: 360);
  static Duration duration(BuildContext context, Duration value) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : value;
}

/// Material owns focus, activation and semantics. Only the face moves, so
/// pointer hit testing stays fixed even on the last pixel of the button.
Widget schoolFace(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child, {
  bool raised = false,
}) {
  final disabled = states.contains(WidgetState.disabled);
  final down = !disabled && states.contains(WidgetState.pressed);
  final hover = !disabled && states.contains(WidgetState.hovered);
  final reduced = MediaQuery.disableAnimationsOf(context);
  final duration = SchoolMotion.duration(
    context,
    down ? SchoolMotion.down : SchoolMotion.up,
  );
  return AnimatedContainer(
    duration: duration,
    curve: Curves.easeOutCubic,
    foregroundDecoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(
            alpha: disabled || down
                ? 0
                : hover
                ? .22
                : raised
                ? .14
                : .055,
          ),
          Colors.transparent,
          Colors.transparent,
          Colors.black.withValues(
            alpha: down || disabled
                ? 0
                : raised
                ? .22
                : .07,
          ),
        ],
        stops: const [0, .22, .93, 1],
      ),
    ),
    child: AnimatedSlide(
      duration: duration,
      curve: Curves.easeOutCubic,
      offset: Offset(
        0,
        reduced
            ? 0
            : down
            ? .045
            : hover
            ? -.018
            : 0,
      ),
      child: child,
    ),
  );
}

class SchoolNotice extends StatelessWidget {
  const SchoolNotice(
    this.message, {
    super.key,
    this.icon = Icons.inbox_outlined,
    this.error = false,
    this.retry,
  });
  final String message;
  final IconData icon;
  final bool error;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: error,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: error ? c.errorContainer : c.primaryContainer,
                foregroundColor: error
                    ? c.onErrorContainer
                    : c.onPrimaryContainer,
                child: Icon(error ? Icons.error_outline : icon),
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              if (retry != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: retry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reload records'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Only used for indeterminate waits. Measured progress keeps its true value.
class SchoolProgress extends StatelessWidget {
  const SchoolProgress({super.key, this.color, this.strokeWidth = 3})
    : line = false;
  const SchoolProgress.line({super.key})
    : line = true,
      color = null,
      strokeWidth = 3;
  final bool line;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final c = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Loading',
      child: line
          ? reduced
                ? SizedBox(
                    height: 4,
                    child: ColoredBox(color: c.primaryContainer),
                  )
                : const LinearProgressIndicator()
          : reduced
          ? Icon(
              Icons.hourglass_empty_rounded,
              color: color ?? c.primary,
              size: 20,
            )
          : CircularProgressIndicator(strokeWidth: strokeWidth, color: color),
    );
  }
}
