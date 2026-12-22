import 'package:flutter/material.dart';
import 'table_layout_model.dart';
import 'restaurant_table_node.dart';

class FloorAreaCanvas extends StatelessWidget {
  final String areaName;
  final List<RestaurantTableData> tables;
  final Function(RestaurantTableData)? onTableTap;
  final double canvasWidth;
  final double canvasHeight;
  final bool darkMode;

  const FloorAreaCanvas({
    super.key,
    required this.areaName,
    required this.tables,
    this.onTableTap,
    this.canvasWidth = 760,
    this.canvasHeight = 420,
    this.darkMode = true,
  });

  @override
  Widget build(BuildContext context) {
    // Calculate required canvas boundaries dynamically from tables
    double maxX = canvasWidth;
    double maxY = canvasHeight;
    for (final t in tables) {
      if (t.x + t.width + 40 > maxX) maxX = t.x + t.width + 40;
      if (t.y + t.height + 40 > maxY) maxY = t.y + t.height + 40;
    }

    final canvasBg = darkMode ? const Color(0xFF0D101B) : const Color(0xFFF1F5F9);
    final canvasBorder = darkMode ? const Color(0xFF262D3D) : const Color(0xFFCBD5E1);
    final gridColor = darkMode ? const Color(0xFF171D2A) : const Color(0xFFE2E8F0);
    final watermarkColor = darkMode
        ? const Color(0xFF161B26).withValues(alpha: 0.7)
        : const Color(0xFFCBD5E1).withValues(alpha: 0.5);
    final hintBg = darkMode
        ? const Color(0xFF131720).withValues(alpha: 0.85)
        : Colors.white.withValues(alpha: 0.9);
    final hintText = darkMode ? const Color(0xFF9CA3AF) : const Color(0xFF64748B);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header: Area Title + table count badge
        _buildSectionHeader(),
        const SizedBox(height: 10),

        // Floor Plan Canvas Container
        Container(
          width: double.infinity,
          height: 360,
          decoration: BoxDecoration(
            color: canvasBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: canvasBorder, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: darkMode ? 0.4 : 0.06),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              // Subtle architectural grid background
              Positioned.fill(
                child: CustomPaint(
                  painter: _FloorGridPainter(gridColor: gridColor),
                ),
              ),

              // Interactive 2D Canvas with Pinch-to-Zoom (0.6x to 2.5x) and Panning
              InteractiveViewer(
                minScale: 0.6,
                maxScale: 2.5,
                boundaryMargin: const EdgeInsets.all(50),
                constrained: false,
                child: SizedBox(
                  width: maxX,
                  height: maxY,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Ambient Floor Area Label Watermark
                      Positioned(
                        right: 24,
                        bottom: 16,
                        child: Text(
                          areaName.toUpperCase(),
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            color: watermarkColor,
                          ),
                        ),
                      ),

                      // All Rendered Table Nodes
                      ...tables.map(
                        (t) => RestaurantTableNode(
                          table: t,
                          darkMode: darkMode,
                          onTap: () => onTableTap?.call(t),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Floating Mobile Helper Chip: Pinch to zoom & pan hint
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: hintBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: canvasBorder, width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.pinch_outlined, size: 12, color: hintText),
                      const SizedBox(width: 4),
                      Text(
                        'Pinch to zoom',
                        style: TextStyle(fontSize: 10, color: hintText, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader() {
    final countLabel = '${tables.length} ${tables.length == 1 ? 'Table' : 'Tables'}';
    return Row(
      children: [
        Text(
          areaName,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: darkMode ? Colors.white : const Color(0xFF0F172A),
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
          decoration: BoxDecoration(
            color: darkMode ? Colors.white : const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            countLabel,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0D101B),
            ),
          ),
        ),
      ],
    );
  }
}

class _FloorGridPainter extends CustomPainter {
  final Color gridColor;

  _FloorGridPainter({this.gridColor = const Color(0xFF171D2A)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = gridColor.withValues(alpha: 0.6)
      ..strokeWidth = 1.0;

    const double step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FloorGridPainter oldDelegate) => oldDelegate.gridColor != gridColor;
}
