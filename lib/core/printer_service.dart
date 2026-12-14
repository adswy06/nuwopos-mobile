import 'package:dio/dio.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image/image.dart' as img;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'config.dart';

class PrinterService extends ChangeNotifier {
  static const _macKey = 'nuwopos_printer_mac';
  static const _nameKey = 'nuwopos_printer_name';
  static const _paperKey = 'nuwopos_printer_paper';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  String? savedMac;
  String? savedName;
  String paperSize = '58mm'; // '58mm' | '80mm'
  bool connected = false;
  bool busy = false;
  String? lastError;
  List<BluetoothInfo> pairedDevices = [];

  PrinterService() {
    _restore();
  }

  Future<void> _restore() async {
    savedMac = await _storage.read(key: _macKey);
    savedName = await _storage.read(key: _nameKey);
    paperSize = (await _storage.read(key: _paperKey)) ?? '58mm';
    connected = await PrintBluetoothThermal.connectionStatus;
    notifyListeners();
  }

  Future<void> setPaperSize(String size) async {
    paperSize = size;
    await _storage.write(key: _paperKey, value: size);
    notifyListeners();
  }

  Future<void> loadPairedDevices() async {
    busy = true;
    lastError = null;
    notifyListeners();
    try {
      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) {
        lastError = 'Bluetooth HP belum aktif. Nyalakan Bluetooth terlebih dahulu.';
        pairedDevices = [];
      } else {
        pairedDevices = await PrintBluetoothThermal.pairedBluetooths;
      }
    } catch (e) {
      lastError = 'Gagal membaca perangkat Bluetooth: $e';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> connectDevice(BluetoothInfo device) async {
    busy = true;
    lastError = null;
    notifyListeners();
    try {
      final ok = await PrintBluetoothThermal.connect(macPrinterAddress: device.macAdress);
      connected = ok;
      if (ok) {
        savedMac = device.macAdress;
        savedName = device.name;
        await _storage.write(key: _macKey, value: device.macAdress);
        await _storage.write(key: _nameKey, value: device.name);
      } else {
        lastError = 'Gagal terhubung ke ${device.name}. Pastikan printer menyala.';
      }
      return ok;
    } catch (e) {
      lastError = 'Error koneksi printer: $e';
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    await PrintBluetoothThermal.disconnect;
    connected = false;
    notifyListeners();
  }

  Future<bool> _ensureConnected() async {
    if (await PrintBluetoothThermal.connectionStatus) {
      connected = true;
      return true;
    }
    if (savedMac != null && savedMac!.isNotEmpty) {
      final ok = await PrintBluetoothThermal.connect(macPrinterAddress: savedMac!);
      connected = ok;
      notifyListeners();
      return ok;
    }
    return false;
  }

  Future<bool> printTest({required String tenantName, required String outletName}) async {
    final ready = await _ensureConnected();
    if (!ready) {
      lastError = 'Printer belum terhubung.';
      notifyListeners();
      return false;
    }
    final profile = await CapabilityProfile.load();
    final gen = Generator(paperSize == '80mm' ? PaperSize.mm80 : PaperSize.mm58, profile);
    final bytes = <int>[];
    bytes.addAll(gen.text(tenantName, styles: const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2)));
    bytes.addAll(gen.text(outletName, styles: const PosStyles(align: PosAlign.center)));
    bytes.addAll(gen.hr());
    bytes.addAll(gen.text('Tes Cetak Struk ($paperSize)', styles: const PosStyles(align: PosAlign.center, bold: true)));
    bytes.addAll(gen.text('Printer Bluetooth terhubung dengan baik.', styles: const PosStyles(align: PosAlign.center)));
    bytes.addAll(gen.hr());
    bytes.addAll(gen.feed(2));
    bytes.addAll(gen.cut());
    return PrintBluetoothThermal.writeBytes(bytes);
  }

  Future<img.Image?> _fetchMonochromeLogo(String? logoUrl, {required int maxWidth}) async {
    try {
      Uint8List? rawBytes;
      if (logoUrl != null && logoUrl.trim().isNotEmpty) {
        var resolved = logoUrl.trim();
        if (resolved.startsWith('/')) {
          final origin = AppConfig.baseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
          resolved = '$origin$resolved';
        }
        try {
          final resp = await Dio().get<List<int>>(
            resolved,
            options: Options(
              responseType: ResponseType.bytes,
              receiveTimeout: const Duration(seconds: 4),
              sendTimeout: const Duration(seconds: 4),
            ),
          );
          if (resp.data != null && resp.data!.isNotEmpty) {
            rawBytes = Uint8List.fromList(resp.data!);
          }
        } catch (_) {}
      }

      if (rawBytes == null) {
        final assetData = await rootBundle.load('assets/brand-logo.png');
        rawBytes = assetData.buffer.asUint8List();
      }

      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) return null;

      final resized = decoded.width > maxWidth ? img.copyResize(decoded, width: maxWidth) : decoded;
      // Composite di atas putih agar area transparan menjadi putih pada kertas thermal
      final canvas = img.Image(width: resized.width, height: resized.height);
      img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
      img.compositeImage(canvas, resized);

      // Konversi otomatis ke hitam-putih kontras tinggi untuk printer thermal
      final gray = img.grayscale(canvas);
      return img.luminanceThreshold(gray, threshold: 0.55);
    } catch (_) {
      return null;
    }
  }

