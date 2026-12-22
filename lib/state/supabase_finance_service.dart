import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/finance_transaction.dart';

class CloudFinanceData {
  const CloudFinanceData({
    required this.transactions,
    required this.budgets,
    required this.savingsByMonth,
  });

  final List<FinanceTransaction> transactions;
  final Map<String, double> budgets;
  final Map<String, double> savingsByMonth;
}

class SupabaseFinanceService {
  const SupabaseFinanceService(this._client);

  final SupabaseClient _client;

  String? get currentUserId => _client.auth.currentUser?.id;

  Future<CloudFinanceData?> loadState(String userId) async {
    final transactionRows = await _client
        .from('finance_transactions')
        .select()
        .eq('user_id', userId)
        .order('occurred_on', ascending: false);
    final budgetRows =
        await _client.from('category_budgets').select().eq('user_id', userId);
    final savingsRows = await _client
        .from('monthly_savings')
        .select('month_start, amount')
        .eq('user_id', userId);

    if (transactionRows.isEmpty && budgetRows.isEmpty && savingsRows.isEmpty) {
      return null;
    }

    final budgets = <String, double>{
      for (final category in expenseCategories) category.name: category.budget,
    };
    for (final row in budgetRows) {
      budgets[row['category'] as String] = (row['amount'] as num).toDouble();
    }
    final savingsByMonth = <String, double>{
      for (final row in savingsRows)
        (row['month_start'] as String).substring(0, 7):
            (row['amount'] as num).toDouble(),
    };

    return CloudFinanceData(
      transactions:
          transactionRows.map(_transactionFromRow).toList(growable: false),
      budgets: budgets,
      savingsByMonth: savingsByMonth,
    );
  }

  Future<void> uploadState(String userId, CloudFinanceData data) async {
    if (data.transactions.isNotEmpty) {
      await _client.from('finance_transactions').upsert(
            data.transactions.map((transaction) {
              return _transactionToRow(userId, transaction);
            }).toList(),
            onConflict: 'user_id,id',
          );
    }
    await saveBudgets(userId, data.budgets);
    await saveMonthlySavings(userId, data.savingsByMonth);
  }

  Future<void> upsertTransaction(
    String userId,
    FinanceTransaction transaction,
  ) async {
    await _client.from('finance_transactions').upsert(
          _transactionToRow(userId, transaction),
          onConflict: 'user_id,id',
        );
  }

  Future<void> deleteTransaction(String userId, String id) async {
    await _client
        .from('finance_transactions')
        .delete()
        .eq('user_id', userId)
        .eq('id', id);
  }

  Future<void> saveBudgets(
    String userId,
    Map<String, double> budgets,
  ) async {
    if (budgets.isEmpty) return;
    await _client.from('category_budgets').upsert(
          budgets.entries.map((entry) {
            return {
              'user_id': userId,
              'category': entry.key,
              'amount': entry.value,
            };
          }).toList(),
          onConflict: 'user_id,category',
        );
  }

  Future<void> saveMonthlySavings(
    String userId,
    Map<String, double> savingsByMonth,
  ) async {
    if (savingsByMonth.isEmpty) return;
    await _client.from('monthly_savings').upsert(
          savingsByMonth.entries.map((entry) {
            return {
              'user_id': userId,
              'month_start': '${entry.key}-01',
              'amount': entry.value,
            };
          }).toList(),
          onConflict: 'user_id,month_start',
        );
  }

  FinanceTransaction _transactionFromRow(Map<String, dynamic> row) {
    return FinanceTransaction(
      id: row['id'] as String,
      type: TransactionType.values.byName(row['type'] as String),
      title: row['title'] as String,
      category: row['category'] as String,
      amount: (row['amount'] as num).toDouble(),
      date: DateTime.parse(row['occurred_on'] as String),
      paymentMethod: row['payment_method'] as String,
    );
  }

  Map<String, Object> _transactionToRow(
    String userId,
    FinanceTransaction transaction,
  ) {
    return {
      'user_id': userId,
      'id': transaction.id,
      'type': transaction.type.name,
      'title': transaction.title,
      'category': transaction.category,
      'amount': transaction.amount,
      'occurred_on': '${transaction.date.year.toString().padLeft(4, '0')}-'
          '${transaction.date.month.toString().padLeft(2, '0')}-'
          '${transaction.date.day.toString().padLeft(2, '0')}',
      'payment_method': transaction.paymentMethod,
    };
  }
}
