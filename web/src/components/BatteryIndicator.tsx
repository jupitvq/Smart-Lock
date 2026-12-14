import { AlertTriangle, Battery, BatteryLow, BatteryMedium, BatteryFull } from 'lucide-react';
import { isLowBattery } from '../lib/validation';

interface BatteryIndicatorProps {
  battery: number;
  showBar?: boolean;
}

export function BatteryIndicator({ battery, showBar = true }: BatteryIndicatorProps) {
  const clamped = Math.max(0, Math.min(100, Math.round(battery)));
  const low = isLowBattery(clamped);
  const medium = !low && clamped < 50;

  const textColor = low
    ? 'text-red-600 dark:text-red-400'
    : medium
      ? 'text-amber-600 dark:text-amber-400'
      : 'text-emerald-600 dark:text-emerald-400';

  const barColor = low
    ? 'bg-red-500'
    : medium
      ? 'bg-amber-500'
      : 'bg-emerald-500';

  const Icon = low
    ? BatteryLow
    : clamped >= 80
      ? BatteryFull
      : clamped >= 40
        ? BatteryMedium
        : Battery;

  return (
    <div className="flex flex-col gap-1.5">
      <div className={`inline-flex items-center gap-1.5 text-sm font-medium ${textColor}`}>
        <Icon className="h-4 w-4 shrink-0" />
        <span>{clamped}%</span>
        {low && (
          <span className="inline-flex items-center gap-1 rounded-md bg-red-100 px-1.5 py-0.5 text-[11px] font-semibold text-red-700 dark:bg-red-500/20 dark:text-red-300">
            <AlertTriangle className="h-3 w-3" />
            Low
          </span>
        )}
      </div>
      {showBar && (
        <div
          className="h-1.5 w-full overflow-hidden rounded-full bg-slate-200 dark:bg-slate-800"
          role="progressbar"
          aria-valuenow={clamped}
          aria-valuemin={0}
          aria-valuemax={100}
          aria-label={`Battery ${clamped}%`}
        >
          <div
            className={`h-full rounded-full transition-all duration-300 ${barColor}`}
            style={{ width: `${clamped}%` }}
          />
        </div>
      )}
    </div>
  );
}
