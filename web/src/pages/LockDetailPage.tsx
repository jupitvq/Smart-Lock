import { useEffect, useRef, useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import {
  Activity,
  AlertCircle,
  AlertTriangle,
  ArrowLeft,
  Clock,
  Loader2,
  Lock,
  LockOpen,
  User,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import {
  subscribeToLock,
  subscribeToLockActivities,
  toggleLockStatus,
} from '../services/lockService';
import {
  formatRelativeTime,
  formatTimestamp,
  isLowBattery,
} from '../lib/validation';
import { StatusBadge } from '../components/StatusBadge';
import { BatteryIndicator } from '../components/BatteryIndicator';
import { LockToggleButton } from '../components/LockToggleButton';
import type { LockActivity, SmartLock } from '../types/lock';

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
    <div className="space-y-6">
      <Link
        to="/"
        className="inline-flex items-center gap-1.5 text-sm font-medium text-slate-600 hover:text-indigo-600 dark:text-slate-400 dark:hover:text-indigo-400"
      >
        <ArrowLeft className="h-4 w-4" />
        <span>Back to all locks</span>
      </Link>

      {lockLoading ? (
        <div className="flex flex-col items-center justify-center rounded-2xl border border-slate-200 bg-white py-16 text-slate-500 dark:border-slate-800 dark:bg-slate-900 dark:text-slate-400">
          <Loader2 className="h-8 w-8 animate-spin text-indigo-600" />
          <p className="mt-3 text-sm font-medium">Loading lock details...</p>
        </div>
      ) : lockError ? (
        <div
          role="alert"
          className="rounded-2xl border border-red-200 bg-red-50 p-6 text-red-800 dark:border-red-900/50 dark:bg-red-950/30 dark:text-red-200"
        >
          <div className="flex items-center gap-2 font-semibold">
            <AlertCircle className="h-5 w-5" />
            <span>Failed to load lock</span>
          </div>
          <p className="mt-1 text-sm">{lockError}</p>
        </div>
      ) : !lock ? (
        <div className="rounded-2xl border border-slate-200 bg-white p-10 text-center dark:border-slate-800 dark:bg-slate-900">
          <h1 className="text-lg font-bold text-slate-900 dark:text-slate-100">
            Lock not found
          </h1>
          <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
            This smart lock may have been removed or the ID is invalid.
          </p>
        </div>
      ) : (
        <>
          {/* Lock overview card */}
          <section className="rounded-2xl border border-slate-200 bg-white p-6 shadow-xs dark:border-slate-800 dark:bg-slate-900">
            <div className="flex flex-col gap-5 sm:flex-row sm:items-start sm:justify-between">
              <div className="space-y-2">
                <div className="flex flex-wrap items-center gap-3">
                  <h1 className="text-2xl font-bold tracking-tight text-slate-900 dark:text-slate-100">
                    {lock.name}
                  </h1>
                  <StatusBadge status={lock.status} size="md" />
                </div>
                <p className="font-mono text-sm text-slate-500 dark:text-slate-400">
                  Serial: {lock.serial}
                </p>
                <div className="flex items-center gap-1.5 text-xs text-slate-500 dark:text-slate-400">
                  <Clock className="h-3.5 w-3.5" />
                  <span>
                    Last updated {formatTimestamp(lock.updatedAt)} (
                    {formatRelativeTime(lock.updatedAt)})
                  </span>
                </div>
              </div>

              <div className="w-full sm:w-44">
                <LockToggleButton
                  status={lock.status}
                  loading={toggling}
                  onToggle={handleToggle}
                  fullWidth
                />
              </div>
            </div>

            {actionError && (
              <div
                role="alert"
                className="mt-4 flex items-center gap-2 rounded-xl border border-red-200 bg-red-50 p-3 text-sm text-red-700 dark:border-red-900/50 dark:bg-red-950/40 dark:text-red-300"
              >
                <AlertCircle className="h-4 w-4 shrink-0" />
                <span>{actionError}</span>
              </div>
            )}

            <div className="mt-6 grid grid-cols-1 gap-4 border-t border-slate-100 pt-5 sm:grid-cols-2 dark:border-slate-800">
              <div>
                <p className="mb-2 text-xs font-semibold uppercase tracking-wide text-slate-500 dark:text-slate-400">
                  Battery Health
                </p>
                <BatteryIndicator battery={lock.battery} />
              </div>

              {isLowBattery(lock.battery) && (
                <div className="flex items-start gap-2.5 rounded-xl border border-red-200 bg-red-50 p-3.5 text-sm text-red-800 dark:border-red-900/60 dark:bg-red-950/40 dark:text-red-200">
                  <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-red-600 dark:text-red-400" />
                  <div>
                    <p className="font-semibold">Low battery warning</p>
                    <p className="text-xs text-red-700 dark:text-red-300">
                      Battery is below 20%. Schedule a battery replacement soon.
                    </p>
                  </div>
                </div>
              )}
            </div>
          </section>

          {/* 10 Most Recent Activities */}
          <section className="rounded-2xl border border-slate-200 bg-white p-6 shadow-xs dark:border-slate-800 dark:bg-slate-900">
            <div className="mb-4 flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Activity className="h-5 w-5 text-indigo-600 dark:text-indigo-400" />
                <h2 className="text-lg font-bold text-slate-900 dark:text-slate-100">
                  Recent Activity
                </h2>
              </div>
              <span className="text-xs font-medium text-slate-500 dark:text-slate-400">
                Latest {RECENT_ACTIVITY_LIMIT} events
              </span>
            </div>

            {activitiesLoading ? (
              <div className="flex items-center justify-center py-10 text-slate-500 dark:text-slate-400">
                <Loader2 className="h-5 w-5 animate-spin text-indigo-600" />
                <span className="ml-2 text-sm">Loading activity log...</span>
              </div>
            ) : activitiesError ? (
              <div
                role="alert"
                className="flex items-center gap-2 rounded-xl border border-red-200 bg-red-50 p-4 text-sm text-red-700 dark:border-red-900/50 dark:bg-red-950/40 dark:text-red-300"
              >
                <AlertCircle className="h-4 w-4 shrink-0" />
                <span>{activitiesError}</span>
              </div>
            ) : activities.length === 0 ? (
              <div className="rounded-xl border border-dashed border-slate-200 py-10 text-center text-sm text-slate-500 dark:border-slate-800 dark:text-slate-400">
                No activity recorded yet. Lock or unlock this padlock to see events here.
              </div>
            ) : (
              <ol className="divide-y divide-slate-100 dark:divide-slate-800">
                {activities.map((item) => {
                  const isLockedAction = item.action === 'locked';
                  const isCurrentUser = user?.uid === item.by;
                  return (
                    <li
                      key={item.id}
                      className="flex flex-col gap-2 py-3.5 sm:flex-row sm:items-center sm:justify-between"
                    >
                      <div className="flex items-center gap-3">
                        <div
                          className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-full ${
                            isLockedAction
                              ? 'bg-emerald-50 text-emerald-600 dark:bg-emerald-500/15 dark:text-emerald-300'
                              : 'bg-amber-50 text-amber-600 dark:bg-amber-500/15 dark:text-amber-300'
                          }`}
                        >
                          {isLockedAction ? (
                            <Lock className="h-4 w-4" />
                          ) : (
                            <LockOpen className="h-4 w-4" />
                          )}
                        </div>
                        <div>
                          <p className="text-sm font-semibold capitalize text-slate-900 dark:text-slate-100">
                            Padlock {item.action}
                          </p>
                          <div className="mt-0.5 flex flex-wrap items-center gap-1.5 text-xs text-slate-500 dark:text-slate-400">
                            <User className="h-3 w-3" />
                            <span className="font-mono">{item.by}</span>
                            {isCurrentUser && (
                              <span className="rounded bg-indigo-50 px-1.5 py-0.5 text-[10px] font-semibold text-indigo-700 dark:bg-indigo-500/20 dark:text-indigo-300">
                                You
                              </span>
                            )}
                          </div>
                        </div>
                      </div>

                      <div className="pl-12 text-xs text-slate-500 sm:pl-0 sm:text-right dark:text-slate-400">
                        <p className="font-medium text-slate-700 dark:text-slate-300">
                          {formatTimestamp(item.createdAt)}
                        </p>
                        <p>{formatRelativeTime(item.createdAt)}</p>
                      </div>
                    </li>
                  );
                })}
              </ol>
            )}
          </section>
        </>
      )}
    </div>
  );
}
