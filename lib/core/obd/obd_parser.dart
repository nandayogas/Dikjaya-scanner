/// Parser balasan OBD-II dari ELM327 (ATH0, ATS0).
class ObdMessages {
  static final _idx = RegExp(r'^([0-9A-F]):\s*(.*)$');
  static final _hdr = RegExp(r'^[0-9A-F]{3}$');

  static List<int>? _bytes(String s) {
    final c = s.replaceAll(RegExp(r'\s'), '');
    if (c.isEmpty || c.length.isOdd || !RegExp(r'^[0-9A-F]+$').hasMatch(c)) {
      return null;
    }
    return [
      for (var i = 0; i < c.length; i += 2) int.parse(c.substring(i, i + 2), radix: 16)
    ];
  }

  /// Ubah baris balasan menjadi daftar pesan (satu per ECU).
  /// Mendukung multi-frame CAN: baris "0xx" lalu "0: .." "1: ..".
  static List<List<int>> parse(List<String> lines) {
    final msgs = <List<int>>[];
    final expected = <int, int>{};
    List<int>? cur;
    for (final raw in lines) {
      final l = raw.trim().toUpperCase();
      if (l.isEmpty) continue;
      if (_hdr.hasMatch(l)) {
        cur = <int>[];
        msgs.add(cur);
        expected[msgs.length - 1] = int.parse(l, radix: 16);
        continue;
      }
      final m = _idx.firstMatch(l);
      if (m != null) {
        final b = _bytes(m.group(2)!);
        if (b == null) continue;
        if (cur == null) {
          cur = <int>[];
          msgs.add(cur);
        }
        cur.addAll(b);
        continue;
      }
      final b = _bytes(l);
      if (b == null) continue; // bukan data hex (mis. "BUS INIT: OK")
      cur = null;
      msgs.add(b);
    }
    for (final e in expected.entries) {
      final m = msgs[e.key];
      if (m.length > e.value) msgs[e.key] = m.sublist(0, e.value);
    }
    return msgs;
  }

  /// Respons positif: byte pertama = mode + 0x40 (dan PID bila ada).
  static List<int>? positive(List<List<int>> msgs, int mode, [int? pid]) {
    for (final m in msgs) {
      if (m.isEmpty || m[0] != mode + 0x40) continue;
      if (pid != null && (m.length < 2 || m[1] != pid)) continue;
      return m;
    }
    return null;
  }

  static List<List<int>> allPositive(List<List<int>> msgs, int mode) =>
      msgs.where((m) => m.isNotEmpty && m[0] == mode + 0x40).toList();

  /// Respons negatif 7F <mode> <NRC>. Mengembalikan NRC atau null.
  static int? negative(List<List<int>> msgs, int mode) {
    for (final m in msgs) {
      if (m.length >= 3 && m[0] == 0x7F && m[1] == mode) return m[2];
    }
    return null;
  }

  static String nrcText(int nrc) {
    const t = {
      0x10: 'ditolak (general reject)',
      0x11: 'layanan tidak didukung',
      0x12: 'sub-fungsi tidak didukung',
      0x13: 'panjang/format pesan salah',
      0x21: 'ECU sibuk, coba lagi',
      0x22: 'kondisi belum sesuai (mis. mesin harus mati)',
      0x31: 'di luar jangkauan',
      0x78: 'respons tertunda',
    };
    return t[nrc] ??
        'kode 0x${nrc.toRadixString(16).toUpperCase().padLeft(2, '0')}';
  }

  /// Decode pasangan byte DTC (SAE J2012/J1979) -> "P0133".
  static List<String> decodeDtcs(List<int> b) {
    const letters = 'PCBU';
    final out = <String>[];
    for (var i = 0; i + 1 < b.length; i += 2) {
      final a = b[i], c = b[i + 1];
      if (a == 0 && c == 0) continue; // padding
      out.add('${letters[a >> 6]}${(a >> 4) & 3}'
              '${(a & 0xF).toRadixString(16)}'
              '${c.toRadixString(16).padLeft(2, '0')}'
          .toUpperCase());
    }
    return out;
  }
}
