import 'dart:async';
import 'package:flutter/material.dart';
import '../app/app_state.dart';
import '../core/obd/command_guard.dart';
import '../core/elm/elm_adapter.dart';
import 'theme.dart';

class TerminalPage extends StatefulWidget {
  const TerminalPage({super.key});
  @override
  State<TerminalPage> createState() => _TerminalPageState();
}

class _TerminalPageState extends State<TerminalPage> {
  final _ctl = TextEditingController();
  StreamSubscription<LogEntry>? _sub;
  String _warn = '';

  @override
  void initState() {
    super.initState();
    _sub = AppState.conn.adapter?.logStream.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _send() {
    final a = AppState.conn.adapter;
    final cmd = _ctl.text.trim();
    if (a == null || cmd.isEmpty) return;
    final deny = CommandGuard.check(cmd);
    if (deny != null) {
      setState(() => _warn = deny);
      return;
    }
    setState(() => _warn = '');
    _ctl.clear();
    a.send(cmd, timeout: const Duration(seconds: 10));
  }

  String _ts(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:'
      '${t.second.toString().padLeft(2, '0')}.${t.millisecond.toString().padLeft(3, '0')}';

  @override
  Widget build(BuildContext context) {
    final logs = AppState.conn.adapter?.logs ?? const <LogEntry>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Terminal')),
      body: Column(children: [
        Expanded(
          child: logs.isEmpty
              ? const Center(
                  child: Text('Belum ada komunikasi.', style: TextStyle(color: Dk.muted)))
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: logs.length,
                  itemBuilder: (_, i) {
                    final e = logs[logs.length - 1 - i];
                    final (prefix, color) = switch (e.kind) {
                      LogKind.tx => ('TX ', Dk.pink),
                      LogKind.rx => ('RX ', Dk.text),
                      LogKind.timeout => ('TMO', Dk.warn),
                      LogKind.error => ('ERR', Dk.err),
                      LogKind.info => ('INF', Dk.muted),
                    };
                    return Text('${_ts(e.time)} $prefix ${e.text}',
                        style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: color));
                  },
                ),
        ),
        if (_warn.isNotEmpty)
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(_warn, style: const TextStyle(color: Dk.warn, fontSize: 12))),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _ctl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                    hintText: 'Perintah, mis. ATDP atau 0100', border: OutlineInputBorder()),
                onSubmitted: (_) => _send(),
              ),
            ),
            IconButton(onPressed: _send, icon: const Icon(Icons.send, color: Dk.pink)),
          ]),
        ),
      ]),
    );
  }
}
