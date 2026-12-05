/// Registri protokol. Hanya yang bisa divalidasi yang ditandai tersedia.
class ProtocolInfo {
  const ProtocolInfo(this.name, this.available, this.note);
  final String name;
  final bool available;
  final String note;
}

class Protocols {
  static const list = <ProtocolInfo>[
    ProtocolInfo('OBD-II standar (SAE J1979)', true,
        'Diimplementasikan: DTC Mode 03/07/0A, Freeze Frame, Live Data, Clear DTC Mode 04. '
        'Hanya berfungsi bila ECU motor/mobil memang OBD-II.'),
    ProtocolInfo('Honda PGM-FI', false,
        'Belum diimplementasikan. Protokol diagnostik proprietari belum terdokumentasi '
        'dan belum divalidasi pada kendaraan nyata.'),
    ProtocolInfo('Yamaha FI', false,
        'Belum diimplementasikan. Protokol proprietari belum divalidasi.'),
    ProtocolInfo('Kawasaki FI', false,
        'Belum diimplementasikan. Protokol proprietari belum divalidasi.'),
  ];

  /// Pilihan perintah ATSP untuk OBD-II (bukan klaim kompatibilitas motor).
  static const atsp = <String, String>{
    '0': 'Otomatis',
    '3': 'ISO 9141-2',
    '4': 'ISO 14230-4 KWP (5 baud)',
    '5': 'ISO 14230-4 KWP (fast init)',
    '6': 'ISO 15765-4 CAN 11bit 500k',
  };
}