  Future<bool> printReceipt({
    required String tenantName,
    required String outletName,
    required String invoiceNumber,
    required String cashierName,
    required String paymentMethod,
    required double total,
    required List<({String name, int qty, double price})> items,
    String? logoUrl,
    String? customerName,
    String? footer,
  }) async {
    final ready = await _ensureConnected();
    if (!ready) {
      lastError = 'Printer belum terhubung. Atur di menu Akun > Printer.';
      notifyListeners();
      return false;
    }
    final profile = await CapabilityProfile.load();
    final gen = Generator(paperSize == '80mm' ? PaperSize.mm80 : PaperSize.mm58, profile);
    final bytes = <int>[];
    final bwLogo = await _fetchMonochromeLogo(logoUrl, maxWidth: paperSize == '80mm' ? 260 : 180);
    if (bwLogo != null) {
      bytes.addAll(gen.imageRaster(bwLogo, align: PosAlign.center));
    }
    bytes.addAll(gen.text(tenantName, styles: const PosStyles(align: PosAlign.center, bold: true)));
    bytes.addAll(gen.text(outletName, styles: const PosStyles(align: PosAlign.center)));
    bytes.addAll(gen.hr());
    bytes.addAll(gen.text('Nota   : $invoiceNumber'));
    bytes.addAll(gen.text('Kasir  : $cashierName'));
    if (customerName != null && customerName.isNotEmpty) {
      bytes.addAll(gen.text('Pelang.: $customerName'));
    }
    bytes.addAll(gen.hr());
    for (final item in items) {
      bytes.addAll(gen.text(item.name, styles: const PosStyles(bold: true)));
      bytes.addAll(gen.row([
        PosColumn(text: '${item.qty} x ${AppConfig.formatRp(item.price)}', width: 7),
        PosColumn(
          text: AppConfig.formatRp(item.qty * item.price),
          width: 5,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]));
    }
    bytes.addAll(gen.hr());
    bytes.addAll(gen.row([
      PosColumn(text: 'TOTAL', width: 5, styles: const PosStyles(bold: true)),
      PosColumn(
        text: AppConfig.formatRp(total),
        width: 7,
        styles: const PosStyles(align: PosAlign.right, bold: true),
      ),
    ]));
    bytes.addAll(gen.text('Bayar  : ${paymentMethod.toUpperCase()}'));
    bytes.addAll(gen.hr());
    bytes.addAll(gen.text(
      footer?.isNotEmpty == true ? footer! : 'Terima kasih telah berbelanja!',
      styles: const PosStyles(align: PosAlign.center),
    ));
    bytes.addAll(gen.text('Powered by NuwoPos', styles: const PosStyles(align: PosAlign.center)));
    bytes.addAll(gen.feed(2));
    bytes.addAll(gen.cut());
    return PrintBluetoothThermal.writeBytes(bytes);
  }
}

