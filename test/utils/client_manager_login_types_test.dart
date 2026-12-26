import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:matrix/matrix.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:twake_chat/config/app_constants.dart';
import 'package:twake_chat/utils/client_manager.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late PathProviderPlatform paths;
  late Client client;

  setUpAll(() async {
    sqfliteFfiInit();
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('login_types');
    paths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(root.path);
    client = await ClientManager.createClient('login_types');
  });

  tearDownAll(() async {
    await client.dispose();
    PathProviderPlatform.instance = paths;
    root.deleteSync(recursive: true);
  });

  Future<Object?> check(List<String> flows) async {
    client.httpClient = MockClient((request) async {
      final body = request.url.path.endsWith('/versions')
          ? {
              'versions': ['v1.11'],
            }
          : request.url.path.endsWith('/login')
          ? {
              'flows': [
                for (final flow in flows) {'type': flow},
              ],
            }
          : <String, Object?>{};
      return http.Response(jsonEncode(body), 200);
    });
    try {
      await client.checkHomeserver(
        Uri.parse('https://chat.numberinbox.test'),
        checkWellKnown: false,
        fetchAuthMetadata: false,
      );
      return null;
    } catch (error) {
      return error;
    }
  }

  test('password, SSO and JWT logins are accepted', () {
    expect(
      client.supportedLoginTypes,
      containsAll([
        AuthenticationTypes.password,
        AuthenticationTypes.sso,
        AppConstants.jwtLoginType,
      ]),
    );
  });

  test('a server that offers only JWT passes the check', () async {
    expect(await check([AppConstants.jwtLoginType]), isNull);
  });

  test('a server that offers none of them is refused', () async {
    expect(await check(['m.login.custom']), isNotNull);
  });
}
