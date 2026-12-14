import { useEffect, useMemo, useState, type ReactNode } from 'react';
import { Link as RouterLink, useLocation } from 'react-router-dom';
import {
  Bell,
  Lock,
  LogOut,
  Moon,
  ShieldCheck,
  Sun,
  UserCog,
  Workflow,
} from 'lucide-react';
import { Box, Container, Flex, HStack } from 'styled-system/jsx';
import {
  Badge,
  Button,
  Heading,
  Icon,
  IconButton,
  Text,
} from '@/components/ui';
import { useAuth } from '@/context/AuthContext';
import { useTheme } from '@/context/ThemeContext';
import {
  buildPadlockAlerts,
  loadAlertPreferences,
  loadReadAlertIds,
  type AlertPreferences,
} from '@/lib/alerts';
import { useEmulator } from '@/lib/firebase';
import { subscribeToLocks } from '@/services/lockService';
import type { SmartLock } from '@/types/lock';

export function Layout({ children }: { children: ReactNode }) {
  const { user, logout } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const location = useLocation();

  const [locks, setLocks] = useState<SmartLock[]>([]);
  const [prefs, setPrefs] = useState<AlertPreferences>(() =>
    loadAlertPreferences(),
  );
  const [readIds, setReadIds] = useState<Set<string>>(() =>
    loadReadAlertIds(),
  );

  useEffect(() => {
    const onPrefsChange = () => setPrefs(loadAlertPreferences());
    const onReadChange = () => setReadIds(loadReadAlertIds());
    window.addEventListener('smart-lock:alert-prefs-changed', onPrefsChange);
    window.addEventListener('smart-lock:alert-read-changed', onReadChange);
    return () => {
      window.removeEventListener(
        'smart-lock:alert-prefs-changed',
        onPrefsChange,
      );
      window.removeEventListener('smart-lock:alert-read-changed', onReadChange);
    };
  }, []);

  useEffect(() => {
    if (!user) return;
    return subscribeToLocks(
      (next) => setLocks(next),
      () => {},
    );
  }, [user]);

  const alertSummary = useMemo(() => {
    const alerts = buildPadlockAlerts(locks, prefs);
    const unread = alerts.filter((a) => !readIds.has(a.id));
    return {
      unread: unread.length,
      criticalUnread: unread.filter((a) => a.severity === 'critical').length,
    };
  }, [locks, prefs, readIds]);

  const activeAutomationsCount = useMemo(
    () =>
      locks.reduce(
        (acc, l) => acc + l.automations.filter((r) => r.enabled).length,
        0,
      ),
    [locks],
  );

  const isLocksRoute =
    location.pathname === '/' || location.pathname.startsWith('/locks');
  const isAutomationsRoute = location.pathname.startsWith('/automations');
  const isAlertsRoute = location.pathname.startsWith('/alerts');
  const isAccountRoute = location.pathname.startsWith('/account');

  return (
    <Box minH="100vh" bg="gray.2" color="fg.default">
      <Box
        as="header"
        position="sticky"
        top="0"
        zIndex="sticky"
        borderBottomWidth="1px"
        borderColor="border"
        bg="gray.surface.bg"
        backdropFilter="blur(12px)"
      >
        <Container maxW="6xl" px={{ base: '4', sm: '6' }} py="3">
          <Flex align="center" justify="space-between" gap="4">
            <HStack gap="5">
              <RouterLink to="/" style={{ textDecoration: 'none' }}>
                <HStack gap="2.5">
                  <Flex
                    h="9"
                    w="9"
                    align="center"
                    justify="center"
                    borderRadius="l3"
                    bg="indigo.solid.bg"
                    color="indigo.solid.fg"
                    boxShadow="xs"
                  >
                    <Icon size="md">
                      <ShieldCheck />
                    </Icon>
                  </Flex>
                  <Box>
                    <HStack gap="2">
                      <Heading as="span" textStyle="md" color="fg.default">
                        Lock Manager
                      </Heading>
                      {useEmulator && (
                        <Badge
                          variant="subtle"
                          size="sm"
                          colorPalette="indigo"
                          textTransform="uppercase"
                        >
                          Emulator
                        </Badge>
                      )}
                    </HStack>
                    <Text
                      fontSize="xs"
                      color="fg.muted"
                      display={{ base: 'none', md: 'block' }}
                    >
                      Smart Padlock Console
                    </Text>
                  </Box>
                </HStack>
              </RouterLink>

              <HStack gap="1">
                <Button
                  size="sm"
                  variant={isLocksRoute ? 'subtle' : 'plain'}
                  colorPalette={isLocksRoute ? 'indigo' : 'gray'}
                  asChild
                >
                  <RouterLink to="/">
                    <Icon size="xs">
                      <Lock />
                    </Icon>
                    <Box as="span" display={{ base: 'none', sm: 'inline' }}>
                      Padlocks
                    </Box>
                  </RouterLink>
                </Button>

                <Button
                  size="sm"
                  variant={isAutomationsRoute ? 'subtle' : 'plain'}
                  colorPalette={isAutomationsRoute ? 'indigo' : 'gray'}
                  asChild
                >
                  <RouterLink to="/automations">
                    <Icon size="xs">
                      <Workflow />
                    </Icon>
                    <Box as="span" display={{ base: 'none', sm: 'inline' }}>
                      Automations
                    </Box>
                    {activeAutomationsCount > 0 && (
                      <Badge size="sm" variant="subtle" colorPalette="indigo">
                        {activeAutomationsCount}
                      </Badge>
                    )}
                  </RouterLink>
                </Button>

                <Button
                  size="sm"
                  variant={isAlertsRoute ? 'subtle' : 'plain'}
                  colorPalette={isAlertsRoute ? 'indigo' : 'gray'}
                  asChild
                >
                  <RouterLink to="/alerts">
                    <Icon size="xs">
                      <Bell />
                    </Icon>
                    <Box as="span" display={{ base: 'none', sm: 'inline' }}>
                      Notifications
                    </Box>
                    {alertSummary.unread > 0 && (
                      <Badge
                        size="sm"
                        variant="solid"
                        colorPalette={
                          alertSummary.criticalUnread > 0 ? 'red' : 'indigo'
                        }
                      >
                        {alertSummary.unread}
                      </Badge>
                    )}
                  </RouterLink>
                </Button>

                <Button
                  size="sm"
                  variant={isAccountRoute ? 'subtle' : 'plain'}
                  colorPalette={isAccountRoute ? 'indigo' : 'gray'}
                  asChild
                >
                  <RouterLink to="/account">
                    <Icon size="xs">
                      <UserCog />
                    </Icon>
                    <Box as="span" display={{ base: 'none', sm: 'inline' }}>
                      Account
                    </Box>
                  </RouterLink>
                </Button>
              </HStack>
            </HStack>

            <HStack gap="2">
              {(user?.displayName || user?.email) && (
                <Badge
                  variant="surface"
                  size="md"
                  colorPalette="gray"
                  display={{ base: 'none', lg: 'inline-flex' }}
                >
                  {user.displayName || user.email}
                </Badge>
              )}

              <IconButton
                variant="outline"
                size="sm"
                colorPalette="gray"
                onClick={toggleTheme}
                aria-label={`Switch to ${theme === 'dark' ? 'light' : 'dark'} mode`}
              >
                <Icon size="sm">
                  {theme === 'dark' ? <Sun /> : <Moon />}
                </Icon>
              </IconButton>

              <Button
                variant="outline"
                size="sm"
                colorPalette="gray"
                onClick={() => logout()}
              >
                <Icon size="sm">
                  <LogOut />
                </Icon>
                <Box as="span" display={{ base: 'none', md: 'inline' }}>
                  Sign Out
                </Box>
              </Button>
            </HStack>
          </Flex>
        </Container>
      </Box>

      <Container as="main" maxW="6xl" px={{ base: '4', sm: '6' }} py="6">
        {children}
      </Container>
    </Box>
  );
}
