import '../models/finance_transaction.dart';

DateTime monthStart(DateTime date) => DateTime(date.year, date.month);

double availableBalance({
  required double income,
  required double expenses,
  required double savings,
}) =>
    income - expenses - savings;

bool isValidMonthlySavings(double savings, double income) =>
    savings.isFinite &&
    income.isFinite &&
    savings >= 0 &&
    (savings == 0 || (income > 0 && savings < income));

DateTime shiftMonth(DateTime month, int offset) =>
    DateTime(month.year, month.month + offset);

List<FinanceTransaction> transactionsInMonth(
  List<FinanceTransaction> transactions,
  DateTime month,
) {
  return transactions
      .where(
        (transaction) =>
            transaction.date.year == month.year &&
            transaction.date.month == month.month,
      )
      .toList()
    ..sort((left, right) => right.date.compareTo(left.date));
}

class MonthlyFinanceTotals {
  const MonthlyFinanceTotals({
    required this.month,
    required this.income,
    required this.expenses,
  });

  final DateTime month;
  final double income;
  final double expenses;
}

MonthlyFinanceTotals summarizeMonth(
  List<FinanceTransaction> transactions,
  DateTime month,
) {
  var income = 0.0;
  var expenses = 0.0;
  for (final transaction in transactionsInMonth(transactions, month)) {
    if (transaction.type == TransactionType.income) {
      income += transaction.amount;
    } else {
      expenses += transaction.amount;
    }
  }
  return MonthlyFinanceTotals(
    month: monthStart(month),
    income: income,
    expenses: expenses,
  );
}

List<MonthlyFinanceTotals> summarizeMonths(
  List<FinanceTransaction> transactions,
) {
  final sortedMonths = transactions
      .map((item) => monthStart(item.date))
      .toSet()
      .toList()
    ..sort((left, right) => left.compareTo(right));
  return [
    for (final month in sortedMonths) summarizeMonth(transactions, month),
  ];
}
