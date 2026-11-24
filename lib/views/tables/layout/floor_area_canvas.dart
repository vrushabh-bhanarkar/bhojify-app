import 'package:flutter/material.dart';
import 'table_layout_model.dart';
import 'restaurant_table_node.dart';

class FloorAreaCanvas extends StatelessWidget {
  final String areaName;
  final List<RestaurantTableData> tables;
  final Function(RestaurantTableData)? onTableTap;
  final double canvasWidth;
  final double canvasHeight;

  const FloorAreaCanvas({
    super.key,
    required this.areaName,
    required this.tables,
    this.onTableTap,
    this.canvasWidth = 760,
    this.canvasHeight = 420,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header: Area Title + High-contrast white badge pill with table count
        _buildSectionHeader(),
        const SizedBox(height: 10),

        // Floor Plan Canvas Container (dark navy-black #0D101B, border #262D3D)
        Container(
          width: double.infinity,
          height: 380,
          decoration: BoxDecoration(
            color: const Color(0xFF0D101B), // Dark navy-black canvas
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF262D3D), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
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
                  painter: _FloorGridPainter(),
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
                            color: const Color(0xFF161B26).withValues(alpha: 0.7),
                          ),
                        ),
                      ),

                      // All Rendered Table Nodes
                      ...tables.map(
                        (t) => RestaurantTableNode(
                          table: t,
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
                    color: const Color(0xFF131720).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF262D3D), width: 1),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.pinch_outlined, size: 12, color: Color(0xFF9CA3AF)),
                      SizedBox(width: 4),
                      Text(
                        'Pinch to zoom',
                        style: TextStyle(fontSize: 10, color: Color(0xFF9CA3AF), fontWeight: FontWeight.w500),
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
    return Row(
      children: [
        Text(
          areaName,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '${tables.length} Table',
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
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF171D2A).withValues(alpha: 0.6)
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
