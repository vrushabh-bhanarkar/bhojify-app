import 'package:flutter/material.dart';
import 'table_layout_model.dart';

class FloorLegendBar extends StatelessWidget {
  final bool darkMode;

  const FloorLegendBar({super.key, this.darkMode = true});

  @override
  Widget build(BuildContext context) {
    final bgColor = darkMode ? const Color(0xFF0D101B) : Colors.white;
    final borderColor = darkMode ? const Color(0xFF262D3D) : const Color(0xFFE2E8F0);
    final shapeFill = darkMode ? const Color(0xFF161B26) : const Color(0xFFF8FAFC);
    final shapeBorder = darkMode ? const Color(0xFF3E4759) : const Color(0xFF94A3B8);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Status Legend Dots
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildStatusDot('Vacant', TableLayoutStatus.vacant.borderColor),
                const SizedBox(width: 14),
                _buildStatusDot('Busy', TableLayoutStatus.busy.borderColor),
                const SizedBox(width: 14),
                _buildStatusDot('New Order', TableLayoutStatus.newOrder.borderColor),
                const SizedBox(width: 14),
                _buildStatusDot('Waiter Call', TableLayoutStatus.waiterCall.borderColor),
                const SizedBox(width: 14),
                _buildStatusDot('Bill Requested', TableLayoutStatus.billRequested.borderColor),
                const SizedBox(width: 14),
                _buildStatusDot('Reserved', TableLayoutStatus.reserved.borderColor),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 8),

          // Row 2: Shape Legend Indicators
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildShapeItem(
                  'Table',
                  Container(
                    width: 16,
                    height: 14,
                    decoration: BoxDecoration(
                      color: shapeFill,
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: shapeBorder, width: 1.2),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                _buildShapeItem(
                  'Bar',
                  Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: shapeFill,
                      shape: BoxShape.circle,
                      border: Border.all(color: shapeBorder, width: 1.2),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                _buildShapeItem(
                  'Sofa',
                  Container(
                    width: 20,
                    height: 13,
                    decoration: BoxDecoration(
                      color: shapeFill,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: shapeBorder, width: 1.2),
                    ),
                    child: Center(
                      child: Container(
                        width: 14,
                        height: 2,
                        color: shapeBorder,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                _buildShapeItem(
                  'Booth',
                  Container(
                    width: 18,
                    height: 14,
                    decoration: BoxDecoration(
                      color: shapeFill,
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: shapeBorder, width: 1.2),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: darkMode
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.5),
                      blurRadius: 4,
                      spreadRadius: 0.5,
                    ),
                  ]
                : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: darkMode ? const Color(0xFFD1D5DB) : const Color(0xFF334155),
          ),
        ),
      ],
    );
  }

  Widget _buildShapeItem(String label, Widget shapeWidget) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        shapeWidget,
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: darkMode ? const Color(0xFF9CA3AF) : const Color(0xFF64748B),
          ),
        ),
      ],
    );
  }
}
