import { Lock, LockOpen } from 'lucide-react';
import { Badge, Icon } from '@/components/ui';
import type { LockStatus } from '@/types/lock';

interface StatusBadgeProps {
  status: LockStatus;
  size?: 'sm' | 'md';
}

export function StatusBadge({ status, size = 'sm' }: StatusBadgeProps) {
  const isLocked = status === 'locked';

  return (
    <Badge
      variant="subtle"
      size={size === 'md' ? 'lg' : 'md'}
      colorPalette={isLocked ? 'green' : 'amber'}
      borderRadius="full"
    >
      <Icon size={size === 'md' ? 'sm' : 'xs'}>
        {isLocked ? <Lock /> : <LockOpen />}
      </Icon>
      {isLocked ? 'Locked' : 'Unlocked'}
    </Badge>
  );
}
