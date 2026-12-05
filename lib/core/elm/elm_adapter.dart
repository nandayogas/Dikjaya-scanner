import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'elm_response.dart';
import 'elm_transport.dart';

/// Empat tingkat status yang sengaja dipisahkan.
enum EcuLinkStatus {
  disconnected,
  bluetoothConnected,
  adapterResponding,
  ecuEstablished,
  ecuNotResponding,
}

enum LogKind { tx, rx, info, error, timeout }

class LogEntry {
  LogEntry(this.kind, this.text) : time = DateTime.now();
  final LogKind kind;
  final String text;
  final DateTime time;
}

/// Komunikasi serial dengan ELM327: antrean perintah (satu per satu),
/// timeout, retry terkontrol, klasifikasi balasan, dan log nyata.
class ElmAdapter {
  ElmAdapter(this._transport) {
    _sub = _transport.input.listen(
      _onData,
      onDone: _handleClosed,
      onError: (Object e) {
        _log(LogKind.error, 'Error Bluetooth: $e');
        _handleClosed();
      },
    );
    _log(LogKind.info, 'Bluetooth tersambung');
  }

  final ElmTransport _transport;
  StreamSubscription<List<int>>? _sub;
  final StringBuffer _buf = StringBuffer();
  Completer<String>? _pending;
  Future<void> _tail = Future<void>.value();
  bool _closed = false;
  // true bila perintah sebelumnya timeout tanpa tanda '>'. Balasan terlambatnya
  // masih bisa datang dan TIDAK boleh dianggap jawaban perintah berikutnya.
  bool _stale = false;
  Completer<void>? _drainWaiter;

  final ValueNotifier<EcuLinkStatus> status =
      ValueNotifier<EcuLinkStatus>(EcuLinkStatus.bluetoothConnected);

  static const int maxLogs = 1500;
  final List<LogEntry> logs = [];
  final StreamController<LogEntry> _logCtl =
      StreamController<LogEntry>.broadcast();
  Stream<LogEntry> get logStream => _logCtl.stream;

  String? adapterId; // balasan ATZ
  String? protocolNumber; // hasil ATDPN (1-9, A-C)
  String? protocolName; // hasil ATDP

  bool get closed => _closed;

  /// true bila protokol berbasis CAN (ISO 15765). null = belum diketahui.
  bool? get isCan {
    final n = protocolNumber;
    if (n == null) return null;
    return '6789ABC'.contains(n.toUpperCase());
  }

  void setStatus(EcuLinkStatus s) {
    if (_closed && s != EcuLinkStatus.disconnected) return;
    if (status.value != s) status.value = s;
  }

  void log(LogKind k, String t) => _log(k, t);

  void _log(LogKind kind, String text) {
    final e = LogEntry(kind, text);
    logs.add(e);
    if (logs.length > maxLogs) logs.removeRange(0, logs.length - maxLogs);
    if (!_logCtl.isClosed) _logCtl.add(e);
  }

  void _onData(List<int> data) {
    _buf.write(utf8.decode(data, allowMalformed: true));
    final s = _buf.toString();
    final idx = s.indexOf('>');
    if (idx < 0) return;
    _buf.clear();
    if (_stale) {
      _stale = false;
      _log(LogKind.info, 'Balasan terlambat dari perintah sebelumnya dibuang');
      final w = _drainWaiter;
      if (w != null && !w.isCompleted) w.complete();
      return;
    }
    final c = _pending;
    if (c != null && !c.isCompleted) {
      c.complete(s.substring(0, idx));
    } else {
      _log(LogKind.info, 'Data yang tidak diminta diabaikan');
    }
  }

  void _handleClosed() {
    if (_closed) return;
    _closed = true;
    _log(LogKind.error, 'Koneksi Bluetooth terputus');
    final c = _pending;
    if (c != null && !c.isCompleted) c.completeError(StateError('closed'));
    final w = _drainWaiter;
    if (w != null && !w.isCompleted) w.complete();
    status.value = EcuLinkStatus.disconnected;
  }

  /// Kirim satu perintah. Perintah diantre agar tidak pernah tumpang tindih.
  /// [retries] hanya mengulang bila timeout/kosong/error adapter
  /// (jangan dipakai untuk perintah yang mengubah keadaan ECU).
  Future<ElmResponse> send(String cmd,
      {Duration timeout = const Duration(seconds: 5), int retries = 0}) {
    final done = Completer<ElmResponse>();
    _tail = _tail.then((_) async {
      try {
        done.complete(await _sendNow(cmd, timeout, retries));
      } catch (e) {
        done.complete(
            ElmResponse(cmd, '', const [], ElmResultKind.disconnected));
      }
    });
    return done.future;
  }

  Future<ElmResponse> _sendNow(String cmd, Duration timeout, int retries) async {
    late ElmResponse r;
    for (var i = 0; i <= retries; i++) {
      if (_closed) {
        return ElmResponse(cmd, '', const [], ElmResultKind.disconnected);
      }
      if (i > 0) _log(LogKind.info, 'Ulangi ($i/$retries): $cmd');
      r = await _once(cmd, timeout);
      final retryable = r.kind == ElmResultKind.timeout ||
          r.kind == ElmResultKind.empty ||
          r.kind == ElmResultKind.adapterError;
      if (!retryable) break;
    }
    return r;
  }

