import 'package:material_ui/material_ui.dart';
import 'school_theme.dart';

class AcademicBanner extends StatelessWidget {
  const AcademicBanner({
    super.key, required this.icon, required this.label,
    required this.title, required this.detail, this.progress,
  });

  final IconData icon;
  final String label, title, detail;
  final double? progress;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [SchoolColors.ink, Color(0xFF164E9B)],
      ),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, color: SchoolColors.gold),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: const TextStyle(
          color: SchoolColors.gold, fontWeight: FontWeight.w700,
        ))),
      ]),
      const SizedBox(height: 12),
      Text(title, style: const TextStyle(
        color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800,
      )),
      if (progress != null) ...[
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress!.clamp(0.0, 1.0).toDouble()),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero : const Duration(milliseconds: 260),
            builder: (_, value, child) => LinearProgressIndicator(
              value: value, minHeight: 8, color: SchoolColors.gold,
              backgroundColor: Colors.white24, semanticsLabel: label,
            ),
          ),
        ),
      ],
      const SizedBox(height: 8),
      Text(detail, style: const TextStyle(color: Color(0xFFE1EDFF))),
    ]),
  );
}
