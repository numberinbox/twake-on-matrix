import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
import 'package:twake_chat/embedding/host_sign_in.dart';

const _user = '@+12125550123:numberinbox.test';

/// A request the server only lets through with `good`, as Synapse does.
class _Server {
  final attempts = <Map<String, Object?>?>[];

  Future<String> upload(AuthenticationData? auth) async {
    attempts.add(auth?.toJson());
    if (auth?.toJson()['token'] == 'good') return 'uploaded';
    throw MatrixException.fromJson({
      'session': 'session-1',
      'flows': [
        {
          'stages': ['org.matrix.login.jwt'],
        },
      ],
      if (auth != null) 'errcode': 'M_FORBIDDEN',
      if (auth != null) 'error': 'refused',
    });
  }
}

void main() {
  late _Server server;
  late int asked;

  setUp(() {
    server = _Server();
    asked = 0;
  });

  tearDown(() => hostChatPass = null);

  void passIs(String token) => hostChatPass = () async {
    asked++;
    return token;
  };

  /// Runs the request the way chat does, answering each time it waits.
  Future<UiaRequest<String>> request() async {
    late final UiaRequest<String> uia;
    uia = UiaRequest(
      request: server.upload,
      onUpdate: (state) {
        if (state == UiaRequestState.waitForUser) {
          answerWithHostPass(uia, _user);
        }
      },
    );
    await pumpEventQueue();
    return uia;
  }

  test('answers with a fresh pass', () async {
    passIs('good');

    final uia = await request();

    expect(uia.state, UiaRequestState.done);
    expect(uia.result, 'uploaded');
    expect(server.attempts, [
      null,
      {
        'type': 'org.matrix.login.jwt',
        'session': 'session-1',
        'token': 'good',
        'identifier': {'type': 'm.id.user', 'user': _user},
      },
    ]);
  });

  test('tries a refused pass once, then ends the request', () async {
    passIs('wrong');

    final uia = await request();

    expect(uia.state, UiaRequestState.fail);
    expect(asked, 1);
    expect(server.attempts, hasLength(2));
  });

  test('ends the request when there is no pass to be had', () async {
    hostChatPass = () async => throw StateError('signed out');

    final uia = await request();

    expect(uia.state, UiaRequestState.fail);
    expect(server.attempts, [null]);
  });
}
