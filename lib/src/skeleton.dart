import 'package:material_ui/material_ui.dart';

/// Pulsing placeholder rows, shown while the first page loads.
///
/// It holds still when the device asks for reduced motion.
class TransactionListSkeleton extends StatefulWidget {
  const TransactionListSkeleton({
    super.key,
    this.rows = 8,
    this.semanticLabel = 'Loading transactions',
  });

  final int rows;
  final String semanticLabel;

  @override
  State<TransactionListSkeleton> createState() =>
      _TransactionListSkeletonState();
}

class _TransactionListSkeletonState extends State<TransactionListSkeleton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final _opacity = Tween<double>(begin: 1, end: 0.45).animate(_pulse);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semanticLabel,
      liveRegion: true,
      child: FadeTransition(
        opacity: _opacity,
        child: ListView.builder(
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.rows,
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const _Bone(width: 44, height: 44, radius: 14),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Uneven widths look more like real names.
                      _Bone(width: 100 + (index * 37) % 60, height: 14),
                      const SizedBox(height: 8),
                      _Bone(width: 70 + (index * 23) % 40, height: 11),
                    ],
                  ),
                ),
                _Bone(width: 60 + (index * 17) % 24, height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Bone extends StatelessWidget {
  const _Bone({required this.width, required this.height, this.radius = 6});

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}
