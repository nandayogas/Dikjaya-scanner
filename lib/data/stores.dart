import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/obd/models.dart';

/// Pengaturan pengguna.
class Settings extends ChangeNotifier {
  static final Settings I = Settings();
  int intervalMs = 500; // jeda minimum antar siklus polling
  String protocol = '0';

  static const intervals = [250, 500, 1000, 2000];

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    intervalMs = p.getInt('interval_ms') ?? 500;
    protocol = p.getString('protocol') ?? '0';
    notifyListeners();
  }

  Future<void> setInterval(int v) async {
    intervalMs = v;
    notifyListeners();
    (await SharedPreferences.getInstance()).setInt('interval_ms', v);
  }

  Future<void> setProtocol(String v) async {
    protocol = v;
    notifyListeners();
    (await SharedPreferences.getInstance()).setString('protocol', v);
  }
}

/// Riwayat pemindaian: hanya sesi nyata dari ECU.
class History extends ChangeNotifier {
  static final History I = History();
  static const _key = 'scan_history_v1';
  final List<ScanSnapshot> items = [];

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    items.clear();
    for (final s in p.getStringList(_key) ?? const <String>[]) {
      try {
        items.add(ScanSnapshot.fromJson(
            Map<String, dynamic>.from(jsonDecode(s) as Map)));
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> add(ScanSnapshot s) async {
    items.insert(0, s);
    if (items.length > 100) items.removeRange(100, items.length);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setStringList(
        _key, items.map((e) => jsonEncode(e.toJson())).toList());
  }

  Future<void> clear() async {
    items.clear();
    notifyListeners();
    (await SharedPreferences.getInstance()).remove(_key);
  }
}
