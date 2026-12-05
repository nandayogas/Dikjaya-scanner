import 'package:flutter/material.dart';
import '../app/app_state.dart';
import '../core/obd/models.dart';
import '../data/dtc_reference.dart';
import '../data/stores.dart';
import 'theme.dart';
import 'widgets.dart';

class DtcPage extends StatefulWidget {
  const DtcPage({super.key});
  @override
  State<DtcPage> createState() => _DtcPageState();
}

class _DtcPageState extends State<DtcPage> {
  bool _busy = false;

  Future<void> _scan() async {
    final c = AppState.conn;
    final d = c.driver;
    if (d == null || !d.ecuEstablished) return;
    setState(() => _busy = true);
    final snap = await d.scan(device: c.deviceName ?? '-');
    c.setLastScan(snap);
    await History.I.add(snap);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _clear() async {
    final c = AppState.conn;
    final d = c.driver;
    if (d == null || !d.ecuEstablished) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus kode gangguan?'),
        content: const Text(
            'Perintah OBD-II Mode 04 akan dikirim ke ECU.\n\n'
            '• Kunci kontak ON, mesin harus MATI.\n'
            '• Freeze Frame dan status kesiapan monitor ikut terhapus.\n'
            '• Jika kerusakan masih ada, kode akan muncul lagi.\n'
            '• Aplikasi hanya menyatakan berhasil bila ECU mengonfirmasi DAN '
            'pemindaian ulang menunjukkan kode sudah hilang.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kirim Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    final r = await d.clearDtcs(device: c.deviceName ?? '-');
    if (r.rescan != null) {
      c.setLastScan(r.rescan!);
      await History.I.add(r.rescan!);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(r.verified
            ? 'Terverifikasi'
            : (r.ack ? 'ECU menerima, belum terverifikasi' : 'Tidak berhasil')),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.message),
            const SizedBox(height: 10),
            const Text('Respons ECU:', style: TextStyle(color: Dk.muted)),
            Text(r.raw.isEmpty ? '(tidak ada)' : r.raw,
                style: const TextStyle(fontFamily: 'monospace')),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup'))],
      ),
    );
  }

  Future<void> _freeze() async {
    final d = AppState.conn.driver;
    if (d == null) return;
    setState(() => _busy = true);
    final r = await d.readFreezeFrame();
    if (!mounted) return;
    setState(() => _busy = false);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Dk.surface,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Freeze Frame', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(r.message),
          for (final e in r.values)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                Expanded(child: Text(e.key, style: const TextStyle(color: Dk.muted))),
                Text(e.value),
              ]),
            ),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }

  void _detail(String code, DtcCategory cat, DtcReadResult r) {
    final i = DtcReference.lookup(code);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Dk.surface,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(code, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, fontFamily: 'monospace')),
            const SizedBox(height: 4),
            Text(cat.label, style: const TextStyle(color: Dk.pink)),
            const SizedBox(height: 12),
            Text(i.description ?? 'Deskripsi tidak tersedia di database referensi.'),
            const SizedBox(height: 12),
            const Text('Sumber referensi', style: TextStyle(color: Dk.muted)),
            Text(i.source),
            const SizedBox(height: 8),
            const Text('Tingkat validitas interpretasi', style: TextStyle(color: Dk.muted)),
            Text(i.validity),
            const SizedBox(height: 8),
            const Text('Respons ECU (mentah)', style: TextStyle(color: Dk.muted)),
            Text(r.raw, style: const TextStyle(fontFamily: 'monospace')),
            const SizedBox(height: 12),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppState.conn;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final s = c.lastScan;
        return Scaffold(
          appBar: AppBar(title: const Text('Kode Gangguan (DTC)')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy || !c.ecuReady ? null : _scan,
                  icon: const Icon(Icons.search),
                  label: Text(s == null ? 'Scan DTC' : 'Scan Ulang'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy || !c.ecuReady ? null : _clear,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Hapus Kode'),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy || !c.ecuReady ? null : _freeze,
              icon: const Icon(Icons.ac_unit),
              label: const Text('Freeze Frame'),
            ),
            if (_busy)
              const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
            const SizedBox(height: 14),
            if (s == null)
              const Panel(
                  child: Text('Belum dipindai. Tekan Scan DTC untuk membaca dari ECU.',
                      style: TextStyle(color: Dk.muted)))
            else ..._results(s),
          ]),
        );
      },
    );
  }

  List<Widget> _results(ScanSnapshot s) {
    final stored = s.results[DtcCategory.stored];
    final others = s.results.values.where((r) => r.category != DtcCategory.stored);
    final allClear = stored?.status == DtcReadStatus.none &&
        others.every((r) =>
            r.status == DtcReadStatus.none ||
            r.status == DtcReadStatus.noResponse ||
            r.status == DtcReadStatus.unsupported);
    return [
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Jumlah DTC terbaca: ${s.allCodes.length}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          Text('MIL: ${s.milOn == null ? 'N/A' : (s.milOn! ? 'ON' : 'OFF')}'
              ' · DTC menurut ECU: ${s.dtcCount ?? 'N/A'}'
              ' · ${hms(s.time)}',
              style: const TextStyle(color: Dk.muted)),
          Text('Protokol: ${s.protocol}', style: const TextStyle(color: Dk.muted)),
        ]),
      ),
      if (allClear) ...[
        const SizedBox(height: 12),
        Panel(
          child: Column(children: [
            const Icon(Icons.check_circle, color: Dk.ok, size: 36),
            const SizedBox(height: 6),
            const Text('NO FAULT CODES REPORTED',
                style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
            const SizedBox(height: 4),
            Text(
                'ECU menjawab Mode 03 tanpa kode.'
                '${others.any((r) => r.status != DtcReadStatus.none) ? ' Mode lain tidak menjawab/tidak didukung (lihat di bawah).' : ''}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Dk.muted, fontSize: 12.5)),
          ]),
        ),
      ],
      for (final cat in DtcCategory.values)
        if (s.results[cat] != null) ..._category(s.results[cat]!),
    ];
  }

  List<Widget> _category(DtcReadResult r) {
    final color = switch (r.status) {
      DtcReadStatus.found => Dk.warn,
      DtcReadStatus.none => Dk.ok,
      DtcReadStatus.error => Dk.err,
      _ => Dk.muted,
    };
    return [
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: Text(r.category.label, style: const TextStyle(color: Dk.pink))),
        Pill(switch (r.status) {
          DtcReadStatus.found => 'ADA KODE',
          DtcReadStatus.none => 'KOSONG',
          DtcReadStatus.noResponse => 'TIDAK MENJAWAB',
          DtcReadStatus.unsupported => 'TIDAK DIDUKUNG',
          DtcReadStatus.error => 'ERROR',
        }, color),
      ]),
      const SizedBox(height: 6),
      if (r.status != DtcReadStatus.found)
        Text(r.message, style: TextStyle(color: color, fontSize: 12.5)),
      for (final code in r.codes)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Panel(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(code,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, fontFamily: 'monospace')),
                  Text(DtcReference.lookup(code).description ?? 'Tidak ada di database referensi',
                      style: const TextStyle(color: Dk.muted, fontSize: 13)),
                ]),
              ),
              TextButton(onPressed: () => _detail(code, r.category, r), child: const Text('Detail')),
            ]),
          ),
        ),
    ];
  }
}
