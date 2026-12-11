import 'package:flutter/material.dart';

import 'splash/sancharie_splash.dart';

/// Demo host. In the real Sancharie app only the `home:` line changes:
/// wrap the existing first screen in SancharieSplashGate and pass the
/// existing start-up work as `init`. See INTEGRATION.md.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final params =
      Uri.base.queryParameters; // web demo switches: ?delay=ms&fail=1&warm=1
  final delay = int.tryParse(params['delay'] ?? '') ?? 600;
  final fail = params['fail'] == '1';
  final warm = params['warm'] == '1';
  runApp(
    DemoApp(
      delay: Duration(milliseconds: delay),
      fail: fail,
      warm: warm,
    ),
  );
}

class DemoApp extends StatelessWidget {
  const DemoApp({
    super.key,
    required this.delay,
    this.fail = false,
    this.warm = false,
  });
  final Duration delay;
  final bool fail;
  final bool warm;

  @override
  Widget build(BuildContext context) {
    var attempts = 0;
    return MaterialApp(
      title: 'Sancharie',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFFF6B423),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFFF6B423),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: SancharieSplashGate(
        forceCold: warm ? false : null,
        init: () async {
          attempts++;
          await Future<void>.delayed(delay);
          if (fail && attempts == 1) throw StateError('network unavailable');
        },
        child: const DemoHome(),
      ),
    );
  }
}

class DemoHome extends StatelessWidget {
  const DemoHome({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sancharie')),
    body: const Center(child: Text('Book Bus Tickets', key: ValueKey('home'))),
  );
}
