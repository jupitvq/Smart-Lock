import {
  AlertTriangle,
  Battery,
  BatteryFull,
  BatteryLow,
  BatteryMedium,
} from 'lucide-react';
import { HStack, Stack } from 'styled-system/jsx';
import { Badge, Icon, Progress, Text } from '@/components/ui';
import { isLowBattery } from '@/lib/validation';

interface BatteryIndicatorProps {
  battery: number;
  showBar?: boolean;
}

export function BatteryIndicator({
  battery,
  showBar = true,
}: BatteryIndicatorProps) {
  const clamped = Math.max(0, Math.min(100, Math.round(battery)));
  const low = isLowBattery(clamped);
  const medium = !low && clamped < 50;

  const palette = low ? 'red' : medium ? 'amber' : 'green';
  const accentColor = low
    ? 'red.11'
    : medium
      ? 'amber.11'
      : 'green.11';

  const BatteryIcon = low
    ? BatteryLow
    : clamped >= 80
      ? BatteryFull
      : clamped >= 40
        ? BatteryMedium
        : Battery;

  return (
    <Stack gap="1.5" w="full">
      <HStack gap="2" alignItems="center">
        <HStack gap="1.5" color={accentColor}>
          <Icon size="sm">
            <BatteryIcon />
          </Icon>
          <Text fontSize="sm" fontWeight="semibold" color={accentColor}>
            {clamped}%
          </Text>
        </HStack>
        {low && (
          <Badge variant="subtle" size="sm" colorPalette="red" borderRadius="full">
            <Icon size="xs">
              <AlertTriangle />
            </Icon>
            Low
          </Badge>
        )}
      </HStack>
      {showBar && (
        <Progress.Root
          value={clamped}
          min={0}
          max={100}
          size="xs"
          colorPalette={palette}
          w="full"
        >
          <Progress.Track borderRadius="full">
            <Progress.Range borderRadius="full" />
          </Progress.Track>
        </Progress.Root>
      )}
    </Stack>
  );
}
