import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/finance_transaction.dart';
import 'supabase_finance_service.dart';

const _storageKey = 'costpilot.finance.v1';

String _storageKeyFor(String? userId) =>
    userId == null ? _storageKey : '$_storageKey.$userId';

class FinanceState {
  const FinanceState({
    required this.transactions,
    required this.budgets,
    this.pendingUpserts = const [],
    this.pendingDeletes = const [],
    this.budgetsPending = false,
  });

  final List<FinanceTransaction> transactions;
  final Map<String, double> budgets;
  final List<String> pendingUpserts;
  final List<String> pendingDeletes;
  final bool budgetsPending;

  factory FinanceState.restore(
    SharedPreferences preferences, {
    String? userId,
  }) {
    final saved = preferences.getString(_storageKeyFor(userId));
    if (saved == null) return _emptyState();
    final json = jsonDecode(saved) as Map<String, dynamic>;
    final transactions = (json['transactions'] as List<dynamic>? ?? const [])
        .map(
          (item) => FinanceTransaction.fromJson(item as Map<String, dynamic>),
        )
        .toList();
    final savedBudgets = Map<String, dynamic>.from(
      json['budgets'] as Map<String, dynamic>? ?? const {},
    );
    final budgets = <String, double>{
      for (final category in expenseCategories)
        category.name: (savedBudgets[category.name] as num?)?.toDouble() ??
            category.budget,
    };
    return FinanceState(
      transactions: transactions,
      budgets: budgets,
      pendingUpserts:
          (json['pendingUpserts'] as List<dynamic>? ?? const []).cast<String>(),
      pendingDeletes:
          (json['pendingDeletes'] as List<dynamic>? ?? const []).cast<String>(),
      budgetsPending: json['budgetsPending'] as bool? ?? false,
    );
  }

  Map<String, Object> toJson() => {
        'transactions': transactions.map((item) => item.toJson()).toList(),
        'budgets': budgets,
        'pendingUpserts': pendingUpserts,
        'pendingDeletes': pendingDeletes,
        'budgetsPending': budgetsPending,
      };

  FinanceState copyWith({
    List<FinanceTransaction>? transactions,
    Map<String, double>? budgets,
    List<String>? pendingUpserts,
    List<String>? pendingDeletes,
    bool? budgetsPending,
  }) =>
      FinanceState(
        transactions: transactions ?? this.transactions,
        budgets: budgets ?? this.budgets,
        pendingUpserts: pendingUpserts ?? this.pendingUpserts,
        pendingDeletes: pendingDeletes ?? this.pendingDeletes,
        budgetsPending: budgetsPending ?? this.budgetsPending,
      );
}

FinanceState _emptyState() => FinanceState(
      transactions: const [],
      budgets: {
        for (final category in expenseCategories)
          category.name: category.budget,
      },
    );

class FinanceController extends StateNotifier<FinanceState> {
  FinanceController(
    SharedPreferences preferences,
    SupabaseFinanceService service,
  )   : _preferences = preferences,
        _service = service,
        _activeUserId = service.currentUserId,
        _loadedUserId = null,
        super(
          FinanceState.restore(
            preferences,
            userId: service.currentUserId,
          ),
        );

  final SharedPreferences _preferences;
  final SupabaseFinanceService _service;
  String? _activeUserId;
  String? _loadedUserId;

  bool get isSignedIn => _activeUserId != null;
  String? get activeUserId => _activeUserId;
  bool isAccountReadyFor(String userId) =>
      _activeUserId == userId && _loadedUserId == userId;

  Future<void> saveTransaction(FinanceTransaction transaction) async {
    final updated = [
      ...state.transactions.where((item) => item.id != transaction.id),
      transaction,
    ]..sort((left, right) => right.date.compareTo(left.date));
    final userId = _activeUserId;
    state = state.copyWith(
      transactions: updated,
      pendingUpserts: userId == null
          ? state.pendingUpserts
          : {...state.pendingUpserts, transaction.id}.toList(),
      pendingDeletes: userId == null
          ? state.pendingDeletes
          : state.pendingDeletes.where((id) => id != transaction.id).toList(),
    );
    await _persist();
    if (userId != null) await _syncWithContext('transaction');
  }

