import { useEffect, useRef, useState } from 'react';
import { Link as RouterLink, useParams } from 'react-router-dom';
import {
  Activity,
  AlertCircle,
  AlertTriangle,
  ArrowLeft,
  Clock,
  Lock,
  LockOpen,
  User,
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
  Spinner,
  Text,
} from '@/components/ui';
import { useAuth } from '@/context/AuthContext';
import {
  subscribeToLock,
  subscribeToLockActivities,
  toggleLockStatus,
} from '@/services/lockService';
import {
  formatRelativeTime,
  formatTimestamp,
  isLowBattery,
} from '@/lib/validation';
import { StatusBadge } from '@/components/StatusBadge';
import { BatteryIndicator } from '@/components/BatteryIndicator';
import { LockToggleButton } from '@/components/LockToggleButton';
import type { LockActivity, SmartLock } from '@/types/lock';

const RECENT_ACTIVITY_LIMIT = 10;

export function LockDetailPage() {
  const { lockId } = useParams<{ lockId: string }>();
  const { user } = useAuth();

  const [lock, setLock] = useState<SmartLock | null>(null);
  const [lockLoading, setLockLoading] = useState(true);
  const [lockError, setLockError] = useState<string | null>(null);

  const [activities, setActivities] = useState<LockActivity[]>([]);
  const [activitiesLoading, setActivitiesLoading] = useState(true);
  const [activitiesError, setActivitiesError] = useState<string | null>(null);

  const [toggling, setToggling] = useState(false);
  const togglingRef = useRef(false);
  const [actionError, setActionError] = useState<string | null>(null);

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

  const handleToggle = async () => {
    if (!lock || !user || togglingRef.current) return;

    togglingRef.current = true;
    setToggling(true);
    setActionError(null);
    try {
      await toggleLockStatus(lock.id, lock.status, user.uid);
    } catch (err) {
      setActionError(
        err instanceof Error ? err.message : 'Failed to toggle lock status.',
      );
    } finally {
      togglingRef.current = false;
      setToggling(false);
    }
  };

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
      ) : !lock ? (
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
                  </HStack>

                  <HStack gap="2">
                    <Text fontSize="sm" color="fg.muted">
                      Serial:
                    </Text>
                    <Code size="sm" variant="subtle">
                      {lock.serial}
                    </Code>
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

                <Box w={{ base: 'full', sm: '44' }}>
                  <LockToggleButton
                    status={lock.status}
                    loading={toggling}
                    onToggle={handleToggle}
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

                {isLowBattery(lock.battery) && (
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
