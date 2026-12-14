import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'automation_model.dart';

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
  solarCharge,
  dropSensor,
}

enum LockModelType {
  uwbShackle(
    id: 'uwb-shackle',
    displayName: 'AirShackle UWB Pro',
    shortName: 'AirShackle',
    tier: 'Flagship',
    protocol: 'Matter + UWB',
    firmware: 'v4.2.1',
    latestFirmware: 'v4.3.0',
    firmwareSizeKb: 412,
    firmwareChangelog:
        'Faster UWB proximity handover, lower BLE standby draw & AES-256-GCM key rotation patch.',
    tagline:
        'Hands-free UWB shackle release, NFC tap, 3D fingerprint & Guest OTP.',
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
      'UWB Hands-Free',
      'NFC Tap',
      'Touch ID',
      'One-Time PIN',
    ],
  ),
  bioPadlock(
    id: 'bio-padlock',
    displayName: 'TapLock Bio Pro',
    shortName: 'TapLock Bio',
    tier: 'Pro',
    protocol: 'BLE 5.3 + Wi-Fi',
    firmware: 'v3.4.2',
    latestFirmware: 'v3.5.0',
    firmwareSizeKb: 328,
    firmwareChangelog:
        'Improved capacitive fingerprint accuracy in rain & faster shackle solenoid release.',
    tagline:
        'Capacitive fingerprint padlock with temporary access PINs & cut alarm.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.biometric,
      LockCapability.guestPin,
      LockCapability.tamperAlarm,
    ],
    featureLabels: [
      'Battery',
      'Auto-Relock',
      'Touch ID',
      'One-Time PIN',
      'Cut Alarm',
    ],
  ),
  cargoScan(
    id: 'cargo-scan',
    displayName: 'CargoLock Fleet Pro',
    shortName: 'CargoLock',
    tier: 'Logistics',
    protocol: 'LTE-M + BLE',
    firmware: 'v3.6.0',
    latestFirmware: 'v3.7.1',
    firmwareSizeKb: 486,
    firmwareChangelog:
        '3-axis impact calibration tuning & LTE-M low-signal telemetry retry optimization.',
    tagline:
        'Logistics container padlock with courier OTP PIN, NFC badge, shock sensor & GPS.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.guestPin,
      LockCapability.nfcTap,
      LockCapability.dropSensor,
      LockCapability.tamperAlarm,
      LockCapability.geoTelemetry,
    ],
    featureLabels: [
      'Battery',
      'Courier OTP',
      'NFC Badge',
      'Shock Sensor',
      'GPS Tag',
    ],
  ),
  solarPadlock(
    id: 'solar-padlock',
    displayName: 'Helios Solar Padlock',
    shortName: 'Helios Solar',
    tier: 'Outdoor Solar',
    protocol: 'Zigbee + BLE',
    firmware: 'v2.8.0',
    latestFirmware: 'v2.9.2',
    firmwareSizeKb: 274,
    firmwareChangelog:
        'MPPT solar trickle efficiency +14% & IP68 enclosure moisture sensor calibration.',
    tagline:
        'IP68 weatherproof gate padlock with solar trickle strip & finder beep.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.solarCharge,
      LockCapability.findBeep,
      LockCapability.tamperAlarm,
    ],
    featureLabels: [
      'Battery + Solar',
      'IP68 Seal',
      'Auto-Relock',
      'Finder Beep',
    ],
  ),
  titanVault(
    id: 'titan-vault',
    displayName: 'Titan Boron Vault',
    shortName: 'Titan Vault',
    tier: 'Industrial',
    protocol: 'LoRaWAN + BLE',
    firmware: 'v3.9.0',
    latestFirmware: 'v4.0.0',
    firmwareSizeKb: 448,
    firmwareChangelog:
        'Dual-Auth handshake hardening & 110 dB tamper siren anti-mute firmware patch.',
    tagline:
        'Boron-steel shackle padlock with Dual-Auth shield, NFC keycard & 110dB siren.',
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
      '110dB Siren',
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
    latestFirmware: 'v2.2.0',
    firmwareSizeKb: 196,
    firmwareChangelog:
        'BLE 5.3 connection stability & extended battery voltage telemetry accuracy.',
    tagline:
        'Compact steel-shackle padlock with Auto-Relock & 85 dB acoustic finder.',
    capabilities: [
      LockCapability.autoLock,
      LockCapability.findBeep,
    ],
    featureLabels: [
      'Battery',
      'Auto-Relock',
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
    required this.latestFirmware,
    required this.firmwareSizeKb,
    required this.firmwareChangelog,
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
  final String latestFirmware;
  final int firmwareSizeKb;
  final String firmwareChangelog;
  final String tagline;
  final List<LockCapability> capabilities;
  final List<String> featureLabels;

  bool supports(LockCapability capability) => capabilities.contains(capability);

  LockFeatures get defaultFeatures => switch (this) {
        LockModelType.uwbShackle => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 30,
            biometricEnabled: true,
            proximityUnlockEnabled: true,
            proximityRangeMeters: 2.5,
            nfcEnabled: true,
            tamperAlarmEnabled: true,
          ),
        LockModelType.bioPadlock => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 30,
            biometricEnabled: true,
            tamperAlarmEnabled: true,
          ),
        LockModelType.cargoScan => const LockFeatures(
            autoLockEnabled: true,
            autoLockSeconds: 30,
            nfcEnabled: true,
            tamperAlarmEnabled: true,
            dropSensorEnabled: true,
          ),
        LockModelType.solarPadlock => const LockFeatures(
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
    this.solarBoostEnabled = false,
    this.dropSensorEnabled = false,
  });

  final bool autoLockEnabled;
  final int autoLockSeconds;
  final bool biometricEnabled;
  final bool proximityUnlockEnabled;
  final double proximityRangeMeters;
  final bool nfcEnabled;
  final bool tamperAlarmEnabled;
  final bool dualAuthEnabled;
  final bool solarBoostEnabled;
  final bool dropSensorEnabled;

  LockFeatures copyWith({
    bool? autoLockEnabled,
    int? autoLockSeconds,
    bool? biometricEnabled,
    bool? proximityUnlockEnabled,
    double? proximityRangeMeters,
    bool? nfcEnabled,
    bool? tamperAlarmEnabled,
    bool? dualAuthEnabled,
    bool? solarBoostEnabled,
    bool? dropSensorEnabled,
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
      solarBoostEnabled: solarBoostEnabled ?? this.solarBoostEnabled,
      dropSensorEnabled: dropSensorEnabled ?? this.dropSensorEnabled,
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
      'solarBoostEnabled': solarBoostEnabled,
      'dropSensorEnabled': dropSensorEnabled,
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
      solarBoostEnabled:
          (map['solarBoostEnabled'] as bool?) ?? defaults.solarBoostEnabled,
      dropSensorEnabled:
          (map['dropSensorEnabled'] as bool?) ?? defaults.dropSensorEnabled,
    );
  }
}

