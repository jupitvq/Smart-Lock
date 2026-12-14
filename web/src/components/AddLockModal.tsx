import { useEffect, useState, type FormEvent } from 'react';
import { Portal } from '@ark-ui/react/portal';
import { AlertCircle, Lock, LockOpen, Plus } from 'lucide-react';
import { HStack, Stack } from 'styled-system/jsx';
import {
  Alert,
  Button,
  CloseButton,
  Dialog,
  Field,
  Icon,
  Input,
  RadioCardGroup,
} from '@/components/ui';
import {
  validateNewLockForm,
  type AddLockFormValues,
  type AddLockValidationErrors,
} from '@/lib/validation';
import { createLock } from '@/services/lockService';
import type { LockStatus } from '@/types/lock';

interface AddLockModalProps {
  open: boolean;
  onClose: () => void;
}

const INITIAL_VALUES: AddLockFormValues = {
  name: '',
  serial: '',
  battery: '100',
  status: 'locked',
};

export function AddLockModal({ open, onClose }: AddLockModalProps) {
  const [values, setValues] = useState<AddLockFormValues>(INITIAL_VALUES);
  const [errors, setErrors] = useState<AddLockValidationErrors>({});
  const [submitError, setSubmitError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  useEffect(() => {
    if (open) {
      setValues(INITIAL_VALUES);
      setErrors({});
      setSubmitError(null);
      setSubmitting(false);
    }
  }, [open]);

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

  const handleSubmit = async (e: FormEvent) => {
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
      });
      onClose();
    } catch (err) {
      const message =
        err instanceof Error ? err.message : 'Failed to create lock.';
      setSubmitError(message);
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <Dialog.Root
      open={open}
      onOpenChange={(details) => {
        if (!details.open && !submitting) {
          onClose();
        }
      }}
      size="sm"
    >
      <Portal>
        <Dialog.Backdrop />
        <Dialog.Positioner>
          <Dialog.Content>
            <Dialog.CloseTrigger asChild>
              <CloseButton
                size="sm"
                disabled={submitting}
                aria-label="Close modal"
              />
            </Dialog.CloseTrigger>

            <Dialog.Header>
              <Dialog.Title>Add New Smart Lock</Dialog.Title>
              <Dialog.Description>
                Register a padlock with a valid serial number (LK + 6 digits).
              </Dialog.Description>
            </Dialog.Header>

            <form onSubmit={handleSubmit} noValidate>
              <Dialog.Body>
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

                  <Field.Root invalid={Boolean(errors.name)} required>
                    <Field.Label>Lock Name</Field.Label>
                    <Input
                      id="lock-name"
                      type="text"
                      placeholder="e.g., Warehouse Gate"
                      value={values.name}
                      onChange={(e) => updateField('name', e.target.value)}
                      disabled={submitting}
                    />
                    {errors.name && (
                      <Field.ErrorText>{errors.name}</Field.ErrorText>
                    )}
                  </Field.Root>

                  <Field.Root invalid={Boolean(errors.serial)} required>
                    <Field.Label>Serial Number</Field.Label>
                    <Input
                      id="lock-serial"
                      type="text"
                      placeholder="LK000123"
                      fontFamily="mono"
                      value={values.serial}
                      onChange={(e) => updateField('serial', e.target.value)}
                      disabled={submitting}
                    />
                    {errors.serial ? (
                      <Field.ErrorText>{errors.serial}</Field.ErrorText>
                    ) : (
                      <Field.HelperText>
                        Format: uppercase LK followed by 6 digits (e.g. LK000999).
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
                      onChange={(e) => updateField('battery', e.target.value)}
                      disabled={submitting}
                    />
                    {errors.battery && (
                      <Field.ErrorText>{errors.battery}</Field.ErrorText>
                    )}
                  </Field.Root>

                  <Field.Root invalid={Boolean(errors.status)}>
                    <RadioCardGroup.Root
                      value={values.status}
                      onValueChange={(details) => {
                        if (
                          details.value === 'locked' ||
                          details.value === 'unlocked'
                        ) {
                          updateField('status', details.value as LockStatus);
                        }
                      }}
                      size="md"
                      disabled={submitting}
                    >
                      <RadioCardGroup.Label>Initial Status</RadioCardGroup.Label>
                      <HStack gap="3" w="full">
                        <RadioCardGroup.Item value="locked" flex="1">
                          <RadioCardGroup.ItemHiddenInput />
                          <RadioCardGroup.ItemControl>
                            <HStack gap="2">
                              <Icon size="sm" color="green.11">
                                <Lock />
                              </Icon>
                              <RadioCardGroup.ItemText>
                                Locked
                              </RadioCardGroup.ItemText>
                            </HStack>
                            <RadioCardGroup.Indicator />
                          </RadioCardGroup.ItemControl>
                        </RadioCardGroup.Item>

                        <RadioCardGroup.Item value="unlocked" flex="1">
                          <RadioCardGroup.ItemHiddenInput />
                          <RadioCardGroup.ItemControl>
                            <HStack gap="2">
                              <Icon size="sm" color="amber.11">
                                <LockOpen />
                              </Icon>
                              <RadioCardGroup.ItemText>
                                Unlocked
                              </RadioCardGroup.ItemText>
                            </HStack>
                            <RadioCardGroup.Indicator />
                          </RadioCardGroup.ItemControl>
                        </RadioCardGroup.Item>
                      </HStack>
                    </RadioCardGroup.Root>
                    {errors.status && (
                      <Field.ErrorText>{errors.status}</Field.ErrorText>
                    )}
                  </Field.Root>
                </Stack>
              </Dialog.Body>

              <Dialog.Footer>
                <Button
                  type="button"
                  variant="outline"
                  colorPalette="gray"
                  onClick={onClose}
                  disabled={submitting}
                >
                  Cancel
                </Button>
                <Button
                  type="submit"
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
              </Dialog.Footer>
            </form>
          </Dialog.Content>
        </Dialog.Positioner>
      </Portal>
    </Dialog.Root>
  );
}
