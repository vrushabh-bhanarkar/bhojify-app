import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

class StatusChip extends StatelessWidget {
  final String status;
  final bool showDot;

  const StatusChip({
    super.key,
    required this.status,
    this.showDot = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Color bg;
    Color fg;
    String label;

    switch (status.toLowerCase().trim()) {
      case 'waiting_for_confirmation':
      case 'waiting confirmation':
      case 'pending_confirmation':
      case 'pending confirmation':
      case 'new_order':
      case 'new order':
        fg = isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706);
        bg = fg.withAlpha(isDark ? 45 : 30);
        label = 'New Order';
        break;
      case 'pending':
        fg = isDark ? AppColors.statusPending : const Color(0xFFD97706);
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = 'Pending';
        break;
      case 'attended':
        fg = isDark ? AppColors.statusAttended : const Color(0xFF2563EB);
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = 'Attended';
        break;
      case 'completed':
      case 'served':
        fg = isDark ? AppColors.statusCompleted : const Color(0xFF059669);
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = 'Completed';
        break;
      case 'accepted':
        fg = isDark ? AppColors.brandBase : AppColors.brandPrimary;
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = 'Accepted';
        break;
      case 'confirmed':
        fg = isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = 'Confirmed';
        break;
      case 'placed':
        fg = isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = 'Placed';
        break;
      case 'kot':
        fg = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = 'KOT Active';
        break;
      case 'declined':
      case 'cancelled':
      case 'canceled':
      case 'void':
      case 'voided':
        fg = isDark ? AppColors.statusDeclined : const Color(0xFFDC2626);
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = 'Declined';
        break;
      case 'calling':
        fg = isDark ? AppColors.statusCalling : const Color(0xFFDC2626);
        bg = fg.withAlpha(isDark ? 45 : 28);
        label = 'Calling Waiter';
        break;
      case 'occupied':
      case 'running':
        fg = isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);
        bg = isDark ? const Color(0xFF1E3A8A).withAlpha(120) : const Color(0xFFDBEAFE);
        label = status.toLowerCase() == 'running' ? 'Running' : 'Occupied';
        break;
      case 'vacant':
      case 'available':
      case 'active':
        fg = isDark ? const Color(0xFF34D399) : const Color(0xFF15803D);
        bg = isDark ? const Color(0xFF064E3B).withAlpha(120) : const Color(0xFFDCFCE7);
        label = status.toLowerCase() == 'available' ? 'Available' : (status.toLowerCase() == 'active' ? 'Active' : 'Vacant');
        break;
      case 'reserved':
        fg = isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
        bg = isDark ? const Color(0xFF7F1D1D).withAlpha(120) : const Color(0xFFFEE2E2);
        label = 'Reserved';
        break;
      case 'preparing':
      case 'in kitchen':
      case 'in_kitchen':
      case 'cooking':
        fg = isDark ? AppColors.statusPreparing : const Color(0xFFD97706);
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = 'In Kitchen';
        break;
      case 'ready_to_serve':
      case 'ready to serve':
      case 'ready':
      case 'food_ready':
      case 'food ready':
        fg = isDark ? AppColors.statusReadyToServe : const Color(0xFF0D9488);
        bg = fg.withAlpha(isDark ? 45 : 30);
        label = 'Ready to Serve';
        break;
      case 'bill_requested':
        fg = isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);
        bg = isDark ? const Color(0xFF78350F).withAlpha(140) : const Color(0xFFFEF3C7);
        label = 'Bill Requested';
        break;
      case 'billed':
      case 'payment_due':
        fg = isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);
        bg = isDark ? const Color(0xFF78350F).withAlpha(120) : const Color(0xFFFEF3C7);
        label = status.toLowerCase() == 'billed' ? 'Billed' : 'Payment Due';
        break;
      case 'paid':
        fg = isDark ? AppColors.statusCompleted : const Color(0xFF059669);
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = 'Paid';
        break;
      case 'unpaid':
        fg = isDark ? AppColors.statusPending : const Color(0xFFD97706);
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = 'Unpaid';
        break;
      case 'closed':
      case 'settled':
        fg = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = status.toLowerCase() == 'settled' ? 'Settled' : 'Closed';
        break;
      default:
        fg = isDark ? Colors.grey.shade400 : Colors.grey.shade700;
        bg = fg.withAlpha(isDark ? 35 : 22);
        label = status.replaceAll('_', ' ').toUpperCase();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withAlpha(isDark ? 90 : 80), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: fg,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
