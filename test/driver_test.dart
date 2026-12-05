// Skenario menggunakan ScriptedTransport (hanya untuk test). Balasan
// diturunkan dari spesifikasi, BUKAN rekaman kendaraan nyata.
import 'dart:async';
import 'package:dikjaya_scanner/core/elm/elm_adapter.dart';
import 'package:dikjaya_scanner/core/obd/models.dart';
import 'package:dikjaya_scanner/core/obd/obd2_driver.dart';
import 'package:dikjaya_scanner/core/obd/pid_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/scripted_transport.dart';

const _t = ObdTimings(
  establish: Duration(milliseconds: 300),
  dtc: Duration(milliseconds: 300),
  pid: Duration(milliseconds: 200),
  clear: Duration(milliseconds: 300),
  settle: Duration(milliseconds: 10),
  retries: 0,
);

Map<String, String?> baseScript({String protocol = 'A6'}) => {
      'ATZ': 'ELM327 v1.5',
      'ATE0': 'OK',
      'ATL0': 'OK',
      'ATH0': 'OK',
      'ATS0': 'OK',
      'ATSP0': 'OK',
      '0100': 'SEARCHING...\r4100BE1FA813',
      '0120': '412000000000',
      'ATDPN': protocol,
      'ATDP': 'AUTO, ISO 15765-4 (CAN 11/500)',
      '0101': '41010000',
      '010C': '410C0000',
    };

Future<(ElmAdapter, Obd2Driver, ScriptedTransport)> boot(
    [Map<String, String?> extra = const {}, String protocol = 'A6']) async {
  final tr = ScriptedTransport({...baseScript(protocol: protocol), ...extra});
  final a = ElmAdapter(tr);
  expect(await a.initialize('0', atzTimeout: const Duration(milliseconds: 200)), true);
  return (a, Obd2Driver(a, timings: _t), tr);
}

