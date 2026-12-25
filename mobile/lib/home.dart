import 'dart:async';
import 'dart:io';
import 'push.dart';
import 'package:flutter/material.dart';
import 'api.dart';
import 'device_page.dart';
import 'devices.dart';
import 'history_page.dart';
import 'theme.dart';
import 'widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.api, required this.user});
  final Api api;
  final String user;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // Urutan menu sama dengan web: 0 Dashboard, 1-4 perangkat, 5 Riwayat, 6 Notifikasi, 7 Pengaturan.
  int _page = 0;
  Map<String, dynamic>? _state;
  Timer? _timer;
  WebSocket? _ws;
  bool _loading = false, _lost = false, _left = false;
  num _seen = 0, _viewSeen = 0;
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    _poll();
    _connect();
    startPush();
    // Cadangan bila WebSocket terputus, sekaligus memperbarui status offline.
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      _poll();
      if (_ws == null || _ws!.readyState == WebSocket.closed) _connect();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ws?.close();
    super.dispose();
  }

  bool _connecting = false;
  Future<void> _connect() async {
    if (_connecting || _left) return;
    _connecting = true;
    try {
      final url = '${widget.api.baseUrl.replaceFirst('http', 'ws')}/ws?token=${widget.api.token}';
      final ws = await WebSocket.connect(url).timeout(const Duration(seconds: 6));
      if (!mounted || _left) {
        ws.close();
        return;
      }
      _ws = ws;
      ws.listen((_) => _poll(), onError: (_) {});
    } catch (_) {
      // Dicoba lagi oleh timer.
    } finally {
      _connecting = false;
    }
  }

  Future<void> _poll() async {
    if (_loading || _left) return;
    _loading = true;
    try {
      final s = await widget.api.state();
      if (!mounted) return;
      setState(() {
        _state = s;
        _lost = false;
        _tick++;
        if (_page == 6) _markSeen();
      });
    } on Unauthorized {
      _leave();
    } catch (_) {
      if (mounted) setState(() => _lost = true);
    } finally {
      _loading = false;
    }
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    _timer?.cancel();
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _logout() async {
    await stopPush();
    await widget.api.logout();
    _leave();
  }

  void _markSeen() {
    for (final a in _state?['alerts'] as List? ?? []) {
      if ((a['t'] as num) > _seen) _seen = a['t'] as num;
    }
  }

  void _go(int i) => setState(() {
        if (i == 6) {
          _viewSeen = _seen;
          _page = i;
          _markSeen();
        } else {
          _page = i;
        }
      });

  static const _titles = ['Dashboard', 'Smart Irrigation', 'Smart Fish Feeder', 'Smart Aquaculture', 'Water Level', 'Riwayat Data', 'Notifikasi', 'Pengaturan'];
  static const _icons = [Icons.dashboard_outlined, Icons.grass, Icons.set_meal, Icons.water_drop_outlined, Icons.waves, Icons.history, Icons.notifications_outlined, Icons.settings_outlined];

  @override
  Widget build(BuildContext context) {
    final s = _state;
    final devs = s?['devices'] as Map<String, dynamic>?;
    final alerts = s?['alerts'] as List? ?? [];
    final unread = alerts.where((a) => (a['t'] as num) > _seen).length;
    final online = devs == null || _lost ? 0 : devs.values.where((d) => d['online'] == true).length;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _page != 0) _go(0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_titles[_page], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          actions: [
            Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(child: Tag(online > 0, label: online > 0 ? 'ESP32 $online/4' : 'ESP32 Offline'))),
          ],
        ),
        drawer: _drawer(unread),
        body: Column(children: [
          if (_lost)
            Container(
                width: double.infinity,
                color: bad,
                padding: const EdgeInsets.all(8),
                child: const Text('Koneksi ke server terputus. Mencoba lagi...',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white))),
          Expanded(child: devs == null ? const Center(child: CircularProgressIndicator()) : _body(devs, alerts)),
        ]),
      ),
    );
  }

  Widget _desc(String text) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(text, style: const TextStyle(color: mute)));

  Widget _drawer(int unread) => Drawer(
        child: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [navy, navy2])),
          child: SafeArea(
            child: Column(children: [
              const ListTile(
                leading: CircleAvatar(backgroundColor: Colors.white, child: Icon(Icons.home_outlined, color: blue)),
                title: Text('Smart Aquaponics', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                subtitle: Text('Polman Babel', style: TextStyle(color: Colors.white70)),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.symmetric(horizontal: 12), children: [
                  for (var i = 0; i < _titles.length; i++) ...[
                    if (i == 5) const Divider(color: Colors.white24),
                    // Material sendiri supaya warna item terpilih terlihat di atas gradasi.
                    Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        selected: _page == i,
                        selectedTileColor: Colors.white,
                        selectedColor: blue,
                        iconColor: const Color(0xFFCFE0FF),
                        textColor: const Color(0xFFCFE0FF),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        leading: Icon(_icons[i]),
                        title: Text(_titles[i]),
                        trailing: i == 6 && unread > 0 ? Badge(label: Text('$unread')) : null,
                        onTap: () {
                          Navigator.pop(context);
                          _go(i);
                        },
                      ),
                    ),
                  ],
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Expanded(child: Text('Masuk sebagai\n${widget.user}', style: const TextStyle(color: Colors.white70))),
                  OutlinedButton(onPressed: _logout, style: OutlinedButton.styleFrom(foregroundColor: Colors.white), child: const Text('Keluar')),
                ]),
              ),
            ]),
          ),
        ),
      );

  Widget _body(Map<String, dynamic> devs, List<dynamic> alerts) {
    if (_page >= 1 && _page <= 4) {
      final d = devices[_page - 1];
      return DevicePage(
          key: ValueKey(d.id), api: widget.api, device: d, state: devs[d.id] as Map<String, dynamic>, tick: _tick, refresh: _poll, onUnauthorized: _leave);
    }
    if (_page == 5) return HistoryPage(api: widget.api, onUnauthorized: _leave);

    final List<Widget> children;
    if (_page == 6) {
      children = [Box(child: AlertList(alerts, _viewSeen))];
    } else if (_page == 7) {
      children = [
        Box(
          title: 'Status perangkat',
          child: Column(children: [
            for (final d in devs.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${d['name']}'),
                subtitle: Text('Update ${ago(d['lastSeen'] as num)} · Mode ${words[d['mode']] ?? '-'}'),
                trailing: Tag(d['online'] == true),
              ),
          ]),
        ),
        Box(
          title: 'Akun',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Masuk sebagai ${widget.user}'),
            Text('Server: ${widget.api.baseUrl}', style: const TextStyle(color: mute)),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _logout, child: const Text('Keluar')),
          ]),
        ),
      ];
    } else {
      children = _dashboard(devs, alerts);
    }
    return ListView(key: ValueKey(_page), padding: const EdgeInsets.all(14), children: [
      _desc(const {
        0: 'Ringkasan kondisi seluruh subsistem kampus.',
        6: 'Peringatan kondisi tidak normal.',
        7: 'Status perangkat dan akun.',
      }[_page]!),
      ...children,
    ]);
  }

  List<Widget> _dashboard(Map<String, dynamic> devs, List<dynamic> alerts) {
    Widget stat(IconData icon, String value, String label) => Expanded(
          child: Box(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: blue),
              Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: navy)),
              Text(label, style: const TextStyle(fontSize: 12, color: mute)),
            ]),
          ),
        );
    return [
      Row(children: [
        stat(Icons.wifi, '${devs.values.where((d) => d['online'] == true).length}/4', 'Perangkat online'),
        const SizedBox(width: 14),
        stat(Icons.grass, '${devs['irrigation']['data']['soil']}%', 'Kelembapan tanah'),
      ]),
      Row(children: [
        stat(Icons.waves, '${devs['waterlevel']['data']['level']}%', 'Ketinggian air'),
        const SizedBox(width: 14),
        stat(Icons.notifications_outlined, '${alerts.length}', 'Peringatan aktif'),
      ]),
      for (var i = 0; i < devices.length; i++) _summary(i, devs[devices[i].id] as Map<String, dynamic>),
      Box(title: 'Notifikasi terbaru', child: AlertList(alerts.take(4).toList(), _seen)),
    ];
  }

  Widget _summary(int i, Map<String, dynamic> s) {
    final d = devices[i];
    final data = s['data'] as Map<String, dynamic>;
    return Box(
      onTap: () => _go(i + 1),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(backgroundColor: blue, child: Icon(d.icon, color: Colors.white)),
          const SizedBox(width: 11),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('Update ${ago(s['lastSeen'] as num)}', style: const TextStyle(fontSize: 12, color: mute)),
          ])),
          Tag(s['online'] == true),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, children: [
          Metric(d.title, '${data[d.chartKey]} ${d.unit}'),
          for (final m in d.metrics.take(2)) Metric(m.$2, format(m.$3, data[m.$1])),
        ]),
      ]),
    );
  }
}
