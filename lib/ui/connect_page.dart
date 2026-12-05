import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_classic/flutter_blue_classic.dart';
import 'package:permission_handler/permission_handler.dart';
import '../app/app_state.dart';
import '../core/protocols.dart';
import '../data/stores.dart';
import 'theme.dart';

class ConnectPage extends StatefulWidget {
  const ConnectPage({super.key});
  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  final _bt = FlutterBlueClassic();
  final Map<String, BluetoothDevice> _bonded = {};
  final Map<String, BluetoothDevice> _found = {};
  StreamSubscription<dynamic>? _scanSub;
  Timer? _scanTimer;
  bool _scanning = false;
  String _status = '';

  static const _hints = ['obd', 'elm', 'vlink', 'v-link', 'vgate', 'icar'];
  static bool _likelyElm(String? n) {
    final s = (n ?? '').toLowerCase();
    return _hints.any(s.contains);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _stopScan(update: false);
    super.dispose();
  }

  Future<void> _load() async {
    // Izin Bluetooth (Android 12+) wajib untuk daftar & koneksi.
    // Lokasi hanya relevan untuk pemindaian di Android 8-11; penolakannya
    // tidak memblokir perangkat yang sudah dipasangkan.
    final res = await [
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
      Permission.locationWhenInUse,
    ].request();
    if (!mounted) return;
    final btDenied = (res[Permission.bluetoothConnect]?.isDenied ?? false) ||
        (res[Permission.bluetoothConnect]?.isPermanentlyDenied ?? false) ||
        (res[Permission.bluetoothScan]?.isPermanentlyDenied ?? false);
    if (btDenied) {
      setState(() => _status =
          'Izin Bluetooth ditolak. Izinkan di Pengaturan aplikasi lalu buka halaman ini lagi.');
    }
    await _loadBonded();
    if (!mounted || btDenied) return;
    _startScan();
  }

  Future<void> _loadBonded() async {
    try {
      final list = await _bt.bondedDevices;
      if (!mounted) return;
      setState(() {
        _bonded
          ..clear()
          ..addEntries((list ?? []).map((d) => MapEntry(d.address, d)));
      });
    } catch (e) {
      // Biasanya Bluetooth HP sedang mati atau izin belum diberikan.
      if (mounted) {
        setState(() => _status =
            'Gagal membaca perangkat terpasang (pastikan Bluetooth HP menyala): $e');
      }
    }
  }

  void _startScan() {
    if (_scanning || !mounted) return;
    try {
      _scanSub?.cancel();
      _scanSub = _bt.scanResults.listen((d) {
        if (mounted) setState(() => _found[d.address] = d);
      });
      _bt.startScan();
      setState(() {
        _scanning = true;
        _status = '';
      });
      _scanTimer?.cancel();
      _scanTimer = Timer(const Duration(seconds: 15), _stopScan);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _status = 'Gagal memindai Bluetooth (pastikan Bluetooth menyala): $e';
      });
    }
  }

  void _stopScan({bool update = true}) {
    _scanTimer?.cancel();
    _scanSub?.cancel();
    _scanSub = null;
    try {
      _bt.stopScan();
    } catch (_) {}
    if (update && mounted && _scanning) setState(() => _scanning = false);
  }

  List<BluetoothDevice> get _devices {
    final all = <String, BluetoothDevice>{..._found, ..._bonded};
    final l = all.values.toList();
    l.sort((a, b) {
      final x = _likelyElm(a.name) ? 0 : 1, y = _likelyElm(b.name) ? 0 : 1;
      if (x != y) return x.compareTo(y);
      return (a.name ?? '').compareTo(b.name ?? '');
    });
    return l;
  }

  Future<void> _connect(BluetoothDevice d) async {
    _stopScan();
    final nav = Navigator.of(context);
    nav.pop(); // kembali ke Beranda; progres tampil di sana
    await AppState.conn
        .connect(d.address, d.name ?? d.address, Settings.I.protocol);
  }

  @override
  Widget build(BuildContext context) {
    final devices = _devices;
    return Scaffold(
      appBar: AppBar(title: const Text('Hubungkan Adapter')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: DropdownButtonFormField<String>(
            value: Settings.I.protocol,
            decoration: const InputDecoration(
                labelText: 'Protokol OBD-II (ATSP)', border: OutlineInputBorder()),
            items: Protocols.atsp.entries
                .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) => Settings.I.setProtocol(v ?? '0'),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
              'Pasangkan ELM327 di pengaturan Bluetooth HP lebih dulu (PIN 1234/0000), '
              'colokkan ke kendaraan, nyalakan kunci kontak.',
              style: TextStyle(color: Dk.muted)),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _scanning ? _stopScan : _startScan,
              icon: Icon(_scanning ? Icons.stop : Icons.bluetooth_searching),
              label: Text(_scanning ? 'Berhenti memindai' : 'Pindai Bluetooth'),
            ),
          ),
        ),
        if (_scanning) const LinearProgressIndicator(),
        if (_status.isNotEmpty)
          Padding(padding: const EdgeInsets.all(12), child: Text(_status)),
        Expanded(
          child: devices.isEmpty
              ? const Center(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Belum ada perangkat. Nyalakan Bluetooth lalu pindai.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Dk.muted))))
              : ListView(children: [
                  for (final d in devices)
                    ListTile(
                      leading: Icon(_bonded.containsKey(d.address)
                          ? Icons.bluetooth_connected
                          : Icons.bluetooth),
                      title: Text(d.name ?? 'Tanpa nama'),
                      subtitle: Text(
                          '${d.address} · ${_bonded.containsKey(d.address) ? 'terpasang' : 'belum dipasangkan'}'),
                      trailing: _likelyElm(d.name) ? const Text('ELM327?') : null,
                      onTap: () => _connect(d),
                    ),
                ]),
        ),
      ]),
    );
  }
}
