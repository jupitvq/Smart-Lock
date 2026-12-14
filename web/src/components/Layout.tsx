import type { ReactNode } from 'react';
import { Link as RouterLink } from 'react-router-dom';
import { LogOut, Moon, ShieldCheck, Sun } from 'lucide-react';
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
import { useEmulator } from '@/lib/firebase';

export function Layout({ children }: { children: ReactNode }) {
  const { user, logout } = useAuth();
  const { theme, toggleTheme } = useTheme();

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
            <RouterLink to="/" style={{ textDecoration: 'none' }}>
              <HStack gap="3">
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
                    display={{ base: 'none', sm: 'block' }}
                  >
                    Smart Padlock Control Console
                  </Text>
                </Box>
              </HStack>
            </RouterLink>

            <HStack gap="2.5">
              {user?.email && (
                <Badge
                  variant="surface"
                  size="md"
                  colorPalette="gray"
                  display={{ base: 'none', md: 'inline-flex' }}
                >
                  {user.email}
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
                <Box as="span" display={{ base: 'none', sm: 'inline' }}>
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
