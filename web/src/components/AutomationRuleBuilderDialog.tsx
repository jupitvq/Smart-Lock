import { useEffect, useMemo, useState, type FormEvent } from 'react';
import { CalendarClock, Sparkles, Workflow } from 'lucide-react';
import { Box, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import {
  Badge,
  Button,
  CloseButton,
  Dialog,
  Field,
  Icon,
  Input,
  Text,
  toaster,
} from '@/components/ui';
import {
  ACTION_OPTIONS,
  ALL_DAYS,
  CONDITION_OPTIONS,
  WEEKDAYS,
  WEEKENDS,
  describeAutomationRule,
} from '@/lib/automations';
import { updateLockConfig } from '@/services/lockService';
import type {
  AutomationAction,
  AutomationCondition,
  AutomationKind,
  AutomationTimeMode,
  DayCode,
  LockAutomationRule,
  SmartLock,
} from '@/types/lock';

interface AutomationRuleBuilderDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  locks: SmartLock[];
  defaultLockId?: string;
}

export function AutomationRuleBuilderDialog({
  open,
  onOpenChange,
  locks,
  defaultLockId,
}: AutomationRuleBuilderDialogProps) {
  const [selectedLockId, setSelectedLockId] = useState(
    defaultLockId ?? locks[0]?.id ?? '',
  );
  const [kind, setKind] = useState<AutomationKind>('conditional');
  const [name, setName] = useState('');
  const [condition, setCondition] =
    useState<AutomationCondition>('is_unlocked');
  const [timeMode, setTimeMode] = useState<AutomationTimeMode>('time_window');
  const [startTime, setStartTime] = useState('22:00');
  const [endTime, setEndTime] = useState('06:00');
  const [days, setDays] = useState<DayCode[]>([...ALL_DAYS]);
  const [action, setAction] = useState<AutomationAction>('lock');
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (!open) return;
    if (defaultLockId) {
      setSelectedLockId(defaultLockId);
    } else if (!selectedLockId && locks[0]) {
      setSelectedLockId(locks[0].id);
    }
  }, [open, defaultLockId, locks, selectedLockId]);

  const handleKindChange = (nextKind: AutomationKind) => {
    setKind(nextKind);
    if (nextKind === 'schedule') {
      setCondition('always');
      setTimeMode('at_time');
      if (startTime === '22:00') setStartTime('07:30');
    } else {
      if (condition === 'always') setCondition('is_unlocked');
      setTimeMode('time_window');
      if (startTime === '07:30') setStartTime('22:00');
    }
  };

  const toggleDay = (d: DayCode) => {
    setDays((prev) => {
      if (prev.includes(d)) {
        return prev.length > 1 ? prev.filter((x) => x !== d) : prev;
      }
      return ALL_DAYS.filter((x) => prev.includes(x) || x === d);
    });
  };

  const effectiveCondition: AutomationCondition =
    kind === 'schedule' ? 'always' : condition;
  const effectiveTimeMode: AutomationTimeMode =
    kind === 'schedule' ? 'at_time' : timeMode;

  const previewSentence = useMemo(
    () =>
      describeAutomationRule({
        kind,
        condition: effectiveCondition,
        timeMode: effectiveTimeMode,
        startTime,
        endTime: effectiveTimeMode === 'time_window' ? endTime : undefined,
        days,
        action,
      }),
    [kind, effectiveCondition, effectiveTimeMode, startTime, endTime, days, action],
  );

  const targetLock = locks.find((l) => l.id === selectedLockId) ?? locks[0];

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    if (!targetLock || saving) return;

    const autoName =
      name.trim() ||
      (kind === 'schedule'
        ? `${action === 'lock' ? 'Auto-Lock' : action === 'unlock' ? 'Auto-Unlock' : 'Scheduled Action'} @ ${startTime}`
        : `IF ${CONDITION_OPTIONS.find((c) => c.value === effectiveCondition)?.shortLabel ?? 'Event'} → ${ACTION_OPTIONS.find((a) => a.value === action)?.shortLabel ?? action}`);

    const newRule: LockAutomationRule = {
      id: `auto-${Date.now()}`,
      name: autoName,
      kind,
      enabled: true,
      days,
      timeMode: effectiveTimeMode,
      startTime,
      ...(effectiveTimeMode === 'time_window' ? { endTime } : {}),
      condition: effectiveCondition,
      action,
      triggerCount: 0,
      createdAt: new Date().toISOString(),
    };

    setSaving(true);
    try {
      await updateLockConfig(targetLock.id, {
        automations: [...targetLock.automations, newRule],
      });
      toaster.create({
        type: 'success',
        title: `Automation saved on "${targetLock.name}"`,
        description: previewSentence,
        closable: true,
      });
      setName('');
      onOpenChange(false);
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Failed to save automation',
        description:
          err instanceof Error ? err.message : 'Unable to save rule.',
        closable: true,
      });
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog.Root
      open={open}
      onOpenChange={(d) => onOpenChange(d.open)}
      size="lg"
    >
      <Dialog.Backdrop />
      <Dialog.Positioner>
        <Dialog.Content maxH="90vh" overflowY="auto">
          <Dialog.CloseTrigger asChild>
            <CloseButton size="sm" />
          </Dialog.CloseTrigger>

          <Dialog.Header>
            <Dialog.Title>Create Padlock Automation</Dialog.Title>
            <Dialog.Description>
              Schedule automatic lock/unlock at any time or build a conditional
              IF · WHEN · THEN rule synced across Web &amp; Mobile.
            </Dialog.Description>
          </Dialog.Header>

          <form onSubmit={handleSubmit}>
            <Dialog.Body gap="4">
              {/* Rule Mode Selector */}
              <Grid columns={{ base: 1, sm: 2 }} gap="2.5">
                <Button
                  type="button"
                  size="sm"
                  variant={kind === 'schedule' ? 'solid' : 'outline'}
                  colorPalette={kind === 'schedule' ? 'indigo' : 'gray'}
                  onClick={() => handleKindChange('schedule')}
                  justifyContent="flex-start"
                >
                  <Icon size="sm">
                    <CalendarClock />
                  </Icon>
                  Scheduled Auto-Lock / Unlock
                </Button>
                <Button
                  type="button"
                  size="sm"
                  variant={kind === 'conditional' ? 'solid' : 'outline'}
                  colorPalette={kind === 'conditional' ? 'indigo' : 'gray'}
                  onClick={() => handleKindChange('conditional')}
                  justifyContent="flex-start"
                >
                  <Icon size="sm">
                    <Workflow />
                  </Icon>
                  IF · WHEN · THEN Rule
                </Button>
              </Grid>

              {/* Target Padlock (when picking across fleet) */}
              {!defaultLockId && locks.length > 0 && (
                <Field.Root>
                  <Field.Label>Target Padlock</Field.Label>
                  <Flex gap="1.5" flexWrap="wrap">
                    {locks.map((l) => (
                      <Button
                        key={l.id}
                        type="button"
                        size="xs"
                        variant={selectedLockId === l.id ? 'solid' : 'outline'}
                        colorPalette={
                          selectedLockId === l.id ? 'indigo' : 'gray'
                        }
                        onClick={() => setSelectedLockId(l.id)}
                      >
                        {l.name} ({l.serial})
                      </Button>
                    ))}
                  </Flex>
                </Field.Root>
              )}

              {/* Rule Name */}
              <Field.Root>
                <Field.Label>Rule Name (optional)</Field.Label>
                <Input
                  size="sm"
                  value={name}
                  onChange={(e) => setName(e.target.value)}
                  placeholder={
                    kind === 'schedule'
                      ? 'e.g., Morning Warehouse Open'
                      : 'e.g., Night Lockout Guard'
                  }
                />
              </Field.Root>

              {/* IF Condition (Conditional mode only) */}
              {kind === 'conditional' && (
                <Field.Root>
                  <Field.Label>
                    <HStack gap="1.5">
                      <Badge size="sm" variant="solid" colorPalette="amber">
                        IF
                      </Badge>
                      <Text as="span" fontSize="xs" fontWeight="semibold">
                        Trigger Condition (X)
                      </Text>
                    </HStack>
                  </Field.Label>
                  <Flex gap="1.5" flexWrap="wrap">
                    {CONDITION_OPTIONS.map((opt) => (
                      <Button
                        key={opt.value}
                        type="button"
                        size="xs"
                        variant={condition === opt.value ? 'solid' : 'outline'}
                        colorPalette={
                          condition === opt.value ? 'amber' : 'gray'
                        }
                        onClick={() => setCondition(opt.value)}
                      >
                        {opt.shortLabel}
                      </Button>
                    ))}
                  </Flex>
                </Field.Root>
              )}

              {/* WHEN Time & Days */}
              <Stack
                gap="3"
                p="3.5"
                borderRadius="l2"
                bg="gray.subtle.bg"
                borderWidth="1px"
                borderColor="border"
              >
                <HStack gap="1.5">
                  <Badge size="sm" variant="solid" colorPalette="blue">
                    WHEN
                  </Badge>
                  <Text fontSize="xs" fontWeight="semibold">
                    Time &amp; Day Schedule (Y)
                  </Text>
                </HStack>

                {kind === 'conditional' && (
                  <HStack gap="1.5" flexWrap="wrap">
                    {(
                      [
                        { value: 'time_window', label: 'During Time Window' },
                        { value: 'at_time', label: 'At Exact Time' },
                        { value: 'anytime', label: 'Anytime (24/7)' },
                      ] as const
                    ).map((m) => (
                      <Button
                        key={m.value}
                        type="button"
                        size="xs"
                        variant={timeMode === m.value ? 'solid' : 'outline'}
                        colorPalette={timeMode === m.value ? 'blue' : 'gray'}
                        onClick={() => setTimeMode(m.value)}
                      >
                        {m.label}
                      </Button>
                    ))}
                  </HStack>
                )}

                {effectiveTimeMode !== 'anytime' && (
                  <Grid
                    columns={{
                      base: 1,
                      sm: effectiveTimeMode === 'time_window' ? 2 : 1,
                    }}
                    gap="3"
                  >
                    <Field.Root>
                      <Field.Label>
                        {effectiveTimeMode === 'time_window'
                          ? 'From Time'
                          : 'Trigger Time'}
                      </Field.Label>
                      <Input
                        type="time"
                        size="sm"
                        bg="gray.surface.bg"
                        value={startTime}
                        onChange={(e) => setStartTime(e.target.value)}
                        required
                      />
                    </Field.Root>

                    {effectiveTimeMode === 'time_window' && (
                      <Field.Root>
                        <Field.Label>Until Time (supports overnight)</Field.Label>
                        <Input
                          type="time"
                          size="sm"
                          bg="gray.surface.bg"
                          value={endTime}
                          onChange={(e) => setEndTime(e.target.value)}
                          required
                        />
                      </Field.Root>
                    )}
                  </Grid>
                )}

                {/* Days selector */}
                <Stack gap="1.5">
                  <Flex align="center" justify="space-between" flexWrap="wrap" gap="2">
                    <Text fontSize="xs" color="fg.muted">
                      Active Days
                    </Text>
                    <HStack gap="1">
                      <Button
                        type="button"
                        size="xs"
                        variant="plain"
                        colorPalette="indigo"
                        onClick={() => setDays([...ALL_DAYS])}
                      >
                        Daily
                      </Button>
                      <Button
                        type="button"
                        size="xs"
                        variant="plain"
                        colorPalette="indigo"
                        onClick={() => setDays([...WEEKDAYS])}
                      >
                        Weekdays
                      </Button>
                      <Button
                        type="button"
                        size="xs"
                        variant="plain"
                        colorPalette="indigo"
                        onClick={() => setDays([...WEEKENDS])}
                      >
                        Weekends
                      </Button>
                    </HStack>
                  </Flex>
                  <HStack gap="1.5" flexWrap="wrap">
                    {ALL_DAYS.map((d) => {
                      const active = days.includes(d);
                      return (
                        <Button
                          key={d}
                          type="button"
                          size="xs"
                          variant={active ? 'solid' : 'outline'}
                          colorPalette={active ? 'indigo' : 'gray'}
                          onClick={() => toggleDay(d)}
                        >
                          {d}
                        </Button>
                      );
                    })}
                  </HStack>
                </Stack>
              </Stack>

              {/* THEN Action (Z) */}
              <Field.Root>
                <Field.Label>
                  <HStack gap="1.5">
                    <Badge size="sm" variant="solid" colorPalette="green">
                      THEN
                    </Badge>
                    <Text as="span" fontSize="xs" fontWeight="semibold">
                      Action to Execute (Z)
                    </Text>
                  </HStack>
                </Field.Label>
                <Flex gap="1.5" flexWrap="wrap">
                  {ACTION_OPTIONS.map((opt) => (
                    <Button
                      key={opt.value}
                      type="button"
                      size="xs"
                      variant={action === opt.value ? 'solid' : 'outline'}
                      colorPalette={action === opt.value ? 'green' : 'gray'}
                      onClick={() => setAction(opt.value)}
                    >
                      {opt.label}
                    </Button>
                  ))}
                </Flex>
              </Field.Root>

              {/* Live Preview Sentence */}
              <Box
                p="3"
                borderRadius="l2"
                bg="indigo.subtle.bg"
                borderWidth="1px"
                borderColor="indigo.surface.border"
              >
                <HStack gap="1.5" mb="1">
                  <Icon size="xs" color="indigo.11">
                    <Sparkles />
                  </Icon>
                  <Text fontSize="xs" fontWeight="semibold" color="indigo.11">
                    Rule Preview{targetLock ? ` · ${targetLock.name}` : ''}
                  </Text>
                </HStack>
                <Text fontSize="sm" fontWeight="medium" color="fg.default">
                  {previewSentence}
                </Text>
              </Box>
            </Dialog.Body>

            <Dialog.Footer>
              <Button
                type="button"
                variant="outline"
                colorPalette="gray"
                onClick={() => onOpenChange(false)}
              >
                Cancel
              </Button>
              <Button
                type="submit"
                variant="solid"
                colorPalette="indigo"
                loading={saving}
                disabled={!targetLock}
              >
                Save Automation
              </Button>
            </Dialog.Footer>
          </form>
        </Dialog.Content>
      </Dialog.Positioner>
    </Dialog.Root>
  );
}
