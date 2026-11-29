import 'package:dio/dio.dart';

enum NetworkFailureKind {
  cancelled,
  offline,
  timeout,
  unauthorized,
  rateLimited,
  server,
  invalidResponse,
  unknown,
}

class NetworkFailure {
  const NetworkFailure(this.kind, {this.statusCode});

  final NetworkFailureKind kind;
  final int? statusCode;

  bool get canRetry => switch (kind) {
    NetworkFailureKind.cancelled ||
    NetworkFailureKind.unauthorized ||
    NetworkFailureKind.invalidResponse => false,
    _ => true,
  };

  static NetworkFailure from(Object error) {
    if (error is FormatException) {
      return const NetworkFailure(NetworkFailureKind.invalidResponse);
    }
    if (error is DioException) {
      final status = error.response?.statusCode;
      if (CancelToken.isCancel(error) ||
          error.type == DioExceptionType.cancel) {
        return NetworkFailure(NetworkFailureKind.cancelled, statusCode: status);
      }
      if (status == 401 || status == 403) {
        return NetworkFailure(
          NetworkFailureKind.unauthorized,
          statusCode: status,
        );
      }
      if (status == 429) {
        return NetworkFailure(
          NetworkFailureKind.rateLimited,
          statusCode: status,
        );
      }
      if (status != null && status >= 500) {
        return NetworkFailure(NetworkFailureKind.server, statusCode: status);
      }
      return switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout => NetworkFailure(
          NetworkFailureKind.timeout,
          statusCode: status,
        ),
        DioExceptionType.connectionError => NetworkFailure(
          NetworkFailureKind.offline,
          statusCode: status,
        ),
        DioExceptionType.badResponse => NetworkFailure(
          NetworkFailureKind.invalidResponse,
          statusCode: status,
        ),
        _ => NetworkFailure(NetworkFailureKind.unknown, statusCode: status),
      };
    }
    return const NetworkFailure(NetworkFailureKind.unknown);
  }

  String message({required String resource}) => switch (kind) {
    NetworkFailureKind.offline =>
      'Bağlantı kurulamadı. İnternet bağlantını kontrol et.',
    NetworkFailureKind.timeout =>
      '$resource yüklenirken bağlantı uzun sürdü. Tekrar deneyebilirsin.',
    NetworkFailureKind.rateLimited =>
      'Servis şu an yoğun. Biraz bekleyip tekrar deneyebilirsin.',
    NetworkFailureKind.server =>
      '$resource servisi şu an yanıt veremiyor. Daha sonra tekrar dene.',
    NetworkFailureKind.unauthorized =>
      '$resource kataloğuna şu an erişilemiyor. Daha sonra tekrar dene.',
    NetworkFailureKind.invalidResponse =>
      '$resource yanıtı okunamadı. Daha sonra tekrar dene.',
    NetworkFailureKind.cancelled || NetworkFailureKind.unknown =>
      '$resource yüklenemedi. Bağlantını kontrol edip tekrar deneyebilirsin.',
  };
}
