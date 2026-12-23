import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

const appLanguagePreferenceKey = 'costpilot.language';

String appText(
  BuildContext context,
  String english, {
  Map<String, Object?> values = const {},
}) {
  return localizedText(
    Localizations.localeOf(context),
    english,
    values: values,
  );
}

String localizedText(
  Locale locale,
  String english, {
  Map<String, Object?> values = const {},
}) {
  final resolvedValues = Map<String, Object?>.of(values);
  var lookup = english;
  if (locale.languageCode == 'bn') {
    final downloadFailure =
        RegExp(r'^APK download failed with HTTP (\d+)\.$').firstMatch(lookup);
    if (downloadFailure != null) {
      lookup = 'APK download failed with HTTP {code}.';
      resolvedValues['code'] = downloadFailure.group(1);
    }
  }
  var result =
      locale.languageCode == 'bn' ? _bangla[lookup] ?? english : english;
  for (final entry in resolvedValues.entries) {
    result = result.replaceAll('{${entry.key}}', '${entry.value}');
  }
  return result;
}

String localizedDate(
  BuildContext context,
  String pattern,
  DateTime date,
) {
  return DateFormat(pattern, Localizations.localeOf(context).toString())
      .format(date);
}

String localizedMoney(BuildContext context, num amount) {
  final languageCode = Localizations.localeOf(context).languageCode;
  final formattedAmount =
      NumberFormat.decimalPattern('${languageCode}_BD').format(amount);
  return '৳$formattedAmount';
}

String localizedCategory(BuildContext context, String category) =>
    appText(context, category);

String localizedPaymentMethod(BuildContext context, String method) =>
    appText(context, method);

