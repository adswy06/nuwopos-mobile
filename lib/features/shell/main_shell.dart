import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/app_updater.dart';
import '../../core/auth_provider.dart';
import '../../core/push_service.dart';
import '../../core/responsive.dart';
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
  StreamSubscription<RemoteMessage>? _fcmOpenSub;
  RemoteMessage? _activeBanner;
  Timer? _bannerTimer;
  List<({String key, String label, IconData icon, IconData activeIcon, Widget page})> _latestTabs = [];

  @override
  void initState() {
    super.initState();
    _fcmSub = PushService.onMessage.listen((message) {
      if (!mounted) return;
      _showInAppBanner(message);
    });
    _fcmOpenSub = PushService.onMessageOpened.listen((message) {
      if (!mounted) return;
      _handleNotificationTap(message);
    });
    PushService.getInitialMessage().then((msg) {
      if (msg != null && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _handleNotificationTap(msg);
        });
      }
    });
  }

  @override
  void dispose() {
    _fcmSub?.cancel();
    _fcmOpenSub?.cancel();
    _bannerTimer?.cancel();
    super.dispose();
  }

  void _showInAppBanner(RemoteMessage message) {
    _bannerTimer?.cancel();
    setState(() => _activeBanner = message);
    _bannerTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _activeBanner = null);
    });
  }

  void _dismissBanner() {
    _bannerTimer?.cancel();
    if (mounted) setState(() => _activeBanner = null);
  }

  ({String label, Color color, IconData icon, String targetKey}) _metaForType(String type) {
    switch (type) {
      case 'employee_salary':
      case 'payroll_reminder':
        return (
          label: 'Info Gaji',
          color: const Color(0xFF059669),
          icon: Icons.payments_rounded,
          targetKey: 'attendance',
        );
      case 'shift_swap':
        return (
          label: 'Tukar Shift',
          color: const Color(0xFFD97706),
          icon: Icons.swap_horiz_rounded,
          targetKey: 'attendance',
        );
      case 'online_order':
        return (
          label: 'Order Online',
          color: const Color(0xFF2563EB),
          icon: Icons.shopping_bag_rounded,
          targetKey: 'history',
        );
      case 'low_stock':
        return (
          label: 'Stok Menipis',
          color: const Color(0xFFDC2626),
          icon: Icons.inventory_2_rounded,
          targetKey: 'inventory',
        );
      case 'test_notification':
        return (
          label: 'Tes Notifikasi',
          color: const Color(0xFF7C3AED),
          icon: Icons.notifications_active_rounded,
          targetKey: 'account',
        );
      case 'app_update':
        return (
          label: 'Update Aplikasi',
          color: const Color(0xFF0284C7),
          icon: Icons.system_update_rounded,
          targetKey: 'account',
        );
      default:
        return (
          label: 'Notifikasi',
          color: const Color(0xFF1E3A8A),
          icon: Icons.notifications_rounded,
          targetKey: 'attendance',
        );
    }
  }

  void _handleNotificationTap(RemoteMessage message) {
    _dismissBanner();
    final type = (message.data['type'] ?? '').toString();
    final meta = _metaForType(type);

    final idx = _latestTabs.indexWhere((t) => t.key == meta.targetKey);
    if (idx != -1) {
      setState(() => _index = idx);
    }

    final title = message.notification?.title ?? 'Notifikasi';
    final body = message.notification?.body ?? '';
    final downloadUrl = (message.data['download_url'] ?? '').toString().trim();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: meta.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(meta.icon, color: meta.color, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    meta.label,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: meta.color),
                  ),
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(body.isNotEmpty ? body : 'Notifikasi baru telah diterima.'),
            if (downloadUrl.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Link Download APK:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              SelectableText(
                downloadUrl,
                style: const TextStyle(fontSize: 12, color: Color(0xFF0284C7)),
              ),
            ],
          ],
        ),
        actions: [
          if (downloadUrl.isNotEmpty)
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: downloadUrl));
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                }
              },
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Salin Link'),
            ),
          if (downloadUrl.isNotEmpty && type == 'app_update')
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                AppUpdater.downloadAndInstall(context, downloadUrl);
              },
              icon: const Icon(Icons.system_update_rounded, size: 16),
              label: const Text('Update Sekarang'),
            )
          else
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Mengerti'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final primary = Theme.of(context).colorScheme.primary;

    final hasMobileNav = auth.permissions.any((p) => p.startsWith('mobile.'));

    final tabs = <({String key, String label, IconData icon, IconData activeIcon, Widget page})>[];

    if (hasMobileNav ? auth.hasPermission('mobile.pos') : auth.hasPermission('pos.checkout')) {
      tabs.add((
        key: 'pos',
        label: 'Kasir',
        icon: Icons.point_of_sale_outlined,
        activeIcon: Icons.point_of_sale_rounded,
        page: const PosScreen(),
      ));
    }
    if (hasMobileNav ? auth.hasPermission('mobile.history') : (auth.hasPermission('pos.checkout') || auth.hasPermission('report.view'))) {
      tabs.add((
        key: 'history',
        label: 'Riwayat',
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long_rounded,
        page: const TodayTransactionsScreen(),
      ));
    }
    if (hasMobileNav ? auth.hasPermission('mobile.owner') : auth.hasPermission('report.view')) {
      tabs.add((
        key: 'owner',
        label: 'Owner',
        icon: Icons.analytics_outlined,
        activeIcon: Icons.analytics_rounded,
        page: const OwnerDashboardScreen(),
      ));
    }
    if (hasMobileNav ? auth.hasPermission('mobile.inventory') : (auth.hasPermission('stock.view') || auth.hasPermission('hpp.view'))) {
      tabs.add((
        key: 'inventory',
        label: 'Stok',
        icon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2_rounded,
        page: const InventoryHppScreen(),
      ));
    }
    if (!hasMobileNav || auth.hasPermission('mobile.attendance')) {
      tabs.add((
        key: 'attendance',
        label: 'Absensi',
        icon: Icons.fingerprint_outlined,
        activeIcon: Icons.fingerprint_rounded,
        page: const AttendanceScreen(),
      ));
    }
    if (!hasMobileNav || auth.hasPermission('mobile.account') || tabs.isEmpty) {
      tabs.add((
        key: 'account',
        label: 'Akun',
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        page: const AccountScreen(),
      ));
    }

    _latestTabs = tabs;
    final safeIndex = _index >= tabs.length ? 0 : _index;

    final bannerMsg = _activeBanner;
    final bannerMeta = bannerMsg != null ? _metaForType((bannerMsg.data['type'] ?? '').toString()) : null;
    final isTablet = Responsive.isTablet(context);
    final isWide = MediaQuery.sizeOf(context).width >= 1000;

    final bodyStack = Stack(
      children: [
        IndexedStack(
          index: safeIndex,
          children: tabs.map((t) => t.page).toList(),
        ),
        if (bannerMsg != null && bannerMeta != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Material(
                  elevation: 10,
                  shadowColor: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _handleNotificationTap(bannerMsg),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: bannerMeta.color.withValues(alpha: 0.35), width: 1.5),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: bannerMeta.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(bannerMeta.icon, color: bannerMeta.color, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: bannerMeta.color.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        bannerMeta.label,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: bannerMeta.color,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Text(
                                      'Ketuk untuk buka',
                                      style: TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  bannerMsg.notification?.title ?? 'Notifikasi Baru',
                                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if ((bannerMsg.notification?.body ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    bannerMsg.notification!.body!,
                                    style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF64748B)),
                            onPressed: _dismissBanner,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    return Scaffold(
      body: isTablet
          ? Row(
              children: [
                NavigationRail(
                  backgroundColor: Colors.white,
                  extended: isWide,
                  selectedIndex: safeIndex,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  indicatorColor: primary.withValues(alpha: 0.12),
                  labelType: isWide ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                  destinations: tabs
                      .map(
                        (t) => NavigationRailDestination(
                          icon: Icon(t.icon, color: const Color(0xFF64748B)),
                          selectedIcon: Icon(t.activeIcon, color: primary),
                          label: Text(t.label),
                        ),
                      )
                      .toList(),
                ),
                const VerticalDivider(width: 1, thickness: 1, color: Color(0xFFE2E8F0)),
                Expanded(child: bodyStack),
              ],
            )
          : bodyStack,
      bottomNavigationBar: isTablet
          ? null
          : Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: NavigationBarTheme(
                data: NavigationBarThemeData(
                  height: 66,
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  labelTextStyle: WidgetStateProperty.resolveWith((states) {
                    final selected = states.contains(WidgetState.selected);
                    return TextStyle(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? primary : const Color(0xFF64748B),
                      overflow: TextOverflow.ellipsis,
                    );
                  }),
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
            ),
    );
  }
}
