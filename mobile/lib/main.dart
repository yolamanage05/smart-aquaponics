import 'package:flutter/material.dart';
import 'api.dart';
import 'home.dart';
import 'theme.dart';
import 'widgets.dart';

void main() => runApp(const SmartCampusApp());

class SmartCampusApp extends StatelessWidget {
  const SmartCampusApp({super.key});

  @override
  Widget build(BuildContext context) =>
      MaterialApp(title: 'Smart Aquaponics', debugShowCheckedModeBanner: false, theme: appTheme, home: const LoginPage());
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // 10.0.2.2 = localhost laptop kalau dijalankan di emulator Android.
  final _server = TextEditingController(text: const String.fromEnvironment('SERVER_URL', defaultValue: 'http://10.0.2.2:3000'));
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true, _busy = false;
  String _error = '';

  @override
  void dispose() {
    _server.dispose();
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy) return;
    var url = _server.text.trim().replaceAll(RegExp(r'/+$'), '');
    if (!url.startsWith('http')) url = 'http://$url';
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final api = Api(url);
      await api.login(_user.text.trim(), _pass.text);
      if (!mounted) return;
      _pass.clear();
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HomePage(api: api, user: _user.text.trim())));
    } on ApiError catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Tidak bisa terhubung ke server. Cek alamat dan jaringan.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [bg, Color(0xFFD6E6FF)])),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 400),
                padding: const EdgeInsets.all(26),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26)),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Center(
                      child: CircleAvatar(radius: 28, backgroundColor: blue, child: Icon(Icons.home_outlined, color: Colors.white, size: 30))),
                  const SizedBox(height: 12),
                  const Text('Selamat Datang',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: navy)),
                  const Text('Masuk untuk memantau Smart Aquaponics.', textAlign: TextAlign.center, style: TextStyle(color: mute)),
                  const SizedBox(height: 22),
                  TextField(
                      controller: _server,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      decoration: const InputDecoration(labelText: 'Alamat server', prefixIcon: Icon(Icons.dns_outlined))),
                  const SizedBox(height: 12),
                  TextField(
                      controller: _user,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.person_outline))),
                  const SizedBox(height: 12),
                  TextField(
                      controller: _pass,
                      obscureText: _hide,
                      onSubmitted: (_) => _login(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                            tooltip: _hide ? 'Tampilkan password' : 'Sembunyikan password',
                            icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                            onPressed: () => setState(() => _hide = !_hide)),
                      )),
                  const SizedBox(height: 18),
                  BlueButton(_busy ? 'Menghubungkan...' : 'Masuk', onPressed: _busy ? null : _login),
                  if (_error.isNotEmpty)
                    Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(_error, textAlign: TextAlign.center, style: const TextStyle(color: bad))),
                  const SizedBox(height: 16),
                  const Text('Smart Aquaponics · Polman Babel', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: mute)),
                ]),
              ),
            ),
          ),
        ),
      );
}
