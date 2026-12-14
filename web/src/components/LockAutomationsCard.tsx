import { useState } from 'react';
import { Link as RouterLink } from 'react-router-dom';
import {
  ArrowRight,
  CalendarClock,
  Play,
  Plus,
  Trash2,
  Workflow,
  Zap,
} from 'lucide-react';
import { Box, Flex, HStack, Stack } from 'styled-system/jsx';
import {
  Badge,
  Button,
  Card,
  Icon,
  IconButton,
  Link,
  Switch,
  Text,
  toaster,
} from '@/components/ui';
import { AutomationRuleBuilderDialog } from '@/components/AutomationRuleBuilderDialog';
import { useAuth } from '@/context/AuthContext';
import {
  AUTOMATION_PRESETS,
  evaluateAutomationRule,
  formatTimeClause,
  getActionShortLabel,
  getConditionShortLabel,
  type AutomationPreset,
} from '@/lib/automations';
import { formatRelativeTime } from '@/lib/validation';
import {
  executeAutomationRule,
  updateLockConfig,
} from '@/services/lockService';
import type { LockAutomationRule, SmartLock } from '@/types/lock';

export function LockAutomationsCard({ lock }: { lock: SmartLock }) {
  const { user } = useAuth();
  const [builderOpen, setBuilderOpen] = useState(false);
  const [busyRuleId, setBusyRuleId] = useState<string | null>(null);
  const [addingPresetId, setAddingPresetId] = useState<string | null>(null);

  const enabledCount = lock.automations.filter((r) => r.enabled).length;

  const handleToggleRule = async (rule: LockAutomationRule, enabled: boolean) => {
    setBusyRuleId(rule.id);
    try {
      const next = lock.automations.map((r) =>
        r.id === rule.id ? { ...r, enabled } : r,
      );
      await updateLockConfig(lock.id, { automations: next });
      toaster.create({
        type: 'info',
        title: `${rule.name} ${enabled ? 'enabled' : 'paused'}`,
        description: `Synced to "${lock.name}".`,
        closable: true,
      });
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Update failed',
        description: err instanceof Error ? err.message : 'Unable to update rule.',
        closable: true,
      });
    } finally {
      setBusyRuleId(null);
    }
  };

  const handleRunNow = async (rule: LockAutomationRule) => {
    if (!user || busyRuleId) return;
    setBusyRuleId(rule.id);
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
      setBusyRuleId(null);
    }
  };

  const handleDeleteRule = async (rule: LockAutomationRule) => {
    if (busyRuleId) return;
    setBusyRuleId(rule.id);
    try {
      const next = lock.automations.filter((r) => r.id !== rule.id);
      await updateLockConfig(lock.id, { automations: next });
      toaster.create({
        type: 'info',
        title: 'Automation removed',
        description: `Deleted "${rule.name}" from "${lock.name}".`,
        closable: true,
      });
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Delete failed',
        description: err instanceof Error ? err.message : 'Unable to remove rule.',
        closable: true,
      });
    } finally {
      setBusyRuleId(null);
    }
  };

  const handleApplyPreset = async (preset: AutomationPreset) => {
    if (addingPresetId) return;
    setAddingPresetId(preset.id);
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
      await updateLockConfig(lock.id, {
        automations: [...lock.automations, newRule],
      });
      toaster.create({
        type: 'success',
        title: `Added "${preset.name}"`,
        description: preset.summary,
        closable: true,
      });
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Could not add preset',
        description: err instanceof Error ? err.message : 'Unable to save rule.',
        closable: true,
      });
    } finally {
      setAddingPresetId(null);
    }
  };

  return (
    <>
      <Card.Root variant="outline">
        <Card.Header pb="4">
          <Flex align="center" justify="space-between" gap="3" flexWrap="wrap">
            <Stack gap="0.5">
              <HStack gap="2">
                <Icon size="md" color="indigo.11">
                  <Workflow />
                </Icon>
                <Card.Title>Schedules &amp; IF-THEN Automations</Card.Title>
              </HStack>
              <Card.Description>
                Auto-lock/unlock on schedule or trigger IF condition X at time Y
                then action Z
              </Card.Description>
            </Stack>

            <HStack gap="2">
              <Badge
                size="sm"
                variant="subtle"
                colorPalette={enabledCount > 0 ? 'indigo' : 'gray'}
              >
                {enabledCount} Active
              </Badge>
              <Button
                size="xs"
                variant="solid"
                colorPalette="indigo"
                onClick={() => setBuilderOpen(true)}
              >
                <Icon size="xs">
                  <Plus />
                </Icon>
                Add Rule
              </Button>
            </HStack>
          </Flex>
        </Card.Header>

        <Card.Body pt="0" gap="4">
          {/* Quick Presets */}
          <Stack gap="2">
            <Text
              fontSize="xs"
              fontWeight="semibold"
              textTransform="uppercase"
              letterSpacing="wider"
              color="fg.muted"
            >
              Quick Templates
            </Text>
            <HStack gap="1.5" flexWrap="wrap">
              {AUTOMATION_PRESETS.slice(0, 4).map((preset) => (
                <Button
                  key={preset.id}
                  size="xs"
                  variant="outline"
                  colorPalette="gray"
                  loading={addingPresetId === preset.id}
                  onClick={() => handleApplyPreset(preset)}
                >
                  <Icon size="xs" color="indigo.11">
                    <Zap />
                  </Icon>
                  + {preset.name}
                </Button>
              ))}
            </HStack>
          </Stack>

          {/* Rule List */}
          {lock.automations.length === 0 ? (
            <Box
              p="4"
              borderRadius="l2"
              borderWidth="1px"
              borderStyle="dashed"
              borderColor="border"
              textAlign="center"
            >
              <Text fontSize="xs" color="fg.muted">
                No schedules or IF-THEN rules configured for this padlock yet.
                Pick a template above or create a custom rule.
              </Text>
            </Box>
          ) : (
            <Stack gap="2.5">
              {lock.automations.map((rule) => {
                const evalRes = evaluateAutomationRule(rule, lock);
                const isBusy = busyRuleId === rule.id;
                const lastRunDate = rule.lastTriggeredAt
                  ? new Date(rule.lastTriggeredAt)
                  : null;

                return (
                  <Box
                    key={rule.id}
                    p="3.5"
                    borderRadius="l2"
                    bg="gray.subtle.bg"
                    borderWidth="1px"
                    borderColor={
                      evalRes.readyToTrigger
                        ? 'indigo.surface.border'
                        : 'border'
                    }
                    opacity={rule.enabled ? 1 : 0.72}
                  >
                    <Flex
                      align={{ base: 'flex-start', sm: 'center' }}
                      justify="space-between"
                      direction={{ base: 'column', sm: 'row' }}
                      gap="3"
                    >
                      <Stack gap="1.5" flex="1" minW="0">
                        <HStack gap="2" flexWrap="wrap">
                          <Icon
                            size="xs"
                            color={
                              rule.kind === 'schedule' ? 'blue.11' : 'indigo.11'
                            }
                          >
                            {rule.kind === 'schedule' ? (
                              <CalendarClock />
                            ) : (
                              <Workflow />
                            )}
                          </Icon>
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
                                  ? 'gray'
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

                        {/* Visual IF · WHEN · THEN pill chain */}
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
                          <Badge
                            size="sm"
                            variant="subtle"
                            colorPalette="green"
                          >
                            THEN {getActionShortLabel(rule.action)}
                          </Badge>
                        </HStack>

                        <Text fontSize="xs" color="fg.muted">
                          {evalRes.reason}
                          {rule.triggerCount
                            ? ` · Ran ${rule.triggerCount}x`
                            : ''}
                          {lastRunDate
                            ? ` · Last ${formatRelativeTime(lastRunDate)}`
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
                          onClick={() => handleRunNow(rule)}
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
                            handleToggleRule(rule, d.checked)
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
                          onClick={() => handleDeleteRule(rule)}
                          aria-label={`Delete ${rule.name}`}
                        >
                          <Icon size="xs">
                            <Trash2 />
                          </Icon>
                        </IconButton>
                      </HStack>
                    </Flex>
                  </Box>
                );
              })}
            </Stack>
          )}

          <Flex justify="flex-end">
            <Link
              asChild
              fontSize="xs"
              fontWeight="semibold"
              color="indigo.11"
            >
              <RouterLink to="/automations">
                <HStack gap="1">
                  <Text as="span">Open Fleet Automations Hub</Text>
                  <Icon size="xs">
                    <ArrowRight />
                  </Icon>
                </HStack>
              </RouterLink>
            </Link>
          </Flex>
        </Card.Body>
      </Card.Root>

      <AutomationRuleBuilderDialog
        open={builderOpen}
        onOpenChange={setBuilderOpen}
        locks={[lock]}
        defaultLockId={lock.id}
      />
    </>
  );
}
