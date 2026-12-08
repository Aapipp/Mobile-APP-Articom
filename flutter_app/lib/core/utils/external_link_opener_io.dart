import 'package:flutter/services.dart';

const MethodChannel _launcherChannel = MethodChannel('com.articomm.app/launcher');

Future<bool> openExternalLink(String url) async {
  try {
    final opened = await _launcherChannel.invokeMethod<bool>(
      'openUrl',
      <String, String>{'url': url},
    );
    return opened ?? false;
  } catch (_) {
    return false;
  }
}
