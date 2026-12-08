import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../../core/config.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;
  int? _loadedOutletId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final outletId = context.watch<AuthProvider>().activeOutletId;
    if (outletId != null && outletId != _loadedOutletId) {
      _loadedOutletId = outletId;
      _loadDashboard();
    }
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.dio.get('/dashboard');
      if (mounted) {
        setState(() => _data = Map<String, dynamic>.from(res.data['data'] as Map));
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.extractError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final comparisons = List<Map<String, dynamic>>.from(
      (_data?['outlet_comparison'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
    );
    final openShifts = List<Map<String, dynamic>>.from(
      (_data?['open_shifts'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Owner'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadDashboard),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _loadDashboard,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        color: color.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Omzet Hari Ini', style: TextStyle(color: color.onPrimaryContainer)),
                              const SizedBox(height: 6),
                              Text(
                                AppConfig.formatRp((_data?['today_sales'] ?? 0) as num),
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: color.onPrimaryContainer,
                                    ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${_data?['today_transactions'] ?? 0} transaksi • ${_data?['low_stock_count'] ?? 0} stok menipis',
                                style: TextStyle(fontSize: 13, color: color.onPrimaryContainer),
                              ),
                              if (_data?['today_gross_profit'] != null) ...[
                                const Divider(height: 20),
                                Text(
                                  'Modal (HPP): ${AppConfig.formatRp(_data!['today_hpp'] as num)}',
                                  style: TextStyle(fontSize: 13, color: color.onPrimaryContainer),
                                ),
                                Text(
                                  'Laba Kotor: ${AppConfig.formatRp(_data!['today_gross_profit'] as num)}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: color.onPrimaryContainer,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text('Perbandingan Cabang Hari Ini', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      if (comparisons.isEmpty)
                        const Card(child: ListTile(title: Text('Belum ada data cabang.')))
                      else
                        ...comparisons.map(
                          (o) => Card(
                            child: ListTile(
                              title: Text(o['outlet_name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text('${o['tx_count']} transaksi'),
                              trailing: Text(
                                AppConfig.formatRp(o['today_sales'] as num),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      Text('Shift Kasir Aktif (${openShifts.length})', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      if (openShifts.isEmpty)
                        const Card(child: ListTile(title: Text('Tidak ada shift yang sedang terbuka.')))
                      else
                        ...openShifts.map(
                          (s) => Card(
                            child: ListTile(
                              leading: const Icon(Icons.person_pin_circle_outlined),
                              title: Text('${s['cashier_name']} • ${s['outlet_name']}'),
                              subtitle: Text('Modal awal: ${AppConfig.formatRp(double.tryParse(s['opening_cash'].toString()) ?? 0)}'),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}

