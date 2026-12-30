import 'dart:ui' show ImageFilter;

import 'campus_hub.dart';
import 'school_extensions_screen.dart';
import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';

import 'school_theme.dart';

import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../services/school_access.dart';

class SchoolPage extends StatelessWidget {
  const SchoolPage({
    required this.title,
    required this.child,
    this.action,
    this.leading,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? action;
  final Widget? leading;

  static const List<String> _paths = [
    '/home',
    '/students',
    '/attendance',
    '/fees',
    '/reports',
    '/teacher-dashboard',
  ];

  static const List<String> _labels = [
    'Overview',
    'Students',
    'Attendance',
    'Fees',
    'Reports',
    'Dashboard',
  ];

  static const List<IconData> _icons = [
    Icons.grid_view_rounded,
    Icons.people_alt_outlined,
    Icons.fact_check_outlined,
    Icons.account_balance_wallet_outlined,
    Icons.insert_chart_outlined_rounded,
    Icons.dashboard_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final role = SchoolRoleScope.roleOf(context);

    final destinations = [
      for (var i = 0; i < _paths.length; i++)
        if (SchoolAccess.canOpen(role, _paths[i])) i,
    ];

    final route = ModalRoute.of(context)?.settings.name;

    final currentRoute = route == '/' || route == null
        ? SchoolAccess.landingPath(role)
        : route;

    final selected = destinations.indexWhere(
      (index) => currentRoute == _paths[index],
    );

    final behindDock = child is PageContent && destinations.length >= 2;
    return Scaffold(
      extendBody: behindDock,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: leading,
        titleSpacing: 8,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: SchoolColors.ink,
                  borderRadius: BorderRadius.all(Radius.circular(11)),
                ),
                child: const Text(
                  'د',
                  style: TextStyle(
                    color: SchoolColors.gold,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'DAR-E-ARQAM',
                    style: TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'SCHOOL MANAGEMENT',
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 1.1,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'School modules',
            icon: const Icon(Icons.apps_rounded),
            onPressed: () => openSchoolExtensions(context),
          ),
          const CampusBell(),
          const AppearanceMenu(),
          ?action,
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final leave = await showDialog<bool>(
                context: context,
                builder: (dialog) => AlertDialog(
                  insetPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 24,
                  ),
                  actionsOverflowButtonSpacing: 8,
                  scrollable: true,
                  icon: const Icon(Icons.logout_rounded),
                  title: const Text('Sign out?'),
                  content: const Text(
                    'You will need to sign in to access your school again.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              );
              if (leave != true || !context.mounted) return;
              try {
                await Get.find<AuthController>().logout();
                if (context.mounted) {
                  Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Sign out failed. Try again.'),
                    ),
                  );
                }
              }
            },
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: Semantics(
        label: title,
        child: SafeArea(
          bottom: !behindDock,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: child,
            ),
          ),
        ),
      ),
      bottomNavigationBar: destinations.length < 2
          ? null
          : SchoolGlassDock(
              items: destinations,
              selected: selected,
              onTap: (index) {
                final path = _paths[destinations[index]];

                if (currentRoute == path) return;

                Navigator.pushNamedAndRemoveUntil(
                  context,
                  path,
                  (route) => route.settings.name == '/',
                );
              },
            ),
    );
  }
}

class SchoolGlassDock extends StatefulWidget {
  const SchoolGlassDock({
    super.key,
    required this.items,
    required this.selected,
    required this.onTap,
  });

  final List<int> items;
  final int selected;
  final ValueChanged<int> onTap;

  @override
  State<SchoolGlassDock> createState() => _SchoolGlassDockState();
}

class _SchoolGlassDockState extends State<SchoolGlassDock> {
  int? preview;
  List<int> get items => widget.items;
  int get selected => preview ?? widget.selected;
  void onTap(int index) {
    if (index != widget.selected) widget.onTap(index);
  }

  void cancel() {
    if (preview != null) setState(() => preview = null);
  }

