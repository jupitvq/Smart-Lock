/// Native (Android/iOS/desktop) no-op: Firebase Auth & Firestore emulators are
/// connected directly after `Firebase.initializeApp()`.
void prepareWebEmulators({
  required String host,
  required int authPort,
  required int firestorePort,
}) {}
