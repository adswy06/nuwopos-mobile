import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/app_toast.dart';
import '../../core/auth_provider.dart';
import '../../core/responsive.dart';
import '../../core/config.dart';
import '../../core/printer_service.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  Future<void> _openPrinterPicker(BuildContext context) async {
    final printer = context.read<PrinterService>();
    await printer.loadPairedDevices();
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (_) => Consumer<PrinterService>(
        builder: (ctx, p, __) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Pilih Printer Bluetooth', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: p.busy ? null : p.loadPairedDevices),
                ],
              ),
              if (p.lastError != null) ...[
                Text(p.lastError!, style: TextStyle(color: Theme.of(ctx).colorScheme.error, fontSize: 13)),
                const SizedBox(height: 8),
              ],
              if (p.busy)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (p.pairedDevices.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Belum ada printer yang ter-pairing.\nSilakan pasangkan (pair) printer di pengaturan Bluetooth HP terlebih dahulu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: p.pairedDevices.length,
                    itemBuilder: (_, i) {
                      final dev = p.pairedDevices[i];
                      final isSelected = p.savedMac == dev.macAdress && p.connected;
                      return ListTile(
                        leading: Icon(Icons.print_rounded, color: isSelected ? Colors.green : null),
                        title: Text(dev.name),
                        subtitle: Text(dev.macAdress),
                        trailing: isSelected
                            ? const Chip(label: Text('Terhubung'))
                            : const Text('Hubungkan', style: TextStyle(fontWeight: FontWeight.w600)),
                        onTap: () async {
                          final ok = await p.connectDevice(dev);
                          if (ok && ctx.mounted) Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final printer = context.watch<PrinterService>();
    final outlets = auth.outlets;
    final primary = Theme.of(context).colorScheme.primary;
    final name = (auth.user?['name'] ?? 'U').toString();

    return Scaffold(
      appBar: AppBar(title: const Text('Akun & Perangkat', style: TextStyle(fontWeight: FontWeight.bold))),
      body: CenteredMaxWidth(
        maxWidth: 760,
        child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [const Color(0xFF1E3A8A), primary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  child: Text(
                    name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'U',
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text(auth.user?['email']?.toString() ?? '-', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${auth.roleName} • ${auth.tenant?['name'] ?? 'NuwoPos'}',
                          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text('Printer Struk (Bluetooth)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: printer.connected ? Colors.green.shade50 : Colors.grey.shade100,
                        child: Icon(Icons.print_rounded, color: printer.connected ? Colors.green.shade700 : Colors.grey.shade600),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              printer.savedName ?? 'Belum ada printer dipilih',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              printer.connected
                                  ? 'Terhubung (${printer.paperSize})'
                                  : (printer.savedMac ?? 'Tekan tombol di bawah untuk memilih printer'),
                              style: TextStyle(
                                fontSize: 12,
                                color: printer.connected ? Colors.green.shade700 : const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: '58mm', label: Text('Struk EDC (58mm)')),
                      ButtonSegment(value: '80mm', label: Text('Thermal (80mm)')),
                    ],
                    selected: {printer.paperSize},
                    onSelectionChanged: (v) => printer.setPaperSize(v.first),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: FilledButton.tonalIcon(
                            onPressed: () => _openPrinterPicker(context),
                            icon: const Icon(Icons.bluetooth_searching_rounded, size: 18),
                            label: const Text('Pilih Printer'),
                          ),
                        ),
                      ),
                      if (printer.savedMac != null) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final ok = await printer.printTest(
                                  tenantName: auth.tenant?['name']?.toString() ?? 'NuwoPos',
                                  outletName: auth.activeOutlet?['name']?.toString() ?? 'Cabang',
                                );
                                if (context.mounted) {
                                  if (ok) {
                                    AppToast.success(context, 'Tes struk berhasil dicetak!');
                                  } else {
                                    AppToast.error(context, printer.lastError ?? 'Gagal mencetak.');
                                  }
                                }
                              },
                              icon: const Icon(Icons.receipt_long_rounded, size: 18),
                              label: const Text('Tes Cetak'),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Push Notifikasi', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Uji pengiriman notifikasi realtime ke HP ini (FCM) dan ke aplikasi Web (SSE).',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: FilledButton.tonalIcon(
                      onPressed: () async {
                        try {
                          final res = await auth.api.dio.post('/notifications/test', data: {
                            'source': 'mobile',
                            'target': 'self',
                          });
                          final msg = res.data?['message']?.toString() ?? 'Tes notifikasi berhasil dikirim.';
                          if (context.mounted) {
                            AppToast.success(context, msg, title: 'Tes Notifikasi');
                          }
                        } catch (e) {
                          if (context.mounted) {
                            AppToast.error(context, ApiClient.extractError(e));
                          }
                        }
                      },
                      icon: const Icon(Icons.notifications_active_rounded, size: 18),
                      label: const Text('Kirim Tes Notif (HP Ini & Web)'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Cabang Aktif', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: outlets.map((outlet) {
                final id = AppConfig.asInt(outlet['id']);
                final selected = id == auth.activeOutletId;
                return RadioListTile<int>(
                  value: id,
                  groupValue: auth.activeOutletId,
                  title: Text(outlet['name']?.toString() ?? '-', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${outlet['code'] ?? ''} • ${outlet['address'] ?? 'Tanpa alamat'}'),
                  selected: selected,
                  onChanged: (val) {
                    if (val != null) auth.setActiveOutlet(val);
                  },
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
                backgroundColor: Colors.red.shade50,
                side: BorderSide(color: Colors.red.shade200),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => auth.logout(),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Keluar dari Akun', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
