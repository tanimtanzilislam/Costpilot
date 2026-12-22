import 'package:cost_pilot/screens/auth_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseAuthRetryDelay', () {
    test('reads Supabase retry countdowns', () {
      expect(
        parseAuthRetryDelay(
          'For security purposes, you can only request this after 44 seconds.',
        ),
        const Duration(seconds: 44),
      );
    });

    test('reads short retry formats', () {
      expect(
          parseAuthRetryDelay('Try again in 8s.'), const Duration(seconds: 8));
    });

    test('provides a cooldown for rate-limit errors without a duration', () {
      expect(
        parseAuthRetryDelay('Email rate limit exceeded'),
        const Duration(seconds: 60),
      );
    });

    test('does not classify ordinary authentication errors as cooldowns', () {
      expect(parseAuthRetryDelay('Invalid login credentials'), isNull);
    });
  });
}
