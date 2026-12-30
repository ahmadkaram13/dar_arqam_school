import 'dart:convert';
import 'dart:typed_data';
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
  String _name = 'Dar-e-Arqam School';
  late final Uint8List _logo;

  bool _finished = false;
  bool _showTour = false;
  static const _seenKey = 'schoolWelcomeSeenV2';

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2100),
    );

    final profile = Hive.isBoxOpen('campus_brand_v1')
        ? Hive.box('campus_brand_v1').get('profile')
        : null;
    final fields = profile is Map ? profile['fields'] : null;
    if (fields is List && fields.isNotEmpty && fields.first is String) {
      final name = (fields.first as String).trim();
      if (name.isNotEmpty) _name = name;
    }
    final bytes = profile is Map ? profile['logo'] : null;
    _logo = bytes is Uint8List && bytes.isNotEmpty
        ? bytes
        : base64Decode(_defaultCrest);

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
    final reduced = MediaQuery.disableAnimationsOf(context);
    return ClipRect(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: _finished ? 1 : 0),
        duration: reduced ? Duration.zero : const Duration(milliseconds: 680),
        curve: Curves.easeInOutCubic,
        builder: (context, progress, destination) {
          return Stack(
            fit: StackFit.expand,
            children: [
              if (destination != null)
                IgnorePointer(
                  ignoring: progress < 1,
                  child: ExcludeSemantics(
                    excluding: progress < 1,
                    child: destination,
                  ),
                ),
              if (progress < 1)
                FractionalTranslation(
                  translation: Offset(0, -progress),
                  child: _buildSplash(context),
                ),
            ],
          );
        },
        child: !_finished
            ? null
            : AnimatedSwitcher(
                duration: reduced ? Duration.zero : const Duration(milliseconds: 350),
                child: _showTour
                    ? _WelcomeTour(onFinish: () async {
                        try {
                          await Hive.box('local_operations').put(_seenKey, true);
                        } catch (_) {
                          debugPrint('Unable to save welcome preference.');
                        }
                        if (mounted) setState(() => _showTour = false);
                      })
                    : widget.destination,
              ),
      ),
    );
  }

  Widget _buildSplash(BuildContext context) {
    const gold = Color(0xffffce37);
    return Scaffold(
      key: const ValueKey('school-splash'),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -.25),
            radius: 1.35,
            colors: [Color(0xff255dcc), Color(0xff103998), Color(0xff091d54)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final side = box.biggest.shortestSide;
            final size = (side * .23).clamp(28.0, 100.0).toDouble();
            return AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                double phase(double start, double end) =>
                    Interval(start, end, curve: Curves.easeOutCubic)
                        .transform(_controller.value);
                final crest = phase(0, .38);
                final title = phase(.18, .64);
                final line = phase(.36, .74);
                final credit = phase(.56, .88);
                return Stack(
                  fit: StackFit.expand,
                  alignment: Alignment.center,
                  children: [
                    Center(
                      child: Transform.translate(
                        offset: Offset(0, -(size * .62 + 28) * title),
                        child: Opacity(
                          opacity: crest,
                          child: Transform.scale(
                            scale: (.5 + .5 * crest) * (1.14 - .14 * title),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: ClipRect(
                          child: Transform.translate(
                            offset: Offset(0, 56 * (1 - title)),
                            child: Opacity(
                              opacity: title,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(_name, maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 36, height: 1.2,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -.9, color: Colors.white,
                                  )),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: Transform.translate(
                        offset: const Offset(0, 35),
                        child: Container(
                          width: line * 76, height: 3,
                          decoration: BoxDecoration(
                            color: gold, borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: box.maxHeight * .06, left: 24, right: 24,
                      child: Opacity(
                        opacity: credit,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - credit)),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text.rich(TextSpan(
                              style: TextStyle(fontSize: 15, color: Color(0xffd6e4ff)),
                              children: [
                                TextSpan(text: 'Developed by '),
                                TextSpan(text: 'Ahmad Bhullar',
                                  style: TextStyle(color: gold, fontWeight: FontWeight.w700)),
                              ],
                            )),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
              child: Container(
                width: size, height: size, padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: const Color(0x22ffffff),
                  border: Border.all(color: const Color(0x66ffffff)),
                  borderRadius: BorderRadius.circular(size * .22),
                  boxShadow: const [BoxShadow(color: Color(0x33001868),
                    blurRadius: 24, offset: Offset(0, 9))],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(size * .16),
                  child: Image.memory(_logo, fit: BoxFit.contain,
                    excludeFromSemantics: true),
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

const _defaultCrest = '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xKtf1dORE096lD81avg6LEHi0bLXDJWatEU8f/T+o8SzjIaLwb7m8qqnN2gyV7KCyppMUIt4JNDimpVkyVkwa6gk4zwDq7Xn2LaX/N7eMI6iIBdGaaJ0b7k87+c/evL8t30KLk9Kk8YtN938n//9HQC+719xxRUnnniic+5FLFv4UhiFQmHPPfe89777liw5EMDRRx3/wx9+/1WvPCvQ4+bPOnLx3q+d3P3ge9+377SpG0v+Qwqbobejvir0EmdiDnbdxzlkSBoerfSaEW80eEoIfVQj5IvdxUIfK4ESZvHI+eQ0Oa2sVlAZNAVOxDqCE2d8jxUJi/O1YjjN5Ewa12twNq7VQk+bCLVGadnj2495xZlwdSh59N5lCxdmVgGq1eo999xz6KGHArDmhTabf0kPInrLW95yzTVXZn/OmDFt65adW7bsSGIH4Itf+tc4Wd3bsz7AA0pXEFVR3QqpgI14GZareYkGh1A5UADRcKp57ao0yPAUygFp4zwLZiIF5iymPQouBfBMJ24LEEAytlAgN6sv8UB/7PvTv/DF33zwY98BggyX9Ns//PrU004hIhG55ZZbjjvuuCRJmDnj4H+kMXHixMcffyw1MSBxHB911FG33nK75zEgQPyqM0/7xc9+HmiVDu2EMs0q9vSCqhW34usCFmZhEjBnOeqjveRbteCohSPhZ1yC0VKNqhnwdxA/F8759e8enT7nzNnzX+XQCypt2bp507Zte+69FwAi+uMf/3j88ce/WHVCX1LDOVcoFF796tde86frrHFBEJx11quu+OPviaURDSW2csopZy97BH1DMxB0QtssE8opIlLKQdvmpSyUpezSDtqycqwckxA5JscZlG+0dCcT6TGOqAzl8ry1xJo7oPnNZlYOQeDywntffsWO17z24/U0RwgAtfSee08949SMWjt27Ojt7Z0xY0bWWRLP41n+Ox2ZN+6YY4679prrM6GSywe9vRMfeeyBXFj0VZsfTLjgE7/80r9dA28a/A5kjju4ZjXA0Sx2oV2vHaOFbNqVayFZXdMMq6fYwRfxBboFNHNNtnquQnVoNmQZpRxYgQked/3850+/8c3f6e6a6WkBYGCv+uPlp55xqoOzsL/97a8PO/yQZ0z4b73mL/Lo7u60Lr333nsB1Ov1V7/61bfeshTwkjQldM/f6xW900648qpVsDMkLZMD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bdpy7733PPDg/atWrVq8ePHi/fZ785vfGIahiGjSSRoRkac9aw2DiBki4oQU7wakJcp4yPO87373u5deeum73/3uL33pS+Vy+fHHH//CF77w85//vLurG0D2YFEU1ev1OI6dc6Oy0TnneZ41dtRp3t7eDuCss84666yzdu7c+cgjj/zqV79as2ZNZ2fn7Nmz99xzz/nz53d0dMRx3GrwBQBRFC1duvSSSy456qijnHPiRGutFD366EML9tkHpAFxThS3tQXe/vuefOttjx+9ZKbCFuhGK4P9Gcw2Ok+g1UlKnBARVTcXwhyzVxdYNBPy3POiuVyec1N3bu7+3Bce+c4PH7dJp/KLSXXYLxbh3KZNWz7+iQsuvvhX2VqIk6Hhod9fcsndd9+1YJ99Zs6cWSq2lcvloaHBlSufXrdu7fbt29va2hYs2Oe0005ub+/I5XLWWk+xgzAodanHvoglUjt3bu/f0b9l65bVq9ds3bJlxYpVzlkASmnls9Z6n332OeKIIyZPntzd3e2sW3rn0osvvvjTn/7029/+9quvvpqZR0ZG1qxZc8UVVyxfvtzzvCAItNZaa2vtjh07xo8fP2nSpEMPPXTKlCme502dOtUay4qddUqrUR5VSgGoVCrLli279tprBwYGRkZGyuVyqVQaXaENGzYcd9xxp512Wm9vb/NQSNP77rvn0SceeevbzicLJ+LpnKBBkCh66i3n7v+dfz++s7QaZgNUs/i5NItwPTPDFELGgThPrqNvZ40G1/ntnXmHEVBWK4ifobmICLVK1lvXAX/PD3zozne+60d77XOOuAAAuRRkrBHlBeeee+5HP/qRBQv3zb4bx7HneTt37nziiSf6+vqEVK1W9X1/3Lhx06ZN32OPGdY6rbU3pve8g7POOOs8z7/huusee+yxFStXBEHQM76nt6d31qxZPb29hXwxCIJ8vhAEQZJG27ZtXb169bat237xq1+ee+65Z599NjP/8fIrPvOZT//iF79YsGCfDRs2XHDBxw855NCDDz540X777jrCma2x1Vp1eHh41apVW7duXbVq1ZYtWzLeOuCAA+bMmRMEQWaBiJOMKbPDL3vRaDQqlUq1Wk2SxPO8UqnU3dU9yrsikunAb33bW88995xDDzvY9zTgOZcyZwdtdMeNP3jkwW+9892lJFqW0wywkBYCZ6mzo2RrvTIOTHn+C4iXup5blro7H/Av+uw9VnqJstLbFuIgAuWncePoo4/++r9/66CDDsr4jzmraU0ZkLkRpxm1MsyacdDcVFgSkw4MDvb17bjvvnuXLr0zTZLF++233377HXboYczczBF99gm++5u/+fVvLv7lxd/73vfGdXWH+ZxYd+fSpZ+76KJLL7mkWCo553j3UGL2bJnoG20raa195JFHbrjhhmXLlk2dOnXffffdf//9c7nclClTMuE8Kl2zr2dHoMr0qd3v/Nhjj1100UXve+8HDjxoiedRahqe9lKTejrXNMzZvOdte/7Le4M9pmzxpAo4gS/s/gfiEXLkOgb66jS4LmzvyDsaInat1PznJV5iZr7uLasvufw2i71i0+Fr9prMneWDCkBxo/HOd7/n2GOPPeecc7IJWGOts57nEZFxu8DQzkEzHLBly+abb7nlwQcfjBrRgQcunjpt6t57L+gZ39M6jQwRZUVORJw40YEPwKUi4pTmZqWqjJmADRs2vOENb/jVLy7umTxp+9Ztr3/9OVdeeZXn6UwShPmmi1WcWGeJKCMGAFbP0cB+5cqV/f39t99++6ZNm9ra2vbea+8F+yyYN3ceWorlM9bKWefEeZ735JNPXnvttTt27LjggguKhbY0RpgHCII0jhueDuF8AMrD9q03ffkLx33180sUljMPZd2QSaWjYnMs8SwILiTXMdjfoMG1+fbO0GGElIGopuh6XuLN/sHP4699e8Oeey054MBTDl5ypBJ4LmE40fBzOefscLWSzxU/9alPLVu27Pvf//4BBxyQy+Xa2toAxKkhojQ1URT19fU99NBDN99806WXXmaS6NgTjn/5y18+b+681KRM0oii4eHhQDMAY22a2nwun2mYAJg9MImIE+ecsdYmxlkrlUrlPe95Vy7wNm3a8PrXnXPr7be97uzXff1rX58wseup5ctvvP42ItVIGqMT9DwvY7U4jjMpSlm+NrE4ZNKSiFg11YSnnnzyRz/9SbYm++2332GHHXbggQe2tbVNnjzZ931jTKVS2bRp09q1a3//+98//vjj8+fPP+ecc4aGhhr11FNtgNNB4iRyzjBriM8CoFYqbXj4vku//9+Li8Fq5iEAAh5bxX2s1WAFcHlybRnxiu2docMQsaVd3ad331CttA9jZkXpaeee98Mbb67GBop8C4hkTcVts2bJru9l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';
