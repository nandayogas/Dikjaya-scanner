enum DtcCategory {
  stored(0x03, 'Tersimpan / confirmed (Mode 03)'),
  pending(0x07, 'Pending (Mode 07)'),
  permanent(0x0A, 'Permanen (Mode 0A)');

  const DtcCategory(this.mode, this.label);
  final int mode;
  final String label;
}

enum DtcReadStatus { found, none, noResponse, unsupported, error }

class DtcReadResult {
  DtcReadResult(this.category, this.status,
      {this.codes = const [], this.message = '', this.raw = '', DateTime? time})
      : time = time ?? DateTime.now();

  final DtcCategory category;
  final DtcReadStatus status;
  final List<String> codes;
  final String message;
  final String raw;
  final DateTime time;

  Map<String, dynamic> toJson() => {
        'c': category.name,
        's': status.name,
        'codes': codes,
        'm': message,
        'raw': raw,
        't': time.toIso8601String(),
      };

  factory DtcReadResult.fromJson(Map<String, dynamic> j) => DtcReadResult(
        DtcCategory.values.byName(j['c'] as String),
        DtcReadStatus.values.byName(j['s'] as String),
        codes: (j['codes'] as List).cast<String>(),
        message: (j['m'] ?? '') as String,
        raw: (j['raw'] ?? '') as String,
        time: DateTime.parse(j['t'] as String),
      );
}

/// Hasil satu sesi pemindaian DTC dari ECU nyata.
class ScanSnapshot {
  ScanSnapshot({
    required this.time,
    required this.device,
    required this.protocol,
    required this.results,
    this.milOn,
    this.dtcCount,
  });

  final DateTime time;
  final String device;
  final String protocol;
  final bool? milOn; // dari Mode 01 PID 01
  final int? dtcCount; // jumlah DTC menurut ECU (Mode 01 PID 01)
  final Map<DtcCategory, DtcReadResult> results;

  Set<String> get allCodes =>
      results.values.expand((r) => r.codes).toSet();

  Map<String, dynamic> toJson() => {
        't': time.toIso8601String(),
        'device': device,
        'protocol': protocol,
        'mil': milOn,
        'count': dtcCount,
        'results': results.values.map((e) => e.toJson()).toList(),
      };

  factory ScanSnapshot.fromJson(Map<String, dynamic> j) {
    final list = (j['results'] as List)
        .map((e) => DtcReadResult.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return ScanSnapshot(
      time: DateTime.parse(j['t'] as String),
      device: (j['device'] ?? '-') as String,
      protocol: (j['protocol'] ?? '-') as String,
      milOn: j['mil'] as bool?,
      dtcCount: j['count'] as int?,
      results: {for (final r in list) r.category: r},
    );
  }
}

class MonitorStatus {
  const MonitorStatus(this.milOn, this.dtcCount);
  final bool milOn;
  final int dtcCount;
}

class EstablishResult {
  const EstablishResult(this.ok, this.message);
  final bool ok;
  final String message;
}

class ClearResult {
  const ClearResult({
    required this.ack,
    required this.verified,
    required this.message,
    this.raw = '',
    this.rescan,
  });

  /// ECU membalas positif (0x44) terhadap Mode 04.
  final bool ack;

  /// ECU ack DAN pemindaian ulang menunjukkan tidak ada kode tersimpan.
  final bool verified;
  final String message;
  final String raw;
  final ScanSnapshot? rescan;
}

enum PidStatus { idle, valid, unsupported, noData, timeout, invalid, disconnected }

class PidReading {
  PidReading(this.status, {this.number, this.text, this.detail, DateTime? time})
      : time = time ?? DateTime.now();
  final PidStatus status;
  final double? number;
  final String? text;
  final String? detail;
  final DateTime time;
  bool get isValid => status == PidStatus.valid;
}

class FreezeFrameResult {
  const FreezeFrameResult(this.available, this.message,
      {this.dtc, this.values = const []});
  final bool available;
  final String message;
  final String? dtc;
  final List<MapEntry<String, String>> values;
}
