import 'package:intl/intl.dart';

class AppConfig {
  static const String baseUrl = String.fromEnvironment(
    'MOBILE_API_URL',
    defaultValue: 'https://nuwopos-stg.217.217.46.219.sslip.io/api/mobile/v1',
  );

  static final NumberFormat _idrFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static String formatRp(num value) => _idrFormat.format(value);
}

