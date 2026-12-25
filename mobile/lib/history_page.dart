import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'devices.dart';
import 'theme.dart';
import 'widgets.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.api, required this.onUnauthorized});
  final Api api;
  final VoidCallback onUnauthorized;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  Device _device = devices.first;
  int _range = 86400;
  bool _table = false, _loading = true;
  List<Map<String, dynamic>> _data = [];
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() => _loading = true);
    var result = <Map<String, dynamic>>[];
    try {
      result = await widget.api.history(_device.id, _range);
    } on Unauthorized {
      widget.onUnauthorized();
      return;
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal memuat riwayat.')));
    }
    if (!mounted || request != _request) return;
    setState(() {
      _data = result;
      _loading = false;
    });
  }

  List<String> get _columns => _data.isEmpty ? [] : _data.first.keys.where((k) => k != 't').toList();

  Future<void> _copyCsv() async {
    final cols = _columns;
    final rows = [
      ['waktu', ...cols].join(','),
      for (final r in _data)
        [DateTime.fromMillisecondsSinceEpoch(r['t'] as int).toUtc().toIso8601String(), for (final c in cols) r[c]].join(','),
    ];
    await Clipboard.setData(ClipboardData(text: rows.join('\n')));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('CSV disalin ke clipboard')));
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(14), children: [
        const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text('Data sensor perangkat dalam bentuk grafik atau tabel.', style: TextStyle(color: mute))),
        Box(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Subsistem', style: TextStyle(color: mute)),
            DropdownButton<Device>(
              isExpanded: true,
              value: _device,
              items: [for (final d in devices) DropdownMenuItem(value: d, child: Text(d.name))],
              onChanged: (d) {
                _device = d!;
                _data = [];
                _load();
              },
            ),
            const SizedBox(height: 10),
            const Text('Rentang waktu', style: TextStyle(color: mute)),
            DropdownButton<int>(
              isExpanded: true,
              value: _range,
              items: const [
                DropdownMenuItem(value: 600, child: Text('10 menit terakhir')),
                DropdownMenuItem(value: 3600, child: Text('1 jam terakhir')),
                DropdownMenuItem(value: 86400, child: Text('24 jam terakhir')),
              ],
              onChanged: (v) {
                _range = v!;
                _load();
              },
            ),
            const SizedBox(height: 10),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [ButtonSegment(value: false, label: Text('Grafik')), ButtonSegment(value: true, label: Text('Tabel'))],
              selected: {_table},
              onSelectionChanged: (s) => setState(() => _table = s.first),
            ),
            const SizedBox(height: 8),
            Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
              TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Muat ulang')),
              OutlinedButton.icon(onPressed: _loading || _data.isEmpty ? null : _copyCsv, icon: const Icon(Icons.copy), label: const Text('Salin CSV')),
            ]),
          ]),
        ),
        Box(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : !_table
                  ? LineGraph(_data, _device.chartKey)
                  : _data.isEmpty
                      ? const Center(child: Text('Belum ada data pada rentang ini.', style: TextStyle(color: mute)))
                      : SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columns: [const DataColumn(label: Text('Waktu')), for (final c in _columns) DataColumn(label: Text(c))],
                            rows: [
                              for (final r in _data.reversed.take(200))
                                DataRow(cells: [DataCell(Text(clock(r['t'] as num))), for (final c in _columns) DataCell(Text('${r[c]}'))]),
                            ],
                          ),
                        ),
        ),
      ]);
}
