import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import 'school_theme.dart';

class FundTransferDialog extends StatefulWidget {
  const FundTransferDialog({
    super.key,
    required this.schoolId,
    required this.userId,
    required this.accounts,
    required this.trackingActive,
  });

  final String schoolId;
  final String userId;

  final List<Map<String, dynamic>> accounts;

  final bool trackingActive;

  @override
  State<FundTransferDialog> createState() => _FundTransferDialogState();
}

class _FundTransferDialogState extends State<FundTransferDialog> {
  final _form = GlobalKey<FormState>();

  final _amount = TextEditingController();
  final _description = TextEditingController();

  final _operationKey = const Uuid().v4();

  String? _from;
  String? _to;

  bool _saving = false;
  bool _attempted = false;

  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  String _money(num amount) {
    return 'Rs. ${NumberFormat.decimalPattern('en').format(amount)}';
  }

  Map<String, dynamic>? _account(String? id) {
    if (id == null) return null;

    for (final account in widget.accounts) {
      if (account['id'] == id) {
        return account;
      }
    }

    return null;
  }

  int _balance(String? id) {
    final account = _account(id);

    return (account?['current_balance_pkr'] as num?)?.toInt() ?? 0;
  }

  Future<void> _save() async {
    if (_saving || !widget.trackingActive) return;

    if (!_form.currentState!.validate()) return;

    final amount = int.parse(_amount.text.trim());

    final source = _account(_from);
    final destination = _account(_to);

    if (source == null || destination == null) return;

    setState(() => _saving = true);

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          actionsOverflowButtonSpacing: 8,
          scrollable: true,
          title: const Text('Confirm Transfer'),
          content: Text(
            'From: ${source['account_name']}\n\n'
            'To: ${destination['account_name']}\n\n'
            'Amount: ${_money(amount)}\n\n'
            'Record this completed transfer in the '
            'school accounts?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;

      final client = SupabaseService.client;

      final school = await Get.find<AuthController>().getActiveSchoolId();

      if (school != widget.schoolId ||
          client.auth.currentUser?.id != widget.userId) {
        throw StateError('School account changed.');
      }

      if (!mounted) return;

      setState(() {
        _attempted = true;
        _error = null;
      });

      await client.rpc(
        'transfer_school_funds_v1',
        params: {
          'p_school_id': widget.schoolId,
          'p_from_account_id': _from,
          'p_to_account_id': _to,
          'p_amount_pkr': amount,
          'p_description': _description.text.trim(),
          'p_idempotency_key': _operationKey,
        },
      );

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Transfer could not be confirmed. '
              'Check account balances and transaction '
              'history before starting another transfer.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final enteredAmount = int.tryParse(_amount.text.trim()) ?? 0;

    final editable = !_saving && !_attempted;

    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        actionsOverflowButtonSpacing: 8,
        title: const Text('Transfer Funds'),

        content: SizedBox(
          width: 450,

          child: SingleChildScrollView(
            child: Form(
              key: _form,

              child: Column(
                mainAxisSize: MainAxisSize.min,

                children: [
                  Icon(
                    Icons.swap_horiz_rounded,
                    size: 48,
                    color: Theme.of(context).colorScheme.primary,
                  ),

                  const SizedBox(height: 12),

                  if (!widget.trackingActive)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Setup mode. Transfer recording '
                          'will be available after activation.',
                        ),
                      ),
                    ),

                  const SizedBox(height: 18),

                  DropdownButtonFormField<String>(
                    itemHeight: null,
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    isDense: false,
                    initialValue: _from,
                    isExpanded: true,

                    decoration: const InputDecoration(
                      labelText: 'From account',
                      prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                    ),

                    items: widget.accounts.map((account) {
                      return DropdownMenuItem(
                        value: account['id'].toString(),

                        child: Text(
                          account['account_name'].toString(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),

                    onChanged: editable
                        ? (value) {
                            setState(() {
                              _from = value;

                              if (_to == _from) {
                                _to = null;
                              }
                            });
                          }
                        : null,

                    validator: (value) {
                      if (value == null) {
                        return 'Select source account.';
                      }

                      return null;
                    },
                  ),

                  if (_from != null)
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        'Available: ${_money(_balance(_from))}',
                        style: const TextStyle(
                          color: SchoolColors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                  Icon(
                    Icons.arrow_downward_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),

                  const SizedBox(height: 18),

                  DropdownButtonFormField<String>(
                    itemHeight: null,
                    menuMaxHeight: 360,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    isDense: false,
                    key: ValueKey(_from),
                    initialValue: _to,
                    isExpanded: true,

                    decoration: const InputDecoration(
                      labelText: 'To account',
                      prefixIcon: Icon(Icons.account_balance_outlined),
                    ),

                    items: widget.accounts
                        .where((account) => account['id'] != _from)
                        .map((account) {
                          return DropdownMenuItem(
                            value: account['id'].toString(),
                            child: Text(
                              account['account_name'].toString(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        })
                        .toList(),

                    onChanged: editable
                        ? (value) {
                            setState(() => _to = value);
                          }
                        : null,

                    validator: (value) {
                      if (value == null) {
                        return 'Select destination account.';
                      }

                      if (value == _from) {
                        return 'Select different accounts.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _amount,
                    enabled: editable,
                    keyboardType: TextInputType.number,

                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(15),
                    ],

                    decoration: const InputDecoration(
                      labelText: 'Transfer amount',
                      prefixText: 'Rs. ',
                    ),

                    onChanged: (_) {
                      setState(() {});
                    },

                    validator: (value) {
                      final amount = int.tryParse(value ?? '');

                      if (amount == null || amount <= 0) {
                        return 'Enter a positive amount.';
                      }

                      if (amount > _balance(_from)) {
                        return 'Insufficient account balance.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _description,
                    enabled: editable,
                    maxLength: 250,
                    maxLines: 2,

                    decoration: const InputDecoration(
                      labelText: 'Transfer description',
                      alignLabelWithHint: true,
                    ),

                    validator: (value) {
                      if ((value ?? '').trim().length < 3) {
                        return 'Enter a valid description.';
                      }

                      return null;
                    },
                  ),

                  if (_from != null &&
                      _to != null &&
                      enteredAmount > 0 &&
                      enteredAmount <= _balance(_from))
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),

                      decoration: BoxDecoration(
                        color: SchoolColors.ink,
                        borderRadius: BorderRadius.circular(12),
                      ),

                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [
                          const Text(
                            'BALANCES AFTER TRANSFER',
                            style: TextStyle(
                              color: SchoolColors.gold,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),

                          const SizedBox(height: 12),

                          Text(
                            '${_account(_from)?['account_name']}: '
                            '${_money(_balance(_from) - enteredAmount)}',
                            style: const TextStyle(color: Colors.white),
                          ),

                          const SizedBox(height: 8),

                          Text(
                            '${_account(_to)?['account_name']}: '
                            '${_money(_balance(_to) + enteredAmount)}',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),

                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: SchoolColors.red),
                      ),
                    ),

                  if (_saving) const SchoolProgress.line(),
                ],
              ),
            ),
          ),
        ),

        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            child: Text(_attempted ? 'Close and refresh' : 'Cancel'),
          ),

          FilledButton.icon(
            onPressed: _saving || !widget.trackingActive ? null : _save,
            icon: const Icon(Icons.swap_horiz),
            label: Text(
              _saving
                  ? 'Saving...'
                  : _attempted
                  ? 'Retry'
                  : 'Record Transfer',
            ),
          ),
        ],
      ),
    );
  }
}
