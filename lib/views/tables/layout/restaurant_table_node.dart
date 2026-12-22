import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'table_layout_model.dart';

class RestaurantTableNode extends StatelessWidget {
  final RestaurantTableData table;
  final VoidCallback? onTap;
  final bool darkMode;

  const RestaurantTableNode({
    super.key,
    required this.table,
    this.onTap,
    this.darkMode = true,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: table.x,
      top: table.y,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 1. Perimeter Chairs Layer (Strictly outside table boundary)
          _buildChairsLayer(),

          // 2. Table Surface Shape Layer
          _buildTableSurface(context),

          // 3. Notification Bell Badge Layer (top-right corner offset, non-overlapping)
          if (table.hasNotification) _buildNotificationBadge(),
        ],
      ),
    );
  }

  /// Builds perimeter chairs distributed according to capacity and shape
  Widget _buildChairsLayer() {
    final chairColor = darkMode ? const Color(0xFF333C4D) : const Color(0xFF94A3B8);
    final bolsterBorder = darkMode ? const Color(0xFF262D3D) : const Color(0xFF64748B);
    const chairThickness = 6.0;
    const chairLength = 20.0;
    final chairRadius = BorderRadius.circular(3);

    switch (table.shape) {
      case TableLayoutShape.circle:
        // Circular bar stools: placed strictly outside top and bottom perimeter
        return Positioned.fill(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Top Stool
              Positioned(
                top: -chairThickness - 1,
                left: (table.width - chairLength) / 2,
                child: Container(
                  width: chairLength,
                  height: chairThickness,
                  decoration: BoxDecoration(
                    color: chairColor,
                    borderRadius: chairRadius,
                  ),
                ),
              ),
              // Bottom Stool
              Positioned(
                bottom: -chairThickness - 1,
                left: (table.width - chairLength) / 2,
                child: Container(
                  width: chairLength,
                  height: chairThickness,
                  decoration: BoxDecoration(
                    color: chairColor,
                    borderRadius: chairRadius,
                  ),
                ),
              ),
            ],
          ),
        );

      case TableLayoutShape.sofa:
      case TableLayoutShape.booth:
        // Sofa / Booth: parallel or U-shaped seating bolsters outside the table
        const bolsterThickness = 8.0;
        final bolsterRadius = BorderRadius.circular(5);
        return Positioned.fill(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Left bolster cushion
              Positioned(
                left: -bolsterThickness - 2,
                top: 4,
                bottom: 4,
                child: Container(
                  width: bolsterThickness,
                  decoration: BoxDecoration(
                    color: chairColor,
                    borderRadius: bolsterRadius,
                    border: Border.all(color: bolsterBorder, width: 1),
                  ),
                ),
              ),
              // Right bolster cushion
              Positioned(
                right: -bolsterThickness - 2,
                top: 4,
                bottom: 4,
                child: Container(
                  width: bolsterThickness,
                  decoration: BoxDecoration(
                    color: chairColor,
                    borderRadius: bolsterRadius,
                    border: Border.all(color: bolsterBorder, width: 1),
                  ),
                ),
              ),
            ],
          ),
        );

      case TableLayoutShape.rectangle:
        // Square / Rectangle: chairs distributed along perimeter based on capacity
        return Positioned.fill(
          child: Stack(
            clipBehavior: Clip.none,
            children: _generatePerimeterChairs(chairColor, chairThickness, chairLength, chairRadius),
          ),
        );
    }
  }

  List<Widget> _generatePerimeterChairs(
    Color chairColor,
    double thickness,
    double length,
    BorderRadius radius,
  ) {
    final widgets = <Widget>[];
    final cap = table.capacity;

    int topChairs = 1;
    int bottomChairs = 1;
    bool hasSideChairs = false;

    if (cap <= 2) {
      topChairs = 1;
      bottomChairs = 1;
    } else if (cap <= 4) {
      topChairs = 2;
      bottomChairs = 2;
    } else if (cap <= 6) {
      topChairs = 3;
      bottomChairs = 3;
    } else if (cap <= 8) {
      topChairs = 3;
      bottomChairs = 3;
      hasSideChairs = true;
    } else {
      topChairs = 4;
      bottomChairs = 4;
      hasSideChairs = true;
    }

    // Top Chairs
    for (int i = 0; i < topChairs; i++) {
      final step = table.width / (topChairs + 1);
      final leftPos = step * (i + 1) - (length / 2);
      widgets.add(
        Positioned(
          top: -thickness - 1,
          left: leftPos,
          child: Container(
            width: length,
            height: thickness,
            decoration: BoxDecoration(color: chairColor, borderRadius: radius),
          ),
        ),
      );
    }

    // Bottom Chairs
    for (int i = 0; i < bottomChairs; i++) {
      final step = table.width / (bottomChairs + 1);
      final leftPos = step * (i + 1) - (length / 2);
      widgets.add(
        Positioned(
          bottom: -thickness - 1,
          left: leftPos,
          child: Container(
            width: length,
            height: thickness,
            decoration: BoxDecoration(color: chairColor, borderRadius: radius),
          ),
        ),
      );
    }

    // Side Chairs (Left & Right) for large tables (8P, 10P+)
    if (hasSideChairs) {
      widgets.add(
        Positioned(
          left: -thickness - 1,
          top: (table.height - length) / 2,
          child: Container(
            width: thickness,
            height: length,
            decoration: BoxDecoration(color: chairColor, borderRadius: radius),
          ),
        ),
      );
      widgets.add(
        Positioned(
          right: -thickness - 1,
          top: (table.height - length) / 2,
          child: Container(
            width: thickness,
            height: length,
            decoration: BoxDecoration(color: chairColor, borderRadius: radius),
          ),
        ),
      );
    }

    return widgets;
  }

  /// Builds the main table body surface container
  Widget _buildTableSurface(BuildContext context) {
    final status = table.status;
    final isCircle = table.shape == TableLayoutShape.circle;
    final borderRadius = isCircle ? null : BorderRadius.circular(10);
    final boxShape = isCircle ? BoxShape.circle : BoxShape.rectangle;
    final surfaceFill = darkMode ? const Color(0xFF161B26) : Colors.white;
    final titleColor = darkMode ? Colors.white : const Color(0xFF0F172A);
    final capacityColor = darkMode ? const Color(0xFFD1D5DB) : const Color(0xFF475569);
    final amountColor = darkMode ? const Color(0xFFE5E7EB) : const Color(0xFF334155);
    final lightStatusTextColor = switch (status) {
      TableLayoutStatus.vacant => const Color(0xFF475569),
      TableLayoutStatus.busy => const Color(0xFF15803D),
      TableLayoutStatus.newOrder => const Color(0xFF0369A1),
      TableLayoutStatus.waiterCall => const Color(0xFFB45309),
      TableLayoutStatus.billRequested => const Color(0xFFB91C1C),
      TableLayoutStatus.reserved => const Color(0xFF6D28D9),
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius ?? BorderRadius.circular(table.width / 2),
        splashColor: status.borderColor.withValues(alpha: 0.2),
        highlightColor: status.borderColor.withValues(alpha: 0.1),
        child: Container(
          width: table.width,
          height: table.height,
          decoration: BoxDecoration(
            color: surfaceFill,
            shape: boxShape,
            borderRadius: borderRadius,
            border: Border.all(
              color: status.borderColor,
              width: 1.6,
            ),
            boxShadow: darkMode
                ? status.boxShadows
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          // Strict Inner Safe Padding: guarantees text never collides with chairs
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Line 1: Table ID (e.g., T01, B2)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      table.tableCode,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                        letterSpacing: 0.2,
                      ),
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(height: 1),

                  // Line 2: Capacity (e.g., (2P))
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '(${table.capacity}P)',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: capacityColor,
                      ),
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(height: 1.5),

                  // Line 3: Status label (VACANT, BUSY, NEW ORDER)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      status.label,
                      style: TextStyle(
                        fontSize: 9.0,
                        fontWeight: FontWeight.w800,
                        color: darkMode ? status.statusTextColor : lightStatusTextColor,
                        letterSpacing: 0.4,
                      ),
                      maxLines: 1,
                    ),
                  ),

                  // Line 4 (when active/ordered): Amount
                  if (table.amount != null && table.amount! > 0) ...[
                    const SizedBox(height: 1.5),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        NumberFormat.currency(symbol: '', decimalDigits: 2).format(table.amount),
                        style: TextStyle(
                          fontSize: 10.0,
                          fontWeight: FontWeight.w600,
                          color: amountColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Circular cyan bell icon badge positioned at top-right without overlapping Table ID
  Widget _buildNotificationBadge() {
    return Positioned(
      top: -6,
      right: -6,
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: const Color(0xFF0891B2), // Cyan-600 fill
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF131720), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF06B6D4).withValues(alpha: 0.5),
              blurRadius: 6,
              spreadRadius: 1,
            ),
          ],
        ),
        child: const Center(
          child: Icon(
            Icons.notifications_active,
            size: 11,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