const _bangla = <String, String>{
  'Could not sync Supabase data: {error}':
      'Supabase-এর তথ্য সিঙ্ক করা যায়নি: {error}',
  'Could not save language choice.': 'ভাষার পছন্দ সংরক্ষণ করা যায়নি।',
  'there': 'আপনি',
  'Checking…': 'যাচাই হচ্ছে…',
  'CostPilot {version}': 'CostPilot {version}',
  'Settings': 'সেটিংস',
  'Account and cloud sync': 'অ্যাকাউন্ট ও ক্লাউড সিঙ্ক',
  'Toggle theme': 'থিম পরিবর্তন',
  'Add transaction': 'লেনদেন যোগ করুন',
  'Home': 'হোম',
  'Activity': 'লেনদেন',
  'Budgets': 'বাজেট',
  'Reports': 'রিপোর্ট',
  'YOUR MONEY AT A GLANCE': 'আপনার অর্থের সংক্ষিপ্ত চিত্র',
  'Welcome back, {name}': 'ফিরে আসার জন্য স্বাগতম, {name}',
  'Here’s what’s happening with your money this month.':
      'এই মাসে আপনার আয়-ব্যয়ের সারসংক্ষেপ এখানে দেখুন।',
  'Total balance': 'মোট ব্যালেন্স',
  'Available balance': 'হাতে থাকা ব্যালেন্স',
  'After expenses and savings': 'খরচ ও সঞ্চয় বাদে',
  'Set monthly savings amount': 'মাসিক সঞ্চয়ের পরিমাণ নির্ধারণ',
  'Set monthly savings': 'মাসিক সঞ্চয় নির্ধারণ',
  'Monthly income: {amount}': 'মাসিক আয়: {amount}',
  'Savings must be less than monthly income.':
      'সঞ্চয়ের পরিমাণ মাসিক আয়ের চেয়ে কম হতে হবে।',
  'Savings amount': 'সঞ্চয়ের পরিমাণ',
  'Enter zero or a positive amount.': 'শূন্য বা ধনাত্মক পরিমাণ লিখুন।',
  'Save savings': 'সঞ্চয় সংরক্ষণ',
  'Could not save savings: {error}': 'সঞ্চয় সংরক্ষণ করা যায়নি: {error}',
  'Want to send money?': 'টাকা পাঠাতে চান?',
  'Open bKash to choose a recipient and send money.':
      'প্রাপক বেছে টাকা পাঠাতে bKash খুলুন।',
  'Go to bKash': 'bKash-এ যান',
  'bKash is not installed. Opening Google Play.':
      'bKash ইনস্টল করা নেই। Google Play খোলা হচ্ছে।',
  'Could not open bKash: {error}': 'bKash খোলা যায়নি: {error}',
  'This month': 'এই মাস',
  '{count} deposits': '{count}টি জমা',
  '{count} transactions': '{count}টি লেনদেন',
  'Income': 'আয়',
  'Expenses': 'ব্যয়',
  'Savings': 'সঞ্চয়',
  '{rate}% of income': 'আয়ের {rate}%',
  'Cash flow': 'অর্থের প্রবাহ',
  'Income and expenses over the last 7 days': 'গত ৭ দিনের আয় ও ব্যয়',
  'Monthly budget': 'মাসিক বাজেট',
  '{count} categories': '{count}টি খাত',
  'Recent transactions': 'সাম্প্রতিক লেনদেন',
  'No transactions this month yet.': 'এই মাসে এখনো কোনো লেনদেন নেই।',
  'Every little money move, all in one place.':
      'আপনার প্রতিটি আর্থিক লেনদেন এক জায়গায়।',
  'No transactions for {month}.': '{month}-এ কোনো লেনদেন নেই।',
  'Previous month': 'আগের মাস',
  'Next month': 'পরের মাস',
  'Edit transaction': 'লেনদেন সম্পাদনা',
  'Delete transaction': 'লেনদেন মুছুন',
  'Spending limits for {month}': '{month}-এর ব্যয়ের সীমা',
  'Edit': 'সম্পাদনা',
  'A budget is a guide, not a rulebook. Adjust your limits as your month changes.':
      'বাজেট একটি দিকনির্দেশনা। মাসের পরিস্থিতি অনুযায়ী সীমা বদলান।',
  '{rate}% used': '{rate}% ব্যবহৃত',
  'A clearer picture of how you earn, spend, and save.':
      'আপনার আয়, ব্যয় ও সঞ্চয়ের পরিষ্কার চিত্র।',
  'Spending by category · {month}': 'খাতভিত্তিক ব্যয় · {month}',
  'Add expenses in this month to see the breakdown.':
      'বিস্তারিত দেখতে এই মাসের ব্যয় যোগ করুন।',
  'You allocated {amount} to savings in {month}.':
      '{month}-এ সঞ্চয়ের জন্য {amount} বরাদ্দ করেছেন।',
  'Monthly comparison': 'মাসভিত্তিক তুলনা',
  'Income and expenses over the last 6 months': 'গত ৬ মাসের আয় ও ব্যয়',
  'Highest recorded income': 'সর্বোচ্চ নথিভুক্ত আয়',
  'Highest recorded expenses': 'সর্বোচ্চ নথিভুক্ত ব্যয়',
  '{label} · Add records to compare months':
      '{label} · মাস তুলনা করতে লেনদেন যোগ করুন',
  '{label} · {month}': '{label} · {month}',
  'Expense': 'ব্যয়',
  'Description': 'বিবরণ',
  'e.g. Lunch with friends': 'যেমন: বন্ধুদের সঙ্গে দুপুরের খাবার',
  'Add a description': 'একটি বিবরণ লিখুন',
  'Amount': 'পরিমাণ',
  'Enter an amount above zero': 'শূন্যের চেয়ে বেশি পরিমাণ লিখুন',
  'Category': 'খাত',
  'Payment method': 'পেমেন্টের মাধ্যম',
  'Could not save: {error}': 'সংরক্ষণ করা যায়নি: {error}',
  'Save transaction': 'লেনদেন সংরক্ষণ',
  'Save changes': 'পরিবর্তন সংরক্ষণ',
  'Delete transaction?': 'লেনদেনটি মুছবেন?',
  '“{title}” will be removed.': '“{title}” মুছে যাবে।',
  'Cancel': 'বাতিল',
  'Delete': 'মুছুন',
  'Could not delete: {error}': 'মুছে ফেলা যায়নি: {error}',
  'Edit monthly limits': 'মাসিক সীমা সম্পাদনা',
  'Enter zero or a positive amount': 'শূন্য বা ধনাত্মক পরিমাণ লিখুন',
  'Could not save limits: {error}': 'সীমা সংরক্ষণ করা যায়নি: {error}',
  'Save limits': 'সীমা সংরক্ষণ',
  'App version': 'অ্যাপের সংস্করণ',
  'Installed version: {version}{build}': 'ইনস্টল করা সংস্করণ: {version}{build}',
  ' (build {code})': ' (বিল্ড {code})',
  'Downloading {percent}%': '{percent}% ডাউনলোড হচ্ছে',
  'Downloading…': 'ডাউনলোড হচ্ছে…',
  'Latest version: {version}': 'সর্বশেষ সংস্করণ: {version}',
  'Check for Updates': 'আপডেট খুঁজুন',
  'View update': 'আপডেট দেখুন',
  'Install update': 'আপডেট ইনস্টল করুন',
  'Update check complete.': 'আপডেট পরীক্ষা সম্পন্ন।',
  'Check for the latest CostPilot release.':
      'CostPilot-এর সর্বশেষ সংস্করণ খুঁজুন।',
  'Checking for updates…': 'আপডেট খোঁজা হচ্ছে…',
  'You are using the latest version.': 'আপনি সর্বশেষ সংস্করণ ব্যবহার করছেন।',
  'A new version is available.': 'নতুন সংস্করণ পাওয়া গেছে।',
  'Downloading update…': 'আপডেট ডাউনলোড হচ্ছে…',
  'Update downloaded.': 'আপডেট ডাউনলোড হয়েছে।',
  'Opening Android installer…': 'Android ইনস্টলার খোলা হচ্ছে…',
  'Update check failed.': 'আপডেট পরীক্ষা করা যায়নি।',
  'In-app APK updates are available on Android only.':
      'অ্যাপের ভেতর APK আপডেট শুধু Android-এ পাওয়া যায়।',
  'New Update Available!': 'নতুন আপডেট পাওয়া গেছে!',
  'Later': 'পরে',
  'Update Now': 'এখনই আপডেট',
  'Language': 'ভাষা',
  'Choose your preferred app language.': 'অ্যাপের ভাষা বেছে নিন।',
  'English': 'English',
  'বাংলা': 'বাংলা',
  'Sign in to manage your own finances. Income and expenses are entered manually and kept private to your account.':
      'নিজের অর্থ পরিচালনা করতে সাইন ইন করুন। আয় ও ব্যয় হাতে লিখুন; তথ্য আপনার অ্যাকাউন্টেই ব্যক্তিগত থাকবে।',
  'Create your account': 'অ্যাকাউন্ট তৈরি করুন',
  'Sign in to continue': 'চালিয়ে যেতে সাইন ইন করুন',
  'Forgot password?': 'পাসওয়ার্ড ভুলে গেছেন?',
  'Reset your password': 'পাসওয়ার্ড রিসেট করুন',
  'Enter the code sent to your email and choose a new password.':
      'ইমেইলে পাঠানো কোড লিখে নতুন পাসওয়ার্ড দিন।',
  'Enter your account email and we will send a password reset code.':
      'আপনার অ্যাকাউন্টের ইমেইল লিখুন, আমরা পাসওয়ার্ড রিসেট কোড পাঠাব।',
  'Email': 'ইমেইল',
  'Enter a valid email address.': 'সঠিক ইমেইল ঠিকানা লিখুন।',
  'Email code': 'ইমেইল কোড',
  'Enter the code from your email.': 'ইমেইলে পাওয়া কোডটি লিখুন।',
  'New password': 'নতুন পাসওয়ার্ড',
  'Confirm new password': 'নতুন পাসওয়ার্ড নিশ্চিত করুন',
  'Confirm your new password.': 'নতুন পাসওয়ার্ডটি নিশ্চিত করুন।',
  'Passwords do not match.': 'পাসওয়ার্ড দুটি মিলছে না।',
  'Password': 'পাসওয়ার্ড',
  'Use at least 6 characters.': 'কমপক্ষে ৬টি অক্ষর ব্যবহার করুন।',
  'Enter your password.': 'আপনার পাসওয়ার্ড লিখুন।',
  'Wait {seconds} seconds before requesting another confirmation email. You can still sign in.':
      'আবার নিশ্চিতকরণ ইমেইল চাইতে {seconds} সেকেন্ড অপেক্ষা করুন। এ সময়ও সাইন ইন করতে পারবেন।',
  'Wait {seconds} seconds before requesting another password reset code.':
      'আবার পাসওয়ার্ড রিসেট কোড চাইতে {seconds} সেকেন্ড অপেক্ষা করুন।',
  'Too many attempts. Try again in {seconds} seconds.':
      'অনেকবার চেষ্টা করা হয়েছে। {seconds} সেকেন্ড পর আবার চেষ্টা করুন।',
  'Wait {seconds} s': '{seconds} সেকেন্ড অপেক্ষা করুন',
  'Create account': 'অ্যাকাউন্ট তৈরি করুন',
  'Send reset code': 'রিসেট কোড পাঠান',
  'Reset password': 'পাসওয়ার্ড রিসেট করুন',
  'Sign in': 'সাইন ইন',
  'Back to sign in': 'সাইন ইন-এ ফিরে যান',
  'Already have an account? Sign in': 'আগে থেকেই অ্যাকাউন্ট আছে? সাইন ইন করুন',
  'New to CostPilot? Create an account': 'CostPilot-এ নতুন? অ্যাকাউন্ট খুলুন',
  'Resend in {seconds} s': '{seconds} সেকেন্ড পর আবার পাঠান',
  'Resend code in {seconds} s': '{seconds} সেকেন্ড পর কোড আবার পাঠান',
  'Resend reset code': 'রিসেট কোড আবার পাঠান',
  'Resend confirmation email': 'নিশ্চিতকরণ ইমেইল আবার পাঠান',
  'A password reset code was sent. Check your inbox and spam folder.':
      'পাসওয়ার্ড রিসেট কোড পাঠানো হয়েছে। ইনবক্স ও স্প্যাম ফোল্ডার দেখুন।',
  'Too many password-reset requests.': 'পাসওয়ার্ড রিসেটের অনুরোধ বেশি হয়েছে।',
  'Password reset successfully. Sign in with your new password.':
      'পাসওয়ার্ড রিসেট হয়েছে। নতুন পাসওয়ার্ড দিয়ে সাইন ইন করুন।',
  'Your password is managed securely by Supabase Authentication; CostPilot never stores it in your finance tables.':
      'আপনার পাসওয়ার্ড Supabase Authentication নিরাপদে পরিচালনা করে; CostPilot এটি আর্থিক তথ্যের টেবিলে রাখে না।',
  'Confirm your email using the link we sent, then sign in. Open the link on this device to return to CostPilot.':
      'পাঠানো লিংক দিয়ে ইমেইল নিশ্চিত করে সাইন ইন করুন। CostPilot-এ ফিরতে এই ডিভাইসেই লিংকটি খুলুন।',
  'Confirm your email before signing in. Check your inbox or resend the confirmation link.':
      'সাইন ইন করার আগে ইমেইল নিশ্চিত করুন। ইনবক্স দেখুন অথবা নিশ্চিতকরণ লিংক আবার পাঠান।',
  'Too many confirmation-email requests.':
      'নিশ্চিতকরণ ইমেইলের অনুরোধ বেশি হয়েছে।',
  'Too many sign-in attempts.': 'সাইন ইন করার চেষ্টা বেশি হয়েছে।',
  'Enter the email address you used to sign up.':
      'সাইন আপে ব্যবহৃত ইমেইল ঠিকানা লিখুন।',
  'A new confirmation link was sent. Check your inbox and spam folder.':
      'নতুন নিশ্চিতকরণ লিংক পাঠানো হয়েছে। ইনবক্স ও স্প্যাম ফোল্ডার দেখুন।',
  'Could not connect to your account. Check your internet and credentials, then try again.':
      'অ্যাকাউন্টে সংযোগ করা যায়নি। ইন্টারনেট ও লগইন তথ্য যাচাই করে আবার চেষ্টা করুন।',
  'Account': 'অ্যাকাউন্ট',
  'Signed in': 'সাইন ইন করা আছে',
  'Sign in to manage your CostPilot account.':
      'CostPilot অ্যাকাউন্ট পরিচালনা করতে সাইন ইন করুন।',
  'Sync now': 'এখন সিঙ্ক করুন',
  'Import device data': 'ডিভাইসের তথ্য আমদানি',
  'Sign out': 'সাইন আউট',
  'Import device data?': 'ডিভাইসের তথ্য আমদানি করবেন?',
  'Upload {count} locally saved transactions and this device’s budget limits to your account? Matching records will be updated. This may include demo entries from an older app version; only import if these records belong to you.':
      'এই ডিভাইসে সংরক্ষিত {count}টি লেনদেন ও বাজেট সীমা অ্যাকাউন্টে পাঠাবেন? মিলে যাওয়া তথ্য হালনাগাদ হবে। পুরোনো সংস্করণের নমুনা তথ্যও থাকতে পারে—শুধু নিজের তথ্য হলে আমদানি করুন।',
  'Import and sync': 'আমদানি ও সিঙ্ক',
  'Cloud data is up to date.': 'ক্লাউডের তথ্য হালনাগাদ আছে।',
  'Device data imported.': 'ডিভাইসের তথ্য আমদানি হয়েছে।',
  'Check your internet connection and try again, or continue with this device’s saved data.':
      'ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন, অথবা এই ডিভাইসে সংরক্ষিত তথ্য দিয়ে চালিয়ে যান।',
  'Try again': 'আবার চেষ্টা করুন',
  'Continue offline': 'অফলাইনে চালিয়ে যান',
  'Could not load your account data': 'অ্যাকাউন্টের তথ্য লোড করা যায়নি',
  'No app release is published yet.': 'এখনো কোনো অ্যাপ আপডেট প্রকাশিত হয়নি।',
  'Check for updates before downloading.': 'ডাউনলোডের আগে আপডেট খুঁজুন।',
  'Update downloaded. Confirm installation to continue.':
      'আপডেট ডাউনলোড হয়েছে। চালিয়ে যেতে ইনস্টলেশন নিশ্চিত করুন।',
  'Download the update before installing it.':
      'ইনস্টল করার আগে আপডেট ডাউনলোড করুন।',
  'Allow CostPilot to install unknown apps, then tap Install update again.':
      'CostPilot-কে অজানা অ্যাপ ইনস্টল করার অনুমতি দিয়ে আবার “আপডেট ইনস্টল” চাপুন।',
  'Confirm the update in Android’s installer.':
      'Android ইনস্টলারে আপডেট নিশ্চিত করুন।',
  'Android could not open the installer.': 'Android ইনস্টলার খোলা যায়নি।',
  'If you cancelled installation, tap Install update to try again.':
      'ইনস্টল বাতিল করলে আবার চেষ্টা করতে “আপডেট ইনস্টল” চাপুন।',
  'The connection timed out. Check your internet and try again.':
      'সংযোগের সময়সীমা শেষ হয়েছে। ইন্টারনেট দেখে আবার চেষ্টা করুন।',
  'Could not check for updates. Verify the app_versions table and its public read policy in Supabase.':
      'আপডেট খোঁজা যায়নি। Supabase-এর app_versions টেবিল ও public read policy যাচাই করুন।',
  'The latest version is missing.': 'সর্বশেষ সংস্করণের তথ্য নেই।',
  'The update version code is invalid.': 'আপডেট সংস্করণ কোডটি সঠিক নয়।',
  'The APK download URL is missing.': 'APK ডাউনলোড লিংক পাওয়া যায়নি।',
  'The installed app version is invalid.':
      'ইনস্টল করা অ্যাপের সংস্করণ সঠিক নয়।',
  'APK download failed with HTTP {code}.':
      'HTTP {code} ত্রুটিতে APK ডাউনলোড ব্যর্থ হয়েছে।',
  'The downloaded APK is empty.': 'ডাউনলোড করা APK ফাইলটি খালি।',
  'The APK download was incomplete. Please try again.':
      'APK ডাউনলোড সম্পূর্ণ হয়নি। আবার চেষ্টা করুন।',
  'The server response is not a valid APK file.':
      'সার্ভার থেকে বৈধ APK ফাইল পাওয়া যায়নি।',
  'The APK URL must point to a public APK in the CostPilot Supabase bucket.':
      'APK লিংকটি CostPilot-এর Supabase bucket-এর public APK-তে যেতে হবে।',
  'Something went wrong. Check your internet connection and try again.':
      'সমস্যা হয়েছে। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
  'Food & dining': 'খাবার ও রেস্তোরাঁ',
  'Transport': 'যাতায়াত',
  'Shopping': 'কেনাকাটা',
  'Bills & utilities': 'বিল ও পরিষেবা',
  'Health': 'স্বাস্থ্য',
  'Entertainment': 'বিনোদন',
  'Other': 'অন্যান্য',
  'Salary': 'বেতন',
  'Freelance': 'ফ্রিল্যান্স',
  'Investment': 'বিনিয়োগ',
  'Gift': 'উপহার',
  'Mobile wallet': 'মোবাইল ওয়ালেট',
  'Cash': 'নগদ',
  'Card': 'কার্ড',
  'Bank transfer': 'ব্যাংক ট্রান্সফার',
  'Invalid login credentials': 'লগইন তথ্য সঠিক নয়।',
  'Email not confirmed': 'ইমেইল নিশ্চিত করা হয়নি।',
  'User already registered': 'এই ইমেইল দিয়ে অ্যাকাউন্ট আগে থেকেই খোলা আছে।',
};
