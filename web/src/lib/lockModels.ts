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
  | 'solarCharge'
  | 'dropSensor';

export interface LockModelSpec {
  id: LockModelId;
  name: string;
  tier:
    | 'Flagship'
    | 'Pro'
    | 'Logistics'
    | 'Outdoor Solar'
    | 'Industrial'
    | 'Entry';
  protocol: string;
  firmware: string;
  latestFirmware: string;
  firmwareSizeKb: number;
  firmwareChangelog: string;
  tagline: string;
  badgeColor: 'gray' | 'blue' | 'indigo' | 'amber' | 'green' | 'orange';
  capabilities: LockCapability[];
  featureLabels: string[];
  defaultFeatures: LockFeatures;
}

export const LOCK_MODELS: Record<LockModelId, LockModelSpec> = {
  'uwb-shackle': {
    id: 'uwb-shackle',
    name: 'AirShackle UWB Pro',
    tier: 'Flagship',
    protocol: 'Matter + Thread + UWB',
    firmware: 'v4.2.1',
    latestFirmware: 'v4.3.0',
    firmwareSizeKb: 412,
    firmwareChangelog:
      'Faster UWB proximity handover, lower BLE standby draw & AES-256-GCM key rotation patch.',
    tagline:
      'Hands-free UWB shackle release, NFC tap, 3D fingerprint & Guest OTP.',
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
      'Touch ID',
      'One-Time PIN',
      'Auto-Relock',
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
  'bio-padlock': {
    id: 'bio-padlock',
    name: 'TapLock Bio Pro',
    tier: 'Pro',
    protocol: 'BLE 5.3 + Wi-Fi Bridge',
    firmware: 'v3.4.2',
    latestFirmware: 'v3.5.0',
    firmwareSizeKb: 328,
    firmwareChangelog:
      'Improved capacitive fingerprint accuracy in rain & faster shackle solenoid release.',
    tagline:
      'Capacitive fingerprint padlock with temporary access PINs & cut alarm.',
    badgeColor: 'blue',
    capabilities: ['autoLock', 'biometric', 'guestPin', 'tamperAlarm'],
    featureLabels: [
      'Battery Monitor',
      'Auto-Relock',
      'Touch ID',
      'One-Time PIN',
      'Tamper Alarm',
    ],
    defaultFeatures: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
      biometricEnabled: true,
      tamperAlarmEnabled: true,
    },
  },
  'cargo-scan': {
    id: 'cargo-scan',
    name: 'CargoLock Fleet Pro',
    tier: 'Logistics',
    protocol: 'LTE-M + BLE 5.3',
    firmware: 'v3.6.0',
    latestFirmware: 'v3.7.1',
    firmwareSizeKb: 486,
    firmwareChangelog:
      '3-axis impact calibration tuning & LTE-M low-signal telemetry retry optimization.',
    tagline:
      'Logistics container padlock with courier OTP PIN, NFC badge, shock sensor & GPS.',
    badgeColor: 'orange',
    capabilities: [
      'autoLock',
      'guestPin',
      'nfcTap',
      'dropSensor',
      'tamperAlarm',
      'geoTelemetry',
    ],
    featureLabels: [
      'Battery Monitor',
      'Courier OTP PIN',
      'NFC Badge',
      'Shock Sensor',
      'GPS Asset Tag',
    ],
    defaultFeatures: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
      nfcEnabled: true,
      tamperAlarmEnabled: true,
      dropSensorEnabled: true,
    },
  },
  'solar-padlock': {
    id: 'solar-padlock',
    name: 'Helios Solar Padlock',
    tier: 'Outdoor Solar',
    protocol: 'Zigbee 3.0 + BLE 5.3',
    firmware: 'v2.8.0',
    latestFirmware: 'v2.9.2',
    firmwareSizeKb: 274,
    firmwareChangelog:
      'MPPT solar trickle efficiency +14% & IP68 enclosure moisture sensor calibration.',
    tagline:
      'IP68 weatherproof gate padlock with solar trickle strip & acoustic finder.',
    badgeColor: 'green',
    capabilities: ['autoLock', 'solarCharge', 'findBeep', 'tamperAlarm'],
    featureLabels: [
      'Battery + Solar',
      'IP68 Seal',
      'Auto-Relock',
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
    name: 'Titan Boron Vault',
    tier: 'Industrial',
    protocol: 'LoRaWAN + BLE 5.3',
    firmware: 'v3.9.0',
    latestFirmware: 'v4.0.0',
    firmwareSizeKb: 448,
    firmwareChangelog:
      'Dual-Auth handshake hardening & 110 dB tamper siren anti-mute firmware patch.',
    tagline:
      'Boron-steel shackle padlock with Dual-Auth shield, NFC keycard & 110dB siren.',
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
      '110dB Anti-Cut',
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
    latestFirmware: 'v2.2.0',
    firmwareSizeKb: 196,
    firmwareChangelog:
      'BLE 5.3 connection stability & extended battery voltage telemetry accuracy.',
    tagline:
      'Compact steel-shackle padlock with Auto-Relock & 85 dB acoustic finder.',
    badgeColor: 'gray',
    capabilities: ['autoLock', 'findBeep'],
    featureLabels: ['Battery Monitor', 'Auto-Relock', 'Acoustic Finder'],
    defaultFeatures: {
      autoLockEnabled: true,
      autoLockSeconds: 30,
    },
  },
};

