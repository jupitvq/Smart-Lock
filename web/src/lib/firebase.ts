import { initializeApp } from 'firebase/app';
import { connectAuthEmulator, getAuth } from 'firebase/auth';
import {
  connectFirestoreEmulator,
  getFirestore,
  initializeFirestore,
} from 'firebase/firestore';

const firebaseConfig = {
  apiKey: import.meta.env.VITE_FIREBASE_API_KEY || 'demo-api-key',
  authDomain:
    import.meta.env.VITE_FIREBASE_AUTH_DOMAIN || 'demo-smart-lock.firebaseapp.com',
  projectId: import.meta.env.VITE_FIREBASE_PROJECT_ID || 'demo-smart-lock',
  storageBucket:
    import.meta.env.VITE_FIREBASE_STORAGE_BUCKET || 'demo-smart-lock.firebasestorage.app',
  messagingSenderId:
    import.meta.env.VITE_FIREBASE_MESSAGING_SENDER_ID || '000000000000',
  appId:
    import.meta.env.VITE_FIREBASE_APP_ID ||
    '1:000000000000:web:0000000000000000000000',
};

export const useEmulator = import.meta.env.VITE_USE_EMULATOR !== 'false';

const app = initializeApp(firebaseConfig);
export const auth = getAuth(app);

// Force long-polling against local HTTP/1.1 Firestore Emulator so concurrent
// Web + Flutter Web tabs never stall Chrome's 6-connection WebChannel limit.
export const db = useEmulator
  ? initializeFirestore(app, { experimentalForceLongPolling: true })
  : getFirestore(app);

const globalForFirebase = globalThis as typeof globalThis & {
  __smartLockEmulatorsConnected?: boolean;
};

if (useEmulator && !globalForFirebase.__smartLockEmulatorsConnected) {
  const host = import.meta.env.VITE_EMULATOR_HOST || '127.0.0.1';
  const authPort = Number(import.meta.env.VITE_AUTH_EMULATOR_PORT || 9099);
  const firestorePort = Number(import.meta.env.VITE_FIRESTORE_EMULATOR_PORT || 8080);

  connectAuthEmulator(auth, `http://${host}:${authPort}`, {
    disableWarnings: true,
  });
  connectFirestoreEmulator(db, host, firestorePort);
  globalForFirebase.__smartLockEmulatorsConnected = true;
}