  Future<void> deleteTransaction(String id) async {
    final updated = state.transactions.where((item) => item.id != id).toList();
    final userId = _activeUserId;
    state = state.copyWith(
      transactions: updated,
      pendingUpserts: state.pendingUpserts.where((item) => item != id).toList(),
      pendingDeletes: userId == null
          ? state.pendingDeletes
          : {...state.pendingDeletes, id}.toList(),
    );
    await _persist();
    if (userId != null) await _syncWithContext('transaction deletion');
  }

  Future<void> saveBudgets(Map<String, double> budgets) async {
    state = state.copyWith(
      budgets: budgets,
      budgetsPending: _activeUserId == null ? state.budgetsPending : true,
    );
    await _persist();
    if (_activeUserId != null) await _syncWithContext('budgets');
  }

  Future<void> switchToAccount(
    String userId, {
    required FinanceState localState,
    required bool importLocalData,
  }) async {
    if (_service.currentUserId != userId) {
      throw StateError('The signed-in account changed. Please sign in again.');
    }
    final existingCloudData = await _service.loadState(userId);
    if (_service.currentUserId != userId) {
      throw StateError('The signed-in account changed. Please sign in again.');
    }
    if (importLocalData) {
      await _service.uploadState(
        userId,
        CloudFinanceData(
          transactions: localState.transactions,
          budgets: localState.budgets,
        ),
      );
    }
    final cloudData =
        importLocalData ? await _service.loadState(userId) : existingCloudData;
    _activeUserId = userId;
    state = cloudData == null
        ? (importLocalData ? localState : _emptyState())
        : FinanceState(
            transactions: cloudData.transactions,
            budgets: cloudData.budgets,
          );
    await _persist();
    _loadedUserId = userId;
  }

  void useCachedAccount(String userId) {
    if (_service.currentUserId != userId) {
      throw StateError('The signed-in account changed. Please sign in again.');
    }
    _activeUserId = userId;
    state = FinanceState.restore(_preferences, userId: userId);
    _loadedUserId = userId;
  }

  Future<void> switchToGuest() async {
    _activeUserId = null;
    _loadedUserId = null;
    state = FinanceState.restore(_preferences);
  }

  FinanceState guestSnapshot() => FinanceState.restore(_preferences);

  Future<void> importGuestData() async {
    final userId = _activeUserId;
    if (userId == null) {
      throw StateError('Sign in before importing device data.');
    }
    final localState = guestSnapshot();
    await _service.uploadState(
      userId,
      CloudFinanceData(
        transactions: localState.transactions,
        budgets: localState.budgets,
      ),
    );
    final cloudData = await _service.loadState(userId);
    state = cloudData == null
        ? localState
        : FinanceState(
            transactions: cloudData.transactions,
            budgets: cloudData.budgets,
          );
    await _persist();
  }

  Future<void> refreshCloud() async {
    final userId = _activeUserId;
    if (userId == null) return;
    await _syncPendingChanges();
    final cloudData = await _service.loadState(userId);
    if (cloudData != null) {
      state = FinanceState(
        transactions: cloudData.transactions,
        budgets: cloudData.budgets,
      );
      await _persist();
    }
  }

  Future<void> _syncWithContext(String operation) async {
    try {
      await _syncPendingChanges();
    } catch (error) {
      throw StateError(
        'Saved on this device, but cloud sync of $operation is pending: $error',
      );
    }
  }

  Future<void> _syncPendingChanges() async {
    final userId = _activeUserId;
    if (userId == null) return;

    for (final id in List<String>.of(state.pendingDeletes)) {
      await _service.deleteTransaction(userId, id);
      state = state.copyWith(
        pendingDeletes:
            state.pendingDeletes.where((item) => item != id).toList(),
      );
      await _persist();
    }

    for (final id in List<String>.of(state.pendingUpserts)) {
      final matches = state.transactions.where((item) => item.id == id);
      final transaction = matches.isEmpty ? null : matches.first;
      if (transaction == null) continue;
      await _service.upsertTransaction(userId, transaction);
      state = state.copyWith(
        pendingUpserts:
            state.pendingUpserts.where((item) => item != id).toList(),
      );
      await _persist();
    }

    if (state.budgetsPending) {
      await _service.saveBudgets(userId, state.budgets);
      state = state.copyWith(budgetsPending: false);
      await _persist();
    }
  }

  Future<void> _persist() async {
    final saved = await _preferences.setString(
      _storageKeyFor(_activeUserId),
      jsonEncode(state.toJson()),
    );
    if (!saved)
      throw StateError('Local storage did not save the finance data.');
  }
}
