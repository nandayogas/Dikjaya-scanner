/// Database referensi DTC (lokal, hanya bacaan).
/// Ini KAMUS, bukan hasil pemindaian. Tidak pernah ditampilkan sebagai
/// kerusakan kendaraan; hanya dipakai untuk menerjemahkan kode yang
/// benar-benar dilaporkan ECU.
class DtcInfo {
  const DtcInfo(this.code, this.description, this.source, this.validity);
  final String code;
  final String? description;
  final String source;
  final String validity;
  bool get known => description != null;
}

class DtcReference {
  static const _src = 'SAE J2012 / ISO 15031-6 (definisi generik, ringkasan '
      'Bahasa Indonesia oleh pengembang)';

  static const _generic = <String, String>{
    'P0100': 'Sirkuit sensor aliran massa udara (MAF) bermasalah',
    'P0101': 'Sensor MAF di luar rentang/kinerja',
    'P0102': 'Sinyal sensor MAF rendah',
    'P0103': 'Sinyal sensor MAF tinggi',
    'P0105': 'Sirkuit sensor tekanan manifold/barometrik (MAP) bermasalah',
    'P0106': 'Sensor MAP di luar rentang/kinerja',
    'P0107': 'Sinyal sensor MAP rendah',
    'P0108': 'Sinyal sensor MAP tinggi',
    'P0110': 'Sirkuit sensor suhu udara masuk (IAT) bermasalah',
    'P0112': 'Sinyal sensor IAT rendah',
    'P0113': 'Sinyal sensor IAT tinggi',
    'P0115': 'Sirkuit sensor suhu coolant (ECT) bermasalah',
    'P0117': 'Sinyal sensor ECT rendah',
    'P0118': 'Sinyal sensor ECT tinggi',
    'P0120': 'Sirkuit sensor posisi throttle/pedal A bermasalah',
    'P0122': 'Sinyal sensor posisi throttle A rendah',
    'P0123': 'Sinyal sensor posisi throttle A tinggi',
    'P0125': 'Suhu coolant belum cukup untuk kontrol closed loop',
    'P0130': 'Sirkuit sensor O2 bank 1 sensor 1 bermasalah',
    'P0131': 'Sinyal sensor O2 bank 1 sensor 1 rendah',
    'P0132': 'Sinyal sensor O2 bank 1 sensor 1 tinggi',
    'P0133': 'Respons sensor O2 bank 1 sensor 1 lambat',
    'P0134': 'Tidak ada aktivitas sensor O2 bank 1 sensor 1',
    'P0135': 'Sirkuit pemanas sensor O2 bank 1 sensor 1 bermasalah',
    'P0171': 'Campuran terlalu kurus (bank 1)',
    'P0172': 'Campuran terlalu kaya (bank 1)',
    'P0174': 'Campuran terlalu kurus (bank 2)',
    'P0175': 'Campuran terlalu kaya (bank 2)',
    'P0201': 'Sirkuit injektor silinder 1 bermasalah',
    'P0202': 'Sirkuit injektor silinder 2 bermasalah',
    'P0203': 'Sirkuit injektor silinder 3 bermasalah',
    'P0204': 'Sirkuit injektor silinder 4 bermasalah',
    'P0300': 'Misfire acak/ganda terdeteksi',
    'P0301': 'Misfire silinder 1 terdeteksi',
    'P0302': 'Misfire silinder 2 terdeteksi',
    'P0303': 'Misfire silinder 3 terdeteksi',
    'P0304': 'Misfire silinder 4 terdeteksi',
    'P0335': 'Sirkuit sensor posisi crankshaft A bermasalah',
    'P0336': 'Sensor posisi crankshaft A di luar rentang/kinerja',
    'P0340': 'Sirkuit sensor posisi camshaft A bermasalah',
    'P0420': 'Efisiensi katalis di bawah ambang (bank 1)',
    'P0440': 'Sistem EVAP bermasalah',
    'P0441': 'Aliran purge EVAP tidak tepat',
    'P0442': 'Kebocoran kecil sistem EVAP terdeteksi',
    'P0455': 'Kebocoran besar sistem EVAP terdeteksi',
    'P0500': 'Sensor kecepatan kendaraan (VSS) bermasalah',
    'P0505': 'Sistem kontrol idle bermasalah',
    'P0506': 'RPM idle lebih rendah dari yang diharapkan',
    'P0507': 'RPM idle lebih tinggi dari yang diharapkan',
    'P0560': 'Tegangan sistem bermasalah',
    'P0562': 'Tegangan sistem rendah',
    'P0563': 'Tegangan sistem tinggi',
    'P0601': 'Kesalahan checksum memori internal modul kontrol',
    'P0606': 'Kesalahan prosesor modul kontrol',
    'U0100': 'Komunikasi dengan ECM/PCM A terputus',
  };

  static DtcInfo lookup(String code) {
    final c = code.toUpperCase();
    final d = _generic[c];
    if (d != null) {
      return DtcInfo(c, d, _src,
          'Generik: definisi berlaku untuk semua kendaraan OBD-II. Penyebab '
          'sebenarnya tetap perlu dipastikan lewat manual servis kendaraan.');
    }
    final manufacturer = c.startsWith('P1') ||
        c.startsWith('P3') ||
        c.startsWith('B1') ||
        c.startsWith('C1') ||
        c.startsWith('U1');
    return DtcInfo(
        c,
        null,
        'Tidak ada di database referensi',
        manufacturer
            ? 'Kode spesifik pabrikan: artinya berbeda tiap merek. Lihat manual '
                'servis kendaraan; aplikasi tidak menebak.'
            : 'Kode generik/lainnya yang belum dimasukkan ke database referensi '
                'aplikasi. Deskripsi tidak ditampilkan agar tidak menebak.');
  }
}
