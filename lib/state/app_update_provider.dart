import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_update_service.dart';
import 'providers.dart';

final appUpdateProvider =
    StateNotifierProvider<AppUpdateController, AppUpdateState>(
  (ref) => AppUpdateController(
    client: ref.watch(supabaseClientProvider),
    preferences: ref.watch(preferencesProvider),
  ),
);
