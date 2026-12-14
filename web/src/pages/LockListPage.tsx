import { useEffect, useMemo, useRef, useState } from 'react';
import { Link as RouterLink } from 'react-router-dom';
import {
  AlertCircle,
  AlertTriangle,
  ChevronRight,
  Clock,
  Cpu,
  Download,
  Lock,
  Plus,
  Radar,
  Search,
  ShieldAlert,
  Signal,
  WifiOff,
  X,
} from 'lucide-react';
import { Box, Center, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import {
  Alert,
  Badge,
  Button,
  Card,
  CloseButton,
  Code,
  Heading,
  Icon,
  IconButton,
  Input,
  InputGroup,
  Link,
  SegmentGroup,
  Spinner,
  Text,
  toaster,
} from '@/components/ui';
import { useAuth } from '@/context/AuthContext';
import { useCooldown } from '@/hooks/useCooldown';
import {
  subscribeToLocks,
  toggleLockStatus,
} from '@/services/lockService';
import {
  describeSignalQuality,
  isFirmwareUpdateAvailable,
  resolveLockModel,
} from '@/lib/lockModels';
import { formatRelativeTime, isLowBattery } from '@/lib/validation';
import { StatusBadge } from '@/components/StatusBadge';
import { BatteryIndicator } from '@/components/BatteryIndicator';
import { LockToggleButton } from '@/components/LockToggleButton';
import { AddLockModal } from '@/components/AddLockModal';
import type { SmartLock } from '@/types/lock';

type LockFilter = 'all' | 'locked' | 'unlocked' | 'low' | 'firmware';

export function LockListPage() {
  const { user } = useAuth();
  const [locks, setLocks] = useState<SmartLock[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [actionError, setActionError] = useState<string | null>(null);
  const [searchQuery, setSearchQuery] = useState('');
  const [filter, setFilter] = useState<LockFilter>('all');
  const [togglingIds, setTogglingIds] = useState<Set<string>>(() => new Set());
  const togglingRef = useRef<Set<string>>(new Set());
  const { startCooldown, getRemaining } = useCooldown();
  const [modalState, setModalState] = useState<{
    open: boolean;
    tab: 'pair' | 'manual';
  }>({ open: false, tab: 'pair' });

  useEffect(() => {
    setLoading(true);
    setError(null);
    const unsubscribe = subscribeToLocks(
      (nextLocks) => {
        setLocks(nextLocks);
        setLoading(false);
        setError(null);
      },
      (err) => {
        setError(err.message || 'Unable to load locks.');
        setLoading(false);
      },
    );
    return unsubscribe;
  }, []);

  const filteredLocks = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return locks.filter((lock) => {
      if (filter === 'locked' && lock.status !== 'locked') return false;
      if (filter === 'unlocked' && lock.status !== 'unlocked') return false;
      if (filter === 'low' && !isLowBattery(lock.battery)) return false;
      const spec = resolveLockModel(lock.model);
      if (
        filter === 'firmware' &&
        !isFirmwareUpdateAvailable(lock.firmware, spec.latestFirmware)
      ) {
        return false;
      }
      if (!q) return true;
      return (
        lock.name.toLowerCase().includes(q) ||
        lock.serial.toLowerCase().includes(q) ||
        spec.name.toLowerCase().includes(q) ||
        lock.zone.toLowerCase().includes(q)
      );
    });
  }, [locks, searchQuery, filter]);

  const stats = useMemo(() => {
    const lockedCount = locks.filter((l) => l.status === 'locked').length;
    const lowBatteryLocks = locks.filter((l) => isLowBattery(l.battery));
    const fwUpdateLocks = locks.filter((l) => {
      const spec = resolveLockModel(l.model);
      return isFirmwareUpdateAvailable(l.firmware, spec.latestFirmware);
    });
    return {
      total: locks.length,
      locked: lockedCount,
      unlocked: locks.length - lockedCount,
      lowBatteryCount: lowBatteryLocks.length,
      lowBatteryNames: lowBatteryLocks.map((l) => l.name),
      firmwareUpdateCount: fwUpdateLocks.length,
      firmwareUpdateNames: fwUpdateLocks.map((l) => l.name),
    };
  }, [locks]);

  const handleToggleLock = async (lock: SmartLock) => {
    if (!user || togglingRef.current.has(lock.id)) return;
    if (!lock.online) {
      toaster.create({
        type: 'warning',
        title: `${lock.name} is offline`,
        description:
          'Reconnect the padlock in Alerts or Device Settings before toggling.',
        closable: true,
      });
      return;
    }
    const remaining = getRemaining(lock.id);
    if (remaining > 0) {
      toaster.create({
        type: 'warning',
        title: `${lock.name} cooling down`,
        description: `Actuator motor resets in ${remaining}s.`,
        closable: true,
      });
      return;
    }

    togglingRef.current.add(lock.id);
    setTogglingIds(new Set(togglingRef.current));
    setActionError(null);

    try {
      const nextStatus = await toggleLockStatus(lock.id, lock.status, user.uid, {
        method: 'manual',
        source: 'web',
        actorName: user.displayName || user.email || 'Operator',
        note: 'Quick toggle from Web Padlock List',
        batteryAtTime: lock.battery,
        signalAtTime: lock.signalStrength,
      });
      startCooldown(lock.id, 4);
      toaster.create({
        type: 'success',
        title: `${lock.name} ${nextStatus === 'locked' ? 'locked' : 'unlocked'}`,
        description: `Audit event logged (${lock.serial}) · 4s motor cooldown active.`,
        closable: true,
      });
    } catch (err) {
      const msg =
        err instanceof Error ? err.message : 'Failed to update lock status.';
      setActionError(`Could not update "${lock.name}": ${msg}`);
      toaster.create({
        type: 'error',
        title: `Failed to toggle ${lock.name}`,
        description: msg,
        closable: true,
      });
    } finally {
      togglingRef.current.delete(lock.id);
      setTogglingIds(new Set(togglingRef.current));
    }
  };

  return (
    <Stack gap="6">
      {/* Header row */}
      <Flex
        direction={{ base: 'column', sm: 'row' }}
        align={{ base: 'stretch', sm: 'center' }}
        justify="space-between"
        gap="4"
      >
        <Stack gap="1">
          <Heading as="h1" textStyle="2xl">
            Smart Padlocks
          </Heading>
          <Text fontSize="sm" color="fg.muted">
            Monitor padlock batteries, shackle security, and hardware models in
            real time.
          </Text>
        </Stack>

        <HStack gap="2.5">
          <Button
            variant="outline"
            size="md"
            colorPalette="indigo"
            onClick={() => setModalState({ open: true, tab: 'pair' })}
          >
            <Icon size="sm">
              <Radar />
            </Icon>
            Auto-Pair
          </Button>
          <Button
            variant="solid"
            size="md"
            colorPalette="indigo"
            onClick={() => setModalState({ open: true, tab: 'manual' })}
          >
            <Icon size="sm">
              <Plus />
            </Icon>
            Add Lock
          </Button>
        </HStack>
      </Flex>

      {/* Summary stat cards */}
      {!loading && !error && (
        <Grid columns={{ base: 2, sm: 4 }} gap="3">
          <Card.Root variant="outline">
            <Card.Body p="4">
              <Text fontSize="xs" fontWeight="medium" color="fg.muted">
                Total Locks
              </Text>
              <Heading as="p" textStyle="2xl" mt="1">
                {stats.total}
              </Heading>
            </Card.Body>
          </Card.Root>

          <Card.Root variant="outline">
            <Card.Body p="4">
              <Text fontSize="xs" fontWeight="medium" color="fg.muted">
                Locked
              </Text>
              <Heading as="p" textStyle="2xl" mt="1" color="green.11">
                {stats.locked}
              </Heading>
            </Card.Body>
          </Card.Root>

          <Card.Root variant="outline">
            <Card.Body p="4">
              <Text fontSize="xs" fontWeight="medium" color="fg.muted">
                Unlocked
              </Text>
              <Heading as="p" textStyle="2xl" mt="1" color="amber.11">
                {stats.unlocked}
              </Heading>
            </Card.Body>
          </Card.Root>

          <Card.Root variant="outline">
            <Card.Body p="4">
              <Text fontSize="xs" fontWeight="medium" color="fg.muted">
                Low Battery (&lt;20%)
              </Text>
              <Heading
                as="p"
                textStyle="2xl"
                mt="1"
                color={stats.lowBatteryCount > 0 ? 'red.11' : 'fg.default'}
              >
                {stats.lowBatteryCount}
              </Heading>
            </Card.Body>
          </Card.Root>
        </Grid>
      )}

      {/* Low battery alert banner */}
      {!loading && stats.lowBatteryCount > 0 && (
        <Alert.Root status="error" variant="surface">
          <Alert.Indicator>
            <AlertTriangle />
          </Alert.Indicator>
          <Alert.Content>
            <Alert.Title>
              {stats.lowBatteryCount}{' '}
              {stats.lowBatteryCount === 1 ? 'lock has' : 'locks have'} critically
              low battery (&lt;20%)
            </Alert.Title>
            <Alert.Description>
              Replace batteries soon: {stats.lowBatteryNames.join(', ')}
            </Alert.Description>
          </Alert.Content>
        </Alert.Root>
      )}

      {/* Firmware update notice banner */}
      {!loading && stats.firmwareUpdateCount > 0 && (
        <Alert.Root status="info" variant="surface" alignItems="center">
          <Alert.Indicator>
            <Download />
          </Alert.Indicator>
          <Alert.Content>
            <Alert.Title>
              {stats.firmwareUpdateCount}{' '}
              {stats.firmwareUpdateCount === 1
                ? 'padlock has an'
                : 'padlocks have'}{' '}
              OTA firmware update available
            </Alert.Title>
            <Alert.Description>
              Pending updates: {stats.firmwareUpdateNames.join(', ')}
            </Alert.Description>
          </Alert.Content>
          <Button
            size="xs"
            variant="outline"
            colorPalette="indigo"
            onClick={() =>
              setFilter(filter === 'firmware' ? 'all' : 'firmware')
            }
          >
            {filter === 'firmware' ? 'Show All' : 'View Updates'}
          </Button>
        </Alert.Root>
      )}

      {/* Action error banner */}
      {actionError && (
        <Alert.Root status="error" variant="surface" alignItems="center">
          <Alert.Indicator>
            <AlertCircle />
          </Alert.Indicator>
          <Alert.Content>
            <Alert.Description>{actionError}</Alert.Description>
          </Alert.Content>
          <CloseButton
            size="sm"
            onClick={() => setActionError(null)}
            aria-label="Dismiss error"
          />
        </Alert.Root>
      )}

      {/* Search + SegmentGroup Filter bar */}
      <Flex
        direction={{ base: 'column', md: 'row' }}
        gap="3"
        align={{ base: 'stretch', md: 'center' }}
      >
        <Box flex="1">
          <InputGroup
            w="full"
            startElement={
              <Icon size="sm" color="fg.subtle">
                <Search />
              </Icon>
            }
            endElement={
              searchQuery ? (
                <IconButton
                  variant="plain"
                  size="xs"
                  colorPalette="gray"
                  onClick={() => setSearchQuery('')}
                  aria-label="Clear search"
                  pointerEvents="auto"
                >
                  <Icon size="xs">
                    <X />
                  </Icon>
                </IconButton>
              ) : undefined
            }
          >
            <Input
              type="search"
              size="md"
              bg="gray.surface.bg"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Search by padlock name, serial (LK000101), zone, or model..."
              aria-label="Search locks by name or serial"
            />
          </InputGroup>
        </Box>

        <SegmentGroup.Root
          value={filter}
          onValueChange={(details) => {
            if (
              details.value === 'all' ||
              details.value === 'locked' ||
              details.value === 'unlocked' ||
              details.value === 'low' ||
              details.value === 'firmware'
            ) {
              setFilter(details.value);
            }
          }}
          size="sm"
        >
          <SegmentGroup.Indicator />
          <SegmentGroup.Items
            items={[
              { value: 'all', label: 'All' },
              { value: 'locked', label: 'Locked' },
              { value: 'unlocked', label: 'Unlocked' },
              { value: 'low', label: 'Low Battery' },
              { value: 'firmware', label: 'FW Updates' },
            ]}
          />
        </SegmentGroup.Root>
      </Flex>

      {/* Content states */}
      {loading ? (
        <Card.Root variant="outline">
          <Card.Body py="16">
            <Center>
              <Stack align="center" gap="3">
                <Spinner size="lg" colorPalette="indigo" />
                <Text fontSize="sm" fontWeight="medium" color="fg.muted">
                  Loading smart locks...
                </Text>
              </Stack>
            </Center>
          </Card.Body>
        </Card.Root>
      ) : error ? (
        <Alert.Root status="error" variant="surface" size="lg">
          <Alert.Indicator>
            <AlertCircle />
          </Alert.Indicator>
          <Alert.Content>
            <Alert.Title>Could not load locks</Alert.Title>
            <Alert.Description>{error}</Alert.Description>
          </Alert.Content>
        </Alert.Root>
      ) : locks.length === 0 ? (
        <Card.Root variant="outline">
          <Card.Body py="16">
            <Center>
              <Stack align="center" gap="3" textAlign="center">
                <Flex
                  h="12"
                  w="12"
                  align="center"
                  justify="center"
                  borderRadius="l3"
                  bg="gray.subtle.bg"
                  color="fg.muted"
                >
                  <Icon size="lg">
                    <Lock />
                  </Icon>
                </Flex>
                <Heading as="h2" textStyle="md">
                  No smart locks yet
                </Heading>
                <Text fontSize="sm" color="fg.muted" maxW="sm">
                  Auto-pair a nearby BLE / Matter padlock or add one manually.
                </Text>
                <HStack gap="2.5" mt="1">
                  <Button
                    variant="solid"
                    colorPalette="indigo"
                    onClick={() => setModalState({ open: true, tab: 'pair' })}
                  >
                    <Icon size="sm">
                      <Radar />
                    </Icon>
                    Auto-Pair Lock
                  </Button>
                </HStack>
              </Stack>
            </Center>
          </Card.Body>
        </Card.Root>
      ) : filteredLocks.length === 0 ? (
        <Card.Root variant="outline">
          <Card.Body py="14">
            <Center>
              <Stack align="center" gap="3" textAlign="center">
                <Icon size="xl" color="fg.subtle">
                  <Search />
                </Icon>
                <Heading as="h2" textStyle="md">
                  No matching locks found
                </Heading>
                <Text fontSize="sm" color="fg.muted">
                  Try clearing your search or switching the status filter.
                </Text>
                <Button
                  variant="outline"
                  colorPalette="gray"
                  size="sm"
                  mt="1"
                  onClick={() => {
                    setSearchQuery('');
                    setFilter('all');
                  }}
                >
                  Reset filters
                </Button>
              </Stack>
            </Center>
          </Card.Body>
        </Card.Root>
      ) : (
        <Grid columns={{ base: 1, md: 2, lg: 3 }} gap="4">
          {filteredLocks.map((lock) => {
            const low = isLowBattery(lock.battery);
            const spec = resolveLockModel(lock.model);
            const sig = describeSignalQuality(lock.signalStrength);
            const hasFwUpdate = isFirmwareUpdateAvailable(
              lock.firmware,
              spec.latestFirmware,
            );
            return (
              <Card.Root
                key={lock.id}
                variant="outline"
                borderColor={low ? 'red.7' : 'border'}
                transition="box-shadow 150ms ease"
                _hover={{ boxShadow: 'md' }}
              >
                <Card.Header pb="3">
                  <Flex align="flex-start" justify="space-between" gap="3">
                    <Stack gap="1.5" minW="0">
                      <Card.Title truncate>
                        <Link asChild variant="plain" color="fg.default">
                          <RouterLink to={`/locks/${lock.id}`}>
                            {lock.name}
                          </RouterLink>
                        </Link>
                      </Card.Title>
                      <HStack gap="2" flexWrap="wrap">
                        <Code size="sm" variant="subtle">
                          {lock.serial}
                        </Code>
                        <Badge
                          size="sm"
                          variant="outline"
                          colorPalette={spec.badgeColor}
                        >
                          <Icon size="xs">
                            <Cpu />
                          </Icon>
                          {spec.name}
                        </Badge>
                        {!lock.online && (
                          <Badge size="sm" variant="solid" colorPalette="red">
                            <Icon size="xs">
                              <WifiOff />
                            </Icon>
                            Offline
                          </Badge>
                        )}
                        {(lock.failedAttempts > 0 || lock.tamperAlert) && (
                          <Badge
                            size="sm"
                            variant="subtle"
                            colorPalette="red"
                          >
                            <Icon size="xs">
                              <ShieldAlert />
                            </Icon>
                            {lock.tamperAlert
                              ? 'Tamper Alert'
                              : `${lock.failedAttempts} Wrong PIN`}
                          </Badge>
                        )}
                      </HStack>
                    </Stack>
                    <StatusBadge status={lock.status} />
                  </Flex>
                </Card.Header>

                <Card.Body pb="4" gap="3">
                  <BatteryIndicator battery={lock.battery} />

                  {hasFwUpdate && (
                    <Flex
                      align="center"
                      justify="space-between"
                      gap="2"
                      px="2.5"
                      py="1.5"
                      borderRadius="l2"
                      bg="indigo.subtle.bg"
                      borderWidth="1px"
                      borderColor="indigo.surface.border"
                    >
                      <HStack gap="1.5" minW="0">
                        <Icon size="xs" color="indigo.11">
                          <Download />
                        </Icon>
                        <Text
                          fontSize="xs"
                          fontWeight="medium"
                          color="indigo.11"
                          truncate
                        >
                          Firmware {spec.latestFirmware} available
                        </Text>
                      </HStack>
                      <Link
                        asChild
                        fontSize="xs"
                        fontWeight="semibold"
                        color="indigo.11"
                        flexShrink="0"
                      >
                        <RouterLink to={`/locks/${lock.id}`}>Update</RouterLink>
                      </Link>
                    </Flex>
                  )}

                  {/* Model-specific active feature badges */}
                  <HStack gap="1.5" flexWrap="wrap">
                    {lock.features.autoLockEnabled && (
                      <Badge size="sm" variant="subtle" colorPalette="gray">
                        Auto-Lock {lock.features.autoLockSeconds ?? 30}s
                      </Badge>
                    )}
                    {spec.capabilities.includes('uwbProximity') &&
                      lock.features.proximityUnlockEnabled && (
                        <Badge size="sm" variant="subtle" colorPalette="indigo">
                          UWB Proximity
                        </Badge>
                      )}
                    {spec.capabilities.includes('biometric') &&
                      lock.features.biometricEnabled && (
                        <Badge size="sm" variant="subtle" colorPalette="blue">
                          Biometric
                        </Badge>
                      )}
                    {spec.capabilities.includes('dualAuth') &&
                      lock.features.dualAuthEnabled && (
                        <Badge size="sm" variant="subtle" colorPalette="amber">
                          Dual-Auth
                        </Badge>
                      )}
                    {spec.capabilities.includes('nfcTap') &&
                      lock.features.nfcEnabled && (
                        <Badge size="sm" variant="subtle" colorPalette="green">
                          NFC
                        </Badge>
                      )}
                    {spec.capabilities.includes('dropSensor') &&
                      lock.features.dropSensorEnabled && (
                        <Badge size="sm" variant="subtle" colorPalette="orange">
                          Shock Sensor
                        </Badge>
                      )}
                    {spec.capabilities.includes('solarCharge') && (
                      <Badge size="sm" variant="subtle" colorPalette="green">
                        Solar +4.2W
                      </Badge>
                    )}
                  </HStack>

                  <Flex
                    align="center"
                    justify="space-between"
                    gap="2"
                    color="fg.muted"
                  >
                    <HStack gap="1.5">
                      <Icon size="xs">
                        <Clock />
                      </Icon>
                      <Text fontSize="xs" color="fg.muted">
                        {formatRelativeTime(lock.updatedAt)}
                      </Text>
                    </HStack>
                    <HStack gap="1">
                      <Icon
                        size="xs"
                        color={lock.online ? sig.colorToken : 'red.11'}
                      >
                        {lock.online ? <Signal /> : <WifiOff />}
                      </Icon>
                      <Text fontSize="xs" color="fg.muted">
                        {lock.online
                          ? `${lock.signalStrength} dBm · ${sig.label}`
                          : 'Offline'}
                      </Text>
                    </HStack>
                  </Flex>
                </Card.Body>

                <Card.Footer
                  pt="4"
                  pb="5"
                  borderTopWidth="1px"
                  borderColor="border"
                  justifyContent="space-between"
                  gap="2"
                >
                  <Box flex="1">
                    <LockToggleButton
                      status={lock.status}
                      loading={togglingIds.has(lock.id)}
                      cooldownSeconds={getRemaining(lock.id)}
                      onToggle={() => handleToggleLock(lock)}
                      fullWidth
                    />
                  </Box>
                  <Button variant="outline" colorPalette="gray" asChild>
                    <RouterLink to={`/locks/${lock.id}`}>
                      Controls
                      <Icon size="sm">
                        <ChevronRight />
                      </Icon>
                    </RouterLink>
                  </Button>
                </Card.Footer>
              </Card.Root>
            );
          })}
        </Grid>
      )}

      <AddLockModal
        open={modalState.open}
        defaultTab={modalState.tab}
        onClose={() => setModalState((prev) => ({ ...prev, open: false }))}
      />
    </Stack>
  );
}
