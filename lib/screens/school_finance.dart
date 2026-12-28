import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import '../services/paged_rows.dart';

class SchoolInvoice {
  const SchoolInvoice({
    required this.id,
    required this.studentId,
    required this.month,
    required this.amountDue,
    required this.paid,
    this.recurringDiscount = 0,
    this.dueDate,
    this.payments = const [],
  });
  final String id, studentId, month;
  final String? dueDate;
  final List<Map<String, dynamic>> payments;
  final int amountDue, paid, recurringDiscount;
  int get balance => amountDue - paid;
  bool get isPaid => balance == 0;
}

class SchoolFinance {
  static Future<Map<String, dynamic>> monthlyBilling(
    String action, {String? expected}
  ) async {
    final result = await _client.rpc(
      'monthly_billing_v1',
      params: {
        'p_school': await _school(),
        'p_action': action,
        'p_expected': ?expected,
      },
    );
    if (action == 'generate') _refresh.add(null);
    return Map<String, dynamic>.from(result as Map);
  }

  static final _invoiceStreams = <String, Stream<List<SchoolInvoice>>>{};
  static final _paymentStreams = <String, Stream<List<Map<String, dynamic>>>>{};
  static Box get _pending => Hive.box('local_data_ownership');
  static Future<String> _operationKey(String operation) async {
    final saved = _pending.get(operation);
    if (saved is String) return saved;
    final key = const Uuid().v4();
    await _pending.put(operation, key);
    return key;
  }

  static final _refresh = StreamController<void>.broadcast();
  static SupabaseClient get _client => SupabaseService.client;
  static String monthKey(DateTime date) => DateFormat('yyyy-MM').format(date);
  static String monthLabel(DateTime date) =>
      DateFormat('MMMM yyyy').format(date);
  static String pkr(num amount) =>
      'Rs. ${NumberFormat.decimalPattern('en').format(amount)}';
  static String invoiceId(String month, String studentId) =>
      '${month}_$studentId';
  static Future<String> _school() =>
      Get.find<AuthController>().getActiveSchoolId();
  static String get _user => _client.auth.currentUser?.id ?? '';
  static int _int(dynamic value) => (value as num).toInt();
  static Stream<T> _watch<T>(String user, Future<T> Function() load) =>
      Stream<T>.multi((controller) {
        bool active = true, busy = false;
        Future<void> refresh() async {
          if (!active || busy) return;
          if (user.isEmpty || _user != user) {
            active = false;
            controller.close();
            return;
          }
          busy = true;
          try {
            final value = await load();
            if (active && _user == user) controller.add(value);
          } catch (e, stack) {
            if (active && _user == user) controller.addError(e, stack);
          } finally {
            busy = false;
          }
        }

        final timer = Timer.periodic(
          const Duration(seconds: 8),
          (_) => refresh(),
        );
        final subscription = _refresh.stream.listen((_) => refresh());
        controller.onCancel = () async {
          active = false;
          timer.cancel();
          await subscription.cancel();
        };
        unawaited(refresh());
      });
  static Stream<List<SchoolInvoice>> invoices(
    String month, {bool includePrior = false}
  ) {
    final user = _user;
    return _invoiceStreams.putIfAbsent(
      '$user:$month:$includePrior',
      () => _watch<List<SchoolInvoice>>(
        user,
        () => loadInvoices(month, includePrior: includePrior),
      ),
    );
  }

  static Future<List<SchoolInvoice>> loadInvoices(
    String month, {
    bool includePrior = true,
    String? admission,
  }) async {
    final school = await _school();
    String? student;
    if (admission != null) {
      final match = await _client.from('students').select('id')
          .eq('school_id', school).eq('admission_no', admission).single();
      student = match['id'].toString();
    }
    final studentId = student;
    final rows = await fetchPagedRows<Map<String, dynamic>>((first, last) async {
      const payments = ', fee_payments!fee_payments_invoice_school_fk('
          'id,amount_pkr,method,created_at,'
          'fee_payment_reversals!payment_reversals_payment_school_fk(amount_pkr))';
      var query = _client.from('fee_invoices').select(
        'id,billing_month,due_date,amount_due_pkr,paid_pkr,recurring_discount_pkr,'
        'students!fee_invoices_student_school_fk(admission_no)'
        "${studentId == null ? '' : payments}",
      ).eq('school_id', school).lte('billing_month', '$month-01');
      if (!includePrior) {
        query = query.eq('billing_month', '$month-01');
      }
      if (studentId != null) {
        query = query.eq('student_id', studentId);
      }
      return await query.order('billing_month').order('id').range(first, last);
    });
    return [
      for (final row in rows)
        SchoolInvoice(
          id: row['id'].toString(),
          studentId: (row['students'] as Map?)?['admission_no']?.toString() ??
              admission ?? row['id'].toString(),
          month: row['billing_month'].toString().substring(0, 7),
          dueDate: row['due_date']?.toString(),
          amountDue: _int(row['amount_due_pkr']),
          paid: _int(row['paid_pkr']),
          recurringDiscount: _int(row['recurring_discount_pkr'] ?? 0),
          payments: List<Map<String, dynamic>>.from(row['fee_payments'] ?? const []),
        ),
    ];
  }

