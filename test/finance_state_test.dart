import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cost_pilot/state/finance_state.dart';

void main() {
  test('starts with an empty transaction list for manual entry', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    final state = FinanceState.restore(preferences);

    expect(state.transactions, isEmpty);
  });

  test('keeps guest and account finance caches separate', () async {
    SharedPreferences.setMockInitialValues({
      'costpilot.finance.v1': jsonEncode({
        'transactions': [],
        'budgets': {'Food & dining': 1000},
      }),
      'costpilot.finance.v1.user-1': jsonEncode({
        'transactions': [],
        'budgets': {'Food & dining': 2500},
      }),
    });
    final preferences = await SharedPreferences.getInstance();

    final guestState = FinanceState.restore(preferences);
    final accountState = FinanceState.restore(preferences, userId: 'user-1');

    expect(guestState.budgets['Food & dining'], 1000);
    expect(accountState.budgets['Food & dining'], 2500);
  });

  test('restores pending cloud changes from the local cache', () async {
    SharedPreferences.setMockInitialValues({
      'costpilot.finance.v1.user-1': jsonEncode({
        'transactions': [],
        'budgets': {},
        'pendingUpserts': ['transaction-1'],
        'pendingDeletes': ['transaction-2'],
        'budgetsPending': true,
      }),
    });
    final preferences = await SharedPreferences.getInstance();

    final state = FinanceState.restore(preferences, userId: 'user-1');

    expect(state.pendingUpserts, ['transaction-1']);
    expect(state.pendingDeletes, ['transaction-2']);
    expect(state.budgetsPending, isTrue);
  });

  test('restores month-specific savings and pending cloud sync', () async {
    SharedPreferences.setMockInitialValues({
      'costpilot.finance.v1.user-1': jsonEncode({
        'transactions': [],
        'budgets': {},
        'savingsByMonth': {'2026-12': 12500},
        'savingsPending': true,
      }),
    });
    final preferences = await SharedPreferences.getInstance();

    final state = FinanceState.restore(preferences, userId: 'user-1');

    expect(state.savingsForMonth(DateTime(2026, 12)), 12500);
    expect(state.savingsForMonth(DateTime(2027, 1)), 0);
    expect(state.savingsPending, isTrue);
  });
}