class SharedAccessEntry {
  const SharedAccessEntry({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.expiresLabel,
    required this.grantedAt,
  });

  final String id;
  final String name;
  final String email;
  final String role; // 'admin' | 'operator' | 'guest'
  final String expiresLabel;
  final String grantedAt;

  String get roleLabel => switch (role) {
        'admin' => 'Admin',
        'guest' => 'Guest',
        _ => 'Operator',
      };

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'expiresLabel': expiresLabel,
        'grantedAt': grantedAt,
      };

  factory SharedAccessEntry.fromMap(Map<String, dynamic> map) {
    return SharedAccessEntry(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      role: (map['role'] as String?) ?? 'operator',
      expiresLabel: (map['expiresLabel'] as String?) ?? 'Permanent',
      grantedAt: (map['grantedAt'] as String?) ?? '',
    );
  }
}

enum ComponentHealthLevel { healthy, warning, critical }

class HardwareComponentStatus {
  const HardwareComponentStatus({
    required this.id,
    required this.name,
    required this.metric,
    required this.statusLabel,
    required this.level,
  });

  final String id;
  final String name;
  final String metric;
  final String statusLabel;
  final ComponentHealthLevel level;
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
    this.zone = 'Unassigned',
    this.firmware = 'v2.1.4',
    this.signalStrength = -52,
    this.online = true,
    this.failedAttempts = 0,
    this.tamperAlert = false,
    this.tamperReason,
    this.sharedUsers = const <SharedAccessEntry>[],
    this.automations = const <LockAutomationRule>[],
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
  final String zone;
  final String firmware;
  final int signalStrength;
  final bool online;
  final int failedAttempts;
  final bool tamperAlert;
  final String? tamperReason;
  final List<SharedAccessEntry> sharedUsers;
  final List<LockAutomationRule> automations;
  final String? guestPin;
  final LockFeatures features;

  bool get isLocked => status == LockStatus.locked;
  bool get isLowBattery => battery < kLowBatteryThreshold;
  bool get isOffline => !online;
  bool get hasSecurityAlert => failedAttempts > 0 || tamperAlert;
  bool get hasFirmwareUpdate =>
      isFirmwareUpdateAvailable(firmware, model.latestFirmware);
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

