import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

const _installerChannel = MethodChannel('com.costpilot/app_update_installer');
const _updateBucket = 'costpilot-apk';
const _dismissedVersionPreference = 'costpilot.dismissed_app_update_version';

enum AppUpdateStatus {
  idle,
  checking,
  upToDate,
  updateAvailable,
  downloading,
  downloaded,
  installing,
  error,
  unsupported,
}

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.versionCode,
    required this.apkUrl,
    required this.forceUpdate,
    required this.releaseNotes,
  });

  final String latestVersion;
  final int versionCode;
  final String apkUrl;
  final bool forceUpdate;
  final String releaseNotes;

  factory AppUpdateInfo.fromMap(Map<String, dynamic> map) {
    final version = map['latest_version'];
    final rawCode = map['version_code'];
    final code = rawCode is num ? rawCode.toInt() : int.tryParse('$rawCode');
    final url = map['apk_url'];
    final notes = map['release_notes'];

    if (version is! String || version.trim().isEmpty) {
      throw const FormatException('The latest version is missing.');
    }
    if (code == null || code < 1) {
      throw const FormatException('The update version code is invalid.');
    }
    if (url is! String || url.trim().isEmpty) {
      throw const FormatException('The APK download URL is missing.');
    }

    return AppUpdateInfo(
      latestVersion: version.trim(),
      versionCode: code,
      apkUrl: url.trim(),
      forceUpdate: map['force_update'] == true,
      releaseNotes: notes is String ? notes.trim() : '',
    );
  }
}

class AppUpdateState {
  const AppUpdateState({
    this.installedVersion,
    this.installedVersionCode,
    this.update,
    this.status = AppUpdateStatus.idle,
    this.progress = 0,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.message,
  });

  final String? installedVersion;
  final int? installedVersionCode;
  final AppUpdateInfo? update;
  final AppUpdateStatus status;
  final double progress;
  final int downloadedBytes;
  final int totalBytes;
  final String? message;

  bool get isDownloading => status == AppUpdateStatus.downloading;
  bool get isDownloaded => status == AppUpdateStatus.downloaded;

  AppUpdateState copyWith({
    String? installedVersion,
    int? installedVersionCode,
    AppUpdateInfo? update,
    bool clearUpdate = false,
    AppUpdateStatus? status,
    double? progress,
    int? downloadedBytes,
    int? totalBytes,
    String? message,
    bool clearMessage = false,
  }) {
    return AppUpdateState(
      installedVersion: installedVersion ?? this.installedVersion,
      installedVersionCode: installedVersionCode ?? this.installedVersionCode,
      update: clearUpdate ? null : update ?? this.update,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      message: clearMessage ? null : message ?? this.message,
    );
  }
}

class AppUpdateController extends StateNotifier<AppUpdateState> {
  AppUpdateController({
    required SupabaseClient client,
    required SharedPreferences preferences,
  })  : _client = client,
        _preferences = preferences,
        super(const AppUpdateState());

  final SupabaseClient _client;
  final SharedPreferences _preferences;
  Future<bool>? _checkInProgress;
  Future<bool>? _downloadInProgress;
  String? _downloadedApkPath;

  Future<bool> checkForUpdate() {
    final runningCheck = _checkInProgress;
    if (runningCheck != null) return runningCheck;
    final check = _checkForUpdate();
    _checkInProgress = check;
    return check.whenComplete(() {
      _checkInProgress = null;
    });
  }

