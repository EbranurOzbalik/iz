import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iz/core/network_failure.dart';

void main() {
  test('network failures classify retryable connection problems', () {
    final request = RequestOptions(path: '/catalog');
    final timeout = NetworkFailure.from(
      DioException(
        requestOptions: request,
        type: DioExceptionType.receiveTimeout,
      ),
    );
    final offline = NetworkFailure.from(
      DioException(
        requestOptions: request,
        type: DioExceptionType.connectionError,
      ),
    );

    expect(timeout.kind, NetworkFailureKind.timeout);
    expect(timeout.canRetry, isTrue);
    expect(offline.kind, NetworkFailureKind.offline);
    expect(
      offline.message(resource: 'Filmler'),
      'Bağlantı kurulamadı. İnternet bağlantını kontrol et.',
    );
  });

  test('authentication and malformed responses are not blindly retried', () {
    final request = RequestOptions(path: '/catalog');
    final unauthorized = NetworkFailure.from(
      DioException.badResponse(
        statusCode: 401,
        requestOptions: request,
        response: Response(requestOptions: request, statusCode: 401),
      ),
    );

    expect(unauthorized.kind, NetworkFailureKind.unauthorized);
    expect(unauthorized.canRetry, isFalse);
    expect(
      NetworkFailure.from(const FormatException()).kind,
      NetworkFailureKind.invalidResponse,
    );
  });
}
