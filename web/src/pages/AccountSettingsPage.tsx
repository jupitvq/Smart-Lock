import { useEffect, useState, type FormEvent } from 'react';
import {
  Bell,
  Copy,
  KeyRound,
  LogOut,
  Moon,
  Save,
  ShieldCheck,
  Sun,
  UserCog,
} from 'lucide-react';
import { Box, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import {
  Badge,
  Button,
  Card,
  Code,
  Field,
  Heading,
  Icon,
  Input,
  Switch,
  Text,
  toaster,
} from '@/components/ui';
import { useAuth } from '@/context/AuthContext';
import { useTheme } from '@/context/ThemeContext';
import {
  loadAlertPreferences,
  saveAlertPreferences,
  type AlertPreferences,
} from '@/lib/alerts';
import { useEmulator } from '@/lib/firebase';

export function AccountSettingsPage() {
  const { user, logout, updateDisplayName, changePassword } = useAuth();
  const { theme, toggleTheme } = useTheme();

  const [displayName, setDisplayName] = useState(user?.displayName || '');
  const [savingProfile, setSavingProfile] = useState(false);

  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [passwordError, setPasswordError] = useState<string | null>(null);
  const [savingPassword, setSavingPassword] = useState(false);

  const [prefs, setPrefs] = useState<AlertPreferences>(() =>
    loadAlertPreferences(),
  );

  useEffect(() => {
    setDisplayName(user?.displayName || '');
  }, [user?.displayName]);

  const handleSaveProfile = async (e: FormEvent) => {
    e.preventDefault();
    const trimmed = displayName.trim();
    if (!trimmed) {
      toaster.create({
        type: 'warning',
        title: 'Display name required',
        description: 'Enter a valid operator name before saving.',
        closable: true,
      });
      return;
    }

    setSavingProfile(true);
    try {
      await updateDisplayName(trimmed);
      toaster.create({
        type: 'success',
        title: 'Profile updated',
        description: `Signed in as "${trimmed}".`,
        closable: true,
      });
    } catch (err) {
      toaster.create({
        type: 'error',
        title: 'Could not update profile',
        description:
          err instanceof Error ? err.message : 'Unable to save display name.',
        closable: true,
      });
    } finally {
      setSavingProfile(false);
    }
  };

  const handleChangePassword = async (e: FormEvent) => {
    e.preventDefault();
    setPasswordError(null);

    if (!currentPassword) {
      setPasswordError('Enter your current password.');
      return;
    }
    if (newPassword.length < 6) {
      setPasswordError('New password must be at least 6 characters.');
      return;
    }
    if (newPassword !== confirmPassword) {
      setPasswordError('New passwords do not match.');
      return;
    }

    setSavingPassword(true);
    try {
      await changePassword(currentPassword, newPassword);
      setCurrentPassword('');
      setNewPassword('');
      setConfirmPassword('');
      toaster.create({
        type: 'success',
        title: 'Password updated',
        description: 'Your Firebase Auth password has been changed.',
        closable: true,
      });
    } catch (err) {
      const msg =
        err instanceof Error ? err.message : 'Failed to change password.';
      setPasswordError(
        msg.includes('wrong-password') || msg.includes('invalid-credential')
          ? 'Current password is incorrect.'
          : msg,
      );
    } finally {
      setSavingPassword(false);
    }
  };

  const togglePref = (key: keyof AlertPreferences, checked: boolean) => {
    const next = { ...prefs, [key]: checked };
    setPrefs(next);
    saveAlertPreferences(next);
  };

  const copyUid = () => {
    if (!user?.uid) return;
    navigator.clipboard?.writeText(user.uid);
    toaster.create({
      type: 'info',
      title: 'UID copied',
      description: user.uid,
      closable: true,
    });
  };

  const initials = (user?.displayName || user?.email || 'OP')
    .slice(0, 2)
    .toUpperCase();

  return (
    <Stack gap="6">
      <Stack gap="1">
        <Heading as="h1" textStyle="2xl">
          Account Settings
        </Heading>
        <Text fontSize="sm" color="fg.muted">
          Manage your operator profile, password, appearance &amp; alert
          notification preferences.
        </Text>
      </Stack>

      {/* Account Header Summary */}
      <Card.Root variant="outline">
        <Card.Body p="5">
          <Flex
            direction={{ base: 'column', sm: 'row' }}
            align={{ base: 'flex-start', sm: 'center' }}
            justify="space-between"
            gap="4"
          >
            <HStack gap="3.5">
              <Flex
                h="12"
                w="12"
                align="center"
                justify="center"
                borderRadius="full"
                bg="indigo.solid.bg"
                color="indigo.solid.fg"
                fontWeight="bold"
                fontSize="md"
              >
                {initials}
              </Flex>
              <Stack gap="0.5">
                <HStack gap="2" flexWrap="wrap">
                  <Text fontSize="md" fontWeight="semibold">
                    {user?.displayName || 'Padlock Operator'}
                  </Text>
                  <Badge
                    size="sm"
                    variant="subtle"
                    colorPalette={useEmulator ? 'indigo' : 'green'}
                  >
                    <Icon size="xs">
                      <ShieldCheck />
                    </Icon>
                    {useEmulator ? 'Firebase Emulator' : 'Firebase Auth'}
                  </Badge>
                </HStack>
                <Text fontSize="sm" color="fg.muted">
                  {user?.email}
                </Text>
                {user?.uid && (
                  <HStack gap="1.5" mt="0.5">
                    <Text fontSize="xs" color="fg.subtle">
                      UID:
                    </Text>
                    <Code size="sm" variant="subtle">
                      {user.uid}
                    </Code>
                    <Button
                      size="2xs"
                      variant="plain"
                      colorPalette="gray"
                      onClick={copyUid}
                    >
                      <Icon size="xs">
                        <Copy />
                      </Icon>
                    </Button>
                  </HStack>
                )}
              </Stack>
            </HStack>

            <Button
              variant="outline"
              size="sm"
              colorPalette="red"
              onClick={() => logout()}
            >
              <Icon size="xs">
                <LogOut />
              </Icon>
              Sign Out
            </Button>
          </Flex>
        </Card.Body>
      </Card.Root>

      <Grid columns={{ base: 1, lg: 2 }} gap="5">
        {/* Profile Settings */}
        <Card.Root variant="outline">
          <Card.Header pb="3">
            <HStack gap="2">
              <Icon size="md" color="indigo.11">
                <UserCog />
              </Icon>
              <Card.Title>Operator Profile</Card.Title>
            </HStack>
            <Card.Description>
              Update your display name shown across sessions
            </Card.Description>
          </Card.Header>
          <Card.Body pt="0">
            <form onSubmit={handleSaveProfile}>
              <Stack gap="3.5">
                <Field.Root>
                  <Field.Label>Display Name</Field.Label>
                  <Input
                    value={displayName}
                    onChange={(e) => setDisplayName(e.target.value)}
                    placeholder="e.g., Alex Operator"
                    maxLength={60}
                    disabled={savingProfile}
                  />
                </Field.Root>

                <Field.Root>
                  <Field.Label>Email Address</Field.Label>
                  <Input value={user?.email || ''} disabled />
                  <Field.HelperText>
                    Managed by Firebase Authentication
                  </Field.HelperText>
                </Field.Root>

                <Flex justify="flex-end" pt="1">
                  <Button
                    type="submit"
                    size="sm"
                    colorPalette="indigo"
                    loading={savingProfile}
                    loadingText="Saving..."
                    disabled={
                      savingProfile ||
                      displayName.trim() === (user?.displayName || '').trim()
                    }
                  >
                    <Icon size="xs">
                      <Save />
                    </Icon>
                    Save Profile
                  </Button>
                </Flex>
              </Stack>
            </form>
          </Card.Body>
        </Card.Root>

        {/* Change Password */}
        <Card.Root variant="outline">
          <Card.Header pb="3">
            <HStack gap="2">
              <Icon size="md" color="indigo.11">
                <KeyRound />
              </Icon>
              <Card.Title>Change Password</Card.Title>
            </HStack>
            <Card.Description>
              Re-authenticate and set a new password for this account
            </Card.Description>
          </Card.Header>
          <Card.Body pt="0">
            <form onSubmit={handleChangePassword}>
              <Stack gap="3">
                <Field.Root>
                  <Field.Label>Current Password</Field.Label>
                  <Input
                    type="password"
                    value={currentPassword}
                    onChange={(e) => {
                      setCurrentPassword(e.target.value);
                      if (passwordError) setPasswordError(null);
                    }}
                    placeholder="Enter current password"
                    disabled={savingPassword}
                  />
                </Field.Root>

                <Grid columns={{ base: 1, sm: 2 }} gap="3">
                  <Field.Root invalid={Boolean(passwordError)}>
                    <Field.Label>New Password</Field.Label>
                    <Input
                      type="password"
                      value={newPassword}
                      onChange={(e) => {
                        setNewPassword(e.target.value);
                        if (passwordError) setPasswordError(null);
                      }}
                      placeholder="Min 6 characters"
                      disabled={savingPassword}
                    />
                  </Field.Root>

                  <Field.Root invalid={Boolean(passwordError)}>
                    <Field.Label>Confirm Password</Field.Label>
                    <Input
                      type="password"
                      value={confirmPassword}
                      onChange={(e) => {
                        setConfirmPassword(e.target.value);
                        if (passwordError) setPasswordError(null);
                      }}
                      placeholder="Re-enter password"
                      disabled={savingPassword}
                    />
                  </Field.Root>
                </Grid>

                {passwordError && (
                  <Text fontSize="xs" color="red.11">
                    {passwordError}
                  </Text>
                )}

                <Flex justify="flex-end" pt="1">
                  <Button
                    type="submit"
                    size="sm"
                    variant="outline"
                    colorPalette="indigo"
                    loading={savingPassword}
                    loadingText="Updating..."
                    disabled={
                      savingPassword || !currentPassword || !newPassword
                    }
                  >
                    <Icon size="xs">
                      <KeyRound />
                    </Icon>
                    Update Password
                  </Button>
                </Flex>
              </Stack>
            </form>
          </Card.Body>
        </Card.Root>
      </Grid>

      {/* Appearance & Alert Notification Preferences */}
      <Card.Root variant="outline">
        <Card.Header pb="3">
          <HStack gap="2">
            <Icon size="md" color="indigo.11">
              <Bell />
            </Icon>
            <Card.Title>Appearance &amp; Notification Preferences</Card.Title>
          </HStack>
          <Card.Description>
            Choose which fleet alerts appear in your Alerts tab and badge
            counter
          </Card.Description>
        </Card.Header>
        <Card.Body pt="0" gap="0" divideY="1px" divideColor="border">
          <Flex align="center" justify="space-between" gap="4" py="3.5">
            <HStack gap="3">
              <Icon size="sm" color="fg.muted">
                {theme === 'dark' ? <Moon /> : <Sun />}
              </Icon>
              <Stack gap="0">
                <Text fontSize="sm" fontWeight="medium">
                  Dark Mode
                </Text>
                <Text fontSize="xs" color="fg.muted">
                  Currently using {theme === 'dark' ? 'Dark' : 'Light'} theme
                </Text>
              </Stack>
            </HStack>
            <Switch.Root
              checked={theme === 'dark'}
              onCheckedChange={() => toggleTheme()}
              colorPalette="indigo"
            >
              <Switch.Control>
                <Switch.Thumb />
              </Switch.Control>
              <Switch.HiddenInput />
            </Switch.Root>
          </Flex>

          {(
            [
              {
                key: 'security',
                title: 'Security Alerts (Wrong PIN & Tamper)',
                desc: 'Warn on failed access codes, lockout triggers, and shackle shock sensors',
              },
              {
                key: 'offline',
                title: 'Offline Padlock Alerts',
                desc: 'Alert immediately when a padlock disconnects from its radio gateway',
              },
              {
                key: 'battery',
                title: 'Low & Depleted Battery Alerts (<20%)',
                desc: 'Highlight padlocks needing USB-C recharge or cell swap',
              },
              {
                key: 'system',
                title: 'System Notices (Weak Signal & OTA Firmware)',
                desc: 'Show weak RSSI reception warnings and pending firmware updates',
              },
            ] as const
          ).map((item) => (
            <Flex
              key={item.key}
              align="center"
              justify="space-between"
              gap="4"
              py="3.5"
            >
              <Box>
                <Text fontSize="sm" fontWeight="medium">
                  {item.title}
                </Text>
                <Text fontSize="xs" color="fg.muted">
                  {item.desc}
                </Text>
              </Box>
              <Switch.Root
                checked={prefs[item.key]}
                onCheckedChange={(details) =>
                  togglePref(item.key, details.checked)
                }
                colorPalette="indigo"
              >
                <Switch.Control>
                  <Switch.Thumb />
                </Switch.Control>
                <Switch.HiddenInput />
              </Switch.Root>
            </Flex>
          ))}
        </Card.Body>
      </Card.Root>
    </Stack>
  );
}
