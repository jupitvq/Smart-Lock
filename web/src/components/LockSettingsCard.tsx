import { useEffect, useRef, useState } from 'react';
import {
  AlertTriangle,
  BatteryCharging,
  CheckCircle2,
  Cpu,
  Download,
  RefreshCw,
  Save,
  Settings,
  ShieldCheck,
  Square,
  Stethoscope,
  Trash2,
  Wifi,
  WifiOff,
} from 'lucide-react';
import { Portal } from '@ark-ui/react/portal';
import { Box, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import {
  Alert,
  Badge,
  Button,
  Card,
  CloseButton,
  Code,
  Dialog,
  Field,
  Icon,
  Input,
  Progress,
  Text,
  toaster,
} from '@/components/ui';
import { useCooldown } from '@/hooks/useCooldown';
import {
  describeSignalQuality,
  isFirmwareUpdateAvailable,
  resolveLockModel,
  SITE_ZONE_PRESETS,
} from '@/lib/lockModels';
import { isLowBattery } from '@/lib/validation';
import { deleteLock, updateLockConfig } from '@/services/lockService';
import type { SmartLock } from '@/types/lock';

interface LockSettingsCardProps {
  lock: SmartLock;
  onDeleted: () => void;
}

interface DiagnosticResult {
  checkedAt: string;
  voltage: string;
  solenoid: string;
  radio: string;
  secureElement: string;
}

const OTA_STAGES: ReadonlyArray<{ progress: number; label: string }> = [
  { progress: 22, label: 'Verifying hardware signature & SHA-256 manifest...' },
  { progress: 56, label: 'Transferring encrypted firmware image over radio...' },
  { progress: 84, label: 'Flashing secure padlock bootloader...' },
  { progress: 100, label: 'Validating checksum & restarting padlock MCU...' },
];

export function LockSettingsCard({ lock, onDeleted }: LockSettingsCardProps) {
  const spec = resolveLockModel(lock.model);
  const { startCooldown, getRemaining } = useCooldown();

  const [nameInput, setNameInput] = useState(lock.name);
  const [zoneInput, setZoneInput] = useState(lock.zone);
  const [nameError, setNameError] = useState<string | null>(null);
  const [savingConfig, setSavingConfig] = useState(false);

  // OTA Firmware state
  const [otaRunning, setOtaRunning] = useState(false);
  const [otaProgress, setOtaProgress] = useState(0);
  const [otaStageLabel, setOtaStageLabel] = useState('');
  const [checkingUpdate, setCheckingUpdate] = useState(false);

  // Hardware maintenance state
  const [runningDiag, setRunningDiag] = useState(false);
  const [diagResult, setDiagResult] = useState<DiagnosticResult | null>(null);
  const [charging, setCharging] = useState(false);
  const [chargingLevel, setChargingLevel] = useState(lock.battery);
  const chargingTimerRef = useRef<number | null>(null);
  const chargingLevelRef = useRef(lock.battery);
  const lastSyncedBatteryRef = useRef(lock.battery);

  // Unpair confirmation dialog
  const [deleteDialogOpen, setDeleteDialogOpen] = useState(false);
  const [deleting, setDeleting] = useState(false);

  const mountedRef = useRef(true);
  useEffect(() => {
    mountedRef.current = true;
    return () => {
      mountedRef.current = false;
      if (chargingTimerRef.current !== null) {
        window.clearInterval(chargingTimerRef.current);
        chargingTimerRef.current = null;
      }
    };
  }, []);

  // Keep form synced when lock changes remotely (e.g. renamed from Mobile)
  useEffect(() => {
    setNameInput(lock.name);
  }, [lock.name]);

  useEffect(() => {
    setZoneInput(lock.zone);
  }, [lock.zone]);

  useEffect(() => {
    if (!charging) {
      setChargingLevel(lock.battery);
      chargingLevelRef.current = lock.battery;
      lastSyncedBatteryRef.current = lock.battery;
    }
  }, [lock.battery, charging]);

  const updateAvailable = isFirmwareUpdateAvailable(
    lock.firmware,
    spec.latestFirmware,
  );
  const lowBattery = isLowBattery(lock.battery);
  const hasConfigChanges =
    nameInput.trim() !== lock.name ||
    (zoneInput.trim() || 'Warehouse') !== lock.zone;

  const checkCd = getRemaining('fw-check');
  const diagCd = getRemaining('diag');

  async function handleSaveConfig(e: React.FormEvent) {
    e.preventDefault();
    const trimmedName = nameInput.trim();
    if (!trimmedName) {
      setNameError('Padlock name is required.');
      return;
    }
    if (trimmedName.length > 100) {
      setNameError('Padlock name must be 100 characters or fewer.');
      return;
    }

    setNameError(null);
    setSavingConfig(true);
    try {
      const normalizedZone = zoneInput.trim() || 'Warehouse';
      await updateLockConfig(lock.id, {
        name: trimmedName,
        zone: normalizedZone,
      });
      toaster.create({
        type: 'success',
        title: 'Padlock settings saved',
        description: `Updated "${trimmedName}" (${normalizedZone}) · synced across devices.`,
        closable: true,
      });
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Failed to save settings',
        description:
          err instanceof Error ? err.message : 'Unable to update padlock.',
        closable: true,
      });
    } finally {
      if (mountedRef.current) setSavingConfig(false);
    }
  }

  async function handleCheckUpdates() {
    if (checkingUpdate || otaRunning || checkCd > 0) return;
    setCheckingUpdate(true);
    await new Promise((r) => setTimeout(r, 700));
    if (!mountedRef.current) return;
    setCheckingUpdate(false);
    startCooldown('fw-check', 5);

    if (updateAvailable) {
      toaster.create({
        type: 'info',
        title: `Firmware ${spec.latestFirmware} available`,
        description: `${spec.firmwareSizeKb} KB signed OTA package ready for "${lock.name}".`,
        closable: true,
      });
    } else {
      toaster.create({
        type: 'success',
        title: 'Firmware is up to date',
        description: `"${lock.name}" is already running the latest ${lock.firmware}.`,
        closable: true,
      });
    }
  }

  async function handleInstallFirmware() {
    if (otaRunning || !updateAvailable) return;
    if (!lock.online) {
      toaster.create({
        type: 'warning',
        title: 'Padlock is offline',
        description: `Reconnect "${lock.name}" before installing OTA firmware.`,
        closable: true,
      });
      return;
    }
    if (lowBattery) {
      toaster.create({
        type: 'warning',
        title: 'Battery too low for OTA update',
        description: `Charge "${lock.name}" to at least 20% before flashing firmware (currently ${lock.battery}%).`,
        closable: true,
      });
      return;
    }

    setOtaRunning(true);
    setOtaProgress(8);
    setOtaStageLabel('Initiating encrypted OTA session...');

    try {
      for (const stage of OTA_STAGES) {
        await new Promise((r) => setTimeout(r, 750));
        if (!mountedRef.current) return;
        setOtaProgress(stage.progress);
        setOtaStageLabel(stage.label);
      }

      await updateLockConfig(lock.id, { firmware: spec.latestFirmware });
      if (!mountedRef.current) return;

      toaster.create({
        type: 'success',
        title: `Updated to ${spec.latestFirmware}`,
        description: `"${lock.name}" rebooted cleanly and synced firmware version.`,
        closable: true,
      });
    } catch (err) {
      if (!mountedRef.current) return;
      toaster.create({
        type: 'error',
        title: 'OTA firmware flash failed',
        description:
          err instanceof Error ? err.message : 'Unable to complete OTA flash.',
        closable: true,
      });
    } finally {
      if (mountedRef.current) {
        setOtaRunning(false);
        setOtaProgress(0);
        setOtaStageLabel('');
      }
    }
  }

  async function handleRunDiagnostics() {
    if (runningDiag || diagCd > 0) return;
    setRunningDiag(true);
    await new Promise((r) => setTimeout(r, 900));
    if (!mountedRef.current) return;

    const voltage = (3.2 + (lock.battery / 100) * 1.0).toFixed(2);
    const sigQuality = describeSignalQuality(lock.signalStrength);

    setDiagResult({
      checkedAt: new Date().toLocaleTimeString(),
      voltage: `${voltage}V (${lock.battery}%)`,
      solenoid: 'Nominal · 18ms response',
      radio: `${lock.signalStrength} dBm (${sigQuality.label})`,
      secureElement: 'AES-256-GCM · Verified',
    });
    setRunningDiag(false);
    startCooldown('diag', 6);
    toaster.create({
      type: 'success',
      title: 'Hardware self-test passed',
      description: `All subsystems nominal on "${lock.name}".`,
      closable: true,
    });
  }

  function stopChargingTimer() {
    if (chargingTimerRef.current !== null) {
      window.clearInterval(chargingTimerRef.current);
      chargingTimerRef.current = null;
    }
  }

  async function handleToggleCharging() {
    if (charging) {
      stopChargingTimer();
      setCharging(false);
      const finalLevel = chargingLevelRef.current;
      try {
        if (finalLevel !== lastSyncedBatteryRef.current) {
          await updateLockConfig(lock.id, { battery: finalLevel });
          lastSyncedBatteryRef.current = finalLevel;
        }
        if (mountedRef.current) {
          toaster.create({
            type: 'info',
            title: `Charging paused at ${finalLevel}%`,
            description: `Battery level synced for "${lock.name}".`,
            closable: true,
          });
        }
      } catch (err) {
        if (mountedRef.current) {
          toaster.create({
            type: 'error',
            title: 'Battery sync failed',
            description:
              err instanceof Error ? err.message : 'Unable to save battery.',
            closable: true,
          });
        }
      }
      return;
    }

    if (lock.battery >= 100) return;

    const startLevel = lock.battery;
    chargingLevelRef.current = startLevel;
    lastSyncedBatteryRef.current = startLevel;
    setChargingLevel(startLevel);
    setCharging(true);

    chargingTimerRef.current = window.setInterval(() => {
      if (!mountedRef.current) {
        stopChargingTimer();
        return;
      }

      const prev = chargingLevelRef.current;
      const next = Math.min(100, prev + 2);
      chargingLevelRef.current = next;
      setChargingLevel(next);

      const crossedLowThreshold = prev < 20 && next >= 20;
      const hitCheckpoint = next - lastSyncedBatteryRef.current >= 10;
      const reachedFull = next >= 100;

      if (crossedLowThreshold || hitCheckpoint || reachedFull) {
        lastSyncedBatteryRef.current = next;
        updateLockConfig(lock.id, { battery: next }).catch(() => {
          // Next checkpoint or stop will retry sync
        });
      }

      if (reachedFull) {
        stopChargingTimer();
        setCharging(false);
        toaster.create({
          type: 'success',
          title: 'Battery fully charged (100%)',
          description: `"${lock.name}" finished charging and synced across devices.`,
          closable: true,
        });
      }
    }, 280);
  }

  async function handleConfirmDelete() {
    if (deleting) return;
    setDeleting(true);
    try {
      const removedName = lock.name;
      await deleteLock(lock.id);
      toaster.create({
        type: 'info',
        title: 'Padlock unpaired',
        description: `"${removedName}" (${lock.serial}) has been removed from your fleet.`,
        closable: true,
      });
      setDeleteDialogOpen(false);
      onDeleted();
    } catch (err) {
      if (!mountedRef.current) return;
      toaster.create({
        type: 'error',
        title: 'Failed to unpair padlock',
        description:
          err instanceof Error ? err.message : 'Unable to remove padlock.',
        closable: true,
      });
      setDeleting(false);
    }
  }

  return (
    <>
      <Card.Root variant="outline">
        <Card.Header pb="4">
          <Flex
            align="center"
            justify="space-between"
            gap="3"
            flexWrap="wrap"
          >
            <Stack gap="1">
              <HStack gap="2">
                <Icon size="md" color="indigo.11">
                  <Settings />
                </Icon>
                <Card.Title>Device Configuration &amp; Firmware</Card.Title>
              </HStack>
              <Card.Description>
                Rename padlock, assign site zone, install OTA firmware updates &amp;
                run hardware maintenance
              </Card.Description>
            </Stack>

            <Badge
              variant="subtle"
              size="sm"
              colorPalette={updateAvailable ? 'indigo' : 'green'}
            >
              <Icon size="xs">
                {updateAvailable ? <Download /> : <CheckCircle2 />}
              </Icon>
              {updateAvailable
                ? `OTA ${spec.latestFirmware} available`
                : `Firmware ${lock.firmware} · Up to date`}
            </Badge>
          </Flex>
        </Card.Header>

        <Card.Body pt="0" gap="5">
          <Grid columns={{ base: 1, lg: 2 }} gap="4">
            {/* 1. RENAME & SITE ZONE */}
            <Card.Root variant="subtle">
              <Card.Body p="4" gap="3.5">
                <HStack justify="space-between">
                  <Text fontSize="sm" fontWeight="semibold">
                    General Settings
                  </Text>
                  <Code size="sm" variant="subtle">
                    {lock.serial}
                  </Code>
                </HStack>

                <form onSubmit={handleSaveConfig}>
                  <Stack gap="3">
                    <Field.Root invalid={Boolean(nameError)}>
                      <Field.Label>Padlock Name</Field.Label>
                      <Input
                        value={nameInput}
                        onChange={(e) => {
                          setNameInput(e.target.value);
                          if (nameError) setNameError(null);
                        }}
                        placeholder="e.g., Warehouse Main Gate"
                        maxLength={100}
                        disabled={savingConfig}
                      />
                      {nameError && (
                        <Field.ErrorText>{nameError}</Field.ErrorText>
                      )}
                    </Field.Root>

                    <Field.Root>
                      <Field.Label>Site Zone / Location</Field.Label>
                      <Input
                        value={zoneInput}
                        onChange={(e) => setZoneInput(e.target.value)}
                        placeholder="e.g., Loading Dock"
                        maxLength={40}
                        disabled={savingConfig}
                      />
                      <Flex gap="1.5" flexWrap="wrap" mt="1.5">
                        {SITE_ZONE_PRESETS.map((preset) => {
                          const active =
                            zoneInput.trim().toLowerCase() ===
                            preset.toLowerCase();
                          return (
                            <Button
                              key={preset}
                              type="button"
                              size="2xs"
                              variant={active ? 'solid' : 'outline'}
                              colorPalette={active ? 'indigo' : 'gray'}
                              disabled={savingConfig}
                              onClick={() => setZoneInput(preset)}
                            >
                              {preset}
                            </Button>
                          );
                        })}
                      </Flex>
                    </Field.Root>

                    <Flex justify="flex-end" pt="1">
                      <Button
                        type="submit"
                        size="sm"
                        colorPalette="indigo"
                        loading={savingConfig}
                        loadingText="Saving..."
                        disabled={!hasConfigChanges || savingConfig}
                      >
                        <Icon size="xs">
                          <Save />
                        </Icon>
                        Save Changes
                      </Button>
                    </Flex>
                  </Stack>
                </form>
              </Card.Body>
            </Card.Root>

            {/* 2. OTA FIRMWARE UPDATE */}
            <Card.Root variant="subtle">
              <Card.Body p="4" gap="3.5" justifyContent="space-between">
                <Stack gap="3">
                  <Flex align="center" justify="space-between" gap="2">
                    <HStack gap="2">
                      <Icon size="sm" color="indigo.11">
                        <Cpu />
                      </Icon>
                      <Text fontSize="sm" fontWeight="semibold">
                        OTA Firmware Update
                      </Text>
                    </HStack>
                    <Badge
                      size="sm"
                      variant="subtle"
                      colorPalette={updateAvailable ? 'amber' : 'green'}
                    >
                      {updateAvailable ? 'Update Ready' : 'Latest'}
                    </Badge>
                  </Flex>

                  <HStack gap="2" flexWrap="wrap">
                    <Code size="sm" variant="subtle">
                      Current: {lock.firmware}
                    </Code>
                    <Text fontSize="xs" color="fg.muted">
                      →
                    </Text>
                    <Code size="sm" variant="subtle">
                      Latest: {spec.latestFirmware}
                    </Code>
                    <Text fontSize="xs" color="fg.muted">
                      ({spec.firmwareSizeKb} KB)
                    </Text>
                  </HStack>

                  <Box
                    p="3"
                    borderRadius="l2"
                    bg="gray.surface.bg"
                    borderWidth="1px"
                    borderColor="border"
                  >
                    <Text fontSize="xs" fontWeight="semibold" mb="1">
                      Release Notes ({spec.latestFirmware})
                    </Text>
                    <Text fontSize="xs" color="fg.muted">
                      {spec.firmwareChangelog}
                    </Text>
                  </Box>

                  {otaRunning && (
                    <Stack gap="1.5">
                      <Progress.Root
                        value={otaProgress}
                        min={0}
                        max={100}
                        size="sm"
                        colorPalette="indigo"
                      >
                        <Flex justify="space-between" mb="1">
                          <Progress.Label>
                            <Text fontSize="xs" color="fg.muted">
                              {otaStageLabel}
                            </Text>
                          </Progress.Label>
                          <Progress.ValueText />
                        </Flex>
                        <Progress.Track>
                          <Progress.Range />
                        </Progress.Track>
                      </Progress.Root>
                    </Stack>
                  )}

                  {updateAvailable && lowBattery && !otaRunning && (
                    <Alert.Root status="warning" variant="surface" size="md">
                      <Alert.Indicator>
                        <AlertTriangle />
                      </Alert.Indicator>
                      <Alert.Content>
                        <Alert.Description>
                          Battery must be at least 20% to install OTA updates
                          (currently {lock.battery}%).
                        </Alert.Description>
                      </Alert.Content>
                    </Alert.Root>
                  )}
                </Stack>

                <HStack gap="2" flexWrap="wrap" justify="flex-end" pt="1">
                  <Button
                    type="button"
                    size="sm"
                    variant="outline"
                    colorPalette="gray"
                    loading={checkingUpdate}
                    disabled={otaRunning || checkCd > 0}
                    onClick={handleCheckUpdates}
                  >
                    <Icon size="xs">
                      <RefreshCw />
                    </Icon>
                    {checkCd > 0 ? `Wait (${checkCd}s)` : 'Check Updates'}
                  </Button>

                  <Button
                    type="button"
                    size="sm"
                    colorPalette="indigo"
                    loading={otaRunning}
                    loadingText={`Flashing ${otaProgress}%`}
                    disabled={
                      !updateAvailable ||
                      lowBattery ||
                      !lock.online ||
                      otaRunning
                    }
                    onClick={handleInstallFirmware}
                  >
                    <Icon size="xs">
                      <Download />
                    </Icon>
                    {updateAvailable
                      ? `Install ${spec.latestFirmware}`
                      : 'Up to Date'}
                  </Button>
                </HStack>
              </Card.Body>
            </Card.Root>
          </Grid>

          {/* 3. HARDWARE MAINTENANCE & DANGER ZONE */}
          <Box
            pt="4"
            borderTopWidth="1px"
            borderColor="border"
          >
            <Flex
              direction={{ base: 'column', md: 'row' }}
              align={{ base: 'stretch', md: 'center' }}
              justify="space-between"
              gap="3"
            >
              <HStack gap="2.5" flexWrap="wrap">
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  colorPalette="gray"
                  loading={runningDiag}
                  loadingText="Testing..."
                  disabled={runningDiag || diagCd > 0}
                  onClick={handleRunDiagnostics}
                >
                  <Icon size="xs">
                    <Stethoscope />
                  </Icon>
                  {diagCd > 0 ? `Self-Test (${diagCd}s)` : 'Run Self-Test'}
                </Button>

                <Button
                  type="button"
                  size="sm"
                  variant={charging ? 'solid' : 'outline'}
                  colorPalette={charging ? 'amber' : 'green'}
                  disabled={!charging && lock.battery >= 100}
                  onClick={handleToggleCharging}
                >
                  <Icon size="xs">
                    {charging ? <Square /> : <BatteryCharging />}
                  </Icon>
                  {charging
                    ? `Stop Charging (${chargingLevel}%)`
                    : lock.battery >= 100
                      ? 'Battery Full (100%)'
                      : 'Simulate Charging'}
                </Button>

                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  colorPalette={lock.online ? 'amber' : 'indigo'}
                  disabled={charging || otaRunning}
                  onClick={async () => {
                    const nextOnline = !lock.online;
                    await updateLockConfig(lock.id, { online: nextOnline });
                    toaster.create({
                      type: nextOnline ? 'success' : 'warning',
                      title: nextOnline
                        ? `${lock.name} back online`
                        : `${lock.name} set offline`,
                      description: nextOnline
                        ? 'Gateway heartbeat restored.'
                        : 'Simulated radio disconnect — visible in Alerts tab.',
                      closable: true,
                    });
                  }}
                >
                  <Icon size="xs">
                    {lock.online ? <WifiOff /> : <Wifi />}
                  </Icon>
                  {lock.online ? 'Simulate Offline' : 'Reconnect Padlock'}
                </Button>
              </HStack>

              <Button
                type="button"
                size="sm"
                variant="outline"
                colorPalette="red"
                disabled={charging}
                onClick={() => setDeleteDialogOpen(true)}
              >
                <Icon size="xs">
                  <Trash2 />
                </Icon>
                Unpair Padlock
              </Button>
            </Flex>

            {charging && (
              <Box
                mt="3.5"
                p="3.5"
                borderRadius="l2"
                bg="green.subtle.bg"
                borderWidth="1px"
                borderColor="green.surface.border"
              >
                <Progress.Root
                  value={chargingLevel}
                  min={0}
                  max={100}
                  size="sm"
                  colorPalette="green"
                >
                  <Flex justify="space-between" align="center" mb="1.5">
                    <Progress.Label>
                      <HStack gap="1.5">
                        <Icon size="xs" color="green.11">
                          <BatteryCharging />
                        </Icon>
                        <Text fontSize="xs" fontWeight="semibold" color="green.11">
                          Charging padlock via USB-C / Solar trickle...
                        </Text>
                      </HStack>
                    </Progress.Label>
                    <Text fontSize="xs" fontWeight="semibold" color="green.11">
                      {chargingLevel}%
                    </Text>
                  </Flex>
                  <Progress.Track>
                    <Progress.Range />
                  </Progress.Track>
                </Progress.Root>
              </Box>
            )}

            {diagResult && (
              <Box
                mt="3.5"
                p="3.5"
                borderRadius="l2"
                bg="gray.subtle.bg"
                borderWidth="1px"
                borderColor="border"
              >
                <Flex
                  align="center"
                  justify="space-between"
                  gap="2"
                  mb="2"
                  flexWrap="wrap"
                >
                  <HStack gap="1.5">
                    <Icon size="xs" color="green.11">
                      <ShieldCheck />
                    </Icon>
                    <Text fontSize="xs" fontWeight="semibold">
                      Hardware Self-Test Passed
                    </Text>
                  </HStack>
                  <Text fontSize="xs" color="fg.muted">
                    Checked at {diagResult.checkedAt}
                  </Text>
                </Flex>
                <Grid columns={{ base: 2, sm: 4 }} gap="2.5">
                  <Stack gap="0.5">
                    <Text fontSize="xs" color="fg.muted">
                      Shackle Actuator
                    </Text>
                    <Text fontSize="xs" fontWeight="medium">
                      {diagResult.solenoid}
                    </Text>
                  </Stack>
                  <Stack gap="0.5">
                    <Text fontSize="xs" color="fg.muted">
                      Cell Voltage
                    </Text>
                    <Text fontSize="xs" fontWeight="medium">
                      {diagResult.voltage}
                    </Text>
                  </Stack>
                  <Stack gap="0.5">
                    <Text fontSize="xs" color="fg.muted">
                      Radio Link
                    </Text>
                    <Text fontSize="xs" fontWeight="medium">
                      {diagResult.radio}
                    </Text>
                  </Stack>
                  <Stack gap="0.5">
                    <Text fontSize="xs" color="fg.muted">
                      Crypto Module
                    </Text>
                    <Text fontSize="xs" fontWeight="medium">
                      {diagResult.secureElement}
                    </Text>
                  </Stack>
                </Grid>
              </Box>
            )}
          </Box>
        </Card.Body>
      </Card.Root>

      {/* Unpair Confirmation Dialog */}
      <Dialog.Root
        open={deleteDialogOpen}
        onOpenChange={(details) => setDeleteDialogOpen(details.open)}
      >
        <Portal>
          <Dialog.Backdrop />
          <Dialog.Positioner>
            <Dialog.Content maxW="md" w="full" p="6">
              <Dialog.CloseTrigger asChild>
                <CloseButton size="sm" />
              </Dialog.CloseTrigger>
              <Stack gap="4">
                <Stack gap="1.5">
                  <Dialog.Title>Unpair &amp; Remove Padlock?</Dialog.Title>
                  <Dialog.Description>
                    This removes <strong>{lock.name}</strong> ({lock.serial})
                    from Firestore and syncs the removal to all connected web
                    and mobile clients.
                  </Dialog.Description>
                </Stack>

                <HStack justify="flex-end" gap="2.5">
                  <Button
                    type="button"
                    variant="outline"
                    colorPalette="gray"
                    disabled={deleting}
                    onClick={() => setDeleteDialogOpen(false)}
                  >
                    Cancel
                  </Button>
                  <Button
                    type="button"
                    colorPalette="red"
                    loading={deleting}
                    loadingText="Removing..."
                    onClick={handleConfirmDelete}
                  >
                    <Icon size="xs">
                      <Trash2 />
                    </Icon>
                    Unpair Padlock
                  </Button>
                </HStack>
              </Stack>
            </Dialog.Content>
          </Dialog.Positioner>
        </Portal>
      </Dialog.Root>
    </>
  );
}
