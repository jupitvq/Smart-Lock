import { useCallback, useEffect, useState } from 'react';

/**
 * Tracks per-key cooldown countdowns (in whole seconds) so actuator or
 * gimmick buttons cannot be spammed.
 */
export function useCooldown() {
  const [expiresAt, setExpiresAt] = useState<Record<string, number>>({});
  const [now, setNow] = useState<number>(() => Date.now());

  const hasActive = Object.values(expiresAt).some((ts) => ts > now);

  useEffect(() => {
    if (!hasActive) return;
    const id = window.setInterval(() => {
      const current = Date.now();
      setNow(current);
      setExpiresAt((prev) => {
        const next: Record<string, number> = {};
        let changed = false;
        for (const [k, v] of Object.entries(prev)) {
          if (v > current) {
            next[k] = v;
          } else {
            changed = true;
          }
        }
        return changed ? next : prev;
      });
    }, 250);
    return () => window.clearInterval(id);
  }, [hasActive]);

  const startCooldown = useCallback((key: string, seconds: number) => {
    const current = Date.now();
    setNow(current);
    setExpiresAt((prev) => ({
      ...prev,
      [key]: current + seconds * 1000,
    }));
  }, []);

  const getRemaining = useCallback(
    (key: string): number => {
      const end = expiresAt[key];
      if (!end || end <= now) return 0;
      return Math.ceil((end - now) / 1000);
    },
    [expiresAt, now],
  );

  return { startCooldown, getRemaining };
}
