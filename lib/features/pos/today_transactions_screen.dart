import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../../core/config.dart';
import '../../core/skeleton.dart';

class TodayTransactionsScreen extends StatefulWidget {
  const TodayTransactionsScreen({super.key});

  @override
  State<TodayTransactionsScreen> createState() => _TodayTransactionsScreenState();
}

class _TodayTransactionsScreenState extends State<TodayTransactionsScreen> {
  bool _loading = true;
  String? _error;
  String _filter = 'all';
  List<Map<String, dynamic>> _rows = [];
  int? _loadedOutletId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final outletId = context.watch<AuthProvider>().activeOutletId;
    if (_loadedOutletId != outletId) {
      _loadedOutletId = outletId;
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.dio.get('/pos/transactions', queryParameters: {'today': '1'});
      if (mounted) {
        setState(() {
          _rows = List<Map<String, dynamic>>.from(
            (res.data['data'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.extractError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showDetail(Map<String, dynamic> tx) {
    final items = List<Map<String, dynamic>>.from(
      (tx['items'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tx['invoice_number']?.toString() ?? '-',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Pelanggan: ${tx['customer_name'] ?? 'Umum'} • Status: ${tx['status'].toString().toUpperCase()}',
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const Divider(height: 20),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Tidak ada rincian item.', textAlign: TextAlign.center),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final it = items[i];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(it['product_name']?.toString() ?? '-'),
                      subtitle: Text('Qty: ${it['qty']}'),
                      trailing: Text(
                        AppConfig.formatRp(it['subtotal'] ?? 0),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    );
                  },
                ),
              ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Grand Total', style: TextStyle(fontWeight: FontWeight.bold)),
                Text(
                  AppConfig.formatRp(tx['grand_total'] ?? 0),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _rows.where((r) {
      if (_filter == 'all') return true;
      return r['status'] == _filter;
    }).toList();

    final totalPaid = _rows
        .where((r) => r['status'] == 'paid')
        .fold<double>(0, (sum, r) => sum + (double.tryParse(r['grand_total'].toString()) ?? 0));
    final openCount = _rows.where((r) => r['status'] == 'open').length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Transaksi Hari Ini'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? ListView(
                padding: const EdgeInsets.all(16),
                children: const [
                  SkeletonBox(height: 72),
                  SizedBox(height: 10),
                  SkeletonBox(height: 72),
                  SizedBox(height: 10),
                  SkeletonBox(height: 72),
                  SizedBox(height: 10),
                  SkeletonBox(height: 72),
                ],
              )
            : _error != null
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [Text(_error!, style: const TextStyle(color: Colors.red))],
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Omzet Lunas Hari Ini', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                  const SizedBox(height: 4),
                                  Text(
                                    AppConfig.formatRp(totalPaid),
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('${_rows.length} transaksi', style: const TextStyle(fontWeight: FontWeight.w600)),
                                  if (openCount > 0)
                                    Text('$openCount Open Bill', style: const TextStyle(fontSize: 12, color: Colors.orange)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('Semua'),
                            selected: _filter == 'all',
                            onSelected: (_) => setState(() => _filter = 'all'),
                          ),
                          ChoiceChip(
                            label: const Text('Lunas'),
                            selected: _filter == 'paid',
                            onSelected: (_) => setState(() => _filter = 'paid'),
                          ),
                          ChoiceChip(
                            label: const Text('Open Bill'),
                            selected: _filter == 'open',
                            onSelected: (_) => setState(() => _filter = 'open'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (filtered.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 32),
                          child: Center(child: Text('Belum ada transaksi hari ini.', style: TextStyle(color: Colors.grey))),
                        )
                      else
                        ...filtered.map((tx) {
                          final isOpen = tx['status'] == 'open';
                          return Card(
                            child: ListTile(
                              onTap: () => _showDetail(tx),
                              leading: CircleAvatar(
                                backgroundColor: (isOpen ? Colors.orange : Colors.green).withValues(alpha: 0.15),
                                child: Icon(
                                  isOpen ? Icons.pause_circle_outline : Icons.receipt_long_rounded,
                                  color: isOpen ? Colors.orange : Colors.green,
                                ),
                              ),
                              title: Text(
                                tx['invoice_number']?.toString() ?? '-',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              subtitle: Text(
                                '${tx['customer_name'] ?? 'Umum'} • ${isOpen ? 'OPEN BILL' : 'LUNAS'}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Text(
                                AppConfig.formatRp(tx['grand_total'] ?? 0),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
      ),
    );
  }
}
