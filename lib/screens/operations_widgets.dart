import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'operations_data.dart';
import 'school_shell.dart';
import 'school_theme.dart';

class OperationsListPage extends ConsumerStatefulWidget {
  const OperationsListPage({
    required this.title,
    required this.storeKey,
    required this.description,
    this.createLabel,
    this.fields = const [],
    this.statuses = const [],
    super.key,
  });

  final String title;
  final String storeKey;
  final String description;
  final String? createLabel;
  final List<String> fields;
  final List<String> statuses;

  @override
  ConsumerState<OperationsListPage> createState() => _OperationsListPageState();
}

class _OperationsListPageState extends ConsumerState<OperationsListPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final records =
        ref.watch(operationsStoreProvider)[widget.storeKey] ??
        const <SchoolRecord>[];
    final query = _search.text.toLowerCase();
    final visible = records
        .where(
          (record) => '${record.title} ${record.subtitle} ${record.status}'
              .toLowerCase()
              .contains(query),
        )
        .toList();

    return SchoolPage(
      title: widget.title,
      action: widget.createLabel == null
          ? null
          : IconButton(onPressed: _create, icon: const Icon(Icons.add)),
      child: PageContent(
        title: widget.title,
        subtitle: widget.description,
        children: [
          if (widget.fields.isNotEmpty)
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search records',
              ),
            ),
          if (widget.fields.isNotEmpty) const SizedBox(height: 15),
          SectionHeading('${visible.length} records'),
          if (visible.isEmpty)
            _EmptyState(
              title: records.isEmpty ? 'No records yet' : 'No matching records',
              text: records.isEmpty
                  ? 'Records will appear here when added by an authorized user.'
                  : 'Try another search term.',
            ),
          if (visible.isNotEmpty)
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < visible.length; i++) ...[
                    _RecordTile(record: visible[i]),
                    if (i < visible.length - 1)
                      const Divider(indent: 14, endIndent: 14),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _create() async {
    final controllers = widget.fields
        .map((_) => TextEditingController())
        .toList();
    String status = widget.statuses.isEmpty ? '' : widget.statuses.first;

    final record = await showDialog<SchoolRecord>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          actionsOverflowButtonSpacing: 8,
          title: Text(widget.createLabel!),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < widget.fields.length; i++) ...[
                  TextFormField(
                    controller: controllers[i],
                    keyboardType:
                        widget.fields[i].toLowerCase().contains('amount')
                        ? TextInputType.number
                        : TextInputType.text,
                    decoration: InputDecoration(labelText: widget.fields[i]),
                  ),
                  const SizedBox(height: 18),
                ],
                if (widget.statuses.isNotEmpty)
                  DropdownButtonFormField<String>(
                    itemHeight: null,
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    isDense: false,
                    isExpanded: true,
                    initialValue: status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: widget.statuses
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setDialog(() => status = value ?? status),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final values = controllers
                    .map((controller) => controller.text.trim())
                    .toList();
                if (values.any((value) => value.isEmpty)) return;

                final amountIndex = widget.fields.indexWhere(
                  (field) => field.toLowerCase().contains('amount'),
                );
                final amount = amountIndex < 0
                    ? 0
                    : int.tryParse(values[amountIndex].replaceAll(',', ''));
                if (amount == null || amount < 0) return;

                Navigator.pop(
                  context,
                  SchoolRecord(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    title: values.first,
                    subtitle: values.skip(1).join(' · '),
                    amount: amount,
                    status: status,
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    for (final controller in controllers) {
      controller.dispose();
    }

    if (record != null && mounted) {
      try {
        await ref
            .read(operationsStoreProvider.notifier)
            .add(widget.storeKey, record);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Unable to save record.')),
          );
        }
      }
    }
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record});

  final SchoolRecord record;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(
        record.title,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(record.subtitle.isEmpty ? record.id : record.subtitle),
      trailing: record.status.isEmpty
          ? const Icon(Icons.chevron_right)
          : StatusTag(record.status, color: _statusColor(record.status)),
    );
  }
}

Color _statusColor(String status) {
  switch (status.toLowerCase()) {
    case 'paid':
    case 'approved':
    case 'active':
    case 'present':
      return SchoolColors.green;
    case 'overdue':
    case 'rejected':
    case 'absent':
      return SchoolColors.red;
    default:
      return SchoolColors.amber;
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 32,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 5),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class OperationsFormPage extends ConsumerStatefulWidget {
  const OperationsFormPage({
    required this.title,
    required this.storeKey,
    required this.fields,
    this.statuses = const [],
    super.key,
  });

  final String title;
  final String storeKey;
  final List<String> fields;
  final List<String> statuses;

  @override
  ConsumerState<OperationsFormPage> createState() => _OperationsFormPageState();
}

class _OperationsFormPageState extends ConsumerState<OperationsFormPage> {
  final _form = GlobalKey<FormState>();
  late final List<TextEditingController> _controllers = widget.fields
      .map((_) => TextEditingController())
      .toList();
  String? _status;

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                widget.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 18),
              for (var i = 0; i < widget.fields.length; i++) ...[
                TextFormField(
                  controller: _controllers[i],
                  keyboardType:
                      widget.fields[i].toLowerCase().contains('amount')
                      ? TextInputType.number
                      : TextInputType.text,
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return 'This field is required';

                    if (widget.fields[i].toLowerCase().contains('amount') &&
                        (int.tryParse(text.replaceAll(',', '')) ?? 0) <= 0) {
                      return 'Enter an amount greater than zero';
                    }
                    return null;
                  },
                  decoration: InputDecoration(labelText: widget.fields[i]),
                ),
                const SizedBox(height: 14),
              ],
              if (widget.statuses.isNotEmpty)
                DropdownButtonFormField<String>(
                  itemHeight: null,
                  menuMaxHeight: 360,
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                  isDense: false,
                  isExpanded: true,
                  initialValue: _status ?? widget.statuses.first,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: widget.statuses
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _status = value),
                ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _saving = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;

    final values = _controllers
        .map((controller) => controller.text.trim())
        .toList();
    final amountIndex = widget.fields.indexWhere(
      (field) => field.toLowerCase().contains('amount'),
    );
    final amount = amountIndex < 0
        ? 0
        : int.parse(values[amountIndex].replaceAll(',', ''));

    setState(() => _saving = true);
    try {
      await ref
          .read(operationsStoreProvider.notifier)
          .add(
            widget.storeKey,
            SchoolRecord(
              id: DateTime.now().microsecondsSinceEpoch.toString(),
              title: values.first,
              subtitle: values.skip(1).join(' · '),
              amount: amount,
              status:
                  _status ??
                  (widget.statuses.isEmpty ? '' : widget.statuses.first),
            ),
          );
      if (mounted) Navigator.of(context).maybePop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to save record.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
