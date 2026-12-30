import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'school_theme.dart';

class FeeVoucherPreviewScreen extends StatefulWidget {
  const FeeVoucherPreviewScreen({super.key});
  @override
  State<FeeVoucherPreviewScreen> createState() =>
      _FeeVoucherPreviewScreenState();
}

class _FeeVoucherPreviewScreenState extends State<FeeVoucherPreviewScreen> {
  int _copy = 0;
  bool _paid = false;
  final _copies = ['School copy', 'Bank copy', 'Student copy'];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: () => context.canPop() ? context.pop() : context.go('/fees'),
      ),
      title: const Text('Fee voucher'),
      actions: [
        IconButton(
          tooltip: 'Download PDF',
          onPressed: () =>
              _message('PDF export requires a PDF service integration.'),
          icon: const Icon(Icons.picture_as_pdf_outlined),
        ),
        IconButton(
          tooltip: 'Print',
          onPressed: () =>
              _message('Printing requires a print service integration.'),
          icon: const Icon(Icons.print_outlined),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Voucher preview',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 18),
        DropdownButtonFormField<int>(
          itemHeight: null,
          menuMaxHeight: 360,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          isDense: false,
          isExpanded: true,
          initialValue: _copy,
          decoration: const InputDecoration(labelText: 'Voucher copy'),
          items: List.generate(
            3,
            (i) => DropdownMenuItem(value: i, child: Text(_copies[i])),
          ),
          onChanged: (v) => setState(() => _copy = v ?? 0),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        color: SchoolColors.ink,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Text(
                          'د',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DAR-E-ARQAM SCHOOL',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                          Text(
                            'Main Campus · Fee Voucher',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 28),
                _line('Voucher ID', 'FV-2026-10428'),
                _line('Billing period', 'October 2026'),
                _line('Due date', '10 November 2026'),
                const Divider(height: 24),
                Text(
                  'STUDENT DETAILS',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                _line('Student', 'Ayesha Khan'),
                _line('Admission no.', 'ST-24018'),
                _line('Class', 'Grade 6 · Section A'),
                _line('Father / guardian', 'Imran Khan'),
                const Divider(height: 24),
                for (final item in const [
                  ['Monthly tuition', '5,000'],
                  ['Computer lab', '500'],
                  ['Examination fee', '750'],
                  ['Previous arrears', '0'],
                  ['Concession', '-250'],
                ])
                  _line(item[0], 'PKR ${item[1]}'),
                const Divider(height: 18),
                _line('TOTAL DUE', 'PKR 6,000', bold: true),
                if (_paid)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: StatusTag('PAID'),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _paid ? null : () => setState(() => _paid = true),
          icon: const Icon(Icons.check_circle_outline),
          label: Text(_paid ? 'Marked paid (demo)' : 'Mark as paid'),
        ),
        OutlinedButton.icon(
          onPressed: () =>
              _message('SMS/WhatsApp reminder requires a messaging API.'),
          icon: const Icon(Icons.sms_outlined),
          label: const Text('Send parent reminder'),
        ),
        Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text(
            'Sample voucher. Online payment, PDF export, printing and message delivery need service integrations.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
        ),
      ],
    ),
  );
  Widget _line(String l, String v, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Text(
            l,
            style: TextStyle(
              color: bold
                  ? Theme.of(context).colorScheme.onSurface
                  : Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        Text(
          v,
          style: TextStyle(
            fontWeight: bold ? FontWeight.bold : FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    ),
  );
  void _message(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
}
