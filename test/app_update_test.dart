import 'package:flutter_test/flutter_test.dart';

import 'package:cost_pilot/state/app_update_service.dart';

void main() {
  test('parses app release metadata from Supabase', () {
    final update = AppUpdateInfo.fromMap({
      'latest_version': '1.0.2',
      'version_code': 3,
      'apk_url':
          'https://awoxirbvdqburzosgryt.supabase.co/storage/v1/object/public/costpilot-apk/app-release.apk',
      'force_update': true,
      'release_notes': 'Bug fixes',
    });

    expect(update.latestVersion, '1.0.2');
    expect(update.versionCode, 3);
    expect(update.forceUpdate, isTrue);
    expect(update.releaseNotes, 'Bug fixes');
  });

  test('rejects APK URLs outside the public CostPilot bucket', () {
    expect(
      () => AppUpdateController.validateApkUrl(
        'https://attacker.example/app-release.apk',
      ),
      throwsFormatException,
    );
    expect(
      () => AppUpdateController.validateApkUrl(
        'http://awoxirbvdqburzosgryt.supabase.co/'
        'storage/v1/object/public/costpilot-apk/app-release.apk',
      ),
      throwsFormatException,
    );
  });
}
