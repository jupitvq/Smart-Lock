import { useEffect, useState, type FormEvent } from 'react';
import { AlertCircle, Loader2, Plus, X } from 'lucide-react';
import {
  validateNewLockForm,
  type AddLockFormValues,
  type AddLockValidationErrors,
} from '../lib/validation';
import { createLock } from '../services/lockService';
import type { LockStatus } from '../types/lock';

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

  if (!open) return null;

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
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/60 p-4 backdrop-blur-xs"
      role="dialog"
      aria-modal="true"
      aria-labelledby="add-lock-title"
    >
      <div className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-6 shadow-xl dark:border-slate-800 dark:bg-slate-900">
        <div className="mb-5 flex items-center justify-between">
          <div>
            <h2
              id="add-lock-title"
              className="text-lg font-bold text-slate-900 dark:text-slate-100"
            >
              Add New Smart Lock
            </h2>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              Register a padlock with a valid serial (LK + 6 digits).
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            disabled={submitting}
            aria-label="Close modal"
            className="rounded-lg p-1.5 text-slate-400 hover:bg-slate-100 hover:text-slate-600 dark:hover:bg-slate-800 dark:hover:text-slate-200"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        {submitError && (
          <div
            role="alert"
            className="mb-4 flex items-start gap-2 rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-700 dark:border-red-900/50 dark:bg-red-950/50 dark:text-red-300"
          >
            <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{submitError}</span>
          </div>
        )}

        <form onSubmit={handleSubmit} noValidate className="space-y-4">
          <div>
            <label
              htmlFor="lock-name"
              className="mb-1 block text-sm font-medium text-slate-700 dark:text-slate-300"
            >
              Lock Name
            </label>
            <input
              id="lock-name"
              type="text"
              placeholder="e.g., Warehouse Gate"
              value={values.name}
              onChange={(e) => updateField('name', e.target.value)}
              aria-invalid={Boolean(errors.name)}
              className={`w-full rounded-lg border bg-white px-3 py-2 text-sm text-slate-900 placeholder:text-slate-400 focus:outline-none focus:ring-2 dark:bg-slate-950 dark:text-slate-100 ${
                errors.name
                  ? 'border-red-500 focus:ring-red-500/30'
                  : 'border-slate-300 focus:border-indigo-500 focus:ring-indigo-500/30 dark:border-slate-700'
              }`}
            />
            {errors.name && (
              <p role="alert" className="mt-1 text-xs font-medium text-red-600 dark:text-red-400">
                {errors.name}
              </p>
            )}
          </div>

          <div>
            <label
              htmlFor="lock-serial"
              className="mb-1 block text-sm font-medium text-slate-700 dark:text-slate-300"
            >
              Serial Number
            </label>
            <input
              id="lock-serial"
              type="text"
              placeholder="LK000123"
              value={values.serial}
              onChange={(e) => updateField('serial', e.target.value)}
              aria-invalid={Boolean(errors.serial)}
              className={`w-full rounded-lg border bg-white px-3 py-2 font-mono text-sm text-slate-900 placeholder:text-slate-400 focus:outline-none focus:ring-2 dark:bg-slate-950 dark:text-slate-100 ${
                errors.serial
                  ? 'border-red-500 focus:ring-red-500/30'
                  : 'border-slate-300 focus:border-indigo-500 focus:ring-indigo-500/30 dark:border-slate-700'
              }`}
            />
            {errors.serial ? (
              <p role="alert" className="mt-1 text-xs font-medium text-red-600 dark:text-red-400">
                {errors.serial}
              </p>
            ) : (
              <p className="mt-1 text-xs text-slate-500 dark:text-slate-400">
                Format: uppercase LK followed by 6 digits (e.g. LK000999).
              </p>
            )}
          </div>

          <div className="grid grid-cols-2 gap-4">
            <div>
              <label
                htmlFor="lock-battery"
                className="mb-1 block text-sm font-medium text-slate-700 dark:text-slate-300"
              >
                Battery (%)
              </label>
              <input
                id="lock-battery"
                type="number"
                min={0}
                max={100}
                value={values.battery}
                onChange={(e) => updateField('battery', e.target.value)}
                aria-invalid={Boolean(errors.battery)}
                className={`w-full rounded-lg border bg-white px-3 py-2 text-sm text-slate-900 focus:outline-none focus:ring-2 dark:bg-slate-950 dark:text-slate-100 ${
                  errors.battery
                    ? 'border-red-500 focus:ring-red-500/30'
                    : 'border-slate-300 focus:border-indigo-500 focus:ring-indigo-500/30 dark:border-slate-700'
                }`}
              />
              {errors.battery && (
                <p role="alert" className="mt-1 text-xs font-medium text-red-600 dark:text-red-400">
                  {errors.battery}
                </p>
              )}
            </div>

            <div>
              <label
                htmlFor="lock-status"
                className="mb-1 block text-sm font-medium text-slate-700 dark:text-slate-300"
              >
                Initial Status
              </label>
              <select
                id="lock-status"
                value={values.status}
                onChange={(e) => updateField('status', e.target.value as LockStatus)}
                aria-invalid={Boolean(errors.status)}
                className="w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm text-slate-900 focus:border-indigo-500 focus:outline-none focus:ring-2 focus:ring-indigo-500/30 dark:border-slate-700 dark:bg-slate-950 dark:text-slate-100"
              >
                <option value="locked">Locked</option>
                <option value="unlocked">Unlocked</option>
              </select>
              {errors.status && (
                <p role="alert" className="mt-1 text-xs font-medium text-red-600 dark:text-red-400">
                  {errors.status}
                </p>
              )}
            </div>
          </div>

          <div className="flex items-center justify-end gap-3 pt-3">
            <button
              type="button"
              onClick={onClose}
              disabled={submitting}
              className="rounded-lg border border-slate-300 px-4 py-2 text-sm font-medium text-slate-700 hover:bg-slate-100 disabled:opacity-50 dark:border-slate-700 dark:text-slate-300 dark:hover:bg-slate-800"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={submitting}
              className="inline-flex items-center gap-2 rounded-lg bg-indigo-600 px-4 py-2 text-sm font-semibold text-white shadow-sm hover:bg-indigo-500 focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:ring-offset-2 disabled:opacity-60 dark:focus:ring-offset-slate-900"
            >
              {submitting ? (
                <>
                  <Loader2 className="h-4 w-4 animate-spin" />
                  <span>Adding...</span>
                </>
              ) : (
                <>
                  <Plus className="h-4 w-4" />
                  <span>Add Lock</span>
                </>
              )}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
