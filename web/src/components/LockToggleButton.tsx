import { useRef } from 'react';
import { Lock, LockOpen } from 'lucide-react';
import { Button, Icon } from '@/components/ui';
import type { LockStatus } from '@/types/lock';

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
    <Button
      type="button"
      variant="solid"
      size="md"
      colorPalette={isLocked ? 'amber' : 'green'}
      loading={loading}
      loadingText={isLocked ? 'Unlocking...' : 'Locking...'}
      onClick={handleClick}
      w={fullWidth ? 'full' : undefined}
    >
      <Icon size="sm">{isLocked ? <LockOpen /> : <Lock />}</Icon>
      {isLocked ? 'Unlock' : 'Lock'}
    </Button>
  );
}
