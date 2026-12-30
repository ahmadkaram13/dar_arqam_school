import 'package:hive_ce_flutter/hive_ce_flutter.dart';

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
  static const _seenKey = 'schoolWelcomeSeenV2';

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
    const gold = Color(0xffffce37);
    return Scaffold(
      key: const ValueKey('school-splash'),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff1545ba), Color(0xff092b84)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(builder: (context, bounds) {
            final compact = bounds.maxHeight < 480;
            final imageSize = (bounds.maxHeight * .34).clamp(100.0, 260.0).toDouble();
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: FadeTransition(
                  opacity: _fade,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (!compact)
                      ScaleTransition(
                        scale: _scale,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(48),
                            boxShadow: const [
                              BoxShadow(color: Color(0x44051a55), blurRadius: 32,
                                offset: Offset(0, 16)),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: SizedBox.square(
                              dimension: imageSize,
                              child: Image.asset('assets/school_tour.png',
                                fit: BoxFit.cover,
                                alignment: Alignment.centerLeft,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (!compact) const SizedBox(height: 32),
                    const Text('Dar-e-Arqam', textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 36,
                        fontWeight: FontWeight.w900, letterSpacing: -1)),
                    const SizedBox(height: 6),
                    const Text('School Management System', textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xffe1ecff), fontSize: 17)),
                    SizedBox(height: compact ? 18 : 42),
                    Container(width: 42, height: 4,
                      decoration: BoxDecoration(color: gold, borderRadius: BorderRadius.circular(4))),
                    const SizedBox(height: 16),
                    const Text('Designed and developed by', textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 14)),
                    const Text('Ahmad Bhullar', textAlign: TextAlign.center,
                      style: TextStyle(color: gold, fontSize: 23, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
            );
          }),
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
    ('Your school day starts here', 'Find your classes, student records and daily tasks in Dar-e-Arqam.'),
    ('Take the register', 'Mark attendance for your class and check who missed a day.'),
    ('Keep track of fees', 'Check outstanding fees, record payments and find receipts.'),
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
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 24, end: 12),
            child: Row(children: [
              const Expanded(
                child: Text('Dar-e-Arqam', style: TextStyle(
                  color: navy, fontSize: 19, fontWeight: FontWeight.w800,
                )),
              ),
              TextButton(
                onPressed: finishing ? null : finish,
                child: const Text('Skip', style: TextStyle(color: navy)),
              ),
            ]),
          ),
          Expanded(
            child: PageView.builder(
              controller: controller,
              itemCount: pages.length,
              onPageChanged: (index) => setState(() => current = index),
              itemBuilder: (context, index) {
                final page = pages[index];
                return LayoutBuilder(builder: (context, bounds) {
                  final size = (bounds.maxHeight * .56)
                      .clamp(140.0, 390.0).toDouble();
                  final side = size > bounds.maxWidth - 40 ? bounds.maxWidth - 40 : size;
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: reducedMotion ? 1.0 : 0.0, end: 1.0),
                          duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 650),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, child) => Transform.translate(
                            offset: Offset(0, 26 * (1 - value)),
                            child: Transform.scale(scale: .84 + .16 * value, child: child),
                          ),
                          child: SizedBox.square(
                            dimension: side,
                            child: Image.asset(
                              'assets/school_tour.png',
                              fit: BoxFit.cover,
                              alignment: Alignment(index - 1.0, 0),
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(page.$1, textAlign: TextAlign.center,
                          style: const TextStyle(color: navy, fontSize: 32,
                            height: 1.12, letterSpacing: -.8, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 14),
                        Text(page.$2, textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xff50647c), fontSize: 17, height: 1.45)),
                      ]),
                    ),
                  );
                });
              },
            ),
          ),
          Semantics(label: 'Page ${current + 1} of ${pages.length}', child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(pages.length, (i) => AnimatedContainer(
              duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 180),
              width: i == current ? 26 : 8, height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(color: i == current ? navy : const Color(0xffdce5f1),
                borderRadius: BorderRadius.circular(8)),
            )),
          )),
          Padding(padding: const EdgeInsets.all(20), child: SizedBox(width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: navy,
                textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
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
