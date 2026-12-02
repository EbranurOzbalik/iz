import 'package:dio/dio.dart';

const defaultConnectTimeout = Duration(seconds: 10);
const defaultReceiveTimeout = Duration(seconds: 20);

Dio createHttpClient({
  Duration connectTimeout = defaultConnectTimeout,
  Duration receiveTimeout = defaultReceiveTimeout,
}) => Dio(
  BaseOptions(
    connectTimeout: connectTimeout,
    receiveTimeout: receiveTimeout,
    headers: const {'Accept': 'application/json'},
  ),
);
