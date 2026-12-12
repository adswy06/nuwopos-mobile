import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/auth_provider.dart';
import '../../core/push_service.dart';
import '../account/account_screen.dart';
import '../dashboard/owner_dashboard_screen.dart';
import '../hr/attendance_screen.dart';
import '../inventory/inventory_hpp_screen.dart';
import '../pos/pos_screen.dart';
import '../pos/today_transactions_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  StreamSubscription<RemoteMessage>? _fcmSub;

  @override
  void initState() {
    super.initState();
    _fcmSub = PushService.onMessage.listen((message) {
      if (!mounted) return;
      final title = message.notification?.title ?? 'Notifikasi Baru';
      final body = message.notification?.body ?? '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              if (body.isNotEmpty) Text(body, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _fcmSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final primary = Theme.of(context).colorScheme.primary;

    final hasMobileNav = auth.permissions.any((p) => p.startsWith('mobile.'));

    final tabs = <({String label, IconData icon, IconData activeIcon, Widget page})>[];

    if (hasMobileNav ? auth.hasPermission('mobile.pos') : auth.hasPermission('pos.checkout')) {
      tabs.add((
        label: 'Kasir',
        icon: Icons.point_of_sale_outlined,
        activeIcon: Icons.point_of_sale_rounded,
        page: const PosScreen(),
      ));
    }
    if (hasMobileNav ? auth.hasPermission('mobile.history') : (auth.hasPermission('pos.checkout') || auth.hasPermission('report.view'))) {
      tabs.add((
        label: 'Riwayat',
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long_rounded,
        page: const TodayTransactionsScreen(),
      ));
    }
    if (hasMobileNav ? auth.hasPermission('mobile.owner') : auth.hasPermission('report.view')) {
      tabs.add((
        label: 'Owner',
        icon: Icons.analytics_outlined,
        activeIcon: Icons.analytics_rounded,
        page: const OwnerDashboardScreen(),
      ));
    }
    if (hasMobileNav ? auth.hasPermission('mobile.inventory') : (auth.hasPermission('stock.view') || auth.hasPermission('hpp.view'))) {
      tabs.add((
        label: 'Stok & HPP',
        icon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2_rounded,
        page: const InventoryHppScreen(),
      ));
    }
    if (!hasMobileNav || auth.hasPermission('mobile.attendance')) {
      tabs.add((
        label: 'Absensi',
        icon: Icons.fingerprint_outlined,
        activeIcon: Icons.fingerprint_rounded,
        page: const AttendanceScreen(),
      ));
    }
    if (!hasMobileNav || auth.hasPermission('mobile.account') || tabs.isEmpty) {
      tabs.add((
        label: 'Akun',
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        page: const AccountScreen(),
      ));
    }

    final safeIndex = _index >= tabs.length ? 0 : _index;

    return Scaffold(
      body: IndexedStack(
        index: safeIndex,
        children: tabs.map((t) => t.page).toList(),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: NavigationBar(
          backgroundColor: Colors.white,
          elevation: 0,
          indicatorColor: primary.withValues(alpha: 0.12),
          selectedIndex: safeIndex,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: tabs
              .map(
                (t) => NavigationDestination(
                  icon: Icon(t.icon, color: const Color(0xFF64748B)),
                  selectedIcon: Icon(t.activeIcon, color: primary),
                  label: t.label,
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}
