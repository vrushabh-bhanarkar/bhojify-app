import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/waiter_requests_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/request_card.dart';

class WaiterRequestsTab extends StatelessWidget {
  const WaiterRequestsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<WaiterRequestsProvider>(
      builder: (context, provider, child) {
        final requests = provider.filteredRequests;
        final allCount = provider.requests.length;
        final pendingCount = provider.pendingCount;
        final attendedCount = provider.attendedCount;
        final isDark = context.isDarkMode;

        return Scaffold(
          backgroundColor: context.scaffoldBg,
          body: Column(
            children: [
              // Top Bar matching website https://bhojify.45-129-87-65.nip.io/restaurant/terrace-tales
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  border: Border(bottom: BorderSide(color: context.cardBorderColor)),
                ),
                child: Row(
                  children: [
                    // Left: Title + Count Badge
                    Expanded(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'Waiter Requests',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: context.textPrimaryColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: pendingCount > 0
                                  ? AppColors.statusCalling
                                  : (isDark ? AppColors.brandBase : AppColors.brandPrimary),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$allCount',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: (pendingCount == 0 && isDark) ? const Color(0xFF1E1B4B) : Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Right: Livewire Auto-Refresh & Interval controls
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Auto Refresh compact toggle chip
                        InkWell(
                          onTap: () => provider.toggleAutoRefresh(!provider.isAutoRefresh),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            decoration: BoxDecoration(
                              color: provider.isAutoRefresh
                                  ? (isDark ? AppColors.brandBase.withAlpha(30) : AppColors.brandPrimary.withAlpha(20))
                                  : context.cardColor,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: provider.isAutoRefresh
                                    ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                    : context.cardBorderColor,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: provider.isAutoRefresh
                                        ? AppColors.statusCompleted
                                        : context.textMutedColor,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Auto',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: provider.isAutoRefresh
                                        ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                        : context.textSecondaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Compact Interval dropdown (5s, 10s, 15s, 30s, 1m)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: context.cardColor,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: context.cardBorderColor),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: [5, 10, 15, 30, 60].contains(provider.pollingIntervalSeconds)
                                  ? provider.pollingIntervalSeconds
                                  : 10,
                              isDense: true,
                              dropdownColor: context.cardColor,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: context.textPrimaryColor,
                              ),
                              items: const [
                                DropdownMenuItem(value: 5, child: Text('5s')),
                                DropdownMenuItem(value: 10, child: Text('10s')),
                                DropdownMenuItem(value: 15, child: Text('15s')),
                                DropdownMenuItem(value: 30, child: Text('30s')),
                                DropdownMenuItem(value: 60, child: Text('1m')),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  provider.setPollingInterval(val);
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        IconButton(
                          icon: const Icon(Icons.refresh, size: 18),
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(),
                          tooltip: 'Refresh Requests',
                          onPressed: () => provider.fetchRequests(isSilent: false),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Filter Chips Row
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  border: Border(bottom: BorderSide(color: context.cardBorderColor)),
                ),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  children: [
                    _buildFilterChip(
                      context: context,
                      label: 'All ($allCount)',
                      isSelected: provider.activeFilter == RequestFilter.all,
                      onTap: () => provider.setFilter(RequestFilter.all),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      context: context,
                      label: 'Pending ($pendingCount)',
                      isSelected: provider.activeFilter == RequestFilter.pending,
                      badgeColor: AppColors.statusCalling,
                      onTap: () => provider.setFilter(RequestFilter.pending),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      context: context,
                      label: 'Attended ($attendedCount)',
                      isSelected: provider.activeFilter == RequestFilter.attended,
                      badgeColor: AppColors.statusPending,
                      onTap: () => provider.setFilter(RequestFilter.attended),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      context: context,
                      label: 'Completed',
                      isSelected: provider.activeFilter == RequestFilter.completed,
                      onTap: () => provider.setFilter(RequestFilter.completed),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      context: context,
                      label: 'My Tables',
                      isSelected: provider.activeFilter == RequestFilter.myTables,
                      onTap: () => provider.setFilter(RequestFilter.myTables),
                    ),
                  ],
                ),
              ),

              // Request Cards List
              Expanded(
                child: RefreshIndicator(
                  color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                  onRefresh: () => provider.fetchRequests(isSilent: false),
                  child: provider.isLoading && requests.isEmpty
                      ? Center(child: CircularProgressIndicator(color: isDark ? AppColors.brandBase : AppColors.brandPrimary))
                      : requests.isEmpty
                          ? EmptyStateView(
                              icon: Icons.check_circle_outline,
                              title: 'All Tables Attended!',
                              description: 'No active table service requests currently waiting.',
                              buttonText: 'Refresh',
                              onButtonPressed: () => provider.fetchRequests(isSilent: false),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              itemCount: requests.length,
                              itemBuilder: (context, index) {
                                final req = requests[index];
                                return RequestCard(
                                  request: req,
                                  onAttend: () => provider.markAttended(req.id),
                                  onComplete: () => provider.markCompleted(req.id),
                                );
                              },
                            ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterChip({
    required BuildContext context,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    Color? badgeColor,
  }) {
    final isDark = context.isDarkMode;
    final activeColor = badgeColor ?? (isDark ? AppColors.brandBase : AppColors.brandPrimary);
    final activeFg = isSelected
        ? ((activeColor == AppColors.brandBase) ? const Color(0xFF1E1B4B) : Colors.white)
        : context.textPrimaryColor;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : context.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? activeColor : context.cardBorderColor,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeColor.withAlpha(isDark ? 80 : 50),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: activeFg,
          ),
        ),
      ),
    );
  }
}