void main() {
  test('status bertahap: adapter OK lalu ECU terjalin', () async {
    final (a, d, _) = await boot();
    expect(a.status.value, EcuLinkStatus.adapterResponding);
    final r = await d.establishEcu();
    expect(r.ok, true);
    expect(a.status.value, EcuLinkStatus.ecuEstablished);
    expect(a.isCan, true);
    expect(d.supportedPids.contains(0x0C), true);
    expect(d.supportedPids.contains(0x0B), false);
  });

  test('adapter tidak menjawab ATZ: tetap hanya Bluetooth Connected', () async {
    final tr = ScriptedTransport({'ATZ': null});
    final a = ElmAdapter(tr);
    final ok = await a.initialize('0', atzTimeout: const Duration(milliseconds: 50));
    expect(ok, false);
    expect(a.status.value, EcuLinkStatus.bluetoothConnected);
  });

  test('UNABLE TO CONNECT: ECU Not Responding', () async {
    final (a, d, _) = await boot({'0100': 'UNABLE TO CONNECT'});
    final r = await d.establishEcu();
    expect(r.ok, false);
    expect(a.status.value, EcuLinkStatus.ecuNotResponding);
    expect(d.ecuEstablished, false);
  });

  test('DTC CAN: kode ditemukan, NO DATA, ditolak', () async {
    final (_, d, _) = await boot({
      '03': '43 01 01 33',
      '07': 'NO DATA',
      '0A': '7F0A11',
    });
    await d.establishEcu();
    final s = await d.readDtcs(DtcCategory.stored);
    expect(s.status, DtcReadStatus.found);
    expect(s.codes, ['P0133']);
    expect((await d.readDtcs(DtcCategory.pending)).status, DtcReadStatus.noResponse);
    expect((await d.readDtcs(DtcCategory.permanent)).status, DtcReadStatus.unsupported);
  });

  test('DTC CAN tanpa kode: ECU menjawab 4300', () async {
    final (_, d, _) = await boot({'03': '4300'});
    await d.establishEcu();
    expect((await d.readDtcs(DtcCategory.stored)).status, DtcReadStatus.none);
  });

  test('DTC non-CAN (tanpa byte jumlah)', () async {
    final (_, d, _) = await boot({'03': '43 01 33 00 00 00 00'}, 'A4');
    await d.establishEcu();
    final s = await d.readDtcs(DtcCategory.stored);
    expect(s.codes, ['P0133']);
  });

  test('timeout pada DTC dilaporkan sebagai error, bukan "tidak ada kode"', () async {
    final (_, d, _) = await boot({'03': null});
    await d.establishEcu();
    expect((await d.readDtcs(DtcCategory.stored)).status, DtcReadStatus.error);
  });

  test('PID tidak didukung tidak dikirim ke ECU dan bukan 0', () async {
    final (_, d, tr) = await boot();
    await d.establishEcu();
    final r = await d.readPid(Pids.map);
    expect(r.status, PidStatus.unsupported);
    expect(r.number, isNull);
    expect(tr.sent.contains('010B'), false);
  });

  test('timeout PID', () async {
    final (_, d, _) = await boot({'010C': null});
    await d.establishEcu();
    final r = await d.readPid(Pids.rpm);
    expect(r.status, PidStatus.timeout);
    expect(r.number, isNull);
  });

  test('Live PID valid terdecode dari balasan ECU', () async {
    final (_, d, _) = await boot({'010C': '410C1AF8'});
    await d.establishEcu();
    final r = await d.readPid(Pids.rpm);
    expect(r.status, PidStatus.valid);
    expect(r.number, 1726);
  });

  test('Clear DTC terverifikasi: ack 0x44 + scan ulang kosong', () async {
    final (_, d, tr) = await boot({
      '03': '43 01 01 33',
      '07': '4300',
      '0A': '4300',
      '04': '44',
    });
    tr.onCommand = (c) {
      if (c == '04') tr.script['03'] = '4300';
    };
    await d.establishEcu();
    final r = await d.clearDtcs(device: 'test');
    expect(r.ack, true);
    expect(r.verified, true);
  });

  test('Clear DTC: ECU ack tetapi kode masih ada -> tidak terverifikasi', () async {
    final (_, d, _) = await boot({
      '03': '43 01 01 33',
      '07': '4300',
      '0A': '4300',
      '04': '44',
    });
    await d.establishEcu();
    final r = await d.clearDtcs(device: 'test');
    expect(r.ack, true);
    expect(r.verified, false);
  });

  test('Clear DTC: tanpa jawaban ECU -> gagal, tidak ada klaim berhasil', () async {
    final (_, d, _) = await boot({'04': 'NO DATA'});
    await d.establishEcu();
    final r = await d.clearDtcs(device: 'test');
    expect(r.ack, false);
    expect(r.verified, false);
  });

  test('Clear DTC ditolak ECU (7F 04 22)', () async {
    final (_, d, _) = await boot({'04': '7F0422'});
    await d.establishEcu();
    final r = await d.clearDtcs(device: 'test');
    expect(r.ack, false);
    expect(r.message.contains('kondisi'), true);
  });

  test('Clear DTC tidak dikirim saat mesin hidup', () async {
    final (_, d, tr) = await boot({'010C': '410C1AF8', '04': '44'});
    await d.establishEcu();
    final r = await d.clearDtcs(device: 'test');
    expect(r.ack, false);
    expect(tr.sent.contains('04'), false);
  });

  test('koneksi terputus ditangani: status & respons disconnected', () async {
    final (a, d, tr) = await boot();
    await d.establishEcu();
    await tr.drop();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(a.status.value, EcuLinkStatus.disconnected);
    final r = await d.readPid(Pids.rpm);
    expect(r.status, PidStatus.disconnected);
  });

  test('disconnect lalu reconnect memakai adapter baru', () async {
    final (a1, _, _) = await boot();
    await a1.close();
    expect(a1.status.value, EcuLinkStatus.disconnected);
    final (a2, d2, _) = await boot();
    expect((await d2.establishEcu()).ok, true);
    expect(a2.status.value, EcuLinkStatus.ecuEstablished);
  });
}
