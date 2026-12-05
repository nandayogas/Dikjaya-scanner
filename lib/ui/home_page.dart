import 'package:flutter/material.dart';
import '../app/app_state.dart';
import '../core/elm/elm_adapter.dart';
import '../core/obd/models.dart';
import 'connect_page.dart';
import 'dtc_page.dart';
import 'history_page.dart';
import 'live_page.dart';
import 'settings_page.dart';
import 'terminal_page.dart';
import 'theme.dart';
import 'widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppState.conn;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final s = c.status;
        final bt = s != EcuLinkStatus.disconnected;
        final ad = s == EcuLinkStatus.adapterResponding ||
            s == EcuLinkStatus.ecuEstablished ||
            s == EcuLinkStatus.ecuNotResponding;
        return Scaffold(
          appBar: AppBar(
            title: const Text('DIKJAYA SCANNER PRO',
                style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2)),
          ),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Center(
              child: Image.asset('assets/logo.png',
                  height: 150, fit: BoxFit.contain),
            ),
            const SizedBox(height: 12),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                StatusRow(
                    'Bluetooth',
                    bt ? 'Terhubung${c.deviceName != null ? ' · ${c.deviceName}' : ''}' : 'Tidak terhubung',
                    bt ? Dk.ok : Dk.muted),
                StatusRow(
                    'Adapter',
                    ad ? 'Responding' : (bt ? 'Tidak menjawab / belum diperiksa' : '—'),
                    ad ? Dk.ok : (bt ? Dk.warn : Dk.muted)),
                StatusRow(
                    'ECU',
                    switch (s) {
                      EcuLinkStatus.ecuEstablished => 'Komunikasi ECU terjalin',
                      EcuLinkStatus.ecuNotResponding => 'ECU tidak merespons',
                      _ => 'Belum diperiksa',
                    },
                    switch (s) {
                      EcuLinkStatus.ecuEstablished => Dk.ok,
                      EcuLinkStatus.ecuNotResponding => Dk.err,
                      _ => Dk.muted,
                    }),
                if (c.message.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(c.message, style: const TextStyle(color: Dk.muted, fontSize: 12.5)),
                ],
                if (c.busy) const Padding(
                    padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (!bt)
                    FilledButton.icon(
                      onPressed: c.busy
                          ? null
                          : () => Navigator.push(context,
                              MaterialPageRoute(builder: (_) => const ConnectPage())),
                      icon: const Icon(Icons.bluetooth),
                      label: const Text('Connect'),
                    ),
                  if (bt)
                    OutlinedButton.icon(
                      onPressed: c.busy ? null : c.disconnect,
                      icon: const Icon(Icons.link_off),
                      label: const Text('Disconnect'),
                    ),
                  if (ad && !c.ecuReady)
                    FilledButton.icon(
                      onPressed: c.busy ? null : c.checkEcu,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Periksa ECU'),
                    ),
                  if (!bt && c.address != null)
                    OutlinedButton.icon(
                      onPressed: c.busy ? null : c.reconnect,
                      icon: const Icon(Icons.replay),
                      label: const Text('Sambung ulang'),
                    ),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            _summary(c.lastScan),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.5,
              children: [
                _tile(context, Icons.warning_amber_rounded, 'DTC', c.ecuReady, const DtcPage()),
                _tile(context, Icons.speed, 'Live Data', c.ecuReady, const LivePage()),
                _tile(context, Icons.terminal, 'Terminal', c.adapter != null, const TerminalPage()),
                _tile(context, Icons.history, 'Riwayat Scan', true, const HistoryPage()),
                _tile(context, Icons.settings, 'Pengaturan', true, const SettingsPage()),
              ],
            ),
            if (!c.ecuReady)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('DTC dan Live Data aktif setelah komunikasi ECU terjalin.',
                    style: TextStyle(color: Dk.muted, fontSize: 12)),
              ),
          ]),
        );
      },
    );
  }

  Widget _summary(ScanSnapshot? s) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Ringkasan diagnostik', style: TextStyle(color: Dk.pink)),
          const SizedBox(height: 6),
          if (s == null)
            const Text('Belum ada pemindaian DTC pada sesi ini.',
                style: TextStyle(color: Dk.muted))
          else ...[
            Text('Pemindaian ${hms(s.time)} · kode terbaca: ${s.allCodes.length}'),
            Text('MIL: ${s.milOn == null ? 'N/A' : (s.milOn! ? 'ON' : 'OFF')}'
                ' · DTC menurut ECU: ${s.dtcCount ?? 'N/A'}'),
          ],
        ]),
      );

  Widget _tile(BuildContext ctx, IconData i, String t, bool enabled, Widget page) =>
      InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: enabled
            ? () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => page))
            : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: Panel(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(i, color: Dk.pink, size: 30),
              const SizedBox(height: 8),
              Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}
