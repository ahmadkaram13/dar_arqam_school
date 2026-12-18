
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

class SchoolRecord {
  const SchoolRecord({
    required this.id,
    required this.title,
    required this.subtitle,
    this.status = '',
    this.amount = 0,
  });

  final String id;
  final String title;
  final String subtitle;
  final String status;
  final int amount;
}

class OperationsStore extends Notifier<Map<String, List<SchoolRecord>>> {
  @override
  Map<String, List<SchoolRecord>> build() {
    final box = Hive.box('local_operations');
    final result = <String, List<SchoolRecord>>{};
    for (final key in box.keys) {
      final raw = box.get(key);
      if (raw is! List) continue;
      result[key.toString()] = raw.whereType<Map>().map((r) => SchoolRecord(
        id: r['id'].toString(), title: r['title'].toString(),
        subtitle: r['subtitle'].toString(), status: r['status'].toString(),
        amount: (r['amount'] as num?)?.toInt() ?? 0,
      )).toList();
    }
    return result;
  }

  Future<void> _save(String key, List<SchoolRecord> records) async {
    await Hive.box('local_operations').put(key, records.map((r) => {
      'id': r.id, 'title': r.title, 'subtitle': r.subtitle,
      'status': r.status, 'amount': r.amount,
    }).toList());
    state = {...state, key: List.unmodifiable(records)};
  }

  List<SchoolRecord> records(String key) => state[key] ?? const [];

  Future<void> add(String key, SchoolRecord record) =>
      _save(key, [record, ...records(key)]);

  Future<void> replace(String key, List<SchoolRecord> records) => _save(key, records);
}

final operationsStoreProvider =
NotifierProvider<OperationsStore, Map<String, List<SchoolRecord>>>(
  OperationsStore.new,
);
