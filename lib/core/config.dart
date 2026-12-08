import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:intl/intl.dart';

class AppConfig {
  static String flavor = 'stg';

  static Future<void> load(String envFlavor) async {
    flavor = envFlavor;
    await dotenv.load(fileName: '.env.$envFlavor');
  }

  static String get appName => dotenv.env['APP_NAME'] ?? 'NuwoPos';

  static String get baseUrl =>
      dotenv.env['MOBILE_API_URL'] ?? 'https://nuwopos-stg.217.217.46.219.sslip.io/api/mobile/v1';

  static String get originUrl =>
      dotenv.env['API_ORIGIN'] ?? 'https://nuwopos-stg.217.217.46.219.sslip.io';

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
    if (value is num) return vToInt(value);
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static int vToInt(num value) => value.toInt();

  static int? tryInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}
