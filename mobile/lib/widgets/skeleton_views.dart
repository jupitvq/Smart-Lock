import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Shared pulsing shimmer controller for Material 3 skeleton placeholders.
class _ShimmerScope extends StatefulWidget {
  const _ShimmerScope({required this.child});

  final Widget child;

  @override
  State<_ShimmerScope> createState() => _ShimmerScopeState();
}

class _ShimmerScopeState extends State<_ShimmerScope>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _opacity = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _ShimmerInherited(
      animation: _opacity,
      child: widget.child,
    );
  }
}

class _ShimmerInherited extends InheritedWidget {
  const _ShimmerInherited({
    required this.animation,
    required super.child,
  });

  final Animation<double> animation;

  static Animation<double>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_ShimmerInherited>()
        ?.animation;
  }

  @override
  bool updateShouldNotify(_ShimmerInherited oldWidget) =>
      animation != oldWidget.animation;
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark
        ? const Color(0xFF232838)
        : const Color(0xFFE6EAF2);
    final highlightColor = isDark
        ? const Color(0xFF31384D)
        : const Color(0xFFF3F6FB);
    final animation = _ShimmerInherited.maybeOf(context);

    if (animation == null) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: animation,
      builder: (_, _) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Color.lerp(baseColor, highlightColor, animation.value),
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

class PadlockListSkeleton extends StatelessWidget {
  const PadlockListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg =
        isDark ? SmartHomeColors.darkCard : SmartHomeColors.lightSurface;
    final borderColor =
        isDark ? SmartHomeColors.darkBorder : SmartHomeColors.lightBorder;
    final width = MediaQuery.of(context).size.width;
    final cols = width >= 720 ? 3 : 2;

    return _ShimmerScope(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          // Fleet summary bar skeleton
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: const Row(
              children: [
                SkeletonBox(width: 10, height: 10, radius: 99),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 140, height: 14),
                      SizedBox(height: 6),
                      SkeletonBox(width: 180, height: 11),
                    ],
                  ),
                ),
                SkeletonBox(width: 72, height: 34, radius: 99),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Search bar skeleton
          const SkeletonBox(height: 44, radius: 14),
          const SizedBox(height: 10),

          // Filter chips skeleton
          const Row(
            children: [
              SkeletonBox(width: 56, height: 32, radius: 99),
              SizedBox(width: 8),
              SkeletonBox(width: 96, height: 32, radius: 99),
              SizedBox(width: 8),
              SkeletonBox(width: 92, height: 32, radius: 99),
            ],
          ),
          const SizedBox(height: 14),

          // Compact padlock cards grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 6,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: 148,
            ),
            itemBuilder: (_, _) => Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          SkeletonBox(width: 32, height: 32, radius: 10),
                          SizedBox(width: 8),
                          SkeletonBox(width: 44, height: 13),
                        ],
                      ),
                      SkeletonBox(width: 32, height: 32, radius: 99),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 120, height: 14),
                      SizedBox(height: 6),
                      SkeletonBox(width: 96, height: 11),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SkeletonBox(width: 82, height: 12),
                      SkeletonBox(width: 38, height: 14, radius: 6),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PadlockDetailSkeleton extends StatelessWidget {
  const PadlockDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return _ShimmerScope(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          // Top quick modes row
          Row(
            children: List.generate(
              4,
              (_) => const Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    children: [
                      SkeletonBox(height: 44, radius: 12),
                      SizedBox(height: 6),
                      SkeletonBox(width: 46, height: 11),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Main radial control card skeleton
          const Card(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24, horizontal: 20),
              child: Column(
                children: [
                  SkeletonBox(width: 176, height: 176, radius: 999),
                  SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      SkeletonBox(width: 72, height: 34, radius: 10),
                      SkeletonBox(width: 56, height: 56, radius: 999),
                      SkeletonBox(width: 72, height: 34, radius: 10),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Smart control cards
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 150, height: 15),
                  SizedBox(height: 8),
                  SkeletonBox(height: 12),
                  SizedBox(height: 14),
                  SkeletonBox(height: 36, radius: 12),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 170, height: 15),
                  SizedBox(height: 10),
                  SkeletonBox(height: 68, radius: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ActivityListSkeleton extends StatelessWidget {
  const ActivityListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return _ShimmerScope(
      child: Column(
        children: [
          Row(
            children: List.generate(
              4,
              (i) => Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 3 ? 8 : 0),
                  child: const SkeletonBox(height: 52, radius: 12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: List.generate(
                  4,
                  (i) => Padding(
                    padding: EdgeInsets.only(bottom: i < 3 ? 14 : 0),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 38, height: 38, radius: 12),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  SkeletonBox(width: 112, height: 13),
                                  SkeletonBox(width: 72, height: 11),
                                ],
                              ),
                              SizedBox(height: 6),
                              SkeletonBox(width: 190, height: 11),
                              SizedBox(height: 6),
                              SkeletonBox(width: 140, height: 10),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AutomationsSkeleton extends StatelessWidget {
  const AutomationsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return _ShimmerScope(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          const SkeletonBox(height: 40, radius: 99),
          const SizedBox(height: 14),
          const Row(
            children: [
              Expanded(child: SkeletonBox(height: 58, radius: 14)),
              SizedBox(width: 8),
              Expanded(child: SkeletonBox(height: 58, radius: 14)),
              SizedBox(width: 8),
              Expanded(child: SkeletonBox(height: 58, radius: 14)),
            ],
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Expanded(child: SkeletonBox(height: 40, radius: 99)),
              SizedBox(width: 10),
              Expanded(child: SkeletonBox(height: 40, radius: 99)),
            ],
          ),
          const SizedBox(height: 14),
          ...List.generate(
            3,
            (_) => const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SkeletonBox(width: 36, height: 36, radius: 10),
                          SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SkeletonBox(width: 150, height: 14),
                                SizedBox(height: 5),
                                SkeletonBox(width: 180, height: 11),
                              ],
                            ),
                          ),
                          SkeletonBox(width: 44, height: 24, radius: 99),
                        ],
                      ),
                      SizedBox(height: 10),
                      Row(
                        children: [
                          SkeletonBox(width: 82, height: 22, radius: 99),
                          SizedBox(width: 6),
                          SkeletonBox(width: 110, height: 22, radius: 99),
                          SizedBox(width: 6),
                          SkeletonBox(width: 78, height: 22, radius: 99),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationsSkeleton extends StatelessWidget {
  const NotificationsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return _ShimmerScope(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SkeletonBox(width: 140, height: 16),
              SkeletonBox(width: 96, height: 32, radius: 99),
            ],
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              SkeletonBox(width: 66, height: 32, radius: 99),
              SizedBox(width: 8),
              SkeletonBox(width: 86, height: 32, radius: 99),
              SizedBox(width: 8),
              SkeletonBox(width: 82, height: 32, radius: 99),
            ],
          ),
          const SizedBox(height: 14),
          ...List.generate(
            4,
            (_) => const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 38, height: 38, radius: 12),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(width: 180, height: 14),
                            SizedBox(height: 6),
                            SkeletonBox(height: 12),
                            SizedBox(height: 6),
                            SkeletonBox(width: 120, height: 10),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
