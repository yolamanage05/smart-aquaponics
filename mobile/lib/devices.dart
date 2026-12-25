import 'package:flutter/material.dart';

/// Definisi 4 subsistem, sama dengan objek DEV di public/index.html.
class Device {
  const Device(this.id, this.name, this.icon, this.desc,
      {required this.chartKey, required this.chartLabel, required this.title, required this.unit,
      this.percent = false, required this.metrics, required this.controls, required this.config});
  final String id, name, desc, chartKey, chartLabel, title, unit;
  final IconData icon;
  final bool percent;
  final List<(String, String, String)> metrics; // field, label, satuan/jenis
  final List<(String, List<String>, String)> controls; // key, pilihan, label
  final List<(String, String)> config; // field, label
}

const devices = <Device>[
  Device('irrigation', 'Smart Irrigation', Icons.grass, 'Pantau kelembapan tanah dan pompa penyiraman.',
      chartKey: 'soil', chartLabel: 'Kelembapan tanah (%)', title: 'Kelembapan tanah', unit: '%', percent: true,
      metrics: [('pump', 'Pompa', 'e')],
      controls: [('mode', ['AUTO', 'MANUAL'], 'Mode'), ('pump', ['ON', 'OFF'], 'Pompa')],
      config: [('soilOn', 'Pompa hidup di bawah (%)'), ('soilOff', 'Pompa mati di atas (%)')]),
  Device('feeder', 'Smart Fish Feeder', Icons.set_meal, 'Pantau stok pakan dan beri pakan ikan.',
      chartKey: 'feedPct', chartLabel: 'Stok pakan (%)', title: 'Stok pakan', unit: '%', percent: true,
      metrics: [('feeder', 'Dispenser', 'e')],
      controls: [('mode', ['AUTO', 'MANUAL'], 'Mode'), ('feeder', ['ON'], 'Dispenser')],
      config: [('hour1', 'Jadwal pakan 1 (jam WIB)'), ('hour2', 'Jadwal pakan 2 (jam WIB)'), ('lowPct', 'Batas pakan menipis (%)')]),
  Device('aquaculture', 'Smart Aquaculture', Icons.water_drop_outlined, 'Pantau kekeruhan air dan filter kolam.',
      chartKey: 'turbidity', chartLabel: 'Kekeruhan (NTU)', title: 'Kekeruhan', unit: 'NTU', percent: false,
      metrics: [('filter', 'Filter', 'e')],
      controls: [('mode', ['AUTO', 'MANUAL'], 'Mode'), ('filter', ['ON', 'OFF'], 'Filter')],
      config: [('filterOn', 'Filter hidup di atas (NTU)'), ('filterOff', 'Filter mati di bawah (NTU)')]),
  Device('waterlevel', 'Water Level Controller', Icons.waves, 'Pantau ketinggian air dan pompa pengisian.',
      chartKey: 'level', chartLabel: 'Ketinggian air (%)', title: 'Ketinggian air', unit: '%', percent: true,
      metrics: [('pump', 'Pompa', 'e')],
      controls: [('mode', ['AUTO', 'MANUAL'], 'Mode'), ('pump', ['ON', 'OFF'], 'Pompa')],
      config: [('pumpOn', 'Pompa hidup di bawah (%)'), ('pumpOff', 'Pompa mati di atas (%)')]),
];

const words = {'OPEN': 'Buka', 'CLOSED': 'Tutup', 'ON': 'Hidup', 'OFF': 'Mati', 'AUTO': 'Auto', 'MANUAL': 'Manual'};

String format(String kind, dynamic v) {
  switch (kind) {
    case 'e':
      return words[v] ?? '$v';
    case 'b':
      return v == true ? 'Terhalang' : 'Aman';
    case 'p':
      return v == true ? 'Ada' : 'Kosong';
    default:
      return '$v $kind';
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

String clock(num ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms.toInt());
  return '${_two(d.hour)}.${_two(d.minute)}.${_two(d.second)}';
}

String dateTime(num ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms.toInt());
  return '${d.day}/${d.month}/${d.year}, ${clock(ms)}';
}

String ago(num ms) {
  if (ms == 0) return 'belum ada data';
  final s = ((DateTime.now().millisecondsSinceEpoch - ms) / 1000).round().clamp(0, 1 << 31);
  return s < 60 ? '$s detik lalu' : '${(s / 60).round()} menit lalu';
}