  Future<bool> _checkForUpdate() async {
    state = state.copyWith(
      status: AppUpdateStatus.checking,
      clearUpdate: true,
      clearMessage: true,
      progress: 0,
      downloadedBytes: 0,
      totalBytes: 0,
    );

    try {
      final package = await PackageInfo.fromPlatform();
      final installedCode = int.tryParse(package.buildNumber);
      if (installedCode == null) {
        throw const FormatException('The installed app version is invalid.');
      }

      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
        state = state.copyWith(
          installedVersion: package.version,
          installedVersionCode: installedCode,
          status: AppUpdateStatus.unsupported,
          message: 'In-app APK updates are available on Android only.',
        );
        return false;
      }

      final result = await _client
          .from('app_versions')
          .select(
            'latest_version, version_code, apk_url, force_update, release_notes',
          )
          .eq('id', 1)
          .maybeSingle()
          .timeout(const Duration(seconds: 20));

      if (result == null) {
        state = state.copyWith(
          installedVersion: package.version,
          installedVersionCode: installedCode,
          status: AppUpdateStatus.upToDate,
          message: 'No app release is published yet.',
        );
        return false;
      }

      final release = AppUpdateInfo.fromMap(result);
      if (release.versionCode <= installedCode) {
        state = state.copyWith(
          installedVersion: package.version,
          installedVersionCode: installedCode,
          status: AppUpdateStatus.upToDate,
          message: 'You are using the latest version.',
        );
        return false;
      }

      validateApkUrl(release.apkUrl);
      state = state.copyWith(
        installedVersion: package.version,
        installedVersionCode: installedCode,
        update: release,
        status: AppUpdateStatus.updateAvailable,
        message: null,
      );
      return true;
    } catch (error) {
      state = state.copyWith(
        status: AppUpdateStatus.error,
        message: _displayError(error),
      );
      return false;
    }
  }

  Future<bool> shouldPromptAutomatically() async {
    final release = state.update;
    if (release == null || state.status != AppUpdateStatus.updateAvailable) {
      return false;
    }
    if (release.forceUpdate) return true;
    return _preferences.getInt(_dismissedVersionPreference) !=
        release.versionCode;
  }

  Future<void> dismissOptionalUpdate() async {
    final release = state.update;
    if (release == null || release.forceUpdate) return;
    await _preferences.setInt(
      _dismissedVersionPreference,
      release.versionCode,
    );
  }

  Future<bool> downloadUpdate() {
    final runningDownload = _downloadInProgress;
    if (runningDownload != null) return runningDownload;
    final download = _downloadUpdate();
    _downloadInProgress = download;
    return download.whenComplete(() {
      _downloadInProgress = null;
    });
  }

  Future<bool> _downloadUpdate() async {
    final release = state.update;
    if (release == null) {
      state = state.copyWith(
        status: AppUpdateStatus.error,
        message: 'Check for updates before downloading.',
      );
      return false;
    }

    File? apkFile;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    try {
      final uri = validateApkUrl(release.apkUrl);
      state = state.copyWith(
        status: AppUpdateStatus.downloading,
        progress: 0,
        downloadedBytes: 0,
        totalBytes: 0,
        clearMessage: true,
      );

      final temporaryDirectory = await getTemporaryDirectory();
      final updateDirectory = Directory(
        '${temporaryDirectory.path}${Platform.pathSeparator}updates',
      );
      await updateDirectory.create(recursive: true);
      apkFile = File(
        '${updateDirectory.path}${Platform.pathSeparator}'
        'costpilot-${release.versionCode}.apk',
      );
      if (await apkFile.exists()) await apkFile.delete();

      final request =
          await client.getUrl(uri).timeout(const Duration(seconds: 30));
      request.followRedirects = false;
      request.headers.set(
          HttpHeaders.acceptHeader, 'application/vnd.android.package-archive');
      final response = await request.close().timeout(
            const Duration(seconds: 45),
          );
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'APK download failed with HTTP ${response.statusCode}.',
          uri: uri,
        );
      }
      if (response.contentLength == 0) {
        throw const FormatException('The downloaded APK is empty.');
      }

      final expectedBytes = response.contentLength;
      var receivedBytes = 0;
      var shownPercent = -1;
      final sink = apkFile.openWrite();
      try {
        await for (final chunk
            in response.timeout(const Duration(seconds: 45))) {
          sink.add(chunk);
          receivedBytes += chunk.length;
          final percent = expectedBytes > 0
              ? (receivedBytes * 100 ~/ expectedBytes).clamp(0, 100)
              : -1;
          if (percent != shownPercent) {
            shownPercent = percent;
            state = state.copyWith(
              progress: expectedBytes > 0 ? receivedBytes / expectedBytes : 0,
              downloadedBytes: receivedBytes,
              totalBytes: expectedBytes > 0 ? expectedBytes : 0,
            );
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      final downloadedLength = await apkFile.length();
      if (downloadedLength == 0 ||
          (expectedBytes > 0 && downloadedLength != expectedBytes)) {
        throw const FormatException(
          'The APK download was incomplete. Please try again.',
        );
      }
      final header = await apkFile.openRead(0, 2).fold<List<int>>(
        <int>[],
        (bytes, chunk) => bytes..addAll(chunk),
      );
      if (header.length < 2 || header[0] != 0x50 || header[1] != 0x4b) {
        throw const FormatException(
          'The server response is not a valid APK file.',
        );
      }

      _downloadedApkPath = apkFile.path;
      state = state.copyWith(
        status: AppUpdateStatus.downloaded,
        progress: 1,
        downloadedBytes: downloadedLength,
        totalBytes: expectedBytes > 0 ? expectedBytes : downloadedLength,
        message: 'Update downloaded. Confirm installation to continue.',
      );
      return true;
    } catch (error) {
      if (apkFile != null && await apkFile.exists()) {
        await apkFile.delete();
      }
      state = state.copyWith(
        status: AppUpdateStatus.error,
        message: _displayError(error),
      );
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> installDownloadedUpdate() async {
    final apkPath = _downloadedApkPath;
    if (apkPath == null) {
      state = state.copyWith(
        status: AppUpdateStatus.error,
        message: 'Download the update before installing it.',
      );
      return false;
    }

    try {
      final accepted = await _installerChannel.invokeMethod<bool>(
        'installApk',
        {'path': apkPath},
      );
      if (accepted != true) {
        state = state.copyWith(
          status: AppUpdateStatus.downloaded,
          message: 'Allow CostPilot to install unknown apps, then tap '
              'Install update again.',
        );
        return false;
      }
      state = state.copyWith(
        status: AppUpdateStatus.installing,
        message: 'Confirm the update in Android’s installer.',
      );
      return true;
    } on PlatformException catch (error) {
      state = state.copyWith(
        status: AppUpdateStatus.downloaded,
        message: error.message ?? 'Android could not open the installer.',
      );
      return false;
    } catch (error) {
      state = state.copyWith(
        status: AppUpdateStatus.downloaded,
        message: _displayError(error),
      );
      return false;
    }
  }

  void installerReturned() {
    if (state.status != AppUpdateStatus.installing) return;
    state = state.copyWith(
      status: AppUpdateStatus.downloaded,
      message: 'If you cancelled installation, tap Install update to try '
          'again.',
    );
  }

  static Uri validateApkUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl);
    final projectUri = Uri.tryParse(supabaseUrl);
    if (uri == null ||
        projectUri == null ||
        uri.scheme != 'https' ||
        uri.host != projectUri.host ||
        uri.port != 443 ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !uri.path.startsWith(
          '/storage/v1/object/public/$_updateBucket/',
        ) ||
        !uri.path.toLowerCase().endsWith('.apk')) {
      throw const FormatException(
        'The APK URL must point to a public APK in the CostPilot Supabase '
        'bucket.',
      );
    }
    return uri;
  }

  String _displayError(Object error) {
    if (error is FormatException) {
      return error.message;
    }
    if (error is HttpException) {
      return error.message;
    }
    if (error is TimeoutException || error is SocketException) {
      return 'The connection timed out. Check your internet and try again.';
    }
    if (error is PostgrestException) {
      return 'Could not check for updates. Verify the app_versions table and '
          'its public read policy in Supabase.';
    }
    return 'Something went wrong. Check your internet connection and try '
        'again.';
  }
}
