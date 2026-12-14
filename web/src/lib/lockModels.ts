import type { LockFeatures, LockModelId } from '@/types/lock';

export type LockCapability =
  | 'autoLock'
  | 'findBeep'
  | 'biometric'
  | 'guestPin'
  | 'tamperAlarm'
  | 'uwbProximity'
  | 'nfcTap'
  | 'dualAuth'
  | 'geoTelemetry';

export interface LockModelSpec {
  id: LockModelId;
  name: string;
  tier: 'Entry' | 'Pro' | 'Flagship' | 'Industrial';
  protocol: string;
  firmware: string;
  tagline: string;
  accentColor: 'slate' | 'blue' | 'indigo' | 'amber';
  capabilities: LockCapability[];
  featureLabels: string[];
  defaultFeatures: LockFeatures;
}

export const LOCK_MODELS: Record<LockModelId, LockModelSpec> = {
  'core-mini': {
    id: 'core-mini',
    name: 'LockCore Mini',
    tier: 'Entry',
    protocol: 'BLE 5.3',
    firmware: 'v2.1.4',
    tagline: 'Compact everyday padlock with Auto-Lock & acoustic finder.',
    accentColor: 'slate',
    capabilities: ['autoLock', 'findBeep'],
    featureLabels: ['Battery Monitor', 'Auto-Lock Timer', 'Acoustic Finder'],
    defaultFeatures: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
    },
  },
  'sentinel-bio': {
    id: 'sentinel-bio',
    name: 'Sentinel Pro Bio',
    tier: 'Pro',
    protocol: 'BLE 5.3 + Wi-Fi 6',
    firmware: 'v3.4.2',
    tagline: 'Fingerprint touch sensor, temporary guest PINs & tamper siren.',
    accentColor: 'blue',
    capabilities: ['autoLock', 'biometric', 'guestPin', 'tamperAlarm'],
    featureLabels: [
      'Battery Monitor',
      'Auto-Lock Timer',
      'Biometric Touch ID',
      'Guest OTP PIN',
      'Tamper Alarm',
    ],
    defaultFeatures: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
      biometricEnabled: true,
      tamperAlarmEnabled: true,
    },
  },
  'aegis-uwb': {
    id: 'aegis-uwb',
    name: 'Aegis Ultra UWB',
    tier: 'Flagship',
    protocol: 'Matter + Thread + UWB',
    firmware: 'v4.2.1',
    tagline:
      'Hands-free UWB proximity unlock, NFC tap, biometrics & IP68 sensors.',
    accentColor: 'indigo',
    capabilities: [
      'autoLock',
      'uwbProximity',
      'biometric',
      'nfcTap',
      'guestPin',
      'tamperAlarm',
    ],
    featureLabels: [
      'Battery Monitor',
      'UWB Hands-Free',
      'NFC Tap-to-Unlock',
      'Biometric ID',
      'Guest OTP PIN',
      'Auto-Lock & Siren',
    ],
    defaultFeatures: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
      biometricEnabled: true,
      proximityUnlockEnabled: true,
      proximityRangeMeters: 2.5,
      nfcEnabled: true,
      tamperAlarmEnabled: true,
    },
  },
  'titan-vault': {
    id: 'titan-vault',
    name: 'Titan Vault Industrial',
    tier: 'Industrial',
    protocol: 'LoRaWAN + BLE 5.3',
    firmware: 'v3.9.0',
    tagline:
      'Dual-Auth safety shield, NFC keycard, seismic siren & GPS telemetry.',
    accentColor: 'amber',
    capabilities: [
      'autoLock',
      'dualAuth',
      'nfcTap',
      'tamperAlarm',
      'geoTelemetry',
    ],
    featureLabels: [
      'Battery Monitor',
      'Dual-Auth Shield',
      'NFC Keycard',
      'Seismic Siren',
      'GPS Geo-Tag',
    ],
    defaultFeatures: {
      autoLockEnabled: true,
      autoLockSeconds: 15,
      dualAuthEnabled: true,
      nfcEnabled: true,
      tamperAlarmEnabled: true,
    },
  },
};

export const LOCK_MODEL_LIST: LockModelSpec[] = [
  LOCK_MODELS['core-mini'],
  LOCK_MODELS['sentinel-bio'],
  LOCK_MODELS['aegis-uwb'],
  LOCK_MODELS['titan-vault'],
];

export function resolveLockModel(model?: string): LockModelSpec {
  if (model && model in LOCK_MODELS) {
    return LOCK_MODELS[model as LockModelId];
  }
  return LOCK_MODELS['core-mini'];
}

export function hasCapability(
  model: LockModelId,
  capability: LockCapability,
): boolean {
  return resolveLockModel(model).capabilities.includes(capability);
}

export interface DiscoveredBleDevice {
  id: string;
  suggestedName: string;
  room: string;
  serial: string;
  model: LockModelId;
  battery: number;
  rssi: number;
  distanceLabel: string;
}

export function generateRandomSerial(): string {
  const num = Math.floor(100000 + Math.random() * 900000);
  return `LK${num}`;
}

export function generateGuestPin(): string {
  return String(Math.floor(100000 + Math.random() * 900000));
}

export function discoverNearbyMockDevices(): DiscoveredBleDevice[] {
  const presets: Array<{
    suggestedName: string;
    room: string;
    model: LockModelId;
    battery: number;
    rssi: number;
    distanceLabel: string;
  }> = [
    {
      suggestedName: 'Front Studio Smart Door',
      room: 'Front Entry',
      model: 'aegis-uwb',
      battery: 98,
      rssi: -41,
      distanceLabel: '0.8m away',
    },
    {
      suggestedName: 'Garage Side Gate',
      room: 'Garage',
      model: 'sentinel-bio',
      battery: 84,
      rssi: -52,
      distanceLabel: '2.1m away',
    },
    {
      suggestedName: 'Generator Vault Cage',
      room: 'Utility Yard',
      model: 'titan-vault',
      battery: 91,
      rssi: -59,
      distanceLabel: '3.6m away',
    },
    {
      suggestedName: 'Tool Locker Cabinet',
      room: 'Workshop',
      model: 'core-mini',
      battery: 76,
      rssi: -64,
      distanceLabel: '4.4m away',
    },
  ];

  return presets.map((item, idx) => ({
    id: `ble-${Date.now()}-${idx}`,
    ...item,
    serial: generateRandomSerial(),
  }));
}
