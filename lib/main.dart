import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/app_state.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'firebase_options.dart';
import 'services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? setupError;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    setupError = '$e';
  }
  final app = await AppState.load();
  if (setupError != null) {
    runApp(SetupErrorApp(message: setupError));
    return;
  }
  runApp(KhojApp(app: app, auth: AuthController()));
}

class KhojApp extends StatefulWidget {
  const KhojApp({super.key, required this.app, required this.auth});
  final AppState app;
  final AuthController auth;

  @override
  State<KhojApp> createState() => _KhojAppState();
}

class _KhojAppState extends State<KhojApp> with WidgetsBindingObserver {
  late final GoRouter _router = buildRouter(widget.auth);
  bool? _lastDark;
  String? _lastLang;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.app.addListener(_onSettings);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.app.removeListener(_onSettings);
    _router.dispose();
    super.dispose();
  }

  /// Phone switched between light and dark (matters when the setting is "System").
  @override
  void didChangePlatformBrightness() => _onSettings();

  void _onSettings() {
    if (mounted) setState(() {});
  }

  /// Dark on/off. The admin web portal always stays light (its design is light only).
  bool _wantDark() {
    if (kIsWeb) return false;
    return switch (widget.app.themeMode) {
      'dark' => true,
      'light' => false,
      _ => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
    };
  }

  @override
  Widget build(BuildContext context) {
    final dark = _wantDark();
    K.dark = dark;
    final lang = widget.app.lang;
    if ((_lastDark != null && _lastDark != dark) || (_lastLang != null && _lastLang != lang)) {
      // Colours or language changed: redraw every screen (also the ones built with const widgets).
      WidgetsBinding.instance.addPostFrameCallback((_) => WidgetsBinding.instance.reassembleApplication());
    }
    _lastDark = dark;
    _lastLang = lang;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: widget.app),
        ChangeNotifierProvider<AuthController>.value(value: widget.auth),
      ],
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: MaterialApp.router(
          title: 'Khoj',
          debugShowCheckedModeBanner: false,
          theme: buildKhojTheme(),
          routerConfig: _router,
        ),
      ),
    );
  }
}

/// Shown when Firebase isn't configured yet (before `flutterfire configure`).
class SetupErrorApp extends StatelessWidget {
  const SetupErrorApp({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: K.cream,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.settings_outlined, color: K.crimson, size: 40),
                const SizedBox(height: 14),
                Text('Khoj needs Firebase setup',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: K.ink)),
                const SizedBox(height: 10),
                Text(message, style: TextStyle(fontSize: 15, color: K.body, height: 1.4)),
                const SizedBox(height: 16),
                Text('In the project folder run:\n  flutterfire configure\nthen start the app again.',
                    style: TextStyle(fontSize: 15, color: K.ink, fontFamily: 'monospace', height: 1.5)),
              ]),
            ),
          ),
        ),
      );
}
