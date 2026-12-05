import 'package:flutter/material.dart';
import '../app/app_state.dart';
import '../app/live_data.dart';
import '../core/elm/elm_adapter.dart';
import '../core/obd/models.dart';
import '../core/obd/pid_catalog.dart';
import '../data/stores.dart';
import 'theme.dart';
import 'widgets.dart';

class LivePage extends StatefulWidget {
  const LivePage({super.key});
  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> {
  int _chartPid = Pids.rpm.id;

  @override
  void dispose() {
    AppState.conn.live?.stop();
    super.dispose();
  }

  String _statusText(ParamState p) => switch (p.status) {
        PidStatus.valid => 'Valid',
        PidStatus.unsupported => 'Tidak didukung ECU',
        PidStatus.noData => 'Tidak ada data',
        PidStatus.timeout => 'Timeout',
        PidStatus.invalid => 'Balasan tidak valid',
        PidStatus.disconnected => 'Terputus',
        PidStatus.idle => 'Belum dibaca',
      };

  Color _statusColor(ParamState p) => switch (p.status) {
        PidStatus.valid => Dk.ok,
        PidStatus.idle || PidStatus.unsupported => Dk.muted,
        PidStatus.noData => Dk.warn,
        _ => Dk.err,
      };

  @override
  Widget build(BuildContext context) {
    final conn = AppState.conn;
    return ListenableBuilder(
      listenable: Listenable.merge([conn, if (conn.live != null) conn.live!]),
      builder: (context, _) {
        final live = conn.live;
        if (live == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Live Data')),
            body: const Center(
                child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Komunikasi ECU belum terjalin. Live Data tidak tersedia.',
                        textAlign: TextAlign.center, style: TextStyle(color: Dk.muted)))),
          );
        }
        final rpm = live.params[Pids.rpm.id]!;
        final ect = live.params[Pids.ect.id]!;
        final tps = live.params[Pids.tps.id]!;
        final bat = live.params[Pids.battery.id]!;
        final mod = live.params[Pids.moduleVolt.id]!;
        final avail = live.available;
        final chartSel = avail.where((p) => p.def.id == _chartPid).isNotEmpty
            ? live.params[_chartPid]!
            : (avail.isNotEmpty ? avail.first : null);
        return Scaffold(
          appBar: AppBar(title: const Text('Live Data PRO')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Panel(
              child: Row(children: [
                Pill(conn.ecuReady ? 'ECU TERJALIN' : 'ECU TIDAK AKTIF',
                    conn.ecuReady ? Dk.ok : Dk.err),
                const SizedBox(width: 8),
                Pill(live.running ? 'MEMBACA' : 'BERHENTI', live.running ? Dk.pink : Dk.muted),
                const Spacer(),
                Text('Siklus: ${live.cycles}', style: const TextStyle(color: Dk.muted)),
              ]),
            ),
            if (live.message.isNotEmpty)
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(live.message, style: const TextStyle(color: Dk.warn))),
            const SizedBox(height: 12),
            Panel(
              child: Column(children: [
                SizedBox(
                  width: 280,
                  child: Gauge(
                      label: 'Engine RPM', value: rpm.value, min: Pids.rpm.gaugeMin,
                      max: Pids.rpm.gaugeMax, unit: 'rpm', big: true),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Gauge(label: 'Coolant', value: ect.value, min: Pids.ect.gaugeMin, max: Pids.ect.gaugeMax, unit: '°C')),
                  Expanded(child: Gauge(label: 'Throttle', value: tps.value, min: 0, max: 100, unit: '%', decimals: 1)),
                  Expanded(child: Gauge(label: 'Baterai (adapter)', value: bat.value, min: 8, max: 16, unit: 'V', decimals: 1)),
                ]),
                if (mod.status == PidStatus.valid)
                  Text('Tegangan modul ECU: ${mod.display} V',
                      style: const TextStyle(color: Dk.muted, fontSize: 12)),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => live.running ? live.stop() : live.start(),
                  icon: Icon(live.running ? Icons.stop : Icons.play_arrow),
                  label: Text(live.running ? 'Stop' : 'Start'),
                ),
              ),
              const SizedBox(width: 10),
              DropdownButton<int>(
                value: Settings.I.intervalMs,
                dropdownColor: Dk.surface2,
                items: [
                  for (final v in Settings.intervals)
                    DropdownMenuItem(value: v, child: Text('≥ $v ms')),
                ],
                onChanged: (v) {
                  if (v != null) Settings.I.setInterval(v).then((_) => setState(() {}));
                },
              ),
              IconButton(
                tooltip: 'Reset sampel sesi',
                onPressed: live.resetSession,
                icon: const Icon(Icons.restart_alt),
              ),
            ]),
            const SizedBox(height: 4),
            const Text(
                'Refresh rate adalah jeda minimum; kecepatan nyata dibatasi adapter dan ECU.',
                style: TextStyle(color: Dk.muted, fontSize: 11.5)),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.15,
              children: [
                for (final p in [...Pids.live.map((d) => live.params[d.id]!), bat])
                  _card(p, live.intervalMs()),
              ],
            ),
            const SizedBox(height: 12),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Text('Grafik sampel nyata', style: TextStyle(color: Dk.pink)),
                  const Spacer(),
                  if (avail.isNotEmpty)
                    DropdownButton<int>(
                      value: chartSel?.def.id,
                      dropdownColor: Dk.surface2,
                      items: [
                        for (final p in avail)
                          DropdownMenuItem(value: p.def.id, child: Text(p.def.name)),
                      ],
                      onChanged: (v) => setState(() => _chartPid = v ?? _chartPid),
                    ),
                ]),
                SizedBox(
                  height: 190,
                  child: chartSel == null
                      ? const Center(child: Text('ECU tidak melaporkan parameter yang didukung.',
                          style: TextStyle(color: Dk.muted)))
                      : SampleChart(samples: chartSel.samples, unit: chartSel.def.unit),
                ),
                if (chartSel != null)
                  Text(
                      'Min ${chartSel.min?.toStringAsFixed(chartSel.def.decimals) ?? 'N/A'}'
                      ' · Maks ${chartSel.max?.toStringAsFixed(chartSel.def.decimals) ?? 'N/A'}'
                      ' · Rata-rata ${chartSel.avg?.toStringAsFixed(chartSel.def.decimals) ?? 'N/A'}'
                      ' ${chartSel.def.unit} (${chartSel.count} sampel)',
                      style: const TextStyle(color: Dk.muted, fontSize: 12)),
              ]),
            ),
            if (chartSel != null && chartSel.samples.isNotEmpty) ...[
              const SizedBox(height: 12),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Riwayat sampel sesi', style: TextStyle(color: Dk.pink)),
                  const SizedBox(height: 6),
                  for (final s in chartSel.samples.reversed.take(15))
                    Text('${hms(s.t)}   ${s.v.toStringAsFixed(chartSel.def.decimals)} ${chartSel.def.unit}',
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
                ]),
              ),
            ],
          ]),
        );
      },
    );
  }

  Widget _card(ParamState p, int intervalMs) {
    final fresh = p.time != null &&
        DateTime.now().difference(p.time!).inMilliseconds < intervalMs * 3 + 3000 &&
        p.status == PidStatus.valid;
    return Panel(
      padding: const EdgeInsets.all(10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(p.def.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Dk.muted, fontSize: 11.5))),
          Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                  color: fresh ? Dk.ok : Dk.surface2, shape: BoxShape.circle)),
        ]),
        const Spacer(),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(p.display,
              style: TextStyle(
                  fontSize: p.text != null ? 14 : 26,
                  fontWeight: FontWeight.w800,
                  color: p.value == null && p.text == null ? Dk.muted : Dk.text)),
        ),
        Text(p.def.unit, style: const TextStyle(color: Dk.pink, fontSize: 11.5)),
        const SizedBox(height: 4),
        Text(_statusText(p), style: TextStyle(color: _statusColor(p), fontSize: 11)),
        Text(p.time == null ? '—' : hms(p.time!),
            style: const TextStyle(color: Dk.muted, fontSize: 10.5)),
      ]),
    );
  }
}
