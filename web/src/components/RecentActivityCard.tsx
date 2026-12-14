import { useMemo, useState } from 'react';
import { Portal } from '@ark-ui/react/portal';
import { parseDate, type DateValue } from '@ark-ui/react/date-picker';
import {
  Activity,
  AlertCircle,
  ArrowUpDown,
  Battery,
  Calendar,
  CalendarClock,
  ChevronLeft,
  ChevronRight,
  Download,
  Fingerprint,
  Hand,
  KeyRound,
  Lock,
  LockOpen,
  Nfc,
  Radar,
  Search,
  Signal,
  User,
  Workflow,
  X,
} from 'lucide-react';
import { Box, Center, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import {
  Alert,
  Badge,
  Button,
  Card,
  Code,
  DatePicker,
  Icon,
  IconButton,
  Input,
  InputGroup,
  Spinner,
  Text,
  toaster,
} from '@/components/ui';
import { formatRelativeTime, formatTimestamp } from '@/lib/validation';
import type { ActivityMethod, ActivitySource, LockActivity } from '@/types/lock';

type ActionFilter = 'all' | 'locked' | 'unlocked';
type MethodFilter = 'all' | 'manual' | 'automated' | 'hardware';
type TimeRangeFilter = 'all' | '24h' | '7d';
type SortOption =
  | 'time_desc'
  | 'time_asc'
  | 'locked_first'
  | 'unlocked_first'
  | 'method_asc'
  | 'actor_asc';

const METHOD_META: Record<
  ActivityMethod,
  { label: string; palette: 'gray' | 'indigo' | 'blue' | 'amber' | 'green' }
> = {
  manual: { label: 'Manual', palette: 'gray' },
  schedule: { label: 'Schedule', palette: 'indigo' },
  automation: { label: 'IF-THEN Rule', palette: 'indigo' },
  uwb: { label: 'UWB Hands-Free', palette: 'blue' },
  biometric: { label: 'Touch ID', palette: 'green' },
  nfc: { label: 'NFC Badge', palette: 'blue' },
  pin: { label: 'Guest PIN', palette: 'amber' },
};

const SOURCE_LABEL: Record<ActivitySource, string> = {
  web: 'Web Console',
  mobile: 'Mobile App',
  padlock: 'Padlock HW',
  automation: 'Automation Engine',
};

const SORT_OPTIONS: ReadonlyArray<{ value: SortOption; label: string }> = [
  { value: 'time_desc', label: 'Newest' },
  { value: 'time_asc', label: 'Oldest' },
  { value: 'locked_first', label: 'Locked first' },
  { value: 'unlocked_first', label: 'Unlocked first' },
  { value: 'method_asc', label: 'Method (A–Z)' },
  { value: 'actor_asc', label: 'Actor (A–Z)' },
];

function MethodIcon({ method }: { method: ActivityMethod }) {
  switch (method) {
    case 'schedule':
      return <CalendarClock />;
    case 'automation':
      return <Workflow />;
    case 'uwb':
      return <Radar />;
    case 'biometric':
      return <Fingerprint />;
    case 'nfc':
      return <Nfc />;
    case 'pin':
      return <KeyRound />;
    default:
      return <Hand />;
  }
}

interface RecentActivityCardProps {
  lockName: string;
  lockSerial: string;
  activities: LockActivity[];
  loading: boolean;
  error: string | null;
  currentUserId?: string;
}

function toIsoDayKey(date: Date): string {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

function dateValueToLocalDate(dv: DateValue): Date {
  return new Date(dv.year, dv.month - 1, dv.day);
}

function formatDateValueShort(dv: DateValue): string {
  return dateValueToLocalDate(dv).toLocaleDateString('en-US', {
    month: 'short',
    day: 'numeric',
  });
}

export function RecentActivityCard({
  lockName,
  lockSerial,
  activities,
  loading,
  error,
  currentUserId,
}: RecentActivityCardProps) {
  const [searchQuery, setSearchQuery] = useState('');
  const [actionFilter, setActionFilter] = useState<ActionFilter>('all');
  const [methodFilter, setMethodFilter] = useState<MethodFilter>('all');
  const [timeRange, setTimeRange] = useState<TimeRangeFilter>('all');
  const [calendarValue, setCalendarValue] = useState<DateValue[]>([]);
  const [sortBy, setSortBy] = useState<SortOption>('time_desc');
  const [showAll, setShowAll] = useState(false);

  const eventCountByDay = useMemo(() => {
    const counts = new Map<string, number>();
    for (const item of activities) {
      if (!item.createdAt) continue;
      const key = toIsoDayKey(item.createdAt);
      counts.set(key, (counts.get(key) ?? 0) + 1);
    }
    return counts;
  }, [activities]);

  const calendarRangeLabel = useMemo(() => {
    if (calendarValue.length === 0) return 'Calendar';
    if (calendarValue.length === 1) {
      return dateValueToLocalDate(calendarValue[0]).toLocaleDateString(
        'en-US',
        { month: 'short', day: 'numeric', year: 'numeric' },
      );
    }
    const [first, second] = calendarValue;
    const d1 = dateValueToLocalDate(first);
    const d2 = dateValueToLocalDate(second);
    const [start, end] = d1 <= d2 ? [first, second] : [second, first];
    if (toIsoDayKey(d1) === toIsoDayKey(d2)) {
      return d1.toLocaleDateString('en-US', {
        month: 'short',
        day: 'numeric',
        year: 'numeric',
      });
    }
    return `${formatDateValueShort(start)} – ${formatDateValueShort(end)}`;
  }, [calendarValue]);

  const todayPreset = useMemo(() => {
    const now = new Date();
    const today = parseDate(toIsoDayKey(now));
    const yest = new Date(now);
    yest.setDate(now.getDate() - 1);
    const last7 = new Date(now);
    last7.setDate(now.getDate() - 6);
    return {
      today: [today] as DateValue[],
      yesterday: [parseDate(toIsoDayKey(yest))] as DateValue[],
      last7: [parseDate(toIsoDayKey(last7)), today] as DateValue[],
    };
  }, []);

  const summary = useMemo(() => {
    const lockedCount = activities.filter((a) => a.action === 'locked').length;
    const unlockedCount = activities.length - lockedCount;
    const automatedCount = activities.filter(
      (a) => a.method === 'schedule' || a.method === 'automation',
    ).length;
    return {
      total: activities.length,
      lockedCount,
      unlockedCount,
      automatedCount,
    };
  }, [activities]);

  const filteredAndSorted = useMemo(() => {
    const nowMs = Date.now();
    const q = searchQuery.trim().toLowerCase();

    const filtered = activities.filter((item) => {
      if (actionFilter !== 'all' && item.action !== actionFilter) return false;

      if (methodFilter === 'manual' && item.method !== 'manual') return false;
      if (
        methodFilter === 'automated' &&
        item.method !== 'schedule' &&
        item.method !== 'automation'
      ) {
        return false;
      }
      if (
        methodFilter === 'hardware' &&
        !['uwb', 'biometric', 'nfc', 'pin'].includes(item.method)
      ) {
        return false;
      }

      if (calendarValue.length > 0) {
        if (!item.createdAt) return false;
        const first = dateValueToLocalDate(calendarValue[0]);
        const second =
          calendarValue.length > 1
            ? dateValueToLocalDate(calendarValue[1])
            : first;
        const start = new Date(
          Math.min(first.getTime(), second.getTime()),
        );
        start.setHours(0, 0, 0, 0);
        const end = new Date(Math.max(first.getTime(), second.getTime()));
        end.setHours(23, 59, 59, 999);
        const ts = item.createdAt.getTime();
        if (ts < start.getTime() || ts > end.getTime()) return false;
      } else if (timeRange !== 'all' && item.createdAt) {
        const diffMs = nowMs - item.createdAt.getTime();
        if (timeRange === '24h' && diffMs > 24 * 60 * 60 * 1000) return false;
        if (timeRange === '7d' && diffMs > 7 * 24 * 60 * 60 * 1000) return false;
      }

      if (q) {
        const haystack = [
          item.action,
          item.by,
          item.actorName ?? '',
          item.note ?? '',
          item.ruleName ?? '',
          METHOD_META[item.method]?.label ?? item.method,
          SOURCE_LABEL[item.source] ?? item.source,
        ]
          .join(' ')
          .toLowerCase();
        if (!haystack.includes(q)) return false;
      }

      return true;
    });

    const getTime = (item: LockActivity) =>
      item.createdAt ? item.createdAt.getTime() : 0;
    const getActor = (item: LockActivity) =>
      (item.actorName || item.by || '').toLowerCase();

    return [...filtered].sort((a, b) => {
      switch (sortBy) {
        case 'time_asc':
          return getTime(a) - getTime(b);
        case 'locked_first': {
          const cmp =
            (a.action === 'locked' ? 0 : 1) - (b.action === 'locked' ? 0 : 1);
          return cmp !== 0 ? cmp : getTime(b) - getTime(a);
        }
        case 'unlocked_first': {
          const cmp =
            (a.action === 'unlocked' ? 0 : 1) -
            (b.action === 'unlocked' ? 0 : 1);
          return cmp !== 0 ? cmp : getTime(b) - getTime(a);
        }
        case 'method_asc': {
          const cmp = (METHOD_META[a.method]?.label ?? a.method).localeCompare(
            METHOD_META[b.method]?.label ?? b.method,
          );
          return cmp !== 0 ? cmp : getTime(b) - getTime(a);
        }
        case 'actor_asc': {
          const cmp = getActor(a).localeCompare(getActor(b));
          return cmp !== 0 ? cmp : getTime(b) - getTime(a);
        }
        case 'time_desc':
        default:
          return getTime(b) - getTime(a);
      }
    });
  }, [
    activities,
    actionFilter,
    methodFilter,
    timeRange,
    calendarValue,
    searchQuery,
    sortBy,
  ]);

  const visibleItems = showAll
    ? filteredAndSorted
    : filteredAndSorted.slice(0, 10);

  const hasActiveFilters =
    searchQuery.trim() !== '' ||
    actionFilter !== 'all' ||
    methodFilter !== 'all' ||
    timeRange !== 'all' ||
    calendarValue.length > 0 ||
    sortBy !== 'time_desc';

  const handleExportCsv = () => {
    if (filteredAndSorted.length === 0) return;
    const header = [
      'Timestamp',
      'Action',
      'Method',
      'Source',
      'Actor',
      'UID',
      'Battery (%)',
      'Signal (dBm)',
      'Note',
    ];
    const escapeCell = (val: string) =>
      `"${val.replace(/"/g, '""')}"`;
    const rows = filteredAndSorted.map((item) =>
      [
        item.createdAt ? item.createdAt.toISOString() : '',
        item.action,
        METHOD_META[item.method]?.label ?? item.method,
        SOURCE_LABEL[item.source] ?? item.source,
        item.actorName ?? '',
        item.by,
        item.batteryAtTime !== undefined ? String(item.batteryAtTime) : '',
        item.signalAtTime !== undefined ? String(item.signalAtTime) : '',
        item.note ?? '',
      ]
        .map(escapeCell)
        .join(','),
    );
    const csv = [header.join(','), ...rows].join('\n');
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `${lockSerial.toLowerCase()}-activity-log.csv`;
    a.click();
    URL.revokeObjectURL(url);

    toaster.create({
      type: 'success',
      title: 'Activity log exported',
      description: `Downloaded ${filteredAndSorted.length} events for "${lockName}" as CSV.`,
      closable: true,
    });
  };

  return (
    <Card.Root variant="outline">
      <Card.Header pb="4">
        <Flex align="center" justify="space-between" gap="3" flexWrap="wrap">
          <Stack gap="0.5">
            <HStack gap="2.5">
              <Icon size="md" color="indigo.11">
                <Activity />
              </Icon>
              <Card.Title>Recent Activity &amp; Audit Log</Card.Title>
            </HStack>
            <Card.Description>
              Filter, sort, and inspect padlock lock/unlock telemetry with
              method, actor, and signal snapshots
            </Card.Description>
          </Stack>

          <HStack gap="2">
            <Badge variant="subtle" size="sm" colorPalette="gray">
              Showing {visibleItems.length} of {filteredAndSorted.length}
            </Badge>
            <Button
              size="xs"
              variant="outline"
              colorPalette="gray"
              disabled={filteredAndSorted.length === 0}
              onClick={handleExportCsv}
            >
              <Icon size="xs">
                <Download />
              </Icon>
              Export CSV
            </Button>
          </HStack>
        </Flex>
      </Card.Header>

      <Card.Body pt="0" gap="4">
        {/* Summary Metrics */}
        {!loading && !error && activities.length > 0 && (
          <Grid columns={{ base: 2, sm: 4 }} gap="2.5">
            <Box
              p="3"
              borderRadius="l2"
              bg="gray.subtle.bg"
              borderWidth="1px"
              borderColor="border"
            >
              <Text fontSize="xs" color="fg.muted">
                Total Logged
              </Text>
              <Text fontSize="lg" fontWeight="bold">
                {summary.total}
              </Text>
            </Box>
            <Box
              p="3"
              borderRadius="l2"
              bg="green.subtle.bg"
              borderWidth="1px"
              borderColor="border"
            >
              <Text fontSize="xs" color="green.11">
                Locked Events
              </Text>
              <Text fontSize="lg" fontWeight="bold" color="green.11">
                {summary.lockedCount}
              </Text>
            </Box>
            <Box
              p="3"
              borderRadius="l2"
              bg="amber.subtle.bg"
              borderWidth="1px"
              borderColor="border"
            >
              <Text fontSize="xs" color="amber.11">
                Unlocked Events
              </Text>
              <Text fontSize="lg" fontWeight="bold" color="amber.11">
                {summary.unlockedCount}
              </Text>
            </Box>
            <Box
              p="3"
              borderRadius="l2"
              bg="indigo.subtle.bg"
              borderWidth="1px"
              borderColor="border"
            >
              <Text fontSize="xs" color="indigo.11">
                Automated / Sched.
              </Text>
              <Text fontSize="lg" fontWeight="bold" color="indigo.11">
                {summary.automatedCount}
              </Text>
            </Box>
          </Grid>
        )}

        {/* Search + Filter + Sort Toolbar */}
        {!loading && !error && activities.length > 0 && (
          <Stack
            gap="3"
            p="3.5"
            borderRadius="l2"
            bg="gray.subtle.bg"
            borderWidth="1px"
            borderColor="border"
          >
            <Flex
              direction={{ base: 'column', md: 'row' }}
              gap="2.5"
              align={{ base: 'stretch', md: 'center' }}
            >
              <Box flex="1">
                <InputGroup
                  w="full"
                  startElement={
                    <Icon size="xs" color="fg.subtle">
                      <Search />
                    </Icon>
                  }
                  endElement={
                    searchQuery ? (
                      <IconButton
                        variant="plain"
                        size="xs"
                        colorPalette="gray"
                        onClick={() => setSearchQuery('')}
                        aria-label="Clear activity search"
                        pointerEvents="auto"
                      >
                        <Icon size="xs">
                          <X />
                        </Icon>
                      </IconButton>
                    ) : undefined
                  }
                >
                  <Input
                    size="sm"
                    bg="gray.surface.bg"
                    value={searchQuery}
                    onChange={(e) => setSearchQuery(e.target.value)}
                    placeholder="Search actor, method, rule name, or note..."
                  />
                </InputGroup>
              </Box>

              {/* Time Range Filter + Park UI DatePicker Calendar */}
              <HStack gap="1.5" flexWrap="wrap">
                {(
                  [
                    { value: 'all', label: 'All Time' },
                    { value: '24h', label: '24h' },
                    { value: '7d', label: '7d' },
                  ] as const
                ).map((item) => {
                  const isActive =
                    calendarValue.length === 0 && timeRange === item.value;
                  return (
                    <Button
                      key={item.value}
                      size="xs"
                      variant={isActive ? 'solid' : 'outline'}
                      colorPalette={isActive ? 'indigo' : 'gray'}
                      onClick={() => {
                        setCalendarValue([]);
                        setTimeRange(item.value);
                      }}
                    >
                      {item.label}
                    </Button>
                  );
                })}

                <DatePicker.Root
                  selectionMode="range"
                  value={calendarValue}
                  onValueChange={(details) => {
                    setCalendarValue(details.value);
                    if (details.value.length > 0) {
                      setTimeRange('all');
                    }
                  }}
                  positioning={{ placement: 'bottom-end' }}
                >
                  <DatePicker.Control>
                    <DatePicker.Trigger asChild>
                      <Button
                        size="xs"
                        variant={
                          calendarValue.length > 0 ? 'solid' : 'outline'
                        }
                        colorPalette={
                          calendarValue.length > 0 ? 'indigo' : 'gray'
                        }
                      >
                        <Icon size="xs">
                          <Calendar />
                        </Icon>
                        {calendarRangeLabel}
                      </Button>
                    </DatePicker.Trigger>
                    {calendarValue.length > 0 && (
                      <DatePicker.ClearTrigger asChild>
                        <IconButton
                          size="xs"
                          variant="outline"
                          colorPalette="gray"
                          aria-label="Clear calendar filter"
                        >
                          <Icon size="xs">
                            <X />
                          </Icon>
                        </IconButton>
                      </DatePicker.ClearTrigger>
                    )}
                  </DatePicker.Control>

                  <Portal>
                    <DatePicker.Positioner>
                      <DatePicker.Content>
                        <HStack
                          gap="1"
                          flexWrap="wrap"
                          pb="2"
                          borderBottomWidth="1px"
                          borderColor="border"
                        >
                          <DatePicker.PresetTrigger
                            value={todayPreset.today}
                            asChild
                          >
                            <Button
                              size="xs"
                              variant="subtle"
                              colorPalette="indigo"
                            >
                              Today
                            </Button>
                          </DatePicker.PresetTrigger>
                          <DatePicker.PresetTrigger
                            value={todayPreset.yesterday}
                            asChild
                          >
                            <Button
                              size="xs"
                              variant="subtle"
                              colorPalette="gray"
                            >
                              Yesterday
                            </Button>
                          </DatePicker.PresetTrigger>
                          <DatePicker.PresetTrigger
                            value={todayPreset.last7}
                            asChild
                          >
                            <Button
                              size="xs"
                              variant="subtle"
                              colorPalette="gray"
                            >
                              Last 7d
                            </Button>
                          </DatePicker.PresetTrigger>
                        </HStack>

                        {/* Day View */}
                        <DatePicker.View view="day">
                          <DatePicker.Context>
                            {(api) => (
                              <>
                                <DatePicker.ViewControl>
                                  <DatePicker.PrevTrigger asChild>
                                    <IconButton
                                      variant="plain"
                                      size="xs"
                                      colorPalette="gray"
                                      aria-label="Previous month"
                                    >
                                      <Icon size="sm">
                                        <ChevronLeft />
                                      </Icon>
                                    </IconButton>
                                  </DatePicker.PrevTrigger>
                                  <DatePicker.ViewTrigger asChild>
                                    <Button
                                      variant="plain"
                                      size="xs"
                                      colorPalette="gray"
                                    >
                                      <DatePicker.RangeText />
                                    </Button>
                                  </DatePicker.ViewTrigger>
                                  <DatePicker.NextTrigger asChild>
                                    <IconButton
                                      variant="plain"
                                      size="xs"
                                      colorPalette="gray"
                                      aria-label="Next month"
                                    >
                                      <Icon size="sm">
                                        <ChevronRight />
                                      </Icon>
                                    </IconButton>
                                  </DatePicker.NextTrigger>
                                </DatePicker.ViewControl>

                                <DatePicker.Table>
                                  <DatePicker.TableHead>
                                    <DatePicker.TableRow>
                                      {api.weekDays.map((weekDay, idx) => (
                                        <DatePicker.TableHeader key={idx}>
                                          {weekDay.narrow}
                                        </DatePicker.TableHeader>
                                      ))}
                                    </DatePicker.TableRow>
                                  </DatePicker.TableHead>
                                  <DatePicker.TableBody>
                                    {api.weeks.map((week, wIdx) => (
                                      <DatePicker.TableRow key={wIdx}>
                                        {week.map((day, dIdx) => {
                                          const dayKey = `${day.year}-${String(day.month).padStart(2, '0')}-${String(day.day).padStart(2, '0')}`;
                                          const evCount =
                                            eventCountByDay.get(dayKey) ?? 0;
                                          return (
                                            <DatePicker.TableCell
                                              key={dIdx}
                                              value={day}
                                            >
                                              <DatePicker.TableCellTrigger
                                                title={
                                                  evCount > 0
                                                    ? `${evCount} ${evCount === 1 ? 'event' : 'events'} on ${dayKey}`
                                                    : undefined
                                                }
                                              >
                                                <Stack
                                                  gap="0"
                                                  align="center"
                                                  justify="center"
                                                >
                                                  <Box as="span" lineHeight="1">
                                                    {day.day}
                                                  </Box>
                                                  {evCount > 0 && (
                                                    <Box
                                                      w="1.5"
                                                      h="1.5"
                                                      mt="0.5"
                                                      borderRadius="full"
                                                      bg="green.9"
                                                    />
                                                  )}
                                                </Stack>
                                              </DatePicker.TableCellTrigger>
                                            </DatePicker.TableCell>
                                          );
                                        })}
                                      </DatePicker.TableRow>
                                    ))}
                                  </DatePicker.TableBody>
                                </DatePicker.Table>
                              </>
                            )}
                          </DatePicker.Context>
                        </DatePicker.View>

                        {/* Month View */}
                        <DatePicker.View view="month">
                          <DatePicker.Context>
                            {(api) => (
                              <>
                                <DatePicker.ViewControl>
                                  <DatePicker.PrevTrigger asChild>
                                    <IconButton
                                      variant="plain"
                                      size="xs"
                                      colorPalette="gray"
                                      aria-label="Previous year"
                                    >
                                      <Icon size="sm">
                                        <ChevronLeft />
                                      </Icon>
                                    </IconButton>
                                  </DatePicker.PrevTrigger>
                                  <DatePicker.ViewTrigger asChild>
                                    <Button
                                      variant="plain"
                                      size="xs"
                                      colorPalette="gray"
                                    >
                                      <DatePicker.RangeText />
                                    </Button>
                                  </DatePicker.ViewTrigger>
                                  <DatePicker.NextTrigger asChild>
                                    <IconButton
                                      variant="plain"
                                      size="xs"
                                      colorPalette="gray"
                                      aria-label="Next year"
                                    >
                                      <Icon size="sm">
                                        <ChevronRight />
                                      </Icon>
                                    </IconButton>
                                  </DatePicker.NextTrigger>
                                </DatePicker.ViewControl>
                                <DatePicker.Table>
                                  <DatePicker.TableBody>
                                    {api
                                      .getMonthsGrid({
                                        columns: 4,
                                        format: 'short',
                                      })
                                      .map((months, mIdx) => (
                                        <DatePicker.TableRow key={mIdx}>
                                          {months.map((month, cIdx) => (
                                            <DatePicker.TableCell
                                              key={cIdx}
                                              value={month.value}
                                            >
                                              <DatePicker.TableCellTrigger>
                                                {month.label}
                                              </DatePicker.TableCellTrigger>
                                            </DatePicker.TableCell>
                                          ))}
                                        </DatePicker.TableRow>
                                      ))}
                                  </DatePicker.TableBody>
                                </DatePicker.Table>
                              </>
                            )}
                          </DatePicker.Context>
                        </DatePicker.View>

                        {/* Year View */}
                        <DatePicker.View view="year">
                          <DatePicker.Context>
                            {(api) => (
                              <>
                                <DatePicker.ViewControl>
                                  <DatePicker.PrevTrigger asChild>
                                    <IconButton
                                      variant="plain"
                                      size="xs"
                                      colorPalette="gray"
                                      aria-label="Previous decade"
                                    >
                                      <Icon size="sm">
                                        <ChevronLeft />
                                      </Icon>
                                    </IconButton>
                                  </DatePicker.PrevTrigger>
                                  <DatePicker.ViewTrigger asChild>
                                    <Button
                                      variant="plain"
                                      size="xs"
                                      colorPalette="gray"
                                    >
                                      <DatePicker.RangeText />
                                    </Button>
                                  </DatePicker.ViewTrigger>
                                  <DatePicker.NextTrigger asChild>
                                    <IconButton
                                      variant="plain"
                                      size="xs"
                                      colorPalette="gray"
                                      aria-label="Next decade"
                                    >
                                      <Icon size="sm">
                                        <ChevronRight />
                                      </Icon>
                                    </IconButton>
                                  </DatePicker.NextTrigger>
                                </DatePicker.ViewControl>
                                <DatePicker.Table>
                                  <DatePicker.TableBody>
                                    {api
                                      .getYearsGrid({ columns: 4 })
                                      .map((years, yIdx) => (
                                        <DatePicker.TableRow key={yIdx}>
                                          {years.map((year, cIdx) => (
                                            <DatePicker.TableCell
                                              key={cIdx}
                                              value={year.value}
                                            >
                                              <DatePicker.TableCellTrigger>
                                                {year.label}
                                              </DatePicker.TableCellTrigger>
                                            </DatePicker.TableCell>
                                          ))}
                                        </DatePicker.TableRow>
                                      ))}
                                  </DatePicker.TableBody>
                                </DatePicker.Table>
                              </>
                            )}
                          </DatePicker.Context>
                        </DatePicker.View>

                        <Flex
                          align="center"
                          justify="space-between"
                          pt="2"
                          borderTopWidth="1px"
                          borderColor="border"
                        >
                          <HStack gap="1.5">
                            <Box
                              w="2"
                              h="2"
                              borderRadius="full"
                              bg="green.9"
                            />
                            <Text fontSize="xs" color="fg.muted">
                              Has activity · Pick 1 day or range
                            </Text>
                          </HStack>
                          {calendarValue.length > 0 && (
                            <Button
                              size="xs"
                              variant="plain"
                              colorPalette="indigo"
                              onClick={() => setCalendarValue([])}
                            >
                              Clear
                            </Button>
                          )}
                        </Flex>
                      </DatePicker.Content>
                    </DatePicker.Positioner>
                  </Portal>
                </DatePicker.Root>
              </HStack>
            </Flex>

            {/* Filter Chips: Action & Method */}
            <Flex
              align="center"
              justify="space-between"
              gap="2.5"
              flexWrap="wrap"
            >
              <HStack gap="1.5" flexWrap="wrap">
                {(
                  [
                    { value: 'all', label: 'All Actions' },
                    { value: 'locked', label: 'Locked' },
                    { value: 'unlocked', label: 'Unlocked' },
                  ] as const
                ).map((item) => (
                  <Button
                    key={item.value}
                    size="xs"
                    variant={actionFilter === item.value ? 'subtle' : 'outline'}
                    colorPalette={
                      actionFilter === item.value ? 'indigo' : 'gray'
                    }
                    onClick={() => setActionFilter(item.value)}
                  >
                    {item.label}
                  </Button>
                ))}

                <Box w="1px" h="4" bg="border" mx="1" />

                {(
                  [
                    { value: 'all', label: 'All Triggers' },
                    { value: 'manual', label: 'Manual' },
                    { value: 'automated', label: 'Automation' },
                    { value: 'hardware', label: 'Hardware' },
                  ] as const
                ).map((item) => (
                  <Button
                    key={item.value}
                    size="xs"
                    variant={methodFilter === item.value ? 'subtle' : 'outline'}
                    colorPalette={
                      methodFilter === item.value ? 'blue' : 'gray'
                    }
                    onClick={() => setMethodFilter(item.value)}
                  >
                    {item.label}
                  </Button>
                ))}
              </HStack>

              {hasActiveFilters && (
                <Button
                  size="xs"
                  variant="plain"
                  colorPalette="indigo"
                  onClick={() => {
                    setSearchQuery('');
                    setActionFilter('all');
                    setMethodFilter('all');
                    setTimeRange('all');
                    setCalendarValue([]);
                    setSortBy('time_desc');
                  }}
                >
                  Reset filters
                </Button>
              )}
            </Flex>

            {/* Sort Bar */}
            <Flex
              align="center"
              gap="2"
              flexWrap="wrap"
              pt="2"
              borderTopWidth="1px"
              borderColor="border"
            >
              <HStack gap="1.5">
                <Icon size="xs" color="fg.muted">
                  <ArrowUpDown />
                </Icon>
                <Text fontSize="xs" fontWeight="semibold" color="fg.muted">
                  Sort by:
                </Text>
              </HStack>
              <HStack gap="1.5" flexWrap="wrap">
                {SORT_OPTIONS.map((opt) => (
                  <Button
                    key={opt.value}
                    size="xs"
                    variant={sortBy === opt.value ? 'solid' : 'outline'}
                    colorPalette={sortBy === opt.value ? 'indigo' : 'gray'}
                    onClick={() => setSortBy(opt.value)}
                  >
                    {opt.label}
                  </Button>
                ))}
              </HStack>
            </Flex>
          </Stack>
        )}

        {/* Content */}
        {loading ? (
          <Center py="10">
            <HStack gap="2.5">
              <Spinner size="sm" colorPalette="indigo" />
              <Text fontSize="sm" color="fg.muted">
                Loading activity log...
              </Text>
            </HStack>
          </Center>
        ) : error ? (
          <Alert.Root status="error" variant="surface">
            <Alert.Indicator>
              <AlertCircle />
            </Alert.Indicator>
            <Alert.Content>
              <Alert.Description>{error}</Alert.Description>
            </Alert.Content>
          </Alert.Root>
        ) : activities.length === 0 ? (
          <Center
            py="10"
            borderRadius="l2"
            borderWidth="1px"
            borderStyle="dashed"
            borderColor="border"
          >
            <Text fontSize="sm" color="fg.muted">
              No activity recorded yet. Lock, unlock, or run an automation to
              see events here.
            </Text>
          </Center>
        ) : filteredAndSorted.length === 0 ? (
          <Center
            py="8"
            borderRadius="l2"
            borderWidth="1px"
            borderStyle="dashed"
            borderColor="border"
          >
            <Stack align="center" gap="2">
              <Text fontSize="sm" color="fg.muted">
                No activity matches your current filters.
              </Text>
              <Button
                size="xs"
                variant="outline"
                colorPalette="indigo"
                onClick={() => {
                  setSearchQuery('');
                  setActionFilter('all');
                  setMethodFilter('all');
                  setTimeRange('all');
                  setCalendarValue([]);
                }}
              >
                Clear filters
              </Button>
            </Stack>
          </Center>
        ) : (
          <Stack gap="0" divideY="1px" divideColor="border">
            {visibleItems.map((item) => {
              const isLockedAction = item.action === 'locked';
              const isCurrentUser =
                currentUserId === item.by && item.method === 'manual';
              const methodInfo = METHOD_META[item.method] ?? METHOD_META.manual;
              const sourceLabel = SOURCE_LABEL[item.source] ?? item.source;

              return (
                <Flex
                  key={item.id}
                  direction={{ base: 'column', sm: 'row' }}
                  align={{ base: 'flex-start', sm: 'flex-start' }}
                  justify="space-between"
                  gap="3"
                  py="3.5"
                >
                  <HStack gap="3" alignItems="flex-start" flex="1" minW="0">
                    <Flex
                      h="9"
                      w="9"
                      mt="0.5"
                      flexShrink="0"
                      align="center"
                      justify="center"
                      borderRadius="full"
                      bg={isLockedAction ? 'green.subtle.bg' : 'amber.subtle.bg'}
                      color={isLockedAction ? 'green.11' : 'amber.11'}
                    >
                      <Icon size="sm">
                        {isLockedAction ? <Lock /> : <LockOpen />}
                      </Icon>
                    </Flex>

                    <Stack gap="1" flex="1" minW="0">
                      <HStack gap="1.5" flexWrap="wrap">
                        <Text
                          fontSize="sm"
                          fontWeight="semibold"
                          textTransform="capitalize"
                        >
                          Padlock {item.action}
                        </Text>
                        <Badge
                          size="sm"
                          variant="subtle"
                          colorPalette={methodInfo.palette}
                        >
                          <Icon size="xs">
                            <MethodIcon method={item.method} />
                          </Icon>
                          {methodInfo.label}
                        </Badge>
                        <Badge size="sm" variant="outline" colorPalette="gray">
                          {sourceLabel}
                        </Badge>
                      </HStack>

                      {item.note && (
                        <Text fontSize="xs" color="fg.default">
                          {item.note}
                        </Text>
                      )}

                      <HStack gap="2" flexWrap="wrap">
                        <HStack gap="1">
                          <Icon size="xs" color="fg.subtle">
                            <User />
                          </Icon>
                          <Text fontSize="xs" fontWeight="medium" color="fg.muted">
                            {item.actorName || item.by}
                          </Text>
                        </HStack>
                        {isCurrentUser && (
                          <Badge
                            variant="subtle"
                            size="sm"
                            colorPalette="indigo"
                          >
                            You
                          </Badge>
                        )}
                        {item.actorName && (
                          <Code size="sm" variant="plain">
                            {item.by.slice(0, 10)}…
                          </Code>
                        )}
                        {item.batteryAtTime !== undefined && (
                          <HStack gap="1">
                            <Icon size="xs" color="fg.subtle">
                              <Battery />
                            </Icon>
                            <Text fontSize="xs" color="fg.muted">
                              {item.batteryAtTime}%
                            </Text>
                          </HStack>
                        )}
                        {item.signalAtTime !== undefined && (
                          <HStack gap="1">
                            <Icon size="xs" color="fg.subtle">
                              <Signal />
                            </Icon>
                            <Text fontSize="xs" color="fg.muted">
                              {item.signalAtTime} dBm
                            </Text>
                          </HStack>
                        )}
                      </HStack>
                    </Stack>
                  </HStack>

                  <Stack
                    gap="0.5"
                    pl={{ base: '12', sm: '0' }}
                    textAlign={{ base: 'left', sm: 'right' }}
                    flexShrink="0"
                  >
                    <Text fontSize="xs" fontWeight="medium">
                      {formatTimestamp(item.createdAt)}
                    </Text>
                    <Text fontSize="xs" color="fg.muted">
                      {formatRelativeTime(item.createdAt)}
                    </Text>
                  </Stack>
                </Flex>
              );
            })}
          </Stack>
        )}

        {filteredAndSorted.length > 10 && (
          <Center pt="1">
            <Button
              size="xs"
              variant="outline"
              colorPalette="gray"
              onClick={() => setShowAll((prev) => !prev)}
            >
              {showAll
                ? 'Show latest 10'
                : `Show all ${filteredAndSorted.length} matching events`}
            </Button>
          </Center>
        )}
      </Card.Body>
    </Card.Root>
  );
}
