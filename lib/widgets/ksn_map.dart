import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'ksn_widgets.dart';

/// Normalised (x, y) pin positions of each mock lot on the Negros terrain illustration.
const Map<String, Offset> lotPinPositions = {
  'silay-500': Offset(.60, .24),
  'bacolod-1200': Offset(.44, .40),
  'bago-2400': Offset(.34, .56),
  'valencia-750': Offset(.66, .74),
  'dauin-900': Offset(.54, .86),
};

const _satellite = ColorFilter.matrix(<double>[
  .55, .1, 0, 0, -10, //
  .05, .6, 0, 0, -10,
  0, .05, .45, 0, -10,
  0, 0, 0, 1, 0,
]);
const _street = ColorFilter.matrix(<double>[
  .8, 0, 0, 0, 40, //
  0, .8, 0, 0, 40,
  0, 0, .8, 0, 40,
  0, 0, 0, 1, 0,
]);

/// Terrain map backdrop with positioned lot pins.
class KsnMapCanvas extends StatelessWidget {
  const KsnMapCanvas({
    super.key,
    this.style = MapStyle.terrain,
    this.pinDisplay = PinDisplay.price,
    this.selectedId,
    this.onPinTap,
    this.lotIds,
    this.showPins = true,
    this.singlePinId,
    this.boundaries = false,
  });
  final MapStyle style;
  final PinDisplay pinDisplay;
  final String? selectedId;
  final ValueChanged<String>? onPinTap;
  final List<String>? lotIds;
  final bool showPins, boundaries;

  /// When set, shows one location marker instead of price pins.
  final String? singlePinId;

  @override
  Widget build(BuildContext context) {
    Widget img = Image.asset(Assets.terrainMap, fit: BoxFit.cover, width: double.infinity, height: double.infinity);
    if (style == MapStyle.satellite) img = ColorFiltered(colorFilter: _satellite, child: img);
    if (style == MapStyle.street) img = ColorFiltered(colorFilter: _street, child: img);

    return LayoutBuilder(builder: (context, c) {
      final ids = lotIds ?? lotPinPositions.keys.toList();
      return Stack(clipBehavior: Clip.hardEdge, children: [
        Positioned.fill(child: img),
        if (boundaries)
          Positioned.fill(child: CustomPaint(painter: _BoundaryPainter())),
        if (singlePinId != null)
          Align(
            alignment: Alignment(
              lotPinPositions[singlePinId]!.dx * 2 - 1,
              lotPinPositions[singlePinId]!.dy * 2 - 1,
            ),
            child: const Icon(Icons.location_on, size: 40, color: KsnColors.primary),
          )
        else if (showPins)
          if (pinDisplay == PinDisplay.price)
            for (final id in ids)
              Positioned(
                left: lotPinPositions[id]!.dx * c.maxWidth - 28,
                top: lotPinPositions[id]!.dy * c.maxHeight - 16,
                child: GestureDetector(
                  onTap: onPinTap == null ? null : () => onPinTap!(id),
                  child: KsnPricePin(
                    label: phpShort(lotById(id).pricePhp),
                    selected: id == selectedId,
                  ),
                ),
              )
          else ...[
            Positioned(
              left: .5 * c.maxWidth - 20,
              top: .32 * c.maxHeight - 20,
              child: const _ClusterBubble(count: 12),
            ),
            Positioned(
              left: .6 * c.maxWidth - 20,
              top: .78 * c.maxHeight - 20,
              child: const _ClusterBubble(count: 8),
            ),
          ],
      ]);
    });
  }
}

class KsnPricePin extends StatelessWidget {
  const KsnPricePin({super.key, required this.label, this.selected = false});
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? KsnColors.primary : KsnColors.surface,
          borderRadius: BorderRadius.circular(KsnRadius.full),
          border: Border.all(color: selected ? KsnColors.primary : KsnColors.outlineVariant),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .15), blurRadius: 6, offset: const Offset(0, 2))],
        ),
        child: Text(label, style: KsnText.labelMd.tabular.colored(selected ? Colors.white : KsnColors.onSurface).weight(FontWeight.w600)),
      );
}

class _ClusterBubble extends StatelessWidget {
  const _ClusterBubble({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: KsnColors.secondaryContainer,
          shape: BoxShape.circle,
          border: Border.all(color: KsnColors.warmSand, width: 2),
        ),
        child: Text('$count', style: KsnText.labelLg.colored(KsnColors.onWarmSand)),
      );
}

class _BoundaryPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = KsnColors.primary.withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final e in lotPinPositions.values) {
      final c = Offset(e.dx * size.width, e.dy * size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 54, height: 40), const Radius.circular(4)),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
