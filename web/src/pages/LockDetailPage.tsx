import { useEffect, useRef, useState } from 'react';
import { Link as RouterLink, useParams } from 'react-router-dom';
import {
  Activity,
  AlertCircle,
  AlertTriangle,
  ArrowLeft,
  BellRing,
  Camera,
  Clock,
  Copy,
  Cpu,
  Fingerprint,
  KeyRound,
  Lock,
  LockOpen,
  MapPin,
  Mic,
  Nfc,
  Radar,
  RefreshCw,
  ScanFace,
  ShieldAlert,
  Signal,
  Sun,
  Timer,
  User,
  Volume2,
} from 'lucide-react';
import { Box, Center, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import {
  Alert,
  Badge,
  Button,
  Card,
  Code,
  Heading,
  Icon,
  Slider,
  Spinner,
  Switch,
  Text,
  toaster,
} from '@/components/ui';
import { useAuth } from '@/context/AuthContext';
import { useCooldown } from '@/hooks/useCooldown';
import {
  subscribeToLock,
  subscribeToLockActivities,
  toggleLockStatus,
  updateLockFeatures,
} from '@/services/lockService';
import {
  generateGuestPin,
  hasCapability,
  resolveLockModel,
} from '@/lib/lockModels';
import {
  formatRelativeTime,
  formatTimestamp,
  isLowBattery,
} from '@/lib/validation';
import { StatusBadge } from '@/components/StatusBadge';
import { BatteryIndicator } from '@/components/BatteryIndicator';
import { LockToggleButton } from '@/components/LockToggleButton';
import type { LockActivity, LockFeatures, SmartLock } from '@/types/lock';

const RECENT_ACTIVITY_LIMIT = 10;

export function LockDetailPage() {
  const { lockId } = useParams<{ lockId: string }>();
  const { user } = useAuth();
  const { startCooldown, getRemaining } = useCooldown();

  const [lock, setLock] = useState<SmartLock | null>(null);
  const [lockLoading, setLockLoading] = useState(true);
  const [lockError, setLockError] = useState<string | null>(null);

  const [activities, setActivities] = useState<LockActivity[]>([]);
  const [activitiesLoading, setActivitiesLoading] = useState(true);
  const [activitiesError, setActivitiesError] = useState<string | null>(null);

  const [toggling, setToggling] = useState(false);
  const togglingRef = useRef(false);
  const [actionError, setActionError] = useState<string | null>(null);
  const [savingFeature, setSavingFeature] = useState(false);

  useEffect(() => {
    if (!lockId) return;

    setLockLoading(true);
    setLockError(null);
    const unsubLock = subscribeToLock(
      lockId,
      (nextLock) => {
        setLock(nextLock);
        setLockLoading(false);
      },
      (err) => {
        setLockError(err.message || 'Unable to load lock details.');
        setLockLoading(false);
      },
    );

    setActivitiesLoading(true);
    setActivitiesError(null);
    const unsubActivities = subscribeToLockActivities(
      lockId,
      RECENT_ACTIVITY_LIMIT,
      (nextActivities) => {
        setActivities(nextActivities);
        setActivitiesLoading(false);
      },
      (err) => {
        setActivitiesError(err.message || 'Unable to load recent activities.');
        setActivitiesLoading(false);
      },
    );

    return () => {
      unsubLock();
      unsubActivities();
    };
  }, [lockId]);

  const handleToggle = async (sourceLabel?: string) => {
    if (!lock || !user || togglingRef.current) return;
    const cd = getRemaining('actuator');
    if (cd > 0) {
      toaster.create({
        type: 'warning',
        title: 'Motor cooldown active',
        description: `Please wait ${cd}s before triggering "${lock.name}" again.`,
        closable: true,
      });
      return;
    }

    togglingRef.current = true;
    setToggling(true);
    setActionError(null);
    try {
      const nextStatus = await toggleLockStatus(lock.id, lock.status, user.uid);
      startCooldown('actuator', 4);
      toaster.create({
        type: 'success',
        title: `${lock.name} ${nextStatus === 'locked' ? 'locked' : 'unlocked'}`,
        description: sourceLabel
          ? `${sourceLabel} · 4s motor cooldown active.`
          : 'Actuator synced & audit activity recorded (4s cooldown).',
        closable: true,
      });
    } catch (err) {
      const msg =
        err instanceof Error ? err.message : 'Failed to toggle lock status.';
      setActionError(msg);
      toaster.create({
        type: 'error',
        title: 'Lock command failed',
        description: msg,
        closable: true,
      });
    } finally {
      togglingRef.current = false;
      setToggling(false);
    }
  };

  const handleFeaturePatch = async (
    patch: Partial<LockFeatures>,
    extra?: { guestPin?: string },
    toastTitle?: string,
    toastDesc?: string,
  ) => {
    if (!lock || savingFeature) return;
    setSavingFeature(true);
    setActionError(null);
    try {
      await updateLockFeatures(
        lock.id,
        { ...lock.features, ...patch },
        extra,
      );
      if (toastTitle) {
        toaster.create({
          type: 'info',
          title: toastTitle,
          description: toastDesc,
          closable: true,
        });
      }
    } catch (err) {
      const msg =
        err instanceof Error ? err.message : 'Failed to update feature.';
      setActionError(msg);
      toaster.create({
        type: 'error',
        title: 'Feature update failed',
        description: msg,
        closable: true,
      });
    } finally {
      setSavingFeature(false);
    }
  };

  const triggerGimmick = (
    key: string,
    cooldownSec: number,
    title: string,
    description: string,
    type: 'info' | 'success' | 'warning' = 'info',
  ) => {
    const rem = getRemaining(key);
    if (rem > 0) {
      toaster.create({
        type: 'warning',
        title: 'Action on cooldown',
        description: `Available again in ${rem}s.`,
        closable: true,
      });
      return;
    }
    startCooldown(key, cooldownSec);
    toaster.create({ type, title, description, closable: true });
  };

  const spec = lock ? resolveLockModel(lock.model) : null;
  const actuatorCd = getRemaining('actuator');
  const beepCd = getRemaining('beep');
  const sirenCd = getRemaining('siren');
  const intercomCd = getRemaining('intercom');
  const pinCd = getRemaining('pin');

  return (
    <Stack gap="6">
      <Box>
        <Button variant="plain" size="sm" colorPalette="gray" asChild px="0">
          <RouterLink to="/">
            <Icon size="sm">
              <ArrowLeft />
            </Icon>
            Back to all locks
          </RouterLink>
        </Button>
      </Box>

      {lockLoading ? (
        <Card.Root variant="outline">
          <Card.Body py="16">
            <Center>
              <Stack align="center" gap="3">
                <Spinner size="lg" colorPalette="indigo" />
                <Text fontSize="sm" fontWeight="medium" color="fg.muted">
                  Loading lock details...
                </Text>
              </Stack>
            </Center>
          </Card.Body>
        </Card.Root>
      ) : lockError ? (
        <Alert.Root status="error" variant="surface" size="lg">
          <Alert.Indicator>
            <AlertCircle />
          </Alert.Indicator>
          <Alert.Content>
            <Alert.Title>Failed to load lock</Alert.Title>
            <Alert.Description>{lockError}</Alert.Description>
          </Alert.Content>
        </Alert.Root>
      ) : !lock || !spec ? (
        <Card.Root variant="outline">
          <Card.Body py="12">
            <Center>
              <Stack align="center" gap="2" textAlign="center">
                <Heading as="h1" textStyle="lg">
                  Lock not found
                </Heading>
                <Text fontSize="sm" color="fg.muted">
                  This smart lock may have been removed or the ID is invalid.
                </Text>
              </Stack>
            </Center>
          </Card.Body>
        </Card.Root>
      ) : (
        <>
          {/* Lock overview card */}
          <Card.Root variant="outline">
            <Card.Body p="6" gap="6">
              <Flex
                direction={{ base: 'column', sm: 'row' }}
                align={{ base: 'stretch', sm: 'flex-start' }}
                justify="space-between"
                gap="5"
              >
                <Stack gap="2.5">
                  <HStack gap="3" flexWrap="wrap">
                    <Heading as="h1" textStyle="2xl">
                      {lock.name}
                    </Heading>
                    <StatusBadge status={lock.status} size="md" />
                    <Badge
                      size="md"
                      variant="subtle"
                      colorPalette={spec.badgeColor}
                    >
                      <Icon size="xs">
                        <Cpu />
                      </Icon>
                      {spec.name} ({spec.tier})
                    </Badge>
                  </HStack>

                  <HStack gap="3" flexWrap="wrap" color="fg.muted">
                    <Code size="sm" variant="subtle">
                      {lock.serial}
                    </Code>
                    <HStack gap="1">
                      <Icon size="xs" color="green.11">
                        <Signal />
                      </Icon>
                      <Text fontSize="xs" color="fg.muted">
                        {spec.protocol} · {lock.signalStrength} dBm
                      </Text>
                    </HStack>
                    <Text fontSize="xs" color="fg.muted">
                      FW {lock.firmware} · {lock.room}
                    </Text>
                  </HStack>

                  <HStack gap="1.5" color="fg.muted">
                    <Icon size="xs">
                      <Clock />
                    </Icon>
                    <Text fontSize="xs" color="fg.muted">
                      Last updated {formatTimestamp(lock.updatedAt)} (
                      {formatRelativeTime(lock.updatedAt)})
                    </Text>
                  </HStack>
                </Stack>

                <Box w={{ base: 'full', sm: '48' }}>
                  <LockToggleButton
                    status={lock.status}
                    loading={toggling}
                    cooldownSeconds={actuatorCd}
                    onToggle={() => handleToggle()}
                    fullWidth
                  />
                </Box>
              </Flex>

              {actionError && (
                <Alert.Root status="error" variant="surface">
                  <Alert.Indicator>
                    <AlertCircle />
                  </Alert.Indicator>
                  <Alert.Content>
                    <Alert.Description>{actionError}</Alert.Description>
                  </Alert.Content>
                </Alert.Root>
              )}

              <Grid
                columns={{ base: 1, sm: 2 }}
                gap="4"
                pt="5"
                borderTopWidth="1px"
                borderColor="border"
              >
                <Stack gap="2">
                  <Text
                    fontSize="xs"
                    fontWeight="semibold"
                    textTransform="uppercase"
                    letterSpacing="wider"
                    color="fg.muted"
                  >
                    Battery Health
                  </Text>
                  <BatteryIndicator battery={lock.battery} />
                </Stack>

                {isLowBattery(lock.battery) ? (
                  <Alert.Root status="error" variant="surface">
                    <Alert.Indicator>
                      <AlertTriangle />
                    </Alert.Indicator>
                    <Alert.Content>
                      <Alert.Title>Low battery warning</Alert.Title>
                      <Alert.Description>
                        Battery is below 20%. Schedule a battery replacement soon.
                      </Alert.Description>
                    </Alert.Content>
                  </Alert.Root>
                ) : (
                  <Box
                    p="3.5"
                    borderRadius="l2"
                    bg="gray.subtle.bg"
                    borderWidth="1px"
                    borderColor="border"
                  >
                    <Text fontSize="xs" fontWeight="semibold" mb="1">
                      Hardware Profile
                    </Text>
                    <Text fontSize="xs" color="fg.muted">
                      {spec.tagline}
                    </Text>
                  </Box>
                )}
              </Grid>
            </Card.Body>
          </Card.Root>

          {/* MODEL-SPECIFIC SMART CONTROLS */}
          <Card.Root variant="outline">
            <Card.Header pb="4">
              <Flex
                align="center"
                justify="space-between"
                gap="3"
                flexWrap="wrap"
              >
                <HStack gap="2.5">
                  <Icon size="md" color="indigo.11">
                    <Cpu />
                  </Icon>
                  <Stack gap="0">
                    <Card.Title>{spec.name} Smart Features</Card.Title>
                    <Card.Description>
                      Controls tailored to this model with live toasts &amp;
                      action cooldowns
                    </Card.Description>
                  </Stack>
                </HStack>
                <Badge variant="outline" colorPalette={spec.badgeColor}>
                  {spec.capabilities.length} Active Modules
                </Badge>
              </Flex>
            </Card.Header>

            <Card.Body pt="0">
              <Grid columns={{ base: 1, md: 2 }} gap="4">
                {/* Auto-Lock Timer */}
                {hasCapability(lock.model, 'autoLock') && (
                  <Card.Root variant="subtle">
                    <Card.Body p="4" gap="3">
                      <Flex align="center" justify="space-between" gap="3">
                        <HStack gap="2.5">
                          <Icon size="md" color="indigo.11">
                            <Timer />
                          </Icon>
                          <Stack gap="0">
                            <Text fontSize="sm" fontWeight="semibold">
                              Auto-Lock Timer
                            </Text>
                            <Text fontSize="xs" color="fg.muted">
                              Re-lock automatically after{' '}
                              {lock.features.autoLockSeconds ?? 30}s
                            </Text>
                          </Stack>
                        </HStack>
                        <Switch.Root
                          checked={Boolean(lock.features.autoLockEnabled)}
                          disabled={savingFeature}
                          onCheckedChange={(d) =>
                            handleFeaturePatch(
                              { autoLockEnabled: d.checked },
                              undefined,
                              `Auto-Lock ${d.checked ? 'enabled' : 'disabled'}`,
                              `Synced to ${lock.name}.`,
                            )
                          }
                        >
                          <Switch.HiddenInput />
                          <Switch.Control />
                        </Switch.Root>
                      </Flex>

                      <Slider.Root
                        min={15}
                        max={120}
                        step={15}
                        value={[lock.features.autoLockSeconds ?? 30]}
                        disabled={
                          savingFeature || !lock.features.autoLockEnabled
                        }
                        onValueChangeEnd={(d) =>
                          handleFeaturePatch(
                            { autoLockSeconds: d.value[0] },
                            undefined,
                            'Auto-Lock timer updated',
                            `Padlock will auto-lock after ${d.value[0]} seconds.`,
                          )
                        }
                        size="sm"
                        colorPalette="indigo"
                      >
                        <Slider.Control>
                          <Slider.Track>
                            <Slider.Range />
                          </Slider.Track>
                          <Slider.Thumbs />
                        </Slider.Control>
                      </Slider.Root>
                    </Card.Body>
                  </Card.Root>
                )}

                {/* 3D Face ID (Halo Vision AI) */}
                {hasCapability(lock.model, 'faceId') && (
                  <Card.Root variant="subtle">
                    <Card.Body p="4" gap="3">
                      <Flex align="center" justify="space-between" gap="3">
                        <HStack gap="2.5">
                          <Icon size="md" color="blue.11">
                            <ScanFace />
                          </Icon>
                          <Stack gap="0">
                            <Text fontSize="sm" fontWeight="semibold">
                              3D Radar Face ID
                            </Text>
                            <Text fontSize="xs" color="fg.muted">
                              IR depth anti-spoofing · 0.4s unlock
                            </Text>
                          </Stack>
                        </HStack>
                        <Switch.Root
                          checked={Boolean(lock.features.faceIdEnabled)}
                          disabled={savingFeature}
                          onCheckedChange={(d) =>
                            handleFeaturePatch(
                              { faceIdEnabled: d.checked },
                              undefined,
                              `3D Face ID ${d.checked ? 'enabled' : 'disabled'}`,
                            )
                          }
                        >
                          <Switch.HiddenInput />
                          <Switch.Control />
                        </Switch.Root>
                      </Flex>

                      <Button
                        size="xs"
                        variant="subtle"
                        colorPalette="blue"
                        disabled={
                          !lock.features.faceIdEnabled ||
                          toggling ||
                          actuatorCd > 0
                        }
                        onClick={() =>
                          handleToggle('3D Face ID verified (99.8% match)')
                        }
                      >
                        <Icon size="xs">
                          <ScanFace />
                        </Icon>
                        {actuatorCd > 0
                          ? `Cooldown (${actuatorCd}s)`
                          : 'Simulate 3D Face Scan'}
                      </Button>
                    </Card.Body>
                  </Card.Root>
                )}

                {/* 2K HDR Camera & Two-Way Intercom (Halo Vision AI) */}
                {hasCapability(lock.model, 'visionCam') && (
                  <Card.Root variant="subtle">
                    <Card.Body p="4" gap="3">
                      <Flex align="center" justify="space-between" gap="3">
                        <HStack gap="2.5">
                          <Icon size="md" color="indigo.11">
                            <Camera />
                          </Icon>
                          <Stack gap="0">
                            <Text fontSize="sm" fontWeight="semibold">
                              2K Doorbell Cam &amp; Intercom
                            </Text>
                            <Text fontSize="xs" color="fg.muted">
                              HDR night vision · AI person detection
                            </Text>
                          </Stack>
                        </HStack>
                        <Switch.Root
                          checked={Boolean(lock.features.cameraMotionEnabled)}
                          disabled={savingFeature}
                          onCheckedChange={(d) =>
                            handleFeaturePatch(
                              { cameraMotionEnabled: d.checked },
                              undefined,
                              `Motion alerts ${d.checked ? 'armed' : 'paused'}`,
                            )
                          }
                        >
                          <Switch.HiddenInput />
                          <Switch.Control />
                        </Switch.Root>
                      </Flex>

                      <Button
                        size="xs"
                        variant="outline"
                        colorPalette="indigo"
                        disabled={intercomCd > 0}
                        onClick={() =>
                          triggerGimmick(
                            'intercom',
                            5,
                            'Two-Way Intercom Active',
                            `Streaming encrypted voice audio to "${lock.name}" (5s cooldown).`,
                            'info',
                          )
                        }
                      >
                        <Icon size="xs">
                          <Mic />
                        </Icon>
                        {intercomCd > 0
                          ? `Intercom Cooldown (${intercomCd}s)`
                          : 'Push-to-Talk Intercom'}
                      </Button>
                    </Card.Body>
                  </Card.Root>
                )}

                {/* Solar Trickle Charging (Helios Solar Gate) */}
                {hasCapability(lock.model, 'solarCharge') && (
                  <Card.Root variant="subtle">
                    <Card.Body p="4" gap="3">
                      <Flex align="center" justify="space-between" gap="3">
                        <HStack gap="2.5">
                          <Icon size="md" color="green.11">
                            <Sun />
                          </Icon>
                          <Stack gap="0">
                            <Text fontSize="sm" fontWeight="semibold">
                              Solar Trickle Boost
                            </Text>
                            <Text fontSize="xs" color="fg.muted">
                              +12.4W harvest · IP68 weatherproof seal OK
                            </Text>
                          </Stack>
                        </HStack>
                        <Switch.Root
                          checked={Boolean(lock.features.solarBoostEnabled)}
                          disabled={savingFeature}
                          onCheckedChange={(d) =>
                            handleFeaturePatch(
                              { solarBoostEnabled: d.checked },
                              undefined,
                              `Solar Boost ${d.checked ? 'active' : 'standard'}`,
                              'MPPT outdoor charge controller updated.',
                            )
                          }
                        >
                          <Switch.HiddenInput />
                          <Switch.Control />
                        </Switch.Root>
                      </Flex>
                      <Badge size="sm" variant="subtle" colorPalette="green">
                        Peak Sun · Est. 180 days autonomy
                      </Badge>
                    </Card.Body>
                  </Card.Root>
                )}

                {/* Acoustic Finder */}
                {hasCapability(lock.model, 'findBeep') && (
                  <Card.Root variant="subtle">
                    <Card.Body p="4" gap="3" justifyContent="space-between">
                      <HStack gap="2.5">
                        <Icon size="md" color="indigo.11">
                          <Volume2 />
                        </Icon>
                        <Stack gap="0">
                          <Text fontSize="sm" fontWeight="semibold">
                            Acoustic Padlock Finder
                          </Text>
                          <Text fontSize="xs" color="fg.muted">
                            Emit an 85 dB chime to locate padlock nearby
                          </Text>
                        </Stack>
                      </HStack>
                      <Button
                        size="sm"
                        variant="outline"
                        colorPalette="indigo"
                        disabled={beepCd > 0}
                        onClick={() =>
                          triggerGimmick(
                            'beep',
                            5,
                            `Ringing ${lock.name}`,
                            'Playing 85 dB finder chime over BLE 5.3 (5s cooldown).',
                            'info',
                          )
                        }
                      >
                        <Icon size="sm">
                          <Volume2 />
                        </Icon>
                        {beepCd > 0
                          ? `Cooldown (${beepCd}s)`
                          : 'Ring Padlock'}
                      </Button>
                    </Card.Body>
                  </Card.Root>
                )}

                {/* UWB Hands-Free Proximity */}
                {hasCapability(lock.model, 'uwbProximity') && (
                  <Card.Root variant="subtle">
                    <Card.Body p="4" gap="3">
                      <Flex align="center" justify="space-between" gap="3">
                        <HStack gap="2.5">
                          <Icon size="md" color="indigo.11">
                            <Radar />
                          </Icon>
                          <Stack gap="0">
                            <Text fontSize="sm" fontWeight="semibold">
                              UWB Hands-Free Auto-Unlock
                            </Text>
                            <Text fontSize="xs" color="fg.muted">
                              Trigger radius:{' '}
                              {lock.features.proximityRangeMeters ?? 2.5}m
                            </Text>
                          </Stack>
                        </HStack>
                        <Switch.Root
                          checked={Boolean(
                            lock.features.proximityUnlockEnabled,
                          )}
                          disabled={savingFeature}
                          onCheckedChange={(d) =>
                            handleFeaturePatch(
                              { proximityUnlockEnabled: d.checked },
                              undefined,
                              `UWB Hands-Free ${d.checked ? 'armed' : 'paused'}`,
                            )
                          }
                        >
                          <Switch.HiddenInput />
                          <Switch.Control />
                        </Switch.Root>
                      </Flex>

                      <Button
                        size="xs"
                        variant="subtle"
                        colorPalette="indigo"
                        disabled={
                          !lock.features.proximityUnlockEnabled ||
                          toggling ||
                          actuatorCd > 0
                        }
                        onClick={() =>
                          handleToggle('UWB Radar detected phone at 0.9m')
                        }
                      >
                        <Icon size="xs">
                          <Radar />
                        </Icon>
                        {actuatorCd > 0
                          ? `Cooldown (${actuatorCd}s)`
                          : 'Simulate Phone Approach (0.9m)'}
                      </Button>
                    </Card.Body>
                  </Card.Root>
                )}

                {/* Biometric Touch ID */}
                {hasCapability(lock.model, 'biometric') && (
                  <Card.Root variant="subtle">
                    <Card.Body p="4" gap="3">
                      <Flex align="center" justify="space-between" gap="3">
                        <HStack gap="2.5">
                          <Icon size="md" color="blue.11">
                            <Fingerprint />
                          </Icon>
                          <Stack gap="0">
                            <Text fontSize="sm" fontWeight="semibold">
                              Biometric Fingerprint Sensor
                            </Text>
                            <Text fontSize="xs" color="fg.muted">
                              Capacitive 3D sensor · 0.3s recognition
                            </Text>
                          </Stack>
                        </HStack>
                        <Switch.Root
                          checked={Boolean(lock.features.biometricEnabled)}
                          disabled={savingFeature}
                          onCheckedChange={(d) =>
                            handleFeaturePatch(
                              { biometricEnabled: d.checked },
                              undefined,
                              `Biometric sensor ${d.checked ? 'enabled' : 'disabled'}`,
                            )
                          }
                        >
                          <Switch.HiddenInput />
                          <Switch.Control />
                        </Switch.Root>
                      </Flex>

                      <Button
                        size="xs"
                        variant="subtle"
                        colorPalette="blue"
                        disabled={
                          !lock.features.biometricEnabled ||
                          toggling ||
                          actuatorCd > 0
                        }
                        onClick={() =>
                          handleToggle('Fingerprint verified (99.4% match)')
                        }
                      >
                        <Icon size="xs">
                          <Fingerprint />
                        </Icon>
                        {actuatorCd > 0
                          ? `Cooldown (${actuatorCd}s)`
                          : 'Simulate Touch ID Scan'}
                      </Button>
                    </Card.Body>
                  </Card.Root>
                )}

                {/* Temporary Guest OTP PIN */}
                {hasCapability(lock.model, 'guestPin') && (
                  <Card.Root variant="subtle">
                    <Card.Body p="4" gap="3">
                      <Flex align="center" justify="space-between" gap="3">
                        <HStack gap="2.5">
                          <Icon size="md" color="indigo.11">
                            <KeyRound />
                          </Icon>
                          <Stack gap="0">
                            <Text fontSize="sm" fontWeight="semibold">
                              One-Time Guest PIN
                            </Text>
                            <Text fontSize="xs" color="fg.muted">
                              Temporary keypad code (15 min expiry)
                            </Text>
                          </Stack>
                        </HStack>
                        <Code size="lg" variant="surface">
                          {lock.guestPin || '------'}
                        </Code>
                      </Flex>

                      <HStack gap="2">
                        <Button
                          size="xs"
                          variant="outline"
                          colorPalette="gray"
                          flex="1"
                          onClick={() => {
                            if (lock.guestPin) {
                              navigator.clipboard?.writeText(lock.guestPin);
                              toaster.create({
                                type: 'success',
                                title: 'Guest PIN Copied',
                                description: `Code ${lock.guestPin} copied to clipboard.`,
                                closable: true,
                              });
                            }
                          }}
                        >
                          <Icon size="xs">
                            <Copy />
                          </Icon>
                          Copy PIN
                        </Button>
                        <Button
                          size="xs"
                          variant="solid"
                          colorPalette="indigo"
                          flex="1"
                          disabled={savingFeature || pinCd > 0}
                          onClick={() => {
                            const nextPin = generateGuestPin();
                            startCooldown('pin', 5);
                            handleFeaturePatch(
                              {},
                              { guestPin: nextPin },
                              'Guest OTP PIN Rotated',
                              `New temporary code: ${nextPin} (5s cooldown).`,
                            );
                          }}
                        >
                          <Icon size="xs">
                            <RefreshCw />
                          </Icon>
                          {pinCd > 0 ? `Wait ${pinCd}s` : 'Rotate PIN'}
                        </Button>
                      </HStack>
                    </Card.Body>
                  </Card.Root>
                )}

                {/* NFC Tap */}
                {hasCapability(lock.model, 'nfcTap') && (
                  <Card.Root variant="subtle">
                    <Card.Body p="4" gap="3">
                      <Flex align="center" justify="space-between" gap="3">
                        <HStack gap="2.5">
                          <Icon size="md" color="green.11">
                            <Nfc />
                          </Icon>
                          <Stack gap="0">
                            <Text fontSize="sm" fontWeight="semibold">
                              {lock.model === 'titan-vault'
                                ? 'Industrial NFC Keycard'
                                : 'NFC Tap-to-Unlock'}
                            </Text>
                            <Text fontSize="xs" color="fg.muted">
                              ISO 14443-A encrypted tap authentication
                            </Text>
                          </Stack>
                        </HStack>
                        <Switch.Root
                          checked={Boolean(lock.features.nfcEnabled)}
                          disabled={savingFeature}
                          onCheckedChange={(d) =>
                            handleFeaturePatch(
                              { nfcEnabled: d.checked },
                              undefined,
                              `NFC reader ${d.checked ? 'enabled' : 'disabled'}`,
                            )
                          }
                        >
                          <Switch.HiddenInput />
                          <Switch.Control />
                        </Switch.Root>
                      </Flex>

                      <Button
                        size="xs"
                        variant="subtle"
                        colorPalette="green"
                        disabled={
                          !lock.features.nfcEnabled ||
                          toggling ||
                          actuatorCd > 0
                        }
                        onClick={() =>
                          handleToggle('NFC keycard token verified')
                        }
                      >
                        <Icon size="xs">
                          <Nfc />
                        </Icon>
                        {actuatorCd > 0
                          ? `Cooldown (${actuatorCd}s)`
                          : 'Simulate NFC Tap'}
                      </Button>
                    </Card.Body>
                  </Card.Root>
                )}

                {/* Dual-Auth Safety Shield & GPS Telemetry */}
                {hasCapability(lock.model, 'dualAuth') && (
                  <Card.Root variant="subtle">
                    <Card.Body p="4" gap="3">
                      <Flex align="center" justify="space-between" gap="3">
                        <HStack gap="2.5">
                          <Icon size="md" color="amber.11">
                            <ShieldAlert />
                          </Icon>
                          <Stack gap="0">
                            <Text fontSize="sm" fontWeight="semibold">
                              Dual-Auth Safety Shield
                            </Text>
                            <Text fontSize="xs" color="fg.muted">
                              Require operator confirmation before vault release
                            </Text>
                          </Stack>
                        </HStack>
                        <Switch.Root
                          checked={Boolean(lock.features.dualAuthEnabled)}
                          disabled={savingFeature}
                          onCheckedChange={(d) =>
                            handleFeaturePatch(
                              { dualAuthEnabled: d.checked },
                              undefined,
                              `Dual-Auth Shield ${d.checked ? 'armed' : 'disabled'}`,
                            )
                          }
                        >
                          <Switch.HiddenInput />
                          <Switch.Control />
                        </Switch.Root>
                      </Flex>

                      <HStack gap="1.5" color="fg.muted">
                        <Icon size="xs" color="amber.11">
                          <MapPin />
                        </Icon>
                        <Text fontSize="xs" color="fg.muted">
                          GPS Geo-Tag: -6.2088° S, 106.8456° E · LoRaWAN OK
                        </Text>
                      </HStack>
                    </Card.Body>
                  </Card.Root>
                )}

                {/* Tamper / Seismic Siren */}
                {hasCapability(lock.model, 'tamperAlarm') && (
                  <Card.Root variant="subtle">
                    <Card.Body p="4" gap="3">
                      <Flex align="center" justify="space-between" gap="3">
                        <HStack gap="2.5">
                          <Icon size="md" color="red.11">
                            <BellRing />
                          </Icon>
                          <Stack gap="0">
                            <Text fontSize="sm" fontWeight="semibold">
                              {lock.model === 'titan-vault'
                                ? 'Seismic Anti-Cut Siren (110 dB)'
                                : 'Tamper & Vibration Alarm'}
                            </Text>
                            <Text fontSize="xs" color="fg.muted">
                              Instant siren &amp; alert on forced entry attempt
                            </Text>
                          </Stack>
                        </HStack>
                        <Switch.Root
                          checked={Boolean(lock.features.tamperAlarmEnabled)}
                          disabled={savingFeature}
                          onCheckedChange={(d) =>
                            handleFeaturePatch(
                              { tamperAlarmEnabled: d.checked },
                              undefined,
                              `Tamper siren ${d.checked ? 'armed' : 'disarmed'}`,
                            )
                          }
                        >
                          <Switch.HiddenInput />
                          <Switch.Control />
                        </Switch.Root>
                      </Flex>

                      <Button
                        size="xs"
                        variant="outline"
                        colorPalette="red"
                        disabled={
                          !lock.features.tamperAlarmEnabled || sirenCd > 0
                        }
                        onClick={() =>
                          triggerGimmick(
                            'siren',
                            6,
                            'Alarm Siren Drill Active',
                            `Testing 110 dB alarm acoustic output on "${lock.name}" (6s cooldown).`,
                            'warning',
                          )
                        }
                      >
                        <Icon size="xs">
                          <BellRing />
                        </Icon>
                        {sirenCd > 0
                          ? `Siren Cooldown (${sirenCd}s)`
                          : 'Test Alarm Siren'}
                      </Button>
                    </Card.Body>
                  </Card.Root>
                )}
              </Grid>
            </Card.Body>
          </Card.Root>

          {/* 10 Most Recent Activities */}
          <Card.Root variant="outline">
            <Card.Header pb="4">
              <Flex align="center" justify="space-between" gap="3">
                <HStack gap="2.5">
                  <Icon size="md" color="indigo.11">
                    <Activity />
                  </Icon>
                  <Card.Title>Recent Activity</Card.Title>
                </HStack>
                <Badge variant="subtle" size="sm" colorPalette="gray">
                  Latest {RECENT_ACTIVITY_LIMIT} events
                </Badge>
              </Flex>
            </Card.Header>

            <Card.Body pt="0">
              {activitiesLoading ? (
                <Center py="10">
                  <HStack gap="2.5">
                    <Spinner size="sm" colorPalette="indigo" />
                    <Text fontSize="sm" color="fg.muted">
                      Loading activity log...
                    </Text>
                  </HStack>
                </Center>
              ) : activitiesError ? (
                <Alert.Root status="error" variant="surface">
                  <Alert.Indicator>
                    <AlertCircle />
                  </Alert.Indicator>
                  <Alert.Content>
                    <Alert.Description>{activitiesError}</Alert.Description>
                  </Alert.Content>
                </Alert.Root>
              ) : activities.length === 0 ? (
                <Center
                  py="10"
                  borderRadius="l2"
                  borderWidth="1px"
                  borderStyle="dashed"
                  borderColor="border"
                >
                  <Text fontSize="sm" color="fg.muted">
                    No activity recorded yet. Lock or unlock this padlock to see
                    events here.
                  </Text>
                </Center>
              ) : (
                <Stack gap="0" divideY="1px" divideColor="border">
                  {activities.map((item) => {
                    const isLockedAction = item.action === 'locked';
                    const isCurrentUser = user?.uid === item.by;
                    return (
                      <Flex
                        key={item.id}
                        direction={{ base: 'column', sm: 'row' }}
                        align={{ base: 'flex-start', sm: 'center' }}
                        justify="space-between"
                        gap="2"
                        py="3.5"
                      >
                        <HStack gap="3">
                          <Flex
                            h="9"
                            w="9"
                            flexShrink="0"
                            align="center"
                            justify="center"
                            borderRadius="full"
                            bg={
                              isLockedAction
                                ? 'green.subtle.bg'
                                : 'amber.subtle.bg'
                            }
                            color={isLockedAction ? 'green.11' : 'amber.11'}
                          >
                            <Icon size="sm">
                              {isLockedAction ? <Lock /> : <LockOpen />}
                            </Icon>
                          </Flex>
                          <Stack gap="0.5">
                            <Text
                              fontSize="sm"
                              fontWeight="semibold"
                              textTransform="capitalize"
                            >
                              Padlock {item.action}
                            </Text>
                            <HStack gap="1.5" flexWrap="wrap">
                              <Icon size="xs" color="fg.subtle">
                                <User />
                              </Icon>
                              <Code size="sm" variant="plain">
                                {item.by}
                              </Code>
                              {isCurrentUser && (
                                <Badge
                                  variant="subtle"
                                  size="sm"
                                  colorPalette="indigo"
                                >
                                  You
                                </Badge>
                              )}
                            </HStack>
                          </Stack>
                        </HStack>

                        <Stack
                          gap="0.5"
                          pl={{ base: '12', sm: '0' }}
                          textAlign={{ base: 'left', sm: 'right' }}
                        >
                          <Text fontSize="xs" fontWeight="medium">
                            {formatTimestamp(item.createdAt)}
                          </Text>
                          <Text fontSize="xs" color="fg.muted">
                            {formatRelativeTime(item.createdAt)}
                          </Text>
                        </Stack>
                      </Flex>
                    );
                  })}
                </Stack>
              )}
            </Card.Body>
          </Card.Root>
        </>
      )}
    </Stack>
  );
}
