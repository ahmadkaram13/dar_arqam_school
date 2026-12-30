import 'design_foundation.dart';
import 'campus_controls.dart';

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/supabase_service.dart';

typedef _Row = Map<String, dynamic>;

class StudentDocumentsScreen extends StatefulWidget {
  const StudentDocumentsScreen({super.key});

  @override
  State<StudentDocumentsScreen> createState() => _DocumentsState();
}

class _DocumentsState extends State<StudentDocumentsScreen> {
  final client = SupabaseService.client;
  late final user = client.auth.currentUser?.id;
  _Row data = {};
  String query = '';
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load([String action = 'view', _Row input = const {}]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (user == null || user != client.auth.currentUser?.id) {
        throw StateError('Session');
      }
      final response = await client.rpc(
        'student_documents_v1',
        params: {'p_action': action, 'p_data': input},
      );
      if (!mounted) return;
      if (client.auth.currentUser?.id != user) throw StateError('Session');
      data = Map<String, dynamic>.from(response as Map);
      error = null;
      query = '';
      if (action != 'view') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              action == 'issue'
                  ? 'Issued. Open Register to print the document.'
                  : 'Document revoked.',
            ),
          ),
        );
      }
    } on PostgrestException catch (e) {
      error = e.code == 'P0001'
          ? e.message
          : 'Check permissions and refresh student records.';
    } catch (_) {
      error =
          'Unable to confirm the result. Refresh the register before retrying.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> change(_Row student, [_Row? existing]) async {
    final id = student['kind'] == 'ID';
    final revoke = existing != null;
    final title = revoke
        ? 'Revoke document'
        : id
        ? 'Issue ID card'
        : 'Issue leaving certificate';
    final form = GlobalKey<FormState>();
    String? date = student['left'] as String?;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        title: Text(title),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("${student['name']} · ${student['number']}"),
                Text("Class ${student['grade'] ?? '-'}"),
                if (revoke)
                  Text(
                    "${existing['serial']} will permanently show as revoked.",
                  )
                else if (id)
                  Text("Valid through ${student['expires']}")
                else ...[
                  Text("Father: ${student['father'] ?? '-'}"),
                  const Text(
                    'Confirm departure from school records. This does not change enrolment.',
                  ),
                  if (student['left'] != null)
                    Text("Left on $date")
                  else
                    TextFormField(
                      decoration: const InputDecoration(
                        labelText: 'Leaving date (YYYY-MM-DD)',
                      ),
                      validator: (v) {
                        final text = v?.trim() ?? '';
                        final parsed = DateTime.tryParse(text);
                        if (parsed == null ||
                            parsed.year < 1900 ||
                            parsed.toIso8601String().split('T').first != text ||
                            text.compareTo(data['today'] as String) > 0) {
                          return 'Enter a valid date up to today';
                        }
                        date = text;
                        return null;
                      },
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: Text(revoke ? 'Revoke' : 'Issue'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    if (revoke) {
      await load('revoke', {'serial': existing['serial']});
    } else {
      await load('issue', {'student': student, 'date': date});
    }
  }

  Future<void> printDoc(_Row doc) async {
    await load();
    if (!mounted || error != null) return;
    if (!(data['docs'] as List).any(
      (d) => d['serial'] == doc['serial'] && d['status'] == 'Current',
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Document no longer current.')),
      );
      return;
    }
    try {
      final bytes = await _pdf(doc).save();
      await Printing.layoutPdf(
        name: "${doc['serial']}.pdf",
        onLayout: (_) async => bytes,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Printing failed. Retry from the register.'),
          ),
        );
      }
    }
  }

  Widget list(bool register) {
    final docs = (data['docs'] as List).cast<_Row>();
    final matches = (data[register ? 'docs' : 'students'] as List)
        .cast<_Row>()
        .where((row) {
          final s = register ? row['details'] as _Row : row;
          return "${s['name']} ${s['number']} ${row['serial'] ?? ''}"
              .toLowerCase()
              .contains(query);
        })
        .toList();
    if (matches.isEmpty) {
      return const Center(
        child: SingleChildScrollView(
          child: SchoolNotice('No matching records.', icon: Icons.search_off),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: matches.length,
      itemBuilder: (_, i) {
        final row = matches[i];
        final s = register ? row['details'] as _Row : row;
        final id = s['kind'] == 'ID';
        final exists =
            !register &&
            docs.any(
              (d) =>
                  d['status'] != 'Revoked' &&
                  d['details']['id'] == s['id'] &&
                  d['details']['kind'] == s['kind'],
            );
        return Card(
          child: ExpansionTile(
            key: ValueKey(row['serial'] ?? row['id']),
            title: Text("${s['name']} · ${s['number']}"),
            subtitle: Text(
              register
                  ? "${row['serial']} · ${row['status']}"
                  : "${id ? 'ID card' : 'Leaving certificate'} · ${s['grade'] ?? '-'}",
            ),
            children: [
              if (register) ...[
                Text("Issued ${row['issued']} · Class ${s['grade'] ?? '-'}"),
                Text(id ? "Expires ${s['expires']}" : "Left ${s['left']}"),
                Wrap(
                  children: [
                    if (row['status'] == 'Current')
                      FilledButton(
                        onPressed: () => printDoc(row),
                        child: const Text('Print / PDF'),
                      ),
                    if (row['status'] != 'Revoked')
                      TextButton(
                        onPressed: () => change(s, row),
                        child: const Text('Revoke'),
                      ),
                  ],
                ),
              ] else if (exists)
                const ListTile(
                  title: Text(
                    'See Register to print or revoke before reissuing.',
                  ),
                )
              else if (id && s['expires'] == null)
                const ListTile(
                  title: Text('Check active academic session dates.'),
                )
              else
                FilledButton(
                  onPressed: () => change(s),
                  child: const Text('Review and issue'),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    animationDuration: SchoolMotion.duration(
      context,
      const Duration(milliseconds: 220),
    ),
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Student documents', overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: busy ? null : () => load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Issue'),
            Tab(text: 'Register'),
          ],
        ),
      ),
      body: busy
          ? const Center(child: SchoolProgress())
          : error != null
          ? ListView(children: [CampusRetry(error!, () => load())])
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Name, admission no. or serial',
                    ),
                    onChanged: (v) =>
                        setState(() => query = v.trim().toLowerCase()),
                  ),
                ),
                Expanded(
                  child: TabBarView(children: [list(false), list(true)]),
                ),
              ],
            ),
    ),
  );
}

