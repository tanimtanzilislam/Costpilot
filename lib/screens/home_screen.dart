import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../analytics/monthly_finance.dart';
import '../l10n/app_localizations.dart';
import '../models/finance_transaction.dart';
import '../services/bkash_launcher.dart';
import '../state/providers.dart';
import 'account_sheet.dart';
import 'settings_screen.dart';

List<FinanceTransaction> thisMonthTransactions(
  List<FinanceTransaction> transactions,
) {
  return transactionsInMonth(transactions, DateTime.now());
}

double totalFor(List<FinanceTransaction> transactions, TransactionType type) =>
    transactions
        .where((item) => item.type == type)
        .fold<double>(0, (total, item) => total + item.amount);

IconData categoryIcon(String category) {
  return switch (category) {
    'Food & dining' => Icons.restaurant_rounded,
    'Transport' => Icons.directions_car_rounded,
    'Shopping' => Icons.shopping_bag_rounded,
    'Bills & utilities' => Icons.bolt_rounded,
    'Health' => Icons.medical_services_rounded,
    'Entertainment' => Icons.movie_rounded,
    'Salary' => Icons.work_rounded,
    'Freelance' => Icons.laptop_mac_rounded,
    'Investment' => Icons.trending_up_rounded,
    'Gift' => Icons.card_giftcard_rounded,
    _ => Icons.category_rounded,
  };
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshSignedInUser());
  }

  Future<void> _refreshSignedInUser() async {
    if (!mounted) return;
    final controller = ref.read(financeProvider.notifier);
    if (!controller.isSignedIn) return;
    try {
      await controller.refreshCloud();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              appText(
                context,
                'Could not sync Supabase data: {error}',
                values: {
                  'error': error.toString().replaceFirst('Bad state: ', ''),
                },
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(authStateProvider);
    final themeMode = ref.watch(themeModeProvider);
    final pages = [
      const DashboardTab(),
      const TransactionsTab(),
      const BudgetsTab(),
      const ReportsTab(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.show_chart_rounded,
                color: Colors.white,
                size: 21,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'costpilot',
              style:
                  TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: appText(context, 'Settings'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SettingsScreen(),
              ),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
            tooltip: appText(context, 'Account and cloud sync'),
            onPressed: () => showAccountSheet(context),
            icon: Icon(
              ref.read(supabaseClientProvider).auth.currentUser == null
                  ? Icons.account_circle_outlined
                  : Icons.cloud_done_outlined,
            ),
          ),
          IconButton(
            tooltip: appText(context, 'Toggle theme'),
            onPressed: () {
              ref.read(themeModeProvider.notifier).state =
                  themeMode == ThemeMode.dark
                      ? ThemeMode.light
                      : ThemeMode.dark;
            },
            icon: Icon(
              themeMode == ThemeMode.dark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: IndexedStack(index: _selectedIndex, children: pages),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTransactionSheet(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: Text(appText(context, 'Add transaction')),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            label: appText(context, 'Home'),
          ),
          NavigationDestination(
            icon: Icon(Icons.swap_horiz_rounded),
            label: appText(context, 'Activity'),
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_rounded),
            label: appText(context, 'Budgets'),
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_rounded),
            label: appText(context, 'Reports'),
          ),
        ],
      ),
    );
  }
}

