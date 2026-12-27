import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../../core/config.dart';
import '../../core/responsive.dart';
import '../../core/nuwo_logo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;
  String _brandName = 'NuwoPos Mobile';
  String? _brandLogoUrl;
  bool _showDemoAccounts =
      AppConfig.flavor.toLowerCase() != 'prod' && AppConfig.flavor.toLowerCase() != 'production';

  @override
  void initState() {
    super.initState();
    _loadPublicBrand();
  }

  Future<void> _loadPublicBrand() async {
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.dio.get('/public/brand');
      final data = res.data['data'] as Map<String, dynamic>?;
      if (data == null || !mounted) return;
      var logo = data['logo_url']?.toString();
      if (logo != null && logo.startsWith('/')) {
        final origin = AppConfig.baseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
        logo = '$origin$logo';
      }
      setState(() {
        if ((data['name']?.toString() ?? '').isNotEmpty) {
          _brandName = data['name'].toString();
        }
        _brandLogoUrl = (logo != null && logo.isNotEmpty) ? logo : null;
        if (data.containsKey('show_demo_accounts')) {
          _showDemoAccounts = data['show_demo_accounts'] == true &&
              AppConfig.flavor.toLowerCase() != 'prod' &&
              AppConfig.flavor.toLowerCase() != 'production';
        }
      });
    } catch (_) {}
  }
  String? _selectedDemo;

  static const _demoAccounts = [
    (label: 'Owner', email: 'owner@demo.id', password: 'password123'),
    (label: 'Manajer', email: 'manager@demo.id', password: 'password123'),
    (label: 'Kasir', email: 'kasir@demo.id', password: 'password123'),
    (label: 'Gudang', email: 'gudang@demo.id', password: 'password123'),
    (label: 'Akuntan', email: 'akuntan@demo.id', password: 'password123'),
  ];

  void _fillDemo(({String label, String email, String password}) demo) {
    setState(() {
      _selectedDemo = demo.label;
      _emailCtrl.text = demo.email;
      _passCtrl.text = demo.password;
      _error = null;
    });
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().login(_emailCtrl.text, _passCtrl.text);
    } catch (e) {
      if (mounted) {
        setState(() => _error = ApiClient.extractError(e));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 68, 24, 52),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [const Color(0xFF1E3A8A), primary, const Color(0xFF3B82F6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -24,
                    top: -20,
                    child: Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                        ),
                        child: _brandLogoUrl != null
                            ? Image.network(
                                _brandLogoUrl!,
                                height: 48,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => NuwoLogoWidget(size: 52, primaryColor: primary),
                              )
                            : NuwoLogoWidget(size: 52, primaryColor: primary),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        _brandName,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Kasir pintar, pantau omzet & HPP, stok opname, hingga absensi tim dalam satu aplikasi.',
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -26),
              child: CenteredMaxWidth(
                maxWidth: 480,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Card(
                  elevation: 3,
                  shadowColor: Colors.black.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Masuk ke Akun Usaha',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Gunakan akun yang terdaftar pada outlet Anda.',
                            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                          ),
                          const SizedBox(height: 20),
                          if (_error != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFFECACA)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _error!,
                                      style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              hintText: 'contoh@usaha.id',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Email wajib diisi' : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passCtrl,
                            obscureText: _obscure,
                            decoration: InputDecoration(
                              labelText: 'Kata Sandi',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                onPressed: () => setState(() => _obscure = !_obscure),
                              ),
                            ),
                            validator: (v) => (v == null || v.isEmpty) ? 'Kata sandi wajib diisi' : null,
                          ),
                          const SizedBox(height: 16),
                          if (_showDemoAccounts) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.bolt_rounded, size: 16, color: Color(0xFF2563EB)),
                                      SizedBox(width: 6),
                                      Text(
                                        'Wizard Testing (Isi Cepat Akun Demo)',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: _demoAccounts
                                        .map(
                                          (d) => ChoiceChip(
                                            label: Text(d.label, style: const TextStyle(fontSize: 12)),
                                            selected: _selectedDemo == d.label,
                                            visualDensity: VisualDensity.compact,
                                            onSelected: (_) => _fillDemo(d),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: _loading ? null : _submit,
                              child: _loading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                                    )
                                  : const Text(
                                      'Masuk Sekarang',
                                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'NuwoPos Cloud • Env: ${AppConfig.flavor.toUpperCase()}',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
