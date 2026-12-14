import { useEffect, useMemo, useRef, useState } from 'react';
import { Link as RouterLink } from 'react-router-dom';
import {
  AlertCircle,
  AlertTriangle,
  ChevronRight,
  Clock,
  Lock,
  Plus,
  Search,
  X,
} from 'lucide-react';
import { Box, Center, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import {
  Alert,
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
  Spinner,
  Text,
} from '@/components/ui';
import { useAuth } from '@/context/AuthContext';
import {
  subscribeToLocks,
  toggleLockStatus,
} from '@/services/lockService';
import { formatRelativeTime, isLowBattery } from '@/lib/validation';
import { StatusBadge } from '@/components/StatusBadge';
import { BatteryIndicator } from '@/components/BatteryIndicator';
import { LockToggleButton } from '@/components/LockToggleButton';
import { AddLockModal } from '@/components/AddLockModal';
import type { SmartLock } from '@/types/lock';

export function LockListPage() {
  const { user } = useAuth();
  const [locks, setLocks] = useState<SmartLock[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [actionError, setActionError] = useState<string | null>(null);
  const [searchQuery, setSearchQuery] = useState('');
  const [togglingIds, setTogglingIds] = useState<Set<string>>(() => new Set());
  const togglingRef = useRef<Set<string>>(new Set());
  const [isAddModalOpen, setIsAddModalOpen] = useState(false);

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
    if (!q) return locks;
    return locks.filter(
      (lock) =>
        lock.name.toLowerCase().includes(q) ||
        lock.serial.toLowerCase().includes(q),
    );
  }, [locks, searchQuery]);

  const stats = useMemo(() => {
    const lockedCount = locks.filter((l) => l.status === 'locked').length;
    const lowBatteryLocks = locks.filter((l) => isLowBattery(l.battery));
    return {
      total: locks.length,
      locked: lockedCount,
      unlocked: locks.length - lockedCount,
      lowBatteryCount: lowBatteryLocks.length,
      lowBatteryNames: lowBatteryLocks.map((l) => l.name),
    };
  }, [locks]);

  const handleToggleLock = async (lock: SmartLock) => {
    if (!user || togglingRef.current.has(lock.id)) return;

    togglingRef.current.add(lock.id);
    setTogglingIds(new Set(togglingRef.current));
    setActionError(null);

    try {
      await toggleLockStatus(lock.id, lock.status, user.uid);
    } catch (err) {
      const msg =
        err instanceof Error ? err.message : 'Failed to update lock status.';
      setActionError(`Could not update "${lock.name}": ${msg}`);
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
            Smart Locks
          </Heading>
          <Text fontSize="sm" color="fg.muted">
            Monitor battery health and lock or unlock devices in real time.
          </Text>
        </Stack>

        <Button
          variant="solid"
          size="md"
          colorPalette="indigo"
          onClick={() => setIsAddModalOpen(true)}
        >
          <Icon size="sm">
            <Plus />
          </Icon>
          Add Lock
        </Button>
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

      {/* Park UI InputGroup search bar */}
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
          size="lg"
          bg="gray.surface.bg"
          value={searchQuery}
          onChange={(e) => setSearchQuery(e.target.value)}
          placeholder="Search locks by name or serial (e.g., Warehouse or LK000123)..."
          aria-label="Search locks by name or serial"
        />
      </InputGroup>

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
                  Add your first padlock or run the seed script to populate sample
                  locks.
                </Text>
                <Button
                  variant="solid"
                  colorPalette="indigo"
                  mt="1"
                  onClick={() => setIsAddModalOpen(true)}
                >
                  <Icon size="sm">
                    <Plus />
                  </Icon>
                  Add Lock
                </Button>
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
                  No locks match &ldquo;{searchQuery}&rdquo;
                </Heading>
                <Text fontSize="sm" color="fg.muted">
                  Try searching by a different name or serial number.
                </Text>
                <Button
                  variant="outline"
                  colorPalette="gray"
                  size="sm"
                  mt="1"
                  onClick={() => setSearchQuery('')}
                >
                  Clear search
                </Button>
              </Stack>
            </Center>
          </Card.Body>
        </Card.Root>
      ) : (
        <Grid columns={{ base: 1, md: 2, lg: 3 }} gap="4">
          {filteredLocks.map((lock) => {
            const low = isLowBattery(lock.battery);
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
                      <Box>
                        <Code size="sm" variant="subtle">
                          {lock.serial}
                        </Code>
                      </Box>
                    </Stack>
                    <StatusBadge status={lock.status} />
                  </Flex>
                </Card.Header>

                <Card.Body pb="4" gap="3.5">
                  <BatteryIndicator battery={lock.battery} />
                  <HStack gap="1.5" color="fg.muted">
                    <Icon size="xs">
                      <Clock />
                    </Icon>
                    <Text fontSize="xs" color="fg.muted">
                      Updated {formatRelativeTime(lock.updatedAt)}
                    </Text>
                  </HStack>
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
                      onToggle={() => handleToggleLock(lock)}
                      fullWidth
                    />
                  </Box>
                  <Button variant="outline" colorPalette="gray" asChild>
                    <RouterLink to={`/locks/${lock.id}`}>
                      Details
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
        open={isAddModalOpen}
        onClose={() => setIsAddModalOpen(false)}
      />
    </Stack>
  );
}
