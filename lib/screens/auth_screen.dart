import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../state/providers.dart';

const _authRedirectUrl = 'io.costpilot.costpilot://login-callback';
const _defaultEmailCooldown = Duration(seconds: 60);

Duration? parseAuthRetryDelay(String message) {
  final match = RegExp(
    r'(?:after|in|wait(?:\s+for)?)\s+(\d+)\s*(?:seconds?|secs?|s)\b',
    caseSensitive: false,
  ).firstMatch(message);
  if (match != null) {
    final seconds = int.parse(match.group(1)!);
    if (seconds > 0) return Duration(seconds: seconds);
  }

  final normalized = message.toLowerCase();
  if (normalized.contains('rate limit') ||
      normalized.contains('too many requests')) {
    return _defaultEmailCooldown;
  }
  return null;
}

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isCreatingAccount = false;
  bool _isWorking = false;
  bool _isNotice = false;
  bool _canResendConfirmation = false;
  String? _message;
  Timer? _cooldownTimer;
  DateTime? _cooldownUntil;
  String? _cooldownEmail;
  bool _cooldownIsEmailOnly = true;

  int get _cooldownSeconds {
    if (_cooldownUntil == null ||
        _cooldownEmail != _emailController.text.trim().toLowerCase()) {
      return 0;
    }
    final remaining = _cooldownUntil!.difference(DateTime.now()).inMilliseconds;
    return remaining > 0 ? (remaining + 999) ~/ 1000 : 0;
  }

  bool get _authActionIsCoolingDown =>
      _cooldownSeconds > 0 && (!_cooldownIsEmailOnly || _isCreatingAccount);

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.primary,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: const Icon(
                                Icons.show_chart_rounded,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'CostPilot',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Text(
                          _isCreatingAccount
                              ? 'Create your account'
                              : 'Sign in to continue',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Sign in to manage your own finances. Income and '
                          'expenses are entered manually and kept private to '
                          'your account.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 18),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          onChanged: (_) {
                            if (_cooldownUntil != null) setState(() {});
                          },
                          decoration: const InputDecoration(labelText: 'Email'),
                          validator: (value) {
                            final email = value?.trim() ?? '';
                            return email.contains('@')
                                ? null
                                : 'Enter a valid email address.';
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: true,
                          autofillHints: _isCreatingAccount
                              ? const [AutofillHints.newPassword]
                              : const [AutofillHints.password],
                          decoration:
                              const InputDecoration(labelText: 'Password'),
                          validator: (value) {
                            final password = value ?? '';
                            if (_isCreatingAccount && password.length < 6) {
                              return 'Use at least 6 characters.';
                            }
                            return password.isEmpty
                                ? 'Enter your password.'
                                : null;
                          },
                        ),
                        if (_message != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _message!,
                            style: TextStyle(
                              color: _isNotice
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        if (_cooldownSeconds > 0) ...[
                          const SizedBox(height: 8),
                          Text(
                            _cooldownIsEmailOnly
                                ? 'Wait $_cooldownSeconds seconds before '
                                    'requesting another confirmation email. '
                                    'You can still sign in.'
                                : 'Too many attempts. Try again in '
                                    '$_cooldownSeconds seconds.',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: _isWorking || _authActionIsCoolingDown
                              ? null
                              : _submit,
                          child: _isWorking
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Text(
                                  _isCreatingAccount
                                      ? _authActionIsCoolingDown
                                          ? 'Wait $_cooldownSeconds s'
                                          : 'Create account'
                                      : 'Sign in',
                                ),
                        ),
                        TextButton(
                          onPressed: _isWorking
                              ? null
                              : () => setState(() {
                                    _isCreatingAccount = !_isCreatingAccount;
                                    _message = null;
                                    _canResendConfirmation = false;
                                  }),
                          child: Text(
                            _isCreatingAccount
                                ? 'Already have an account? Sign in'
                                : 'New to CostPilot? Create an account',
                          ),
                        ),
                        if (_canResendConfirmation)
                          TextButton(
                            onPressed: _isWorking || _cooldownSeconds > 0
                                ? null
                                : _resendConfirmationEmail,
                            child: Text(
                              _cooldownSeconds > 0
                                  ? 'Resend in $_cooldownSeconds s'
                                  : 'Resend confirmation email',
                            ),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          'Your password is managed securely by Supabase '
                          'Authentication; CostPilot never stores it in your '
                          'finance tables.',
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_authActionIsCoolingDown) return;

    setState(() {
      _isWorking = true;
      _isNotice = false;
      _message = null;
    });

    final client = ref.read(supabaseClientProvider);
    try {
      final response = _isCreatingAccount
          ? await client.auth.signUp(
              email: _emailController.text.trim(),
              password: _passwordController.text,
              emailRedirectTo: _authRedirectUrl,
            )
          : await client.auth.signInWithPassword(
              email: _emailController.text.trim(),
              password: _passwordController.text,
            );

      if (_isCreatingAccount && response.session == null) {
        _startCooldown(
          _emailController.text,
          _defaultEmailCooldown,
          emailOnly: true,
        );
        if (mounted) {
          setState(() {
            _isNotice = true;
            _canResendConfirmation = true;
            _message = 'Confirm your email using the link we sent, then sign '
                'in. Open the link on this device to return to CostPilot.';
          });
        }
        return;
      }

      if (response.user == null) {
        throw StateError('Supabase did not return an authenticated user.');
      }
    } catch (error) {
      final retryDelay =
          error is AuthException ? parseAuthRetryDelay(error.message) : null;
      if (retryDelay != null) {
        _startCooldown(
          _emailController.text,
          retryDelay,
          emailOnly: _isCreatingAccount,
        );
      }
      if (mounted) {
        final emailNeedsConfirmation = error is AuthException &&
            error.message.toLowerCase().contains('email not confirmed');
        setState(() {
          _isNotice = emailNeedsConfirmation;
          _canResendConfirmation = emailNeedsConfirmation;
          _message = emailNeedsConfirmation
              ? 'Confirm your email before signing in. Check your inbox or '
                  'resend the confirmation link.'
              : retryDelay != null
                  ? _isCreatingAccount
                      ? 'Too many confirmation-email requests.'
                      : 'Too many sign-in attempts.'
                  : _displayError(error);
        });
      }
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _resendConfirmationEmail() async {
    final email = _emailController.text.trim();
    if (_cooldownSeconds > 0) return;
    if (!email.contains('@')) {
      setState(() {
        _isNotice = false;
        _message = 'Enter the email address you used to sign up.';
      });
      return;
    }

    setState(() {
      _isWorking = true;
      _isNotice = false;
      _message = null;
    });
    try {
      await ref.read(supabaseClientProvider).auth.resend(
            type: OtpType.signup,
            email: email,
            emailRedirectTo: _authRedirectUrl,
          );
      _startCooldown(email, _defaultEmailCooldown, emailOnly: true);
      if (mounted) {
        setState(() {
          _isNotice = true;
          _message = 'A new confirmation link was sent. Check your inbox and '
              'spam folder.';
        });
      }
    } catch (error) {
      final retryDelay =
          error is AuthException ? parseAuthRetryDelay(error.message) : null;
      if (retryDelay != null) {
        _startCooldown(email, retryDelay, emailOnly: true);
      }
      if (mounted) {
        setState(() {
          _isNotice = false;
          _message = retryDelay == null
              ? _displayError(error)
              : 'Too many confirmation-email requests.';
        });
      }
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  void _startCooldown(
    String email,
    Duration duration, {
    required bool emailOnly,
  }) {
    _cooldownTimer?.cancel();
    _cooldownEmail = email.trim().toLowerCase();
    _cooldownUntil = DateTime.now().add(duration);
    _cooldownIsEmailOnly = emailOnly;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_cooldownSeconds == 0) timer.cancel();
      });
    });
  }

  String _displayError(Object error) {
    if (error is AuthException) return error.message;
    if (error is StateError) return error.message.toString();
    return 'Could not connect to your account. Check your internet and '
        'credentials, then try again.';
  }
}
