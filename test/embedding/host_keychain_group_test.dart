import 'package:flutter_test/flutter_test.dart';
import 'package:twake_chat/config/app_config.dart';
import 'package:twake_chat/domain/keychain_sharing/keychain_sharing_manager.dart';
import 'package:twake_chat/embedding/host_sign_in.dart';

void main() {
  tearDown(() => hostKeychainGroup = null);

  test('keeps its own keychain group without a host', () {
    expect(KeychainSharingManager.group, AppConfig.iOSKeychainSharingId);
  });

  test("uses the host's keychain group when there is one", () {
    hostKeychainGroup = 'TEAM.example.shared';

    expect(KeychainSharingManager.group, 'TEAM.example.shared');
  });
}
