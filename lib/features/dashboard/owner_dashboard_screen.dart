import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../../core/config.dart';
import '../../core/responsive.dart';
import '../../core/skeleton.dart';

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
    final auth = context.watch<AuthProvider>();
    final primary = Theme.of(context).colorScheme.primary;
    final comparisons = List<Map<String, dynamic>>.from(
      (_data?['outlet_comparison'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
    );
    final openShifts = List<Map<String, dynamic>>.from(
      (_data?['open_shifts'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
    );
    final todaySales = double.tryParse((_data?['today_sales'] ?? 0).toString()) ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Dashboard Owner', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(
              auth.tenant?['name']?.toString() ?? 'Ringkasan Usaha',
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadDashboard),
        ],
      ),
      body: _loading
          ? const ListSkeleton(count: 5)
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _loadDashboard,
                  child: CenteredMaxWidth(
                    maxWidth: 960,
                    child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [const Color(0xFF1E3A8A), primary, const Color(0xFF3B82F6)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: primary.withValues(alpha: 0.25),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Omzet Hari Ini',
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 13.5),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '${_data?['today_transactions'] ?? 0} Transaksi',
                                    style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              AppConfig.formatRp(todaySales),
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.5,
                              ),
                            ),
                            if (_data?['today_gross_profit'] != null) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Modal (HPP)', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11.5)),
                                          const SizedBox(height: 2),
                                          Text(
                                            AppConfig.formatRp(_data!['today_hpp']),
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(width: 1, height: 28, color: Colors.white.withValues(alpha: 0.25)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Laba Kotor', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11.5)),
                                          const SizedBox(height: 2),
                                          Text(
                                            AppConfig.formatRp(_data!['today_gross_profit']),
                                            style: const TextStyle(color: Color(0xFFBBF7D0), fontWeight: FontWeight.w800, fontSize: 14),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: Colors.amber.shade50,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(Icons.warning_amber_rounded, color: Colors.amber.shade700),
                                    ),
                                    const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${_data?['low_stock_count'] ?? 0}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                        const Text('Stok Menipis', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: Colors.green.shade50,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(Icons.point_of_sale_rounded, color: Colors.green.shade700),
                                    ),
                                    const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${openShifts.length}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                        const Text('Shift Aktif', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text('Perbandingan Cabang Hari Ini', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 8),
                      if (comparisons.isEmpty)
                        const Card(child: ListTile(title: Text('Belum ada data cabang.')))
                      else
                        ...comparisons.map((o) {
                          final oSales = double.tryParse(o['today_sales'].toString()) ?? 0;
                          final ratio = todaySales > 0 ? (oSales / todaySales).clamp(0.0, 1.0) : 0.0;
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(o['outlet_name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                                      Text(
                                        AppConfig.formatRp(oSales),
                                        style: TextStyle(fontWeight: FontWeight.bold, color: primary),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text('${o['tx_count']} transaksi', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                                  const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: LinearProgressIndicator(
                                      value: ratio,
                                      minHeight: 6,
                                      backgroundColor: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 18),
                      Text('Shift Kasir Aktif (${openShifts.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 8),
                      if (openShifts.isEmpty)
                        const Card(child: ListTile(title: Text('Tidak ada shift yang sedang terbuka.')))
                      else
                        ...openShifts.map(
                          (s) => Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.green.shade50,
                                child: Icon(Icons.storefront_rounded, color: Colors.green.shade700, size: 20),
                              ),
                              title: Text('${s['cashier_name']} • ${s['outlet_name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text('Modal awal: ${AppConfig.formatRp(s['opening_cash'])}'),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(12)),
                                child: Text('Buka', style: TextStyle(fontSize: 11, color: Colors.green.shade700, fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  ),
                ),
    );
  }
}
