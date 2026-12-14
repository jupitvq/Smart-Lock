import { useEffect, useState, type FormEvent } from 'react';
import { Portal } from '@ark-ui/react/portal';
import {
  AlertCircle,
  Bluetooth,
  CheckCircle2,
  Cpu,
  Lock,
  LockOpen,
  Plus,
  Radar,
  RefreshCw,
  ShieldCheck,
  Signal,
  SlidersHorizontal,
  Sparkles,
} from 'lucide-react';
import { Box, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import {
  Alert,
  Badge,
  Button,
  Card,
  CloseButton,
  Code,
  Dialog,
  Field,
  Icon,
  Input,
  Progress,
  RadioCardGroup,
  Spinner,
  Tabs,
  Text,
  toaster,
} from '@/components/ui';
import {
  describeSignalQuality,
  discoverNearbyMockDevices,
  LOCK_MODEL_LIST,
  LOCK_MODELS,
  type DiscoveredBleDevice,
} from '@/lib/lockModels';
import {
  validateNewLockForm,
  type AddLockFormValues,
  type AddLockValidationErrors,
} from '@/lib/validation';
import { createLock } from '@/services/lockService';
import type { LockModelId, LockStatus } from '@/types/lock';

interface AddLockModalProps {
  open: boolean;
  defaultTab?: 'pair' | 'manual';
  onClose: () => void;
}

const INITIAL_VALUES: AddLockFormValues = {
  name: '',
  serial: '',
  battery: '100',
  status: 'locked',
};

const PAIRING_STEPS = [
  'Establishing BLE 5.3 / Matter encrypted link...',
  'Exchanging AES-256-GCM pairing keys...',
  'Syncing hardware model profile & telemetry...',
];

export function AddLockModal({
  open,
  defaultTab = 'pair',
  onClose,
}: AddLockModalProps) {
  const [activeTab, setActiveTab] = useState<'pair' | 'manual'>(defaultTab);
  const [values, setValues] = useState<AddLockFormValues>(INITIAL_VALUES);
  const [selectedModel, setSelectedModel] = useState<LockModelId>('uwb-shackle');
  const [nameTouched, setNameTouched] = useState(false);
  const [errors, setErrors] = useState<AddLockValidationErrors>({});
  const [submitError, setSubmitError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  // Auto-pairing scanner state
  const [scanning, setScanning] = useState(false);
  const [discovered, setDiscovered] = useState<DiscoveredBleDevice[]>([]);
  const [pairingDevice, setPairingDevice] =
    useState<DiscoveredBleDevice | null>(null);
  const [pairingStep, setPairingStep] = useState(0);
  const [pairingDone, setPairingDone] = useState(false);

  useEffect(() => {
    if (open) {
      setActiveTab(defaultTab);
      setSelectedModel('uwb-shackle');
      setValues({
        ...INITIAL_VALUES,
        name: LOCK_MODELS['uwb-shackle'].name,
      });
      setNameTouched(false);
      setErrors({});
      setSubmitError(null);
      setSubmitting(false);
      setPairingDevice(null);
      setPairingStep(0);
      setPairingDone(false);
      runDiscoveryScan();
    }
  }, [open, defaultTab]);

  const runDiscoveryScan = () => {
    setScanning(true);
    setDiscovered([]);
    setSubmitError(null);
    window.setTimeout(() => {
      setDiscovered(discoverNearbyMockDevices());
      setScanning(false);
    }, 900);
  };

  const handleAutoPairDevice = async (device: DiscoveredBleDevice) => {
    if (pairingDevice || submitting) return;
    setPairingDevice(device);
    setPairingStep(0);
    setPairingDone(false);
    setSubmitError(null);

    try {
      await new Promise((r) => window.setTimeout(r, 450));
      setPairingStep(1);
      await new Promise((r) => window.setTimeout(r, 500));
      setPairingStep(2);

      await createLock({
        name: device.factoryName,
        serial: device.serial,
        battery: device.battery,
        status: 'locked',
        model: device.model,
        zone: 'Unassigned',
        signalStrength: device.rssi,
      });

      setPairingDone(true);
      toaster.create({
        type: 'success',
        title: `Paired ${device.factoryName}`,
        description: `Factory-new padlock (${device.serial}) paired. You can rename or assign a zone anytime in Settings.`,
        closable: true,
      });
      await new Promise((r) => window.setTimeout(r, 550));
      onClose();
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Auto-pairing failed.';
      setSubmitError(msg);
      toaster.create({
        type: 'error',
        title: 'Auto-Pairing Failed',
        description: msg,
        closable: true,
      });
      setPairingDevice(null);
    }
  };

  const handleCustomizeDiscovered = (device: DiscoveredBleDevice) => {
    setValues({
      name: device.factoryName,
      serial: device.serial,
      battery: String(device.battery),
      status: 'locked',
    });
    setSelectedModel(device.model);
    setNameTouched(false);
    setErrors({});
    setSubmitError(null);
    setActiveTab('manual');
  };

  const updateField = <K extends keyof AddLockFormValues>(
    field: K,
    value: AddLockFormValues[K],
  ) => {
    setValues((prev) => ({ ...prev, [field]: value }));
    setErrors((prev) => {
      if (!prev[field]) return prev;
      const next = { ...prev };
      delete next[field];
      return next;
    });
    setSubmitError(null);
  };

  const handleManualSubmit = async (e: FormEvent) => {
    e.preventDefault();
    if (submitting) return;

    const validationErrors = validateNewLockForm(values);
    if (Object.keys(validationErrors).length > 0) {
      setErrors(validationErrors);
      return;
    }

    setSubmitting(true);
    setSubmitError(null);
    try {
      await createLock({
        name: values.name.trim(),
        serial: values.serial.trim(),
        battery: Number(values.battery.trim()),
        status: values.status,
        model: selectedModel,
        zone: 'Unassigned',
      });
      toaster.create({
        type: 'success',
        title: `Registered ${values.name.trim()}`,
        description: `${LOCK_MODELS[selectedModel].name} (${values.serial.trim()}) paired with factory defaults.`,
        closable: true,
      });
      onClose();
    } catch (err) {
      const message =
        err instanceof Error ? err.message : 'Failed to create lock.';
      setSubmitError(message);
      toaster.create({
        type: 'error',
        title: 'Could not add lock',
        description: message,
        closable: true,
      });
    } finally {
      setSubmitting(false);
    }
  };

  const activeSpec = LOCK_MODELS[selectedModel];
  const isBusy = submitting || Boolean(pairingDevice);

  return (
    <Dialog.Root
      open={open}
      onOpenChange={(details) => {
        if (!details.open && !isBusy) {
          onClose();
        }
      }}
      size="lg"
      scrollBehavior="inside"
    >
      <Portal>
        <Dialog.Backdrop />
        <Dialog.Positioner p="4">
          <Dialog.Content maxH="88dvh">
            <Dialog.CloseTrigger asChild>
              <CloseButton
                size="sm"
                disabled={isBusy}
                aria-label="Close modal"
              />
            </Dialog.CloseTrigger>

            <Dialog.Header pb="1">
              <HStack gap="2">
                <Icon size="md" color="indigo.11">
                  <Sparkles />
                </Icon>
                <Dialog.Title>Pair or Register Smart Padlock</Dialog.Title>
              </HStack>
              <Dialog.Description>
                Discover nearby BLE / Matter smart padlocks automatically or
                register by padlock model &amp; serial.
              </Dialog.Description>
            </Dialog.Header>

            <Dialog.Body overflowY="auto" py="2">
              <Stack gap="4" w="full">
                {submitError && (
                  <Alert.Root status="error" variant="surface">
                    <Alert.Indicator>
                      <AlertCircle />
                    </Alert.Indicator>
                    <Alert.Content>
                      <Alert.Description>{submitError}</Alert.Description>
                    </Alert.Content>
                  </Alert.Root>
                )}

                <Tabs.Root
                  value={activeTab}
                  onValueChange={(details) => {
                    if (
                      !isBusy &&
                      (details.value === 'pair' || details.value === 'manual')
                    ) {
                      setActiveTab(details.value);
                    }
                  }}
                  variant="enclosed"
                  size="sm"
                  w="full"
                >
                  <Tabs.List w="full">
                    <Tabs.Trigger value="pair" flex="1">
                      <Icon size="sm">
                        <Radar />
                      </Icon>
                      Auto-Pair Nearby
                    </Tabs.Trigger>
                    <Tabs.Trigger value="manual" flex="1">
                      <Icon size="sm">
                        <SlidersHorizontal />
                      </Icon>
                      Manual Setup
                    </Tabs.Trigger>
                    <Tabs.Indicator />
                  </Tabs.List>

                  {/* TAB 1: AUTO-PAIRING RADAR GIMMICK */}
                  <Tabs.Content value="pair" pt="4">
                    {pairingDevice ? (
                      <Card.Root variant="subtle">
                        <Card.Body p="6">
                          <Stack gap="4" align="center" textAlign="center">
                            <Flex
                              h="14"
                              w="14"
                              align="center"
                              justify="center"
                              borderRadius="full"
                              bg={
                                pairingDone
                                  ? 'green.subtle.bg'
                                  : 'indigo.subtle.bg'
                              }
                              color={pairingDone ? 'green.11' : 'indigo.11'}
                            >
                              {pairingDone ? (
                                <Icon size="xl">
                                  <CheckCircle2 />
                                </Icon>
                              ) : (
                                <Spinner size="lg" colorPalette="indigo" />
                              )}
                            </Flex>

                            <Stack gap="1">
                              <Text fontWeight="semibold" fontSize="md">
                                {pairingDone
                                  ? `Paired ${pairingDevice.factoryName}!`
                                  : `Pairing ${pairingDevice.factoryName}`}
                              </Text>
                              <Text fontSize="xs" color="fg.muted">
                                {pairingDone
                                  ? 'Factory padlock synced — rename or assign a site zone anytime in Device Settings.'
                                  : PAIRING_STEPS[pairingStep]}
                              </Text>
                            </Stack>

                            <Progress.Root
                              value={
                                pairingDone ? 100 : (pairingStep + 1) * 30
                              }
                              min={0}
                              max={100}
                              size="sm"
                              colorPalette={pairingDone ? 'green' : 'indigo'}
                              w="full"
                              maxW="sm"
                            >
                              <Progress.Track borderRadius="full">
                                <Progress.Range borderRadius="full" />
                              </Progress.Track>
                            </Progress.Root>

                            <HStack gap="2" flexWrap="wrap" justify="center">
                              <Code size="sm" variant="outline">
                                {pairingDevice.serial}
                              </Code>
                              <Badge
                                size="sm"
                                variant="subtle"
                                colorPalette="indigo"
                              >
                                {LOCK_MODELS[pairingDevice.model].name}
                              </Badge>
                            </HStack>
                          </Stack>
                        </Card.Body>
                      </Card.Root>
                    ) : (
                      <Stack gap="3.5" w="full">
                        <Flex
                          align="center"
                          justify="space-between"
                          gap="3"
                          p="3.5"
                          borderRadius="l2"
                          bg="indigo.subtle.bg"
                          borderWidth="1px"
                          borderColor="indigo.surface.border"
                        >
                          <HStack gap="2.5">
                            <Icon size="md" color="indigo.11">
                              <Bluetooth />
                            </Icon>
                            <Stack gap="0">
                              <Text
                                fontSize="sm"
                                fontWeight="semibold"
                                color="indigo.12"
                              >
                                {scanning
                                  ? 'Scanning for new padlocks in pairing mode...'
                                  : `${discovered.length} factory-new padlocks nearby`}
                              </Text>
                              <Text fontSize="xs" color="fg.muted">
                                Unpaired smart padlocks broadcasting default product beacons
                              </Text>
                            </Stack>
                          </HStack>

                          <Button
                            type="button"
                            variant="outline"
                            size="xs"
                            colorPalette="indigo"
                            onClick={runDiscoveryScan}
                            disabled={scanning}
                          >
                            <Icon size="xs">
                              <RefreshCw />
                            </Icon>
                            Rescan
                          </Button>
                        </Flex>

                        {scanning ? (
                          <Card.Root variant="outline">
                            <Card.Body py="10">
                              <Stack gap="3" align="center">
                                <Spinner size="lg" colorPalette="indigo" />
                                <Text fontSize="sm" color="fg.muted">
                                  Listening for nearby padlock beacons...
                                </Text>
                              </Stack>
                            </Card.Body>
                          </Card.Root>
                        ) : (
                          <Stack gap="2.5" w="full">
                            {discovered.map((device) => {
                              const spec = LOCK_MODELS[device.model];
                              return (
                                <Card.Root key={device.id} variant="outline">
                                  <Card.Body p="3.5" gap="2.5">
                                    <Flex
                                      align="flex-start"
                                      justify="space-between"
                                      gap="3"
                                      flexWrap="wrap"
                                    >
                                      <Stack gap="1" minW="0" flex="1">
                                        <HStack gap="2" flexWrap="wrap">
                                          <Text
                                            fontSize="sm"
                                            fontWeight="semibold"
                                          >
                                            {spec.name}
                                          </Text>
                                          <Badge
                                            size="sm"
                                            variant="subtle"
                                            colorPalette={spec.badgeColor}
                                          >
                                            {spec.tier}
                                          </Badge>
                                          <Badge
                                            size="sm"
                                            variant="outline"
                                            colorPalette="green"
                                          >
                                            Factory New
                                          </Badge>
                                        </HStack>

                                        <Text fontSize="xs" color="fg.muted">
                                          {spec.protocol} · FW {spec.firmware}
                                        </Text>

                                        <HStack
                                          gap="2.5"
                                          flexWrap="wrap"
                                          color="fg.muted"
                                        >
                                          <Code size="sm" variant="subtle">
                                            {device.serial}
                                          </Code>
                                          <HStack gap="1">
                                            <Icon
                                              size="xs"
                                              color={
                                                describeSignalQuality(
                                                  device.rssi,
                                                ).colorToken
                                              }
                                            >
                                              <Signal />
                                            </Icon>
                                            <Text fontSize="xs" color="fg.muted">
                                              {device.rssi} dBm (
                                              {
                                                describeSignalQuality(
                                                  device.rssi,
                                                ).label
                                              }
                                              ) · {device.distanceLabel}
                                            </Text>
                                          </HStack>
                                          <Text fontSize="xs" color="fg.muted">
                                            Battery {device.battery}%
                                          </Text>
                                        </HStack>
                                      </Stack>

                                      <HStack gap="2">
                                        <Button
                                          type="button"
                                          variant="outline"
                                          size="xs"
                                          colorPalette="gray"
                                          onClick={() =>
                                            handleCustomizeDiscovered(device)
                                          }
                                        >
                                          Customize
                                        </Button>
                                        <Button
                                          type="button"
                                          variant="solid"
                                          size="xs"
                                          colorPalette="indigo"
                                          onClick={() =>
                                            handleAutoPairDevice(device)
                                          }
                                        >
                                          <Icon size="xs">
                                            <Bluetooth />
                                          </Icon>
                                          Pair Now
                                        </Button>
                                      </HStack>
                                    </Flex>

                                    <HStack gap="1.5" flexWrap="wrap">
                                      {spec.featureLabels.map((label) => (
                                        <Badge
                                          key={label}
                                          size="sm"
                                          variant="outline"
                                          colorPalette="gray"
                                        >
                                          {label}
                                        </Badge>
                                      ))}
                                    </HStack>
                                  </Card.Body>
                                </Card.Root>
                              );
                            })}
                          </Stack>
                        )}
                      </Stack>
                    )}
                  </Tabs.Content>

                  {/* TAB 2: MANUAL SETUP WITH HARDWARE MODEL SELECTOR */}
                  <Tabs.Content value="manual" pt="4">
                    <form
                      id="manual-add-lock-form"
                      onSubmit={handleManualSubmit}
                      noValidate
                    >
                      <Stack gap="4" w="full">
                        {/* Model Selection Grid (FIXED Park UI RadioCardGroup anatomy!) */}
                        <RadioCardGroup.Root
                          value={selectedModel}
                          onValueChange={(details) => {
                            if (details.value && details.value in LOCK_MODELS) {
                              const nextModel = details.value as LockModelId;
                              setSelectedModel(nextModel);
                              if (!nameTouched) {
                                updateField('name', LOCK_MODELS[nextModel].name);
                              }
                            }
                          }}
                          size="md"
                          disabled={submitting}
                        >
                          <RadioCardGroup.Label>
                            Select Padlock Product Model
                          </RadioCardGroup.Label>
                          <Grid columns={{ base: 1, sm: 2 }} gap="2.5" w="full">
                            {LOCK_MODEL_LIST.map((spec) => (
                              <RadioCardGroup.Item
                                key={spec.id}
                                value={spec.id}
                                p="3"
                                alignItems="flex-start"
                              >
                                <RadioCardGroup.ItemHiddenInput />
                                <Stack gap="1" flex="1" pr="2">
                                  <HStack gap="2">
                                    <RadioCardGroup.ItemText fontWeight="semibold">
                                      {spec.name}
                                    </RadioCardGroup.ItemText>
                                    <Badge
                                      size="sm"
                                      variant="subtle"
                                      colorPalette={spec.badgeColor}
                                    >
                                      {spec.tier}
                                    </Badge>
                                  </HStack>
                                  <Text fontSize="xs" color="fg.muted">
                                    {spec.protocol}
                                  </Text>
                                </Stack>
                                <RadioCardGroup.ItemControl mt="0.5" />
                              </RadioCardGroup.Item>
                            ))}
                          </Grid>
                        </RadioCardGroup.Root>

                        {/* Dynamic Feature Preview for selected model */}
                        <Box
                          p="3"
                          borderRadius="l2"
                          bg="gray.subtle.bg"
                          borderWidth="1px"
                          borderColor="border"
                        >
                          <HStack gap="2" mb="2">
                            <Icon size="sm" color="indigo.11">
                              <Cpu />
                            </Icon>
                            <Text fontSize="xs" fontWeight="semibold">
                              {activeSpec.name} Capabilities ({activeSpec.firmware})
                            </Text>
                          </HStack>
                          <Text fontSize="xs" color="fg.muted" mb="2">
                            {activeSpec.tagline}
                          </Text>
                          <HStack gap="1.5" flexWrap="wrap">
                            {activeSpec.featureLabels.map((feat) => (
                              <Badge
                                key={feat}
                                size="sm"
                                variant="surface"
                                colorPalette="indigo"
                              >
                                {feat}
                              </Badge>
                            ))}
                          </HStack>
                        </Box>

                        <Field.Root invalid={Boolean(errors.name)} required>
                          <Field.Label>Device Name</Field.Label>
                          <Input
                            id="lock-name"
                            type="text"
                            placeholder={activeSpec.name}
                            value={values.name}
                            onChange={(e) => {
                              setNameTouched(true);
                              updateField('name', e.target.value);
                            }}
                            disabled={submitting}
                          />
                          {errors.name ? (
                            <Field.ErrorText>{errors.name}</Field.ErrorText>
                          ) : (
                            <Field.HelperText>
                              Defaults to the factory product name. You can
                              rename or assign a zone later in Settings.
                            </Field.HelperText>
                          )}
                        </Field.Root>

                        <Grid columns={{ base: 1, sm: 2 }} gap="3.5" w="full">
                          <Field.Root invalid={Boolean(errors.serial)} required>
                            <Field.Label>Serial Number</Field.Label>
                            <Input
                              id="lock-serial"
                              type="text"
                              placeholder="LK000123"
                              fontFamily="mono"
                              value={values.serial}
                              onChange={(e) =>
                                updateField('serial', e.target.value)
                              }
                              disabled={submitting}
                            />
                            {errors.serial ? (
                              <Field.ErrorText>{errors.serial}</Field.ErrorText>
                            ) : (
                              <Field.HelperText>
                                Uppercase LK + 6 digits (e.g. LK000999)
                              </Field.HelperText>
                            )}
                          </Field.Root>

                          <Field.Root invalid={Boolean(errors.battery)} required>
                            <Field.Label>Battery (%)</Field.Label>
                            <Input
                              id="lock-battery"
                              type="number"
                              min={0}
                              max={100}
                              value={values.battery}
                              onChange={(e) =>
                                updateField('battery', e.target.value)
                              }
                              disabled={submitting}
                            />
                            {errors.battery && (
                              <Field.ErrorText>{errors.battery}</Field.ErrorText>
                            )}
                          </Field.Root>
                        </Grid>

                        {/* Initial Status (FIXED Park UI RadioCardGroup — zero overlap!) */}
                        <Field.Root invalid={Boolean(errors.status)}>
                          <RadioCardGroup.Root
                            value={values.status}
                            onValueChange={(details) => {
                              if (
                                details.value === 'locked' ||
                                details.value === 'unlocked'
                              ) {
                                updateField(
                                  'status',
                                  details.value as LockStatus,
                                );
                              }
                            }}
                            size="md"
                            disabled={submitting}
                          >
                            <RadioCardGroup.Label>
                              Initial Status
                            </RadioCardGroup.Label>
                            <Grid columns={2} gap="3" w="full">
                              <RadioCardGroup.Item value="locked" p="3.5">
                                <RadioCardGroup.ItemHiddenInput />
                                <HStack gap="2">
                                  <Icon size="sm" color="green.11">
                                    <Lock />
                                  </Icon>
                                  <RadioCardGroup.ItemText>
                                    Locked
                                  </RadioCardGroup.ItemText>
                                </HStack>
                                <RadioCardGroup.ItemControl />
                              </RadioCardGroup.Item>

                              <RadioCardGroup.Item value="unlocked" p="3.5">
                                <RadioCardGroup.ItemHiddenInput />
                                <HStack gap="2">
                                  <Icon size="sm" color="amber.11">
                                    <LockOpen />
                                  </Icon>
                                  <RadioCardGroup.ItemText>
                                    Unlocked
                                  </RadioCardGroup.ItemText>
                                </HStack>
                                <RadioCardGroup.ItemControl />
                              </RadioCardGroup.Item>
                            </Grid>
                          </RadioCardGroup.Root>
                          {errors.status && (
                            <Field.ErrorText>{errors.status}</Field.ErrorText>
                          )}
                        </Field.Root>
                      </Stack>
                    </form>
                  </Tabs.Content>
                </Tabs.Root>
              </Stack>
            </Dialog.Body>

            <Dialog.Footer
              pt="4"
              borderTopWidth="1px"
              borderColor="border"
              justifyContent="space-between"
            >
              <HStack gap="1.5" color="fg.muted">
                <Icon size="xs" color="green.11">
                  <ShieldCheck />
                </Icon>
                <Text fontSize="xs" color="fg.muted">
                  Battery telemetry active on all models
                </Text>
              </HStack>

              <HStack gap="2.5">
                <Button
                  type="button"
                  variant="outline"
                  colorPalette="gray"
                  onClick={onClose}
                  disabled={isBusy}
                >
                  Cancel
                </Button>
                {activeTab === 'manual' && (
                  <Button
                    type="submit"
                    form="manual-add-lock-form"
                    variant="solid"
                    colorPalette="indigo"
                    loading={submitting}
                    loadingText="Adding..."
                  >
                    <Icon size="sm">
                      <Plus />
                    </Icon>
                    Add Lock
                  </Button>
                )}
              </HStack>
            </Dialog.Footer>
          </Dialog.Content>
        </Dialog.Positioner>
      </Portal>
    </Dialog.Root>
  );
}
