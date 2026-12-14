import { useRef } from 'react';
import { Loader2, Lock, LockOpen } from 'lucide-react';
import type { LockStatus } from '../types/lock';

interface LockToggleButtonProps {
  status: LockStatus;
  loading: boolean;
  onToggle: () => Promise<void> | void;
  fullWidth?: boolean;
}

export function LockToggleButton({
  status,
  loading,
  onToggle,
  fullWidth = false,
}: LockToggleButtonProps) {
  const inFlightRef = useRef(false);
  const isLocked = status === 'locked';

  const handleClick = async () => {
    if (loading || inFlightRef.current) return;
    inFlightRef.current = true;
    try {
      await onToggle();
    } finally {
      inFlightRef.current = false;
    }
  };

  return (
    <button
      type="button"
      disabled={loading}
      aria-busy={loading}
      onClick={handleClick}
      className={`inline-flex items-center justify-center gap-2 rounded-lg px-4 py-2 text-sm font-semibold shadow-sm transition focus:outline-none focus:ring-2 focus:ring-offset-2 disabled:cursor-not-allowed disabled:opacity-60 dark:focus:ring-offset-slate-900 ${
        fullWidth ? 'w-full' : ''
      } ${
        isLocked
          ? 'bg-amber-600 text-white hover:bg-amber-500 focus:ring-amber-500'
          : 'bg-emerald-600 text-white hover:bg-emerald-500 focus:ring-emerald-500'
      }`}
    >
      {loading ? (
        <>
          <Loader2 className="h-4 w-4 animate-spin" />
          <span>{isLocked ? 'Unlocking...' : 'Locking...'}</span>
        </>
      ) : isLocked ? (
        <>
          <LockOpen className="h-4 w-4" />
          <span>Unlock</span>
        </>
      ) : (
        <>
          <Lock className="h-4 w-4" />
          <span>Lock</span>
        </>
      )}
    </button>
  );
}
