import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../controllers/auth_controller.dart';
import 'supabase_service.dart';
import 'paged_rows.dart';
import 'school_access.dart';

class FinancialAccountPicker {
  static Future<String?> select(
    BuildContext context, {
    required String title,
    required int amount,
    bool isDebit = false,
  }) async {
    final client = SupabaseService.client;

    final userId = client.auth.currentUser?.id;

    if (userId == null) {
      throw StateError('Sign in required.');
    }

    final school =
        await Get.find<AuthController>().getActiveSchoolId();

    final settings = await client
        .from('school_fund_settings')
        .select('tracking_started_at')
        .eq('school_id', school)
        .maybeSingle();

    final active = settings?['tracking_started_at'] != null;

    final accounts =
        await fetchPagedRows<Map<String, dynamic>>(
      (first, last) async {
        return await client
            .from('school_fund_balances')
            .select(
              'account_id,account_name,account_kind,'
              'current_balance_pkr,is_active',
            )
            .eq('school_id', school)
            .eq('is_active', true)
            .order('account_name')
            .order('account_id')
            .range(first, last);
      },
    );

    if (!context.mounted) return null;

    if (client.auth.currentUser?.id != userId) {
      throw StateError('Account changed.');
    }

    if (accounts.isEmpty || !active) {
      final membership = await client
          .from('school_memberships')
          .select('role')
          .eq('school_id', school)
          .eq('user_id', userId)
          .eq('status', 'active')
          .maybeSingle();
      if (!context.mounted || client.auth.currentUser?.id != userId) return null;
      final admin = SchoolAccess.adminRoles.contains(membership?['role']);
      final open = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(accounts.isEmpty ? 'No financial accounts' : 'Tracking is off'),
          content: Text(admin
              ? 'Add all accounts and verify opening balances in Cash & Bank Accounts. '
                  'Activate financial tracking there, then retry this transaction.'
              : 'Ask the school owner or admin to complete Cash & Bank Accounts setup.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Close'),
            ),
            if (admin)
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Open accounts'),
              ),
          ],
        ),
      );
      if (open == true && context.mounted && client.auth.currentUser?.id == userId) {
        await Navigator.pushNamed(context, '/financial-accounts');
      }
      return null;
    }

    final format = NumberFormat.decimalPattern('en');

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),

        content: SizedBox(
          width: 450,

          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),

                  decoration: BoxDecoration(
                    color: const Color(0xFF123B72),
                    borderRadius: BorderRadius.circular(12),
                  ),

                  child: Text(
                    'Amount: Rs. ${format.format(amount)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                for (final account in accounts)
                  Builder(
                    builder: (context) {
                      final balance =
                          (account['current_balance_pkr']
                                  as num)
                              .toInt();

                      final insufficient =
                          isDebit && balance < amount;

                      final kind =
                          account['account_kind'].toString();

                      return Card(
                        child: ListTile(
                          enabled: !insufficient,

                          leading: Icon(
                            kind == 'cash'
                                ? Icons.payments_outlined
                                : kind == 'bank'
                                    ? Icons.account_balance
                                    : Icons.phone_android,
                          ),

                          title: Text(
                            account['account_name']
                                .toString(),
                          ),

                          subtitle: Text(
                            insufficient
                                ? 'Insufficient balance'
                                : 'Rs. ${format.format(balance)}',
                            style: TextStyle(
                              color: insufficient
                                  ? Colors.red
                                  : Colors.green,
                            ),
                          ),

                          trailing: const Icon(
                            Icons.chevron_right,
                          ),

                          onTap: insufficient
                              ? null
                              : () {
                                  Navigator.pop(
                                    dialogContext,
                                    account['account_id']
                                        .toString(),
                                  );
                                },
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),

        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (result != null) {
      final currentSchool =
          await Get.find<AuthController>().getActiveSchoolId();

      if (client.auth.currentUser?.id != userId ||
          currentSchool != school) {
        throw StateError('School account changed.');
      }
    }

    return result;
  }
}