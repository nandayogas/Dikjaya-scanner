/// Hasil klasifikasi balasan adapter ELM327.
/// Balasan kosong, timeout, NO DATA, dsb. TIDAK PERNAH dianggap sukses.
enum ElmResultKind {
  data,
  ok,
  noData,
  unableToConnect,
  busError,
  adapterError,
  empty,
  timeout,
  disconnected,
}

class ElmResponse {
  const ElmResponse(this.command, this.raw, this.lines, this.kind);

  final String command;
  final String raw;
  final List<String> lines;
  final ElmResultKind kind;

  bool get isData => kind == ElmResultKind.data || kind == ElmResultKind.ok;

  String get text => lines.join(' | ');

  /// Penjelasan jujur untuk kegagalan. Null bila respons berisi data.
  String? get failureText {
    switch (kind) {
      case ElmResultKind.data:
      case ElmResultKind.ok:
        return null;
      case ElmResultKind.noData:
        return 'ECU tidak memberi jawaban (NO DATA).';
      case ElmResultKind.unableToConnect:
        return 'Adapter tidak bisa terhubung ke ECU (UNABLE TO CONNECT): '
            'cek kunci kontak, kabel/konektor, dan pilihan protokol.';
      case ElmResultKind.busError:
        return 'Error bus komunikasi: $text';
      case ElmResultKind.adapterError:
        return 'Adapter melaporkan error: $text';
      case ElmResultKind.empty:
        return 'Adapter membalas kosong.';
      case ElmResultKind.timeout:
        return 'Timeout: tidak ada balasan dari adapter.';
      case ElmResultKind.disconnected:
        return 'Koneksi Bluetooth terputus.';
    }
  }

  static ElmResultKind classify(List<String> lines) {
    if (lines.isEmpty) return ElmResultKind.empty;
    final j = lines.join(' ').toUpperCase();
    if (j.contains('NO DATA')) return ElmResultKind.noData;
    if (j.contains('UNABLE TO CONNECT')) return ElmResultKind.unableToConnect;
    if ((j.contains('BUS INIT') && j.contains('ERROR')) ||
        j.contains('BUS ERROR') ||
        j.contains('BUS BUSY') ||
        j.contains('CAN ERROR') ||
        j.contains('FB ERROR') ||
        j.contains('LV RESET')) {
      return ElmResultKind.busError;
    }
    if (j.contains('DATA ERROR') ||
        j.contains('BUFFER FULL') ||
        j.contains('STOPPED') ||
        j.contains('ACT ALERT') ||
        lines.last.trim() == '?') {
      return ElmResultKind.adapterError;
    }
    if (j.trim() == 'OK') return ElmResultKind.ok;
    return ElmResultKind.data;
  }
}
