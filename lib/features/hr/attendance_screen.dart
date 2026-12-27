import 'dart:async';
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/app_toast.dart';
import '../../core/auth_provider.dart';
import '../../core/config.dart';
import '../../core/push_service.dart';
import '../../core/skeleton.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  Map<String, dynamic>? _activeAttendance;
  Map<String, dynamic>? _todayShift;
  bool _isSwappedToday = false;
  bool _completedToday = false;
  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _payrolls = [];
  List<Map<String, dynamic>> _notifications = [];
  List<Map<String, dynamic>> _colleagues = [];
  List<Map<String, dynamic>> _shiftSwaps = [];
  bool _canApproveSwaps = false;
  List<Map<String, dynamic>> _pendingApprovals = [];
  Map<String, dynamic>? _workHours;
  String _summaryPeriod = 'month';
  int? _loadedOutletId;
  StreamSubscription<RemoteMessage>? _pushSub;
  StreamSubscription<RemoteMessage>? _pushOpenSub;

  @override
  void initState() {
    super.initState();
    _pushSub = PushService.onMessage.listen((_) {
      if (mounted) _load(silent: true);
    });
    _pushOpenSub = PushService.onMessageOpened.listen((_) {
      if (mounted) _load(silent: true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final outletId = context.watch<AuthProvider>().activeOutletId;
    if (_loadedOutletId != outletId) {
      _loadedOutletId = outletId;
      _load();
    }
  }

  @override
  void dispose() {
    _pushSub?.cancel();
    _pushOpenSub?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final api = context.read<AuthProvider>().api;
      final [attRes, payRes, notifRes, swapRes] = await Future.wait([
        api.dio.get('/hr/my-attendance'),
        api.dio.get('/hr/my-payrolls'),
        api.dio.get('/hr/my-notifications'),
        api.dio.get('/hr/my-shift-swaps'),
      ]);
      final attData = attRes.data['data'] as Map<String, dynamic>;
      final swapData = swapRes.data['data'] as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _activeAttendance = attData['active_attendance'] as Map<String, dynamic>?;
          _todayShift = attData['today_shift'] as Map<String, dynamic>?;
          _isSwappedToday = attData['is_swapped_today'] == true;
          _completedToday = attData['completed_today'] == true;
          _history = List<Map<String, dynamic>>.from(
            (attData['history'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _payrolls = List<Map<String, dynamic>>.from(
            (payRes.data['data'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _notifications = List<Map<String, dynamic>>.from(
            (notifRes.data['data'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _colleagues = List<Map<String, dynamic>>.from(
            (swapData['colleagues'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _shiftSwaps = List<Map<String, dynamic>>.from(
            (swapData['swaps'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _canApproveSwaps = swapData['can_approve_swaps'] == true;
          _pendingApprovals = List<Map<String, dynamic>>.from(
            (swapData['pending_approvals'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _workHours = attData['work_hours'] is Map ? Map<String, dynamic>.from(attData['work_hours'] as Map) : null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.extractError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openShiftSwapDialog() async {
    if (_colleagues.isEmpty) {
      AppToast.info(context, 'Belum ada rekan kerja lain yang bisa diajak tukar shift.');
      return;
    }

    int selectedTargetId = AppConfig.asInt(_colleagues.first['id']);
    DateTime swapDate = DateTime.now();
    final reasonCtrl = TextEditingController();
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Ajukan Tukar Shift', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: selectedTargetId,
                decoration: const InputDecoration(labelText: 'Tukar dengan Rekan Kerja', border: OutlineInputBorder()),
                items: _colleagues.map((c) {
                  final id = AppConfig.asInt(c['id']);
                  final shiftInfo = c['shift_name'] != null ? '${c['shift_name']} (${c['start_time']}-${c['end_time']})' : 'Belum ada shift';
                  return DropdownMenuItem(
                    value: id,
                    child: Text('${c['full_name']} • $shiftInfo', overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => selectedTargetId = v);
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: swapDate,
                    firstDate: DateTime.now().subtract(const Duration(days: 1)),
                    lastDate: DateTime.now().add(const Duration(days: 60)),
                  );
                  if (picked != null) setModalState(() => swapDate = picked);
                },
                icon: const Icon(Icons.calendar_today_rounded, size: 18),
                label: Text('Tanggal Tukar: ${swapDate.toIso8601String().substring(0, 10)}'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Alasan (Opsional)',
                  hintText: 'Contoh: Ada keperluan keluarga',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: submitting
                    ? null
                    : () async {
                        setModalState(() => submitting = true);
                        try {
                          await context.read<AuthProvider>().api.dio.post('/hr/my-shift-swaps', data: {
                            'target_employee_id': selectedTargetId,
                            'swap_date': swapDate.toIso8601String().substring(0, 10),
                            'reason': reasonCtrl.text.trim(),
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _load(silent: true);
                          if (mounted) {
                            AppToast.success(context, 'Pengajuan tukar shift berhasil dikirim!', title: 'Tukar Shift');
                          }
                        } catch (e) {
                          setModalState(() => submitting = false);
                          if (ctx.mounted) {
                            AppToast.error(ctx, ApiClient.extractError(e));
                          }
                        }
                      },
                child: Text(submitting ? 'Mengirim...' : 'Kirim Pengajuan Tukar Shift'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _respondShiftSwap(int swapId, String status) async {
    final api = context.read<AuthProvider>().api;
    try {
      await api.dio.post('/hr/shift-swaps/$swapId/approve', data: {'status': status});
      await _load(silent: true);
      if (!mounted) return;
      if (status == 'approved') {
        AppToast.success(context, 'Pengajuan tukar shift disetujui.', title: 'Tukar Shift');
      } else {
        AppToast.info(context, 'Pengajuan tukar shift ditolak.', title: 'Tukar Shift');
      }
    } catch (e) {
      if (!mounted) return;
      AppToast.error(context, ApiClient.extractError(e));
    }
  }

  Future<Position?> _getLocation() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) return null;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      return null;
    }
    return Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high));
  }

  Future<void> _clockIn() async {
    final api = context.read<AuthProvider>().api;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 55,
        maxWidth: 640,
      );
      if (photo == null) {
        if (mounted) {
          setState(() => _error = 'Foto selfie wajib diambil untuk absen masuk.');
        }
        return;
      }

      final bytes = await photo.readAsBytes();
      final selfieDataUri = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      final pos = await _getLocation();
      final res = await api.dio.post('/hr/my-attendance/clock-in', data: {
        if (pos != null) 'latitude': pos.latitude,
        if (pos != null) 'longitude': pos.longitude,
        'selfie_base64': selfieDataUri,
      });
      await _load();
      if (mounted) {
        final msg = res.data?['message']?.toString() ?? 'Absen masuk berhasil dicatat!';
        AppToast.success(context, msg, title: 'Absen Masuk');
      }
    } catch (e) {
      if (mounted) {
        final err = ApiClient.extractError(e);
        setState(() => _error = err);
        AppToast.error(context, err, title: 'Absen Masuk Gagal');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _clockOut() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await context.read<AuthProvider>().api.dio.post('/hr/my-attendance/clock-out');
      await _load();
      if (mounted) {
        final msg = res.data?['message']?.toString() ?? 'Absen pulang berhasil dicatat!';
        AppToast.success(context, msg, title: 'Absen Pulang');
      }
    } catch (e) {
      if (mounted) {
        final err = ApiClient.extractError(e);
        setState(() => _error = err);
        AppToast.error(context, err, title: 'Absen Pulang Gagal');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showPayrollDetail(Map<String, dynamic> p) {
    final isMid = p['cycle'] == 'mid_month';
    final workedDays = int.tryParse(p['worked_days']?.toString() ?? '0') ?? 0;
    final baseSalary = double.tryParse(p['base_salary']?.toString() ?? '0') ?? 0;
    final bonusPs = double.tryParse(p['bonus_ps']?.toString() ?? '0') ?? 0;
    final customBonus = double.tryParse(p['custom_bonus']?.toString() ?? '0') ?? 0;
    final deductions = double.tryParse(p['deductions']?.toString() ?? '0') ?? 0;
    final netSalary = double.tryParse(p['net_salary']?.toString() ?? '0') ?? 0;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Slip Gaji ${p['period_month'] ?? '-'}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              isMid ? 'Siklus Pertengahan Bulan (Bonus Bebas)' : 'Siklus Akhir/Awal Bulan (Pokok + Bonus PS)',
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
            const Divider(height: 24),
            _slipRow('Hari Kerja', '$workedDays hari'),
            _slipRow('Gaji Pokok', AppConfig.formatRp(baseSalary)),
            _slipRow('Bonus PS', AppConfig.formatRp(bonusPs)),
            _slipRow('Bonus Bebas', AppConfig.formatRp(customBonus)),
            if (deductions > 0) _slipRow('Potongan', '- ${AppConfig.formatRp(deductions)}'),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total Diterima', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                Text(
                  AppConfig.formatRp(netSalary),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(ctx).colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatWib(dynamic raw) {
    if (raw == null) return '-';
    final parsed = DateTime.tryParse(raw.toString());
    if (parsed == null) return raw.toString();
    final wib = parsed.toUtc().add(const Duration(hours: 7));
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    final dd = wib.day.toString().padLeft(2, '0');
    final mm = months[wib.month - 1];
    final hh = wib.hour.toString().padLeft(2, '0');
    final min = wib.minute.toString().padLeft(2, '0');
    return '$dd $mm ${wib.year}, $hh:$min WIB';
  }

  Widget _slipRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFF64748B))),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isClockedIn = _activeAttendance != null;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Absensi & Slip Gaji'),
          actions: [IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load)],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Absensi'),
              Tab(text: 'Slip Gaji'),
            ],
          ),
        ),
        body: _loading
            ? const ListSkeleton(count: 4)
            : TabBarView(
                children: [
                  RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                      if (_error != null) ...[
                        Card(
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer)),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_payrolls.isNotEmpty) ...[
                        Card(
                          color: Colors.green.shade50,
                          child: ListTile(
                            leading: Icon(Icons.payments_rounded, color: Colors.green.shade700),
                            title: Text(
                              'Slip Gaji Terbaru (${_payrolls.first['period_month']})',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              'Total Diterima: ${AppConfig.formatRp(double.tryParse(_payrolls.first['net_salary']?.toString() ?? '0') ?? 0)} • Ketuk untuk detail',
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => _showPayrollDetail(_payrolls.first),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isClockedIn
                                ? [const Color(0xFF065F46), const Color(0xFF059669)]
                                : [const Color(0xFF1E3A8A), Theme.of(context).colorScheme.primary],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  isClockedIn
                                      ? 'Sedang Bekerja'
                                      : (_completedToday ? 'Absensi Hari Ini Selesai' : 'Belum Absen Masuk'),
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.gps_fixed, size: 13, color: Colors.white),
                                      SizedBox(width: 4),
                                      Text('GPS Aktif', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (_todayShift != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${_isSwappedToday ? 'Tukar Shift Hari Ini: ' : 'Jadwal Shift: '}'
                                  '${_todayShift!['name']} (${_todayShift!['start_time']} - ${_todayShift!['end_time']}, toleransi ${_todayShift!['late_tolerance_minutes'] ?? 15} mnt)',
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 50,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: isClockedIn ? const Color(0xFF065F46) : const Color(0xFF1E3A8A),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                onPressed: _submitting || (!isClockedIn && _completedToday)
                                    ? null
                                    : (isClockedIn ? _clockOut : _clockIn),
                                icon: Icon(
                                  isClockedIn
                                      ? Icons.logout_rounded
                                      : (_completedToday ? Icons.check_circle_rounded : Icons.login_rounded),
                                ),
                                label: Text(
                                  isClockedIn
                                      ? 'Absen Pulang'
                                      : (_completedToday ? 'Sudah Absen Hari Ini' : 'Absen Masuk (Selfie & GPS)'),
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _openShiftSwapDialog,
                        icon: const Icon(Icons.swap_horiz_rounded),
                        label: const Text('Ajukan Tukar Shift'),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Ringkasan Kehadiran Saya',
                                      style: TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  SegmentedButton<String>(
                                    showSelectedIcon: false,
                                    style: const ButtonStyle(
                                      visualDensity: VisualDensity.compact,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    segments: const [
                                      ButtonSegment(value: 'week', label: Text('Mgg', style: TextStyle(fontSize: 11))),
                                      ButtonSegment(value: 'month', label: Text('Bln', style: TextStyle(fontSize: 11))),
                                      ButtonSegment(value: 'year', label: Text('Thn', style: TextStyle(fontSize: 11))),
                                    ],
                                    selected: {_summaryPeriod},
                                    onSelectionChanged: (val) {
                                      if (val.isNotEmpty) {
                                        setState(() => _summaryPeriod = val.first);
                                      }
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _workHourMetric(
                                      'Total Masuk',
                                      '${(_workHours ?? const {})['${_summaryPeriod}_shifts'] ?? 0}x',
                                      _summaryPeriod == 'week'
                                          ? 'Minggu ini'
                                          : (_summaryPeriod == 'month' ? 'Bulan ini' : 'Tahun ini'),
                                    ),
                                  ),
                                  Expanded(
                                    child: _workHourMetric(
                                      'Total Jam Kerja',
                                      '${(_workHours ?? const {})['${_summaryPeriod}_hours'] ?? 0} jam',
                                      _summaryPeriod == 'week'
                                          ? 'Minggu ini'
                                          : (_summaryPeriod == 'month' ? 'Bulan ini' : 'Tahun ini'),
                                    ),
                                  ),
                                  Expanded(
                                    child: _workHourMetric(
                                      'Total Telat',
                                      '${(_workHours ?? const {})['${_summaryPeriod}_late'] ?? 0}x',
                                      _summaryPeriod == 'week'
                                          ? 'Minggu ini'
                                          : (_summaryPeriod == 'month' ? 'Bulan ini' : 'Tahun ini'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_canApproveSwaps && _pendingApprovals.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        const Text('Perlu Persetujuan Tukar Shift', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        ..._pendingApprovals.map((sw) {
                          final swapId = AppConfig.asInt(sw['id']);
                          return Card(
                            color: Colors.amber.shade50,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${sw['requester_name']} ↔ ${sw['target_name']}',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Tgl ${sw['swap_date']?.toString().substring(0, 10) ?? '-'} • ${sw['requester_shift_name'] ?? '-'} ↔ ${sw['target_shift_name'] ?? '-'}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  if ((sw['reason']?.toString() ?? '').isNotEmpty)
                                    Text('Alasan: ${sw['reason']}', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton(
                                        onPressed: () => _respondShiftSwap(swapId, 'rejected'),
                                        child: const Text('Tolak', style: TextStyle(color: Colors.red)),
                                      ),
                                      const SizedBox(width: 8),
                                      FilledButton(
                                        onPressed: () => _respondShiftSwap(swapId, 'approved'),
                                        child: const Text('Setujui'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                      if (_shiftSwaps.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        const Text('Riwayat Tukar Shift', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        ..._shiftSwaps.take(3).map((sw) {
                          final status = sw['status']?.toString() ?? 'pending';
                          final statusColor = status == 'approved'
                              ? Colors.green
                              : (status == 'rejected' ? Colors.red : Colors.orange);
                          final statusLabel = status == 'approved'
                              ? 'Disetujui'
                              : (status == 'rejected' ? 'Ditolak' : 'Menunggu');
                          return Card(
                            child: ListTile(
                              dense: true,
                              title: Text('${sw['requester_name']} ↔ ${sw['target_name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text('Tgl ${sw['swap_date']?.toString().substring(0, 10) ?? '-'} • ${sw['requester_shift_name'] ?? '-'} ↔ ${sw['target_shift_name'] ?? '-'}'),
                              trailing: Text(statusLabel, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          );
                        }),
                      ],
                      const SizedBox(height: 16),
                      const Text('Riwayat Kehadiran', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ..._history.map((h) {
                        final isLate = h['status'] == 'late';
                        final isEarlyLeave = h['checkout_status'] == 'early_leave';
                        final shiftName = h['shift_name']?.toString();
                        final clockInLabel = _formatWib(h['clock_in_at']);
                        return Card(
                          child: ListTile(
                            leading: Icon(
                              Icons.access_time_rounded,
                              color: isLate ? Colors.orange : Colors.green,
                            ),
                            title: Text(
                              shiftName != null && shiftName.isNotEmpty ? '$shiftName • $clockInLabel' : clockInLabel,
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              h['clock_out_at'] != null
                                  ? 'Pulang: ${_formatWib(h['clock_out_at'])}${isEarlyLeave ? ' (Pulang Awal)' : ''}'
                                  : 'Belum pulang',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: (isLate ? Colors.orange : Colors.green).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isLate ? 'Telat' : 'Hadir',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isLate ? Colors.orange.shade800 : Colors.green.shade800,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                  ),
                  RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                      if (_notifications.isNotEmpty) ...[
                        const Text('Notifikasi Gaji', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        ..._notifications.take(3).map(
                          (n) => Card(
                            color: Colors.green.shade50,
                            child: ListTile(
                              leading: const Icon(Icons.notifications_active_rounded, color: Colors.green),
                              title: Text(n['title']?.toString() ?? 'Info Gaji', style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(n['message']?.toString() ?? ''),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      const Text('Riwayat Slip Gaji', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      if (_payrolls.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              'Belum ada slip gaji yang diproses untuk akun ini.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Color(0xFF64748B)),
                            ),
                          ),
                        ),
                      ..._payrolls.map((p) {
                        final isMid = p['cycle'] == 'mid_month';
                        final bonusPs = double.tryParse(p['bonus_ps']?.toString() ?? '0') ?? 0;
                        final customBonus = double.tryParse(p['custom_bonus']?.toString() ?? '0') ?? 0;
                        return Card(
                          child: ListTile(
                            onTap: () => _showPayrollDetail(p),
                            title: Text(
                              '${p['period_month']} • ${isMid ? 'Pertengahan Bulan' : 'Akhir/Awal Bulan'}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              'Bonus PS: ${AppConfig.formatRp(bonusPs)} | Bonus Bebas: ${AppConfig.formatRp(customBonus)} | Ketuk detail',
                            ),
                            trailing: Text(
                              AppConfig.formatRp(double.tryParse(p['net_salary'].toString()) ?? 0),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _workHourMetric(String label, String value, String subtitle) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          Text(subtitle, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        ],
      ),
    );
  }
}

