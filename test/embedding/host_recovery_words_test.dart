import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:twake_chat/data/datasource/recovery_words_data_source.dart';
import 'package:twake_chat/data/datasource_impl/recovery_words_data_source.provider.dart';
import 'package:twake_chat/data/datasource_impl/recovery_words_data_source_impl.dart';
import 'package:twake_chat/data/network/dio_client.dart';
import 'package:twake_chat/data/network/recovery_words/recovery_words_api.dart';
import 'package:twake_chat/data/network/recovery_words/recovery_words_api.provider.dart';
import 'package:twake_chat/di/global/get_it_initializer.dart';
import 'package:twake_chat/embedding/host_sign_in.dart';

class _HostStore extends Fake implements RecoveryWordsDataSource {}

void main() {
  final api = RecoveryWordsAPI(DioClient(Dio()));

  setUp(() {
    GetItInitializer().bindingDatasourceImpl();
    getIt.registerSingleton<RecoveryWordsAPI>(api);
  });

  tearDown(() async {
    hostRecoveryWords = null;
    await getIt.reset();
  });

  RecoveryWordsDataSource fromProvider() => ProviderContainer.test(
    overrides: [recoveryWordsApiProvider.overrideWithValue(api)],
  ).read(recoveryWordsDataSourceProvider);

  test("uses the host's store when there is one", () {
    final store = _HostStore();
    hostRecoveryWords = store;

    expect(getIt.get<RecoveryWordsDataSource>(), same(store));
    expect(fromProvider(), same(store));
  });

  test('keeps its own without a host', () {
    expect(
      getIt.get<RecoveryWordsDataSource>(),
      isA<RecoveryWordsDataSourceImpl>(),
    );
    expect(fromProvider(), isA<RecoveryWordsDataSourceImpl>());
  });
}
