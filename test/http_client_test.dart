import 'package:flutter_test/flutter_test.dart';
import 'package:iz/core/http_client.dart';

void main() {
  test('shared HTTP client applies safe defaults and allows overrides', () {
    final standard = createHttpClient();
    final slower = createHttpClient(
      receiveTimeout: const Duration(seconds: 30),
    );
    addTearDown(() {
      standard.close(force: true);
      slower.close(force: true);
    });

    expect(standard.options.connectTimeout, defaultConnectTimeout);
    expect(standard.options.receiveTimeout, defaultReceiveTimeout);
    expect(standard.options.headers['Accept'], 'application/json');
    expect(slower.options.receiveTimeout, const Duration(seconds: 30));
  });
}
