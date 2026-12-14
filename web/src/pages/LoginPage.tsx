import { useState, type FormEvent } from 'react';
import { Navigate } from 'react-router-dom';
import {
  AlertCircle,
  Lock,
  Moon,
  ShieldCheck,
  Sun,
} from 'lucide-react';
import { FirebaseError } from 'firebase/app';
import { Box, Center, Flex, HStack, Stack } from 'styled-system/jsx';
import {
  Alert,
  Button,
  Card,
  Code,
  Field,
  Heading,
  Icon,
  IconButton,
  Input,
  Text,
} from '@/components/ui';
import { useAuth } from '@/context/AuthContext';
import { useTheme } from '@/context/ThemeContext';
import { useEmulator } from '@/lib/firebase';

function mapAuthError(err: unknown): string {
  if (err instanceof FirebaseError) {
    switch (err.code) {
      case 'auth/invalid-credential':
      case 'auth/wrong-password':
      case 'auth/user-not-found':
        return 'Invalid email or password. Please check your credentials.';
      case 'auth/invalid-email':
        return 'Please enter a valid email address.';
      case 'auth/too-many-requests':
        return 'Too many failed attempts. Please wait a moment and try again.';
      case 'auth/network-request-failed':
        return 'Network error. Make sure your internet connection or Firebase Emulator is running.';
      default:
        return err.message;
    }
  }
  return err instanceof Error ? err.message : 'Sign-in failed. Please try again.';
}

export function LoginPage() {
  const { user, loading, login } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  if (!loading && user) {
    return <Navigate to="/" replace />;
  }

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    if (submitting) return;

    if (!email.trim() || !password) {
      setError('Please enter both your email and password.');
      return;
    }

    setSubmitting(true);
    setError(null);
    try {
      await login(email, password);
    } catch (err) {
      setError(mapAuthError(err));
    } finally {
      setSubmitting(false);
    }
  };

  const fillDemoCredentials = () => {
    setEmail('test@example.com');
    setPassword('password');
    setError(null);
  };

  return (
    <Center minH="100vh" bg="gray.2" px="4" py="12" position="relative">
      <Box position="absolute" top="4" right="4">
        <IconButton
          variant="outline"
          size="sm"
          colorPalette="gray"
          bg="gray.surface.bg"
          onClick={toggleTheme}
          aria-label={`Switch to ${theme === 'dark' ? 'light' : 'dark'} mode`}
        >
          <Icon size="sm">{theme === 'dark' ? <Sun /> : <Moon />}</Icon>
        </IconButton>
      </Box>

      <Card.Root variant="elevated" w="full" maxW="md">
        <Card.Header alignItems="center" textAlign="center" pb="2">
          <Flex
            h="12"
            w="12"
            mb="2"
            align="center"
            justify="center"
            borderRadius="l3"
            bg="indigo.solid.bg"
            color="indigo.solid.fg"
            boxShadow="sm"
          >
            <Icon size="lg">
              <ShieldCheck />
            </Icon>
          </Flex>
          <Card.Title>
            <Heading as="h1" textStyle="2xl">
              Lock Manager
            </Heading>
          </Card.Title>
          <Card.Description>
            Sign in to monitor and control your smart padlocks
          </Card.Description>
        </Card.Header>

        <Card.Body pt="4">
          <Stack gap="5">
            {error && (
              <Alert.Root status="error" variant="surface">
                <Alert.Indicator>
                  <AlertCircle />
                </Alert.Indicator>
                <Alert.Content>
                  <Alert.Description>{error}</Alert.Description>
                </Alert.Content>
              </Alert.Root>
            )}

            <form onSubmit={handleSubmit} noValidate>
              <Stack gap="4">
                <Field.Root required>
                  <Field.Label>Email</Field.Label>
                  <Input
                    id="email"
                    type="email"
                    autoComplete="email"
                    placeholder="test@example.com"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    disabled={submitting}
                  />
                </Field.Root>

                <Field.Root required>
                  <Field.Label>Password</Field.Label>
                  <Input
                    id="password"
                    type="password"
                    autoComplete="current-password"
                    placeholder="••••••••"
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    disabled={submitting}
                  />
                </Field.Root>

                <Button
                  type="submit"
                  variant="solid"
                  size="lg"
                  colorPalette="indigo"
                  w="full"
                  mt="1"
                  loading={submitting}
                  loadingText="Signing in..."
                >
                  <Icon size="sm">
                    <Lock />
                  </Icon>
                  Sign In
                </Button>
              </Stack>
            </form>

            {useEmulator && (
              <Card.Root variant="subtle">
                <Card.Body p="3.5">
                  <HStack justify="space-between" alignItems="center" gap="3">
                    <Stack gap="1">
                      <Text fontSize="xs" fontWeight="semibold">
                        Local Emulator Account
                      </Text>
                      <Code size="sm" variant="outline">
                        test@example.com / password
                      </Code>
                    </Stack>
                    <Button
                      type="button"
                      variant="subtle"
                      size="sm"
                      colorPalette="indigo"
                      onClick={fillDemoCredentials}
                      disabled={submitting}
                    >
                      Autofill
                    </Button>
                  </HStack>
                </Card.Body>
              </Card.Root>
            )}
          </Stack>
        </Card.Body>
      </Card.Root>
    </Center>
  );
}
