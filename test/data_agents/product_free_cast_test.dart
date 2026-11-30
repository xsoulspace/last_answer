import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lastanswer/data_agents/product/product_cloud_resource.dart';
import 'package:lastanswer/data_agents/product/product_local_pair.dart';
import 'package:lastanswer/data_journal/palette_lanes.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart';
import 'package:xsoulspace_inference_core/xsoulspace_inference_core.dart';

const freeModel = 'nvidia/nemotron-3.5-super-vl:free';
const paidModel = 'deepseek/deepseek-v4.1-flash-1017';

http.Response _completion({
  required String model,
  required double cost,
  int statusCode = 200,
}) => http.Response(
  jsonEncode({
    'id': 'resp-1',
    'model': model,
    'choices': [
      {
        'message': {'role': 'assistant', 'content': 'a reply'},
        'finish_reason': 'stop',
      },
    ],
    'usage': {'prompt_tokens': 10, 'completion_tokens': 5, 'cost': cost},
  }),
  statusCode,
  headers: {'content-type': 'application/json'},
);

PaletteConfig _palette() => parsePaletteConfig({
  'providers': {
    'openrouter': {
      'transport': 'openrouter',
      'credential_env': 'OPENROUTER_API_KEY',
      'models': [
        {'id': freeModel},
        {'id': paidModel},
      ],
    },
  },
  'cast': [
    {
      'id': 'openrouter_nemotron35vl',
      'provider': 'openrouter',
      'model': freeModel,
      'role': 'generative',
      'primary': true,
    },
    {
      'id': 'openrouter_deepseek',
      'provider': 'openrouter',
      'model': paidModel,
      'role': 'generative',
    },
  ],
});

Future<ProductCloudBudget> _budget() async {
  final dir = await Directory.systemTemp.createTemp('free-cast-');
  addTearDown(() => dir.deleteSync(recursive: true));
  return ProductCloudBudget(File('${dir.path}/ledger.json'));
}

void main() {
  test('free tier is a real suffix in the host-import-free mirror', () {
    expect(isFreeModelId(freeModel), isTrue);
    expect(isFreeModelId(paidModel), isFalse);
    expect(isFreeModelId(' $freeModel '), isTrue);
  });

  test('declared primary generative cast resolves to the FREE model', () {
    expect(
      ProductLocalPair.harnessPrimaryModel(_palette()),
      freeModel,
    );
    // A builtin or absent primary is an honest absence, never a guessed
    // paid fallback passed off as the declared cast.
    final builtinOnly = parsePaletteConfig({
      'cast': [
        {'id': 'qwen', 'builtin': true, 'role': 'generative', 'primary': true},
      ],
    });
    expect(ProductLocalPair.harnessPrimaryModel(builtinOnly), isNull);
    final noPrimary = parsePaletteConfig({
      'cast': [
        {'id': 'qwen', 'builtin': true, 'role': 'generative'},
      ],
    });
    expect(ProductLocalPair.harnessPrimaryModel(noPrimary), isNull);
  });

  test('a free cast reserves no USD and logs provider cost honestly', () async {
    final budget = await _budget();
    budget
      ..limit = 0 // exhausted by the operator's measurement
      ..unknown = true; // a prior paid bill was never settled
    final reserved = budget.reserve(800000, 2000, free: true);
    expect(reserved, 0);
    expect(budget.pending, 0);
    budget.settle(reserved, 0, free: true);
    expect(budget.spent, 0);
    expect(budget.unknown, true);
    expect(budget.events.single, containsPair('free', true));
    expect(budget.events.single, containsPair('costUsd', 0.0));
    expect(budget.summary, containsPair('spent', 0.0));
  });

  test('a paid cast still refuses at a zero remaining budget', () async {
    final response = http.Response(
      jsonEncode({'data': {'limit_remaining': 0}}),
      200,
      headers: {'content-type': 'application/json'},
    );
    final environment = {'OPENROUTER_API_KEY': 'k'};
    final paid = await ProductLocalPair.preflightCloud(
      model: paidModel,
      httpClient: MockClient((_) async => response),
      environment: environment,
    );
    expect(paid['ok'], false);
    expect(paid['error'], 'cloud_budget_preflight_failed');

    final free = await ProductLocalPair.preflightCloud(
      model: freeModel,
      httpClient: MockClient((_) async => response),
      environment: environment,
    );
    expect(free['ok'], true);
    expect(free['free'], true);
    expect(free['providerRemainingUsd'], 0);

    final noKey = await ProductLocalPair.preflightCloud(
      model: freeModel,
      httpClient: MockClient((_) async => response),
      environment: const {},
    );
    expect(noKey['error'], 'openrouter_key_unavailable');
  });

  test('configured model reaches the wire; free path spends nothing', () async {
    final budget = await _budget();
    final bodies = <Map<String, dynamic>>[];
    final client = ProductCloudClient(
      apiKey: 'k',
      budget: budget,
      model: freeModel,
      httpClient: MockClient((request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return _completion(model: freeModel, cost: 0);
      }),
    );
    final result = await client.infer(
      InferenceRequest(prompt: 'hello', maxTokens: 64),
    );
    expect(result.success, isTrue);
    expect(result.data?.rawOutput, 'a reply');
    expect(bodies.single['model'], freeModel);
    expect(bodies.single.containsKey('provider'), isFalse);
    expect(budget.spent, 0);
    expect(budget.events.last, containsPair('free', true));
    expect(budget.events.last, containsPair('costUsd', 0.0));
  });

  test('a paid model still sends the price guard and settles its cost',
      () async {
    final budget = await _budget();
    final bodies = <Map<String, dynamic>>[];
    const configuredPaid = 'openrouter/another-paid-model';
    final client = ProductCloudClient(
      apiKey: 'k',
      budget: budget,
      model: configuredPaid,
      httpClient: MockClient((request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return _completion(model: configuredPaid, cost: 0.001);
      }),
    );
    final result = await client.infer(
      InferenceRequest(prompt: 'hello', maxTokens: 64),
    );
    expect(result.success, isTrue);
    expect(bodies.single['model'], configuredPaid);
    expect(bodies.single['provider'], isA<Map<String, dynamic>>());
    expect(budget.spent, closeTo(0.001, 1e-9));
    expect(budget.unknown, isFalse);
  });
}
