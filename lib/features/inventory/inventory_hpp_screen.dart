import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../../core/config.dart';
import '../../core/skeleton.dart';

class InventoryHppScreen extends StatefulWidget {
  const InventoryHppScreen({super.key});

  @override
  State<InventoryHppScreen> createState() => _InventoryHppScreenState();
}

class _InventoryHppScreenState extends State<InventoryHppScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _stocks = [];
  List<Map<String, dynamic>> _hppItems = [];
  double _totalAsset = 0;
  int? _loadedOutletId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final outletId = context.watch<AuthProvider>().activeOutletId;
    if (outletId != null && outletId != _loadedOutletId) {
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
      final auth = context.read<AuthProvider>();
      final canStock = auth.hasPermission('stock.view');
      final canHpp = auth.hasPermission('hpp.view');

      if (canStock) {
        final sRes = await auth.api.dio.get('/inventory/stocks');
        _stocks = List<Map<String, dynamic>>.from(
          (sRes.data['data'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
        );
      }
      if (canHpp) {
        final hRes = await auth.api.dio.get('/hpp/valuation');
        final hData = hRes.data['data'] as Map<String, dynamic>;
        _totalAsset = double.tryParse(hData['total_asset_value'].toString()) ?? 0;
        _hppItems = List<Map<String, dynamic>>.from(
          (hData['items'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
        );
      }
    } catch (e) {
      _error = ApiClient.extractError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openOpnameDialog(Map<String, dynamic> item) async {
    final ctrl = TextEditingController(text: (double.tryParse(item['qty'].toString()) ?? 0).toString());
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Opname: ${item['name']}'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Stok Fisik Aktual', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              final qty = double.tryParse(ctrl.text);
              if (qty == null || qty < 0) return;
              await context.read<AuthProvider>().api.dio.post('/inventory/opname', data: {
                'product_id': item['product_id'],
                'physical_qty': qty,
              });
              if (mounted) Navigator.pop(context, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canHpp = auth.hasPermission('hpp.view');
    final canOpname = auth.hasPermission('stock.opname');

    return DefaultTabController(
      length: canHpp ? 2 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Stok & Valuasi HPP'),
          actions: [IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load)],
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Stok Cabang'),
              if (canHpp) const Tab(text: 'Valuasi HPP'),
            ],
          ),
        ),
        body: _loading
            ? const ListSkeleton(count: 6)
            : _error != null
                ? Center(child: Text(_error!))
                : TabBarView(
                    children: [
                      RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(12),
                        itemCount: _stocks.length,
                        itemBuilder: (_, i) {
                          final s = _stocks[i];
                          final qty = double.tryParse(s['qty'].toString()) ?? 0;
                          final minStock = double.tryParse(s['min_stock'].toString()) ?? 0;
                          final low = qty <= minStock;
                          return Card(
                            child: ListTile(
                              title: Text(s['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text('${s['sku']} • Min ${minStock.toInt()} ${s['unit_symbol']}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Chip(
                                    label: Text('${qty.toInt()} ${s['unit_symbol']}'),
                                    backgroundColor: low ? Colors.red.shade50 : null,
                                  ),
                                  if (canOpname)
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined),
                                      tooltip: 'Stok Opname',
                                      onPressed: () => _openOpnameDialog(s),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      ),
                      if (canHpp)
                        RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(12),
                          itemCount: _hppItems.length + 1,
                          itemBuilder: (_, idx) {
                            if (idx == 0) {
                              return Card(
                                color: Theme.of(context).colorScheme.secondaryContainer,
                                child: ListTile(
                                  title: const Text('Total Nilai Aset Stok Cabang'),
                                  trailing: Text(
                                    AppConfig.formatRp(_totalAsset),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                ),
                              );
                            }
                            final item = _hppItems[idx - 1];
                            return Card(
                              child: ListTile(
                                title: Text(item['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text(
                                  'Jual: ${AppConfig.formatRp(item['sell_price'] as num)} • HPP: ${AppConfig.formatRp(item['cost_price'] as num)}',
                                ),
                                trailing: Text(
                                  '${item['margin_pct']}%',
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                                ),
                              ),
                            );
                          },
                        ),
                        ),
                    ],
                  ),
      ),
    );
  }
}

