import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api_client.dart';
import 'config.dart';
import 'push_service.dart';

class AuthProvider extends ChangeNotifier {
  static const _tokenKey = 'nuwopos_mobile_token';
  static const _outletKey = 'nuwopos_mobile_outlet_id';

  final ApiClient api;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool initializing = true;
  String? token;
  Map<String, dynamic>? user;
  Map<String, dynamic>? tenant;
  String roleName = '';
  List<String> permissions = [];
  List<Map<String, dynamic>> outlets = [];
  int? activeOutletId;

  AuthProvider(this.api) {
    _restoreSession();
  }

  bool get isAuthenticated => token != null && user != null;

  Color get brandColor {
    final hex = (tenant?['brand_color'] ?? '#2563EB').toString().replaceFirst('#', '');
    final parsed = int.tryParse('FF$hex', radix: 16);
    return parsed != null ? Color(parsed) : const Color(0xFF2563EB);
  }

  Map<String, dynamic>? get activeOutlet {
    if (outlets.isEmpty) return null;
    return outlets.firstWhere(
      (o) => AppConfig.asInt(o['id']) == activeOutletId,
      orElse: () => outlets.first,
    );
  }

  bool hasPermission(String key) {
    if (permissions.contains(key)) return true;
    final dotIdx = key.lastIndexOf('.');
    if (dotIdx != -1) {
      final mod = key.substring(0, dotIdx);
      final action = key.substring(dotIdx + 1);
      if (['view', 'create', 'update', 'delete', 'waste'].contains(action)) {
        if (permissions.contains('$mod.manage')) return true;
      }
      if (action == 'manage') {
        return ['view', 'create', 'update', 'delete'].any((a) => permissions.contains('$mod.$a'));
      }
    }
    return false;
  }

  Future<void> _restoreSession() async {
    try {
      final savedToken = await _storage.read(key: _tokenKey);
      final savedOutlet = await _storage.read(key: _outletKey);
      if (savedToken != null && savedToken.isNotEmpty) {
        final outletId = int.tryParse(savedOutlet ?? '');
        api.setSession(token: savedToken, outletId: outletId);
        final res = await api.dio.get('/auth/me');
        final data = res.data['data'] as Map<String, dynamic>;
        token = savedToken;
        _applyProfile(data, preferredOutletId: outletId);
        PushService.initAndRegister(api);
      }
    } catch (_) {
      await logout();
    } finally {
      initializing = false;
      notifyListeners();
    }
  }

  Future<void> login(String email, String password) async {
    final res = await api.dio.post('/auth/login', data: {
      'email': email.trim(),
      'password': password,
      'device_name': 'flutter-mobile',
    });
    final data = res.data['data'] as Map<String, dynamic>;
    token = data['token'] as String;
    await _storage.write(key: _tokenKey, value: token);
    _applyProfile(data);
    if (activeOutletId != null) {
      await _storage.write(key: _outletKey, value: activeOutletId.toString());
    }
    PushService.initAndRegister(api);
    notifyListeners();
  }

  void _applyProfile(Map<String, dynamic> data, {int? preferredOutletId}) {
    user = data['user'] as Map<String, dynamic>?;
    tenant = data['tenant'] as Map<String, dynamic>?;
    final rawRole = data['role'];
    if (rawRole is Map) {
      roleName = (rawRole['name'] ?? '').toString();
      permissions = List<String>.from(rawRole['permissions'] ?? const []);
    } else {
      roleName = (rawRole ?? '').toString();
      permissions = List<String>.from(data['permissions'] ?? const []);
    }
    outlets = List<Map<String, dynamic>>.from(
      (data['outlets'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
    ).where((o) => o['is_active'] != false).toList();
    activeOutletId = (preferredOutletId != null && outlets.any((o) => AppConfig.asInt(o['id']) == preferredOutletId))
        ? preferredOutletId
        : (outlets.isNotEmpty ? AppConfig.asInt(outlets.first['id']) : null);
    api.setSession(token: token, outletId: activeOutletId);
  }

  Future<void> setActiveOutlet(int outletId) async {
    activeOutletId = outletId;
    api.setSession(token: token, outletId: outletId);
    await _storage.write(key: _outletKey, value: outletId.toString());
    notifyListeners();
  }

  Future<void> logout() async {
    token = null;
    user = null;
    tenant = null;
    permissions = [];
    outlets = [];
    activeOutletId = null;
    api.setSession(token: null, outletId: null);
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _outletKey);
    notifyListeners();
  }
}

