import { Lock, LockOpen } from 'lucide-react';
import type { LockStatus } from '../types/lock';

interface StatusBadgeProps {
  status: LockStatus;
  size?: 'sm' | 'md';
}

export function StatusBadge({ status, size = 'sm' }: StatusBadgeProps) {
  const isLocked = status === 'locked';
  const sizeClasses =
    size === 'md' ? 'px-3 py-1.5 text-sm gap-2' : 'px-2.5 py-1 text-xs gap-1.5';

  return (
    <span
      className={`inline-flex items-center rounded-full font-semibold ring-1 ring-inset ${sizeClasses} ${
        isLocked
          ? 'bg-emerald-50 text-emerald-700 ring-emerald-600/20 dark:bg-emerald-500/15 dark:text-emerald-300 dark:ring-emerald-400/30'
          : 'bg-amber-50 text-amber-800 ring-amber-600/25 dark:bg-amber-500/15 dark:text-amber-300 dark:ring-amber-400/30'
      }`}
    >
      {isLocked ? (
        <Lock className={size === 'md' ? 'h-4 w-4' : 'h-3.5 w-3.5'} />
      ) : (
        <LockOpen className={size === 'md' ? 'h-4 w-4' : 'h-3.5 w-3.5'} />
      )}
      {isLocked ? 'Locked' : 'Unlocked'}
    </span>
  );
}
