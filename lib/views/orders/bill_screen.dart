import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/storage_service.dart';
import '../../core/utils/date_time_utils.dart';
import '../../models/bill_model.dart';
import '../../providers/tables_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/waiter_requests_provider.dart';
import '../../providers/live_operations_provider.dart';
import '../../widgets/status_chip.dart';

class BillScreen extends StatefulWidget {
  final int orderId;
  const BillScreen({super.key, required this.orderId});

  @override
  State<BillScreen> createState() => _BillScreenState();
}

class _BillScreenState extends State<BillScreen> {
  BillModel? _bill;
  bool _isLoading = true;
  bool _isProcessingPayment = false;
  bool _isPaymentVerificationPending = false;
  bool _isPaymentCompleted = false;

  // Tip selection
  double _tipPercent = 0.0;
  double _tipAmount = 0.0;
  final TextEditingController _customTipController = TextEditingController();
  bool _isCustomTip = false;

  // Payment method & amount
  String _selectedPaymentMethod = 'cash'; // 'cash', 'card', 'upi', 'wallet'
  final TextEditingController _paymentAmountController = TextEditingController();
  final TextEditingController _cashTenderedController = TextEditingController();
  double _changeToReturn = 0.0;

  @override
  void initState() {
    super.initState();
    _loadBill();
  }

  @override
  void dispose() {
    _customTipController.dispose();
    _paymentAmountController.dispose();
    _cashTenderedController.dispose();
    super.dispose();
  }

  Future<void> _loadBill() async {
    setState(() => _isLoading = true);
    final provider = context.read<TablesProvider>();
    final bill = await provider.getOrderBill(widget.orderId);
    if (mounted) {
      setState(() {
        _bill = bill;
        _isLoading = false;
        if (bill != null) {
          _tipPercent = bill.tipPercent;
          _tipAmount = bill.tipAmount;
          _paymentAmountController.text = bill.balanceDue.toStringAsFixed(2);
          _calculateCashChange();
        }
      });
    }
  }

  void _onTipSelected(double percent) {
    setState(() {
      _isCustomTip = false;
      _tipPercent = percent;
      if (_bill != null) {
        final netAmount = (_bill!.subtotal - _bill!.discount).clamp(0.0, double.infinity);
        _tipAmount = (netAmount * (percent / 100));
        _updatePayAmountBasedOnTip();
      }
    });
  }

  void _onCustomTipChanged(String val) {
    final parsed = double.tryParse(val) ?? 0.0;
    setState(() {
      _isCustomTip = true;
      _tipAmount = parsed;
      if (_bill != null && (_bill!.subtotal - _bill!.discount) > 0) {
        final netAmount = (_bill!.subtotal - _bill!.discount).clamp(0.0, double.infinity);
        _tipPercent = ((parsed / netAmount) * 100).roundToDouble();
      } else {
        _tipPercent = 0.0;
      }
      _updatePayAmountBasedOnTip();
    });
  }

  void _updatePayAmountBasedOnTip() {
    if (_bill == null) return;
    final currentPaid = _bill!.paidAmount;
    final currentTotal = (_bill!.subtotal - _bill!.discount + _bill!.tax + _tipAmount);
    final remaining = (currentTotal - currentPaid).clamp(0.0, double.infinity);
    _paymentAmountController.text = remaining.toStringAsFixed(2);
    _calculateCashChange();
  }

  void _calculateCashChange() {
    if (_selectedPaymentMethod != 'cash') {
      _changeToReturn = 0.0;
      return;
    }
    final tendered = double.tryParse(_cashTenderedController.text) ?? 0.0;
    final payAmount = double.tryParse(_paymentAmountController.text) ?? 0.0;
    setState(() {
      _changeToReturn = (tendered - payAmount).clamp(0.0, double.infinity);
    });
  }

