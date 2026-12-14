import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase options supporting both local Firebase Emulator (`USE_EMULATOR=true`)
/// and the live Spark project `smart-padlock-e4b34` (`USE_EMULATOR=false`).
class DefaultFirebaseOptions {
  static const bool _useEmulator = bool.fromEnvironment(
    'USE_EMULATOR',
    defaultValue: true,
  );

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return _useEmulator ? emulatorWeb : liveWeb;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return _useEmulator ? emulatorAndroid : liveAndroid;
      case TargetPlatform.iOS:
        return _useEmulator ? emulatorIos : liveAndroid;
      case TargetPlatform.macOS:
        return _useEmulator ? emulatorIos : liveWeb;
      case TargetPlatform.windows:
        return _useEmulator ? emulatorWeb : liveWeb;
      default:
        return _useEmulator ? emulatorAndroid : liveAndroid;
    }
  }

  static const String _emulatorProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'demo-smart-lock',
  );

  // Local Firebase Emulator options
  static const FirebaseOptions emulatorWeb = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:000000000000:web:0000000000000000000000',
    messagingSenderId: '000000000000',
    projectId: _emulatorProjectId,
    authDomain: '$_emulatorProjectId.firebaseapp.com',
    storageBucket: '$_emulatorProjectId.firebasestorage.app',
  );

  static const FirebaseOptions emulatorAndroid = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:000000000000:android:0000000000000000000000',
    messagingSenderId: '000000000000',
    projectId: _emulatorProjectId,
    storageBucket: '$_emulatorProjectId.firebasestorage.app',
  );

  static const FirebaseOptions emulatorIos = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:000000000000:ios:0000000000000000000000',
    messagingSenderId: '000000000000',
    projectId: _emulatorProjectId,
    storageBucket: '$_emulatorProjectId.firebasestorage.app',
    iosBundleId: 'com.smartlock.smartLockMobile',
  );

  // Live Firebase Spark project (smart-padlock-e4b34) options
  static const FirebaseOptions liveWeb = FirebaseOptions(
    apiKey: 'AIzaSyBva-1PsIBFJmsCovmdNpBLZ5nthpPHcJk',
    appId: '1:554070086300:web:8822b1ec5b2f7a5a689359',
    messagingSenderId: '554070086300',
    projectId: 'smart-padlock-e4b34',
    authDomain: 'smart-padlock-e4b34.firebaseapp.com',
    storageBucket: 'smart-padlock-e4b34.firebasestorage.app',
  );

  static const FirebaseOptions liveAndroid = FirebaseOptions(
    apiKey: 'AIzaSyAlCLiYzZ0K_z08mH9W20p4C2BLALdHYW8',
    appId: '1:554070086300:android:c6a4b2fc14f93102689359',
    messagingSenderId: '554070086300',
    projectId: 'smart-padlock-e4b34',
    storageBucket: 'smart-padlock-e4b34.firebasestorage.app',
  );
}
