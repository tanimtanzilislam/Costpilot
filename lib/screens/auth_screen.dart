import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';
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
  final _confirmPasswordController = TextEditingController();
  final _resetCodeController = TextEditingController();
  bool _isCreatingAccount = false;
  bool _isResettingPassword = false;
  bool _isEnteringResetCode = false;
  bool _recoveryCodeVerified = false;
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
      _cooldownSeconds > 0 &&
      (!_cooldownIsEmailOnly ||
          _isCreatingAccount ||
          (_isResettingPassword && !_isEnteringResetCode));

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _resetCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appLocaleProvider);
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
                        Align(
                          alignment: Alignment.centerRight,
                          child: DropdownButton<String>(
                            value: locale.languageCode,
                            underline: const SizedBox.shrink(),
                            items: const [
                              DropdownMenuItem(
                                value: 'en',
                                child: Text('English'),
                              ),
                              DropdownMenuItem(
                                value: 'bn',
                                child: Text('বাংলা'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) _changeLanguage(value);
                            },
                          ),
                        ),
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
                          _isResettingPassword
                              ? appText(
                                  context,
                                  _isEnteringResetCode
                                      ? 'Reset your password'
                                      : 'Forgot password?',
                                )
                              : _isCreatingAccount
                                  ? appText(context, 'Create your account')
                                  : appText(context, 'Sign in to continue'),
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          appText(
                            context,
                            _isResettingPassword
                                ? _isEnteringResetCode
                                    ? 'Enter the code sent to your email and choose a new password.'
                                    : 'Enter your account email and we will send a password reset code.'
                                : 'Sign in to manage your own finances. Income and expenses are entered manually and kept private to your account.',
                          ),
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
                          readOnly:
                              _isResettingPassword && _isEnteringResetCode,
                          decoration: InputDecoration(
                            labelText: appText(context, 'Email'),
                          ),
                          validator: (value) {
                            final email = value?.trim() ?? '';
                            return email.contains('@')
                                ? null
                                : appText(
                                    context,
                                    'Enter a valid email address.',
                                  );
                          },
                        ),
                        const SizedBox(height: 12),
                        if (!_isResettingPassword || _isEnteringResetCode) ...[
                          if (_isResettingPassword && _isEnteringResetCode) ...[
                            TextFormField(
                              controller: _resetCodeController,
                              keyboardType: TextInputType.number,
                              autofillHints: const [AutofillHints.oneTimeCode],
                              decoration: InputDecoration(
                                labelText: appText(context, 'Email code'),
                              ),
                              validator: (value) {
                                if ((value ?? '').trim().isEmpty) {
                                  return appText(
                                    context,
                                    'Enter the code from your email.',
                                  );
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _passwordController,
                            obscureText: true,
                            autofillHints:
                                _isCreatingAccount || _isResettingPassword
                                    ? const [AutofillHints.newPassword]
                                    : const [AutofillHints.password],
                            decoration: InputDecoration(
                              labelText: appText(
                                context,
                                _isResettingPassword
                                    ? 'New password'
                                    : 'Password',
                              ),
                            ),
                            validator: (value) {
                              final password = value ?? '';
                              if ((_isCreatingAccount ||
                                      _isResettingPassword) &&
                                  password.length < 6) {
                                return appText(
                                  context,
                                  'Use at least 6 characters.',
                                );
                              }
                              return password.isEmpty
                                  ? appText(context, 'Enter your password.')
                                  : null;
                            },
                          ),
                          if (_isResettingPassword && _isEnteringResetCode) ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _confirmPasswordController,
                              obscureText: true,
                              autofillHints: const [AutofillHints.newPassword],
                              decoration: InputDecoration(
                                labelText:
                                    appText(context, 'Confirm new password'),
                              ),
                              validator: (value) {
                                if ((value ?? '').isEmpty) {
                                  return appText(
                                    context,
                                    'Confirm your new password.',
                                  );
                                }
                                if (value != _passwordController.text) {
                                  return appText(
                                    context,
                                    'Passwords do not match.',
                                  );
                                }
                                return null;
                              },
                            ),
                          ],
                        ],
                        if (!_isResettingPassword && !_isCreatingAccount)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _isWorking
                                  ? null
                                  : () => setState(() {
                                        _isResettingPassword = true;
                                        _isEnteringResetCode = false;
                                        _message = null;
                                        _canResendConfirmation = false;
                                      }),
                              child: Text(
                                appText(context, 'Forgot password?'),
                              ),
                            ),
                          ),
                        if (_message != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            appText(context, _message!),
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
                            appText(
                              context,
                              _isResettingPassword
                                  ? 'Wait {seconds} seconds before requesting another password reset code.'
                                  : _cooldownIsEmailOnly
                                      ? 'Wait {seconds} seconds before requesting another confirmation email. You can still sign in.'
                                      : 'Too many attempts. Try again in {seconds} seconds.',
                              values: {'seconds': _cooldownSeconds},
                            ),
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
                                  _isResettingPassword
                                      ? _isEnteringResetCode
                                          ? appText(context, 'Reset password')
                                          : _authActionIsCoolingDown
                                              ? appText(
                                                  context,
                                                  'Wait {seconds} s',
                                                  values: {
                                                    'seconds': _cooldownSeconds,
                                                  },
                                                )
                                              : appText(
                                                  context,
                                                  'Send reset code',
                                                )
                                      : _isCreatingAccount
                                          ? _authActionIsCoolingDown
                                              ? appText(
                                                  context,
                                                  'Wait {seconds} s',
                                                  values: {
                                                    'seconds': _cooldownSeconds,
                                                  },
                                                )
                                              : appText(
                                                  context,
                                                  'Create account',
                                                )
                                          : appText(context, 'Sign in'),
                                ),
                        ),
                        if (_isResettingPassword)
                          TextButton(
                            onPressed:
                                _isWorking ? null : _cancelPasswordRecovery,
                            child: Text(appText(context, 'Back to sign in')),
                          )
                        else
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
                                  ? appText(
                                      context,
                                      'Already have an account? Sign in',
                                    )
                                  : appText(
                                      context,
                                      'New to CostPilot? Create an account',
                                    ),
                            ),
                          ),
                        if (_isResettingPassword && _isEnteringResetCode)
                          TextButton(
                            onPressed: _isWorking || _cooldownSeconds > 0
                                ? null
                                : _sendPasswordResetCode,
                            child: Text(
                              _cooldownSeconds > 0
                                  ? appText(
                                      context,
                                      'Resend code in {seconds} s',
                                      values: {'seconds': _cooldownSeconds},
                                    )
                                  : appText(context, 'Resend reset code'),
                            ),
                          ),
                        if (_canResendConfirmation)
                          TextButton(
                            onPressed: _isWorking || _cooldownSeconds > 0
                                ? null
                                : _resendConfirmationEmail,
                            child: Text(
                              _cooldownSeconds > 0
                                  ? appText(
                                      context,
                                      'Resend in {seconds} s',
                                      values: {'seconds': _cooldownSeconds},
                                    )
                                  : appText(
                                      context,
                                      'Resend confirmation email',
                                    ),
                            ),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          appText(
                            context,
                            'Your password is managed securely by Supabase Authentication; CostPilot never stores it in your finance tables.',
                          ),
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

  Future<void> _changeLanguage(String languageCode) async {
    ref.read(appLocaleProvider.notifier).state = Locale(languageCode);
    final saved = await ref
        .read(preferencesProvider)
        .setString(appLanguagePreferenceKey, languageCode);
    if (!mounted || saved) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(appText(context, 'Could not save language choice.'))),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_authActionIsCoolingDown) return;
    if (_isResettingPassword) {
      if (_isEnteringResetCode) {
        await _resetPasswordWithCode();
      } else {
        await _sendPasswordResetCode();
      }
      return;
    }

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
            _message =
                'Confirm your email using the link we sent, then sign in. Open the link on this device to return to CostPilot.';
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
              ? 'Confirm your email before signing in. Check your inbox or resend the confirmation link.'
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

  Future<void> _sendPasswordResetCode() async {
    final email = _emailController.text.trim();
    if (_cooldownSeconds > 0) return;

    setState(() {
      _isWorking = true;
      _isNotice = false;
      _message = null;
    });
    try {
      await ref.read(supabaseClientProvider).auth.resetPasswordForEmail(email);
      _startCooldown(email, _defaultEmailCooldown, emailOnly: true);
      if (mounted) {
        setState(() {
          _isEnteringResetCode = true;
          _isNotice = true;
          _message =
              'A password reset code was sent. Check your inbox and spam folder.';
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
              : 'Too many password-reset requests.';
        });
      }
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _resetPasswordWithCode() async {
    setState(() {
      _isWorking = true;
      _isNotice = false;
      _message = null;
    });
    try {
      final auth = ref.read(supabaseClientProvider).auth;
      ref.read(passwordRecoveryInProgressProvider.notifier).state = true;
      if (!_recoveryCodeVerified) {
        await auth.verifyOTP(
          type: OtpType.recovery,
          email: _emailController.text.trim(),
          token: _resetCodeController.text.trim(),
        );
        _recoveryCodeVerified = true;
      }
      await auth.updateUser(
        UserAttributes(password: _passwordController.text),
      );
      await auth.signOut();
      ref.read(passwordRecoveryInProgressProvider.notifier).state = false;
      if (mounted) {
        setState(() {
          _isResettingPassword = false;
          _isEnteringResetCode = false;
          _recoveryCodeVerified = false;
          _resetCodeController.clear();
          _passwordController.clear();
          _confirmPasswordController.clear();
          _isNotice = true;
          _message =
              'Password reset successfully. Sign in with your new password.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isNotice = false;
          _message = _displayError(error);
        });
      }
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _cancelPasswordRecovery() async {
    if (_recoveryCodeVerified) {
      try {
        await ref.read(supabaseClientProvider).auth.signOut();
      } catch (error) {
        if (mounted) {
          setState(() {
            _isNotice = false;
            _message = _displayError(error);
          });
        }
        return;
      }
    }

    ref.read(passwordRecoveryInProgressProvider.notifier).state = false;
    setState(() {
      _isResettingPassword = false;
      _isEnteringResetCode = false;
      _recoveryCodeVerified = false;
      _resetCodeController.clear();
      _passwordController.clear();
      _confirmPasswordController.clear();
      _message = null;
    });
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
          _message =
              'A new confirmation link was sent. Check your inbox and spam folder.';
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
