import 'package:cost_pilot/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  group('localizedText', () {
    test('translates Bangla templates and preserves inserted values', () {
      expect(
        localizedText(
          const Locale('bn'),
          'Welcome back, {name}',
          values: const {'name': 'Tanzil'},
        ),
        'ফিরে আসার জন্য স্বাগতম, Tanzil',
      );
    });

    test('uses English text for the English locale', () {
      expect(
        localizedText(const Locale('en'), 'Food & dining'),
        'Food & dining',
      );
    });

    test('translates bKash launch actions', () {
      expect(
        localizedText(const Locale('bn'), 'Go to bKash'),
        'bKash-এ যান',
      );
      expect(
        localizedText(
          const Locale('bn'),
          'Could not open bKash: {error}',
          values: const {'error': 'Unavailable'},
        ),
        'bKash খোলা যায়নি: Unavailable',
      );
    });

    test('localizes a dynamic APK HTTP error', () {
      expect(
        localizedText(const Locale('bn'), 'APK download failed with HTTP 503.'),
        'HTTP 503 ত্রুটিতে APK ডাউনলোড ব্যর্থ হয়েছে।',
      );
    });

    test('translates password recovery labels and cooldown text', () {
      expect(
        localizedText(const Locale('bn'), 'Forgot password?'),
        'পাসওয়ার্ড ভুলে গেছেন?',
      );
      expect(
        localizedText(
          const Locale('bn'),
          'Wait {seconds} seconds before requesting another password reset code.',
          values: const {'seconds': 30},
        ),
        'আবার পাসওয়ার্ড রিসেট কোড চাইতে 30 সেকেন্ড অপেক্ষা করুন।',
      );
    });
  });

  testWidgets('formats Bangla currency and dates with the selected locale', (
    tester,
  ) async {
    await initializeDateFormatting('bn');
    String? money;
    String? date;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('bn'),
        supportedLocales: const [Locale('en'), Locale('bn')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) {
            money = localizedMoney(context, 1234);
            date = localizedDate(context, 'MMMM yyyy', DateTime(2026, 1));
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(money, '৳১,২৩৪');
    expect(date, isNot(contains('January')));
  });
}
