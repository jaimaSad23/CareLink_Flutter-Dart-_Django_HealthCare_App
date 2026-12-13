import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import '../lib/core/network/api_config.dart';
import '../lib/core/network/session_http.dart';
import '../lib/core/utils/local_greeting.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(SessionHttp.invalidate);
  test('local overnight and daytime boundaries', () {
    final expected = {0: 'Good night', 3: 'Good night', 5: 'Good morning',
      11: 'Good morning', 12: 'Good afternoon', 17: 'Good evening', 21: 'Good night'};
    for (final entry in expected.entries) {
      expect(localGreeting(DateTime(2026, 12, 14, entry.key)), entry.value);
    }
  });
  test('temporary GET failure retries and then returns the data', () async {
    var calls = 0;
    final client = SessionHttp(MockClient((request) async {
      calls++;
      return calls == 1 ? http.Response('Waking up', 503)
          : http.Response('{"ok":true}', 200, headers: {'content-type': 'application/json'});
    }));
    addTearDown(client.close);
    final response = await client.get(Uri.parse('${ApiConfig.baseUrl}/api/test-read/'));
    expect(response.statusCode, 200);
    expect(calls, 2);
  });
  test('write failure is never replayed', () async {
    var calls = 0;
    final client = SessionHttp(MockClient((request) async {
      calls++;
      return http.Response('Unavailable', 503);
    }));
    addTearDown(client.close);
    final response = await client.post(Uri.parse('${ApiConfig.baseUrl}/api/test-write/'));
    expect(response.statusCode, 503);
    expect(calls, 1);
  });
  test('concurrent identical reads are shared', () async {
    var calls = 0;
    final client = SessionHttp(MockClient((request) async {
      calls++;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return http.Response('[]', 200);
    }));
    addTearDown(client.close);
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/test-dedup/');
    final responses = await Future.wait([client.get(uri), client.get(uri)]);
    expect(responses.every((r) => r.statusCode == 200), isTrue);
    expect(calls, 1);
  });
}