  @override
  void didUpdateWidget(covariant SchoolGlassDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected ||
        oldWidget.items.join(',') != items.join(',')) {
      preview = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final duration = media.disableAnimations
        ? Duration.zero
        : Duration(milliseconds: preview == null ? 220 : 95);
    final shape = BorderRadius.circular(46);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 590),
          child: LayoutBuilder(
            builder: (context, box) {
              final width = (box.maxWidth - 10) / items.length;
              final labeled = width >= media.textScaler.scale(11) * 5.8;
              final height = labeled ? 72.0 : 68.0;
              final rtl = Directionality.of(context) == TextDirection.rtl;
              int? hit(Offset point) {
                if (point.dx < 0 ||
                    point.dx >= box.maxWidth ||
                    point.dy < 0 ||
                    point.dy >= height)
                  return null;
                final index = ((point.dx - 5) / width)
                    .floor()
                    .clamp(0, items.length - 1)
                    .toInt();
                return rtl ? items.length - 1 - index : index;
              }

              void track(Offset point) {
                final next = hit(point);
                if (preview != next) setState(() => preview = next);
              }

              void drop(Offset point) {
                final target = hit(point);
                cancel();
                if (target != null) onTap(target);
              }

              return Listener(
                onPointerCancel: (_) => cancel(),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onLongPressStart: (event) => track(event.localPosition),
                  onLongPressMoveUpdate: (event) => track(event.localPosition),
                  onLongPressEnd: (event) => drop(event.localPosition),
                  onHorizontalDragStart: (event) => track(event.localPosition),
                  onHorizontalDragUpdate: (event) => track(event.localPosition),
                  onHorizontalDragEnd: (_) {
                    final target = preview;
                    cancel();
                    if (target != null) onTap(target);
                  },
                  onHorizontalDragCancel: cancel,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: shape,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x21102750),
                          blurRadius: 21,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: shape,
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                        child: Container(
                          height: height,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            borderRadius: shape,
                            border: Border.all(color: Colors.white54),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: media.highContrast
                                  ? const [Color(0xFF123461), Color(0xFF081C35)]
                                  : dark
                                  ? const [Color(0x99122947), Color(0xBD081933)]
                                  : const [
                                      Color(0xB8FFFFFF),
                                      Color(0x97E3F0FF),
                                    ],
                            ),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (selected >= 0)
                                AnimatedPositionedDirectional(
                                  duration: duration,
                                  curve: Curves.easeOutCubic,
                                  start: selected * width,
                                  top: 0,
                                  bottom: 0,
                                  width: width,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: shape,
                                      border: Border.all(
                                        color: const Color(0xFFFFE79B),
                                        width: 1.3,
                                      ),
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xC2346399),
                                          Color(0xD4134680),
                                          Color(0xC610386D),
                                          Color(0xAC27568A),
                                        ],
                                        stops: [0, .34, .73, 1],
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x28001744),
                                          blurRadius: 9,
                                        ),
                                      ],
                                    ),
                                    child: const Align(
                                      alignment: Alignment.topCenter,
                                      child: FractionallySizedBox(
                                        widthFactor: .42,
                                        child: SizedBox(
                                          height: 2,
                                          child: ColoredBox(
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              Row(
                                children: [
                                  for (var i = 0; i < items.length; i++)
                                    Expanded(
                                      child: _item(
                                        i,
                                        labeled ||
                                            (selected == i &&
                                                width >= 54 &&
                                                media.textScaler.scale(11) <=
                                                    15),
                                        duration,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _item(int i, bool labeled, Duration duration) {
    final active = i == selected;
    final ink =
        active ||
            MediaQuery.of(context).highContrast ||
            Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : SchoolColors.ink;
    final label = SchoolPage._labels[items[i]];
    return Semantics(
      button: true,
      selected: i == widget.selected,
      label: label,
      onTap: () => onTap(i),
      excludeSemantics: true,
      child: Tooltip(
        triggerMode: TooltipTriggerMode.manual,
        message: label,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => onTap(i),
            child: SizedBox.expand(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedScale(
                    duration: duration,
                    scale: active ? (preview == null ? 1.09 : 1.18) : 1,
                    child: Icon(
                      SchoolPage._icons[items[i]],
                      size: 23,
                      color: active ? const Color(0xFFFFD54A) : ink,
                    ),
                  ),
                  if (labeled) ...[
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: TextStyle(
                            color: ink,
                            fontSize: 11,
                            fontWeight: active
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
