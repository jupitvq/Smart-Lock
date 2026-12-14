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
  | 'geoTelemetry'
  | 'faceId'
  | 'visionCam'
  | 'intercom'
  | 'solarCharge';

export interface LockModelSpec {
  id: LockModelId;
  name: string;
  tier: 'Entry' | 'Pro' | 'Flagship' | 'AI Vision' | 'Outdoor Solar' | 'Industrial';
  protocol: string;
  firmware: string;
  tagline: string;
  badgeColor: 'gray' | 'blue' | 'indigo' | 'amber' | 'green' | 'orange';
  capabilities: LockCapability[];
  featureLabels: string[];
  defaultFeatures: LockFeatures;
}

export const LOCK_MODELS: Record<LockModelId, LockModelSpec> = {
  'aegis-uwb': {
    id: 'aegis-uwb',
    name: 'Aegis Ultra UWB',
    tier: 'Flagship',
    protocol: 'Matter + Thread + UWB',
    firmware: 'v4.2.1',
    tagline:
      'Hands-free UWB proximity unlock, NFC tap, Touch ID & Guest OTP.',
    badgeColor: 'indigo',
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
      'NFC Tap',
      'Biometric ID',
      'Guest OTP',
      'Auto-Lock',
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
  'vision-cam': {
    id: 'vision-cam',
    name: 'Halo Vision AI',
    tier: 'AI Vision',
    protocol: 'Wi-Fi 6 + Matter',
    firmware: 'v5.0.3',
    tagline:
      '3D Radar Face ID, 2K HDR doorbell cam, two-way intercom & Guest OTP.',
    badgeColor: 'blue',
    capabilities: [
      'autoLock',
      'faceId',
      'visionCam',
      'intercom',
      'guestPin',
      'tamperAlarm',
    ],
    featureLabels: [
      'Battery Monitor',
      '3D Face ID',
      '2K Live Cam',
      '2-Way Intercom',
      'Guest OTP',
    ],
    defaultFeatures: {
      autoLockEnabled: true,
      autoLockSeconds: 20,
      faceIdEnabled: true,
      cameraMotionEnabled: true,
      intercomEnabled: true,
      tamperAlarmEnabled: true,
    },
  },
  'sentinel-bio': {
    id: 'sentinel-bio',
    name: 'Sentinel Pro Bio',
    tier: 'Pro',
    protocol: 'BLE 5.3 + Wi-Fi 6',
    firmware: 'v3.4.2',
    tagline: '3D fingerprint sensor, temporary guest PINs & tamper siren.',
    badgeColor: 'indigo',
    capabilities: ['autoLock', 'biometric', 'guestPin', 'tamperAlarm'],
    featureLabels: [
      'Battery Monitor',
      'Auto-Lock',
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
  'solar-gate': {
    id: 'solar-gate',
    name: 'Helios Solar Gate',
    tier: 'Outdoor Solar',
    protocol: 'Zigbee 3.0 + BLE 5.3',
    firmware: 'v2.8.0',
    tagline:
      'IP68 outdoor gate lock with integrated solar trickle charging & finder.',
    badgeColor: 'green',
    capabilities: ['autoLock', 'solarCharge', 'findBeep', 'tamperAlarm'],
    featureLabels: [
      'Battery + Solar',
      'IP68 Sealed',
      'Auto-Lock',
      'Acoustic Finder',
      'Tamper Siren',
    ],
    defaultFeatures: {
      autoLockEnabled: true,
      autoLockSeconds: 45,
      solarBoostEnabled: true,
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
      'Dual-Auth safety shield, NFC keycard, 110dB seismic siren & GPS tag.',
    badgeColor: 'amber',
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
  'core-mini': {
    id: 'core-mini',
    name: 'LockCore Mini',
    tier: 'Entry',
    protocol: 'BLE 5.3',
    firmware: 'v2.1.4',
    tagline: 'Compact everyday padlock with Auto-Lock & acoustic 85 dB finder.',
    badgeColor: 'gray',
    capabilities: ['autoLock', 'findBeep'],
    featureLabels: ['Battery Monitor', 'Auto-Lock Timer', 'Acoustic Finder'],
    defaultFeatures: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
    },
  },
};

export const LOCK_MODEL_LIST: LockModelSpec[] = Object.values(LOCK_MODELS);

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
      suggestedName: 'Master Balcony Door',
      room: 'Bedroom',
      model: 'vision-cam',
      battery: 96,
      rssi: -39,
      distanceLabel: '0.6m away',
    },
    {
      suggestedName: 'Backyard Pool Gate',
      room: 'Garden',
      model: 'solar-gate',
      battery: 100,
      rssi: -47,
      distanceLabel: '1.8m away',
    },
    {
      suggestedName: 'Office Smart Entry',
      room: 'Studio',
      model: 'aegis-uwb',
      battery: 89,
      rssi: -44,
      distanceLabel: '1.2m away',
    },
    {
      suggestedName: 'Battery Vault Locker',
      room: 'Garage',
      model: 'titan-vault',
      battery: 91,
      rssi: -58,
      distanceLabel: '3.2m away',
    },
    {
      suggestedName: 'Gym Equipment Locker',
      room: 'Storage',
      model: 'core-mini',
      battery: 74,
      rssi: -64,
      distanceLabel: '4.1m away',
    },
  ];

  return presets.map((item, idx) => ({
    id: `ble-${Date.now()}-${idx}`,
    ...item,
    serial: generateRandomSerial(),
  }));
}
