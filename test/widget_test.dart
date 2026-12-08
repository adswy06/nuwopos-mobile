import 'package:flutter_test/flutter_test.dart';
import 'package:nuwopos_mobile/core/config.dart';

void main() {
  test('formatRp formats IDR currency cleanly', () {
    expect(AppConfig.formatRp(25000), contains('25.000'));
  });
}

