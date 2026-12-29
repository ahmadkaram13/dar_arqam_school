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
      child: _finished ? widget.destination : _buildSplash(context),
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
