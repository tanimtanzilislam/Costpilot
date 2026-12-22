import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'finance_state.dart';
import 'supabase_finance_service.dart';

final preferencesProvider = Provider<SharedPreferences>(
  (ref) => throw StateError('SharedPreferences has not been initialized.'),
);

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);

final authStateProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(supabaseClientProvider).auth.onAuthStateChange,
);

final supabaseFinanceServiceProvider = Provider<SupabaseFinanceService>(
  (ref) => SupabaseFinanceService(ref.watch(supabaseClientProvider)),
);

final financeProvider = StateNotifierProvider<FinanceController, FinanceState>(
  (ref) => FinanceController(
    ref.watch(preferencesProvider),
    ref.watch(supabaseFinanceServiceProvider),
  ),
);

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);
