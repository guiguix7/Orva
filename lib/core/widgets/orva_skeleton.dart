import 'package:flutter/material.dart';

import '../theme/orva_theme.dart';

/// Applies a calm pulse to a group of skeleton placeholders while data loads.
class SkeletonPulse extends StatefulWidget {
  const SkeletonPulse({super.key, required this.child});

  final Widget child;

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  late final Animation<double> _opacity = Tween<double>(
    begin: 0.45,
    end: 0.9,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) {
      return widget.child;
    }
    return FadeTransition(opacity: _opacity, child: widget.child);
  }
}

/// One placeholder shape used by the Orva skeleton loading states.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    required this.height,
    this.width,
    this.radius = 12,
  });

  final double height;
  final double? width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark
        ? OrvaColors.darkBorder.withValues(alpha: 0.9)
        : OrvaColors.border.withValues(alpha: 0.72);
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Home-shaped body placeholder shared by the startup and Home loading states.
class OrvaSkeletonBody extends StatelessWidget {
  const OrvaSkeletonBody({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonPulse(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SkeletonBox(height: 38, width: 38, radius: 12),
              const SizedBox(width: 10),
              const SkeletonBox(height: 18, width: 64),
              const Spacer(),
              const SkeletonBox(height: 28, width: 28, radius: 9),
              const SizedBox(width: 12),
              const SkeletonBox(height: 28, width: 28, radius: 9),
              const SizedBox(width: 12),
              const SkeletonBox(height: 28, width: 28, radius: 9),
            ],
          ),
          const SizedBox(height: 28),
          const Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(height: 11, width: 150, radius: 6),
          ),
          const SizedBox(height: 14),
          const Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(height: 36, width: 230, radius: 8),
          ),
          const SizedBox(height: 22),
          const SkeletonBox(height: 82, radius: 18),
          const SizedBox(height: 16),
          const SkeletonBox(height: 246, radius: 22),
          const SizedBox(height: 16),
          const SkeletonBox(height: 62, radius: 16),
          const SizedBox(height: 16),
          const SkeletonBox(height: 216, radius: 18),
        ],
      ),
    );
  }
}

/// Full-screen skeleton shown while the local database is opening.
class OrvaStartupSkeleton extends StatelessWidget {
  const OrvaStartupSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: const OrvaSkeletonBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable list placeholder for secondary screens.
class OrvaListSkeleton extends StatelessWidget {
  const OrvaListSkeleton({
    super.key,
    this.itemCount = 4,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 100),
  });

  final int itemCount;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SkeletonPulse(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(height: 12, width: 120, radius: 6),
          ),
          const SizedBox(height: 14),
          for (var index = 0; index < itemCount; index++) ...[
            const SkeletonBox(height: 92, radius: 18),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
