import 'dart:async';
import '../elm/elm_adapter.dart';
import '../elm/elm_response.dart';
import 'models.dart';
import 'obd_parser.dart';
import 'pid_catalog.dart';

class ObdTimings {
  const ObdTimings({
    this.establish = const Duration(seconds: 15),
    this.dtc = const Duration(seconds: 8),
    this.pid = const Duration(seconds: 3),
    this.clear = const Duration(seconds: 10),
    this.settle = const Duration(milliseconds: 1500),
    this.retries = 1,
  });
  final Duration establish, dtc, pid, clear, settle;
  final int retries;
}

/// Driver OBD-II standar (SAE J1979 / ISO 15031). Satu-satunya protokol yang
/// diimplementasikan dan bisa divalidasi. Protokol proprietari motor
/// (Honda PGM-FI, Yamaha, Kawasaki) TIDAK diimplementasikan.
class Obd2Driver {
  Obd2Driver(this.adapter, {this.timings = const ObdTimings()});

  final ElmAdapter adapter;
  final ObdTimings timings;
  Set<int> supportedPids = {};
  bool ecuEstablished = false;

  String get protocolLabel => adapter.protocolName ?? 'tidak teridentifikasi';

  static String _hex(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();

  // ------------------------------------------------------------- Koneksi ECU

  void _addMask(int base, List<int> d) {
    for (var i = 0; i < 4; i++) {
      for (var bit = 0; bit < 8; bit++) {
        if ((d[i] & (0x80 >> bit)) != 0) supportedPids.add(base + i * 8 + bit + 1);
      }
    }
  }

  Future<EstablishResult> establishEcu() async {
    ecuEstablished = false;
    supportedPids = {};
    final r = await adapter.send('0100',
        timeout: timings.establish, retries: timings.retries);

    EstablishResult fail(String msg) {
      adapter.setStatus(EcuLinkStatus.ecuNotResponding);
      return EstablishResult(false, msg);
    }

    if (!r.isData) return fail(r.failureText ?? 'Tidak ada respons.');
    final msgs = ObdMessages.parse(r.lines);
    final m = ObdMessages.positive(msgs, 0x01, 0x00);
    if (m == null || m.length < 6) {
      return fail('Balasan 0100 tidak valid: ${r.text}');
    }
    _addMask(0x00, m.sublist(2, 6));
    for (var base = 0x20; base <= 0xC0 && supportedPids.contains(base); base += 0x20) {
      final rr = await adapter.send('01${_hex(base)}',
          timeout: timings.pid, retries: 1);
      final mm = rr.isData
          ? ObdMessages.positive(ObdMessages.parse(rr.lines), 0x01, base)
          : null;
      if (mm == null || mm.length < 6) break;
      _addMask(base, mm.sublist(2, 6));
    }
    await adapter.readProtocol();
    ecuEstablished = true;
    adapter.setStatus(EcuLinkStatus.ecuEstablished);
    return EstablishResult(true,
        'Komunikasi ECU terjalin. Protokol: $protocolLabel. '
        '${supportedPids.length} PID dilaporkan didukung.');
  }

  // --------------------------------------------------------------- Live data

  Future<PidReading> readPid(PidDef p,
      {bool freezeFrame = false, bool checkSupport = true}) async {
    if (!freezeFrame && checkSupport && !supportedPids.contains(p.id)) {
      return PidReading(PidStatus.unsupported);
    }
    final mode = freezeFrame ? 0x02 : 0x01;
    final cmd = freezeFrame ? '02${p.hex}00' : '01${p.hex}';
    final r = await adapter.send(cmd, timeout: timings.pid);
    switch (r.kind) {
      case ElmResultKind.timeout:
        return PidReading(PidStatus.timeout, detail: r.failureText);
      case ElmResultKind.disconnected:
        return PidReading(PidStatus.disconnected, detail: r.failureText);
      case ElmResultKind.noData:
        return PidReading(PidStatus.noData, detail: r.failureText);
      case ElmResultKind.data:
      case ElmResultKind.ok:
        break;
      default:
        return PidReading(PidStatus.invalid, detail: r.failureText);
    }
    final m = ObdMessages.positive(ObdMessages.parse(r.lines), mode, p.id);
    if (m == null) {
      return PidReading(PidStatus.invalid, detail: 'Balasan tidak cocok: ${r.text}');
    }
    final data = m.sublist(freezeFrame ? 3 : 2);
    if (data.length < p.minBytes) {
      return PidReading(PidStatus.invalid, detail: 'Data terlalu pendek: ${r.text}');
    }
    return PidReading(PidStatus.valid,
        number: p.decode(data), text: p.describe?.call(data));
  }

  // --------------------------------------------------------------------- DTC

  Future<MonitorStatus?> readMonitorStatus() async {
    final r = await adapter.send('0101', timeout: timings.pid, retries: 1);
    if (!r.isData) return null;
    final m = ObdMessages.positive(ObdMessages.parse(r.lines), 0x01, 0x01);
    if (m == null || m.length < 3) return null;
    return MonitorStatus((m[2] & 0x80) != 0, m[2] & 0x7F);
  }

  Future<DtcReadResult> readDtcs(DtcCategory cat) async {
    final cmd = _hex(cat.mode);
    final r = await adapter.send(cmd, timeout: timings.dtc, retries: timings.retries);
    DtcReadResult res(DtcReadStatus s, String msg, {List<String> codes = const []}) =>
        DtcReadResult(cat, s, codes: codes, message: msg, raw: r.text);

    switch (r.kind) {
      case ElmResultKind.noData:
        return res(DtcReadStatus.noResponse,
            'ECU tidak menjawab Mode $cmd. Bisa berarti tidak didukung atau '
            'tidak ada kode; keduanya tidak bisa dibedakan.');
      case ElmResultKind.data:
      case ElmResultKind.ok:
        break;
      default:
        return res(DtcReadStatus.error, r.failureText ?? 'Gagal membaca.');
    }
    final msgs = ObdMessages.parse(r.lines);
    final neg = ObdMessages.negative(msgs, cat.mode);
    if (neg != null) {
      return res(DtcReadStatus.unsupported,
          'ECU menolak Mode $cmd: ${ObdMessages.nrcText(neg)}.');
    }
    final pos = ObdMessages.allPositive(msgs, cat.mode);
    if (pos.isEmpty) {
      return res(DtcReadStatus.error, 'Balasan tidak valid: ${r.text}');
    }
    final can = adapter.isCan;
    if (can == null) {
      return res(DtcReadStatus.error,
          'Protokol belum teridentifikasi, format balasan tidak bisa ditafsirkan.');
    }
    final codes = <String>{};
    for (final m in pos) {
      var body = m.sublist(1);
      if (can) {
        if (body.isEmpty) continue;
        body = body.sublist(1); // byte jumlah DTC pada ISO 15765-4
      }
      codes.addAll(ObdMessages.decodeDtcs(body));
    }
    return codes.isEmpty
        ? res(DtcReadStatus.none, 'ECU melaporkan tidak ada kode.')
        : res(DtcReadStatus.found, '${codes.length} kode dilaporkan ECU.',
            codes: codes.toList());
  }

  Future<ScanSnapshot> scan({required String device}) async {
    final ms = await readMonitorStatus();
    final results = <DtcCategory, DtcReadResult>{};
    for (final c in DtcCategory.values) {
      if (adapter.closed) break;
      results[c] = await readDtcs(c);
    }
    return ScanSnapshot(
      time: DateTime.now(),
      device: device,
      protocol: protocolLabel,
      milOn: ms?.milOn,
      dtcCount: ms?.dtcCount,
      results: results,
    );
  }

  // -------------------------------------------------------------- Freeze frame

  Future<FreezeFrameResult> readFreezeFrame() async {
    final r = await adapter.send('020200', timeout: timings.dtc, retries: 1);
    if (r.kind == ElmResultKind.noData) {
      return const FreezeFrameResult(false,
          'ECU tidak menjawab Mode 02: Freeze Frame tidak didukung atau tidak ada data tersimpan.');
    }
    if (!r.isData) {
      return FreezeFrameResult(false, r.failureText ?? 'Gagal membaca.');
    }
    final msgs = ObdMessages.parse(r.lines);
    final neg = ObdMessages.negative(msgs, 0x02);
    if (neg != null) {
      return FreezeFrameResult(
          false, 'ECU menolak Mode 02: ${ObdMessages.nrcText(neg)}.');
    }
    final m = ObdMessages.positive(msgs, 0x02, 0x02);
    if (m == null || m.length < 5) {
      return FreezeFrameResult(false, 'Balasan tidak valid: ${r.text}');
    }
    final dtcs = ObdMessages.decodeDtcs(m.sublist(3, 5));
    if (dtcs.isEmpty) {
      return const FreezeFrameResult(
          false, 'ECU melaporkan tidak ada Freeze Frame tersimpan.');
    }
    final values = <MapEntry<String, String>>[];
    for (final p in Pids.freeze) {
      final v = await readPid(p, freezeFrame: true);
      if (v.isValid) {
        values.add(MapEntry(p.name,
            v.text ?? '${v.number!.toStringAsFixed(p.decimals)} ${p.unit}'));
      }
    }
    return FreezeFrameResult(true,
        'Freeze Frame dari ECU untuk ${dtcs.first}.',
        dtc: dtcs.first, values: values);
  }

  // --------------------------------------------------------------- Clear DTC

  Future<ClearResult> clearDtcs({required String device}) async {
    if (!ecuEstablished) {
      return const ClearResult(
          ack: false,
          verified: false,
          message: 'Komunikasi ECU belum terjalin; perintah tidak dikirim.');
    }
    // Mode 04 mensyaratkan kunci kontak ON dan mesin mati.
    final rpm = await readPid(Pids.rpm);
    if (rpm.isValid && (rpm.number ?? 0) > 0) {
      return ClearResult(
          ack: false,
          verified: false,
          message: 'Mesin sedang hidup (${rpm.number!.toStringAsFixed(0)} rpm). '
              'Matikan mesin dengan kunci kontak ON, lalu ulangi. '
              'Perintah tidak dikirim.');
    }
    // Tanpa retry: perintah ini mengubah keadaan ECU.
    final r = await adapter.send('04', timeout: timings.clear);
    String raw = r.text;
    if (!r.isData) {
      return ClearResult(
          ack: false,
          verified: false,
          raw: raw,
          message: 'ECU tidak mengonfirmasi penghapusan. '
              '${r.failureText ?? ''} Status penghapusan tidak diketahui; '
              'lakukan Scan Ulang untuk memeriksa.');
    }
    final msgs = ObdMessages.parse(r.lines);
    final neg = ObdMessages.negative(msgs, 0x04);
    if (neg != null) {
      return ClearResult(
          ack: false,
          verified: false,
          raw: raw,
          message: 'ECU menolak Mode 04: ${ObdMessages.nrcText(neg)}.');
    }
    if (ObdMessages.positive(msgs, 0x04) == null) {
      return ClearResult(
          ack: false,
          verified: false,
          raw: raw,
          message: 'Balasan bukan konfirmasi 0x44 yang valid: $raw');
    }
    await Future<void>.delayed(timings.settle);
    final snap = await scan(device: device);
    final stored = snap.results[DtcCategory.stored];
    if (stored?.status == DtcReadStatus.none) {
      return ClearResult(
          ack: true,
          verified: true,
          raw: raw,
          rescan: snap,
          message: 'ECU mengonfirmasi (0x44) dan pemindaian ulang tidak '
              'menemukan kode tersimpan.');
    }
    final why = stored?.status == DtcReadStatus.found
        ? 'Kode masih terbaca setelah penghapusan (${stored!.codes.join(', ')}): '
            'kemungkinan kerusakan masih aktif dan kode muncul kembali.'
        : 'Pemindaian ulang tidak memberi hasil yang pasti '
            '(${stored?.message ?? 'tidak ada data'}).';
    return ClearResult(
        ack: true,
        verified: false,
        raw: raw,
        rescan: snap,
        message: 'ECU mengonfirmasi perintah, tetapi TIDAK terverifikasi. $why');
  }
}
