import 'package:material_ui/material_ui.dart';
import 'school_theme.dart';

class FinanceSummary extends StatelessWidget {
  const FinanceSummary({
    super.key, required this.icon, required this.title,
    required this.amount, required this.note, this.progress,
  });
  final IconData icon;
  final String title, amount, note;
  final double? progress;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [SchoolColors.ink, Color(0xFF154D9D)],
        begin: Alignment.topLeft, end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, color: SchoolColors.gold),
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: const TextStyle(
          color: SchoolColors.gold, fontWeight: FontWeight.w700,
        ))),
      ]),
      const SizedBox(height: 14),
      Text(amount, style: const TextStyle(
        color: Colors.white, fontWeight: FontWeight.w800, fontSize: 28,
      )),
      if (progress != null) ...[
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress!.clamp(0.0, 1.0).toDouble()),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero : const Duration(milliseconds: 300),
            builder: (_, value, child) => LinearProgressIndicator(
              minHeight: 9, value: value, color: SchoolColors.gold,
              backgroundColor: Colors.white24,
            ),
          ),
        ),
      ],
      const SizedBox(height: 10),
      Text(note, style: const TextStyle(color: Color(0xFFE3EFFF))),
    ]),
  );
}

// Let a long amount move below its label instead of competing for row width.
class MoneyLine extends StatelessWidget {
  const MoneyLine(this.label, this.amount, {super.key, this.emphasize = false});
  final String label, amount;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: emphasize ? 12 : 5, horizontal: 10),
      decoration: BoxDecoration(
        color: emphasize ? scheme.primaryContainer : null,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 12, runSpacing: 4, alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(label, style: TextStyle(
            color: emphasize ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
            fontWeight: emphasize ? FontWeight.bold : FontWeight.normal,
          )),
          Text(amount, style: TextStyle(
            color: emphasize ? scheme.onPrimaryContainer : scheme.onSurface,
            fontWeight: FontWeight.w800, fontSize: emphasize ? 18 : 15,
          )),
        ],
      ),
    );
  }
}

class FinanceEntry extends StatelessWidget {
  const FinanceEntry({
    super.key, required this.title, required this.icon, required this.detail,
    required this.amount, required this.label, this.action,
  });
  final String title, detail, amount, label;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CircleAvatar(
            backgroundColor: scheme.primaryContainer,
            child: Icon(icon, color: scheme.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: const TextStyle(
            fontWeight: FontWeight.w800, fontSize: 17,
          ))),
          if (action != null) action!,
        ]),
        const SizedBox(height: 10),
        Text(detail, style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 14),
        MoneyLine(label, amount, emphasize: true),
      ]),
    );
  }
}
