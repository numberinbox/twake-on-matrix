import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:matrix/matrix.dart';
import 'package:twake_chat/config/app_constants.dart';
import 'package:twake_chat/config/go_routes/app_routes.dart';
import 'package:twake_chat/data/datasource/recovery_words_data_source.dart';
import 'package:twake_chat/providers/active_matrix_client_provider.dart';
import 'package:twake_chat/providers/login_sessions_provider.dart';
import 'package:twake_chat/utils/client_manager.dart';
import 'package:twake_chat/widgets/layouts/agruments/logged_in_body_args.dart';
import 'package:twake_chat/widgets/twake_app.dart';

/// Signs out of the whole host app. When set, "Log out" in chat calls it instead
/// of signing out of chat alone.
Future<void> Function()? hostSignOut;

/// Where a host app keeps the recovery key; without it chat uses a ToM server.
RecoveryWordsDataSource? hostRecoveryWords;

/// A fresh pass for the chat server, from a host app. It proves who is asking
/// when the server wants that again, as before an encryption reset.
Future<String> Function()? hostChatPass;

final _answered = Expando<bool>();

/// Answers [uia] with a fresh [hostChatPass] for [userId]. Only once: a server
/// that asks again has refused it.
Future<void> answerWithHostPass(UiaRequest<dynamic> uia, String userId) async {
  if (_answered[uia] ?? false) return uia.cancel();
  _answered[uia] = true;
  try {
    await uia.completeStage(
      AuthenticationData(
        type: AppConstants.jwtLoginType,
        session: uia.session,
        additionalFields: {
          'token': await hostChatPass!(),
          'identifier': AuthenticationUserIdentifier(user: userId).toJson(),
        },
      ),
    );
  } catch (error) {
    uia.cancel(error is Exception ? error : Exception(error));
  }
}

/// The iOS keychain group of the host app, which the host is entitled to use.
String? hostKeychainGroup;

/// Told when an iPhone notification opens chat, so the host can show it.
void Function()? hostChatOpened;

/// Lets a host app sign the chat in and out, with no login screen.
///
/// The chat app has to be in the tree: its `MatrixState` hosts the sessions.
class HostSignIn {
  HostSignIn(this._container);

  final ProviderContainer _container;

  /// The signed-in account, or null.
  String? get userId {
    final client = _container.read(activeMatrixClientProvider);
    return client != null && client.isLogged() ? client.userID : null;
  }

  /// Signs in with [token], a JWT that [homeserver] trusts.
  Future<void> signIn({required Uri homeserver, required String token}) async {
    final sessions = _container.read(loginSessionsProvider);
    await sessions.attached;
    final client = await sessions.loginClient();
    await sessions.checkHomeserver(client, homeserver);
    await sessions.trackLogin(
      client,
      () => client.login(AppConstants.jwtLoginType, token: token),
      loginType: LoginType.mLoginToken,
    );
    await _registered();
    // The login screens leave by themselves; here there is none.
    TwakeApp.router.go(
      const RoomsRoute().location,
      extra: LoggedInBodyArgs(newActiveClient: client),
    );
  }

  /// Waits until the account is the active one, so that [userId] and
  /// [signOut] see it as soon as [signIn] ends.
  Future<void> _registered() async {
    final done = Completer<void>();
    final subscription = _container.listen(activeMatrixClientProvider, (_, _) {
      if (userId != null && !done.isCompleted) done.complete();
    }, fireImmediately: true);
    try {
      await done.future.timeout(const Duration(seconds: 30));
    } finally {
      subscription.close();
    }
  }

  /// Calls [listener] when the account is gone, whoever signed it out.
  void onSignedOut(void Function() listener) {
    _container.listen(activeMatrixClientProvider, (_, client) {
      if (client == null) listener();
    });
  }

  Future<void> signOut() async {
    final clients = _container.read(accountClientsProvider);
    for (final client in ClientManager.loggedIn(clients)) {
      await client.logout();
    }
  }
}
