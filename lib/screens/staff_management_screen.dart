import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class StaffManagementScreen extends StatefulWidget {
  const StaffManagementScreen({super.key});
  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  final _search = TextEditingController();
  List<Map<String, dynamic>> _rows = [];
  String? _error;
  String _statusFilter = 'all';
  bool _loading = true, _saving = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<String> _school() => Get.find<AuthController>().getActiveSchoolId();
  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final school = await _school();
      final rows = <Map<String, dynamic>>[];
      const pageSize = 100;
      for (var offset = 0; ; offset += pageSize) {
        final page = await SupabaseService.client
            .from('staff_directory')
            .select()
            .eq('school_id', school)
            .order('full_name')
            .order('id')
            .range(offset, offset + pageSize - 1);
        rows.addAll(List<Map<String, dynamic>>.from(page));
        if (!mounted) return;
        if (page.length < pageSize) break;
      }
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit([Map<String, dynamic>? row]) async {
    if (_saving) return;
    setState(() => _saving = true);
    final newId = row?['id'] ?? const Uuid().v4();
    try {
      final navigator = Navigator.of(context, rootNavigator: true);
      final route = DialogRoute<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _StaffEditor(
          row: row,
          save: (data) async {
            final school = await _school();
            final table = SupabaseService.client.from('staff_directory');
            if (row == null) {
              await table
                  .insert({...data, 'id': newId, 'school_id': school})
                  .select('id')
                  .single();
            } else {
              await table
                  .update(data)
                  .eq('id', newId)
                  .eq('school_id', school)
                  .select('id')
                  .single();
            }
          },
        ),
      );
      final saved = await navigator.push(route);
      await route.completed;
      if (saved == true && mounted) {
        await _load();
        if (mounted && _error == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Staff record saved successfully.')),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim().toLowerCase();
    final visible = _rows.where((r) {
      final matchesStatus =
          _statusFilter == 'all' || r['status'] == _statusFilter;
      final searchable = [
        'full_name',
        'father_name',
        'job_role',
        'qualification',
        'contact',
        'status',
        'residential_address',
      ].map((key) => r[key]?.toString() ?? '').join(' ').toLowerCase();
      return matchesStatus && searchable.contains(q);
    }).toList();
    final disabled = _loading || _saving || _error != null;
    return SchoolPage(
      title: 'Staff management',
      action: IconButton(
        tooltip: 'Refresh',
        onPressed: _loading || _saving ? null : _load,
        icon: const Icon(Icons.refresh),
      ),
      child: PageContent(
        title: 'Staff management',
        subtitle: 'Manage teachers and school personnel',
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: SchoolColors.ink,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              children: [
                Icon(Icons.groups_outlined, color: SchoolColors.gold, size: 36),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Staff directory',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Employment and professional profiles',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _StaffPartitions(
            children: [
              _stat('Total staff', _rows.length, Icons.groups_outlined),
              _stat(
                'Active',
                _rows.where((r) => r['status'] == 'active').length,
                Icons.check_circle_outline,
              ),
              _stat(
                'Pending',
                _rows.where((r) => r['status'] == 'pending').length,
                Icons.schedule,
              ),
              _stat(
                'Inactive',
                _rows.where((r) => r['status'] == 'inactive').length,
                Icons.person_off_outlined,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _StaffPartitions(
            children: [
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Search staff',
                ),
              ),
              DropdownButtonFormField<String>(
                initialValue: _statusFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.filter_list),
                  labelText: 'Employment status',
                ),
                items: ['all', 'active', 'pending', 'inactive']
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(s == 'all' ? 'All statuses' : s),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _statusFilter = v ?? 'all'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              Text(
                '${visible.length} staff records',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              FilledButton.icon(
                onPressed: disabled ? null : () => _edit(),
                icon: const Icon(Icons.person_add),
                label: const Text('Add staff'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Center(child: SchoolProgress())
          else if (_error != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text('Unable to load staff: $_error'),
                    TextButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          else if (visible.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No matching staff records.'),
              ),
            )
          else
            for (final r in visible) _staffCard(r),
        ],
      ),
    );
  }

  Widget _stat(String label, int value, IconData icon) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            '$value',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _staffCard(Map<String, dynamic> r) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: SchoolColors.gold,
                child: Icon(
                  Icons.person_outline,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  r['full_name'].toString(),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Edit staff',
                onPressed: _saving ? null : () => _edit(r),
                icon: Icon(
                  Icons.edit_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
          const Divider(),
          _StaffPartitions(
            children: [
              _detail('Designation', r['job_role']),
              _detail('Employment status', r['status']),
              _detail('Mobile', r['contact']),
              _detail("Father's name", r['father_name']),
              _detail('Qualification', r['qualification']),
              _detail('Address', r['residential_address']),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _detail(String label, dynamic value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 12,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        value == null || value.toString().trim().isEmpty
            ? 'Not provided'
            : value.toString(),
      ),
    ],
  );
}

class _StaffEditor extends StatefulWidget {
  const _StaffEditor({this.row, required this.save});
  final Future<void> Function(Map<String, dynamic>) save;
  final Map<String, dynamic>? row;
  @override
  State<_StaffEditor> createState() => _StaffEditorState();
}

class _StaffEditorState extends State<_StaffEditor> {
  late final name = TextEditingController(
    text: widget.row?['full_name']?.toString() ?? '',
  );
  late final role = TextEditingController(
    text: widget.row?['job_role']?.toString() ?? '',
  );
  late final contact = TextEditingController(
    text: widget.row?['contact']?.toString() ?? '',
  );
  late final father = TextEditingController(
    text: widget.row?['father_name']?.toString() ?? '',
  );
  late final address = TextEditingController(
    text: widget.row?['residential_address']?.toString() ?? '',
  );
  late final qualification = TextEditingController(
    text: widget.row?['qualification']?.toString() ?? '',
  );
  late String status = widget.row?['status']?.toString() ?? 'active';
  final form = GlobalKey<FormState>();
  bool busy = false;
  String? error;
  static final letters = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿĀ-žء-غف-يٹ-ے]');
  static final namePattern = RegExp(
    r"^[A-Za-zÀ-ÖØ-öø-ÿĀ-žء-غف-يٹ-ےَ-ْ .’'\-]+$",
  );
  String? checkName(String? value) {
    final v = (value ?? '').trim();
    if (v.length < 2 ||
        v.length > 120 ||
        !letters.hasMatch(v) ||
        !namePattern.hasMatch(v)) {
      return 'Enter a valid name (2–120 letters and name punctuation)';
    }
    return null;
  }

  String? checkRole(String? value) {
    final v = (value ?? '').trim();
    if (v.length < 2 ||
        v.length > 120 ||
        !letters.hasMatch(v) ||
        RegExp(r'[\x00-\x1F\x7F]').hasMatch(v)) {
      return 'Enter a valid designation (2–120 characters)';
    }
    return null;
  }

  static final fatherPattern = RegExp(
    r'^[A-Za-z\u0621-\u063A\u0641-\u064A\u0679-\u06D2 ]+$',
  );
  String? checkFather(String? input) {
    final v = (input ?? '').trim();
    if (v.length < 2 || v.length > 120 || !fatherPattern.hasMatch(v)) {
      return 'Enter 2–120 letters and spaces only';
    }
    return null;
  }

  String? checkQualification(String? input) {
    final v = (input ?? '').trim();
    final teaching = RegExp(
      r'teacher|lecturer|instructor|principal|educator|teaching',
      caseSensitive: false,
    ).hasMatch(role.text);
    if (v.isEmpty && !teaching) return null;
    if (v.length < 2 || v.length > 150) {
      return 'Enter a qualification (2–150 characters)';
    }
    return null;
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.save({
        'full_name': name.text.trim(),
        'job_role': role.text.trim(),
        'contact': contact.text.trim(),
        'status': status,
        'father_name': father.text.trim(),
        'residential_address': address.text.trim(),
        'qualification': qualification.text.trim().isEmpty
            ? null
            : qualification.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final message = e.toString();
      setState(() {
        busy = false;
        error = message.contains('23505')
            ? 'A record with this mobile number or ID already exists. Refresh the directory before retrying.'
            : 'Unable to save. Check your connection and details, then retry.';
      });
    }
  }

  @override
  void dispose() {
    name.dispose();
    role.dispose();
    contact.dispose();
    father.dispose();
    address.dispose();
    qualification.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: Text(widget.row == null ? 'Add staff' : 'Edit staff'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  enabled: !busy,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: checkName,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: role,
                  enabled: !busy,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Job role'),
                  validator: checkRole,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: contact,
                  enabled: !busy,
                  decoration: const InputDecoration(
                    labelText: 'Mobile number',
                    helperText: '11 digits starting with 03',
                  ),
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(11),
                  ],
                  validator: (v) => RegExp(r'^03[0-9]{9}$').hasMatch(v ?? '')
                      ? null
                      : 'Enter an 11-digit mobile number starting 03',
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: father,
                  enabled: !busy,
                  maxLength: 120,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: "Father's name",
                    helperText: 'Letters and spaces only',
                  ),
                  validator: checkFather,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: address,
                  enabled: !busy,
                  maxLength: 500,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Residential address',
                  ),
                  validator: (v) => (v ?? '').trim().length < 3
                      ? 'Enter a residential address'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: qualification,
                  enabled: !busy,
                  maxLength: 150,
                  decoration: const InputDecoration(
                    labelText: 'Educational qualification',
                    helperText: 'Required for teaching staff',
                  ),
                  validator: checkQualification,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: status,
                  decoration: const InputDecoration(
                    labelText: 'Employment status',
                  ),
                  items: ['active', 'pending', 'inactive']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: busy
                      ? null
                      : (v) => setState(() => status = v ?? status),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy ? null : submit,
          child: Text(busy ? 'Saving…' : 'Save'),
        ),
      ],
    ),
  );
}

class _StaffPartitions extends StatelessWidget {
  const _StaffPartitions({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 900
          ? (children.length == 4
                ? 4
                : children.length == 6
                ? 3
                : 2)
          : constraints.maxWidth >= 520
          ? 2
          : 1;
      const gap = 12.0;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}
