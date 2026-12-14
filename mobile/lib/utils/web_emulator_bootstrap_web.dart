import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('Object.defineProperty')
external void _defineProperty(
  JSObject target,
  JSString property,
  JSObject descriptor,
);

@JS('Object.assign')
external JSObject _objectAssign(
  JSObject target,
  JSObject source1,
  JSObject source2,
);

bool _installed = false;

/// Connects Firebase Auth to the local Auth Emulator *during* `initializeAuth`
/// before `firebase_auth_web`'s `ensurePluginInitialized` awaits
/// `authStateReady()`.
///
/// In Flutter Web release builds (`flutter build web`, where `kDebugMode` is
/// false), `firebase_auth_web` skips re-applying a persisted emulator origin
/// before `authStateReady()`. When a user reloads the page with a cached
/// IndexedDB session, Firebase Auth immediately calls production
/// `identitytoolkit.googleapis.com` with `demo-api-key`, locking
/// `_canInitEmulator = false`, and `useAuthEmulator()` silently swallows
/// `auth/emulator-config-failed`. Firestore then stalls forever trying to
/// refresh tokens against production Google Auth.
void prepareWebEmulators({
  required String host,
  required int authPort,
  required int firestorePort,
}) {
  if (_installed) return;
  _installed = true;

  // Provide Firebase JS SDK default emulator hosts as well.
  final emulatorHosts = JSObject();
  emulatorHosts.setProperty('auth'.toJS, '$host:$authPort'.toJS);
  emulatorHosts.setProperty('firestore'.toJS, '$host:$firestorePort'.toJS);
  final defaults = JSObject();
  defaults.setProperty('emulatorHosts'.toJS, emulatorHosts);
  globalContext.setProperty('__FIREBASE_DEFAULTS__'.toJS, defaults);

  final authOrigin = 'http://$host:$authPort';
  final existing = globalContext.getProperty<JSAny?>('firebase_auth'.toJS);
  if (existing != null && existing.isA<JSObject>()) {
    globalContext.setProperty(
      'firebase_auth'.toJS,
      _wrapAuthModule(existing as JSObject, authOrigin),
    );
    return;
  }

  JSAny? storedModule;
  final descriptor = JSObject();
  descriptor.setProperty('configurable'.toJS, true.toJS);
  descriptor.setProperty('enumerable'.toJS, true.toJS);
  descriptor.setProperty('get'.toJS, (() => storedModule).toJS);
  descriptor.setProperty(
    'set'.toJS,
    ((JSAny? value) {
      if (value != null && value.isA<JSObject>()) {
        storedModule = _wrapAuthModule(value as JSObject, authOrigin);
      } else {
        storedModule = value;
      }
    }).toJS,
  );

  _defineProperty(globalContext, 'firebase_auth'.toJS, descriptor);
}

JSObject _wrapAuthModule(JSObject module, String origin) {
  final originalInit = module.getProperty<JSFunction?>('initializeAuth'.toJS);
  final connectEmulator = module.getProperty<JSFunction?>(
    'connectAuthEmulator'.toJS,
  );
  if (originalInit == null || connectEmulator == null) {
    return module;
  }

  final overrides = JSObject();
  overrides.setProperty(
    'initializeAuth'.toJS,
    ((JSAny? app, JSAny? options) {
      final auth = originalInit.callAsFunction(null, app, options);
      if (auth != null && auth.isA<JSObject>()) {
        final authObj = auth as JSObject;
        final existingConfig = authObj.getProperty<JSAny?>(
          'emulatorConfig'.toJS,
        );
        if (existingConfig == null) {
          try {
            final opts = JSObject();
            opts.setProperty('disableWarnings'.toJS, true.toJS);
            connectEmulator.callAsFunction(null, authObj, origin.toJS, opts);
          } catch (_) {
            // Let FirebaseAuth.instance.useAuthEmulator handle any fallback.
          }
        }
      }
      return auth;
    }).toJS,
  );

  return _objectAssign(JSObject(), module, overrides);
}
