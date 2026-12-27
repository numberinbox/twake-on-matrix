import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
import 'package:twake_chat/config/go_routes/app_routes.dart';
import 'package:twake_chat/data/account/login_sessions.dart';
import 'package:twake_chat/domain/model/homeserver_summary.dart';
import 'package:twake_chat/embedding/host_sign_in.dart';
import 'package:twake_chat/providers/active_matrix_client_provider.dart';
import 'package:twake_chat/providers/login_sessions_provider.dart';
import 'package:twake_chat/widgets/layouts/agruments/logged_in_body_args.dart';
import 'package:twake_chat/widgets/twake_app.dart';

const _token = 'secret-chat-pass';
final _homeserver = Uri.parse('https://chat.numberinbox.test');

class _Client extends Fake implements Client {
  _Client(this.calls, {this.logged = false});

  final List<String> calls;
  bool logged;
  Object? loginError;
  Object? logoutError;

  @override
  final String clientName = 'chat';

  @override
  String? get userID => '@+12125550123:numberinbox.test';

  @override
  bool isLogged() => logged;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #login) {
      calls.add(
        'login ${invocation.positionalArguments.single} '
        '${invocation.namedArguments[#token]}',
      );
      final error = loginError;
      return error == null
          ? Future.value(
              LoginResponse(accessToken: 'a', deviceId: 'd', userId: 'u'),
            )
          : Future<LoginResponse>.error(error);
    }
    if (invocation.memberName == #logout) {
      calls.add('logout $clientName');
      final error = logoutError;
      if (error != null) return Future<void>.error(error);
      logged = false;
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

class _Sessions extends Fake implements LoginSessions {
  _Sessions(this.calls, this.client);

  final List<String> calls;
  final _Client client;
  final host = Completer<void>();
  Object? checkError;

  /// What the app does once a login is stored.
  void Function() registered = () {};

  @override
  Future<void> get attached => host.future;

  @override
  Future<Client> loginClient() async {
    calls.add('client');
    return client;
  }

  @override
  Future<HomeserverSummary> checkHomeserver(
    Client client,
    Uri homeserver, {
    Duration? timeout,
  }) async {
    calls.add('check $homeserver');
    if (checkError != null) throw checkError!;
    return HomeserverSummary(
      discoveryInformation: null,
      versions: GetVersionsResponse(versions: const []),
      loginFlows: const [],
    );
  }

  @override
  Future<T> trackLogin<T>(
    Client client,
    Future<T> Function() login, {
    required String loginType,
  }) async {
    calls.add('track $loginType');
    final result = await login();
    registered();
    return result;
  }
}

class _Active extends Notifier<Client?> {
  @override
  Client? build() => null;

  // ignore: use_setters_to_change_properties
  void set(Client? client) => state = client;
}

final _active = NotifierProvider<_Active, Client?>(_Active.new);

class _Clients extends AccountClients {
  _Clients(this.clients);

  final List<Client> clients;

  @override
  List<Client> build() => clients;
}

void main() {
  late List<String> calls;
  late _Client client;
  late _Sessions sessions;
  late List<Client> accounts;
  late ProviderContainer container;
  late HostSignIn chat;

  String location() => TwakeApp.router.routeInformationProvider.value.uri.path;

  setUp(() {
    calls = [];
    client = _Client(calls);
    sessions = _Sessions(calls, client)..host.complete();
    accounts = [client];
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        loginSessionsProvider.overrideWithValue(sessions),
        activeMatrixClientProvider.overrideWith((ref) => ref.watch(_active)),
        accountClientsProvider.overrideWith(() => _Clients(accounts)),
      ],
    );
    chat = HostSignIn(container);
    sessions.registered = () {
      client.logged = true;
      container.read(_active.notifier).set(client);
    };
    TwakeApp.router.go('/');
  });

  Future<void> signIn() => chat.signIn(homeserver: _homeserver, token: _token);

  test('checks the server, then logs in with the pass as a JWT', () async {
    await signIn();
    expect(calls, [
      'client',
      'check https://chat.numberinbox.test',
      'track m.login.token',
      'login org.matrix.login.jwt $_token',
    ]);
    expect(chat.userId, '@+12125550123:numberinbox.test');
  });

  test('opens the chat list with the new account', () async {
    await signIn();
    expect(location(), const RoomsRoute().location);
    final extra =
        TwakeApp.router.routeInformationProvider.value.state as dynamic;
    expect(extra.extra, LoggedInBodyArgs(newActiveClient: client));
  });

  test('waits until chat is ready', () async {
    sessions = _Sessions(calls, client);
    container.updateOverrides([
      loginSessionsProvider.overrideWithValue(sessions),
      activeMatrixClientProvider.overrideWith((ref) => ref.watch(_active)),
      accountClientsProvider.overrideWith(() => _Clients(accounts)),
    ]);
    sessions.registered = () {
      client.logged = true;
      container.read(_active.notifier).set(client);
    };
    var done = false;
    final signing = signIn().then((_) => done = true);
    await pumpEventQueue();
    expect(calls, isEmpty);
    expect(done, isFalse);
    sessions.host.complete();
    await signing;
    expect(calls, isNotEmpty);
  });

  test('finishes only once the account is the active one', () async {
    sessions.registered = () => client.logged = true;
    var done = false;
    final signing = signIn().then((_) => done = true);
    await pumpEventQueue();
    expect(done, isFalse);
    expect(location(), '/');
    container.read(_active.notifier).set(client);
    await signing;
    expect(location(), const RoomsRoute().location);
  });

  testWidgets('gives up after 30 s when the account never becomes active', (
    tester,
  ) async {
    // Completed inside the test's clock, so that `pump` drives what follows.
    sessions = _Sessions(calls, client)..host.complete();
    container.updateOverrides([
      loginSessionsProvider.overrideWithValue(sessions),
      activeMatrixClientProvider.overrideWith((ref) => ref.watch(_active)),
      accountClientsProvider.overrideWith(() => _Clients(accounts)),
    ]);
    Object? error;
    unawaited(signIn().then<void>((_) {}, onError: (Object e) => error = e));
    await tester.pump(const Duration(seconds: 29));
    expect(error, isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(error, isA<TimeoutException>());
    expect(location(), '/');
  });

  test('a server that cannot be reached fails without a login', () async {
    sessions.checkError = StateError('unreachable');
    await expectLater(signIn(), throwsStateError);
    expect(calls, ['client', 'check https://chat.numberinbox.test']);
    expect(location(), '/');
    expect(chat.userId, isNull);
  });

  test('a refused or expired pass fails without opening chat', () async {
    client.loginError = StateError('M_FORBIDDEN');
    await expectLater(
      signIn(),
      throwsA(predicate((e) => !e.toString().contains(_token))),
    );
    expect(location(), '/');
    expect(chat.userId, isNull);
    expect(
      Logs().outputEvents.where((e) => e.title.contains(_token)),
      isEmpty,
    );
  });

  test('has no user while signed out or before the login is stored', () {
    expect(chat.userId, isNull);
    container.read(_active.notifier).set(client);
    expect(chat.userId, isNull);
  });

  test('tells when the account is gone, and only then', () async {
    var gone = 0;
    chat.onSignedOut(() => gone++);
    await signIn();
    expect(gone, 0);
    container.read(_active.notifier).set(null);
    await pumpEventQueue();
    expect(gone, 1);
  });

  test('signs out every account that is signed in', () async {
    final second = _Client(calls, logged: true);
    client.logged = true;
    accounts
      ..add(second)
      ..add(_Client(calls));
    await chat.signOut();
    expect(calls, ['logout chat', 'logout chat']);
    expect(client.logged || second.logged, isFalse);
  });

  test('signing out when already signed out does nothing', () async {
    await chat.signOut();
    expect(calls, isEmpty);
  });

  test('a logout that fails is reported', () async {
    client
      ..logged = true
      ..logoutError = StateError('offline');
    await expectLater(chat.signOut(), throwsStateError);
  });
}
