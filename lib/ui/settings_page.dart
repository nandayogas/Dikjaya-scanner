import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/protocols.dart';
import '../data/stores.dart';
import '../updater.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _update(BuildContext context) async {
    final m = ScaffoldMessenger.of(context);
    try {
      final u = await Updater.check();
      if (u == null) {
        m.showSnackBar(const SnackBar(content: Text('Aplikasi sudah versi terbaru.')));
        return;
      }
      await launchUrl(Uri.parse(u.apkUrl.isNotEmpty ? u.apkUrl : u.pageUrl),
          mode: LaunchMode.externalApplication);
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('Gagal cek pembaruan: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Settings.I,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Pengaturan')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Refresh rate Live Data (jeda minimum)', style: TextStyle(color: Dk.pink)),
              Wrap(spacing: 8, children: [
                for (final v in Settings.intervals)
                  ChoiceChip(
                    label: Text('$v ms'),
                    selected: Settings.I.intervalMs == v,
                    onSelected: (_) => Settings.I.setInterval(v),
                  ),
              ]),
              const SizedBox(height: 14),
              const Text('Protokol OBD-II (ATSP)', style: TextStyle(color: Dk.pink)),
              Wrap(spacing: 8, children: [
                for (final e in Protocols.atsp.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: Settings.I.protocol == e.key,
                    onSelected: (_) => Settings.I.setProtocol(e.key),
                  ),
              ]),
              const SizedBox(height: 6),
              const Text('Berlaku pada koneksi berikutnya.',
                  style: TextStyle(color: Dk.muted, fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Kompatibilitas protokol', style: TextStyle(color: Dk.pink)),
              for (final p in Protocols.list) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                  Pill(p.available ? 'TERSEDIA' : 'BELUM ADA', p.available ? Dk.ok : Dk.warn),
                ]),
                Text(p.note, style: const TextStyle(color: Dk.muted, fontSize: 12.5)),
              ],
              const SizedBox(height: 10),
              const Text(
                  'Kompatibilitas dengan motor tertentu belum diuji dan tidak diklaim. '
                  'Banyak ECU motor tidak menjawab OBD-II standar.',
                  style: TextStyle(color: Dk.warn, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _update(context),
            icon: const Icon(Icons.system_update),
            label: const Text('Cek pembaruan'),
          ),
        ]),
      ),
    );
  }
}
