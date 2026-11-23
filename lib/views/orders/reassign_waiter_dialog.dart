import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/storage_service.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/orders_provider.dart';

class ReassignWaiterDialog extends StatefulWidget {
  final OrderModel order;

  const ReassignWaiterDialog({super.key, required this.order});

  @override
  State<ReassignWaiterDialog> createState() => _ReassignWaiterDialogState();
}

class _ReassignWaiterDialogState extends State<ReassignWaiterDialog> {
  int? _selectedWaiterId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedWaiterId = widget.order.waiterId;
  }

  void _save() async {
    final myWaiterId = StorageService.instance.waiterUser?.id ?? context.read<AuthProvider>().currentWaiter?.id;
    if (_selectedWaiterId != myWaiterId && _selectedWaiterId != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ Waiters cannot assign or reassign orders to other staff members.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    final ordersProvider = context.read<OrdersProvider>();
    final success = await ordersProvider.updateOrderWaiter(
      widget.order.id,
      _selectedWaiterId,
    );

    if (mounted) {
      setState(() => _isSaving = false);
      if (success) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Order waiter assignment updated!'),
            backgroundColor: AppColors.brandPrimary,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final availableWaiters = context.watch<AuthProvider>().availableWaiters;
    final myWaiterId = StorageService.instance.waiterUser?.id ?? context.read<AuthProvider>().currentWaiter?.id;
    final isDark = context.isDarkMode;
    final isAssignedToOther = widget.order.waiterId != null && widget.order.waiterId != myWaiterId;

    return Dialog(
      backgroundColor: context.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: context.cardBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.swap_horiz,
                  color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.order.waiterName != null
                        ? 'Order Assignment: ${widget.order.orderNumber}'
                        : 'Claim Order: ${widget.order.orderNumber}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.textPrimaryColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Table: ${widget.order.tableNumber} • Currently: ${widget.order.waiterName ?? 'Unassigned'}',
              style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
            ),
            const SizedBox(height: 12),

            if (isAssignedToOther) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withAlpha(isDark ? 30 : 15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFEF4444).withAlpha(80)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 16, color: Color(0xFFEF4444)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Waiters cannot reassign orders to other staff members. Only managers can reassign active orders.',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            Text(
              'Assigned Staff:',
              style: TextStyle(fontWeight: FontWeight.w600, color: context.textPrimaryColor),
            ),
            const SizedBox(height: 8),

            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 250),
              child: RadioGroup<int>(
                groupValue: _selectedWaiterId,
                onChanged: (val) {
                  if (!isAssignedToOther) {
                    setState(() => _selectedWaiterId = val);
                  }
                },
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: availableWaiters.length,
                  itemBuilder: (context, index) {
                    final waiter = availableWaiters[index];
                    final isSelected = _selectedWaiterId == waiter.id;
                    final isMe = waiter.id == myWaiterId;

                    return RadioListTile<int>(
                      value: waiter.id,
                      fillColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                            : context.textMutedColor,
                      ),
                      title: Text(
                        '${waiter.name}${isMe ? ' (You)' : ''}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: context.textPrimaryColor,
                        ),
                      ),
                      subtitle: Text(
                        'Code: ${waiter.code ?? 'W-${waiter.id}'}',
                        style: TextStyle(color: context.textSecondaryColor),
                      ),
                      selected: isSelected,
                    );
                  },
                ),
              ),
            ),

            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: (_isSaving || isAssignedToOther || (_selectedWaiterId != myWaiterId && _selectedWaiterId != null))
                      ? null
                      : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                    foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(widget.order.waiterId == null ? 'Claim Order' : 'Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
