import 'package:dio/dio.dart';
import 'config.dart';

class ApiClient {
  final Dio dio;
  String? _token;
  int? _outletId;

  ApiClient()
      : dio = Dio(
          BaseOptions(
            baseUrl: AppConfig.baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 20),
            headers: {'Accept': 'application/json'},
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (_token != null && _token!.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $_token';
          }
          if (_outletId != null && _outletId! > 0) {
            options.headers['X-Outlet-Id'] = _outletId.toString();
          }
          handler.next(options);
        },
      ),
    );
  }

  void setSession({String? token, int? outletId}) {
    _token = token;
    _outletId = outletId;
  }

  static String extractError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null) {
        return data['message'].toString();
      }
      return error.message ?? 'Gagal terhubung ke server.';
    }
    return error.toString();
  }
}

