import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import '../lib/core/network/api_config.dart';
import '../lib/core/network/session_http.dart';

void main() {
  setUp(SessionHttp.invalidate);
  final url = Uri.parse('${ApiConfig.baseUrl}/api/patient/me/');

  test('stalled GET does not poison Retry', () async {
    final stalled = Completer<http.Response>();
    var calls = 0;
    final client = SessionHttp(MockClient((_) async {
      calls++;
      if (calls == 1) return stalled.future;
      return http.Response('{}', 200);
    }), const Duration(milliseconds: 30));
    addTearDown(client.close);
    await expectLater(client.get(url), throwsA(isA<TimeoutException>()));
    expect((await client.get(url)).statusCode, 200);
    expect(calls, 2);
    stalled.complete(http.Response('old', 200));
    expect((await client.get(url)).body, '{}');
  });

  test('old completion cannot overwrite invalidated response', () async {
    final first = Completer<http.Response>();
    final second = Completer<http.Response>();
    var calls = 0;
    final client = SessionHttp(MockClient((_) async {
      calls++;
      return calls == 1 ? first.future : second.future;
    }));
    addTearDown(client.close);
    final old = client.get(url);
    SessionHttp.invalidate();
    final fresh = client.get(url);
    first.complete(http.Response('old', 200));
    await old;
    final joined = client.get(url);
    second.complete(http.Response('new', 200));
    expect((await fresh).body, 'new');
    expect((await joined).body, 'new');
    expect((await client.get(url)).body, 'new');
    expect(calls, 2);
  });
}