class DashboardTab extends ConsumerWidget {
  const DashboardTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    final rows = thisMonthTransactions(state.transactions);
    final income = totalFor(rows, TransactionType.income);
    final expenses = totalFor(rows, TransactionType.expense);
    final now = DateTime.now();
    final savings = state.savingsForMonth(now);
    final balance = availableBalance(
      income: income,
      expenses: expenses,
      savings: savings,
    );
    final savingsRate = income == 0 ? 0 : (savings / income * 100).round();
    final month = localizedDate(context, 'MMMM yyyy', now);
    final email = ref.watch(supabaseClientProvider).auth.currentUser?.email;
    final username = email?.split('@').first.trim();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
      children: [
        Text(
          appText(context, 'YOUR MONEY AT A GLANCE'),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 7),
        Text(
          appText(
            context,
            'Welcome back, {name}',
            values: {
              'name': username == null || username.isEmpty
                  ? appText(context, 'there')
                  : username,
            },
          ),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          appText(
            context,
            'Here’s what’s happening with your money this month.',
          ),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 18),
        _SummaryGrid(
          items: [
            _SummaryItem(
              label: appText(context, 'Available balance'),
              value: localizedMoney(context, balance),
              hint: appText(context, 'After expenses and savings'),
              icon: Icons.account_balance_wallet_outlined,
              tint: const Color(0xFFE6F4ED),
            ),
            _SummaryItem(
              label: appText(context, 'Income'),
              value: localizedMoney(context, income),
              hint: appText(
                context,
                '{count} deposits',
                values: {
                  'count': rows
                      .where((item) => item.type == TransactionType.income)
                      .length,
                },
              ),
              icon: Icons.south_west_rounded,
              tint: const Color(0xFFEAF2FC),
            ),
            _SummaryItem(
              label: appText(context, 'Expenses'),
              value: localizedMoney(context, expenses),
              hint: appText(
                context,
                '{count} transactions',
                values: {
                  'count': rows
                      .where((item) => item.type == TransactionType.expense)
                      .length,
                },
              ),
              icon: Icons.north_east_rounded,
              tint: const Color(0xFFFFF0E8),
            ),
            _SummaryItem(
              label: appText(context, 'Savings'),
              value: localizedMoney(context, savings),
              hint: appText(
                context,
                '{rate}% of income',
                values: {'rate': savingsRate},
              ),
              icon: Icons.savings_outlined,
              tint: const Color(0xFFF0EDFF),
              actionTooltip: appText(context, 'Set monthly savings amount'),
              onTap: () => _showMonthlySavingsDialog(
                context,
                ref,
                month: now,
                monthlyIncome: income,
                currentSavings: savings,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.send_to_mobile_rounded,
                      color: Color(0xFFE2136E),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            appText(context, 'Want to send money?'),
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            appText(
                              context,
                              'Open bKash to choose a recipient and send money.',
                            ),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _openBkash(context),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: Text(appText(context, 'Go to bKash')),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _CashFlowCard(transactions: state.transactions),
        const SizedBox(height: 16),
        _BudgetOverviewCard(
          transactions: rows,
          budgets: state.budgets,
          month: month,
        ),
        const SizedBox(height: 16),
        _RecentTransactionsCard(transactions: rows.take(5).toList()),
      ],
    );
  }
}

Future<void> _openBkash(BuildContext context) async {
  try {
    final destination = await BkashLauncher().open();
    if (!context.mounted) return;
    if (destination == BkashLaunchDestination.store) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            appText(context, 'bKash is not installed. Opening Google Play.'),
          ),
        ),
      );
    }
  } on PlatformException catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          appText(
            context,
            'Could not open bKash: {error}',
            values: {'error': error.message ?? error.code},
          ),
        ),
      ),
    );
  } on StateError catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          appText(
            context,
            'Could not open bKash: {error}',
            values: {'error': error.message},
          ),
        ),
      ),
    );
  }
}

class _SummaryItem {
  const _SummaryItem({
    required this.label,
    required this.value,
    required this.hint,
    required this.icon,
    required this.tint,
    this.actionTooltip,
    this.onTap,
  });

