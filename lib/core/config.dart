import 'package:intl/intl.dart';

class AppConfig {
  static const String baseUrl = String.fromEnvironment(
    'MOBILE_API_URL',
    defaultValue: 'https://nuwopos-stg.217.217.46.219.sslip.io/api/mobile/v1',
  );

  static const String originUrl = 'https://nuwopos-stg.217.217.46.219.sslip.io';

  static String? resolveImageUrl(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return '$originUrl${path.startsWith('/') ? '' : '/'}$path';
  }

  static final NumberFormat _idrFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static String formatRp(dynamic value) {
    final parsed = value is num ? value : (double.tryParse(value?.toString() ?? '') ?? 0);
    return _idrFormat.format(parsed);
  }

  static int asInt(dynamic value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static int? tryInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}

