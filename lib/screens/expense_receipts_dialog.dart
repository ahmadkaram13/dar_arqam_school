import 'design_foundation.dart';

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';

class ExpenseReceiptsDialog extends StatefulWidget {
  const ExpenseReceiptsDialog({
    super.key,
    required this.schoolId,
    required this.expenseId,
    required this.userId,
  });

  final String schoolId;
  final String expenseId;
  final String userId;

  @override
  State<ExpenseReceiptsDialog> createState() => _ExpenseReceiptsDialogState();
}

class _ExpenseReceiptsDialogState extends State<ExpenseReceiptsDialog> {
  static const int maxFileSize = 5 * 1024 * 1024;

  final _client = SupabaseService.client;

  List<FileObject> _files = [];

  bool _busy = true;
  String? _error;

  String get _folder => '${widget.schoolId}/${widget.expenseId}';

  StorageFileApi get _storage => _client.storage.from('expense-receipts');

  @override
  void initState() {
    super.initState();
    _loadReceipts();
  }

  Future<void> _verifyAccount() async {
    final school = await Get.find<AuthController>().getActiveSchoolId();

    if (_client.auth.currentUser?.id != widget.userId ||
        school != widget.schoolId) {
      throw StateError('School account changed.');
    }
  }

  Future<void> _loadReceipts() async {
    if (!mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await _verifyAccount();

      final files = <FileObject>[];

      for (int offset = 0; ; offset += 100) {
        final page = await _storage.list(
          path: _folder,
          searchOptions: SearchOptions(limit: 100, offset: offset),
        );

        files.addAll(page);

        if (page.length < 100) break;
      }

      await _verifyAccount();

      if (mounted) {
        setState(() => _files = files);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _files = [];
          _error = 'Unable to load expense receipts.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String? _contentType(String extension) {
    switch (extension) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';

      case 'png':
        return 'image/png';

      case 'pdf':
        return 'application/pdf';

      default:
        return null;
    }
  }

  Future<void> _uploadReceipt() async {
    if (_busy) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await _verifyAccount();

      final file = await FilePicker.pickFile();

      if (file == null) return;

      final extension = file.extension?.toLowerCase() ?? '';

      final contentType = _contentType(extension);

      if (contentType == null) {
        _message('Only JPG, JPEG, PNG and PDF are allowed.');
        return;
      }

      final length = await file.length();

      if (length != null && length > maxFileSize) {
        _message('Receipt must not exceed 5 MB.');
        return;
      }

      final builder = BytesBuilder(copy: false);

      await for (final chunk in file.readAsByteStream()) {
        if (builder.length + chunk.length > maxFileSize) {
          _message('Receipt must not exceed 5 MB.');
          return;
        }

        builder.add(chunk);
      }

      final bytes = builder.takeBytes();

      if (bytes.isEmpty) {
        _message('The selected file is empty.');
        return;
      }

      await _verifyAccount();

      if (!mounted) return;

      final fileName = '${const Uuid().v4()}.$extension';

      final path = '$_folder/$fileName';

      await _storage.uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(
          contentType: contentType,
          cacheControl: '0',
          upsert: false,
        ),
      );

      _message('Receipt uploaded successfully.');

      await _loadReceipts();
    } catch (_) {
      if (mounted) {
        _message(
          'Upload could not be confirmed. '
          'Refresh before uploading again.',
        );

        await _loadReceipts();
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _viewReceipt(FileObject file) async {
    if (_busy) return;

    setState(() => _busy = true);

    try {
      await _verifyAccount();

      final signedUrl = await _storage.createSignedUrl(
        '$_folder/${file.name}',
        120,
      );

      await _verifyAccount();

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          actionsOverflowButtonSpacing: 8,
          scrollable: true,
          title: const Text('View Receipt'),
          content: const Text(
            'Open this receipt in your browser. '
            'The access link expires after two minutes.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open Receipt'),
              onPressed: () async {
                try {
                  final opened = await launchUrl(
                    Uri.parse(signedUrl),
                    mode: LaunchMode.externalApplication,
                    webOnlyWindowName: '_blank',
                  );

                  if (!opened) {
                    _message('Unable to open receipt.');
                  }
                } catch (_) {
                  _message('Unable to open receipt.');
                }
              },
            ),
          ],
        ),
      );
    } catch (_) {
      _message('Unable to access this receipt.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        title: Row(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            SizedBox(width: 10),
            Expanded(child: Text('Expense Receipts')),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Attach supporting documents to this expense.'),

                const SizedBox(height: 12),

                if (_busy) const SchoolProgress.line(),

                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),

                const SizedBox(height: 12),

                FilledButton.icon(
                  onPressed: _busy ? null : _uploadReceipt,
                  icon: const Icon(Icons.attach_file),
                  label: const Text('Upload Receipt'),
                ),

                const SizedBox(height: 6),

                const Text(
                  'JPG, JPEG, PNG or PDF · Maximum 5 MB',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12),
                ),

                const Divider(height: 28),

                if (!_busy && _error == null && _files.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No receipts attached yet.'),
                  ),

                if (_error == null)
                  for (int i = 0; i < _files.length; i++)
                    Card(
                      child: ListTile(
                        leading: Icon(
                          _files[i].name.endsWith('.pdf')
                              ? Icons.picture_as_pdf
                              : Icons.image_outlined,
                        ),
                        title: Text('Receipt ${i + 1}'),
                        subtitle: Text(
                          _files[i].name.split('.').last.toUpperCase(),
                        ),
                        trailing: IconButton(
                          tooltip: 'View receipt',
                          icon: const Icon(Icons.visibility),
                          onPressed: _busy
                              ? null
                              : () => _viewReceipt(_files[i]),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: _busy ? null : _loadReceipts,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh'),
          ),
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
