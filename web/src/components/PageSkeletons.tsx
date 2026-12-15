import { Box, Flex, Grid, HStack, Stack } from 'styled-system/jsx';
import { Card, Skeleton, SkeletonCircle, SkeletonText } from '@/components/ui';

export function LockListSkeleton() {
  return (
    <Stack gap="6" aria-busy="true" aria-label="Loading smart padlocks">
      {/* 4 KPI summary cards */}
      <Grid columns={{ base: 2, sm: 4 }} gap="3">
        {[0, 1, 2, 3].map((i) => (
          <Card.Root key={i} variant="outline">
            <Card.Body p="4" gap="2">
              <Skeleton h="3.5" w="24" />
              <Skeleton h="7" w="14" />
            </Card.Body>
          </Card.Root>
        ))}
      </Grid>

      {/* Search + filter toolbar */}
      <Flex direction={{ base: 'column', md: 'row' }} gap="3">
        <Skeleton h="10" flex="1" borderRadius="l2" />
        <HStack gap="1.5">
          {[0, 1, 2, 3].map((i) => (
            <Skeleton key={i} h="10" w="16" borderRadius="l2" />
          ))}
        </HStack>
      </Flex>

      {/* 6 Padlock cards (3-column responsive grid) */}
      <Grid columns={{ base: 1, md: 2, lg: 3 }} gap="4">
        {[0, 1, 2, 3, 4, 5].map((i) => (
          <Card.Root key={i} variant="outline">
            <Card.Header pb="3">
              <Flex align="flex-start" justify="space-between" gap="3">
                <Stack gap="2" flex="1">
                  <Skeleton h="5" w="70%" />
                  <HStack gap="1.5">
                    <Skeleton h="5" w="20" borderRadius="l1" />
                    <Skeleton h="5" w="28" borderRadius="l1" />
                  </HStack>
                </Stack>
                <Skeleton h="6" w="20" borderRadius="full" />
              </Flex>
            </Card.Header>
            <Card.Body pb="4" gap="3">
              <Stack gap="1.5">
                <Flex justify="space-between">
                  <Skeleton h="3.5" w="16" />
                  <Skeleton h="3.5" w="10" />
                </Flex>
                <Skeleton h="2" w="full" borderRadius="full" />
              </Stack>
              <HStack gap="1.5">
                <Skeleton h="5" w="20" borderRadius="full" />
                <Skeleton h="5" w="16" borderRadius="full" />
                <Skeleton h="5" w="20" borderRadius="full" />
              </HStack>
              <Flex justify="space-between" pt="1">
                <Skeleton h="3.5" w="16" />
                <Skeleton h="3.5" w="24" />
              </Flex>
            </Card.Body>
            <Card.Footer pt="0" gap="2">
              <Skeleton h="9" flex="1" borderRadius="l2" />
              <Skeleton h="9" w="24" borderRadius="l2" />
            </Card.Footer>
          </Card.Root>
        ))}
      </Grid>
    </Stack>
  );
}

export function LockDetailSkeleton() {
  return (
    <Stack gap="6" aria-busy="true" aria-label="Loading padlock details">
      {/* Main overview card */}
      <Card.Root variant="outline">
        <Card.Body p="6" gap="5">
          <Flex
            direction={{ base: 'column', md: 'row' }}
            align={{ base: 'flex-start', md: 'center' }}
            justify="space-between"
            gap="4"
          >
            <Stack gap="2.5" flex="1" w="full">
              <HStack gap="2">
                <Skeleton h="7" w="56" />
                <Skeleton h="6" w="20" borderRadius="full" />
              </HStack>
              <HStack gap="2" flexWrap="wrap">
                <Skeleton h="5" w="24" />
                <Skeleton h="5" w="28" />
                <Skeleton h="5" w="24" />
                <Skeleton h="5" w="20" />
              </HStack>
            </Stack>
            <Skeleton h="11" w={{ base: 'full', md: '44' }} borderRadius="l2" />
          </Flex>

          <Grid
            columns={{ base: 1, sm: 2 }}
            gap="4"
            pt="5"
            borderTopWidth="1px"
            borderColor="border"
          >
            <Stack gap="2">
              <Skeleton h="3.5" w="24" />
              <Skeleton h="3" w="full" borderRadius="full" />
            </Stack>
            <Skeleton h="16" w="full" borderRadius="l2" />
          </Grid>
        </Card.Body>
      </Card.Root>

      {/* Smart controls 2-col card */}
      <Card.Root variant="outline">
        <Card.Header pb="4">
          <Flex justify="space-between" align="center">
            <Stack gap="1.5">
              <Skeleton h="5" w="48" />
              <Skeleton h="3.5" w="64" />
            </Stack>
            <Skeleton h="6" w="28" borderRadius="full" />
          </Flex>
        </Card.Header>
        <Card.Body pt="0">
          <Grid columns={{ base: 1, md: 2 }} gap="4">
            {[0, 1, 2, 3].map((i) => (
              <Box
                key={i}
                p="4"
                borderRadius="l2"
                bg="gray.subtle.bg"
                borderWidth="1px"
                borderColor="border"
              >
                <Flex justify="space-between" align="center" mb="3">
                  <Stack gap="1.5" flex="1">
                    <Skeleton h="4" w="36" />
                    <Skeleton h="3" w="52" />
                  </Stack>
                  <Skeleton h="6" w="11" borderRadius="full" />
                </Flex>
                <Skeleton h="8" w="full" borderRadius="l2" />
              </Box>
            ))}
          </Grid>
        </Card.Body>
      </Card.Root>

      {/* Hardware health & shared access */}
      <Grid columns={{ base: 1, lg: 2 }} gap="5">
        {[0, 1].map((i) => (
          <Card.Root key={i} variant="outline">
            <Card.Body p="5" gap="3">
              <Skeleton h="5" w="44" />
              <SkeletonText noOfLines={4} gap="2.5" />
            </Card.Body>
          </Card.Root>
        ))}
      </Grid>
    </Stack>
  );
}