    final rawShared = data['sharedUsers'];
    final sharedList = rawShared is List
        ? rawShared
            .whereType<Map>()
            .map((m) =>
                SharedAccessEntry.fromMap(Map<String, dynamic>.from(m)))
            .toList()
        : <SharedAccessEntry>[];

    final rawAutos = data['automations'];
    final automationsList = rawAutos is List
        ? rawAutos
            .whereType<Map>()
            .map((m) =>
                LockAutomationRule.fromMap(Map<String, dynamic>.from(m)))
            .toList()
        : <LockAutomationRule>[];

    return SmartLock(
      id: doc.id,
      name: (data['name'] as String?) ?? 'Unnamed Padlock',
      serial: (data['serial'] as String?) ?? '',
      status: LockStatus.fromString(data['status'] as String?),
      battery: batteryValue.clamp(0, 100),
      model: model,
      zone: (data['zone'] as String?) ??
          (data['room'] as String?) ??
          'Unassigned',
      firmware: (data['firmware'] as String?) ?? model.firmware,
      signalStrength: (data['signalStrength'] as num?)?.round() ?? -52,
      online: (data['online'] as bool?) ?? true,
      failedAttempts: (data['failedAttempts'] as num?)?.round() ?? 0,
      tamperAlert: (data['tamperAlert'] as bool?) ?? false,
      tamperReason: data['tamperReason'] as String?,
      sharedUsers: sharedList,
      automations: automationsList,
      guestPin: data['guestPin'] as String?,
      features: LockFeatures.fromMap(rawFeatures, model.defaultFeatures),
      updatedAt: rawTimestamp is Timestamp ? rawTimestamp.toDate() : null,
    );
  }
}

class DiscoveredIotDevice {
  const DiscoveredIotDevice({
    required this.id,
    required this.factoryName,
    required this.serial,
    required this.model,
    required this.battery,
    required this.rssi,
    required this.distanceLabel,
  });

