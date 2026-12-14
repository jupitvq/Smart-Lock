import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

const int kLowBatteryThreshold = 20;

enum LockStatus {
  locked,
  unlocked;

  String get value => name;

  String get label => this == LockStatus.locked ? 'Locked' : 'Unlocked';

  LockStatus get toggled =>
      this == LockStatus.locked ? LockStatus.unlocked : LockStatus.locked;

  static LockStatus fromString(String? raw) {
    return raw == 'unlocked' ? LockStatus.unlocked : LockStatus.locked;
  }
}

enum LockCapability {
  autoLock,
  findBeep,
  biometric,
  guestPin,
  tamperAlarm,
  uwbProximity,
  nfcTap,
  dualAuth,
  geoTelemetry,
  faceId,
  visionCam,
  intercom,
  solarCharge,
}

enum LockModelType {
  aegisUwb(
    id: 'aegis-uwb',
    displayName: 'Aegis Ultra UWB',
    shortName: 'Aegis UWB',
    tier: 'Flagship',
    protocol: 'Matter + UWB',
    firmware: 'v4.2.1',
    tagline: 'Hands-free UWB proximity unlock, NFC tap, Touch ID & Guest OTP.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.uwbProximity,
      LockCapability.biometric,
      LockCapability.nfcTap,
      LockCapability.guestPin,
      LockCapability.tamperAlarm,
    ],
    featureLabels: [
      'Battery',
      'UWB Auto',
      'NFC Tap',
      'Touch ID',
      'Guest OTP',
    ],
  ),
  visionCam(
    id: 'vision-cam',
    displayName: 'Halo Vision AI',
    shortName: 'Vision AI',
    tier: 'AI Vision',
    protocol: 'Wi-Fi 6 + Matter',
    firmware: 'v5.0.3',
    tagline: '3D Radar Face ID, 2K HDR doorbell cam & two-way voice intercom.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.faceId,
      LockCapability.visionCam,
      LockCapability.intercom,
      LockCapability.guestPin,
      LockCapability.tamperAlarm,
    ],
    featureLabels: [
      'Battery',
      '3D Face ID',
      '2K Cam',
      'Intercom',
      'Guest OTP',
    ],
  ),
  sentinelBio(
    id: 'sentinel-bio',
    displayName: 'Sentinel Pro Bio',
    shortName: 'Sentinel Bio',
    tier: 'Pro',
    protocol: 'BLE 5.3 + Wi-Fi 6',
    firmware: 'v3.4.2',
    tagline: '3D fingerprint sensor, temporary guest PINs & tamper siren.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.biometric,
      LockCapability.guestPin,
      LockCapability.tamperAlarm,
    ],
    featureLabels: [
      'Battery',
      'Auto-Lock',
      'Touch ID',
      'Guest OTP',
      'Tamper Siren',
    ],
  ),
  solarGate(
    id: 'solar-gate',
    displayName: 'Helios Solar Gate',
    shortName: 'Helios Solar',
    tier: 'Outdoor Solar',
    protocol: 'Zigbee + BLE',
    firmware: 'v2.8.0',
    tagline: 'IP68 outdoor gate lock with solar trickle charging & finder.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.solarCharge,
      LockCapability.findBeep,
      LockCapability.tamperAlarm,
    ],
    featureLabels: [
      'Battery + Solar',
      'IP68 Seal',
      'Auto-Lock',
      'Finder Beep',
    ],
  ),
  titanVault(
    id: 'titan-vault',
    displayName: 'Titan Vault Industrial',
    shortName: 'Titan Vault',
    tier: 'Industrial',
    protocol: 'LoRaWAN + BLE',
    firmware: 'v3.9.0',
    tagline: 'Dual-Auth shield, NFC keycard, 110dB seismic siren & GPS tag.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.dualAuth,
      LockCapability.nfcTap,
      LockCapability.tamperAlarm,
      LockCapability.geoTelemetry,
    ],
    featureLabels: [
      'Battery',
      'Dual-Auth',
      'NFC Keycard',
      'Seismic Siren',
      'GPS Tag',
    ],
  ),
  coreMini(
    id: 'core-mini',
    displayName: 'LockCore Mini',
    shortName: 'Core Mini',
    tier: 'Entry',
    protocol: 'BLE 5.3',
    firmware: 'v2.1.4',
    tagline: 'Compact everyday padlock with Auto-Lock & acoustic 85 dB finder.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.findBeep,
    ],
    featureLabels: [
      'Battery',
      'Auto-Lock',
      'Acoustic Finder',
    ],
  );

  const LockModelType({
    required this.id,
    required this.displayName,
    required this.shortName,
    required this.tier,
    required this.protocol,
    required this.firmware,
    required this.tagline,
    required this.capabilities,
    required this.featureLabels,
  });

  final String id;
  final String displayName;
  final String shortName;
  final String tier;
  final String protocol;
  final String firmware;
  final String tagline;
  final List<LockCapability> capabilities;
  final List<String> featureLabels;

  bool supports(LockCapability capability) => capabilities.contains(capability);

  LockFeatures get defaultFeatures => switch (this) {
        LockModelType.aegisUwb => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 30,
            biometricEnabled: true,
            proximityUnlockEnabled: true,
            proximityRangeMeters: 2.5,
            nfcEnabled: true,
            tamperAlarmEnabled: true,
          ),
        LockModelType.visionCam => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 20,
            faceIdEnabled: true,
            cameraMotionEnabled: true,
            intercomEnabled: true,
            tamperAlarmEnabled: true,
          ),
        LockModelType.sentinelBio => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 30,
            biometricEnabled: true,
            tamperAlarmEnabled: true,
          ),
        LockModelType.solarGate => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 45,
            solarBoostEnabled: true,
            tamperAlarmEnabled: true,
          ),
        LockModelType.titanVault => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 15,
            dualAuthEnabled: true,
            nfcEnabled: true,
            tamperAlarmEnabled: true,
          ),
        LockModelType.coreMini => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 30,
          ),
      };

  static LockModelType fromId(String? raw) {
    for (final item in LockModelType.values) {
      if (item.id == raw) return item;
    }
    return LockModelType.coreMini;
  }
}

