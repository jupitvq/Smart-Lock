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
}

enum LockModelType {
  coreMini(
    id: 'core-mini',
    displayName: 'LockCore Mini',
    tier: 'Entry',
    protocol: 'BLE 5.3',
    firmware: 'v2.1.4',
    tagline: 'Compact everyday padlock with Auto-Lock & acoustic finder.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.findBeep,
    ],
    featureLabels: [
      'Battery Monitor',
      'Auto-Lock Timer',
      'Acoustic Finder',
    ],
  ),
  sentinelBio(
    id: 'sentinel-bio',
    displayName: 'Sentinel Pro Bio',
    tier: 'Pro',
    protocol: 'BLE 5.3 + Wi-Fi 6',
    firmware: 'v3.4.2',
    tagline: 'Fingerprint touch sensor, temporary guest PINs & tamper siren.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.biometric,
      LockCapability.guestPin,
      LockCapability.tamperAlarm,
    ],
    featureLabels: [
      'Battery Monitor',
      'Auto-Lock Timer',
      'Biometric Touch ID',
      'Guest OTP PIN',
      'Tamper Alarm',
    ],
  ),
  aegisUwb(
    id: 'aegis-uwb',
    displayName: 'Aegis Ultra UWB',
    tier: 'Flagship',
    protocol: 'Matter + Thread + UWB',
    firmware: 'v4.2.1',
    tagline:
        'Hands-free UWB proximity unlock, NFC tap, biometrics & IP68 sensors.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.uwbProximity,
      LockCapability.biometric,
      LockCapability.nfcTap,
      LockCapability.guestPin,
      LockCapability.tamperAlarm,
    ],
    featureLabels: [
      'Battery Monitor',
      'UWB Hands-Free',
      'NFC Tap-to-Unlock',
      'Biometric ID',
      'Guest OTP PIN',
      'Tamper Alarm',
    ],
  ),
  titanVault(
    id: 'titan-vault',
    displayName: 'Titan Vault Industrial',
    tier: 'Industrial',
    protocol: 'LoRaWAN + BLE 5.3',
    firmware: 'v3.9.0',
    tagline:
        'Dual-Auth safety shield, NFC keycard, seismic siren & GPS telemetry.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.dualAuth,
      LockCapability.nfcTap,
      LockCapability.tamperAlarm,
      LockCapability.geoTelemetry,
    ],
    featureLabels: [
      'Battery Monitor',
      'Dual-Auth Shield',
      'NFC Keycard',
      'Seismic Siren',
      'GPS Geo-Tag',
    ],
  );

  const LockModelType({
    required this.id,
    required this.displayName,
    required this.tier,
    required this.protocol,
    required this.firmware,
    required this.tagline,
    required this.capabilities,
    required this.featureLabels,
  });

  final String id;
  final String displayName;
  final String tier;
  final String protocol;
  final String firmware;
  final String tagline;
  final List<LockCapability> capabilities;
  final List<String> featureLabels;

  bool supports(LockCapability capability) => capabilities.contains(capability);

  LockFeatures get defaultFeatures => switch (this) {
        LockModelType.coreMini => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 30,
          ),
        LockModelType.sentinelBio => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 30,
            biometricEnabled: true,
            tamperAlarmEnabled: true,
          ),
        LockModelType.aegisUwb => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 30,
            biometricEnabled: true,
            proximityUnlockEnabled: true,
            proximityRangeMeters: 2.5,
            nfcEnabled: true,
            tamperAlarmEnabled: true,
          ),
        LockModelType.titanVault => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 15,
            dualAuthEnabled: true,
            nfcEnabled: true,
            tamperAlarmEnabled: true,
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
  });

  final bool autoLockEnabled;
  final int autoLockSeconds;
  final bool biometricEnabled;
  final bool proximityUnlockEnabled;
  final double proximityRangeMeters;
  final bool nfcEnabled;
  final bool tamperAlarmEnabled;
  final bool dualAuthEnabled;

  LockFeatures copyWith({
    bool? autoLockEnabled,
    int? autoLockSeconds,
    bool? biometricEnabled,
    bool? proximityUnlockEnabled,
    double? proximityRangeMeters,
    bool? nfcEnabled,
    bool? tamperAlarmEnabled,
    bool? dualAuthEnabled,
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
    this.room = 'Main Area',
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
      room: (data['room'] as String?) ?? 'Main Area',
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
      suggestedName: 'Front Studio Smart Door',
      room: 'Front Entry',
      serial: generateValidSerial(),
      model: LockModelType.aegisUwb,
      battery: 98,
      rssi: -41,
      distanceLabel: '0.8m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-${DateTime.now().millisecondsSinceEpoch}-2',
      suggestedName: 'Garage Side Gate',
      room: 'Garage',
      serial: generateValidSerial(),
      model: LockModelType.sentinelBio,
      battery: 84,
      rssi: -52,
      distanceLabel: '2.1m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-${DateTime.now().millisecondsSinceEpoch}-3',
      suggestedName: 'Generator Vault Cage',
      room: 'Utility Yard',
      serial: generateValidSerial(),
      model: LockModelType.titanVault,
      battery: 91,
      rssi: -59,
      distanceLabel: '3.6m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-${DateTime.now().millisecondsSinceEpoch}-4',
      suggestedName: 'Tool Locker Cabinet',
      room: 'Workshop',
      serial: generateValidSerial(),
      model: LockModelType.coreMini,
      battery: 76,
      rssi: -64,
      distanceLabel: '4.4m away',
    ),
  ];
}
