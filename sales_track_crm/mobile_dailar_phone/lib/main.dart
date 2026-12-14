import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/home_dialer_screen.dart';
import 'screens/in_call_screen.dart';
import 'services/dialer_service.dart';
import 'theme/oneplus_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: OnePlusColors.surfaceDark,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const Phone11RApp());
}

class Phone11RApp extends StatefulWidget {
  const Phone11RApp({super.key});

  @override
  State<Phone11RApp> createState() => _Phone11RAppState();
}

class _Phone11RAppState extends State<Phone11RApp> {
  final DialerService _service = DialerService();

  @override
  void initState() {
    super.initState();
    _service.init();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Phone 11R',
      debugShowCheckedModeBanner: false,
      theme: buildOnePlusDarkTheme(),
      home: AnimatedBuilder(
        animation: _service,
        builder: (context, _) {
          if (_service.activeCall.hasCall && _service.activeCall.state != 'idle') {
            return InCallScreen(service: _service);
          }
          return HomeDialerScreen(service: _service);
        },
      ),
    );
  }
}
