/// Definisi PID OBD-II Mode 01 (SAE J1979). Rumus mengikuti standar.
class PidDef {
  const PidDef(this.id, this.name, this.unit, this.minBytes, this.decode,
      {this.gaugeMin = 0,
      this.gaugeMax = 100,
      this.decimals = 0,
      this.describe});

  final int id;
  final String name;
  final String unit;
  final int minBytes;
  final double Function(List<int> d) decode;
  final String? Function(List<int> d)? describe;
  final double gaugeMin;
  final double gaugeMax;
  final int decimals;

  String get hex => id.toRadixString(16).padLeft(2, '0').toUpperCase();
}

String fuelSystemStatusText(int a) {
  switch (a) {
    case 0:
      return 'Tidak dilaporkan';
    case 0x01:
      return 'Open loop (suhu mesin belum cukup)';
    case 0x02:
      return 'Closed loop (umpan balik sensor O2)';
    case 0x04:
      return 'Open loop (beban / fuel cut deselerasi)';
    case 0x08:
      return 'Open loop (kegagalan sistem)';
    case 0x10:
      return 'Closed loop (kegagalan umpan balik O2)';
    default:
      return 'Nilai tidak dikenal 0x${a.toRadixString(16).toUpperCase()}';
  }
}

class Pids {
  static final rpm = PidDef(
      0x0C, 'Engine RPM', 'rpm', 2, (d) => (d[0] * 256 + d[1]) / 4,
      gaugeMax: 8000);
  static final ect = PidDef(
      0x05, 'Engine Coolant Temp', '°C', 1, (d) => d[0] - 40.0,
      gaugeMin: -40, gaugeMax: 140);
  static final iat = PidDef(
      0x0F, 'Intake Air Temp', '°C', 1, (d) => d[0] - 40.0,
      gaugeMin: -40, gaugeMax: 100);
  static final tps = PidDef(
      0x11, 'Throttle Position', '%', 1, (d) => d[0] * 100 / 255,
      decimals: 1);
  static final map = PidDef(
      0x0B, 'Manifold Abs. Pressure', 'kPa', 1, (d) => d[0].toDouble(),
      gaugeMax: 255);
  static final speed = PidDef(
      0x0D, 'Vehicle Speed', 'km/h', 1, (d) => d[0].toDouble(),
      gaugeMax: 255);
  static final load = PidDef(
      0x04, 'Engine Load', '%', 1, (d) => d[0] * 100 / 255,
      decimals: 1);
  static final fuelStatus = PidDef(
      0x03, 'Fuel System Status', '', 1, (d) => d[0].toDouble(),
      describe: (d) => fuelSystemStatusText(d[0]));
  static final timing = PidDef(
      0x0E, 'Ignition Timing', '° BTDC', 1, (d) => d[0] / 2 - 64,
      gaugeMin: -64, gaugeMax: 64, decimals: 1);
  static final stft = PidDef(
      0x06, 'Short Term Fuel Trim B1', '%', 1, (d) => d[0] * 100 / 128 - 100,
      gaugeMin: -100, gaugeMax: 100, decimals: 1);
  static final ltft = PidDef(
      0x07, 'Long Term Fuel Trim B1', '%', 1, (d) => d[0] * 100 / 128 - 100,
      gaugeMin: -100, gaugeMax: 100, decimals: 1);
  static final o2 = PidDef(
      0x14, 'Oxygen Sensor B1S1', 'V', 1, (d) => d[0] / 200,
      gaugeMax: 1.275, decimals: 3);
  static final moduleVolt = PidDef(
      0x42, 'Control Module Voltage', 'V', 2, (d) => (d[0] * 256 + d[1]) / 1000,
      gaugeMin: 8, gaugeMax: 16, decimals: 2);

  /// Tegangan yang diukur ADAPTER (ATRV), bukan PID ECU.
  static final battery = PidDef(
      0x1000, 'Battery Voltage (adapter)', 'V', 0, (d) => 0,
      gaugeMin: 8, gaugeMax: 16, decimals: 1);

  /// Parameter yang di-poll dari ECU (hanya yang dilaporkan didukung).
  static final live = <PidDef>[
    rpm, ect, iat, tps, map, speed, load, fuelStatus,
    timing, stft, ltft, o2, moduleVolt,
  ];

  /// PID untuk Freeze Frame (Mode 02).
  static final freeze = <PidDef>[
    rpm, ect, iat, tps, map, speed, load, fuelStatus, stft, ltft,
  ];
}
