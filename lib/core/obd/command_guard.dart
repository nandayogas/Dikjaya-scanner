/// Penjaga perintah dari Terminal. Perintah yang mengubah/menghapus data ECU
/// hanya boleh lewat alur terverifikasi di aplikasi, bukan ketikan bebas.
class CommandGuard {
  static const _allowedModes = {0x01, 0x02, 0x03, 0x07, 0x09, 0x0A};

  /// Mengembalikan pesan penolakan, atau null bila boleh dikirim.
  static String? check(String input) {
    final c = input.replaceAll(RegExp(r'\s'), '').toUpperCase();
    if (c.isEmpty) return 'Perintah kosong.';
    if (c.startsWith('AT')) {
      if (c.startsWith('ATPP')) {
        return 'ATPP (parameter terprogram adapter) diblokir: bisa merusak konfigurasi adapter.';
      }
      return null;
    }
    if (!RegExp(r'^[0-9A-F]+$').hasMatch(c) || c.length.isOdd) {
      return 'Format tidak dikenal. Gunakan perintah AT atau hex OBD (mis. 0100).';
    }
    final mode = int.parse(c.substring(0, 2), radix: 16);
    if (!_allowedModes.contains(mode)) {
      return 'Mode ${c.substring(0, 2)} diblokir dari Terminal. Penghapusan DTC '
          'hanya lewat tombol Hapus Kode (konfirmasi + verifikasi ECU).';
    }
    return null;
  }
}
