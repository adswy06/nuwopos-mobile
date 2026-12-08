import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../../core/config.dart';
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
      final res = await api.dio.get('/pos/catalog');
      final data = res.data['data'] as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _categories = List<Map<String, dynamic>>.from(
            (data['categories'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _products = List<Map<String, dynamic>>.from(
            (data['products'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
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
        onCartChanged: () => setState(() {}),
      ),
    );
    if (completed == true && mounted) {
      setState(() => _cart.clear());
      _fetchCatalog();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final outletName = auth.activeOutlet?['name']?.toString() ?? 'Cabang';
    final color = Theme.of(context).colorScheme;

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
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _fetchCatalog, tooltip: 'Muat ulang'),
        ],
      ),
      body: Column(
        children: [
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
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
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
      ),
      bottomSheet: _cart.isEmpty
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
                        label: const Text('Lanjut Pesanan'),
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
  final VoidCallback onCartChanged;

  const _CheckoutSheet({
    required this.cart,
    required this.idempotencyKey,
    required this.onCartChanged,
  });

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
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
      final res = await auth.api.dio.post('/pos/transactions', data: {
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
        await showDialog<void>(
          context: context,
          builder: (dCtx) => AlertDialog(
            title: Text(payNow ? 'Transaksi Berhasil' : 'Open Bill Tersimpan'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No. Nota: ${tx['invoice_number'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('Total: ${AppConfig.formatRp(tx['grand_total'] ?? _subtotal)}'),
                if (_customerNameCtrl.text.trim().isNotEmpty)
                  Text('Pelanggan: ${_customerNameCtrl.text.trim()}'),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Tutup')),
              FilledButton.icon(
                onPressed: () async {
                  final ok = await printer.printReceipt(
                    tenantName: auth.tenant?['name']?.toString() ?? 'NuwoPos',
                    outletName: auth.activeOutlet?['name']?.toString() ?? 'Cabang',
                    invoiceNumber: tx['invoice_number']?.toString() ?? '-',
                    cashierName: auth.user?['name']?.toString() ?? 'Kasir',
                    paymentMethod: payNow ? _paymentMethod : 'OPEN BILL',
                    total: double.tryParse((tx['grand_total'] ?? _subtotal).toString()) ?? _subtotal,
                    items: receiptItems,
                    customerName: _customerNameCtrl.text.trim(),
                    footer: auth.activeOutlet?['receipt_footer']?.toString(),
                  );
                  if (dCtx.mounted) {
                    ScaffoldMessenger.of(dCtx).showSnackBar(
                      SnackBar(content: Text(ok ? 'Struk sedang dicetak...' : (printer.lastError ?? 'Printer belum terhubung.'))),
                    );
                  }
                },
                icon: const Icon(Icons.print_rounded),
                label: const Text('Cetak Struk'),
              ),
            ],
          ),
        );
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
              child: FilledButton(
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