  static Future<bool> canManageFees() async {
    final school = await _school();
    final row = await _client
        .from('school_memberships')
        .select('role')
        .eq('school_id', school)
        .eq('user_id', _user)
        .eq('status', 'active')
        .single();
    return ['owner', 'admin'].contains(row['role']);
  }

  static Future<int?> monthlyFee(String admission, String month) async {
    final school = await _school();
    final student = await _client
        .from('students')
        .select('id')
        .eq('school_id', school)
        .eq('admission_no', admission)
        .isFilter('deleted_at', null)
        .single();
    final rows = await _client
        .from('student_fee_rates')
        .select('monthly_fee_pkr')
        .eq('school_id', school)
        .eq('student_id', student['id'])
        .lte('effective_month', '$month-01')
        .order('effective_month', ascending: false)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(1);
    return rows.isEmpty ? null : _int(rows.first['monthly_fee_pkr']);
  }

  static Future<void> setMonthlyFee(
    String admission,
    int amount,
    String month,
  ) async {
    final school = await _school();
    await _client.rpc(
      'set_student_monthly_fee',
      params: {
        'p_school_id': school,
        'p_admission_no': admission,
        'p_amount': amount,
        'p_effective_month': '$month-01',
      },
    );
    _refresh.add(null);
  }

  static Future<void> admitWithFee({
    required String admission,
    required String name,
    required String grade,
    required int amount,
    required String mobile,
    required String emergency,
  }) async {
    final school = await _school();
    await _client.rpc(
      'admit_student_with_contacts',
      params: {
        'p_school_id': school,
        'p_admission_no': admission,
        'p_name': name,
        'p_grade': grade,
        'p_amount': amount,
        'p_effective_month': '${monthKey(DateTime.now())}-01',
        'p_mobile': mobile,
        'p_emergency': emergency,
      },
    );
  }

  static Future<void> saveContacts(
    String admission,
    String mobile,
    String emergency,
  ) async {
    await _client.rpc(
      'save_student_contacts',
      params: {
        'p_school_id': await _school(),
        'p_admission': admission,
        'p_mobile': mobile,
        'p_emergency': emergency,
      },
    );
  }

  static Future<void> admitWithContacts(
    String admission,
    String name,
    String grade,
    String mobile,
    String emergency,
  ) async {
    await _client.rpc(
      'admit_student_with_contacts',
      params: {
        'p_school_id': await _school(),
        'p_admission_no': admission,
        'p_name': name,
        'p_grade': grade,
        'p_amount': null,
        'p_effective_month': '${monthKey(DateTime.now())}-01',
        'p_mobile': mobile,
        'p_emergency': emergency,
      },
    );
  }

  static Future<void> createInvoice({
    required String studentId,
    required String month,
  }) async {
    final school = await _school();
    final student = await _client
        .from('students')
        .select('id')
        .eq('school_id', school)
        .eq('admission_no', studentId)
        .isFilter('deleted_at', null)
        .single();
    await _client.rpc(
      'create_student_monthly_invoice',
      params: {
        'p_school_id': school,
        'p_student_id': student['id'],
        'p_billing_month': '$month-01',
        'p_idempotency_key': 'monthly:${student['id']}:$month',
      },
    );
    _refresh.add(null);
  }