pw.Document _pdf(_Row doc) {
  final s = doc['details'] as _Row;
  final id = s['kind'] == 'ID';
  final pdf = pw.Document();
  final serial = doc['serial'] as String;
  const blue = PdfColor.fromInt(0xff163665);
  const gold = PdfColor.fromInt(0xffffc331);
  pw.Widget line(String value, double size) => pw.FittedBox(
    fit: pw.BoxFit.scaleDown,
    child: pw.Text(
      value,
      style: pw.TextStyle(
        fontSize: size,
        color: blue,
        fontWeight: pw.FontWeight.bold,
      ),
    ),
  );
  final qr = pw.BarcodeWidget(
    barcode: pw.Barcode.qrCode(),
    data: serial,
    width: id ? 42 : 76,
    height: id ? 42 : 76,
    drawText: false,
  );
  pdf.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build: (_) => pw.Align(
        alignment: pw.Alignment.topCenter,
        child: pw.Container(
          width: id ? 85.6 * PdfPageFormat.mm : 520,
          height: id ? 54 * PdfPageFormat.mm : 740,
          decoration: pw.BoxDecoration(border: pw.Border.all(color: blue)),
          child: pw.Column(
            children: [
              pw.Container(
                width: double.infinity,
                color: blue,
                padding: pw.EdgeInsets.all(id ? 7 : 22),
                child: pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  child: pw.Text(
                    s['school'] as String,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: id ? 13 : 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ),
              pw.Container(height: 4, color: gold),
              if (id) ...[
                pw.SizedBox(height: 7),
                line("STUDENT ID   /   ${s['session']}", 9),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(9),
                  child: pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            line(s['name'] as String, 14),
                            line("Admission: ${s['number']}", 10),
                            line("Class: ${s['grade'] ?? '-'}", 10),
                          ],
                        ),
                      ),
                      qr,
                    ],
                  ),
                ),
                line("Valid through ${s['expires']}", 9),
                line(serial, 8),
              ] else ...[
                pw.SizedBox(height: 48),
                line('SCHOOL LEAVING CERTIFICATE', 21),
                pw.SizedBox(height: 16),
                line("Issued ${doc['issued']}    /    $serial", 11),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(36),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'This is to certify that the following student attended this school and left on the date recorded below.',
                        style: const pw.TextStyle(fontSize: 15, lineSpacing: 5),
                      ),
                      pw.SizedBox(height: 30),
                      for (final text in [
                        "Student: ${s['name']}",
                        if (s['father'] != null) "Father: ${s['father']}",
                        "Admission number: ${s['number']}",
                        "Last class: ${s['grade'] ?? '-'}",
                        "Leaving date: ${s['left']}",
                      ])
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(bottom: 14),
                          child: line(text, 15),
                        ),
                    ],
                  ),
                ),
                pw.Spacer(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                  children: [
                    qr,
                    line('School stamp', 12),
                    line('Principal signature', 12),
                  ],
                ),
                pw.SizedBox(height: 22),
                line('Verify this serial in the school document register.', 10),
                pw.SizedBox(height: 28),
              ],
            ],
          ),
        ),
      ),
    ),
  );
  return pdf;
}
