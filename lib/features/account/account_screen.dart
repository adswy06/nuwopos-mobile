import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/auth_provider.dart';
import '../../core/config.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final outlets = auth.outlets;

    return Scaffold(
      appBar: AppBar(title: const Text('Akun & Cabang')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: CircleAvatar(
                child: Text(
                  (auth.user?['name'] ?? 'U').toString().substring(0, 1).toUpperCase(),
                ),
              ),
              title: Text(auth.user?['name']?.toString() ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${auth.user?['email'] ?? '-'} • ${auth.roleName}'),
            ),
          ),
          const SizedBox(height: 16),
          Text('Cabang Aktif', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: outlets.map((outlet) {
                final id = AppConfig.asInt(outlet['id']);
                final selected = id == auth.activeOutletId;
                return RadioListTile<int>(
                  value: id,
                  groupValue: auth.activeOutletId,
                  title: Text(outlet['name']?.toString() ?? '-'),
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
            height: 48,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
                backgroundColor: Colors.red.shade50,
                side: BorderSide(color: Colors.red.shade200),
              ),
              onPressed: () => auth.logout(),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Keluar dari Akun', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}

