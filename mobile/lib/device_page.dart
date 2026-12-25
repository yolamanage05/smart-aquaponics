import 'package:flutter/material.dart';
import 'api.dart';
import 'devices.dart';
import 'theme.dart';
import 'widgets.dart';

class DevicePage extends StatefulWidget {
  const DevicePage(
      {super.key, required this.api, required this.device, required this.state, required this.tick, required this.refresh, required this.onUnauthorized});
  final Api api;
  final Device device;
  final Map<String, dynamic> state;
  final int tick;
  final Future<void> Function() refresh;
  final VoidCallback onUnauthorized;

  @override
  State<DevicePage> createState() => _DevicePageState();
}

class _DevicePageState extends State<DevicePage> {
  int _range = 600;
  List<Map<String, dynamic>> _history = [];
  late final Map<String, TextEditingController> _fields = {for (final c in widget.device.config) c.$1: TextEditingController()};
  // Kolom yang sedang diubah pengguna tidak ditimpa data dari server.
  final Set<String> _edited = {};

  @override
  void initState() {
    super.initState();
    _fill();
    _loadHistory();
  }

  @override
  void didUpdateWidget(DevicePage old) {
    super.didUpdateWidget(old);
    _fill();
    if (old.tick != widget.tick) _loadHistory();
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill() {
    final cfg = widget.state['cfg'] as Map<String, dynamic>;
    for (final e in _fields.entries) {
      if (!_edited.contains(e.key)) e.value.text = '${cfg[e.key]}';
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on Unauthorized {
      widget.onUnauthorized();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal menghubungi server.')));
    }
  }

  Future<void> _loadHistory() async {
    final range = _range;
    try {
      final h = await widget.api.history(widget.device.id, range);
      if (mounted && range == _range) setState(() => _history = h);
    } on Unauthorized {
      widget.onUnauthorized();
    } catch (_) {
      // Status koneksi sudah ditampilkan oleh halaman utama.
    }
  }

  Future<void> _save() => _run(() async {
        await widget.api.config(widget.device.id, {for (final e in _fields.entries) e.key: e.value.text.trim().replaceAll(',', '.')});
        _edited.clear();
        await widget.refresh();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tersimpan')));
      });

  @override
  Widget build(BuildContext context) {
    final d = widget.device;
    final s = widget.state;
    final data = s['data'] as Map<String, dynamic>;
    return ListView(padding: const EdgeInsets.all(14), children: [
      Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(d.desc, style: const TextStyle(color: mute))),
      Box(
        title: d.title,
        trailing: Tag(s['online'] == true),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${data[d.chartKey]} ${d.unit}', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: navy)),
          if (d.percent)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: LinearProgressIndicator(
                  value: ((data[d.chartKey] as num) / 100).clamp(0, 1).toDouble(),
                  minHeight: 9,
                  backgroundColor: sky,
                  borderRadius: BorderRadius.circular(9)),
            ),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final m in d.metrics) Metric(m.$2, format(m.$3, data[m.$1]), danger: m.$1 == 'stall' && data[m.$1] == true),
          ]),
        ]),
      ),
      Box(
        title: 'Kontrol perangkat',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final c in d.controls)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, children: [
                Text(c.$3, style: const TextStyle(fontWeight: FontWeight.w600)),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  emptySelectionAllowed: true,
                  segments: [for (final v in c.$2) ButtonSegment(value: v, label: Text(words[v]!))],
                  selected: {'${c.$1 == 'mode' ? s['mode'] : data[c.$1]}'},
                  // Mengetuk pilihan yang sudah aktif tetap mengirim perintah, seperti di web.
                  onSelectionChanged: (sel) => _run(() async {
                    final value = sel.isEmpty ? '${c.$1 == 'mode' ? s['mode'] : data[c.$1]}' : sel.first;
                    await widget.api.command(d.id, c.$1, value);
                    await widget.refresh();
                  }),
                ),
              ]),
            ),
          const Text('Perintah dikirim ke ESP32 pada pengiriman data berikutnya.', style: TextStyle(fontSize: 12, color: mute)),
        ]),
      ),
      Box(
        title: 'Riwayat ${d.title.toLowerCase()}',
        child: Column(children: [
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: 600, label: Text('10 mnt')), ButtonSegment(value: 3600, label: Text('1 jam')), ButtonSegment(value: 86400, label: Text('24 jam'))],
            selected: {_range},
            onSelectionChanged: (sel) {
              setState(() => _range = sel.first);
              _loadHistory();
            },
          ),
          const SizedBox(height: 10),
          LineGraph(_history, d.chartKey),
        ]),
      ),
      Box(
        title: 'Ambang batas',
        trailing: BlueButton('Simpan', onPressed: _save),
        child: Column(children: [
          for (final c in d.config)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextField(
                  controller: _fields[c.$1],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => _edited.add(c.$1),
                  decoration: InputDecoration(labelText: c.$2)),
            ),
        ]),
      ),
    ]);
  }
}
