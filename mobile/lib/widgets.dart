import 'package:flutter/material.dart';
import 'devices.dart';
import 'theme.dart';

/// Tombol gradasi biru, sama dengan .btn di web.
class BlueButton extends StatelessWidget {
  const BlueButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onPressed == null ? .6 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [blue, blue2]), borderRadius: BorderRadius.circular(11)),
          child: TextButton(
            onPressed: onPressed,
            style: TextButton.styleFrom(foregroundColor: Colors.white, disabledForegroundColor: Colors.white),
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      );
}

class Box extends StatelessWidget {
  const Box({super.key, this.title, this.trailing, required this.child, this.onTap});
  final String? title;
  final Widget? trailing;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(children: [
                      Expanded(child: Text(title!, style: const TextStyle(fontWeight: FontWeight.w700, color: navy))),
                      if (trailing != null) trailing!,
                    ]),
                  ),
                child,
              ]),
            ),
          ),
        ),
      );
}

class Tag extends StatelessWidget {
  const Tag(this.online, {super.key, this.label});
  final bool online;
  final String? label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: (online ? ok : bad).withValues(alpha: .1), borderRadius: BorderRadius.circular(99)),
        child: Text(label ?? (online ? 'Online' : 'Offline'),
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: online ? ok : bad)),
      );
}

class Metric extends StatelessWidget {
  const Metric(this.label, this.value, {super.key, this.danger = false});
  final String label, value;
  final bool danger;

  @override
  Widget build(BuildContext context) => Container(
        width: 130,
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(color: sky, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11.5, color: mute)),
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: danger ? bad : navy)),
        ]),
      );
}

class AlertList extends StatelessWidget {
  const AlertList(this.alerts, this.seen, {super.key});
  final List<dynamic> alerts;
  final num seen;

  @override
  Widget build(BuildContext context) {
    if (alerts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Column(children: [
          Icon(Icons.check_circle_outline, color: ok, size: 40),
          SizedBox(height: 8),
          Text('Semua normal. Belum ada peringatan.', style: TextStyle(color: mute)),
        ]),
      );
    }
    return Column(children: [
      for (final a in alerts) _item(a as Map<String, dynamic>),
    ]);
  }

  Widget _item(Map<String, dynamic> a) {
    final isNew = (a['t'] as num) > seen;
    final color = a['level'] == 'bad' ? bad : warn;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 9),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isNew ? color.withValues(alpha: .07) : bg,
          border: Border(left: BorderSide(color: isNew ? color : line, width: 4)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${isNew ? 'Baru · ' : ''}${a['msg']}',
              style: TextStyle(fontWeight: isNew ? FontWeight.w700 : FontWeight.w400, color: isNew ? ink : mute)),
          Text(dateTime(a['t'] as num), style: const TextStyle(fontSize: 12, color: mute)),
        ]),
      ),
    );
  }
}

class LineGraph extends StatelessWidget {
  const LineGraph(this.data, this.field, {super.key});
  final List<Map<String, dynamic>> data;
  final String field;

  @override
  Widget build(BuildContext context) {
    if (data.length < 2) {
      return const SizedBox(
          height: 180, child: Center(child: Text('Belum cukup data untuk grafik.', style: TextStyle(color: mute))));
    }
    return Column(children: [
      SizedBox(height: 180, width: double.infinity, child: CustomPaint(painter: _LinePainter(data, field))),
      const SizedBox(height: 6),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(clock(data.first['t'] as num), style: const TextStyle(fontSize: 12, color: mute)),
        Text(clock(data.last['t'] as num), style: const TextStyle(fontSize: 12, color: mute)),
      ]),
    ]);
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.data, this.field);
  final List<Map<String, dynamic>> data;
  final String field;

  @override
  void paint(Canvas canvas, Size size) {
    final values = [for (final d in data) (d[field] as num).toDouble()];
    var lo = values.reduce((a, b) => a < b ? a : b);
    var hi = values.reduce((a, b) => a > b ? a : b);
    if (hi == lo) {
      hi++;
      lo--;
    }
    final t0 = (data.first['t'] as num).toDouble();
    final span = (data.last['t'] as num) - t0;
    final grid = Paint()..color = line;
    for (final f in [.1, .5, .9]) {
      canvas.drawLine(Offset(0, size.height * f), Offset(size.width, size.height * f), grid);
    }
    final path = Path();
    for (var i = 0; i < data.length; i++) {
      final x = ((data[i]['t'] as num) - t0) / (span == 0 ? 1 : span) * size.width;
      final y = size.height * (.9 - (values[i] - lo) / (hi - lo) * .8);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = blue2.withValues(alpha: .15));
    canvas.drawPath(
        path,
        Paint()
          ..color = blue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2);
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.data != data || old.field != field;
}