class LockFeatures {
  const LockFeatures({
    this.autoLockEnabled = true,
    this.autoLockSeconds = 30,
    this.biometricEnabled = false,
    this.proximityUnlockEnabled = false,
    this.proximityRangeMeters = 2.5,
    this.nfcEnabled = false,
    this.tamperAlarmEnabled = false,
    this.dualAuthEnabled = false,
    this.faceIdEnabled = false,
    this.cameraMotionEnabled = false,
    this.intercomEnabled = false,
    this.solarBoostEnabled = false,
  });

  final bool autoLockEnabled;
  final int autoLockSeconds;
  final bool biometricEnabled;
  final bool proximityUnlockEnabled;
  final double proximityRangeMeters;
  final bool nfcEnabled;
  final bool tamperAlarmEnabled;
  final bool dualAuthEnabled;
  final bool faceIdEnabled;
  final bool cameraMotionEnabled;
  final bool intercomEnabled;
  final bool solarBoostEnabled;

  LockFeatures copyWith({
    bool? autoLockEnabled,
    int? autoLockSeconds,
    bool? biometricEnabled,
    bool? proximityUnlockEnabled,
    double? proximityRangeMeters,
    bool? nfcEnabled,
    bool? tamperAlarmEnabled,
    bool? dualAuthEnabled,
    bool? faceIdEnabled,
    bool? cameraMotionEnabled,
    bool? intercomEnabled,
    bool? solarBoostEnabled,
  }) {
    return LockFeatures(
      autoLockEnabled: autoLockEnabled ?? this.autoLockEnabled,
      autoLockSeconds: autoLockSeconds ?? this.autoLockSeconds,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      proximityUnlockEnabled:
          proximityUnlockEnabled ?? this.proximityUnlockEnabled,
      proximityRangeMeters: proximityRangeMeters ?? this.proximityRangeMeters,
      nfcEnabled: nfcEnabled ?? this.nfcEnabled,
      tamperAlarmEnabled: tamperAlarmEnabled ?? this.tamperAlarmEnabled,
      dualAuthEnabled: dualAuthEnabled ?? this.dualAuthEnabled,
      faceIdEnabled: faceIdEnabled ?? this.faceIdEnabled,
      cameraMotionEnabled: cameraMotionEnabled ?? this.cameraMotionEnabled,
      intercomEnabled: intercomEnabled ?? this.intercomEnabled,
      solarBoostEnabled: solarBoostEnabled ?? this.solarBoostEnabled,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'autoLockEnabled': autoLockEnabled,
      'autoLockSeconds': autoLockSeconds,
      'biometricEnabled': biometricEnabled,
      'proximityUnlockEnabled': proximityUnlockEnabled,
      'proximityRangeMeters': proximityRangeMeters,
      'nfcEnabled': nfcEnabled,
      'tamperAlarmEnabled': tamperAlarmEnabled,
      'dualAuthEnabled': dualAuthEnabled,
      'faceIdEnabled': faceIdEnabled,
      'cameraMotionEnabled': cameraMotionEnabled,
      'intercomEnabled': intercomEnabled,
      'solarBoostEnabled': solarBoostEnabled,
    };
  }

  factory LockFeatures.fromMap(
    Map<String, dynamic>? map,
    LockFeatures defaults,
  ) {
    if (map == null) return defaults;
    return LockFeatures(
      autoLockEnabled:
          (map['autoLockEnabled'] as bool?) ?? defaults.autoLockEnabled,
      autoLockSeconds:
          (map['autoLockSeconds'] as num?)?.round() ?? defaults.autoLockSeconds,
      biometricEnabled:
          (map['biometricEnabled'] as bool?) ?? defaults.biometricEnabled,
      proximityUnlockEnabled: (map['proximityUnlockEnabled'] as bool?) ??
          defaults.proximityUnlockEnabled,
      proximityRangeMeters: (map['proximityRangeMeters'] as num?)?.toDouble() ??
          defaults.proximityRangeMeters,
      nfcEnabled: (map['nfcEnabled'] as bool?) ?? defaults.nfcEnabled,
      tamperAlarmEnabled:
          (map['tamperAlarmEnabled'] as bool?) ?? defaults.tamperAlarmEnabled,
      dualAuthEnabled:
          (map['dualAuthEnabled'] as bool?) ?? defaults.dualAuthEnabled,
      faceIdEnabled: (map['faceIdEnabled'] as bool?) ?? defaults.faceIdEnabled,
      cameraMotionEnabled: (map['cameraMotionEnabled'] as bool?) ??
          defaults.cameraMotionEnabled,
      intercomEnabled:
          (map['intercomEnabled'] as bool?) ?? defaults.intercomEnabled,
      solarBoostEnabled:
          (map['solarBoostEnabled'] as bool?) ?? defaults.solarBoostEnabled,
    );
  }
}

