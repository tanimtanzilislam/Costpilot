import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'l10n/app_localizations.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'state/app_update_provider.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('bn');
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [preferencesProvider.overrideWithValue(preferences)],
      child: const CostPilotApp(),
    ),
  );
}

class CostPilotApp extends ConsumerWidget {
  const CostPilotApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(appLocaleProvider);
    return MaterialApp(
      title: 'CostPilot',
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('bn')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      themeMode: themeMode,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: const StartupUpdateGate(child: AuthGate()),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF157B63),
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: brightness == Brightness.light
          ? const Color(0xFFF6F8F7)
          : const Color(0xFF121B19),
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: brightness == Brightness.light
            ? Colors.white
            : const Color(0xFF192522),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: brightness == Brightness.light
                ? const Color(0xFFE9EFEC)
                : const Color(0xFF293832),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.light
            ? const Color(0xFFF7FAF9)
            : const Color(0xFF202E29),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class StartupUpdateGate extends ConsumerStatefulWidget {
  const StartupUpdateGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<StartupUpdateGate> createState() => _StartupUpdateGateState();
}

class _StartupUpdateGateState extends ConsumerState<StartupUpdateGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _checkForStartupUpdate());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(appUpdateProvider.notifier).installerReturned();
    }
  }

  Future<void> _checkForStartupUpdate() async {
    final controller = ref.read(appUpdateProvider.notifier);
    await controller.checkForUpdate();
    if (!mounted || !await controller.shouldPromptAutomatically()) return;

    final update = ref.read(appUpdateProvider).update;
    if (update != null && mounted) {
      await showAppUpdateDialog(context, ref, update);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key});

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  String? _loadingUserId;
  String? _failedUserId;

  @override
  Widget build(BuildContext context) {
    ref.watch(authStateProvider);
    final session = ref.watch(supabaseClientProvider).auth.currentSession;
    if (session == null || ref.watch(passwordRecoveryInProgressProvider)) {
      _failedUserId = null;
      return const AuthScreen();
    }

    final userId = session.user.id;
    ref.watch(financeProvider);
    final controller = ref.read(financeProvider.notifier);
    if (!controller.isAccountReadyFor(userId)) {
      if (_failedUserId == userId) {
        return _AccountLoadError(
          onRetry: () => _loadAccount(userId),
          onContinueOffline: () {
            if (ref.read(supabaseClientProvider).auth.currentUser?.id !=
                userId) {
              return;
            }
            controller.useCachedAccount(userId);
          },
        );
      }
      _loadAccount(userId);
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return const HomeScreen();
  }

  void _loadAccount(String userId) {
    if (_loadingUserId == userId) return;
    _loadingUserId = userId;
    _failedUserId = null;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          ref.read(supabaseClientProvider).auth.currentUser?.id != userId) {
        return;
      }
      try {
        final controller = ref.read(financeProvider.notifier);
        await controller.switchToAccount(
          userId,
          localState: controller.guestSnapshot(),
          importLocalData: false,
        );
      } catch (_) {
        if (mounted &&
            ref.read(supabaseClientProvider).auth.currentUser?.id == userId) {
          setState(() => _failedUserId = userId);
        }
      } finally {
        if (mounted && _loadingUserId == userId) {
          setState(() => _loadingUserId = null);
        }
      }
    });
  }
}

class _AccountLoadError extends StatelessWidget {
  const _AccountLoadError({
    required this.onRetry,
    required this.onContinueOffline,
  });

  final VoidCallback onRetry;
  final VoidCallback onContinueOffline;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    appText(context, 'Could not load your account data'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    appText(
                      context,
                      'Check your internet connection and try again, or continue with this device’s saved data.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: onRetry,
                    child: Text(appText(context, 'Try again')),
                  ),
                  TextButton(
                    onPressed: onContinueOffline,
                    child: Text(appText(context, 'Continue offline')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
