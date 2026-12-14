import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_options.dart';
import 'screens/home_shell_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'services/lock_service.dart';
import 'theme/app_theme.dart';
import 'utils/web_emulator_bootstrap.dart';
import 'widgets/state_views.dart';

const bool kUseEmulator = bool.fromEnvironment(
  'USE_EMULATOR',
  defaultValue: true,
);
const String kEmulatorHostOverride = String.fromEnvironment(
  'EMULATOR_HOST',
  defaultValue: '',
);
const int kAuthEmulatorPort = int.fromEnvironment(
  'AUTH_EMULATOR_PORT',
  defaultValue: 9099,
);
const int kFirestoreEmulatorPort = int.fromEnvironment(
  'FIRESTORE_EMULATOR_PORT',
  defaultValue: 8080,
);

String resolveEmulatorHost() {
  if (kEmulatorHostOverride.isNotEmpty) {
    return kEmulatorHostOverride;
  }
  if (kIsWeb) {
    // Firebase Auth Emulator binds IPv4 (0.0.0.0:9099) on Windows, while
    // `localhost` resolves to IPv6 ::1 first (connection refused). Using
    // 127.0.0.1 matches the React Web app and avoids IPv6 loopback stalls.
    return '127.0.0.1';
  }
  if (defaultTargetPlatform == TargetPlatform.android) {
    return '10.0.2.2';
  }
  return '127.0.0.1';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? initError;
  try {
    final emulatorHost = kUseEmulator ? resolveEmulatorHost() : null;
    if (kUseEmulator && kIsWeb && emulatorHost != null) {
      prepareWebEmulators(
        host: emulatorHost,
        authPort: kAuthEmulatorPort,
        firestorePort: kFirestoreEmulatorPort,
      );
    }

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    if (kUseEmulator && emulatorHost != null) {
      await FirebaseAuth.instance.useAuthEmulator(
        emulatorHost,
        kAuthEmulatorPort,
      );

      // On Flutter Web against local HTTP/1.1 Firestore Emulator, force
      // long-polling + memory cache BEFORE calling useFirestoreEmulator so
      // concurrent Web + Mobile tabs never hang Chrome's WebChannel sockets.
      if (kIsWeb) {
        FirebaseFirestore.instance.settings = const Settings(
          persistenceEnabled: false,
          webExperimentalForceLongPolling: true,
        );
      }

      FirebaseFirestore.instance.useFirestoreEmulator(
        emulatorHost,
        kFirestoreEmulatorPort,
      );
    }
  } catch (e) {
    initError = e.toString();
  }

  runApp(
    SmartLockApp(
      initError: initError,
      useEmulator: kUseEmulator,
    ),
  );
}

class SmartLockApp extends StatefulWidget {
  const SmartLockApp({
    super.key,
    this.initError,
    this.useEmulator = true,
  });

  final String? initError;
  final bool useEmulator;

  @override
  State<SmartLockApp> createState() => _SmartLockAppState();
}

class _SmartLockAppState extends State<SmartLockApp> {
  final ThemeController _themeController = ThemeController();
  late final AuthService _authService;
  late final LockService _lockService;

  @override
  void initState() {
    super.initState();
    if (widget.initError == null) {
      _authService = AuthService();
      _lockService = LockService();
    }
  }

  @override
  void dispose() {
    _themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: _themeController,
      builder: (context, themeMode, _) {
        return MaterialApp(
          title: 'Smart Padlock Manager',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          home: widget.initError != null
              ? Scaffold(
                  body: ErrorStateView(
                    title: 'Firebase initialization failed',
                    message: widget.initError!,
                  ),
                )
              : StreamBuilder<User?>(
                  stream: _authService.authStateChanges,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Scaffold(
                        body: LoadingStateView(message: 'Checking session...'),
                      );
                    }

                    if (snapshot.hasError) {
                      return Scaffold(
                        body: ErrorStateView(
                          title: 'Authentication error',
                          message: snapshot.error.toString(),
                        ),
                      );
                    }

                    final user = snapshot.data;
                    if (user == null) {
                      return LoginScreen(
                        authService: _authService,
                        themeController: _themeController,
                        useEmulator: widget.useEmulator,
                      );
                    }

                    return HomeShellScreen(
                      authService: _authService,
                      lockService: _lockService,
                      themeController: _themeController,
                      useEmulator: widget.useEmulator,
                    );
                  },
                ),
        );
      },
    );
  }
}