  Future<void> _handlePayment() async {
    if (_bill == null) return;
    final payAmount = double.tryParse(_paymentAmountController.text) ?? 0.0;
    if (payAmount <= 0.001) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid payment amount.')),
      );
      return;
    }

    setState(() => _isProcessingPayment = true);
    final provider = context.read<TablesProvider>();

    final baseTotal = _bill!.total > 0.001
        ? (_bill!.total - _bill!.tipAmount + _tipAmount)
        : ((_bill!.subtotal - _bill!.discount).clamp(0.0, double.infinity) + _bill!.tax + _tipAmount);
    final currentDue = (_bill!.balanceDue + (_tipAmount - _bill!.tipAmount)).clamp(0.0, double.infinity);
    final isFullPayment = payAmount >= (currentDue - 0.001) && payAmount >= (baseTotal - _bill!.paidAmount - 0.001);

    final success = await provider.processOrderPayment(
      widget.orderId,
      method: _selectedPaymentMethod,
      amount: payAmount,
      tipAmount: _tipAmount,
      markCompleted: isFullPayment,
    );

    setState(() => _isProcessingPayment = false);

    if (!mounted) return;

    if (success) {
      // Reload updated bill
      final updatedBill = await provider.getOrderBill(widget.orderId);
      if (!mounted) return;
      setState(() {
        _bill = updatedBill;
        if (isFullPayment && (updatedBill?.isFullyPaid ?? false)) {
          _isPaymentCompleted = true;
        }
      });

      final isSettled = updatedBill != null && updatedBill.isFullyPaid;

      if (isSettled) {
        _syncRelatedProviders();
        _showSettlementReceiptDialog(updatedBill, markedCompleted: isFullPayment);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Partial payment of ${StorageService.instance.currencySymbol}${payAmount.toStringAsFixed(2)} recorded! Remaining balance: ${StorageService.instance.currencySymbol}${updatedBill?.balanceDue.toStringAsFixed(2) ?? '0.00'}',
            ),
            backgroundColor: const Color(0xFF059669),
            duration: const Duration(seconds: 4),
          ),
        );
        _paymentAmountController.text = (updatedBill?.balanceDue ?? 0.0).toStringAsFixed(2);
        _cashTenderedController.clear();
        _calculateCashChange();
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.lastErrorMessage ?? 'Failed to process payment. Please verify network/API.'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  void _syncRelatedProviders() {
    try {
      context.read<TablesProvider>().fetchTables();
    } catch (_) {}
    try {
      context.read<OrdersProvider>().fetchOrders(isSilent: true);
    } catch (_) {}
    try {
      context.read<WaiterRequestsProvider>().fetchRequests(isSilent: true);
    } catch (_) {}
    try {
      context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
    } catch (_) {}
  }

  Future<void> _showCompletePaymentSheet(double balanceDue, String currency) async {
    final isDark = context.isDarkMode;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Complete payment',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: context.textPrimaryColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Record full amount due ($currency${balanceDue.toStringAsFixed(2)}) and mark order completed.',
                style: TextStyle(
                  fontSize: 13,
                  color: context.textSecondaryColor,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _handleCompletePaymentWithMethod('cash', balanceDue);
                      },
                      icon: const Icon(Icons.payments_outlined, size: 20),
                      label: const Text(
                        'Cash',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF059669),
                        side: const BorderSide(color: Color(0xFF059669), width: 1.5),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _handleCompletePaymentWithMethod('upi', balanceDue);
                      },
                      icon: const Icon(Icons.qr_code_2_outlined, size: 20),
                      label: const Text(
                        'UPI',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                        foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleCompletePaymentWithMethod(String method, double fullDue) async {
    if (_bill == null) return;
    setState(() {
      _selectedPaymentMethod = method;
      _isProcessingPayment = true;
    });
    final provider = context.read<TablesProvider>();

    final success = await provider.markPaymentCompleted(
      widget.orderId,
      method: method,
      amount: fullDue,
      tipAmount: _tipAmount,
    );

    if (!mounted) return;
    setState(() => _isProcessingPayment = false);

    if (success) {
      final updatedBill = await provider.getOrderBill(widget.orderId);
      if (!mounted) return;
      setState(() {
        _bill = updatedBill ?? _bill;
        _isPaymentCompleted = true;
        _isPaymentVerificationPending = false;
      });
      _syncRelatedProviders();
      if (updatedBill != null) {
        _showSettlementReceiptDialog(updatedBill, markedCompleted: true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Payment completed!'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.lastErrorMessage ?? 'Failed to complete payment. Please verify network/API.'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _handleMarkPaymentCompleted({double? overrideAmount}) async {
    if (_bill == null) return;
    setState(() => _isProcessingPayment = true);
    final provider = context.read<TablesProvider>();

    final netSubtotal = (_bill!.subtotal - _bill!.discount).clamp(0.0, double.infinity);
    final calculatedTotal = netSubtotal + _bill!.tax + _tipAmount;
    final remainingDue = overrideAmount ?? (calculatedTotal - _bill!.paidAmount).clamp(0.0, double.infinity);

    final success = await provider.markPaymentCompleted(
      widget.orderId,
      method: _selectedPaymentMethod,
      amount: remainingDue > 0.001 ? remainingDue : null,
      tipAmount: _tipAmount,
    );

    if (!mounted) return;
    setState(() => _isProcessingPayment = false);

    if (success) {
      final updatedBill = await provider.getOrderBill(widget.orderId);
      if (!mounted) return;
      setState(() {
        _bill = updatedBill ?? _bill;
        _isPaymentCompleted = true;
        _isPaymentVerificationPending = false;
      });
      _syncRelatedProviders();
      if (updatedBill != null) {
        _showSettlementReceiptDialog(updatedBill, markedCompleted: true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Payment marked as completed!'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.lastErrorMessage ?? 'Failed to complete order. Please verify network/API.'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  void _showSettlementReceiptDialog(BillModel bill, {bool markedCompleted = false}) {
    final currency = StorageService.instance.currencySymbol;
    final isDark = context.isDarkMode;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.surfaceColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(24),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669).withAlpha(isDark ? 40 : 25),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_rounded, color: Color(0xFF059669), size: 48),
              ),
              const SizedBox(height: 16),
              Text(
                markedCompleted ? 'Payment Marked as Completed!' : 'Bill Settled Successfully!',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: context.textPrimaryColor,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                markedCompleted
                    ? 'Order ${bill.orderNumber} payment is completed and recorded in sales. Table ${bill.tableNumber} has been freed.'
                    : 'Order ${bill.orderNumber} is marked Paid. Table ${bill.tableNumber} has been freed for incoming guests.',
                style: TextStyle(fontSize: 13, color: context.textSecondaryColor),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.cardBorderColor),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total Settled', style: TextStyle(color: context.textSecondaryColor, fontSize: 13)),
                        Text(
                          '$currency${bill.total.toStringAsFixed(2)}',
                          style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimaryColor, fontSize: 15),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Payment Status', style: TextStyle(color: context.textSecondaryColor, fontSize: 13)),
                        const StatusChip(status: 'paid'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Actions: Print Receipt & Send via WhatsApp
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showThermalReceiptPreview(bill),
                      icon: const Icon(Icons.print_outlined, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Print Receipt', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        side: BorderSide(color: isDark ? AppColors.brandBase : AppColors.brandPrimary),
                        foregroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showWhatsAppShareDialog(bill),
                      icon: const Icon(Icons.chat_bubble_outline, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('WhatsApp', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx); // Close dialog
                    Navigator.pop(context); // Return to tables/dashboard
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                    foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Back to Floor', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptDivider({bool isDouble = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = (constraints.maxWidth / 7.2).floor().clamp(10, 48);
          final char = isDouble ? '=' : '-';
          return Text(
            char * count,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: isDouble ? Colors.black : Colors.black54,
              fontWeight: isDouble ? FontWeight.bold : FontWeight.normal,
            ),
            maxLines: 1,
            overflow: TextOverflow.clip,
          );
        },
      ),
    );
  }

  void _showThermalReceiptPreview(BillModel bill) {
    final currency = StorageService.instance.currencySymbol;
    final formattedNow = formatIndianTime(DateTime.now(), pattern: 'dd MMM yyyy, hh:mm a');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.85,
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: Color(0xFFFCFBF9),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withAlpha(15), blurRadius: 6, offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(
                          child: Text(
                            'BHOJIFY RESTAURANT',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                              color: Colors.black,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        const Center(
                          child: Text(
                            'Dine-in Guest Receipt',
                            style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black87),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _buildReceiptDivider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Order: ${bill.orderNumber}',
                                style: const TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('Table: ${bill.tableNumber}', style: const TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black)),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Date: $formattedNow',
                                style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Colors.black87),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('Server: ${StorageService.instance.waiterUser?.name ?? 'Staff'}', style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Colors.black87)),
                          ],
                        ),
                        _buildReceiptDivider(),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('ITEM', style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black)),
                            Text('TOTAL', style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black)),
                          ],
                        ),
                        _buildReceiptDivider(),
                        ...bill.items.map((it) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${it.quantity}x ${it.name}',
                                      style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    '$currency${it.subtotal.toStringAsFixed(2)}',
                                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black),
                                  ),
                                ],
                              ),
                            )),
                        _buildReceiptDivider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Subtotal:', style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black)),
                            Text('$currency${bill.subtotal.toStringAsFixed(2)}', style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black)),
                          ],
                        ),
                        if (bill.discount > 0)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Discounts & Offers:', style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black)),
                              Text('-$currency${bill.discount.toStringAsFixed(2)}', style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black)),
                            ],
                          ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Tax (CGST + SGST):', style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black)),
                            Text('$currency${bill.tax.toStringAsFixed(2)}', style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black)),
                          ],
                        ),
                        if (bill.tipAmount > 0)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Gratuity / Tip:', style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black)),
                              Text('$currency${bill.tipAmount.toStringAsFixed(2)}', style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black)),
                            ],
                          ),
                        _buildReceiptDivider(isDouble: true),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('GRAND TOTAL:', style: TextStyle(fontFamily: 'monospace', fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black)),
                            Text('$currency${bill.total.toStringAsFixed(2)}', style: const TextStyle(fontFamily: 'monospace', fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black)),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Amount Paid:', style: TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF059669))),
                            Text('$currency${bill.paidAmount.toStringAsFixed(2)}', style: const TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF059669))),
                          ],
                        ),
                        _buildReceiptDivider(),
                        const Center(
                          child: Text(
                            'Thank you for dining with us!\nPlease visit again.',
                            style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black87),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Close'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('🖨️ Thermal receipt printed for Order #${bill.orderNumber}!'),
                            backgroundColor: const Color(0xFF059669),
                          ),
                        );
                      },
                      icon: const Icon(Icons.print),
                      label: const Text('Print Now'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showWhatsAppShareDialog(BillModel bill) {
    final currency = StorageService.instance.currencySymbol;
    final phoneController = TextEditingController();

    final receiptText = StringBuffer();
    receiptText.writeln('🧾 *Bhojify Restaurant - Table ${bill.tableNumber}*');
    receiptText.writeln('Order #${bill.orderNumber}');
    receiptText.writeln('Date: ${formatIndianTime(DateTime.now(), pattern: 'dd MMM yyyy, hh:mm a')}');
    receiptText.writeln('--------------------------------');
    for (final it in bill.items) {
      final varText = it.variation != null && it.variation!.isNotEmpty ? ' (${it.variation})' : '';
      final modText = it.modifiers.isNotEmpty ? ' [${it.modifiers.join(', ')}]' : '';
      receiptText.writeln('${it.quantity}x ${it.name}$varText$modText - $currency${it.subtotal.toStringAsFixed(2)}');
    }
    receiptText.writeln('--------------------------------');
    receiptText.writeln('Subtotal: $currency${bill.subtotal.toStringAsFixed(2)}');
    if (bill.discount > 0) {
      receiptText.writeln('Discount: -$currency${bill.discount.toStringAsFixed(2)}');
    }
    receiptText.writeln('Tax: $currency${bill.tax.toStringAsFixed(2)}');
    if (bill.tipAmount > 0) {
      receiptText.writeln('Tip: $currency${bill.tipAmount.toStringAsFixed(2)}');
    }
    receiptText.writeln('*Total Paid: $currency${bill.total.toStringAsFixed(2)}*');
    receiptText.writeln('--------------------------------');
    receiptText.writeln('Thank you for dining with Bhojify!');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.surfaceColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.chat, color: Color(0xFF25D366)),
            const SizedBox(width: 8),
            Text('Send Bill via WhatsApp', style: TextStyle(color: context.textPrimaryColor, fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter customer mobile number to send the digital receipt:',
              style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              autofocus: true,
              decoration: InputDecoration(
                prefixText: '+91 ',
                hintText: 'e.g. 9876543210',
                filled: true,
                fillColor: context.cardColor,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: context.cardBorderColor),
              ),
              child: Text(
                receiptText.toString(),
                style: TextStyle(fontSize: 10, fontFamily: 'monospace', color: context.textSecondaryColor),
                maxLines: 8,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: receiptText.toString()));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('✅ WhatsApp receipt copied to clipboard and ready to share!'),
                  backgroundColor: Color(0xFF25D366),
                  duration: Duration(seconds: 3),
                ),
              );
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy & Share'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF25D366),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = StorageService.instance.currencySymbol;
    final isDark = context.isDarkMode;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: context.scaffoldBg,
        appBar: AppBar(title: const Text('Order Bill')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_bill == null) {
      return Scaffold(
        backgroundColor: context.scaffoldBg,
        appBar: AppBar(title: const Text('Order Bill')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.statusDeclined),
              const SizedBox(height: 12),
              Text('Failed to load bill for Order #${widget.orderId}', style: TextStyle(color: context.textPrimaryColor)),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _loadBill, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final bill = _bill!;
    final netSubtotal = (bill.subtotal - bill.discount).clamp(0.0, double.infinity);
    final extraTip = _tipAmount - bill.tipAmount;
    final calculatedTotal = bill.total > 0.001
        ? (bill.total + extraTip).clamp(0.0, double.infinity)
        : (netSubtotal + bill.tax + _tipAmount);
    final calculatedBalanceDue = (bill.balanceDue + extraTip).clamp(0.0, double.infinity);
    final isFullyPaid = bill.isFullyPaid && calculatedBalanceDue <= 0.001;

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        title: Text('Bill & Settlement: ${bill.orderNumber}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Bill',
            onPressed: _loadBill,
          ),
        ],
      ),
      bottomNavigationBar: !isFullyPaid
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  border: Border(top: BorderSide(color: context.cardBorderColor)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(isDark ? 40 : 12),
                      blurRadius: 10,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Amount Due',
                            style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '$currency${calculatedBalanceDue.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: context.textPrimaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: _isProcessingPayment
                            ? null
                            : () => _showCompletePaymentSheet(calculatedBalanceDue, currency),
                        icon: _isProcessingPayment
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.verified_outlined, size: 17),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _isProcessingPayment ? 'Processing...' : 'Complete payment',
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Table & Order Header Card
            _buildOrderHeaderCard(bill),
            const SizedBox(height: 16),

            // 2. Itemized Items Breakdown
            _buildItemizedItemsCard(bill, currency),
            const SizedBox(height: 16),

            // 3. Bill Summary (Subtotal, Offers, Taxes, Tip, Grand Total)
            _buildFinancialSummaryCard(bill, calculatedTotal, calculatedBalanceDue, currency),
            const SizedBox(height: 16),

            // 4. Payment History (if any payments recorded)
            if (bill.payments.isNotEmpty) ...[
              _buildPaymentHistoryCard(bill, currency),
              const SizedBox(height: 16),
            ],

            // 5. Payment Collection Section (if not fully paid)
            if (!isFullyPaid) ...[
              _buildPaymentCollectionCard(calculatedBalanceDue, currency),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669).withAlpha(isDark ? 40 : 25),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF059669).withAlpha(100)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.check_circle, color: Color(0xFF059669), size: 28),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isPaymentCompleted ? 'Payment Completed' : 'Bill Fully Settled',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF059669)),
                              ),
                              Text(
                                _isPaymentCompleted
                                    ? 'Payment is completed and sales are recorded for the owner app.'
                                    : 'Order is paid. Mark payment as completed so sales appear in the owner app.',
                                style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (!_isPaymentCompleted) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton.icon(
                          onPressed: _isProcessingPayment ? null : () => _handleMarkPaymentCompleted(),
                          icon: _isProcessingPayment
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.verified_outlined, size: 18),
                          label: const Text(
                            'Complete Order',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderHeaderCard(BillModel bill) {
    final isDark = context.isDarkMode;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isPaymentVerificationPending ? const Color(0xFFF59E0B) : context.cardBorderColor,
          width: _isPaymentVerificationPending ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 30 : 10),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.brandPrimary.withAlpha(isDark ? 50 : 20),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.brandPrimary.withAlpha(100)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.table_restaurant,
                            size: 16,
                            color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            bill.tableNumber.startsWith('T') ? bill.tableNumber : 'Table ${bill.tableNumber}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bill.orderNumber,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: context.textPrimaryColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(Icons.people_outline, size: 12, color: context.textSecondaryColor),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '${bill.guestCount} Guest${bill.guestCount == 1 ? '' : 's'}',
                                  style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_isPaymentVerificationPending)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withAlpha(isDark ? 40 : 25),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFF59E0B)),
                      ),
                      child: const Text(
                        'Verifying',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFF59E0B)),
                      ),
                    ),
                  StatusChip(
                    status: bill.balanceDue <= 0.001
                        ? 'paid'
                        : (bill.paidAmount > 0.001 ? 'payment_due' : 'billed'),
                  ),
                ],
              ),
            ],
          ),
          if (_isPaymentVerificationPending) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withAlpha(isDark ? 30 : 15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFF59E0B).withAlpha(120)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.hourglass_top, size: 14, color: Color(0xFFF59E0B)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Payment being verified: Offline / gateway transfer pending cashier verification. Table remains open.',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFF59E0B)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildItemizedItemsCard(BillModel bill, String currency) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.receipt_long, size: 16, color: context.textSecondaryColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'ITEMIZED ROUNDS (${bill.items.length})',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: context.textSecondaryColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (bill.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No item records found for this bill.',
                style: TextStyle(fontSize: 13, color: context.textSecondaryColor),
              ),
            )
          else
            ...bill.items.map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: context.isDarkMode ? const Color(0xFF2E1065) : const Color(0xFFEDE9FE),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${item.quantity}x',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: context.isDarkMode ? AppColors.brandBase : AppColors.brandPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.name,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: context.textPrimaryColor,
                                    ),
                                  ),
                                ),
                                if (item.variation != null && item.variation!.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: context.isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      item.variation!,
                                      style: TextStyle(fontSize: 10.5, color: context.textPrimaryColor, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (item.modifiers.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 4,
                                runSpacing: 2,
                                children: item.modifiers.map((m) => Text(
                                  '+ $m',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: context.isDarkMode ? const Color(0xFF67E8F9) : const Color(0xFF0E7490),
                                  ),
                                )).toList(),
                              ),
                            ],
                            if (item.notes != null && item.notes!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  'Note: ${item.notes}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: context.isDarkMode ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        '$currency${item.subtotal.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: context.textPrimaryColor,
                        ),
                      ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  Widget _buildFinancialSummaryCard(
    BillModel bill,
    double calculatedTotal,
    double calculatedBalanceDue,
    String currency,
  ) {
    final isDark = context.isDarkMode;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calculate_outlined, size: 16, color: context.textSecondaryColor),
              const SizedBox(width: 6),
              Text(
                'BILL BREAKDOWN',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                  color: context.textSecondaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Subtotal
          _buildSummaryRow('Subtotal', '$currency${bill.subtotal.toStringAsFixed(2)}'),

          // Automatic Offers / Discounts
          if (bill.discount > 0 || bill.appliedOffers.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF059669).withAlpha(isDark ? 35 : 20),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF059669).withAlpha(80)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.local_offer, size: 14, color: Color(0xFF059669)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            bill.appliedOffers.isNotEmpty ? bill.appliedOffers.first : 'Special Offer Discount',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF059669),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '- $currency${bill.discount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF059669),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Taxes
          const SizedBox(height: 8),
          if (bill.taxBreakdown.isNotEmpty) ...[
            ...bill.taxBreakdown.entries.map((tax) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _buildSummaryRow(tax.key, '$currency${tax.value.toStringAsFixed(2)}', isSubtext: true),
                )),
          ] else ...[
            _buildSummaryRow('Taxes (GST 5%)', '$currency${bill.tax.toStringAsFixed(2)}'),
          ],

          const Divider(height: 20),

          // Tip Options (0%, 10%, 15%, 20% & Custom)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Waiter Tip / Gratuity',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: context.textPrimaryColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(isDark ? 40 : 20),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$currency${_tipAmount.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildTipChip(0.0, '0%'),
              _buildTipChip(10.0, '10%'),
              _buildTipChip(15.0, '15%'),
              _buildTipChip(20.0, '20%'),
              SizedBox(
                width: 90,
                height: 38,
                child: TextField(
                  controller: _customTipController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: TextStyle(fontSize: 12, color: context.textPrimaryColor),
                  decoration: InputDecoration(
                    hintText: 'Custom',
                    hintStyle: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    filled: true,
                    fillColor: context.surfaceColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _isCustomTip ? AppColors.brandPrimary : context.cardBorderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _isCustomTip ? AppColors.brandPrimary : context.cardBorderColor),
                    ),
                  ),
                  onChanged: _onCustomTipChanged,
                ),
              ),
            ],
          ),

          const Divider(height: 24),

          // Grand Total Highlight Card
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.cardBorderColor),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Grand Total',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: context.textPrimaryColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$currency${calculatedTotal.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Divider(color: context.cardBorderColor.withAlpha(120), height: 1),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Paid so far:',
                        style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('$currency${bill.paidAmount.toStringAsFixed(2)}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.textPrimaryColor)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Balance Due:',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: calculatedBalanceDue > 0.001 ? const Color(0xFFDC2626) : const Color(0xFF059669),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$currency${calculatedBalanceDue.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: calculatedBalanceDue > 0.001 ? const Color(0xFFDC2626) : const Color(0xFF059669),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTipChip(double percent, String label) {
    final isSelected = !_isCustomTip && (_tipPercent - percent).abs() < 0.1;
    final isDark = context.isDarkMode;

    return InkWell(
      onTap: () => _onTipSelected(percent),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
              : context.surfaceColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                : context.cardBorderColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: isSelected
                ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                : context.textPrimaryColor,
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isSubtext = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isSubtext ? 12 : 13,
              color: isSubtext ? context.textSecondaryColor : context.textPrimaryColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: isSubtext ? 12 : 13,
            fontWeight: isSubtext ? FontWeight.normal : FontWeight.w600,
            color: isSubtext ? context.textSecondaryColor : context.textPrimaryColor,
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentHistoryCard(BillModel bill, String currency) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'PAYMENT TRANSACTIONS (${bill.payments.length})',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: context.textSecondaryColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Total Paid: $currency${bill.paidAmount.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF059669),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...bill.payments.map((p) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: context.cardBorderColor),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        _getPaymentMethodIcon(p.method),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.method.toUpperCase(),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: context.textPrimaryColor,
                              ),
                            ),
                            Text(
                              formatIndianTime(p.timestamp, pattern: 'hh:mm a'),
                              style: TextStyle(fontSize: 10, color: context.textSecondaryColor),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Text(
                      '$currency${p.amount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF059669),
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildPaymentCollectionCard(double balanceDue, String currency) {
    final isDark = context.isDarkMode;
    final currentPayAmount = double.tryParse(_paymentAmountController.text) ?? balanceDue;
    final isPartialPayment = currentPayAmount < (balanceDue - 0.001);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.brandBase.withAlpha(100) : AppColors.brandPrimary.withAlpha(100),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'COLLECT PAYMENT',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                  color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                ),
              ),
              if (isPartialPayment)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withAlpha(isDark ? 40 : 25),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFF59E0B)),
                  ),
                  child: const Text(
                    'Part Payment',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFF59E0B)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Payment Methods Selector: Cash, Card, UPI, Store-Credit Wallet
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 280) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildMethodButton('cash', 'Cash', Icons.payments_outlined)),
                        const SizedBox(width: 8),
                        Expanded(child: _buildMethodButton('card', 'Card', Icons.credit_card_outlined)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _buildMethodButton('upi', 'UPI', Icons.qr_code_2_outlined)),
                        const SizedBox(width: 8),
                        Expanded(child: _buildMethodButton('wallet', 'Wallet', Icons.account_balance_wallet_outlined, subtitle: 'Store-Credit')),
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: _buildMethodButton('cash', 'Cash', Icons.payments_outlined)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildMethodButton('card', 'Card', Icons.credit_card_outlined)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildMethodButton('upi', 'UPI', Icons.qr_code_2_outlined)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildMethodButton('wallet', 'Wallet', Icons.account_balance_wallet_outlined, subtitle: 'Store-Credit')),
                ],
              );
            },
          ),
          const SizedBox(height: 12),

          // Offline Payment Verification Toggle
          InkWell(
            onTap: () {
              setState(() {
                _isPaymentVerificationPending = !_isPaymentVerificationPending;
              });
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: _isPaymentVerificationPending
                    ? const Color(0xFFF59E0B).withAlpha(isDark ? 40 : 25)
                    : context.surfaceColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _isPaymentVerificationPending ? const Color(0xFFF59E0B) : context.cardBorderColor,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isPaymentVerificationPending ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 16,
                    color: _isPaymentVerificationPending ? const Color(0xFFF59E0B) : context.textSecondaryColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Hold in "Payment Being Verified" (External Gateway / Audit)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: _isPaymentVerificationPending ? FontWeight.bold : FontWeight.w500,
                        color: _isPaymentVerificationPending ? const Color(0xFFF59E0B) : context.textSecondaryColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Amount to Pay Input
          Text(
            'Payment Amount ($currency)',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: context.textPrimaryColor),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _paymentAmountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimaryColor),
            decoration: InputDecoration(
              prefixText: '$currency ',
              prefixStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimaryColor),
              filled: true,
              fillColor: context.surfaceColor,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: context.cardBorderColor),
              ),
              suffixIcon: IconButton(
                icon: const Icon(Icons.replay, size: 18),
                tooltip: 'Reset to Balance Due',
                onPressed: () {
                  _paymentAmountController.text = balanceDue.toStringAsFixed(2);
                  _calculateCashChange();
                  setState(() {});
                },
              ),
            ),
            onChanged: (val) {
              setState(() {
                _calculateCashChange();
              });
            },
          ),

          // Partial payment helper notice
          if (isPartialPayment) ...[
            const SizedBox(height: 6),
            Text(
              'ℹ️ Part payment: $currency${(balanceDue - currentPayAmount).clamp(0.0, double.infinity).toStringAsFixed(2)} will remain due. Table will remain under "Payment Due".',
              style: const TextStyle(fontSize: 11, color: Color(0xFFF59E0B), fontWeight: FontWeight.w500),
            ),
          ],

          // Cash Tender & Change (if Cash selected)
          if (_selectedPaymentMethod == 'cash') ...[
            const SizedBox(height: 14),
            Text(
              'Cash Tendered by Guest ($currency)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: context.textPrimaryColor),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _cashTenderedController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: context.textPrimaryColor),
              decoration: InputDecoration(
                prefixText: '$currency ',
                hintText: 'e.g. 500, 1000',
                hintStyle: TextStyle(fontSize: 13, color: context.textSecondaryColor),
                filled: true,
                fillColor: context.surfaceColor,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: context.cardBorderColor),
                ),
              ),
              onChanged: (_) => _calculateCashChange(),
            ),
            const SizedBox(height: 8),

            // Quick Tender Buttons
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 280) {
                  return Column(
                    children: [
                      Row(
                        children: [
                          _buildQuickTenderChip(currentPayAmount, 'Exact'),
                          const SizedBox(width: 6),
                          _buildQuickTenderChip(100.0, '100'),
                          const SizedBox(width: 6),
                          _buildQuickTenderChip(200.0, '200'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          _buildQuickTenderChip(500.0, '500'),
                          const SizedBox(width: 6),
                          _buildQuickTenderChip(1000.0, '1000'),
                        ],
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    _buildQuickTenderChip(currentPayAmount, 'Exact'),
                    const SizedBox(width: 6),
                    _buildQuickTenderChip(100.0, '100'),
                    const SizedBox(width: 6),
                    _buildQuickTenderChip(200.0, '200'),
                    const SizedBox(width: 6),
                    _buildQuickTenderChip(500.0, '500'),
                    const SizedBox(width: 6),
                    _buildQuickTenderChip(1000.0, '1000'),
                  ],
                );
              },
            ),

            if (_changeToReturn > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669).withAlpha(isDark ? 40 : 20),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF059669).withAlpha(80)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Change to Return to Guest:',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF059669)),
                    ),
                    Text(
                      '$currency${_changeToReturn.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF059669)),
                    ),
                  ],
                ),
              ),
            ],
          ],

          const SizedBox(height: 18),

          // Process Payment Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _isProcessingPayment ? null : _handlePayment,
              icon: _isProcessingPayment
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.check, size: 20),
              label: Text(
                _isProcessingPayment
                    ? 'Processing...'
                    : 'Collect $currency${currentPayAmount.toStringAsFixed(2)} via ${_selectedPaymentMethod.toUpperCase()}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: isPartialPayment
                    ? const Color(0xFF2563EB)
                    : (isDark ? AppColors.brandBase : AppColors.brandPrimary),
                foregroundColor: (isDark && !isPartialPayment) ? const Color(0xFF1E1B4B) : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMethodButton(String method, String label, IconData icon, {String? subtitle}) {
    final isSelected = _selectedPaymentMethod == method;
    final isDark = context.isDarkMode;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedPaymentMethod = method;
          _calculateCashChange();
        });
      },
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
              : context.surfaceColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                : context.cardBorderColor,
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(50),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected
                  ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                  : context.textPrimaryColor,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected
                    ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                    : context.textPrimaryColor,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 1),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w500,
                  color: isSelected
                      ? (isDark ? const Color(0xFF1E1B4B).withAlpha(180) : Colors.white70)
                      : context.textSecondaryColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQuickTenderChip(double amount, String label) {
    final isDark = context.isDarkMode;
    return Expanded(
      child: InkWell(
        onTap: () {
          _cashTenderedController.text = amount.toStringAsFixed(0);
          _calculateCashChange();
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: context.cardBorderColor),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: label == 'Exact'
                  ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                  : context.textPrimaryColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _getPaymentMethodIcon(String method) {
    switch (method.toLowerCase()) {
      case 'cash':
        return const Icon(Icons.payments_outlined, size: 18, color: Color(0xFF059669));
      case 'card':
        return const Icon(Icons.credit_card_outlined, size: 18, color: Color(0xFF2563EB));
      case 'upi':
        return const Icon(Icons.qr_code_2_outlined, size: 18, color: Color(0xFF7C3AED));
      case 'wallet':
        return const Icon(Icons.account_balance_wallet_outlined, size: 18, color: Color(0xFFD97706));
      default:
        return const Icon(Icons.payment, size: 18);
    }
  }
}
