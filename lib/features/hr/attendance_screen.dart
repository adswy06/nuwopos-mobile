import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../../core/config.dart';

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
  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _payrolls = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<AuthProvider>().api;
      final [attRes, payRes] = await Future.wait([
        api.dio.get('/hr/my-attendance'),
        api.dio.get('/hr/my-payrolls'),
      ]);
      final attData = attRes.data['data'] as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _activeAttendance = attData['active_attendance'] as Map<String, dynamic>?;
          _history = List<Map<String, dynamic>>.from(
            (attData['history'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _payrolls = List<Map<String, dynamic>>.from(
            (payRes.data['data'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
          );
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.extractError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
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
      final pos = await _getLocation();
      await api.dio.post('/hr/my-attendance/clock-in', data: {
        if (pos != null) 'latitude': pos.latitude,
        if (pos != null) 'longitude': pos.longitude,
      });
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Absen masuk berhasil dicatat!')));
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.extractError(e));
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
      await context.read<AuthProvider>().api.dio.post('/hr/my-attendance/clock-out');
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Absen pulang berhasil dicatat!')));
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.extractError(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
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
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  ListView(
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
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                isClockedIn ? 'Status: Sedang Bekerja' : 'Status: Belum Absen Masuk',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 50,
                                child: FilledButton.icon(
                                  onPressed: _submitting ? null : (isClockedIn ? _clockOut : _clockIn),
                                  icon: Icon(isClockedIn ? Icons.logout_rounded : Icons.login_rounded),
                                  label: Text(isClockedIn ? 'Absen Pulang' : 'Absen Masuk (GPS)'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text('Riwayat Kehadiran', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ..._history.map(
                        (h) => Card(
                          child: ListTile(
                            leading: const Icon(Icons.access_time_rounded),
                            title: Text(h['clock_in_at'].toString()),
                            subtitle: Text(h['clock_out_at'] != null ? 'Pulang: ${h['clock_out_at']}' : 'Belum pulang'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _payrolls.length,
                    itemBuilder: (_, i) {
                      final p = _payrolls[i];
                      return Card(
                        child: ListTile(
                          title: Text('Periode ${p['period_month']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Status: ${p['status']}'),
                          trailing: Text(
                            AppConfig.formatRp(double.tryParse(p['net_salary'].toString()) ?? 0),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
      ),
    );
  }
}

