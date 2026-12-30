import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'operations_data.dart';

class AddEditStudentScreen extends ConsumerStatefulWidget {
  const AddEditStudentScreen({this.studentId, super.key});
  final String? studentId;
  @override
  ConsumerState<AddEditStudentScreen> createState() =>
      _AddEditStudentScreenState();
}

class _AddEditStudentScreenState extends ConsumerState<AddEditStudentScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _admission = TextEditingController(),
      _guardian = TextEditingController(),
      _cnic = TextEditingController(),
      _phone = TextEditingController(),
      _emergency = TextEditingController(),
      _fee = TextEditingController(text: '5000'),
      _discount = TextEditingController(text: '0');
  DateTime? _dob;
  String _gender = 'Female', _grade = 'Grade 6', _section = 'A';
  bool _saving = false;
  @override
  void dispose() {
    for (final c in [
      _name,
      _admission,
      _guardian,
      _cnic,
      _phone,
      _emergency,
      _fee,
      _discount,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required' : null;
  String? _digits(String? value) =>
      (value?.replaceAll(RegExp(r'\D'), '').length ?? 0) < 10
      ? 'Enter at least 10 digits'
      : null;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: () =>
            context.canPop() ? context.pop() : context.go('/students'),
      ),
      title: Text(widget.studentId == null ? 'Add student' : 'Edit student'),
    ),
    body: SafeArea(
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              widget.studentId == null ? 'Student admission' : 'Update student',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              'Complete the profile and class details below.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            const _Heading('Personal information'),
            _field(_name, 'Full name', validator: _required),
            _field(_admission, 'Admission number', validator: _required),
            OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: DateTime(2014),
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                );
                if (d != null) setState(() => _dob = d);
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(
                _dob == null
                    ? 'Date of birth'
                    : '${_dob!.day}/${_dob!.month}/${_dob!.year}',
              ),
            ),
            DropdownButtonFormField<String>(
              itemHeight: null,
              menuMaxHeight: 360,
              borderRadius: const BorderRadius.all(Radius.circular(14)),
              isDense: false,
              isExpanded: true,
              initialValue: _gender,
              decoration: const InputDecoration(labelText: 'Gender'),
              items: [
                'Female',
                'Male',
                'Other',
              ].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: (v) => setState(() => _gender = v ?? _gender),
            ),
            const SizedBox(height: 18),
            const _Heading('Guardian details'),
            _field(_guardian, 'Guardian name', validator: _required),
            _field(
              _cnic,
              'Guardian CNIC (optional)',
              keyboard: TextInputType.number,
            ),
            _field(
              _phone,
              'Mobile number',
              keyboard: TextInputType.phone,
              validator: _digits,
            ),
            _field(
              _emergency,
              'Emergency contact',
              keyboard: TextInputType.phone,
              validator: _digits,
            ),
            const SizedBox(height: 18),
            const _Heading('Academic assignment'),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    itemHeight: null,
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    isDense: false,
                    isExpanded: true,
                    initialValue: _grade,
                    decoration: const InputDecoration(labelText: 'Class'),
                    items:
                        [
                              'Grade 1',
                              'Grade 2',
                              'Grade 3',
                              'Grade 4',
                              'Grade 5',
                              'Grade 6',
                              'Grade 7',
                              'Grade 8',
                            ]
                            .map(
                              (v) => DropdownMenuItem(value: v, child: Text(v)),
                            )
                            .toList(),
                    onChanged: (v) => setState(() => _grade = v ?? _grade),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    itemHeight: null,
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    isDense: false,
                    isExpanded: true,
                    initialValue: _section,
                    decoration: const InputDecoration(labelText: 'Section'),
                    items: ['A', 'B', 'C']
                        .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                        .toList(),
                    onChanged: (v) => setState(() => _section = v ?? _section),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _Heading('Fee assignment'),
            _field(
              _fee,
              'Monthly tuition fee (PKR)',
              keyboard: TextInputType.number,
              validator: (v) =>
                  double.tryParse(v ?? '') == null ? 'Enter a valid fee' : null,
            ),
            _field(
              _discount,
              'Scholarship / discount (%)',
              keyboard: TextInputType.number,
              validator: (v) {
                final n = double.tryParse(v ?? '');
                return n == null || n < 0 || n > 100 ? 'Enter 0–100' : null;
              },
            ),
            const SizedBox(height: 16),
            const _Heading('Documents'),
            Wrap(
              spacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _demoFile('Student photo'),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Add photo'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _demoFile('B-Form'),
                  icon: const Icon(Icons.upload_file_outlined),
                  label: const Text('Add B-Form'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: SchoolProgress(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Saving…' : 'Save student'),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextFormField(
      controller: c,
      keyboardType: keyboard,
      validator: validator,
      decoration: InputDecoration(labelText: label),
    ),
  );
  void _demoFile(String type) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        '$type selection is a local demo; connect a file picker to enable uploads.',
      ),
    ),
  );
  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_dob == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Select a date of birth.')));
      return;
    }
    setState(() => _saving = true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    ref
        .read(operationsStoreProvider.notifier)
        .add(
          'students',
          SchoolRecord(
            id: _admission.text.trim(),
            title: _name.text.trim(),
            subtitle: '$_grade · Section $_section · ${_guardian.text.trim()}',
            status: 'Active',
          ),
        );
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Student saved to this device’s demo session.'),
      ),
    );
    context.canPop() ? context.pop() : context.go('/students');
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
}
