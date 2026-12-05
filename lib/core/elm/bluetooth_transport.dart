import 'dart:typed_data';
import 'package:flutter_blue_classic/flutter_blue_classic.dart';
import 'elm_transport.dart';

/// Transport nyata lewat Bluetooth klasik (SPP).
class BluetoothClassicTransport implements ElmTransport {
  BluetoothClassicTransport(this._conn);
  final BluetoothConnection _conn;

  @override
  Stream<List<int>> get input =>
      _conn.input ?? const Stream<List<int>>.empty();

  @override
  void write(List<int> data) => _conn.output.add(Uint8List.fromList(data));

  @override
  Future<void> close() async {
    try {
      (_conn as dynamic).close();
    } catch (_) {}
  }
}
