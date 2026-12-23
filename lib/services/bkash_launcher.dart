import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

enum BkashLaunchDestination { app, store, website }

class BkashLauncher {
  static const _channel = MethodChannel('com.costpilot/bkash_launcher');
  static final _website = Uri.parse('https://www.bkash.com/');

  Future<BkashLaunchDestination> open() async {
    if (kIsWeb) {
      final launched = await launchUrl(
        _website,
        webOnlyWindowName: '_blank',
      );
      if (!launched) throw StateError('Could not open the bKash website.');
      return BkashLaunchDestination.website;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final destination = await _channel.invokeMethod<String>('open');
      return switch (destination) {
        'app' => BkashLaunchDestination.app,
        'store' => BkashLaunchDestination.store,
        _ => throw StateError('Android did not open bKash or its app listing.'),
      };
    }

    final launched = await launchUrl(
      _website,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) throw StateError('Could not open the bKash website.');
    return BkashLaunchDestination.website;
  }
}