export function ActivityListSkeleton() {
  return (
    <Stack gap="4" aria-busy="true" aria-label="Loading activity log">
      <Grid columns={{ base: 2, sm: 4 }} gap="2.5">
        {[0, 1, 2, 3].map((i) => (
          <Box
            key={i}
            p="3"
            borderRadius="l2"
            bg="gray.subtle.bg"
            borderWidth="1px"
            borderColor="border"
          >
            <Skeleton h="3" w="20" mb="2" />
            <Skeleton h="6" w="10" />
          </Box>
        ))}
      </Grid>

      <Stack gap="0" divideY="1px" divideColor="border">
        {[0, 1, 2, 3].map((i) => (
          <Flex key={i} align="flex-start" justify="space-between" gap="3" py="3.5">
            <HStack gap="3" flex="1">
              <SkeletonCircle w="9" h="9" />
              <Stack gap="1.5" flex="1">
                <HStack gap="2">
                  <Skeleton h="4" w="28" />
                  <Skeleton h="4" w="20" borderRadius="full" />
                  <Skeleton h="4" w="20" borderRadius="full" />
                </HStack>
                <Skeleton h="3.5" w="65%" />
                <Skeleton h="3" w="45%" />
              </Stack>
            </HStack>
            <Stack gap="1" align="flex-end">
              <Skeleton h="3.5" w="28" />
              <Skeleton h="3" w="14" />
            </Stack>
          </Flex>
        ))}
      </Stack>
    </Stack>
  );
}

export function AutomationsSkeleton() {
  return (
    <Stack gap="4" aria-busy="true" aria-label="Loading automations">
      <Card.Root variant="outline">
        <Card.Body p="4" gap="3">
          <Skeleton h="5" w="48" />
          <Grid columns={{ base: 1, md: 3 }} gap="2.5">
            {[0, 1, 2].map((i) => (
              <Box
                key={i}
                p="3"
                borderRadius="l2"
                bg="gray.subtle.bg"
                borderWidth="1px"
                borderColor="border"
              >
                <SkeletonText noOfLines={3} gap="2" />
              </Box>
            ))}
          </Grid>
        </Card.Body>
      </Card.Root>

      {[0, 1, 2].map((i) => (
        <Card.Root key={i} variant="outline">
          <Card.Body p="4">
            <Flex justify="space-between" align="center" gap="4">
              <HStack gap="3" flex="1">
                <Skeleton h="8" w="8" borderRadius="l2" />
                <Stack gap="2" flex="1">
                  <Skeleton h="4" w="44" />
                  <HStack gap="1.5">
                    <Skeleton h="5" w="24" borderRadius="full" />
                    <Skeleton h="5" w="32" borderRadius="full" />
                    <Skeleton h="5" w="24" borderRadius="full" />
                  </HStack>
                </Stack>
              </HStack>
              <HStack gap="2">
                <Skeleton h="7" w="20" borderRadius="l2" />
                <Skeleton h="6" w="10" borderRadius="full" />
              </HStack>
            </Flex>
          </Card.Body>
        </Card.Root>
      ))}
    </Stack>
  );
}

export function AlertsSkeleton() {
  return (
    <Stack gap="3" aria-busy="true" aria-label="Loading notifications">
      {[0, 1, 2, 3].map((i) => (
        <Card.Root key={i} variant="outline">
          <Card.Body p="4">
            <Flex justify="space-between" align="flex-start" gap="3">
              <HStack gap="3" flex="1">
                <Skeleton h="9" w="9" borderRadius="l2" />
                <Stack gap="1.5" flex="1">
                  <HStack gap="2">
                    <Skeleton h="4" w="52" />
                    <Skeleton h="4" w="16" borderRadius="full" />
                  </HStack>
                  <Skeleton h="3.5" w="80%" />
                  <Skeleton h="3" w="40%" />
                </Stack>
              </HStack>
              <Skeleton h="8" w="24" borderRadius="l2" />
            </Flex>
          </Card.Body>
        </Card.Root>
      ))}
    </Stack>
  );
}

export function RouteFallbackSkeleton() {
  return (
    <Stack gap="6" py="2" aria-busy="true" aria-label="Loading view">
      <Flex justify="space-between" align="center">
        <Stack gap="2">
          <Skeleton h="7" w="48" />
          <Skeleton h="4" w="72" />
        </Stack>
        <HStack gap="2">
          <Skeleton h="9" w="24" borderRadius="l2" />
          <Skeleton h="9" w="28" borderRadius="l2" />
        </HStack>
      </Flex>
      <LockListSkeleton />
    </Stack>
  );
}
