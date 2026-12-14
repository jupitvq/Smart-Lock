import { useRef } from 'react';
import { Lock, LockOpen, Timer } from 'lucide-react';
import { Button, Icon } from '@/components/ui';
import type { LockStatus } from '@/types/lock';

interface LockToggleButtonProps {
  status: LockStatus;
  loading: boolean;
  cooldownSeconds?: number;
  onToggle: () => Promise<void> | void;
  fullWidth?: boolean;
}

export function LockToggleButton({
  status,
  loading,
  cooldownSeconds = 0,
  onToggle,
  fullWidth = false,
}: LockToggleButtonProps) {
  const inFlightRef = useRef(false);
  const isLocked = status === 'locked';
  const coolingDown = cooldownSeconds > 0;

  const handleClick = async () => {
    if (loading || coolingDown || inFlightRef.current) return;
    inFlightRef.current = true;
    try {
      await onToggle();
    } finally {
      inFlightRef.current = false;
    }
  };

  return (
    <Button
      type="button"
      variant={coolingDown ? 'outline' : 'solid'}
      size="md"
      colorPalette={coolingDown ? 'gray' : isLocked ? 'amber' : 'green'}
      loading={loading}
      disabled={loading || coolingDown}
      loadingText={isLocked ? 'Unlocking...' : 'Locking...'}
      onClick={handleClick}
      w={fullWidth ? 'full' : undefined}
    >
      {coolingDown ? (
        <>
          <Icon size="sm">
            <Timer />
          </Icon>
          Cooldown ({cooldownSeconds}s)
        </>
      ) : (
        <>
          <Icon size="sm">{isLocked ? <LockOpen /> : <Lock />}</Icon>
          {isLocked ? 'Unlock' : 'Lock'}
        </>
      )}
    </Button>
  );
}
