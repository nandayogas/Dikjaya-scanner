// Fixture di sini diturunkan dari SPESIFIKASI format SAE J1979/ELM327,
// BUKAN rekaman kendaraan nyata. Tambahkan rekaman nyata di test/fixtures/.
import 'package:dikjaya_scanner/core/elm/elm_response.dart';
import 'package:dikjaya_scanner/core/obd/command_guard.dart';
import 'package:dikjaya_scanner/core/obd/obd_parser.dart';
import 'package:dikjaya_scanner/core/obd/pid_catalog.dart';
import 'package:dikjaya_scanner/data/dtc_reference.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('decode RPM 410C1AF8 = 1726 rpm', () {
    final m = ObdMessages.positive(ObdMessages.parse(['410C1AF8']), 1, 0x0C)!;
    expect(Pids.rpm.decode(m.sublist(2)), 1726);
  });

  test('decode suhu coolant 0x82 = 90 C', () {
    final m = ObdMessages.positive(ObdMessages.parse(['410582']), 1, 5)!;
    expect(Pids.ect.decode(m.sublist(2)), 90);
  });

  test('decode DTC P/C/B/U', () {
    expect(ObdMessages.decodeDtcs([0x01, 0x33, 0x00, 0x00]), ['P0133']);
    expect(ObdMessages.decodeDtcs([0x41, 0x23]), ['C0123']);
    expect(ObdMessages.decodeDtcs([0x81, 0x23]), ['B0123']);
    expect(ObdMessages.decodeDtcs([0xC1, 0x00]), ['U0100']);
  });

  test('multi-frame CAN dirakit dan dipotong sesuai panjang', () {
    final msgs = ObdMessages.parse(
        ['008', '0: 43 03 01 33 02 01', '1: 02 02 00 00 00']);
    expect(msgs.length, 1);
    expect(msgs.first.length, 8);
    expect(ObdMessages.decodeDtcs(msgs.first.sublist(2)),
        ['P0133', 'P0201', 'P0202']);
  });

  test('respons negatif terbaca', () {
    final msgs = ObdMessages.parse(['7F0411']);
    expect(ObdMessages.negative(msgs, 0x04), 0x11);
  });

  test('klasifikasi balasan: kosong/timeout/NO DATA bukan sukses', () {
    expect(ElmResponse.classify([]), ElmResultKind.empty);
    expect(ElmResponse.classify(['NO DATA']), ElmResultKind.noData);
    expect(ElmResponse.classify(['UNABLE TO CONNECT']), ElmResultKind.unableToConnect);
    expect(ElmResponse.classify(['BUS INIT: ERROR']), ElmResultKind.busError);
    expect(ElmResponse.classify(['?']), ElmResultKind.adapterError);
    expect(ElmResponse.classify(['OK']), ElmResultKind.ok);
    expect(ElmResponse.classify(['410C1AF8']), ElmResultKind.data);
  });

  test('CommandGuard memblokir Mode 04 dan ATPP dari terminal', () {
    expect(CommandGuard.check('04'), isNotNull);
    expect(CommandGuard.check('14'), isNotNull);
    expect(CommandGuard.check('ATPP 01 SV 00'), isNotNull);
    expect(CommandGuard.check('0100'), isNull);
    expect(CommandGuard.check('ATDP'), isNull);
  });

  test('database referensi tidak menebak kode yang tidak dikenal', () {
    expect(DtcReference.lookup('P0133').known, true);
    final u = DtcReference.lookup('P1234');
    expect(u.known, false);
    expect(u.description, isNull);
  });
}
