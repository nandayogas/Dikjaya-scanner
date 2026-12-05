import 'dart:async';
import 'dart:convert';
import 'package:dikjaya_scanner/core/elm/elm_transport.dart';

/// HANYA UNTUK PENGUJIAN OTOMATIS. Memutar balik balasan yang sudah
/// ditentukan di test. Tidak diimpor oleh kode produksi (lib/).
class ScriptedTransport implements ElmTransport {
  ScriptedTransport(this.script);

  /// perintah -> balasan (baris dipisah \r). null = tidak ada balasan (timeout).
  final Map<String, String?> script;
  final List<String> sent = [];
  void Function(String cmd)? onCommand;
  final StreamController<List<int>> _ctl = StreamController<List<int>>();

  @override
  Stream<List<int>> get input => _ctl.stream;

  @override
  void write(List<int> data) {
    final cmd = utf8.decode(data).trim();
    sent.add(cmd);
    onCommand?.call(cmd);
    final r = script[cmd];
    if (r == null) return;
    Timer(const Duration(milliseconds: 1), () {
      if (!_ctl.isClosed) _ctl.add(utf8.encode('$r\r\r>'));
    });
  }

  Future<void> drop() => _ctl.close();

  @override
  Future<void> close() async {
    if (!_ctl.isClosed) await _ctl.close();
  }
}
