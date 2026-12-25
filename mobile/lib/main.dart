import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'api.dart';
import 'push.dart';

// Tampilan disamakan dengan web/src/main.jsx dan style.css.
const dev = {
  'irrigation': ['soil', 'Kelembapan tanah', '%', 'pump', 'Pompa', {'soilOn': 'Pompa hidup di bawah (%)', 'soilOff': 'Pompa mati di atas (%)'}],
  'feeder': ['feedPct', 'Stok pakan', '%', 'feeder', 'Dispenser', {'hour1': 'Jam pakan 1 (WIB)', 'hour2': 'Jam pakan 2 (WIB)', 'lowPct': 'Batas pakan menipis (%)'}],
  'aquaculture': ['turbidity', 'Kekeruhan air', ' NTU', 'filter', 'Filter', {'filterOn': 'Filter hidup di atas (NTU)', 'filterOff': 'Filter mati di bawah (NTU)'}],
  'waterlevel': ['level', 'Ketinggian air', '%', 'pump', 'Pompa', {'pumpOn': 'Pompa hidup di bawah (%)', 'pumpOff': 'Pompa mati di atas (%)'}],
};

ThemeData theme(Brightness b) {
  final d = b == Brightness.dark;
  final water = Color(d ? 0xFF5CC8D7 : 0xFF0B5563), card = Color(d ? 0xFF132A30 : 0xFFFFFFFF);
  final line = Color(d ? 0xFF2A4A51 : 0xFFC5DEDB), ink = Color(d ? 0xFFE4F2F0 : 0xFF10292E), bg = Color(d ? 0xFF0C1D21 : 0xFFEEF6F5);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
  return ThemeData(
    brightness: b,
    colorScheme: ColorScheme.fromSeed(seedColor: water, brightness: b)
        .copyWith(primary: water, onPrimary: card, secondary: Color(d ? 0xFF8FD16A : 0xFF3F7D20), surface: card, onSurface: ink, outline: line),
    scaffoldBackgroundColor: bg,
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: shape)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: shape, side: BorderSide(color: water))),
    inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: bg, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))),
  );
}

void main() => runApp(MaterialApp(
    title: 'Smart Aquaponics', debugShowCheckedModeBanner: false, theme: theme(Brightness.light), darkTheme: theme(Brightness.dark), home: const Login()));

Widget panel(BuildContext c, List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
        color: Theme.of(c).colorScheme.surface, border: Border.all(color: Theme.of(c).colorScheme.outline), borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));

Widget title(BuildContext c) =>
    Text('Smart Aquaponics', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Theme.of(c).colorScheme.primary));

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final server = TextEditingController(text: const String.fromEnvironment('SERVER_URL', defaultValue: 'http://10.0.2.2:3000'));
  final user = TextEditingController(), pass = TextEditingController();
  String error = '';
  bool busy = false;

  Future<void> login() async {
    if (busy) return;
    var url = server.text.trim().replaceAll(RegExp(r'/+$'), '');
    if (!url.startsWith('http')) url = 'http://$url';
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final api = Api(url);
      await api.login(user.text.trim(), pass.text);
      if (!mounted) return;
      pass.clear();
      await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => Dashboard(api)));
    } on ApiError catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Server tidak terjangkau';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(TextEditingController c, String label, {bool hide = false}) => Padding(
      padding: const EdgeInsets.only(top: 12), child: TextField(controller: c, obscureText: hide, autocorrect: false, decoration: InputDecoration(labelText: label)));

  @override
  Widget build(BuildContext context) => Scaffold(
      body: Center(
          child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: panel(context, [
                title(context),
                field(server, 'Alamat server'),
                field(user, 'Username'),
                field(pass, 'Password', hide: true),
                const SizedBox(height: 16),
                FilledButton(onPressed: busy ? null : login, child: const Text('Masuk')),
                Text(error, style: const TextStyle(color: Color(0xFFD94A3A))),
              ]))));
}

class Dashboard extends StatefulWidget {
  const Dashboard(this.api, {super.key});
  final Api api;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  Map<String, dynamic>? state;
  final history = <String, List<double>>{};
  Timer? timer;
  WebSocket? ws;
  bool loading = false, connecting = false, left = false, lost = false;

  @override
  void initState() {
    super.initState();
    load();
    connect();
    startPush();
    timer = Timer.periodic(const Duration(seconds: 10), (_) {
      load();
      if (ws == null || ws!.readyState == WebSocket.closed) connect();
    });
  }

  @override
  void dispose() {
    left = true;
    timer?.cancel();
    ws?.close();
    super.dispose();
  }

  Future<void> connect() async {
    if (connecting || left) return;
    connecting = true;
    try {
      final url = '${widget.api.baseUrl.replaceFirst('http', 'ws')}/ws?token=${widget.api.token}';
      final socket = await WebSocket.connect(url).timeout(const Duration(seconds: 6));
      if (left) {
        socket.close();
      } else {
        ws = socket..listen((_) => load(), onError: (_) {});
      }
    } catch (_) {
      // Dicoba lagi oleh timer.
    } finally {
      connecting = false;
    }
  }

