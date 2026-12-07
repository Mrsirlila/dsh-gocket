import 'package:dsh_client/dsh_client.dart';
import 'package:test/test.dart';

import 'support/fake_dsh.dart';

/// A catalog body as both 0.2.2 `session/modelCatalog` and 0.2.3
/// `models/catalog` serve it (same shape).
Map<String, Object?> catalog({String model = 'deepseek-flash'}) => {
  'default': {'provider': 'deepseek-official', 'model': model, 'reasoningEffort': 'high'},
  'routableProviders': ['deepseek-official'],
  'groups': [
    {
      'id': 'deepseek-official',
      'name': 'DeepSeek API',
      'models': [
        {
          'id': model,
          'name': 'DeepSeek-V4.1-Flash',
          'reasoning': {
            'efforts': [
              {'id': 'off', 'name': 'Off'},
              {'id': 'high', 'name': 'High'},
            ],
            'defaultEffort': 'high',
          },
        },
      ],
    },
  ],
  'failures': <Object?>[],
};

void main() {
  late FakeDsh host;
  late DshClient client;

  setUp(() async {
    host = await FakeDsh.start();
    client = await DshClient.connect(baseUri: host.baseUri, token: FakeDsh.token, startMux: false);
  });
  tearDown(() async {
    await client.close();
    await host.close();
  });

  List<Object?> methods() => [for (final call in host.rpcCalls) call['method']];

  test('a 0.2.2 Host keeps serving session/modelCatalog', () async {
    host.handlers['session/modelCatalog'] = (_) => {'ok': true, 'value': catalog()};

    final models = await client.listModels();

    expect(models.groups.single.id, 'deepseek-official');
    expect(models.defaultSelection!.model, 'deepseek-flash');
    expect(models.groups.single.models.single.efforts.map((e) => e.id), ['off', 'high']);
    expect(methods(), ['session/modelCatalog']);
  });

  test('a 0.2.3 Host that moved the catalog is read through models/catalog', () async {
    // No session/modelCatalog handler: the fake answers HTTP 404, like 0.2.3.
    host.handlers['models/catalog'] = (_) => {'ok': true, 'value': catalog(model: 'deepseek-pro')};

    final models = await client.listModels();

    expect(models.groups.single.id, 'deepseek-official');
    expect(models.defaultSelection!.model, 'deepseek-pro');
    expect(methods(), ['session/modelCatalog', 'models/catalog']);
  });

  test('the moved endpoint is remembered for later reads', () async {
    host.handlers['models/catalog'] = (_) => {'ok': true, 'value': catalog()};

    await client.listModels();
    await client.listModels();

    expect(methods(), ['session/modelCatalog', 'models/catalog', 'models/catalog']);
  });

  test('a business failure is reported, not mistaken for a moved endpoint', () async {
    host.handlers['session/modelCatalog'] = (_) => {
      'ok': false,
      'error': {'code': 'gateway/internal', 'message': 'catalog build failed', 'details': <String, Object?>{}},
    };
    host.handlers['models/catalog'] = (_) => {'ok': true, 'value': catalog()};

    await expectLater(
      client.listModels(),
      throwsA(isA<DshRemoteException>().having((e) => e.code, 'code', 'gateway/internal')),
    );
    expect(methods(), ['session/modelCatalog']);
  });

  test('the fallback failure itself surfaces', () async {
    await expectLater(client.listModels(), throwsA(isA<DshHttpException>().having((e) => e.statusCode, 'status', 404)));
    expect(methods(), ['session/modelCatalog', 'models/catalog']);
  });
}
