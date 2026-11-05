import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/table_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/tables_provider.dart';

class AssignTableWaiterDialog extends StatefulWidget {
  final DiningTableModel table;

  const AssignTableWaiterDialog({super.key, required this.table});

  @override
  State<AssignTableWaiterDialog> createState() => _AssignTableWaiterDialogState();
}

class _AssignTableWaiterDialogState extends State<AssignTableWaiterDialog> {
  int? _selectedPrimaryId;
  int? _selectedBackupId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedPrimaryId = widget.table.waiterId;
    _selectedBackupId = widget.table.backupWaiterId;
  }

  void _save() async {
    if (_selectedPrimaryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a primary waiter')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final tablesProvider = context.read<TablesProvider>();
    final success = await tablesProvider.assignWaiter(
      tableId: widget.table.id,
      waiterId: _selectedPrimaryId!,
      backupWaiterId: _selectedBackupId,
    );

    if (mounted) {
      setState(() => _isSaving = false);
      if (success) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Waiters successfully assigned to ${widget.table.tableNumber}!'),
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
    final primaryExists = availableWaiters.any((w) => w.id == _selectedPrimaryId);
    final backupExists = availableWaiters.any((w) => w.id == _selectedBackupId);

    return Dialog(
      backgroundColor: context.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: context.cardBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.table_restaurant,
                    color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Assign Staff: ${widget.table.tableNumber}',
                      style: TextStyle(
                        fontSize: 18,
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
                'Select staff member to assign to this table',
                style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
              ),
              const SizedBox(height: 16),

              // Primary Waiter
              Text(
                'Primary Waiter (Required):',
                style: TextStyle(fontWeight: FontWeight.w600, color: context.textPrimaryColor),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: primaryExists ? _selectedPrimaryId : null,
                dropdownColor: context.cardColor,
                hint: const Text('Select primary waiter'),
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                items: availableWaiters.map((w) {
                  return DropdownMenuItem<int>(
                    value: w.id,
                    child: Text(
                      '${w.name} (${w.code ?? 'W-${w.id}'})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  setState(() => _selectedPrimaryId = val);
                },
              ),
              const SizedBox(height: 16),

              // Backup Waiter
              Text(
                'Backup / Secondary Waiter (Optional):',
                style: TextStyle(fontWeight: FontWeight.w600, color: context.textPrimaryColor),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<int?>(
                isExpanded: true,
                initialValue: backupExists ? _selectedBackupId : null,
                dropdownColor: context.cardColor,
                hint: const Text('None (No backup assigned)'),
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('None (No backup assigned)'),
                  ),
                  ...availableWaiters.map((w) {
                    return DropdownMenuItem<int?>(
                      value: w.id,
                      child: Text(
                        '${w.name} (${w.code ?? 'W-${w.id}'})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }),
                ],
                onChanged: (val) {
                  setState(() => _selectedBackupId = val);
                },
              ),
              const SizedBox(height: 24),

              // Save Button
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
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Save Assignments', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
