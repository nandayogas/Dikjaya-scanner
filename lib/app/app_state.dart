import 'package:flutter/foundation.dart';
import 'package:flutter_blue_classic/flutter_blue_classic.dart';
import '../core/elm/bluetooth_transport.dart';
import '../core/elm/elm_adapter.dart';
import '../core/obd/models.dart';
import '../core/obd/obd2_driver.dart';
import '../data/stores.dart';
import 'live_data.dart';

/// Pengendali koneksi: Bluetooth -> adapter -> ECU, dengan status jujur.
class ConnectionController extends ChangeNotifier {
  ElmAdapter? adapter;
  Obd2Driver? driver;
  LiveDataController? live;
  ScanSnapshot? lastScan;
  String? deviceName;
  String? address;
  String message = '';
  bool busy = false;

  EcuLinkStatus get status =>
      adapter?.status.value ?? EcuLinkStatus.disconnected;
  bool get ecuReady => status == EcuLinkStatus.ecuEstablished;

  void setLastScan(ScanSnapshot s) {
    lastScan = s;
    notifyListeners();
  }

  Future<void> connect(String addr, String name, String protocol) async {
    if (busy) return;
    busy = true;
    message = 'Menyambung Bluetooth ke $name…';
    notifyListeners();
    await _drop();
    try {
      final conn = await FlutterBlueClassic()
          .connect(addr)
          .timeout(const Duration(seconds: 25));
      if (conn == null) throw 'Bluetooth gagal tersambung';
      final a = ElmAdapter(BluetoothClassicTransport(conn));
      adapter = a;
      address = addr;
      deviceName = name;
      a.status.addListener(_onStatus);
      message = 'Memeriksa respons adapter (ATZ)…';
      notifyListeners();
      final ok = await a.initialize(protocol);
      if (!ok) {
        message = 'Bluetooth tersambung, tetapi adapter TIDAK menjawab '
            'sebagai ELM327. Periksa adapter, lalu coba lagi.';
      } else {
        await _checkEcu();
      }
    } catch (e) {
      message = 'Gagal: $e';
      await _drop();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> checkEcu() async {
    if (busy || adapter == null || adapter!.closed) return;
    busy = true;
    notifyListeners();
    try {
      await _checkEcu();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _checkEcu() async {
    final a = adapter!;
    message = 'Memeriksa komunikasi ECU (0100). Pencarian protokol bisa '
        'memakan waktu hingga ±15 detik…';
    notifyListeners();
    final d = Obd2Driver(a);
    driver = d;
    final res = await d.establishEcu();
    message = res.message;
    live?.stop();
    live = res.ok ? LiveDataController(d, () => Settings.I.intervalMs) : null;
  }

  void _onStatus() {
    if (status == EcuLinkStatus.disconnected && !busy) {
      live?.stop();
      message = 'Koneksi terputus. Gunakan Sambung Ulang.';
    }
    notifyListeners();
  }

  /// Sambung ulang ke perangkat terakhir (maks. 2 percobaan).
  Future<void> reconnect() async {
    final addr = address, name = deviceName;
    if (addr == null || name == null) return;
    for (var i = 1; i <= 2; i++) {
      await connect(addr, name, Settings.I.protocol);
      // Berhasil bila Bluetooth sudah tersambung (adapter ada), termasuk kasus
      // adapter belum menjawab ATZ: itu sudah ditampilkan ke pengguna.
      if (adapter != null) return;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  Future<void> _drop() async {
    live?.stop();
    live = null;
    driver = null;
    final a = adapter;
    adapter = null;
    if (a != null) {
      a.status.removeListener(_onStatus);
      await a.close();
    }
  }

  Future<void> disconnect() async {
    await _drop();
    message = 'Terputus.';
    notifyListeners();
  }
}

class AppState {
  static final ConnectionController conn = ConnectionController();
}
