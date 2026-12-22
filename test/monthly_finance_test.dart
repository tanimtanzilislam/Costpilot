import 'package:flutter_test/flutter_test.dart';

import 'package:cost_pilot/analytics/monthly_finance.dart';
import 'package:cost_pilot/models/finance_transaction.dart';

void main() {
  test('savings allocation must be below monthly income', () {
    expect(isValidMonthlySavings(0, 0), isTrue);
    expect(isValidMonthlySavings(5000, 50000), isTrue);
    expect(isValidMonthlySavings(50000, 50000), isFalse);
    expect(isValidMonthlySavings(50001, 50000), isFalse);
    expect(isValidMonthlySavings(-1, 50000), isFalse);
  });

  test('available balance subtracts the chosen savings allocation', () {
    expect(
      availableBalance(income: 50000, expenses: 20000, savings: 10000),
      20000,
    );
  });

  test('summarizes transactions by calendar month and year', () {
    final transactions = [
      _transaction('income-jan', TransactionType.income, 50000, '2025-01-03'),
      _transaction('expense-jan', TransactionType.expense, 12000, '2025-01-12'),
      _transaction('income-feb', TransactionType.income, 42000, '2025-02-01'),
      _transaction(
          'income-next-year', TransactionType.income, 60000, '2026-01-01'),
    ];

    final summaries = summarizeMonths(transactions);

    expect(summaries, hasLength(3));
    expect(summaries[0].month, DateTime(2025, 1));
    expect(summaries[0].income, 50000);
    expect(summaries[0].expenses, 12000);
    expect(summaries[1].month, DateTime(2025, 2));
    expect(summaries[2].month, DateTime(2026, 1));
    expect(summaries[2].income, 60000);
  });

  test('month navigation retains and retrieves earlier entries', () {
    final transactions = [
      _transaction('old-entry', TransactionType.expense, 1500, '2024-07-14'),
      _transaction('new-entry', TransactionType.income, 2500, '2024-08-02'),
    ];

    final july = transactionsInMonth(transactions, DateTime(2024, 7));
    final august = transactionsInMonth(
      transactions,
      shiftMonth(DateTime(2024, 7), 1),
    );

    expect(july.map((item) => item.id), ['old-entry']);
    expect(august.map((item) => item.id), ['new-entry']);
    expect(shiftMonth(DateTime(2025, 1), -1), DateTime(2024, 12));
  });
}

FinanceTransaction _transaction(
  String id,
  TransactionType type,
  double amount,
  String date,
) {
  return FinanceTransaction(
    id: id,
    type: type,
    title: id,
    category: type == TransactionType.income ? 'Other' : 'Food & dining',
    amount: amount,
    date: DateTime.parse(date),
    paymentMethod: 'Cash',
  );
}
