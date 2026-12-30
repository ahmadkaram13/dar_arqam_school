import 'package:material_ui/material_ui.dart';

class SchoolRatioRing extends StatelessWidget {
  const SchoolRatioRing({
    super.key, required this.value, required this.total,
    required this.label, required this.details, this.onNavy = false,
  });

  final int value, total;
  final String label;
  final Widget details;
  final bool onNavy;

  @override
  Widget build(BuildContext context) {
    final fraction = total > 0 ? (value / total).clamp(0.0, 1.0).toDouble() : 0.0;
    final percent = total > 0 ? '${(100 * value / total).round()}%' : '—';
    final dark = onNavy || Theme.of(context).brightness == Brightness.dark;
    final ring = Semantics(
      label: label, value: total > 0 ? percent : 'No data',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 108,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: fraction),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero : const Duration(milliseconds: 380),
                curve: Curves.easeOutCubic,
                builder: (_, v, child) => CircularProgressIndicator(
                  value: v, strokeWidth: 10, strokeCap: StrokeCap.round,
                  color: dark ? const Color(0xFFFFCA28) : const Color(0xFF185ABD),
                  backgroundColor: dark ? const Color(0xFF466994) : const Color(0xFFD9E7FC),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: FittedBox(fit: BoxFit.scaleDown,
              child: Text(percent, style: TextStyle(fontSize: 23,
                fontWeight: FontWeight.w800,
                color: dark ? Colors.white : const Color(0xFF102B50)))),
          ),
        ]),
      ),
    );
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 265 * MediaQuery.textScalerOf(context).scale(14) / 14) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: ring), const SizedBox(height: 12), details,
        ]);
      }
      return Row(children: [
        Expanded(child: details), const SizedBox(width: 12), ring,
      ]);
    });
  }
}

class SchoolRingBanner extends StatelessWidget {
  const SchoolRingBanner({
    super.key, required this.icon, required this.label, required this.title,
    required this.detail, required this.metric, required this.value,
    required this.total,
  });

  final IconData icon;
  final String label, title, detail, metric;
  final int value, total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF102B50), Color(0xFF154C98)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: SchoolRatioRing(
        value: value, total: total, label: metric, onNavy: true,
        details: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: const Color(0xFFFFCA28), size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13))),
            ]),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(
              color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(detail, style: const TextStyle(
              color: Color(0xFFDCEBFF), fontSize: 13, height: 1.4)),
          ],
        ),
      ),
    );
  }
}