  final String label;
  final String value;
  final String hint;
  final IconData icon;
  final Color tint;
  final String? actionTooltip;
  final VoidCallback? onTap;
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.items});

  final List<_SummaryItem> items;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      itemCount: items.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 118,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.label,
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                      ),
                    ),
                    if (item.onTap == null)
                      Container(
                        width: 29,
                        height: 29,
                        decoration: BoxDecoration(
                          color: item.tint,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          item.icon,
                          size: 16,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      )
                    else
                      IconButton(
                        tooltip: item.actionTooltip,
                        onPressed: item.onTap,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 29,
                          height: 29,
                        ),
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 17,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                  ],
                ),
                const Spacer(),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    item.value,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CashFlowCard extends StatelessWidget {
  const _CashFlowCard({required this.transactions});

  final List<FinanceTransaction> transactions;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = List.generate(
      7,
      (index) => DateTime(now.year, now.month, now.day - (6 - index)),
    );
    final income = <double>[];
    final expenses = <double>[];
    for (final day in days) {
      final dayRows = transactions.where(
        (item) =>
            item.date.year == day.year &&
            item.date.month == day.month &&
            item.date.day == day.day,
      );
      income.add(totalFor(dayRows.toList(), TransactionType.income));
      expenses.add(totalFor(dayRows.toList(), TransactionType.expense));
    }
    final maxAmount = [...income, ...expenses].fold<double>(
      1,
      (highest, amount) => amount > highest ? amount : highest,
    );
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              appText(context, 'Cash flow'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 3),
            Text(
              appText(context, 'Income and expenses over the last 7 days'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 170,
              child: BarChart(
                BarChartData(
                  maxY: maxAmount * 1.15,
                  barGroups: List.generate(
                    days.length,
                    (index) => BarChartGroupData(
                      x: index,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: income[index],
                          color: primary,
                          width: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        BarChartRodData(
                          toY: expenses[index],
                          color: const Color(0xFFC9DF8B),
                          width: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= days.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Text(
                              localizedDate(context, 'E', days[index]),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color:
                          Theme.of(context).dividerColor.withValues(alpha: 0.4),
                      strokeWidth: 0.7,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _LegendDot(color: primary, label: appText(context, 'Income')),
                const SizedBox(width: 18),
                _LegendDot(
                  color: const Color(0xFFC9DF8B),
                  label: appText(context, 'Expenses'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _BudgetOverviewCard extends StatelessWidget {
  const _BudgetOverviewCard({
    required this.transactions,
    required this.budgets,
    required this.month,
  });

  final List<FinanceTransaction> transactions;
  final Map<String, double> budgets;
  final String month;

  @override
  Widget build(BuildContext context) {
    final totalSpent = totalFor(transactions, TransactionType.expense);
    final totalBudget =
        budgets.values.fold<double>(0, (sum, value) => sum + value);
    final progress = totalBudget == 0 ? 0.0 : totalSpent / totalBudget;
    final spentByCategory = {
      for (final category in expenseCategories)
        category.name: transactions
            .where(
              (item) =>
                  item.type == TransactionType.expense &&
                  item.category == category.name,
            )
            .fold<double>(0, (sum, item) => sum + item.amount),
    };
    final topCategories = expenseCategories.toList()
      ..sort(
        (left, right) => (spentByCategory[right.name] ?? 0)
            .compareTo(spentByCategory[left.name] ?? 0),
      );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appText(context, 'Monthly budget'),
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        month,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                Text(
                  appText(
                    context,
                    '{count} categories',
                    values: {'count': expenseCategories.length},
                  ),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${localizedMoney(context, totalSpent)} / ${localizedMoney(context, totalBudget)}',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                Text('${(progress * 100).round()}%'),
              ],
            ),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress.clamp(0, 1).toDouble(),
                minHeight: 7,
                backgroundColor:
                    Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 15),
            for (final category in topCategories.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 11),
                child: Row(
                  children: [
                    Text(category.icon, style: const TextStyle(fontSize: 19)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        localizedCategory(context, category.name),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    Text(
                      localizedMoney(
                        context,
                        spentByCategory[category.name] ?? 0,
                      ),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecentTransactionsCard extends StatelessWidget {
  const _RecentTransactionsCard({required this.transactions});

  final List<FinanceTransaction> transactions;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              appText(context, 'Recent transactions'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            if (transactions.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 22),
                child: Center(
                  child: Text(
                    appText(context, 'No transactions this month yet.'),
                  ),
                ),
              )
            else
              for (final transaction in transactions)
                TransactionTile(transaction: transaction),
          ],
        ),
      ),
    );
  }
}

class TransactionsTab extends ConsumerStatefulWidget {
  const TransactionsTab({super.key});

  @override
  ConsumerState<TransactionsTab> createState() => _TransactionsTabState();
}

class _TransactionsTabState extends ConsumerState<TransactionsTab> {
  DateTime _selectedMonth = monthStart(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final allTransactions = ref.watch(financeProvider).transactions;
    final rows = transactionsInMonth(allTransactions, _selectedMonth);
    final currentMonth = monthStart(DateTime.now());
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 100),
      children: [
        Text(
          appText(context, 'Every little money move, all in one place.'),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 16),
        _MonthPicker(
          month: _selectedMonth,
          canGoForward: _selectedMonth.isBefore(currentMonth),
          onPrevious: () => setState(
            () => _selectedMonth = shiftMonth(_selectedMonth, -1),
          ),
          onNext: () => setState(
            () => _selectedMonth = shiftMonth(_selectedMonth, 1),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: rows.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(28),
                  child: Center(
                    child: Text(
                      appText(
                        context,
                        'No transactions for {month}.',
                        values: {
                          'month': localizedDate(
                            context,
                            'MMMM yyyy',
                            _selectedMonth,
                          ),
                        },
                      ),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (final transaction in rows)
                      TransactionTile(
                        transaction: transaction,
                        onEdit: () => showTransactionSheet(
                          context,
                          ref,
                          existing: transaction,
                        ),
                        onDelete: () =>
                            _confirmDelete(context, ref, transaction),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _MonthPicker extends StatelessWidget {
  const _MonthPicker({
    required this.month,
    required this.canGoForward,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final bool canGoForward;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Row(
        children: [
          IconButton(
            tooltip: appText(context, 'Previous month'),
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Text(
              localizedDate(context, 'MMMM yyyy', month),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
          IconButton(
            tooltip: appText(context, 'Next month'),
            onPressed: canGoForward ? onNext : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    required this.transaction,
    this.onEdit,
    this.onDelete,
    super.key,
  });

  final FinanceTransaction transaction;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;
    final amountColor = isIncome
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.onSurface;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Icon(
          categoryIcon(transaction.category),
          size: 19,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      title: Text(
        transaction.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      ),
      subtitle: Text(
        '${localizedCategory(context, transaction.category)} · '
        '${localizedDate(context, 'MMM d', transaction.date)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: SizedBox(
        width: onEdit == null ? 92 : 142,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(
              child: Text(
                '${isIncome ? '+' : '−'}'
                '${localizedMoney(context, transaction.amount)}',
                maxLines: 1,
                overflow: TextOverflow.fade,
                style: TextStyle(
                  color: amountColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (onEdit != null) ...[
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: appText(context, 'Edit transaction'),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: appText(context, 'Delete transaction'),
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class BudgetsTab extends ConsumerWidget {
  const BudgetsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    final rows = thisMonthTransactions(state.transactions);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 100),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                appText(
                  context,
                  'Spending limits for {month}',
                  values: {
                    'month': localizedDate(
                      context,
                      'MMMM',
                      DateTime.now(),
                    ),
                  },
                ),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
            TextButton.icon(
              onPressed: () => showBudgetEditor(context, ref, state.budgets),
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: Text(appText(context, 'Edit')),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              for (final category in expenseCategories)
                _BudgetCategoryTile(
                  category: category,
                  spent: rows
                      .where(
                        (item) =>
                            item.type == TransactionType.expense &&
                            item.category == category.name,
                      )
                      .fold<double>(0, (sum, item) => sum + item.amount),
                  budget: state.budgets[category.name] ?? category.budget,
                ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        Text(
          appText(
            context,
            'A budget is a guide, not a rulebook. Adjust your limits as your month changes.',
          ),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

class _BudgetCategoryTile extends StatelessWidget {
  const _BudgetCategoryTile({
    required this.category,
    required this.spent,
    required this.budget,
  });

  final FinanceCategory category;
  final double spent;
  final double budget;

  @override
  Widget build(BuildContext context) {
    final progress = budget <= 0 ? (spent > 0 ? 1.0 : 0.0) : spent / budget;
    final color = progress >= 0.9
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
      child: Column(
        children: [
          Row(
            children: [
              Text(category.icon, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  localizedCategory(context, category.name),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${localizedMoney(context, spent)} / '
                '${localizedMoney(context, budget)}',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress.clamp(0, 1).toDouble(),
              minHeight: 6,
              color: color,
              backgroundColor:
                  Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              appText(
                context,
                '{rate}% used',
                values: {'rate': (progress * 100).round()},
              ),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class ReportsTab extends ConsumerStatefulWidget {
  const ReportsTab({super.key});

  @override
  ConsumerState<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends ConsumerState<ReportsTab> {
  DateTime _selectedMonth = monthStart(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(financeProvider);
    final allTransactions = state.transactions;
    final rows = transactionsInMonth(allTransactions, _selectedMonth);
    final income = totalFor(rows, TransactionType.income);
    final expenses = totalFor(rows, TransactionType.expense);
    final savings = state.savingsForMonth(_selectedMonth);
    final summaries = summarizeMonths(allTransactions);
    final now = DateTime.now();
    final recentMonths = [
      for (var offset = -5; offset <= 0; offset++)
        summarizeMonth(allTransactions, shiftMonth(now, offset)),
    ];
    final highestIncome = _highestMonth(summaries, income: true);
    final highestExpenses = _highestMonth(summaries, income: false);
    final categories = expenseCategories
        .map((category) {
          final amount = rows
              .where(
                (item) =>
                    item.type == TransactionType.expense &&
                    item.category == category.name,
              )
              .fold<double>(0, (sum, item) => sum + item.amount);
          return (category: category, amount: amount);
        })
        .where((item) => item.amount > 0)
        .toList()
      ..sort((left, right) => right.amount.compareTo(left.amount));
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 100),
      children: [
        Text(
          appText(
            context,
            'A clearer picture of how you earn, spend, and save.',
          ),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 16),
        _MonthPicker(
          month: _selectedMonth,
          canGoForward: _selectedMonth.isBefore(monthStart(DateTime.now())),
          onPrevious: () => setState(
            () => _selectedMonth = shiftMonth(_selectedMonth, -1),
          ),
          onNext: () => setState(
            () => _selectedMonth = shiftMonth(_selectedMonth, 1),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ReportMetric(
                title: appText(context, 'Income'),
                value: localizedMoney(context, income),
                icon: Icons.south_west_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ReportMetric(
                title: appText(context, 'Expenses'),
                value: localizedMoney(context, expenses),
                icon: Icons.north_east_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _MonthlyComparisonCard(
          months: recentMonths,
          highestIncome: highestIncome,
          highestExpenses: highestExpenses,
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appText(
                    context,
                    'Spending by category · {month}',
                    values: {
                      'month': localizedDate(
                        context,
                        'MMMM yyyy',
                        _selectedMonth,
                      ),
                    },
                  ),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 16),
                if (categories.isEmpty)
                  Text(
                    appText(
                      context,
                      'Add expenses in this month to see the breakdown.',
                    ),
                  )
                else
                  for (final item in categories) ...[
                    Row(
                      children: [
                        Text(item.category.icon),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            localizedCategory(context, item.category.name),
                          ),
                        ),
                        Text(
                          localizedMoney(context, item.amount),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: expenses == 0 ? 0 : item.amount / expenses,
                        minHeight: 6,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  Icons.savings_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    appText(
                      context,
                      'You allocated {amount} to savings in {month}.',
                      values: {
                        'amount': localizedMoney(context, savings),
                        'month': localizedDate(
                          context,
                          'MMMM yyyy',
                          _selectedMonth,
                        ),
                      },
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

MonthlyFinanceTotals? _highestMonth(
  List<MonthlyFinanceTotals> summaries, {
  required bool income,
}) {
  final available = summaries.where(
    (summary) => income ? summary.income > 0 : summary.expenses > 0,
  );
  if (available.isEmpty) return null;
  return available.reduce((left, right) {
    final leftTotal = income ? left.income : left.expenses;
    final rightTotal = income ? right.income : right.expenses;
    return rightTotal > leftTotal ? right : left;
  });
}

class _MonthlyComparisonCard extends StatelessWidget {
  const _MonthlyComparisonCard({
    required this.months,
    required this.highestIncome,
    required this.highestExpenses,
  });

  final List<MonthlyFinanceTotals> months;
  final MonthlyFinanceTotals? highestIncome;
  final MonthlyFinanceTotals? highestExpenses;

  @override
  Widget build(BuildContext context) {
    final maxAmount = months
        .expand((month) => [month.income, month.expenses])
        .fold<double>(
            1, (highest, amount) => amount > highest ? amount : highest);
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              appText(context, 'Monthly comparison'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 3),
            Text(
              appText(context, 'Income and expenses over the last 6 months'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 170,
              child: BarChart(
                BarChartData(
                  maxY: maxAmount * 1.15,
                  barGroups: [
                    for (var index = 0; index < months.length; index++)
                      BarChartGroupData(
                        x: index,
                        barsSpace: 4,
                        barRods: [
                          BarChartRodData(
                            toY: months[index].income,
                            color: primary,
                            width: 9,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          BarChartRodData(
                            toY: months[index].expenses,
                            color: const Color(0xFFC9DF8B),
                            width: 9,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                  ],
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= months.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Text(
                              localizedDate(
                                context,
                                'MMM',
                                months[index].month,
                              ),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color:
                          Theme.of(context).dividerColor.withValues(alpha: 0.4),
                      strokeWidth: 0.7,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _LegendDot(color: primary, label: appText(context, 'Income')),
                const SizedBox(width: 18),
                _LegendDot(
                  color: const Color(0xFFC9DF8B),
                  label: appText(context, 'Expenses'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 12),
            _MonthlyInsight(
              label: appText(context, 'Highest recorded income'),
              summary: highestIncome,
              income: true,
            ),
            const SizedBox(height: 8),
            _MonthlyInsight(
              label: appText(context, 'Highest recorded expenses'),
              summary: highestExpenses,
              income: false,
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthlyInsight extends StatelessWidget {
  const _MonthlyInsight({
    required this.label,
    required this.summary,
    required this.income,
  });

  final String label;
  final MonthlyFinanceTotals? summary;
  final bool income;

  @override
  Widget build(BuildContext context) {
    final amount = summary == null
        ? null
        : income
            ? summary!.income
            : summary!.expenses;
    return Row(
      children: [
        Icon(
          income ? Icons.trending_up_rounded : Icons.trending_down_rounded,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            summary == null
                ? appText(
                    context,
                    '{label} · Add records to compare months',
                    values: {'label': label},
                  )
                : appText(
                    context,
                    '{label} · {month}',
                    values: {
                      'label': label,
                      'month': localizedDate(
                        context,
                        'MMMM yyyy',
                        summary!.month,
                      ),
                    },
                  ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (amount != null)
          Text(
            localizedMoney(context, amount),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
      ],
    );
  }
}

class _ReportMetric extends StatelessWidget {
  const _ReportMetric({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 13),
            Text(title, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _showMonthlySavingsDialog(
  BuildContext context,
  WidgetRef ref, {
  required DateTime month,
  required double monthlyIncome,
  required double currentSavings,
}) async {
  final formKey = GlobalKey<FormState>();
  final savingsController = TextEditingController(
    text: currentSavings.toStringAsFixed(2).replaceFirst(
          RegExp(r'\.?0+$'),
          '',
        ),
  );
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(appText(dialogContext, 'Set monthly savings')),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              appText(
                dialogContext,
                'Monthly income: {amount}',
                values: {
                  'amount': localizedMoney(dialogContext, monthlyIncome)
                },
              ),
            ),
            const SizedBox(height: 8),
            Text(
              appText(
                dialogContext,
                'Savings must be less than monthly income.',
              ),
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: savingsController,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: appText(dialogContext, 'Savings amount'),
                prefixText: '৳ ',
              ),
              validator: (value) {
                final amount = double.tryParse((value ?? '').trim());
                if (amount == null || !amount.isFinite || amount < 0) {
                  return appText(
                    dialogContext,
                    'Enter zero or a positive amount.',
                  );
                }
                if (!isValidMonthlySavings(amount, monthlyIncome)) {
                  return appText(
                    dialogContext,
                    'Savings must be less than monthly income.',
                  );
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(appText(dialogContext, 'Cancel')),
        ),
        FilledButton(
          onPressed: () async {
            if (!formKey.currentState!.validate()) return;
            final amount = double.parse(savingsController.text.trim());
            Navigator.of(dialogContext).pop();
            try {
              await ref
                  .read(financeProvider.notifier)
                  .saveMonthlySavings(month, amount);
            } catch (error) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    appText(
                      context,
                      'Could not save savings: {error}',
                      values: {
                        'error':
                            error.toString().replaceFirst('Bad state: ', ''),
                      },
                    ),
                  ),
                ),
              );
            }
          },
          child: Text(appText(dialogContext, 'Save savings')),
        ),
      ],
    ),
  );
  savingsController.dispose();
}

Future<void> showTransactionSheet(
  BuildContext context,
  WidgetRef ref, {
  FinanceTransaction? existing,
}) async {
  final formKey = GlobalKey<FormState>();
  final titleController = TextEditingController(text: existing?.title ?? '');
  final amountController = TextEditingController(
    text: existing?.amount.toStringAsFixed(0) ?? '',
  );
  var type = existing?.type ?? TransactionType.expense;
  var category = existing?.category ?? expenseCategories.first.name;
  var paymentMethod = existing?.paymentMethod ?? paymentMethods.first;
  var date = existing?.date ?? DateTime.now();

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setSheetState) {
        final categoryOptions = type == TransactionType.expense
            ? expenseCategories.map((item) => item.name).toList()
            : incomeCategories;
        if (!categoryOptions.contains(category)) {
          category = categoryOptions.first;
        }
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 18,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    appText(
                      context,
                      existing == null ? 'Add transaction' : 'Edit transaction',
                    ),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<TransactionType>(
                    segments: [
                      ButtonSegment(
                        value: TransactionType.expense,
                        label: Text(appText(context, 'Expense')),
                        icon: Icon(Icons.north_east_rounded),
                      ),
                      ButtonSegment(
                        value: TransactionType.income,
                        label: Text(appText(context, 'Income')),
                        icon: Icon(Icons.south_west_rounded),
                      ),
                    ],
                    selected: {type},
                    onSelectionChanged: (selection) {
                      setSheetState(() {
                        type = selection.first;
                        category = type == TransactionType.expense
                            ? expenseCategories.first.name
                            : incomeCategories.first;
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: titleController,
                    maxLength: 60,
                    decoration: InputDecoration(
                      labelText: appText(context, 'Description'),
                      hintText: appText(context, 'e.g. Lunch with friends'),
                      counterText: '',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? appText(context, 'Add a description')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: amountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: appText(context, 'Amount'),
                      prefixText: '৳ ',
                    ),
                    validator: (value) {
                      final amount = double.tryParse(value ?? '');
                      return amount == null || !amount.isFinite || amount <= 0
                          ? appText(context, 'Enter an amount above zero')
                          : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: InputDecoration(
                      labelText: appText(context, 'Category'),
                    ),
                    items: categoryOptions
                        .map(
                          (item) => DropdownMenuItem(
                            value: item,
                            child: Text(localizedCategory(context, item)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setSheetState(() => category = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: paymentMethod,
                    decoration: InputDecoration(
                      labelText: appText(context, 'Payment method'),
                    ),
                    items: paymentMethods
                        .map(
                          (item) => DropdownMenuItem(
                            value: item,
                            child: Text(localizedPaymentMethod(context, item)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setSheetState(() => paymentMethod = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final selected = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (selected != null) {
                        setSheetState(() => date = selected);
                      }
                    },
                    icon: const Icon(Icons.calendar_today_rounded, size: 18),
                    label: Text(
                      localizedDate(context, 'EEE, MMM d, y', date),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        final transaction = FinanceTransaction(
                          id: existing?.id ??
                              DateTime.now().microsecondsSinceEpoch.toString(),
                          type: type,
                          title: titleController.text.trim(),
                          category: category,
                          amount: double.parse(amountController.text),
                          date: date,
                          paymentMethod: paymentMethod,
                        );
                        try {
                          await ref
                              .read(financeProvider.notifier)
                              .saveTransaction(transaction);
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                        } catch (error) {
                          if (sheetContext.mounted) {
                            ScaffoldMessenger.of(sheetContext).showSnackBar(
                              SnackBar(
                                content: Text(
                                  appText(
                                    context,
                                    'Could not save: {error}',
                                    values: {'error': '$error'},
                                  ),
                                ),
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        appText(
                          context,
                          existing == null
                              ? 'Save transaction'
                              : 'Save changes',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
  titleController.dispose();
  amountController.dispose();
}

Future<void> _confirmDelete(
  BuildContext context,
  WidgetRef ref,
  FinanceTransaction transaction,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(appText(context, 'Delete transaction?')),
      content: Text(
        appText(
          context,
          '“{title}” will be removed.',
          values: {'title': transaction.title},
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(appText(context, 'Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(appText(context, 'Delete')),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    await ref.read(financeProvider.notifier).deleteTransaction(transaction.id);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            appText(
              context,
              'Could not delete: {error}',
              values: {'error': '$error'},
            ),
          ),
        ),
      );
    }
  }
}

Future<void> showBudgetEditor(
  BuildContext context,
  WidgetRef ref,
  Map<String, double> currentBudgets,
) async {
  final controllers = {
    for (final category in expenseCategories)
      category.name: TextEditingController(
        text: (currentBudgets[category.name] ?? category.budget)
            .toStringAsFixed(0),
      ),
  };
  final formKey = GlobalKey<FormState>();
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewInsetsOf(sheetContext).bottom + 18,
        ),
        child: Form(
          key: formKey,
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(
                appText(sheetContext, 'Edit monthly limits'),
                style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 14),
              for (final category in expenseCategories) ...[
                TextFormField(
                  controller: controllers[category.name],
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText:
                        '${category.icon}  ${localizedCategory(sheetContext, category.name)}',
                    prefixText: '৳ ',
                  ),
                  validator: (value) {
                    final amount = double.tryParse(value ?? '');
                    return amount == null || !amount.isFinite || amount < 0
                        ? appText(
                            sheetContext,
                            'Enter zero or a positive amount',
                          )
                        : null;
                  },
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final budgets = {
                    for (final category in expenseCategories)
                      category.name:
                          double.parse(controllers[category.name]!.text),
                  };
                  try {
                    await ref
                        .read(financeProvider.notifier)
                        .saveBudgets(budgets);
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                  } catch (error) {
                    if (sheetContext.mounted) {
                      ScaffoldMessenger.of(sheetContext).showSnackBar(
                        SnackBar(
                          content: Text(
                            appText(
                              sheetContext,
                              'Could not save limits: {error}',
                              values: {'error': '$error'},
                            ),
                          ),
                        ),
                      );
                    }
                  }
                },
                child: Text(appText(sheetContext, 'Save limits')),
              ),
            ],
          ),
        ),
      ),
    );
  } finally {
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }
}
