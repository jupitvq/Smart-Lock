import { useEffect, useMemo, useState } from 'react';
import { Link as RouterLink } from 'react-router-dom';
import {
  AlertCircle,
  AlertTriangle,
  BatteryWarning,
  Bell,
  CheckCircle2,
  ChevronRight,
  Download,
  KeyRound,
  RefreshCw,
  ShieldAlert,
  SignalLow,
  WifiOff,
  Zap,
} from 'lucide-react';
import { Center, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import {
  Alert,
  Badge,
  Button,
  Card,
  Code,
  Heading,
  Icon,
  SegmentGroup,
  Spinner,
  Text,
  toaster,
} from '@/components/ui';
import {
  buildPadlockAlerts,
  loadAlertPreferences,
  type AlertCategory,
  type AlertPreferences,
  type PadlockAlert,
} from '@/lib/alerts';
import { formatRelativeTime } from '@/lib/validation';
import { subscribeToLocks, updateLockConfig } from '@/services/lockService';
import type { SmartLock } from '@/types/lock';

type AlertFilter = 'all' | AlertCategory;

export function AlertsPage() {
  const [locks, setLocks] = useState<SmartLock[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [filter, setFilter] = useState<AlertFilter>('all');
  const [busyId, setBusyId] = useState<string | null>(null);
  const [simulating, setSimulating] = useState(false);
  const [prefs, setPrefs] = useState<AlertPreferences>(() =>
    loadAlertPreferences(),
  );

  useEffect(() => {
    const onPrefsChange = () => setPrefs(loadAlertPreferences());
    window.addEventListener('smart-lock:alert-prefs-changed', onPrefsChange);
    return () =>
      window.removeEventListener(
        'smart-lock:alert-prefs-changed',
        onPrefsChange,
      );
  }, []);

  useEffect(() => {
    setLoading(true);
    setError(null);
    return subscribeToLocks(
      (next) => {
        setLocks(next);
        setLoading(false);
      },
      (err) => {
        setError(err.message || 'Unable to load alerts.');
        setLoading(false);
      },
    );
  }, []);

  const allAlerts = useMemo(
    () => buildPadlockAlerts(locks, prefs),
    [locks, prefs],
  );

  const visibleAlerts = useMemo(() => {
    if (filter === 'all') return allAlerts;
    return allAlerts.filter((a) => a.category === filter);
  }, [allAlerts, filter]);

  const counts = useMemo(
    () => ({
      critical: allAlerts.filter((a) => a.severity === 'critical').length,
      security: allAlerts.filter((a) => a.category === 'security').length,
      offline: allAlerts.filter((a) => a.category === 'offline').length,
      battery: allAlerts.filter((a) => a.category === 'battery').length,
      system: allAlerts.filter((a) => a.category === 'system').length,
    }),
    [allAlerts],
  );

  const handleAlertAction = async (alert: PadlockAlert) => {
    if (busyId) return;
    setBusyId(alert.id);
    try {
      if (alert.actionType === 'clear-failed-attempts') {
        await updateLockConfig(alert.lockId, { failedAttempts: 0 });
        toaster.create({
          type: 'success',
          title: 'Security alert cleared',
          description: `Reset failed PIN counter on "${alert.lockName}".`,
          closable: true,
        });
      } else if (alert.actionType === 'clear-tamper') {
        await updateLockConfig(alert.lockId, {
          tamperAlert: false,
          tamperReason: '',
        });
        toaster.create({
          type: 'success',
          title: 'Tamper alert dismissed',
          description: `Sensor status acknowledged for "${alert.lockName}".`,
          closable: true,
        });
      } else if (alert.actionType === 'reconnect') {
        await new Promise((r) => window.setTimeout(r, 600));
        await updateLockConfig(alert.lockId, { online: true });
        toaster.create({
          type: 'success',
          title: `${alert.lockName} reconnected`,
          description: 'Radio heartbeat restored and synced across clients.',
          closable: true,
        });
      }
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Action failed',
        description:
          err instanceof Error ? err.message : 'Unable to update padlock.',
        closable: true,
      });
    } finally {
      setBusyId(null);
    }
  };

  const handleSimulateIncident = async (
    kind: 'wrong-pin' | 'tamper' | 'offline',
  ) => {
    if (simulating || locks.length === 0) return;
    setSimulating(true);
    try {
      if (kind === 'wrong-pin') {
        const target =
          locks.find((l) => l.online && l.failedAttempts === 0) ?? locks[0];
        const nextCount = target.failedAttempts + 3;
        await updateLockConfig(target.id, { failedAttempts: nextCount });
        toaster.create({
          type: 'warning',
          title: 'Simulated wrong PIN alert',
          description: `Recorded ${nextCount} failed access attempts on "${target.name}".`,
          closable: true,
        });
      } else if (kind === 'tamper') {
        const target = locks.find((l) => !l.tamperAlert) ?? locks[0];
        await updateLockConfig(target.id, {
          tamperAlert: true,
          tamperReason: 'Simulated shackle impact detected (4.1G)',
        });
        toaster.create({
          type: 'error',
          title: 'Simulated tamper alert',
          description: `Shackle shock sensor triggered on "${target.name}".`,
          closable: true,
        });
      } else {
        const target = locks.find((l) => l.online) ?? locks[0];
        await updateLockConfig(target.id, { online: false });
        toaster.create({
          type: 'warning',
          title: 'Simulated offline padlock',
          description: `"${target.name}" disconnected from gateway.`,
          closable: true,
        });
      }
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Simulation failed',
        description:
          err instanceof Error ? err.message : 'Could not trigger event.',
        closable: true,
      });
    } finally {
      setSimulating(false);
    }
  };

  const renderAlertIcon = (alert: PadlockAlert) => {
    if (alert.id.endsWith(':tamper')) return <ShieldAlert />;
    if (alert.id.endsWith(':failed-code')) return <KeyRound />;
    if (alert.category === 'offline') return <WifiOff />;
    if (alert.category === 'battery') return <BatteryWarning />;
    if (alert.id.endsWith(':signal')) return <SignalLow />;
    return <Download />;
  };

  const severityPalette = (severity: PadlockAlert['severity']) => {
    if (severity === 'critical') return 'red' as const;
    if (severity === 'warning') return 'amber' as const;
    return 'indigo' as const;
  };

  return (
    <Stack gap="6">
      <Flex
        direction={{ base: 'column', md: 'row' }}
        align={{ base: 'stretch', md: 'center' }}
        justify="space-between"
        gap="4"
      >
        <Stack gap="1">
          <HStack gap="2.5">
            <Heading as="h1" textStyle="2xl">
              Alerts &amp; Notifications
            </Heading>
            {allAlerts.length > 0 && (
              <Badge
                size="md"
                variant="subtle"
                colorPalette={counts.critical > 0 ? 'red' : 'indigo'}
              >
                {allAlerts.length} active
              </Badge>
            )}
          </HStack>
          <Text fontSize="sm" color="fg.muted">
            Live security incidents, offline padlocks, low battery warnings &amp;
            OTA notices across your fleet.
          </Text>
        </Stack>

        <HStack gap="2" flexWrap="wrap">
          <Button
            size="xs"
            variant="outline"
            colorPalette="amber"
            disabled={simulating || locks.length === 0}
            onClick={() => handleSimulateIncident('wrong-pin')}
          >
            <Icon size="xs">
              <Zap />
            </Icon>
            Test Wrong PIN
          </Button>
          <Button
            size="xs"
            variant="outline"
            colorPalette="red"
            disabled={simulating || locks.length === 0}
            onClick={() => handleSimulateIncident('tamper')}
          >
            <Icon size="xs">
              <ShieldAlert />
            </Icon>
            Test Tamper
          </Button>
          <Button
            size="xs"
            variant="outline"
            colorPalette="gray"
            disabled={simulating || locks.length === 0}
            onClick={() => handleSimulateIncident('offline')}
          >
            <Icon size="xs">
              <WifiOff />
            </Icon>
            Test Offline
          </Button>
        </HStack>
      </Flex>

      {/* Summary metric cards */}
      {!loading && !error && (
        <Grid columns={{ base: 2, sm: 4 }} gap="3">
          <Card.Root variant="outline">
            <Card.Body p="4">
              <Text fontSize="xs" fontWeight="medium" color="fg.muted">
                Critical
              </Text>
              <Heading
                as="p"
                textStyle="2xl"
                mt="1"
                color={counts.critical > 0 ? 'red.11' : 'fg.default'}
              >
                {counts.critical}
              </Heading>
            </Card.Body>
          </Card.Root>
          <Card.Root variant="outline">
            <Card.Body p="4">
              <Text fontSize="xs" fontWeight="medium" color="fg.muted">
                Security (PIN / Tamper)
              </Text>
              <Heading
                as="p"
                textStyle="2xl"
                mt="1"
                color={counts.security > 0 ? 'amber.11' : 'fg.default'}
              >
                {counts.security}
              </Heading>
            </Card.Body>
          </Card.Root>
          <Card.Root variant="outline">
            <Card.Body p="4">
              <Text fontSize="xs" fontWeight="medium" color="fg.muted">
                Offline Padlocks
              </Text>
              <Heading
                as="p"
                textStyle="2xl"
                mt="1"
                color={counts.offline > 0 ? 'red.11' : 'fg.default'}
              >
                {counts.offline}
              </Heading>
            </Card.Body>
          </Card.Root>
          <Card.Root variant="outline">
            <Card.Body p="4">
              <Text fontSize="xs" fontWeight="medium" color="fg.muted">
                Battery &amp; System
              </Text>
              <Heading as="p" textStyle="2xl" mt="1" color="indigo.11">
                {counts.battery + counts.system}
              </Heading>
            </Card.Body>
          </Card.Root>
        </Grid>
      )}

      {/* Category Filter */}
      <Flex justify="space-between" align="center" gap="3" flexWrap="wrap">
        <SegmentGroup.Root
          value={filter}
          onValueChange={(details) => {
            if (
              details.value === 'all' ||
              details.value === 'security' ||
              details.value === 'offline' ||
              details.value === 'battery' ||
              details.value === 'system'
            ) {
              setFilter(details.value);
            }
          }}
          size="sm"
        >
          <SegmentGroup.Indicator />
          <SegmentGroup.Items
            items={[
              { value: 'all', label: `All (${allAlerts.length})` },
              { value: 'security', label: `Security (${counts.security})` },
              { value: 'offline', label: `Offline (${counts.offline})` },
              { value: 'battery', label: `Battery (${counts.battery})` },
              { value: 'system', label: `System (${counts.system})` },
            ]}
          />
        </SegmentGroup.Root>

        <Button variant="plain" size="xs" colorPalette="gray" asChild>
          <RouterLink to="/account">
            <Icon size="xs">
              <Bell />
            </Icon>
            Alert Preferences
          </RouterLink>
        </Button>
      </Flex>

      {loading ? (
        <Card.Root variant="outline">
          <Card.Body py="16">
            <Center>
              <Stack align="center" gap="3">
                <Spinner size="lg" colorPalette="indigo" />
                <Text fontSize="sm" color="fg.muted">
                  Checking fleet alerts...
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
            <Alert.Title>Failed to load alerts</Alert.Title>
            <Alert.Description>{error}</Alert.Description>
          </Alert.Content>
        </Alert.Root>
      ) : visibleAlerts.length === 0 ? (
        <Card.Root variant="outline">
          <Card.Body py="14">
            <Center>
              <Stack align="center" gap="2.5" textAlign="center">
                <Flex
                  h="12"
                  w="12"
                  align="center"
                  justify="center"
                  borderRadius="full"
                  bg="green.subtle.bg"
                  color="green.11"
                >
                  <Icon size="lg">
                    <CheckCircle2 />
                  </Icon>
                </Flex>
                <Heading as="h2" textStyle="md">
                  All clear
                </Heading>
                <Text fontSize="sm" color="fg.muted" maxW="md">
                  No active alerts in this category. Use the test buttons above
                  to simulate wrong PIN, tamper, or offline events.
                </Text>
              </Stack>
            </Center>
          </Card.Body>
        </Card.Root>
      ) : (
        <Stack gap="3">
          {visibleAlerts.map((alert) => {
            const palette = severityPalette(alert.severity);
            const isBusy = busyId === alert.id;

            return (
              <Card.Root
                key={alert.id}
                variant="outline"
                borderColor={
                  alert.severity === 'critical' ? 'red.6' : 'border'
                }
              >
                <Card.Body p="4">
                  <Flex
                    direction={{ base: 'column', sm: 'row' }}
                    align={{ base: 'stretch', sm: 'center' }}
                    justify="space-between"
                    gap="4"
                  >
                    <HStack gap="3.5" alignItems="flex-start" flex="1" minW="0">
                      <Flex
                        h="10"
                        w="10"
                        flexShrink="0"
                        align="center"
                        justify="center"
                        borderRadius="l2"
                        bg={`${palette}.subtle.bg`}
                        color={`${palette}.11`}
                      >
                        <Icon size="md">{renderAlertIcon(alert)}</Icon>
                      </Flex>

                      <Stack gap="1" minW="0" flex="1">
                        <HStack gap="2" flexWrap="wrap">
                          <Text fontSize="sm" fontWeight="semibold">
                            {alert.title}
                          </Text>
                          <Badge
                            size="sm"
                            variant="subtle"
                            colorPalette={palette}
                            textTransform="capitalize"
                          >
                            {alert.severity}
                          </Badge>
                          <Code size="sm" variant="subtle">
                            {alert.lockSerial}
                          </Code>
                        </HStack>

                        <Text fontSize="xs" color="fg.muted">
                          {alert.description}
                        </Text>

                        <HStack gap="2" color="fg.subtle">
                          <Text fontSize="xs" color="fg.subtle">
                            {alert.zone}
                          </Text>
                          <Text fontSize="xs" color="fg.subtle">
                            ·
                          </Text>
                          <Text fontSize="xs" color="fg.subtle">
                            {formatRelativeTime(alert.timestamp)}
                          </Text>
                        </HStack>
                      </Stack>
                    </HStack>

                    <HStack gap="2" flexShrink="0" justify="flex-end">
                      {alert.actionType !== 'inspect' && (
                        <Button
                          size="xs"
                          variant="solid"
                          colorPalette={
                            alert.actionType === 'reconnect'
                              ? 'indigo'
                              : 'gray'
                          }
                          loading={isBusy}
                          disabled={Boolean(busyId)}
                          onClick={() => handleAlertAction(alert)}
                        >
                          <Icon size="xs">
                            {alert.actionType === 'reconnect' ? (
                              <RefreshCw />
                            ) : (
                              <AlertTriangle />
                            )}
                          </Icon>
                          {alert.actionLabel}
                        </Button>
                      )}

                      <Button
                        size="xs"
                        variant="outline"
                        colorPalette="gray"
                        asChild
                      >
                        <RouterLink to={`/locks/${alert.lockId}`}>
                          {alert.actionType === 'inspect'
                            ? alert.actionLabel
                            : 'Open'}
                          <Icon size="xs">
                            <ChevronRight />
                          </Icon>
                        </RouterLink>
                      </Button>
                    </HStack>
                  </Flex>
                </Card.Body>
              </Card.Root>
            );
          })}
        </Stack>
      )}
    </Stack>
  );
}
