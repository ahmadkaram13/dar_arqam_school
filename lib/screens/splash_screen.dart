import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';

class SplashScreen extends StatefulWidget {
  final Widget destination;

  const SplashScreen({super.key, required this.destination});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  bool _finished = false;
  bool _showTour = false;
  static const _seenKey = 'schoolWelcomeSeenV1';

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);

    _scale = Tween<double>(
      begin: 0.85,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _completeSplash();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (_controller.isDismissed) {
      _controller.forward();
    }
  }

  Future<void> _completeSplash() async {
    await Future<void>.delayed(const Duration(milliseconds: 2500));

    if (!mounted) return;

    setState(() {
      _showTour = Hive.isBoxOpen('local_operations') &&
          Hive.box('local_operations').get(_seenKey) != true;
      _finished = true;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 350),
      child: !_finished
          ? _buildSplash(context)
          : _showTour
              ? _WelcomeTour(onFinish: () async {
                  try {
                    await Hive.box('local_operations').put(_seenKey, true);
                  } catch (_) {
                    debugPrint('Unable to save welcome preference.');
                  }
                  if (mounted) setState(() => _showTour = false);
                })
              : widget.destination,
    );
  }

  Widget _buildSplash(BuildContext context) {
    const gold = Color(0xFFFFCA28);

    return Scaffold(
      key: const ValueKey('school-splash'),
      body: Container(
        width: double.infinity,
        height: double.infinity,

        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF102B50), Color(0xFF185ABD), Color(0xFF102B50)],
          ),
        ),

        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),

            child: FadeTransition(
              opacity: _fade,

              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          const Spacer(flex: 3),

                          ScaleTransition(
                            scale: _scale,

                            child: Container(
                              width: 106,
                              height: 106,

                              decoration: BoxDecoration(
                                color: gold,
                                borderRadius: BorderRadius.circular(28),

                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.18),
                                    blurRadius: 30,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),

                              child: const Icon(
                                Icons.school_rounded,
                                size: 64,
                                color: Color(0xFF123775),
                              ),
                            ),
                          ),

                          const SizedBox(height: 28),

                          const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'DAR-E-ARQAM',
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
                                color: Colors.white,
                              ),
                            ),
                          ),

                          const SizedBox(height: 8),

                          const Text(
                            'S C H O O L',
                            style: TextStyle(
                              color: gold,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),

                          const SizedBox(height: 14),

                          const Text(
                            'School Management System',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFFDBEAFE),
                              fontSize: 14,
                            ),
                          ),

                          const Spacer(flex: 2),

                          const SizedBox(
                            width: 28,
                            height: 28,
                            child: SchoolProgress(
                              strokeWidth: 2.5,
                              color: gold,
                            ),
                          ),

                          const SizedBox(height: 16),

                          const Text(
                            'Preparing your workspace...',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFFDBEAFE),
                              fontSize: 12,
                            ),
                          ),

                          const Spacer(flex: 2),

                          Container(width: 48, height: 2, color: gold),

                          const SizedBox(height: 16),

                          const Text(
                            'DESIGNED & DEVELOPED BY',
                            style: TextStyle(
                              color: Color(0xFFDBEAFE),
                              fontSize: 10,
                              letterSpacing: 2,
                            ),
                          ),

                          const SizedBox(height: 10),

                          const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Ahmad Bullar',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: gold,
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


class _WelcomeTour extends StatefulWidget {
  const _WelcomeTour({required this.onFinish});
  final Future<void> Function() onFinish;

  @override
  State<_WelcomeTour> createState() => _WelcomeTourState();
}

class _WelcomeTourState extends State<_WelcomeTour> {
  static const pages = [
    (Icons.school_outlined, 'Welcome to Dar-e-Arqam', 'Start your school day with your classes, records and daily tasks in one place.'),
    (Icons.fact_check_outlined, 'Every class accounted for', 'Keep student records close and follow attendance across the school day.'),
    (Icons.receipt_long_outlined, 'Follow each payment', 'Bring fees, receipts and school expenses into one clear view.'),
  ];

  final controller = PageController();
  int current = 0;
  bool finishing = false;

  Future<void> finish() async {
    if (finishing) return;
    setState(() => finishing = true);
    await widget.onFinish();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xff102b50);
    const gold = Color(0xffffca28);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: navy,
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: finishing ? null : finish,
              child: const Text('Skip', style: TextStyle(color: Colors.white)),
            ),
          ),
          Expanded(child: PageView.builder(
            controller: controller,
            itemCount: pages.length,
            onPageChanged: (index) => setState(() => current = index),
            itemBuilder: (context, index) {
              final page = pages[index];
              return Center(child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Transform.rotate(angle: -.06, child: DecoratedBox(
                    decoration: BoxDecoration(color: gold, borderRadius: BorderRadius.circular(28)),
                    child: Padding(padding: const EdgeInsets.all(32), child: Icon(page.$1, size: 76, color: navy)),
                  )),
                  const SizedBox(height: 40),
                  Text(page.$2, textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Text(page.$3, textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xffdfebfa), fontSize: 18, height: 1.4)),
                ]),
              ));
            },
          )),
          Semantics(label: 'Page ${current + 1} of ${pages.length}', child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(pages.length, (i) => AnimatedContainer(
              duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 180),
              width: i == current ? 26 : 8, height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(color: i == current ? gold : Colors.white54,
                borderRadius: BorderRadius.circular(8)),
            )),
          )),
          Padding(padding: const EdgeInsets.all(20), child: SizedBox(width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: navy,
                padding: const EdgeInsets.all(16)),
              onPressed: finishing ? null : () {
                if (current == pages.length - 1) {
                  finish();
                } else if (reducedMotion) {
                  controller.jumpToPage(current + 1);
                } else {
                  controller.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
                }
              },
              child: Text(current == pages.length - 1 ? 'Get started' : 'Next'),
            ),
          )),
        ]),
      ),
    );
  }
}
