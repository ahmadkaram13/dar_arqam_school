import 'design_foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import '../services/paged_rows.dart';
import 'school_finance.dart';
import 'school_theme.dart';

class DashboardFundsSummary extends StatefulWidget {
  const DashboardFundsSummary({super.key});

  @override
  State<DashboardFundsSummary> createState() => _DashboardFundsSummaryState();
}

class _DashboardFundsSummaryState extends State<DashboardFundsSummary> {
  late Future<_FundTotals> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  void _refresh() {
    if (!mounted) return;

    setState(() {
      _future = _load();
    });
  }

  Future<_FundTotals> _load() async {
    final client = SupabaseService.client;
    final userId = client.auth.currentUser?.id;

    if (userId == null) {
      throw StateError('Authentication required.');
    }

    final schoolId = await Get.find<AuthController>().getActiveSchoolId();

    if (schoolId.isEmpty) {
      throw StateError('School unavailable.');
    }

    final settings = await client
        .from('school_fund_settings')
        .select('tracking_started_at')
        .eq('school_id', schoolId)
        .maybeSingle();

    final tracking = settings?['tracking_started_at'] != null;

    final accounts = await fetchPagedRows<Map<String, dynamic>>(
      (first, last) async => await client
          .from('school_fund_balances')
          .select(
            'account_id,account_kind,'
            'opening_balance_pkr,current_balance_pkr',
          )
          .eq('school_id', schoolId)
          .eq('is_active', true)
          .order('account_id')
          .range(first, last),
    );

    if (client.auth.currentUser?.id != userId) {
      throw StateError('Session changed.');
    }

    int cash = 0;
    int bank = 0;
    int jazzCash = 0;
    int easypaisa = 0;

    for (final account in accounts) {
      final value = tracking
          ? account['current_balance_pkr']
          : account['opening_balance_pkr'];

      final amount = int.tryParse(value.toString());

      if (amount == null) {
        throw StateError('Invalid account balance.');
      }

      switch (account['account_kind']) {
        case 'cash':
          cash += amount;
          break;

        case 'bank':
          bank += amount;
          break;

        case 'jazzcash':
          jazzCash += amount;
          break;

        case 'easypaisa':
          easypaisa += amount;
          break;

        default:
          throw StateError('Unknown account type.');
      }
    }

    return _FundTotals(
      cash: cash,
      bank: bank,
      jazzCash: jazzCash,
      easypaisa: easypaisa,
      tracking: tracking,
      count: accounts.length,
    );
  }

  Future<void> _openAccounts() async {
    await Navigator.pushNamed(context, '/financial-accounts');

    if (mounted) _refresh();
  }

  Widget _balanceCard({
    required String title,
    required IconData icon,
    required int amount,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withAlpha(45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: color.withAlpha(25),
            child: Icon(icon, color: color),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              SchoolFinance.pkr(amount),
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Financial overview',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              tooltip: 'Refresh balances',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FutureBuilder<_FundTotals>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 150,
                child: Center(child: SchoolProgress()),
              );
            }

            if (snapshot.hasError || !snapshot.hasData) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      const Text('Unable to load financial balances.'),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final data = snapshot.data!;

            if (data.count == 0) {
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.account_balance_outlined),
                  title: const Text('No active accounts available'),
                  subtitle: const Text('Configure your financial accounts.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openAccounts,
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: SchoolColors.ink,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.account_balance_wallet,
                            color: SchoolColors.gold,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              data.tracking
                                  ? 'TOTAL AVAILABLE FUNDS'
                                  : 'TOTAL OPENING BALANCE',
                              style: const TextStyle(
                                color: SchoolColors.gold,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          SchoolFinance.pkr(data.total),
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${data.count} active account(s)',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        data.tracking
                            ? 'Based on recorded ledger entries'
                            : 'Setup mode • Tracking inactive',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: _openAccounts,
                        icon: const Icon(
                          Icons.arrow_forward,
                          color: SchoolColors.gold,
                        ),
                        label: const Text(
                          'View all accounts',
                          style: TextStyle(color: SchoolColors.gold),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = SchoolLayout.columns(
                      context,
                      constraints.maxWidth,
                      minWidth: 164,
                    );

                    final width =
                        (constraints.maxWidth - (12 * (columns - 1))) / columns;

                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: width,
                          child: _balanceCard(
                            title: 'Cash in Hand',
                            icon: Icons.payments_outlined,
                            amount: data.cash,
                            color: schoolInk(context, SchoolColors.green),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: _balanceCard(
                            title: 'Bank Balance',
                            icon: Icons.account_balance,
                            amount: data.bank,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: _balanceCard(
                            title: 'JazzCash',
                            icon: Icons.phone_android,
                            amount: data.jazzCash,
                            color: schoolInk(context, SchoolColors.red),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: _balanceCard(
                            title: 'Easypaisa',
                            icon: Icons.wallet_outlined,
                            amount: data.easypaisa,
                            color: schoolInk(context, SchoolColors.green),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FundTotals {
  final int cash;
  final int bank;
  final int jazzCash;
  final int easypaisa;
  final bool tracking;
  final int count;

  const _FundTotals({
    required this.cash,
    required this.bank,
    required this.jazzCash,
    required this.easypaisa,
    required this.tracking,
    required this.count,
  });

  int get total => cash + bank + jazzCash + easypaisa;
}
