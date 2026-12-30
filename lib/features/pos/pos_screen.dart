import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/app_toast.dart';
import '../../core/auth_provider.dart';
import '../../core/config.dart';
import '../../core/responsive.dart';
import '../../core/printer_service.dart';
import '../../core/skeleton.dart';

class _CartLine {
  final int productId;
  final String name;
  final double price;
  int qty = 1;

  _CartLine({required this.productId, required this.name, required this.price});
}

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _openBills = [];
  Map<String, dynamic>? _activeOpenBill;
  Map<String, dynamic>? _activeShift;
  int? _selectedCategoryId;
  String _search = '';
  final Map<int, _CartLine> _cart = {};
  int? _loadedOutletId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final outletId = context.watch<AuthProvider>().activeOutletId;
    if (outletId != null && outletId != _loadedOutletId) {
      _loadedOutletId = outletId;
      _cart.clear();
      _selectedCategoryId = null;
      _activeOpenBill = null;
      _fetchCatalog();
    }
  }

  Future<void> _fetchCatalog() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<AuthProvider>().api;
      final [catRes, billsRes] = await Future.wait([
        api.dio.get('/pos/catalog'),
        api.dio.get('/pos/transactions', queryParameters: {'status': 'open'}),
      ]);
      Map<String, dynamic>? shiftData;
      try {
        final shiftRes = await api.dio.get('/pos/shifts/active');
        if (shiftRes.data is Map && shiftRes.data['data'] is Map) {
          shiftData = Map<String, dynamic>.from(shiftRes.data['data'] as Map);
        }
      } catch (_) {}
      final data = catRes.data['data'] as Map<String, dynamic>;
      final billsList = billsRes.data['data'] as List? ?? [];
      if (mounted) {
        setState(() {
          _categories = List<Map<String, dynamic>>.from(
            (data['categories'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _products = List<Map<String, dynamic>>.from(
            (data['products'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _openBills = List<Map<String, dynamic>>.from(
            billsList.map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _activeShift = shiftData;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.extractError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _addProduct(Map<String, dynamic> p) {
    final id = AppConfig.asInt(p['id']);
    final price = double.tryParse(p['sell_price'].toString()) ?? 0;
    setState(() {
      if (_cart.containsKey(id)) {
        _cart[id]!.qty += 1;
      } else {
        _cart[id] = _CartLine(productId: id, name: p['name'].toString(), price: price);
      }
    });
  }

  int get _totalItems => _cart.values.fold(0, (sum, l) => sum + l.qty);
  double get _cartSubtotal => _cart.values.fold(0.0, (sum, l) => sum + (l.price * l.qty));

  List<Map<String, dynamic>> get _filteredProducts {
    return _products.where((p) {
      final matchCat = _selectedCategoryId == null || AppConfig.tryInt(p['category_id']) == _selectedCategoryId;
      final q = _search.trim().toLowerCase();
      final matchSearch = q.isEmpty ||
          p['name'].toString().toLowerCase().contains(q) ||
          p['sku'].toString().toLowerCase().contains(q);
      return matchCat && matchSearch;
    }).toList();
  }

  Future<void> _openCheckoutSheet() async {
    if (_cart.isEmpty) return;
    final idempotencyKey = 'mob-${DateTime.now().millisecondsSinceEpoch}';
    final completed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CheckoutSheet(
        cart: _cart,
        idempotencyKey: idempotencyKey,
        activeOpenBill: _activeOpenBill,
        onCartChanged: () => setState(() {}),
      ),
    );
    if (completed == true && mounted) {
      setState(() {
        _cart.clear();
        _activeOpenBill = null;
      });
      _fetchCatalog();
    }
  }

  Future<void> _openBillsSheet() async {
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.dio.get('/pos/transactions', queryParameters: {'status': 'open'});
      if (mounted) {
        setState(() {
          _openBills = List<Map<String, dynamic>>.from(
            (res.data['data'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
        });
      }
    } catch (_) {}
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _OpenBillsSheet(
        openBills: _openBills,
        onAddOrder: (bill) {
          Navigator.pop(context);
          setState(() => _activeOpenBill = bill);
        },
        onPaid: () {
          _fetchCatalog();
        },
      ),
    );
  }

  Future<void> _openShiftDialog() async {
    final cashCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Buka Shift Kasir'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: cashCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Modal Awal Kas (Rp)',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final amount = double.tryParse(cashCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? -1;
                      if (amount < 0) {
                        AppToast.error(context, 'Modal awal kas tidak valid.');
                        return;
                      }
                      setModalState(() => saving = true);
                      try {
                        final api = context.read<AuthProvider>().api;
                        final res = await api.dio.post('/pos/shifts/open', data: {
                          'opening_cash': amount,
                          if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
                        });
                        if (mounted) {
                          setState(() => _activeShift = res.data['data'] as Map<String, dynamic>?);
                        }
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          AppToast.success(ctx, 'Shift kasir berhasil dibuka.', title: 'Buka Kasir');
                        }
                      } catch (e) {
                        if (ctx.mounted) AppToast.error(ctx, ApiClient.extractError(e));
                      } finally {
                        if (ctx.mounted) setModalState(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Menyimpan...' : 'Buka Shift'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _closeShiftDialog() async {
    final shift = _activeShift;
    if (shift == null) return;
    final cashCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Tutup Shift Kasir'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Modal Awal: ${AppConfig.formatRp(shift['opening_cash'])}',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: cashCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Kas Aktual di Laci (Rp)',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan Tutup Shift (opsional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: saving
                  ? null
                  : () async {
                      final amount = double.tryParse(cashCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? -1;
                      if (amount < 0) {
                        AppToast.error(context, 'Nominal kas aktual tidak valid.');
                        return;
                      }
                      setModalState(() => saving = true);
                      try {
                        final api = context.read<AuthProvider>().api;
                        final res = await api.dio.post('/pos/shifts/close', data: {
                          'actual_cash': amount,
                          if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
                        });
                        final closed = res.data['data'] as Map<String, dynamic>?;
                        final variance = closed?['variance'];
                        if (mounted) {
                          setState(() => _activeShift = null);
                        }
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          AppToast.success(
                            ctx,
                            'Shift ditutup. Selisih kas: ${AppConfig.formatRp(variance ?? 0)}',
                            title: 'Tutup Kasir',
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) AppToast.error(ctx, ApiClient.extractError(e));
                      } finally {
                        if (ctx.mounted) setModalState(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Menyimpan...' : 'Tutup Shift'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final outletName = auth.activeOutlet?['name']?.toString() ?? 'Cabang';
    final color = Theme.of(context).colorScheme;

    final isSplitTablet = MediaQuery.sizeOf(context).width >= 720;
    final gridCols = Responsive.gridColumns(context, phone: 2, tablet: 3, wide: 4);

    final catalogColumn = Column(
        children: [
          if (!_loading && _error == null && _activeShift == null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.shade300),
              ),
              child: Row(
                children: [
                  Icon(Icons.lock_clock_rounded, size: 18, color: Colors.orange.shade900),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Shift kasir belum dibuka. Buka shift dulu sebelum transaksi.',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.orange.shade900),
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: Colors.orange.shade700,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: _openShiftDialog,
                    child: const Text('Buka Kasir', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          if (_activeOpenBill != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                children: [
                  Icon(Icons.add_shopping_cart_rounded, size: 18, color: Colors.amber.shade900),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tambah ke Open Bill: ${_activeOpenBill!['invoice_number']} (${AppConfig.formatRp(_activeOpenBill!['grand_total'])})',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.amber.shade900),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _activeOpenBill = null),
                    child: const Text('Batal'),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Cari menu atau kode SKU...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Semua'),
                    selected: _selectedCategoryId == null,
                    onSelected: (_) => setState(() => _selectedCategoryId = null),
                  ),
                ),
                ..._categories.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(c['name'].toString()),
                      selected: _selectedCategoryId == AppConfig.asInt(c['id']),
                      onSelected: (_) => setState(() => _selectedCategoryId = AppConfig.asInt(c['id'])),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const PosCatalogSkeleton()
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            OutlinedButton(onPressed: _fetchCatalog, child: const Text('Coba Lagi')),
                          ],
                        ),
                      )
                    : GridView.builder(
                        padding: EdgeInsets.fromLTRB(12, 8, 12, isSplitTablet ? 16 : 90),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: gridCols,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.80,
                        ),
                        itemCount: _filteredProducts.length,
                        itemBuilder: (_, idx) {
                          final p = _filteredProducts[idx];
                          final id = AppConfig.asInt(p['id']);
                          final qtyInCart = _cart[id]?.qty ?? 0;
                          final price = double.tryParse(p['sell_price'].toString()) ?? 0;
                          final stock = double.tryParse(p['stock_qty'].toString()) ?? 0;
                          final imgUrl = AppConfig.resolveImageUrl(p['image_url']?.toString());
                          final stockColor = stock <= 0
                              ? Colors.red
                              : stock <= 5
                                  ? Colors.orange
                                  : Colors.green;

                          return Card(
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: qtyInCart > 0 ? color.primary : const Color(0xFFE2E8F0),
                                width: qtyInCart > 0 ? 1.6 : 1,
                              ),
                            ),
                            child: InkWell(
                              onTap: () => _addProduct(p),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Stack(
                                    children: [
                                      SizedBox(
                                        height: 92,
                                        width: double.infinity,
                                        child: imgUrl != null
                                            ? Image.network(
                                                imgUrl,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) => _ProductFallbackThumb(color: color.primary),
                                              )
                                            : _ProductFallbackThumb(color: color.primary),
                                      ),
                                      if (qtyInCart > 0)
                                        Positioned(
                                          right: 8,
                                          top: 8,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: color.primary,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              '$qtyInCart',
                                              style: TextStyle(
                                                color: color.onPrimary,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            p['name'].toString(),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: Color(0xFF0F172A)),
                                          ),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                AppConfig.formatRp(price),
                                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: color.primary),
                                              ),
                                              Row(
                                                children: [
                                                  Container(
                                                    width: 6,
                                                    height: 6,
                                                    decoration: BoxDecoration(color: stockColor, shape: BoxShape.circle),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    '${stock.toInt()}',
                                                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      );

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Kasir (POS)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(outletName, style: TextStyle(fontSize: 12, color: color.onSurfaceVariant)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                backgroundColor: _activeShift == null ? Colors.orange.shade100 : Colors.green.shade100,
                foregroundColor: _activeShift == null ? Colors.orange.shade900 : Colors.green.shade900,
              ),
              onPressed: _activeShift == null ? _openShiftDialog : _closeShiftDialog,
              icon: Icon(_activeShift == null ? Icons.lock_open_rounded : Icons.point_of_sale_rounded, size: 16),
              label: Text(
                _activeShift == null ? 'Buka Kasir' : 'Tutup Kasir',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: _openBillsSheet,
              icon: const Icon(Icons.receipt_long_rounded, size: 17),
              label: Text('Open Bill (${_openBills.length})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _fetchCatalog, tooltip: 'Muat ulang'),
        ],
      ),
      body: isSplitTablet
          ? Row(
              children: [
                Expanded(child: catalogColumn),
                const VerticalDivider(width: 1, thickness: 1, color: Color(0xFFE2E8F0)),
                SizedBox(
                  width: 340,
                  child: Container(
                    color: Colors.white,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Keranjang', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              Text('$_totalItems item', style: TextStyle(fontSize: 12.5, color: color.onSurfaceVariant)),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: _cart.isEmpty
                              ? Center(
                                  child: Text(
                                    'Ketuk produk di kiri untuk menambahkan ke pesanan',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 13, color: color.onSurfaceVariant),
                                  ),
                                )
                              : ListView(
                                  padding: const EdgeInsets.all(12),
                                  children: _cart.values.map((line) {
                                    final pId = line.productId;
                                    return ListTile(
                                      dense: true,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                                      title: Text(line.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                                      subtitle: Text(AppConfig.formatRp(line.price)),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            icon: const Icon(Icons.remove_circle_outline, size: 20),
                                            onPressed: () => setState(() {
                                              if (line.qty <= 1) {
                                                _cart.remove(pId);
                                              } else {
                                                line.qty -= 1;
                                              }
                                            }),
                                          ),
                                          Text('${line.qty}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            icon: const Icon(Icons.add_circle_outline, size: 20),
                                            onPressed: () => setState(() => line.qty += 1),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                        ),
                        if (_cart.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: color.surface,
                              border: Border(top: BorderSide(color: color.outlineVariant)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Subtotal', style: TextStyle(fontWeight: FontWeight.w600)),
                                    Text(AppConfig.formatRp(_cartSubtotal), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 46,
                                  child: FilledButton.icon(
                                    onPressed: _openCheckoutSheet,
                                    icon: const Icon(Icons.arrow_forward_rounded),
                                    label: Text(_activeOpenBill != null ? 'Tambah ke Bill' : 'Lanjut Pesanan'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : catalogColumn,
      bottomSheet: isSplitTablet || _cart.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: color.surface,
                  border: Border(top: BorderSide(color: color.outlineVariant)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$_totalItems item dipilih', style: TextStyle(fontSize: 12, color: color.onSurfaceVariant)),
                          Text(
                            AppConfig.formatRp(_cartSubtotal),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _openCheckoutSheet,
                        icon: const Icon(Icons.arrow_forward_rounded),
                        label: Text(_activeOpenBill != null ? 'Tambah ke Bill' : 'Lanjut Pesanan'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _CheckoutSheet extends StatefulWidget {
  final Map<int, _CartLine> cart;
  final String idempotencyKey;
  final Map<String, dynamic>? activeOpenBill;
  final VoidCallback onCartChanged;

  const _CheckoutSheet({
    required this.cart,
    required this.idempotencyKey,
    this.activeOpenBill,
    required this.onCartChanged,
  });

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

Future<void> _showReceiptDialog({
  required BuildContext context,
  required AuthProvider auth,
  required PrinterService printer,
  required String title,
  required String invoiceNumber,
  required double total,
  required String paymentMethod,
  required List<({String name, int qty, double price})> items,
  String? customerName,
}) async {
  await showDialog<void>(
    context: context,
    builder: (dCtx) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('No. Nota: $invoiceNumber', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('Total: ${AppConfig.formatRp(total)}'),
          if (customerName != null && customerName.isNotEmpty) Text('Pelanggan: $customerName'),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Tutup')),
        FilledButton.icon(
          onPressed: () async {
            final ok = await printer.printReceipt(
              tenantName: auth.tenant?['name']?.toString() ?? 'NuwoPos',
              outletName: auth.activeOutlet?['name']?.toString() ?? 'Cabang',
              invoiceNumber: invoiceNumber,
              cashierName: auth.user?['name']?.toString() ?? 'Kasir',
              paymentMethod: paymentMethod,
              total: total,
              items: items,
              logoUrl: auth.tenant?['logo_url']?.toString(),
              customerName: customerName,
              footer: auth.activeOutlet?['receipt_footer']?.toString(),
            );
            if (dCtx.mounted) {
              if (ok) {
                AppToast.info(dCtx, 'Struk sedang dicetak...');
              } else {
                AppToast.error(dCtx, printer.lastError ?? 'Printer belum terhubung.');
              }
            }
          },
          icon: const Icon(Icons.print_rounded),
          label: const Text('Cetak Struk'),
        ),
      ],
    ),
  );
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  int _step = 1;
  String _orderType = 'dine_in';
  String _paymentMethod = 'cash';
  final _customerNameCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _customerNameCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double get _subtotal => widget.cart.values.fold(0.0, (sum, l) => sum + (l.price * l.qty));

  Future<void> _submitOrder({required bool payNow}) async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthProvider>();
      final printer = context.read<PrinterService>();
      final isAddingToOpenBill = widget.activeOpenBill != null;

      final res = isAddingToOpenBill
          ? await auth.api.dio.post(
              '/pos/transactions/${AppConfig.asInt(widget.activeOpenBill!['id'])}/items',
              data: {
                'items': widget.cart.values.map((l) => {'product_id': l.productId, 'qty': l.qty}).toList(),
              },
            )
          : await auth.api.dio.post('/pos/transactions', data: {
              'idempotency_key': widget.idempotencyKey,
              'order_type': _orderType,
              'customer_name': _customerNameCtrl.text.trim(),
              'notes': _notesCtrl.text.trim(),
              'pay_now': payNow,
              'payment_method': _paymentMethod,
              'tendered_amount': _subtotal,
              'items': widget.cart.values.map((l) => {'product_id': l.productId, 'qty': l.qty}).toList(),
            });

      final tx = Map<String, dynamic>.from(res.data['data'] as Map);
      final receiptItems = widget.cart.values
          .map((l) => (name: l.name, qty: l.qty, price: l.price))
          .toList();

      if (mounted) {
        Navigator.of(context).pop(true);
        if (isAddingToOpenBill) {
          AppToast.success(
            context,
            'Pesanan ditambahkan ke ${tx['invoice_number']} (Total: ${AppConfig.formatRp(tx['grand_total'])})',
            title: 'Open Bill Diperbarui',
          );
        } else {
          await _showReceiptDialog(
            context: context,
            auth: auth,
            printer: printer,
            title: payNow ? 'Transaksi Berhasil' : 'Open Bill Tersimpan',
            invoiceNumber: tx['invoice_number']?.toString() ?? '-',
            total: double.tryParse((tx['grand_total'] ?? _subtotal).toString()) ?? _subtotal,
            paymentMethod: payNow ? _paymentMethod : 'OPEN BILL',
            items: receiptItems,
            customerName: _customerNameCtrl.text.trim(),
          );
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.extractError(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.cart.values.toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Langkah $_step dari 3', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              IconButton(onPressed: () => Navigator.pop(context, false), icon: const Icon(Icons.close)),
            ],
          ),
          if (_error != null) ...[
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13)),
            const SizedBox(height: 8),
          ],
          if (_step == 1) ...[
            const Text('Daftar Menu Pesanan', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: lines.length,
                itemBuilder: (_, i) {
                  final line = lines[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(line.name),
                    subtitle: Text(AppConfig.formatRp(line.price)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () {
                            setState(() {
                              if (line.qty > 1) {
                                line.qty -= 1;
                              } else {
                                widget.cart.remove(line.productId);
                              }
                            });
                            widget.onCartChanged();
                            if (widget.cart.isEmpty) Navigator.pop(context, false);
                          },
                        ),
                        Text('${line.qty}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () {
                            setState(() => line.qty += 1);
                            widget.onCartChanged();
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: widget.activeOpenBill != null
                  ? FilledButton(
                      onPressed: _submitting ? null : () => _submitOrder(payNow: false),
                      child: _submitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text('Simpan ke ${widget.activeOpenBill!['invoice_number']}'),
                    )
                  : FilledButton(
                      onPressed: () => setState(() => _step = 2),
                      child: const Text('Lanjut: Data Pelanggan'),
                    ),
            ),
          ] else if (_step == 2) ...[
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'dine_in', label: Text('Dine In')),
                ButtonSegment(value: 'takeaway', label: Text('Take Away')),
                ButtonSegment(value: 'delivery', label: Text('Delivery')),
              ],
              selected: {_orderType},
              onSelectionChanged: (v) => setState(() => _orderType = v.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _customerNameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama Pelanggan (Opsional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Catatan Pesanan',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(onPressed: () => setState(() => _step = 1), child: const Text('Kembali')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(onPressed: () => setState(() => _step = 3), child: const Text('Lanjut: Bayar')),
                  ),
                ),
              ],
            ),
          ] else ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Total Tagihan'),
              trailing: Text(
                AppConfig.formatRp(_subtotal),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _paymentMethod,
              decoration: const InputDecoration(labelText: 'Metode Pembayaran', border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 'cash', child: Text('Tunai')),
                DropdownMenuItem(value: 'qris', child: Text('QRIS')),
                DropdownMenuItem(value: 'edc_debit', child: Text('Kartu Debit (EDC)')),
                DropdownMenuItem(value: 'transfer', child: Text('Transfer Bank')),
              ],
              onChanged: (v) => setState(() => _paymentMethod = v ?? 'cash'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: _submitting ? null : () => _submitOrder(payNow: false),
                      child: const Text('Open Bill'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: _submitting ? null : () => _submitOrder(payNow: true),
                      child: _submitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Bayar Lunas'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ProductFallbackThumb extends StatelessWidget {
  final Color color;
  const _ProductFallbackThumb({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: color.withValues(alpha: 0.08),
      child: Center(
        child: Icon(Icons.fastfood_rounded, size: 32, color: color.withValues(alpha: 0.5)),
      ),
    );
  }
}

class _OpenBillsSheet extends StatefulWidget {
  final List<Map<String, dynamic>> openBills;
  final void Function(Map<String, dynamic> bill) onAddOrder;
  final VoidCallback onPaid;

  const _OpenBillsSheet({
    required this.openBills,
    required this.onAddOrder,
    required this.onPaid,
  });

  @override
  State<_OpenBillsSheet> createState() => _OpenBillsSheetState();
}

class _OpenBillsSheetState extends State<_OpenBillsSheet> {
  bool _busy = false;

  Future<void> _payBill(Map<String, dynamic> bill) async {
    String method = 'cash';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (_, setDlgState) => AlertDialog(
          title: Text('Bayar ${bill['invoice_number']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Total Tagihan: ${AppConfig.formatRp(bill['grand_total'])}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: method,
                decoration: const InputDecoration(labelText: 'Metode Bayar', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Tunai')),
                  DropdownMenuItem(value: 'qris', child: Text('QRIS')),
                  DropdownMenuItem(value: 'edc_debit', child: Text('Kartu Debit (EDC)')),
                  DropdownMenuItem(value: 'transfer', child: Text('Transfer Bank')),
                ],
                onChanged: (v) => setDlgState(() => method = v ?? 'cash'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dCtx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(dCtx, true), child: const Text('Bayar Lunas')),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final auth = context.read<AuthProvider>();
      final printer = context.read<PrinterService>();
      final billId = AppConfig.asInt(bill['id']);
      final total = double.tryParse(bill['grand_total'].toString()) ?? 0;

      await auth.api.dio.post('/pos/transactions/$billId/pay', data: {
        'payment_method': method,
        'tendered_amount': total,
      });

      final rawItems = (bill['items'] as List? ?? []);
      final receiptItems = rawItems.map((it) {
        final m = it as Map;
        return (
          name: (m['product_name'] ?? '-').toString(),
          qty: (double.tryParse(m['qty'].toString()) ?? 1).toInt(),
          price: double.tryParse(m['unit_price'].toString()) ?? 0,
        );
      }).toList();

      if (mounted) {
        Navigator.pop(context);
        widget.onPaid();
        await _showReceiptDialog(
          context: context,
          auth: auth,
          printer: printer,
          title: 'Open Bill Lunas',
          invoiceNumber: bill['invoice_number']?.toString() ?? '-',
          total: total,
          paymentMethod: method,
          items: receiptItems,
          customerName: bill['customer_name']?.toString(),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, ApiClient.extractError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Daftar Open Bill (${widget.openBills.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ],
          ),
          const SizedBox(height: 8),
          if (widget.openBills.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Text(
                'Belum ada Open Bill yang ditahan saat ini.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF64748B)),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: widget.openBills.length,
                itemBuilder: (_, i) {
                  final b = widget.openBills[i];
                  final items = (b['items'] as List? ?? []);
                  final customer = b['customer_name']?.toString() ?? b['notes']?.toString() ?? 'Tanpa nama pelanggan';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(b['invoice_number']?.toString() ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                              Text(AppConfig.formatRp(b['grand_total']), style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text('$customer • ${b['order_type'] ?? 'dine_in'}', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                          if (items.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              items.map((it) => '${(double.tryParse((it as Map)['qty'].toString()) ?? 1).toInt()}x ${it['product_name']}').join(', '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _busy ? null : () => widget.onAddOrder(b),
                                  icon: const Icon(Icons.add_rounded, size: 17),
                                  label: const Text('Tambah Order'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: _busy ? null : () => _payBill(b),
                                  icon: const Icon(Icons.payments_outlined, size: 17),
                                  label: const Text('Bayar Lunas'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

