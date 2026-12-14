import { useEffect, useMemo, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  AlertCircle,
  AlertTriangle,
  ChevronRight,
  Clock,
  Loader2,
  Lock,
  Plus,
  Search,
  X,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import {
  subscribeToLocks,
  toggleLockStatus,
} from '../services/lockService';
import { formatRelativeTime, isLowBattery } from '../lib/validation';
import { StatusBadge } from '../components/StatusBadge';
import { BatteryIndicator } from '../components/BatteryIndicator';
import { LockToggleButton } from '../components/LockToggleButton';
import { AddLockModal } from '../components/AddLockModal';
import type { SmartLock } from '../types/lock';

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
    <div className="space-y-6">
      {/* Header row */}
      <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-slate-900 dark:text-slate-100">
            Smart Locks
          </h1>
          <p className="text-sm text-slate-500 dark:text-slate-400">
            Monitor battery health and lock or unlock devices in real time.
          </p>
        </div>
        <button
          type="button"
          onClick={() => setIsAddModalOpen(true)}
          className="inline-flex items-center justify-center gap-2 rounded-lg bg-indigo-600 px-4 py-2.5 text-sm font-semibold text-white shadow-sm transition hover:bg-indigo-500 focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:ring-offset-2 dark:focus:ring-offset-slate-950"
        >
          <Plus className="h-4 w-4" />
          <span>Add Lock</span>
        </button>
      </div>

      {/* Summary stat cards */}
      {!loading && !error && (
        <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
          <div className="rounded-xl border border-slate-200 bg-white p-4 dark:border-slate-800 dark:bg-slate-900">
            <p className="text-xs font-medium text-slate-500 dark:text-slate-400">
              Total Locks
            </p>
            <p className="mt-1 text-2xl font-bold text-slate-900 dark:text-slate-100">
              {stats.total}
            </p>
          </div>
          <div className="rounded-xl border border-slate-200 bg-white p-4 dark:border-slate-800 dark:bg-slate-900">
            <p className="text-xs font-medium text-slate-500 dark:text-slate-400">
              Locked
            </p>
            <p className="mt-1 text-2xl font-bold text-emerald-600 dark:text-emerald-400">
              {stats.locked}
            </p>
          </div>
          <div className="rounded-xl border border-slate-200 bg-white p-4 dark:border-slate-800 dark:bg-slate-900">
            <p className="text-xs font-medium text-slate-500 dark:text-slate-400">
              Unlocked
            </p>
            <p className="mt-1 text-2xl font-bold text-amber-600 dark:text-amber-400">
              {stats.unlocked}
            </p>
          </div>
          <div className="rounded-xl border border-slate-200 bg-white p-4 dark:border-slate-800 dark:bg-slate-900">
            <p className="text-xs font-medium text-slate-500 dark:text-slate-400">
              Low Battery (&lt;20%)
            </p>
            <p
              className={`mt-1 text-2xl font-bold ${
                stats.lowBatteryCount > 0
                  ? 'text-red-600 dark:text-red-400'
                  : 'text-slate-900 dark:text-slate-100'
              }`}
            >
              {stats.lowBatteryCount}
            </p>
          </div>
        </div>
      )}

      {/* Low battery alert banner */}
      {!loading && stats.lowBatteryCount > 0 && (
        <div
          role="status"
          className="flex items-start gap-3 rounded-xl border border-red-200 bg-red-50 p-4 text-sm text-red-800 dark:border-red-900/60 dark:bg-red-950/40 dark:text-red-200"
        >
          <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0 text-red-600 dark:text-red-400" />
          <div>
            <p className="font-semibold">
              {stats.lowBatteryCount}{' '}
              {stats.lowBatteryCount === 1 ? 'lock has' : 'locks have'} critically low
              battery (&lt;20%)
            </p>
            <p className="mt-0.5 text-xs text-red-700/90 dark:text-red-300/90">
              Replace batteries soon: {stats.lowBatteryNames.join(', ')}
            </p>
          </div>
        </div>
      )}

      {/* Action error banner */}
      {actionError && (
        <div
          role="alert"
          className="flex items-center justify-between gap-3 rounded-xl border border-red-200 bg-red-50 p-3.5 text-sm text-red-700 dark:border-red-900/60 dark:bg-red-950/40 dark:text-red-300"
        >
          <div className="flex items-center gap-2">
            <AlertCircle className="h-4 w-4 shrink-0" />
            <span>{actionError}</span>
          </div>
          <button
            type="button"
            onClick={() => setActionError(null)}
            aria-label="Dismiss error"
            className="rounded-md p-1 hover:bg-red-100 dark:hover:bg-red-900/50"
          >
            <X className="h-4 w-4" />
          </button>
        </div>
      )}

      {/* Search bar */}
      <div className="relative">
        <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
        <input
          type="search"
          value={searchQuery}
          onChange={(e) => setSearchQuery(e.target.value)}
          placeholder="Search locks by name or serial (e.g., Warehouse or LK000123)..."
          aria-label="Search locks by name or serial"
          className="w-full rounded-xl border border-slate-200 bg-white py-2.5 pl-10 pr-10 text-sm text-slate-900 placeholder:text-slate-400 shadow-xs focus:border-indigo-500 focus:outline-none focus:ring-2 focus:ring-indigo-500/30 dark:border-slate-800 dark:bg-slate-900 dark:text-slate-100"
        />
        {searchQuery && (
          <button
            type="button"
            onClick={() => setSearchQuery('')}
            aria-label="Clear search"
            className="absolute right-3 top-1/2 -translate-y-1/2 rounded-md p-1 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200"
          >
            <X className="h-4 w-4" />
          </button>
        )}
      </div>

      {/* Content states */}
      {loading ? (
        <div className="flex flex-col items-center justify-center rounded-2xl border border-slate-200 bg-white py-16 text-slate-500 dark:border-slate-800 dark:bg-slate-900 dark:text-slate-400">
          <Loader2 className="h-8 w-8 animate-spin text-indigo-600" />
          <p className="mt-3 text-sm font-medium">Loading smart locks...</p>
        </div>
      ) : error ? (
        <div
          role="alert"
          className="flex flex-col items-center justify-center rounded-2xl border border-red-200 bg-red-50/70 px-6 py-14 text-center dark:border-red-900/50 dark:bg-red-950/30"
        >
          <AlertCircle className="h-10 w-10 text-red-500" />
          <h2 className="mt-3 text-base font-semibold text-red-800 dark:text-red-200">
            Could not load locks
          </h2>
          <p className="mt-1 max-w-md text-sm text-red-700 dark:text-red-300">
            {error}
          </p>
        </div>
      ) : locks.length === 0 ? (
        <div className="flex flex-col items-center justify-center rounded-2xl border border-dashed border-slate-300 bg-white px-6 py-16 text-center dark:border-slate-700 dark:bg-slate-900">
          <div className="flex h-12 w-12 items-center justify-center rounded-2xl bg-slate-100 text-slate-400 dark:bg-slate-800">
            <Lock className="h-6 w-6" />
          </div>
          <h2 className="mt-4 text-base font-semibold text-slate-900 dark:text-slate-100">
            No smart locks yet
          </h2>
          <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
            Add your first padlock or run the seed script to populate sample locks.
          </p>
          <button
            type="button"
            onClick={() => setIsAddModalOpen(true)}
            className="mt-4 inline-flex items-center gap-2 rounded-lg bg-indigo-600 px-4 py-2 text-sm font-semibold text-white hover:bg-indigo-500"
          >
            <Plus className="h-4 w-4" />
            <span>Add Lock</span>
          </button>
        </div>
      ) : filteredLocks.length === 0 ? (
        <div className="flex flex-col items-center justify-center rounded-2xl border border-slate-200 bg-white px-6 py-14 text-center dark:border-slate-800 dark:bg-slate-900">
          <Search className="h-8 w-8 text-slate-400" />
          <h2 className="mt-3 text-base font-semibold text-slate-900 dark:text-slate-100">
            No locks match &ldquo;{searchQuery}&rdquo;
          </h2>
          <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
            Try searching by a different name or serial number.
          </p>
          <button
            type="button"
            onClick={() => setSearchQuery('')}
            className="mt-4 rounded-lg border border-slate-300 px-3.5 py-1.5 text-sm font-medium text-slate-700 hover:bg-slate-100 dark:border-slate-700 dark:text-slate-200 dark:hover:bg-slate-800"
          >
            Clear search
          </button>
        </div>
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 lg:grid-cols-3">
          {filteredLocks.map((lock) => {
            const low = isLowBattery(lock.battery);
            return (
              <article
                key={lock.id}
                className={`flex flex-col justify-between rounded-2xl border bg-white p-5 shadow-xs transition hover:shadow-md dark:bg-slate-900 ${
                  low
                    ? 'border-red-300/80 dark:border-red-900/70'
                    : 'border-slate-200 dark:border-slate-800'
                }`}
              >
                <div>
                  <div className="flex items-start justify-between gap-3">
                    <div className="min-w-0">
                      <Link
                        to={`/locks/${lock.id}`}
                        className="block truncate text-base font-bold text-slate-900 hover:text-indigo-600 dark:text-slate-100 dark:hover:text-indigo-400"
                      >
                        {lock.name}
                      </Link>
                      <p className="mt-0.5 font-mono text-xs text-slate-500 dark:text-slate-400">
                        {lock.serial}
                      </p>
                    </div>
                    <StatusBadge status={lock.status} />
                  </div>

                  <div className="mt-4">
                    <BatteryIndicator battery={lock.battery} />
                  </div>

                  <div className="mt-3 flex items-center gap-1.5 text-xs text-slate-500 dark:text-slate-400">
                    <Clock className="h-3.5 w-3.5" />
                    <span>Updated {formatRelativeTime(lock.updatedAt)}</span>
                  </div>
                </div>

                <div className="mt-5 flex items-center gap-2 border-t border-slate-100 pt-4 dark:border-slate-800">
                  <div className="flex-1">
                    <LockToggleButton
                      status={lock.status}
                      loading={togglingIds.has(lock.id)}
                      onToggle={() => handleToggleLock(lock)}
                      fullWidth
                    />
                  </div>
                  <Link
                    to={`/locks/${lock.id}`}
                    className="inline-flex items-center gap-1 rounded-lg border border-slate-200 px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-100 dark:border-slate-700 dark:text-slate-200 dark:hover:bg-slate-800"
                  >
                    <span>Details</span>
                    <ChevronRight className="h-4 w-4" />
                  </Link>
                </div>
              </article>
            );
          })}
        </div>
      )}

      <AddLockModal
        open={isAddModalOpen}
        onClose={() => setIsAddModalOpen(false)}
      />
    </div>
  );
}