  final String id;
  final String factoryName;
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

int generateRandomSignalStrength() {
  return -(37 + _random.nextInt(46));
}

String describeSignalQuality(int rssi) {
  if (rssi >= -50) return 'Excellent';
  if (rssi >= -65) return 'Good';
  if (rssi >= -75) return 'Fair';
  return 'Weak';
}

List<DiscoveredIotDevice> discoverNearbyMockLocks() {
  final ts = DateTime.now().millisecondsSinceEpoch;
  int jitter(int base) => (base + _random.nextInt(7) - 3).clamp(-88, -32);
  return <DiscoveredIotDevice>[
    DiscoveredIotDevice(
      id: 'ble-$ts-1',
      factoryName: LockModelType.uwbShackle.displayName,
      serial: generateValidSerial(),
      model: LockModelType.uwbShackle,
      battery: 96,
      rssi: jitter(-38),
      distanceLabel: '0.6m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-$ts-2',
      factoryName: LockModelType.bioPadlock.displayName,
      serial: generateValidSerial(),
      model: LockModelType.bioPadlock,
      battery: 92,
      rssi: jitter(-48),
      distanceLabel: '1.3m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-$ts-3',
      factoryName: LockModelType.cargoScan.displayName,
      serial: generateValidSerial(),
      model: LockModelType.cargoScan,
      battery: 89,
      rssi: jitter(-58),
      distanceLabel: '2.4m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-$ts-4',
      factoryName: LockModelType.solarPadlock.displayName,
      serial: generateValidSerial(),
      model: LockModelType.solarPadlock,
      battery: 100,
      rssi: jitter(-66),
      distanceLabel: '3.6m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-$ts-5',
      factoryName: LockModelType.titanVault.displayName,
      serial: generateValidSerial(),
      model: LockModelType.titanVault,
      battery: 94,
      rssi: jitter(-74),
      distanceLabel: '5.1m away',
    ),
    DiscoveredIotDevice(
      id: 'ble-$ts-6',
      factoryName: LockModelType.coreMini.displayName,
      serial: generateValidSerial(),
      model: LockModelType.coreMini,
      battery: 84,
      rssi: jitter(-81),
      distanceLabel: '6.8m away',
    ),
  ];
}

const List<String> kSiteZonePresets = <String>[
  'Warehouse',
  'Loading Dock',
  'Yard',
  'Logistics',
  'Server Room',
  'Rooftop',
  'Tool Bay',
  'Perimeter',
];

List<int> parseSemver(String version) {
  final cleaned = version.trim().replaceFirst(RegExp(r'^[vV]'), '');
  final parts = cleaned.split('.');
  return [
    int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0,
    int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0,
    int.tryParse(parts.length > 2 ? parts[2] : '') ?? 0,
  ];
}

bool isFirmwareUpdateAvailable(String current, String latest) {
  final c = parseSemver(current);
  final l = parseSemver(latest);
  if (l[0] != c[0]) return l[0] > c[0];
  if (l[1] != c[1]) return l[1] > c[1];
  return l[2] > c[2];
}

List<HardwareComponentStatus> getHardwareComponents(SmartLock lock) {
  final hash = lock.id.codeUnits.fold<int>(0, (acc, v) => acc + v);
  final cellHealth = (98 - (hash % 15)).clamp(78, 99);
  final cycles = 48 + (hash % 190);
  final voltage = (3.2 + (lock.battery / 100.0) * 1.0).toStringAsFixed(2);
  final sig = describeSignalQuality(lock.signalStrength);

  final items = <HardwareComponentStatus>[
    HardwareComponentStatus(
      id: 'battery-cell',
      name: 'Battery Cell Health',
      metric: '$cellHealth% · ${voltage}V · $cycles cycles',
      statusLabel: lock.isLowBattery
          ? 'Low'
          : (cellHealth >= 85 ? 'Good' : 'Aging'),
      level: lock.battery <= 10
          ? ComponentHealthLevel.critical
          : (lock.isLowBattery || cellHealth < 85)
              ? ComponentHealthLevel.warning
              : ComponentHealthLevel.healthy,
    ),
    HardwareComponentStatus(
      id: 'shackle-motor',
      name: 'Shackle Solenoid',
      metric: lock.online ? '18ms latch · 0 jams' : 'Radio link lost',
      statusLabel: lock.online ? 'Healthy' : 'Offline',
      level: lock.online
          ? ComponentHealthLevel.healthy
          : ComponentHealthLevel.critical,
    ),
  ];

  switch (lock.model) {
    case LockModelType.uwbShackle:
      items.addAll([
        HardwareComponentStatus(
          id: 'uwb-chip',
          name: 'UWB Ranging Chip',
          metric: lock.features.proximityUnlockEnabled
              ? 'Active · ±5cm (${lock.signalStrength} dBm)'
              : 'Standby mode',
          statusLabel: lock.online ? 'Calibrated' : 'Offline',
          level: lock.online
              ? ComponentHealthLevel.healthy
              : ComponentHealthLevel.warning,
        ),
        HardwareComponentStatus(
          id: 'bio-sensor',
          name: '3D Touch ID Sensor',
          metric: 'Capacitive · 99.6% match',
          statusLabel: lock.failedAttempts > 0 ? 'Check' : 'Clean',
          level: lock.failedAttempts >= 3
              ? ComponentHealthLevel.warning
              : ComponentHealthLevel.healthy,
        ),
        HardwareComponentStatus(
          id: 'nfc-coil',
          name: 'NFC Coil Antenna',
          metric: '13.56 MHz ISO 14443-A',
          statusLabel: lock.features.nfcEnabled ? 'Active' : 'Paused',
          level: ComponentHealthLevel.healthy,
        ),
        HardwareComponentStatus(
          id: 'seal',
          name: 'IP67 Weather Seal',
          metric: 'Gasket integrity verified',
          statusLabel: lock.tamperAlert ? 'Inspect' : 'Intact',
          level: lock.tamperAlert
              ? ComponentHealthLevel.critical
              : ComponentHealthLevel.healthy,
        ),
      ]);
      break;
    case LockModelType.bioPadlock:
      items.addAll([
        HardwareComponentStatus(
          id: 'bio-sensor',
          name: 'Fingerprint Sensor',
          metric: 'Capacitive · 0.3s latch',
          statusLabel: lock.failedAttempts > 0 ? 'Alert' : 'Optimal',
          level: lock.failedAttempts >= 3
              ? ComponentHealthLevel.warning
              : ComponentHealthLevel.healthy,
        ),
        HardwareComponentStatus(
          id: 'wifi-bridge',
          name: 'BLE / Wi-Fi Radio',
          metric: '${lock.signalStrength} dBm ($sig)',
          statusLabel: lock.online ? sig : 'Offline',
          level: !lock.online
              ? ComponentHealthLevel.critical
              : (lock.signalStrength < -75
                  ? ComponentHealthLevel.warning
                  : ComponentHealthLevel.healthy),
        ),
        HardwareComponentStatus(
          id: 'cut-loop',
          name: 'Anti-Cut Loop',
          metric: 'Continuity 0.4 Ω',
          statusLabel: lock.tamperAlert ? 'Triggered' : 'Intact',
          level: lock.tamperAlert
              ? ComponentHealthLevel.critical
              : ComponentHealthLevel.healthy,
        ),
      ]);
      break;
    case LockModelType.cargoScan:
      items.addAll([
        HardwareComponentStatus(
          id: 'accel',
          name: '3-Axis Shock Sensor',
          metric: lock.tamperAlert
              ? 'Impact threshold exceeded'
              : 'Baseline 0.02G · Armed',
          statusLabel: lock.tamperAlert ? 'Triggered' : 'Armed',
          level: lock.tamperAlert
              ? ComponentHealthLevel.critical
              : ComponentHealthLevel.healthy,
        ),
        HardwareComponentStatus(
          id: 'ltem',
          name: 'LTE-M Modem',
          metric: '${lock.signalStrength} dBm ($sig)',
          statusLabel: lock.online ? 'Registered' : 'Offline',
          level: !lock.online
              ? ComponentHealthLevel.critical
              : (lock.signalStrength < -75
                  ? ComponentHealthLevel.warning
                  : ComponentHealthLevel.healthy),
        ),
        HardwareComponentStatus(
          id: 'gps',
          name: 'GPS Asset Receiver',
          metric: '3D Fix · 8 satellites',
          statusLabel: lock.online ? 'Locked' : 'Last Fix',
          level: lock.online
              ? ComponentHealthLevel.healthy
              : ComponentHealthLevel.warning,
        ),
      ]);
      break;
    case LockModelType.solarPadlock:
      items.addAll([
        HardwareComponentStatus(
          id: 'solar-panel',
          name: 'Solar Trickle Strip',
          metric: lock.features.solarBoostEnabled
              ? '+4.2W MPPT · 96% eff.'
              : '+1.8W standard trickle',
          statusLabel: 'Active',
          level: ComponentHealthLevel.healthy,
        ),
        HardwareComponentStatus(
          id: 'ip68-moisture',
          name: 'IP68 Moisture Sensor',
          metric: 'Enclosure 0% RH',
          statusLabel: lock.tamperAlert ? 'Check' : 'Dry',
          level: lock.tamperAlert
              ? ComponentHealthLevel.critical
              : ComponentHealthLevel.healthy,
        ),
        HardwareComponentStatus(
          id: 'zigbee',
          name: 'Zigbee 3.0 Radio',
          metric: '${lock.signalStrength} dBm ($sig)',
          statusLabel: lock.online ? sig : 'Offline',
          level: !lock.online
              ? ComponentHealthLevel.critical
              : (lock.signalStrength < -75
                  ? ComponentHealthLevel.warning
                  : ComponentHealthLevel.healthy),
        ),
      ]);
      break;
    case LockModelType.titanVault:
      items.addAll([
        HardwareComponentStatus(
          id: 'boron-shackle',
          name: 'Boron Shackle Sensor',
          metric: '14mm alloy · tension OK',
          statusLabel: lock.tamperAlert ? 'Tamper' : 'Intact',
          level: lock.tamperAlert
              ? ComponentHealthLevel.critical
              : ComponentHealthLevel.healthy,
        ),
        HardwareComponentStatus(
          id: 'siren-driver',
          name: '110 dB Piezo Siren',
          metric: lock.features.tamperAlarmEnabled
              ? 'Armed · Driver OK'
              : 'Disarmed',
          statusLabel: 'Ready',
          level: ComponentHealthLevel.healthy,
        ),
        HardwareComponentStatus(
          id: 'lorawan',
          name: 'LoRaWAN Radio',
          metric: '${lock.signalStrength} dBm · SF7',
          statusLabel: lock.online ? 'Linked' : 'Offline',
          level: !lock.online
              ? ComponentHealthLevel.critical
              : (lock.signalStrength < -75
                  ? ComponentHealthLevel.warning
                  : ComponentHealthLevel.healthy),
        ),
      ]);
      break;
    case LockModelType.coreMini:
      items.addAll([
        HardwareComponentStatus(
          id: 'ble-soc',
          name: 'BLE 5.3 Controller',
          metric: '${lock.signalStrength} dBm ($sig)',
          statusLabel: lock.online ? sig : 'Offline',
          level: !lock.online
              ? ComponentHealthLevel.critical
              : (lock.signalStrength < -75
                  ? ComponentHealthLevel.warning
                  : ComponentHealthLevel.healthy),
        ),
        HardwareComponentStatus(
          id: 'buzzer',
          name: '85 dB Acoustic Finder',
          metric: 'Piezo transducer OK',
          statusLabel: 'Ready',
          level: ComponentHealthLevel.healthy,
        ),
      ]);
      break;
  }

  return items;
}
