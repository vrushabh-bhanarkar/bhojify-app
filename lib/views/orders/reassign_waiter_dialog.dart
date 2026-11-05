import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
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
    final isDark = context.isDarkMode;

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
                    'Reassign Waiter: ${widget.order.orderNumber}',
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
            const SizedBox(height: 16),
            Text(
              'Select Waiter:',
              style: TextStyle(fontWeight: FontWeight.w600, color: context.textPrimaryColor),
            ),
            const SizedBox(height: 8),

            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 250),
              child: RadioGroup<int>(
                groupValue: _selectedWaiterId,
                onChanged: (val) {
                  setState(() => _selectedWaiterId = val);
                },
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: availableWaiters.length,
                  itemBuilder: (context, index) {
                    final waiter = availableWaiters[index];
                    final isSelected = _selectedWaiterId == waiter.id;

                    return RadioListTile<int>(
                      value: waiter.id,
                      fillColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                            : context.textMutedColor,
                      ),
                      title: Text(
                        waiter.name,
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
                  onPressed: _isSaving ? null : _save,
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
                      : const Text('Confirm Reassign'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