  Future<ElmResponse> _once(String cmd, Duration timeout) async {
    if (_stale) {
      // Tunggu adapter menyelesaikan balasan lama (sampai '>') sebelum
      // perintah baru ditulis, supaya balasan lama tidak dibaca sebagai jawaban.
      _log(LogKind.info, 'Menunggu adapter selesai menjawab perintah sebelumnya');
      final w = Completer<void>();
      _drainWaiter = w;
      try {
        await w.future.timeout(const Duration(milliseconds: 1500));
      } on TimeoutException {
        _log(LogKind.error, 'Adapter belum selesai menjawab; perintah dikirim tanpa menunggu');
        _stale = false;
      } finally {
        if (identical(_drainWaiter, w)) _drainWaiter = null;
      }
      if (_closed) {
        return ElmResponse(cmd, '', const [], ElmResultKind.disconnected);
      }
    }
    final c = Completer<String>();
    _pending = c;
    _buf.clear();
    _log(LogKind.tx, cmd);
    try {
      _transport.write(ascii.encode('$cmd\r'));
      final raw = await c.future.timeout(timeout);
      final lines = _clean(raw, cmd);
      final r = ElmResponse(cmd, raw, lines, ElmResponse.classify(lines));
      _log(r.isData ? LogKind.rx : LogKind.error,
          lines.isEmpty ? '(respons kosong)' : lines.join(' | '));
      return r;
    } on TimeoutException {
      _log(LogKind.timeout, 'Timeout ${timeout.inMilliseconds} ms: $cmd');
      _stale = true;
      await Future<void>.delayed(const Duration(milliseconds: 200));
      _buf.clear();
      return ElmResponse(cmd, '', const [], ElmResultKind.timeout);
    } on StateError {
      return ElmResponse(cmd, '', const [], ElmResultKind.disconnected);
    } catch (e) {
      _log(LogKind.error, 'Gagal mengirim: $e');
      _handleClosed();
      return ElmResponse(cmd, '', const [], ElmResultKind.disconnected);
    } finally {
      if (identical(_pending, c)) _pending = null;
    }
  }

  List<String> _clean(String raw, String cmd) {
    final echo = cmd.replaceAll(' ', '').toUpperCase();
    return raw
        .replaceAll('\r', '\n')
        .split('\n')
        .map((e) => e.trim())
        .where((e) {
      if (e.isEmpty) return false;
      final u = e.toUpperCase();
      if (u.startsWith('SEARCHING')) return false;
      if (u.replaceAll(' ', '') == echo) return false; // echo perintah
      return true;
    }).toList();
  }

  /// Inisialisasi adapter. Mengembalikan false bila adapter tidak menjawab
  /// dengan benar (status tetap "Bluetooth Connected" saja).
  Future<bool> initialize(String protocol,
      {Duration atzTimeout = const Duration(seconds: 8)}) async {
    final z = await send('ATZ', timeout: atzTimeout, retries: 1);
    final zt = z.text.toUpperCase();
    if (!z.isData || !(zt.contains('ELM') || zt.contains('OBD'))) {
      _log(LogKind.error, 'Adapter tidak menjawab ATZ dengan benar');
      return false;
    }
    adapterId = z.lines.last;
    setStatus(EcuLinkStatus.adapterResponding);
    for (final c in ['ATE0', 'ATL0', 'ATH0', 'ATS0', 'ATSP$protocol']) {
      final r = await send(c, timeout: const Duration(seconds: 3), retries: 1);
      if (!r.isData) {
        _log(LogKind.error, 'Perintah $c tidak diterima adapter');
        if (c.startsWith('ATSP')) return false;
      }
    }
    return true;
  }

  /// Baca protokol aktif (setelah ECU berhasil dihubungi).
  Future<void> readProtocol() async {
    final n = await send('ATDPN', timeout: const Duration(seconds: 3));
    if (n.isData && n.lines.isNotEmpty) {
      var s = n.lines.first.toUpperCase().trim();
      if (s.length > 1 && s.startsWith('A')) s = s.substring(1);
      protocolNumber = RegExp(r'^[1-9A-C]$').hasMatch(s) ? s : null;
    }
    final d = await send('ATDP', timeout: const Duration(seconds: 3));
    if (d.isData && d.lines.isNotEmpty) {
      protocolName = d.lines.first
          .replaceFirst(RegExp(r'^AUTO,\s*', caseSensitive: false), '');
    }
  }

  /// Tegangan yang diukur adapter di port OBD (ATRV). null bila tidak ada.
  Future<double?> readVoltage() async {
    final r = await send('ATRV', timeout: const Duration(seconds: 2));
    if (!r.isData) return null;
    final m = RegExp(r'(\d+(?:\.\d+)?)\s*V', caseSensitive: false)
        .firstMatch(r.text);
    return m == null ? null : double.tryParse(m.group(1)!);
  }

  Future<void> close() async {
    final wasClosed = _closed;
    _closed = true;
    final c = _pending;
    if (c != null && !c.isCompleted) c.completeError(StateError('closed'));
    final w = _drainWaiter;
    if (w != null && !w.isCompleted) w.complete();
    await _sub?.cancel();
    await _transport.close();
    if (!wasClosed) status.value = EcuLinkStatus.disconnected;
  }
}
