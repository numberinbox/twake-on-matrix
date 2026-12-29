import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:twake_chat/config/app_config.dart';

/// The host app is NumberInbox: nothing a user reads may name Twake.
void main() {
  test('no translated text names Twake', () {
    final files = Directory(
      'assets/l10n',
    ).listSync().whereType<File>().where((file) => file.path.endsWith('.arb'));
    final named = <String>[];
    for (final file in files) {
      final texts = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      texts.forEach((key, value) {
        if (!key.startsWith('@') &&
            value is String &&
            value.toLowerCase().contains('twake')) {
          named.add('${file.uri.pathSegments.last}: $key');
        }
      });
    }
    expect(named, isEmpty);
  });

  test('the app name, contact address and links are NumberInbox', () {
    expect(AppConfig.applicationName, 'NumberInbox');
    expect(AppConfig.supportEmail, 'privacy@numberinbox.com');
    for (final link in [
      AppConfig.privacyUrl,
      AppConfig.appTermsOfUse,
      AppConfig.supportUrl,
      AppConfig.qrCodeDownloadUrl,
    ]) {
      expect(Uri.parse(link).host, 'numberinbox.com', reason: link);
    }
  });

  test('the setup screen shows our logo, not the Twake animation', () {
    for (final view in ['mobile', 'web']) {
      final source = File(
        'lib/pages/bootstrap/tom_bootstrap_dialog_${view}_view.dart',
      ).readAsStringSync();
      expect(source, isNot(contains('twakeLoading')), reason: view);
    }
  });
}