export const LOCK_MODEL_LIST: LockModelSpec[] = Object.values(LOCK_MODELS);

export const SITE_ZONE_PRESETS = [
  'Warehouse',
  'Loading Dock',
  'Yard',
  'Logistics',
  'Server Room',
  'Rooftop',
  'Tool Bay',
  'Perimeter',
] as const;

export function parseSemver(version: string): [number, number, number] {
  const cleaned = version.trim().replace(/^v/i, '');
  const parts = cleaned.split('.').map((p) => Number.parseInt(p, 10) || 0);
  return [parts[0] ?? 0, parts[1] ?? 0, parts[2] ?? 0];
}

export function isFirmwareUpdateAvailable(
  current: string,
  latest: string,
): boolean {
  const [cMaj, cMin, cPat] = parseSemver(current);
  const [lMaj, lMin, lPat] = parseSemver(latest);
  if (lMaj !== cMaj) return lMaj > cMaj;
  if (lMin !== cMin) return lMin > cMin;
  return lPat > cPat;
}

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
  zone: string;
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
    zone: string;
    model: LockModelId;
    battery: number;
    rssi: number;
    distanceLabel: string;
  }> = [
    {
      suggestedName: 'East Warehouse Gate',
      zone: 'Warehouse',
      model: 'uwb-shackle',
      battery: 95,
      rssi: -40,
      distanceLabel: '0.7m away',
    },
    {
      suggestedName: 'Freight Trailer #12',
      zone: 'Loading Dock',
      model: 'cargo-scan',
      battery: 88,
      rssi: -46,
      distanceLabel: '1.4m away',
    },
    {
      suggestedName: 'South Perimeter Fence',
      zone: 'Perimeter',
      model: 'solar-padlock',
      battery: 100,
      rssi: -49,
      distanceLabel: '2.0m away',
    },
    {
      suggestedName: 'Fuel Tank Enclosure',
      zone: 'Utility',
      model: 'titan-vault',
      battery: 91,
      rssi: -57,
      distanceLabel: '3.1m away',
    },
    {
      suggestedName: 'Parts Cabinet Locker',
      zone: 'Workshop',
      model: 'core-mini',
      battery: 74,
      rssi: -64,
      distanceLabel: '4.2m away',
    },
  ];

  return presets.map((item, idx) => ({
    id: `ble-${Date.now()}-${idx}`,
    ...item,
    serial: generateRandomSerial(),
  }));
}
