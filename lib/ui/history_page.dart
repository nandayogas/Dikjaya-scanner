import 'package:flutter/material.dart';
import '../core/obd/models.dart';
import '../data/dtc_reference.dart';
import '../data/stores.dart';
import 'theme.dart';
import 'widgets.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  String _d(DateTime t) =>
      '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year} ${hms(t)}';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: History.I,
      builder: (context, _) {
        final items = History.I.items;
        return Scaffold(
          appBar: AppBar(title: const Text('Riwayat Scan'), actions: [
            if (items.isNotEmpty)
              IconButton(
                tooltip: 'Hapus riwayat (hanya di aplikasi)',
                icon: const Icon(Icons.delete_sweep),
                onPressed: History.I.clear,
              ),
          ]),
          body: items.isEmpty
              ? const Center(
                  child: Text('Belum ada riwayat. Hanya pemindaian ECU nyata yang disimpan.',
                      style: TextStyle(color: Dk.muted), textAlign: TextAlign.center))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) {
                    final s = items[i];
                    return InkWell(
                      onTap: () => _show(ctx, s),
                      child: Panel(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_d(s.time), style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${s.device} · ${s.protocol}',
                              style: const TextStyle(color: Dk.muted, fontSize: 12.5)),
                          Text('Kode: ${s.allCodes.isEmpty ? 'tidak ada yang terbaca' : s.allCodes.join(', ')}'),
                        ]),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }

  void _show(BuildContext ctx, ScanSnapshot s) {
    showModalBottomSheet<void>(
      context: ctx,
      backgroundColor: Dk.surface,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_d(s.time), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text('MIL: ${s.milOn == null ? 'N/A' : (s.milOn! ? 'ON' : 'OFF')} · DTC menurut ECU: ${s.dtcCount ?? 'N/A'}',
                style: const TextStyle(color: Dk.muted)),
            for (final r in s.results.values) ...[
              const SizedBox(height: 12),
              Text(r.category.label, style: const TextStyle(color: Dk.pink)),
              Text(r.message, style: const TextStyle(color: Dk.muted, fontSize: 12.5)),
              for (final c in r.codes)
                Text('$c — ${DtcReference.lookup(c).description ?? 'tidak ada di database referensi'}'),
              Text('Mentah: ${r.raw.isEmpty ? '-' : r.raw}',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5)),
            ],
          ]),
        ),
      ),
    );
  }
}