  void leave() {
    if (left || !mounted) return;
    left = true;
    Navigator.pop(context);
  }

  Future<void> load() async {
    if (loading || left) return;
    loading = true;
    try {
      final s = await widget.api.state();
      for (final id in dev.keys) {
        final h = await widget.api.history(id, 600);
        history[id] = [for (final x in h) (x[dev[id]![0]] as num).toDouble()];
      }
      state = s;
      lost = false;
    } on Unauthorized {
      leave();
    } catch (_) {
      lost = true;
    } finally {
      loading = false;
      if (mounted) setState(() {});
    }
  }

  Future<bool> run(Future<void> Function() action, String done) async {
    var ok = false;
    var message = done;
    try {
      await action();
      ok = true;
      load();
    } on Unauthorized {
      leave();
      return false;
    } catch (e) {
      message = e is ApiError ? e.message : 'Server tidak terjangkau';
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    return ok;
  }

  Future<void> settings(String id, Map<String, dynamic> current) async {
    final labels = dev[id]![5] as Map<String, String>;
    final values = {for (final k in labels.keys) k: '${current[k]}'};
    await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: const Text('Pengaturan'),
              content: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final e in labels.entries)
                  TextFormField(
                      initialValue: values[e.key],
                      keyboardType: TextInputType.number,
                      onChanged: (v) => values[e.key] = v,
                      decoration: InputDecoration(labelText: e.value)),
              ])),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Batal')),
                FilledButton(
                    onPressed: () async {
                      if (await run(() => widget.api.config(id, values), 'Pengaturan disimpan') && dialog.mounted) Navigator.pop(dialog);
                    },
                    child: const Text('Simpan pengaturan')),
              ],
            ));
  }

  Widget card(String id, Map<String, dynamic> d) {
    final info = dev[id]!, colors = Theme.of(context).colorScheme;
    final act = info[3] as String, data = d['data'] as Map<String, dynamic>, auto = d['mode'] == 'AUTO';
    void send(String key, String value) => run(() => widget.api.command(id, key, value), 'Perintah dikirim');
    Widget button(String text, bool filled, VoidCallback? onTap) =>
        filled ? FilledButton(onPressed: onTap, child: Text(text)) : OutlinedButton(onPressed: onTap, child: Text(text));
    return panel(context, [
      Row(children: [
        Expanded(child: Text('${d['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        Text(d['online'] == true ? 'Online' : 'Offline', style: TextStyle(color: d['online'] == true ? colors.secondary : const Color(0xFFD94A3A))),
      ]),
      const SizedBox(height: 8),
      Text('${info[1]}'),
      Text('${data[info[0]]}${info[2]}', style: TextStyle(fontSize: 42, fontWeight: FontWeight.bold, color: colors.primary)),
      SizedBox(height: 80, child: CustomPaint(painter: Chart(history[id] ?? [], colors.secondary))),
      const SizedBox(height: 8),
      Text('${info[4]}: ${data[act] == 'ON' ? 'Hidup' : 'Mati'}'),
      Wrap(spacing: 8, children: [
        button('Otomatis', auto, () => send('mode', 'AUTO')),
        button('Manual', !auto, () => send('mode', 'MANUAL')),
        if (id == 'feeder')
          button('Beri pakan', true, () => send(act, 'ON'))
        else ...[
          button('Hidupkan', false, auto ? null : () => send(act, 'ON')),
          button('Matikan', false, auto ? null : () => send(act, 'OFF')),
        ],
      ]),
      Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => settings(id, d['cfg']), child: const Text('▸ Pengaturan'))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = state;
    final alerts = s?['alerts'] as List? ?? [];
    return Scaffold(
        body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(20), children: [
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
        title(context),
        OutlinedButton(
            onPressed: () async {
              await stopPush();
              await widget.api.logout();
              leave();
            },
            child: const Text('Keluar')),
      ]),
      const SizedBox(height: 12),
      if (lost) const Text('Server tidak terjangkau', style: TextStyle(color: Color(0xFFD94A3A))),
      if (s == null) const Text('Memuat data...') else ...[
        for (final e in (s['devices'] as Map<String, dynamic>).entries)
          if (dev.containsKey(e.key)) card(e.key, e.value),
        const Text('Notifikasi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        if (alerts.isEmpty) const Text('Belum ada peringatan.'),
        for (final a in alerts.take(10))
          Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('${DateTime.fromMillisecondsSinceEpoch((a['t'] as num).toInt()).toString().substring(0, 19)}  ${a['msg']}',
                  style: TextStyle(color: a['level'] == 'bad' ? const Color(0xFFD94A3A) : const Color(0xFFB86E00)))),
      ],
    ])));
  }
}

class Chart extends CustomPainter {
  Chart(this.values, this.color);
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final top = max(100.0, values.reduce(max));
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = i / (values.length - 1) * size.width, y = size.height - values[i] / top * (size.height - 4);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(path, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(Chart old) => true;
}
