import 'package:flutter/material.dart';

class TooltipTourStep {
  final GlobalKey targetKey;
  final IconData icon;
  final String title;
  final String description;

  const TooltipTourStep({
    required this.targetKey,
    required this.icon,
    required this.title,
    required this.description,
  });
}

class OnboardingTooltipTour {
  static OverlayEntry? _activeEntry;

  static bool get isShowing => _activeEntry != null;

  static void show({
    required BuildContext context,
    required List<TooltipTourStep> steps,
    required VoidCallback onComplete,
  }) {
    if (steps.isEmpty || _activeEntry != null) return;

    final overlay = Overlay.of(context, rootOverlay: true);
    var currentIndex = 0;

    late OverlayEntry entry;
    void finish() {
      if (_activeEntry == entry) {
        entry.remove();
        _activeEntry = null;
      }
      onComplete();
    }

    entry = OverlayEntry(
      builder: (overlayContext) {
        return _TooltipOverlayContent(
          steps: steps,
          currentIndex: currentIndex,
          onNext: () {
            if (currentIndex < steps.length - 1) {
              currentIndex++;
              entry.markNeedsBuild();
            } else {
              finish();
            }
          },
          onSkip: finish,
        );
      },
    );

    _activeEntry = entry;
    overlay.insert(entry);
  }
}

class _TooltipOverlayContent extends StatelessWidget {
  final List<TooltipTourStep> steps;
  final int currentIndex;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  const _TooltipOverlayContent({
    required this.steps,
    required this.currentIndex,
    required this.onNext,
    required this.onSkip,
  });

  Rect? _getTargetRect(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final pos = box.localToGlobal(Offset.zero);
    return (pos & box.size).inflate(6);
  }

  @override
  Widget build(BuildContext context) {
    final step = steps[currentIndex];
    final targetRect = _getTargetRect(step.targetKey);
    final screen = MediaQuery.of(context).size;
    final padding = MediaQuery.of(context).padding;
    final primary = Theme.of(context).colorScheme.primary;
    final cardColor = Theme.of(context).cardTheme.color ??
        Theme.of(context).colorScheme.surface;
    final isLast = currentIndex == steps.length - 1;

    final showAbove = targetRect == null
        ? false
        : targetRect.center.dy > screen.height * 0.55;

    final double? cardTop = showAbove
        ? null
        : (targetRect != null
            ? (targetRect.bottom + 14).clamp(padding.top + 16, screen.height - 220)
            : screen.height * 0.35);

    final double? cardBottom = showAbove
        ? ((screen.height - targetRect.top) + 14)
            .clamp(padding.bottom + 16, screen.height - 220)
        : null;

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // Dimmed background with spotlight hole
          Positioned.fill(
            child: GestureDetector(
              onTap: onNext,
              child: CustomPaint(
                painter: _SpotlightPainter(
                  targetRect: targetRect,
                  overlayColor: Colors.black.withOpacity(0.62),
                ),
              ),
            ),
          ),

          // Tooltip card
          Positioned(
            left: 20,
            right: 20,
            top: cardTop,
            bottom: cardBottom,
            child: Material(
              elevation: 10,
              borderRadius: BorderRadius.circular(18),
              color: cardColor,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: primary.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(step.icon, color: primary, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            step.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: primary.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${currentIndex + 1} / ${steps.length}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      step.description,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: onSkip,
                          child: const Text('Lewati'),
                        ),
                        FilledButton.icon(
                          onPressed: onNext,
                          icon: Icon(
                            isLast
                                ? Icons.check_rounded
                                : Icons.arrow_forward_rounded,
                            size: 18,
                          ),
                          label: Text(isLast ? 'Selesai' : 'Lanjut'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? targetRect;
  final Color overlayColor;

  _SpotlightPainter({
    required this.targetRect,
    required this.overlayColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fullPath = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    if (targetRect == null) {
      canvas.drawPath(fullPath, Paint()..color = overlayColor);
      return;
    }

    final holeRRect = RRect.fromRectAndRadius(
      targetRect!,
      const Radius.circular(18),
    );
    final holePath = Path()..addRRect(holeRRect);
    final combined = Path.combine(PathOperation.difference, fullPath, holePath);

    canvas.drawPath(combined, Paint()..color = overlayColor);
    canvas.drawRRect(
      holeRRect,
      Paint()
        ..color = Colors.white.withOpacity(0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.overlayColor != overlayColor;
  }
}
