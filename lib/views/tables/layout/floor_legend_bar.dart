import 'package:flutter/material.dart';
import 'table_layout_model.dart';

class FloorLegendBar extends StatelessWidget {
  const FloorLegendBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0D101B), // Dark navy-black canvas container
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF262D3D), width: 1),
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
          const Divider(color: Color(0xFF262D3D), height: 1),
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
                      color: const Color(0xFF161B26),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: const Color(0xFF3E4759), width: 1.2),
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
                      color: const Color(0xFF161B26),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF3E4759), width: 1.2),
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
                      color: const Color(0xFF161B26),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFF3E4759), width: 1.2),
                    ),
                    child: Center(
                      child: Container(
                        width: 14,
                        height: 2,
                        color: const Color(0xFF333C4D),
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
                      color: const Color(0xFF161B26),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: const Color(0xFF3E4759), width: 1.2),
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
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.5),
                blurRadius: 4,
                spreadRadius: 0.5,
              ),
            ],
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0xFFD1D5DB),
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
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: Color(0xFF9CA3AF),
          ),
        ),
      ],
    );
  }
}
