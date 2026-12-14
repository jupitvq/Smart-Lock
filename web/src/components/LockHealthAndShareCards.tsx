import { useState, type FormEvent } from 'react';
import {
  Activity,
  Copy,
  Cpu,
  UserPlus,
  Users,
  X,
} from 'lucide-react';
import { Box, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import {
  Badge,
  Button,
  Card,
  Field,
  Icon,
  IconButton,
  Input,
  Text,
  toaster,
} from '@/components/ui';
import { getHardwareComponents, resolveLockModel } from '@/lib/lockModels';
import { updateLockConfig } from '@/services/lockService';
import type {
  SharedAccessEntry,
  SharedAccessRole,
  SmartLock,
} from '@/types/lock';

const DURATION_OPTIONS = ['24 hours', '7 days', '30 days', 'Permanent'] as const;
const ROLE_OPTIONS: ReadonlyArray<{ value: SharedAccessRole; label: string }> = [
  { value: 'operator', label: 'Operator' },
  { value: 'guest', label: 'Guest' },
  { value: 'admin', label: 'Admin' },
];

export function LockHealthAndShareCards({ lock }: { lock: SmartLock }) {
  const spec = resolveLockModel(lock.model);
  const components = getHardwareComponents(lock);

  const [email, setEmail] = useState('');
  const [name, setName] = useState('');
  const [role, setRole] = useState<SharedAccessRole>('operator');
  const [expiresLabel, setExpiresLabel] = useState<string>('7 days');
  const [emailError, setEmailError] = useState<string | null>(null);
  const [savingShare, setSavingShare] = useState(false);
  const [revokingId, setRevokingId] = useState<string | null>(null);

  const healthyCount = components.filter((c) => c.level === 'healthy').length;

  const badgePaletteForHealth = (level: 'healthy' | 'warning' | 'critical') => {
    if (level === 'critical') return 'red' as const;
    if (level === 'warning') return 'amber' as const;
    return 'green' as const;
  };

  const rolePalette = (r: SharedAccessRole) => {
    if (r === 'admin') return 'indigo' as const;
    if (r === 'guest') return 'amber' as const;
    return 'blue' as const;
  };

  const handleGrantAccess = async (e: FormEvent) => {
    e.preventDefault();
    const trimmedEmail = email.trim().toLowerCase();
    if (!trimmedEmail || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(trimmedEmail)) {
      setEmailError('Enter a valid email address.');
      return;
    }
    if (lock.sharedUsers.some((u) => u.email.toLowerCase() === trimmedEmail)) {
      setEmailError('This email already has access to this padlock.');
      return;
    }

    setEmailError(null);
    setSavingShare(true);
    try {
      const displayName =
        name.trim() ||
        trimmedEmail
          .split('@')[0]
          .replace(/[._-]+/g, ' ')
          .replace(/\b\w/g, (c) => c.toUpperCase());

      const nextEntry: SharedAccessEntry = {
        id: `share-${Date.now()}`,
        name: displayName,
        email: trimmedEmail,
        role,
        expiresLabel,
        grantedAt: new Date().toISOString(),
      };

      await updateLockConfig(lock.id, {
        sharedUsers: [...lock.sharedUsers, nextEntry],
      });

      setEmail('');
      setName('');
      toaster.create({
        type: 'success',
        title: `Shared access with ${displayName}`,
        description: `${trimmedEmail} granted ${role} access (${expiresLabel}) · synced across devices.`,
        closable: true,
      });
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Could not share access',
        description:
          err instanceof Error ? err.message : 'Unable to update shared users.',
        closable: true,
      });
    } finally {
      setSavingShare(false);
    }
  };

  const handleRevoke = async (entry: SharedAccessEntry) => {
    if (revokingId) return;
    setRevokingId(entry.id);
    try {
      const next = lock.sharedUsers.filter((u) => u.id !== entry.id);
      await updateLockConfig(lock.id, { sharedUsers: next });
      toaster.create({
        type: 'info',
        title: 'Access revoked',
        description: `Removed ${entry.name} (${entry.email}) from "${lock.name}".`,
        closable: true,
      });
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Revoke failed',
        description:
          err instanceof Error ? err.message : 'Unable to revoke access.',
        closable: true,
      });
    } finally {
      setRevokingId(null);
    }
  };

  const handleCopyInvite = () => {
    const inviteText = `Smart Padlock Invite — ${lock.name} (${lock.serial}) · Model: ${spec.name} · Zone: ${lock.zone}`;
    navigator.clipboard?.writeText(inviteText);
    toaster.create({
      type: 'info',
      title: 'Invite summary copied',
      description: `Share "${lock.name}" (${lock.serial}) invite details with a teammate.`,
      closable: true,
    });
  };

  return (
    <Grid columns={{ base: 1, lg: 2 }} gap="5">
      {/* 1. MODEL-SPECIFIC HARDWARE COMPONENT HEALTH */}
      <Card.Root variant="outline">
        <Card.Header pb="4">
          <Flex align="center" justify="space-between" gap="3" flexWrap="wrap">
            <Stack gap="1">
              <HStack gap="2">
                <Icon size="md" color="indigo.11">
                  <Activity />
                </Icon>
                <Card.Title>Hardware Component Health</Card.Title>
              </HStack>
              <Card.Description>
                Live subsystem telemetry for {spec.name}
              </Card.Description>
            </Stack>
            <Badge
              size="sm"
              variant="subtle"
              colorPalette={
                healthyCount === components.length ? 'green' : 'amber'
              }
            >
              <Icon size="xs">
                <Cpu />
              </Icon>
              {healthyCount}/{components.length} Healthy
            </Badge>
          </Flex>
        </Card.Header>

        <Card.Body pt="0">
          <Grid columns={{ base: 1, sm: 2 }} gap="2.5">
            {components.map((comp) => (
              <Box
                key={comp.id}
                p="3"
                borderRadius="l2"
                bg="gray.subtle.bg"
                borderWidth="1px"
                borderColor={
                  comp.level === 'critical' ? 'red.6' : 'border'
                }
              >
                <Flex
                  align="center"
                  justify="space-between"
                  gap="2"
                  mb="1"
                >
                  <Text fontSize="xs" fontWeight="semibold" truncate>
                    {comp.name}
                  </Text>
                  <Badge
                    size="sm"
                    variant="subtle"
                    colorPalette={badgePaletteForHealth(comp.level)}
                    flexShrink="0"
                  >
                    {comp.statusLabel}
                  </Badge>
                </Flex>
                <Text fontSize="xs" color="fg.muted">
                  {comp.metric}
                </Text>
              </Box>
            ))}
          </Grid>
        </Card.Body>
      </Card.Root>

      {/* 2. SHARED ACCESS MANAGEMENT */}
      <Card.Root variant="outline">
        <Card.Header pb="4">
          <Flex align="center" justify="space-between" gap="3" flexWrap="wrap">
            <Stack gap="1">
              <HStack gap="2">
                <Icon size="md" color="indigo.11">
                  <Users />
                </Icon>
                <Card.Title>Shared Access</Card.Title>
              </HStack>
              <Card.Description>
                Grant temporary or permanent padlock access to teammates or
                couriers
              </Card.Description>
            </Stack>
            <HStack gap="2">
              <Badge size="sm" variant="subtle" colorPalette="gray">
                {lock.sharedUsers.length}{' '}
                {lock.sharedUsers.length === 1 ? 'person' : 'people'}
              </Badge>
              <Button
                type="button"
                size="2xs"
                variant="outline"
                colorPalette="gray"
                onClick={handleCopyInvite}
              >
                <Icon size="xs">
                  <Copy />
                </Icon>
                Copy Invite
              </Button>
            </HStack>
          </Flex>
        </Card.Header>

        <Card.Body pt="0" gap="4">
          <form onSubmit={handleGrantAccess}>
            <Stack gap="3">
              <Grid columns={{ base: 1, sm: 2 }} gap="2.5">
                <Field.Root invalid={Boolean(emailError)}>
                  <Field.Label>Recipient Email</Field.Label>
                  <Input
                    type="email"
                    value={email}
                    onChange={(e) => {
                      setEmail(e.target.value);
                      if (emailError) setEmailError(null);
                    }}
                    placeholder="teammate@company.com"
                    disabled={savingShare}
                  />
                  {emailError && (
                    <Field.ErrorText>{emailError}</Field.ErrorText>
                  )}
                </Field.Root>

                <Field.Root>
                  <Field.Label>Name (Optional)</Field.Label>
                  <Input
                    value={name}
                    onChange={(e) => setName(e.target.value)}
                    placeholder="e.g., Alex Technician"
                    maxLength={50}
                    disabled={savingShare}
                  />
                </Field.Root>
              </Grid>

              <Flex
                align="center"
                justify="space-between"
                gap="2"
                flexWrap="wrap"
              >
                <HStack gap="1.5" flexWrap="wrap">
                  {ROLE_OPTIONS.map((opt) => (
                    <Button
                      key={opt.value}
                      type="button"
                      size="2xs"
                      variant={role === opt.value ? 'solid' : 'outline'}
                      colorPalette={role === opt.value ? 'indigo' : 'gray'}
                      disabled={savingShare}
                      onClick={() => setRole(opt.value)}
                    >
                      {opt.label}
                    </Button>
                  ))}
                </HStack>

                <HStack gap="1.5" flexWrap="wrap">
                  {DURATION_OPTIONS.map((dur) => (
                    <Button
                      key={dur}
                      type="button"
                      size="2xs"
                      variant={expiresLabel === dur ? 'subtle' : 'plain'}
                      colorPalette={expiresLabel === dur ? 'indigo' : 'gray'}
                      disabled={savingShare}
                      onClick={() => setExpiresLabel(dur)}
                    >
                      {dur}
                    </Button>
                  ))}
                </HStack>
              </Flex>

              <Flex justify="flex-end">
                <Button
                  type="submit"
                  size="sm"
                  colorPalette="indigo"
                  loading={savingShare}
                  loadingText="Sharing..."
                  disabled={savingShare || !email.trim()}
                >
                  <Icon size="xs">
                    <UserPlus />
                  </Icon>
                  Share Access
                </Button>
              </Flex>
            </Stack>
          </form>

          {lock.sharedUsers.length === 0 ? (
            <Box
              p="4"
              borderRadius="l2"
              borderWidth="1px"
              borderStyle="dashed"
              borderColor="border"
              textAlign="center"
            >
              <Text fontSize="xs" color="fg.muted">
                Only you currently have access to this padlock.
              </Text>
            </Box>
          ) : (
            <Stack gap="0" divideY="1px" divideColor="border">
              {lock.sharedUsers.map((entry) => (
                <Flex
                  key={entry.id}
                  align="center"
                  justify="space-between"
                  gap="3"
                  py="2.5"
                >
                  <Stack gap="0.5" minW="0" flex="1">
                    <HStack gap="2" flexWrap="wrap">
                      <Text fontSize="xs" fontWeight="semibold" truncate>
                        {entry.name}
                      </Text>
                      <Badge
                        size="sm"
                        variant="subtle"
                        colorPalette={rolePalette(entry.role)}
                        textTransform="capitalize"
                      >
                        {entry.role}
                      </Badge>
                      <Text fontSize="xs" color="fg.subtle">
                        · {entry.expiresLabel}
                      </Text>
                    </HStack>
                    <Text fontSize="xs" color="fg.muted" truncate>
                      {entry.email}
                    </Text>
                  </Stack>

                  <IconButton
                    type="button"
                    size="xs"
                    variant="plain"
                    colorPalette="red"
                    aria-label={`Revoke ${entry.name}`}
                    disabled={revokingId === entry.id}
                    onClick={() => handleRevoke(entry)}
                  >
                    <Icon size="xs">
                      <X />
                    </Icon>
                  </IconButton>
                </Flex>
              ))}
            </Stack>
          )}
        </Card.Body>
      </Card.Root>
    </Grid>
  );
}
