import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Link as RouterLink } from 'react-router-dom';
import {
  AlertCircle,
  CalendarClock,
  CheckCircle2,
  Play,
  Plus,
  Sparkles,
  Trash2,
  Workflow,
  Zap,
} from 'lucide-react';
import { Box, Center, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import {
  Alert,
  Badge,
  Button,
  Card,
  Heading,
  Icon,
  IconButton,
  Link,
  Spinner,
  Switch,
  Text,
  toaster,
} from '@/components/ui';
import { AutomationRuleBuilderDialog } from '@/components/AutomationRuleBuilderDialog';
import { useAuth } from '@/context/AuthContext';
import {
  AUTOMATION_PRESETS,
  canAutoRunRuleNow,
  evaluateAutomationRule,
  formatTimeClause,
  getActionShortLabel,
  getConditionShortLabel,
  type AutomationPreset,
} from '@/lib/automations';
import { formatRelativeTime } from '@/lib/validation';
import {
  executeAutomationRule,
  subscribeToLocks,
  updateLockConfig,
} from '@/services/lockService';
import type { LockAutomationRule, SmartLock } from '@/types/lock';

type KindFilter = 'all' | 'schedule' | 'conditional';
type StatusFilter = 'all' | 'enabled' | 'matched' | 'paused';

interface FleetRuleRow {
  lock: SmartLock;
  rule: LockAutomationRule;
}

export function AutomationsPage() {
  const { user } = useAuth();
  const [locks, setLocks] = useState<SmartLock[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const [builderOpen, setBuilderOpen] = useState(false);
  const [kindFilter, setKindFilter] = useState<KindFilter>('all');
  const [statusFilter, setStatusFilter] = useState<StatusFilter>('all');
  const [lockFilter, setLockFilter] = useState<string>('all');
  const [presetTargetId, setPresetTargetId] = useState<string>('');
  const [liveRunnerEnabled, setLiveRunnerEnabled] = useState(true);
  const [busyKey, setBusyKey] = useState<string | null>(null);
  const [evaluatingAll, setEvaluatingAll] = useState(false);

  const locksRef = useRef<SmartLock[]>([]);
  locksRef.current = locks;

  useEffect(() => {
    const unsubscribe = subscribeToLocks(
      (next) => {
        setLocks(next);
        setLoading(false);
        setError(null);
      },
      (err) => {
        setError(err.message || 'Failed to load padlock automations.');
        setLoading(false);
      },
    );
    return unsubscribe;
  }, []);

  useEffect(() => {
    if (!presetTargetId && locks.length > 0) {
      setPresetTargetId(locks[0].id);
    }
  }, [locks, presetTargetId]);

  const allRules = useMemo<FleetRuleRow[]>(() => {
    const rows: FleetRuleRow[] = [];
    for (const lock of locks) {
      for (const rule of lock.automations) {
        rows.push({ lock, rule });
      }
    }
    return rows;
  }, [locks]);

  const stats = useMemo(() => {
    const now = new Date();
    let enabled = 0;
    let matched = 0;
    let totalRuns = 0;
    for (const { lock, rule } of allRules) {
      if (rule.enabled) enabled += 1;
      if (evaluateAutomationRule(rule, lock, now).readyToTrigger) matched += 1;
      totalRuns += rule.triggerCount ?? 0;
    }
    return {
      total: allRules.length,
      enabled,
      matched,
      totalRuns,
    };
  }, [allRules]);

  const filteredRules = useMemo(() => {
    const now = new Date();
    return allRules.filter(({ lock, rule }) => {
      if (lockFilter !== 'all' && lock.id !== lockFilter) return false;
      if (kindFilter !== 'all' && rule.kind !== kindFilter) return false;
      if (statusFilter === 'enabled' && !rule.enabled) return false;
      if (statusFilter === 'paused' && rule.enabled) return false;
      if (
        statusFilter === 'matched' &&
        !evaluateAutomationRule(rule, lock, now).readyToTrigger
      ) {
        return false;
      }
      return true;
    });
  }, [allRules, lockFilter, kindFilter, statusFilter]);

  const runMatchingRules = useCallback(
    async (silentIfNone: boolean) => {
      if (!user) return;
      const now = new Date();
      const candidates: FleetRuleRow[] = [];
      for (const lock of locksRef.current) {
        for (const rule of lock.automations) {
          if (canAutoRunRuleNow(rule, lock, now)) {
            candidates.push({ lock, rule });
          }
        }
      }

      if (candidates.length === 0) {
        if (!silentIfNone) {
          toaster.create({
            type: 'info',
            title: 'No rules ready to execute right now',
            description:
              'Either no enabled rule matches the current time/state, or padlocks are already in their target state. Use "Run Now" on any rule to test immediately.',
            closable: true,
          });
        }
        return;
      }

      let executedCount = 0;
      for (const { lock, rule } of candidates) {
        try {
          const res = await executeAutomationRule(lock, rule, user.uid);
          if (res.executed) executedCount += 1;
        } catch {
          // Continue remaining rules
        }
      }

      if (executedCount > 0) {
        toaster.create({
          type: 'success',
          title: `Live Automation executed ${executedCount} ${executedCount === 1 ? 'rule' : 'rules'}`,
          description:
            'Padlock states and audit activity logs were updated automatically.',
          closable: true,
        });
      }
    },
    [user],
  );

  // Client-side live runner (checks every 15s while active on page)
  useEffect(() => {
    if (!liveRunnerEnabled || !user) return;
    const timer = window.setInterval(() => {
      void runMatchingRules(true);
    }, 15_000);
    return () => window.clearInterval(timer);
  }, [liveRunnerEnabled, user, runMatchingRules]);

  const handleEvaluateAll = async () => {
    if (evaluatingAll) return;
    setEvaluatingAll(true);
    try {
      await runMatchingRules(false);
    } finally {
      setEvaluatingAll(false);
    }
  };

  const handleToggleRule = async (
    lock: SmartLock,
    rule: LockAutomationRule,
    enabled: boolean,
  ) => {
    const key = `${lock.id}:${rule.id}`;
    setBusyKey(key);
    try {
      const next = lock.automations.map((r) =>
        r.id === rule.id ? { ...r, enabled } : r,
      );
      await updateLockConfig(lock.id, { automations: next });
      toaster.create({
        type: 'info',
        title: `${rule.name} ${enabled ? 'enabled' : 'paused'}`,
        description: `Updated on "${lock.name}".`,
        closable: true,
      });
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Update failed',
        description: err instanceof Error ? err.message : 'Unable to toggle rule.',
        closable: true,
      });
    } finally {
      setBusyKey(null);
    }
  };

  const handleRunRule = async (lock: SmartLock, rule: LockAutomationRule) => {
    if (!user) return;
    const key = `${lock.id}:${rule.id}`;
    setBusyKey(key);
    try {
      const res = await executeAutomationRule(lock, rule, user.uid);
      toaster.create({
        type: res.executed ? 'success' : 'warning',
        title: res.executed ? 'Automation executed' : 'Automation skipped',
        description: res.summary,
        closable: true,
      });
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Execution failed',
        description: err instanceof Error ? err.message : 'Unable to run rule.',
        closable: true,
      });
    } finally {
      setBusyKey(null);
    }
  };

  const handleDeleteRule = async (lock: SmartLock, rule: LockAutomationRule) => {
    const key = `${lock.id}:${rule.id}`;
    setBusyKey(key);
    try {
      const next = lock.automations.filter((r) => r.id !== rule.id);
      await updateLockConfig(lock.id, { automations: next });
      toaster.create({
        type: 'info',
        title: 'Automation deleted',
        description: `Removed "${rule.name}" from "${lock.name}".`,
        closable: true,
      });
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Delete failed',
        description: err instanceof Error ? err.message : 'Unable to delete rule.',
        closable: true,
      });
    } finally {
      setBusyKey(null);
    }
  };

  const handleApplyPreset = async (preset: AutomationPreset) => {
    const target = locks.find((l) => l.id === presetTargetId) ?? locks[0];
    if (!target) return;
    setBusyKey(`preset:${preset.id}`);
    try {
      const newRule: LockAutomationRule = {
        id: `auto-${Date.now()}`,
        name: preset.name,
        kind: preset.kind,
        enabled: true,
        days: [...preset.days],
        timeMode: preset.timeMode,
        startTime: preset.startTime,
        ...(preset.endTime ? { endTime: preset.endTime } : {}),
        condition: preset.condition,
        action: preset.action,
        triggerCount: 0,
        createdAt: new Date().toISOString(),
      };
      await updateLockConfig(target.id, {
        automations: [...target.automations, newRule],
      });
      toaster.create({
        type: 'success',
        title: `Added "${preset.name}" to ${target.name}`,
        description: preset.summary,
        closable: true,
      });
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Preset failed',
        description: err instanceof Error ? err.message : 'Unable to save preset.',
        closable: true,
      });
    } finally {
      setBusyKey(null);
    }
  };

  return (
    <Stack gap="6">
      {/* Header */}
      <Flex
        direction={{ base: 'column', sm: 'row' }}
        align={{ base: 'flex-start', sm: 'center' }}
        justify="space-between"
        gap="4"
      >
        <Stack gap="1">
          <Heading as="h1" textStyle="2xl">
            Automations &amp; Schedules
          </Heading>
          <Text textStyle="sm" color="fg.muted">
            Configure time-based auto-lock/unlock schedules and IF X at time Y
            THEN Z rules across your padlock fleet.
          </Text>
        </Stack>

        <HStack gap="2" flexWrap="wrap">
          <HStack
            gap="2"
            px="3"
            py="1.5"
            borderRadius="l2"
            bg="gray.surface.bg"
            borderWidth="1px"
            borderColor="border"
          >
            <Text fontSize="xs" fontWeight="medium" color="fg.muted">
              Live Runner
            </Text>
            <Switch.Root
              size="sm"
              checked={liveRunnerEnabled}
              onCheckedChange={(d) => setLiveRunnerEnabled(d.checked)}
            >
              <Switch.HiddenInput />
              <Switch.Control />
            </Switch.Root>
          </HStack>

          <Button
            size="sm"
            variant="outline"
            colorPalette="indigo"
            loading={evaluatingAll}
            disabled={locks.length === 0 || evaluatingAll}
            onClick={handleEvaluateAll}
          >
            <Icon size="xs">
              <Zap />
            </Icon>
            Evaluate Matching
          </Button>

          <Button
            size="sm"
            variant="solid"
            colorPalette="indigo"
            disabled={locks.length === 0}
            onClick={() => setBuilderOpen(true)}
          >
            <Icon size="xs">
              <Plus />
            </Icon>
            New Automation
          </Button>
        </HStack>
      </Flex>

      {/* Summary KPIs */}
      <Grid columns={{ base: 2, sm: 4 }} gap="3">
        <Card.Root variant="outline">
          <Card.Body p="4">
            <Text fontSize="xs" color="fg.muted">
              Total Rules
            </Text>
            <Heading textStyle="2xl" mt="1">
              {stats.total}
            </Heading>
          </Card.Body>
        </Card.Root>
        <Card.Root variant="outline">
          <Card.Body p="4">
            <Text fontSize="xs" color="indigo.11">
              Active / Armed
            </Text>
            <Heading textStyle="2xl" mt="1" color="indigo.11">
              {stats.enabled}
            </Heading>
          </Card.Body>
        </Card.Root>
        <Card.Root variant="outline">
          <Card.Body p="4">
            <Text fontSize="xs" color="green.11">
              Matched Right Now
            </Text>
            <Heading textStyle="2xl" mt="1" color="green.11">
              {stats.matched}
            </Heading>
          </Card.Body>
        </Card.Root>
        <Card.Root variant="outline">
          <Card.Body p="4">
            <Text fontSize="xs" color="fg.muted">
              Total Executions
            </Text>
            <Heading textStyle="2xl" mt="1">
              {stats.totalRuns}
            </Heading>
          </Card.Body>
        </Card.Root>
      </Grid>

      {/* Quick Presets */}
      {!loading && locks.length > 0 && (
        <Card.Root variant="outline">
          <Card.Header pb="3">
            <Flex
              align="center"
              justify="space-between"
              gap="3"
              flexWrap="wrap"
            >
              <HStack gap="2">
                <Icon size="sm" color="indigo.11">
                  <Sparkles />
                </Icon>
                <Card.Title>One-Click Automation Templates</Card.Title>
              </HStack>
              <HStack gap="1.5" flexWrap="wrap">
                <Text fontSize="xs" color="fg.muted">
                  Apply to:
                </Text>
                {locks.slice(0, 5).map((l) => (
                  <Button
                    key={l.id}
                    size="xs"
                    variant={presetTargetId === l.id ? 'solid' : 'outline'}
                    colorPalette={presetTargetId === l.id ? 'indigo' : 'gray'}
                    onClick={() => setPresetTargetId(l.id)}
                  >
                    {l.name}
                  </Button>
                ))}
              </HStack>
            </Flex>
          </Card.Header>
          <Card.Body pt="0">
            <Grid columns={{ base: 1, md: 3 }} gap="2.5">
              {AUTOMATION_PRESETS.map((preset) => (
                <Box
                  key={preset.id}
                  p="3"
                  borderRadius="l2"
                  bg="gray.subtle.bg"
                  borderWidth="1px"
                  borderColor="border"
                >
                  <Stack gap="2" h="full" justify="space-between">
                    <Stack gap="1">
                      <HStack justify="space-between" gap="2">
                        <Text fontSize="sm" fontWeight="semibold">
                          {preset.name}
                        </Text>
                        <Badge
                          size="sm"
                          variant="subtle"
                          colorPalette={
                            preset.kind === 'schedule' ? 'blue' : 'indigo'
                          }
                        >
                          {preset.kind === 'schedule' ? 'Schedule' : 'IF-THEN'}
                        </Badge>
                      </HStack>
                      <Text fontSize="xs" color="fg.muted">
                        {preset.summary}
                      </Text>
                    </Stack>
                    <Button
                      size="xs"
                      variant="outline"
                      colorPalette="indigo"
                      loading={busyKey === `preset:${preset.id}`}
                      onClick={() => handleApplyPreset(preset)}
                    >
                      <Icon size="xs">
                        <Plus />
                      </Icon>
                      Apply Template
                    </Button>
                  </Stack>
                </Box>
              ))}
            </Grid>
          </Card.Body>
        </Card.Root>
      )}

      {/* Filter Bar */}
      {!loading && allRules.length > 0 && (
        <Flex align="center" justify="space-between" gap="3" flexWrap="wrap">
          <HStack gap="1.5" flexWrap="wrap">
            {(
              [
                { value: 'all', label: 'All Types' },
                { value: 'schedule', label: 'Schedules' },
                { value: 'conditional', label: 'IF-THEN Rules' },
              ] as const
            ).map((opt) => (
              <Button
                key={opt.value}
                size="xs"
                variant={kindFilter === opt.value ? 'solid' : 'outline'}
                colorPalette={kindFilter === opt.value ? 'indigo' : 'gray'}
                onClick={() => setKindFilter(opt.value)}
              >
                {opt.label}
              </Button>
            ))}

            <Box w="1px" h="4" bg="border" mx="1" />

            {(
              [
                { value: 'all', label: 'Any Status' },
                { value: 'enabled', label: 'Armed' },
                { value: 'matched', label: 'Matched Now' },
                { value: 'paused', label: 'Paused' },
              ] as const
            ).map((opt) => (
              <Button
                key={opt.value}
                size="xs"
                variant={statusFilter === opt.value ? 'subtle' : 'outline'}
                colorPalette={statusFilter === opt.value ? 'green' : 'gray'}
                onClick={() => setStatusFilter(opt.value)}
              >
                {opt.label}
              </Button>
            ))}
          </HStack>

          <HStack gap="1.5" flexWrap="wrap">
            <Button
              size="xs"
              variant={lockFilter === 'all' ? 'solid' : 'outline'}
              colorPalette={lockFilter === 'all' ? 'indigo' : 'gray'}
              onClick={() => setLockFilter('all')}
            >
              All Padlocks
            </Button>
            {locks
              .filter((l) => l.automations.length > 0)
              .map((l) => (
                <Button
                  key={l.id}
                  size="xs"
                  variant={lockFilter === l.id ? 'solid' : 'outline'}
                  colorPalette={lockFilter === l.id ? 'indigo' : 'gray'}
                  onClick={() => setLockFilter(l.id)}
                >
                  {l.name} ({l.automations.length})
                </Button>
              ))}
          </HStack>
        </Flex>
      )}

      {/* Rules List */}
      {loading ? (
        <Center py="16">
          <Stack align="center" gap="3">
            <Spinner size="lg" colorPalette="indigo" />
            <Text fontSize="sm" color="fg.muted">
              Loading padlock automations...
            </Text>
          </Stack>
        </Center>
      ) : error ? (
        <Alert.Root status="error" variant="surface">
          <Alert.Indicator>
            <AlertCircle />
          </Alert.Indicator>
          <Alert.Content>
            <Alert.Title>Unable to load automations</Alert.Title>
            <Alert.Description>{error}</Alert.Description>
          </Alert.Content>
        </Alert.Root>
      ) : filteredRules.length === 0 ? (
        <Card.Root variant="outline">
          <Card.Body py="12">
            <Center>
              <Stack align="center" gap="2.5" textAlign="center">
                <Icon size="xl" color="indigo.11">
                  <CheckCircle2 />
                </Icon>
                <Heading textStyle="md">No automations match</Heading>
                <Text fontSize="sm" color="fg.muted" maxW="md">
                  {allRules.length === 0
                    ? 'Create your first scheduled auto-lock/unlock or IF-WHEN-THEN rule using the button above.'
                    : 'Adjust your type, status, or padlock filters to view other rules.'}
                </Text>
              </Stack>
            </Center>
          </Card.Body>
        </Card.Root>
      ) : (
        <Stack gap="3">
          {filteredRules.map(({ lock, rule }) => {
            const evalRes = evaluateAutomationRule(rule, lock);
            const key = `${lock.id}:${rule.id}`;
            const isBusy = busyKey === key;
            const lastRun = rule.lastTriggeredAt
              ? new Date(rule.lastTriggeredAt)
              : null;

            return (
              <Card.Root
                key={key}
                variant="outline"
                borderColor={
                  evalRes.readyToTrigger ? 'indigo.surface.border' : 'border'
                }
                opacity={rule.enabled ? 1 : 0.72}
              >
                <Card.Body p="4">
                  <Flex
                    direction={{ base: 'column', md: 'row' }}
                    align={{ base: 'flex-start', md: 'center' }}
                    justify="space-between"
                    gap="3.5"
                  >
                    <Stack gap="2" flex="1" minW="0">
                      <HStack gap="2" flexWrap="wrap">
                        <Flex
                          h="8"
                          w="8"
                          align="center"
                          justify="center"
                          borderRadius="l2"
                          bg={
                            rule.kind === 'schedule'
                              ? 'blue.subtle.bg'
                              : 'indigo.subtle.bg'
                          }
                          color={
                            rule.kind === 'schedule' ? 'blue.11' : 'indigo.11'
                          }
                        >
                          <Icon size="sm">
                            {rule.kind === 'schedule' ? (
                              <CalendarClock />
                            ) : (
                              <Workflow />
                            )}
                          </Icon>
                        </Flex>

                        <Stack gap="0">
                          <HStack gap="2" flexWrap="wrap">
                            <Text fontSize="sm" fontWeight="semibold">
                              {rule.name}
                            </Text>
                            <Badge
                              size="sm"
                              variant="subtle"
                              colorPalette={
                                evalRes.readyToTrigger
                                  ? 'green'
                                  : rule.enabled
                                    ? 'indigo'
                                    : 'gray'
                              }
                            >
                              {evalRes.readyToTrigger
                                ? 'Matched Now'
                                : rule.enabled
                                  ? 'Armed'
                                  : 'Paused'}
                            </Badge>
                          </HStack>
                          <HStack gap="1.5" flexWrap="wrap">
                            <Link
                              asChild
                              fontSize="xs"
                              fontWeight="medium"
                              color="indigo.11"
                            >
                              <RouterLink to={`/locks/${lock.id}`}>
                                {lock.name} ({lock.serial})
                              </RouterLink>
                            </Link>
                            <Text fontSize="xs" color="fg.muted">
                              · {lock.zone} · Currently{' '}
                              {lock.online ? lock.status : 'offline'} ({lock.battery}%)
                            </Text>
                          </HStack>
                        </Stack>
                      </HStack>

                      {/* IF · WHEN · THEN Badges */}
                      <HStack gap="1.5" flexWrap="wrap">
                        {rule.kind === 'conditional' &&
                          rule.condition !== 'always' && (
                            <Badge
                              size="sm"
                              variant="subtle"
                              colorPalette="amber"
                            >
                              IF {getConditionShortLabel(rule.condition)}
                            </Badge>
                          )}
                        <Badge size="sm" variant="subtle" colorPalette="blue">
                          {rule.kind === 'schedule' ? 'EVERY' : 'WHEN'}{' '}
                          {formatTimeClause(rule)}
                        </Badge>
                        <Badge size="sm" variant="subtle" colorPalette="green">
                          THEN {getActionShortLabel(rule.action)}
                        </Badge>
                      </HStack>

                      <Text fontSize="xs" color="fg.muted">
                        {evalRes.reason}
                        {rule.triggerCount
                          ? ` · Executed ${rule.triggerCount}x`
                          : ''}
                        {lastRun
                          ? ` · Last run ${formatRelativeTime(lastRun)}`
                          : ''}
                      </Text>
                    </Stack>

                    <HStack gap="2" flexShrink="0">
                      <Button
                        size="xs"
                        variant="outline"
                        colorPalette="indigo"
                        loading={isBusy}
                        disabled={isBusy}
                        onClick={() => handleRunRule(lock, rule)}
                      >
                        <Icon size="xs">
                          <Play />
                        </Icon>
                        Run Now
                      </Button>

                      <Switch.Root
                        checked={rule.enabled}
                        disabled={isBusy}
                        onCheckedChange={(d) =>
                          handleToggleRule(lock, rule, d.checked)
                        }
                      >
                        <Switch.HiddenInput />
                        <Switch.Control />
                      </Switch.Root>

                      <IconButton
                        size="xs"
                        variant="plain"
                        colorPalette="red"
                        disabled={isBusy}
                        onClick={() => handleDeleteRule(lock, rule)}
                        aria-label={`Delete ${rule.name}`}
                      >
                        <Icon size="xs">
                          <Trash2 />
                        </Icon>
                      </IconButton>
                    </HStack>
                  </Flex>
                </Card.Body>
              </Card.Root>
            );
          })}
        </Stack>
      )}

      <AutomationRuleBuilderDialog
        open={builderOpen}
        onOpenChange={setBuilderOpen}
        locks={locks}
      />
    </Stack>
  );
}