class SmartLock {
  const SmartLock({
    required this.id,
    required this.name,
    required this.serial,
    required this.status,
    required this.battery,
    required this.updatedAt,
    this.model = LockModelType.coreMini,
    this.room = 'Entrance',
    this.firmware = 'v2.1.4',
    this.signalStrength = -52,
    this.guestPin,
    this.features = const LockFeatures(),
  });

  final String id;
  final String name;
  final String serial;
  final LockStatus status;
  final int battery;
  final DateTime? updatedAt;
  final LockModelType model;
  final String room;
  final String firmware;
  final int signalStrength;
  final String? guestPin;
  final LockFeatures features;

  bool get isLocked => status == LockStatus.locked;
  bool get isLowBattery => battery < kLowBatteryThreshold;
  bool supports(LockCapability cap) => model.supports(cap);

  factory SmartLock.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawBattery = data['battery'];
    final batteryValue = rawBattery is num ? rawBattery.round() : 0;
    final rawTimestamp = data['updatedAt'];
    final model = LockModelType.fromId(data['model'] as String?);
    final rawFeatures = data['features'] is Map<String, dynamic>
        ? data['features'] as Map<String, dynamic>
        : null;

    return SmartLock(
      id: doc.id,
      name: (data['name'] as String?) ?? 'Unnamed Lock',
      serial: (data['serial'] as String?) ?? '',
      status: LockStatus.fromString(data['status'] as String?),
      battery: batteryValue.clamp(0, 100),
      model: model,
      room: (data['room'] as String?) ?? 'Entrance',
      firmware: (data['firmware'] as String?) ?? model.firmware,
      signalStrength: (data['signalStrength'] as num?)?.round() ?? -52,
      guestPin: data['guestPin'] as String?,
      features: LockFeatures.fromMap(rawFeatures, model.defaultFeatures),
      updatedAt: rawTimestamp is Timestamp ? rawTimestamp.toDate() : null,
    );
  }
}

class DiscoveredIotDevice {
  const DiscoveredIotDevice({
    required this.id,
    required this.suggestedName,
    required this.room,
    required this.serial,
    required this.model,
    required this.battery,
    required this.rssi,
    required this.distanceLabel,
  });

  final String id;
  final String suggestedName;
  final String room;
  final String serial;
  final LockModelType model;
  final int battery;
  final int rssi;
  final String distanceLabel;
}

final Random _random = Random();

String generateValidSerial() {
  final digits = 100000 + _random.nextInt(900000);
  return 'LK$digits';
}

String generateGuestOtpPin() {
  return (100000 + _random.nextInt(900000)).toString();
}

List<DiscoveredIotDevice> discoverNearbyMockLocks() {
  return <DiscoveredIotDevice>[
    DiscoveredIotDevice(
      id: 'ble-${DateTime.now().millisecondsSinceEpoch}-1',
      suggestedName: 'Master Balcony Door',
      room: 'Bedroom',
      serial: generateValidSerial(),
      model: LockModelType.visionCam,
      battery: 96,
      rssi: -39,
      distanceLabel: '0.6m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-${DateTime.now().millisecondsSinceEpoch}-2',
      suggestedName: 'Backyard Pool Gate',
      room: 'Garden',
      serial: generateValidSerial(),
      model: LockModelType.solarGate,
      battery: 100,
      rssi: -47,
      distanceLabel: '1.8m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-${DateTime.now().millisecondsSinceEpoch}-3',
      suggestedName: 'Office Smart Entry',
      room: 'Studio',
      serial: generateValidSerial(),
      model: LockModelType.aegisUwb,
      battery: 89,
      rssi: -44,
      distanceLabel: '1.2m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-${DateTime.now().millisecondsSinceEpoch}-4',
      suggestedName: 'Battery Vault Locker',
      room: 'Garage',
      serial: generateValidSerial(),
      model: LockModelType.titanVault,
      battery: 91,
      rssi: -58,
      distanceLabel: '3.2m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-${DateTime.now().millisecondsSinceEpoch}-5',
      suggestedName: 'Gym Locker Cabinet',
      room: 'Storage',
      serial: generateValidSerial(),
      model: LockModelType.coreMini,
      battery: 74,
      rssi: -64,
      distanceLabel: '4.1m away',
    ),
  ];
}