  static Future<List<Map<String, dynamic>>> adjustments(
    String invoiceId,
  ) async {
    final school = await _school();
    final rows = await fetchPagedRows<Map<String, dynamic>>((
      first,
      last,
    ) async {
      return await _client
          .from('fee_invoice_adjustments')
          .select(
            'category,delta_pkr,previous_due_pkr,new_due_pkr,reason,created_at',
          )
          .eq('school_id', school)
          .eq('invoice_id', invoiceId)
          .order('created_at', ascending: false)
          .order('id')
          .range(first, last);
    });
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<Map<String, dynamic>> recurringConcessions(
    String admission,
    String action,
    Map<String, dynamic> fields,
  ) async {
    final result = await _client.rpc(
      'student_concessions_v1',
      params: {
        ...fields,
        'p_school': await _school(),
        'p_admission': admission,
        'p_action': action,
      },
    );
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<String?> siblingName(String student, String sibling) async {
    final number = sibling.trim();
    if (number.isEmpty || number.toLowerCase() == student.trim().toLowerCase()) {
      return null;
    }
    final row = await _client
        .from('students')
        .select('full_name')
        .eq('school_id', await _school())
        .eq('admission_no', number)
        .isFilter('deleted_at', null)
        .isFilter('leaving_date', null)
        .maybeSingle();
    final name = row?['full_name']?.toString().trim();
    return name == null || name.isEmpty ? null : name;
  }

  static Future<void> adjustInvoice(
    SchoolInvoice invoice,
    String category,
    int amount,
    String reason,
  ) async {
    final school = await _school();
    final operation =
        '$_user:$school:adjust:${invoice.id}:${invoice.amountDue}:$category:$amount:$reason';
    // Hive keys have a byte limit. Keep long adjustment descriptions out of keys.
    final pendingKey = utf8.encode(operation).length <= 255
        ? operation
        : const Uuid().v5(invoice.id, operation);
    final key = await _operationKey(pendingKey);
    await _client.rpc(
      'adjust_fee_invoice',
      params: {
        'p_school_id': school,
        'p_invoice_id': invoice.id,
        'p_category': category,
        'p_amount': amount,
        'p_reason': reason,
        'p_expected_due': invoice.amountDue,
        'p_idempotency_key': key,
      },
    );
    await _pending.delete(pendingKey);
    _refresh.add(null);
  }

  static Future<void> recordPayment({
  required SchoolInvoice invoice,
  required int amount,
  required String accountId,
}) async {
  if (amount <= 0 || amount > invoice.balance) {
    throw StateError('Invalid payment amount.');
  }

  if (accountId.trim().isEmpty) {
    throw StateError('Select a receiving account.');
  }

  final school = await _school();

  final operation =
      '$_user:$school:payment:${invoice.id}:$amount';

  final key = await _operationKey(operation);

  await _client.rpc(
    'collect_fee_payment_v2',
    params: {
      'p_school_id': school,
      'p_invoice_id': invoice.id,
      'p_account_id': accountId,
      'p_amount_pkr': amount,
      'p_reference': null,
      'p_idempotency_key': key,
    },
  );

  await _pending.delete(operation);

  _refresh.add(null);
}

static Future<void> reversePayment({
  required String paymentId,
  required String reason,
  required int amount,
  required String reversalType,
  String? accountId,
}) async {
  if (amount <= 0) {
    throw StateError('Invalid reversal amount.');
  }

  if (reason.trim().length < 3 ||
      reason.trim().length > 500) {
    throw StateError('Enter a valid reversal reason.');
  }

  if (!['refund', 'payment_correction']
      .contains(reversalType)) {
    throw StateError('Invalid reversal type.');
  }

  if (reversalType == 'refund' &&
      (accountId == null || accountId.isEmpty)) {
    throw StateError('Select a refund account.');
  }

  final school = await _school();

  final operation =
      '$_user:$school:reverse:$paymentId:$amount';

  final key = await _operationKey(operation);

  await _client.rpc(
    'reverse_fee_payment_v2',
    params: {
      'p_school_id': school,
      'p_payment_id': paymentId,
      'p_amount_pkr': amount,
      'p_reason': reason.trim(),
      'p_reversal_type': reversalType,
      'p_account_id': reversalType == 'refund'
          ? accountId
          : null,
      'p_idempotency_key': key,
    },
  );

  await _pending.delete(operation);

  _refresh.add(null);
}

  static Stream<List<Map<String, dynamic>>> payments() {
    final user = _user;
    return _paymentStreams.putIfAbsent(
      user,
      () => _watch<List<Map<String, dynamic>>>(user, () async {
        final school = await _school();
        final rows = await fetchPagedRows<Map<String, dynamic>>((
          first,
          last,
        ) async {
          return await _client
              .from('fee_payments')
              .select(
                'id, amount_pkr, method, created_at, fee_invoices!fee_payments_invoice_school_fk(billing_month, students!fee_invoices_student_school_fk(admission_no)), fee_payment_reversals!payment_reversals_payment_school_fk(amount_pkr)',
              )
              .eq('school_id', school)
              .order('created_at', ascending: false)
              .order('id')
              .range(first, last);
        });
        return <Map<String, dynamic>>[
          for (final row in rows)
            {
              'id': row['id'],
              'amount': _int(row['amount_pkr']),
              'method': row['method'],
              'createdAt': row['created_at'],
              'studentId':
                  ((row['fee_invoices'] as Map?)?['students']
                      as Map?)?['admission_no'] ??
                  'Unknown',
              'month': (row['fee_invoices'] as Map?)?['billing_month'],
              'reversed': (row['fee_payment_reversals'] as List? ?? [])
                  .fold<int>(0, (sum, r) => sum + _int(r['amount_pkr'])),
            },
        ];
      }),
    );
  }
}
