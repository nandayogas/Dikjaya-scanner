import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/elm/elm_adapter.dart';
import '../core/obd/models.dart';
import '../core/obd/obd2_driver.dart';
import '../core/obd/pid_catalog.dart';

class Sample {
  Sample(this.t, this.v);
  final DateTime t;
  final double v;
}

/// Status satu parameter. Nilai kosong = N/A (tidak pernah diganti 0).
class ParamState {
  ParamState(this.def);
  final PidDef def;
  PidStatus status = PidStatus.idle;
  double? value;
  String? text;
  String? detail;
  DateTime? time;
  double? min, max;
  double _sum = 0;
  int count = 0;
  int tick = 0;
  final List<Sample> samples = [];

  double? get avg => count == 0 ? null : _sum / count;

  String get display {
    if (text != null) return text!;
    final v = value;
    return v == null ? 'N/A' : v.toStringAsFixed(def.decimals);
  }

  void apply(PidReading r) {
    status = r.status;
    detail = r.detail;
    if (r.isValid) {
      value = r.number;
      text = r.text;
      time = r.time;
      final v = r.number!;
      min = min == null || v < min! ? v : min;
      max = max == null || v > max! ? v : max;
      _sum += v;
      count++;
      tick++;
      samples.add(Sample(r.time, v));
      if (samples.length > 600) samples.removeAt(0);
    } else {
      value = null; // N/A, bukan 0
      text = null;
    }
  }

  void reset() {
    status = PidStatus.idle;
    value = null;
    text = null;
    detail = null;
    time = null;
    min = max = null;
    _sum = 0;
    count = 0;
    tick = 0;
    samples.clear();
  }
}

class LiveDataController extends ChangeNotifier {
  LiveDataController(this.driver, this.intervalMs) {
    for (final p in [...Pids.live, Pids.battery]) {
      params[p.id] = ParamState(p);
    }
  }

  final Obd2Driver driver;
  int Function() intervalMs;
  final Map<int, ParamState> params = {};
  bool running = false;
  String message = '';
  int cycles = 0;
  int _token = 0;

  /// Parameter yang benar-benar didukung ECU (plus tegangan dari adapter).
  List<ParamState> get available => [
        for (final p in Pids.live)
          if (driver.supportedPids.contains(p.id)) params[p.id]!,
      ];

  Future<void> start() async {
    if (running) return; // mencegah loop ganda
    running = true;
    final my = ++_token;
    message = '';
    notifyListeners();
    var failures = 0;
    while (running && my == _token) {
      final t0 = DateTime.now();
      var requests = 0;
      for (final p in Pids.live) {
        if (!running || my != _token) break;
        final st = params[p.id]!;
        if (!driver.supportedPids.contains(p.id)) {
          st.status = PidStatus.unsupported;
          st.value = null;
          continue;
        }
        final r = await driver.readPid(p);
        if (my != _token) break;
        requests++;
        st.apply(r);
        if (r.status == PidStatus.disconnected) {
          _halt('Koneksi terputus. Live Data dihentikan.');
          return;
        }
        failures = r.status == PidStatus.timeout ? failures + 1 : 0;
        if (failures >= 5) {
          driver.adapter.setStatus(EcuLinkStatus.ecuNotResponding);
          _halt('ECU tidak merespons (5 timeout berturut-turut). Live Data dihentikan.');
          return;
        }
        notifyListeners();
      }
      if (running && my == _token) {
        final v = await driver.adapter.readVoltage();
        final b = params[Pids.battery.id]!;
        b.apply(v == null
            ? PidReading(PidStatus.noData, detail: 'Adapter tidak melaporkan tegangan')
            : PidReading(PidStatus.valid, number: v));
        requests++;
      }
      if (requests == 0) {
        _halt('Tidak ada parameter yang dilaporkan didukung oleh ECU.');
        return;
      }
      cycles++;
      notifyListeners();
      final left = intervalMs() - DateTime.now().difference(t0).inMilliseconds;
      if (left > 0 && running && my == _token) {
        await Future<void>.delayed(Duration(milliseconds: left));
      }
    }
  }

  void _halt(String msg) {
    running = false;
    _token++;
    message = msg;
    notifyListeners();
  }

  void stop() {
    if (!running) return;
    _halt('');
  }

  void resetSession() {
    for (final p in params.values) {
      p.reset();
    }
    cycles = 0;
    notifyListeners();
  }
}
