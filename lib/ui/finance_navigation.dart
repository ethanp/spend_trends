import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'activity/activity_screen.dart';
import 'banks/banks_screen.dart';
import 'categories/categories_screen.dart';
import 'life_events/life_events_screen.dart';
import 'recurring/recurring_payments_screen.dart';
import 'retirement/retirement_screen.dart';
import 'settings/settings_screen.dart';
import 'trends/explore_comparison_selection.dart';
import 'trends/explore_screen.dart';
import 'trends/overview_screen.dart';

enum _Destination(
  final String label,
  final IconData icon, {
  final bool onPhoneBar = true,
  final String? phoneLabel,

  /// Widest the screen grows before it sits centered beside the sidebar.
  final double columnWidth = 1280,
}) {
  overview('Overview', Icons.insights),
  explore('Explore', Icons.travel_explore),
  plan('Plan', Icons.trending_up),
  events('Life Events', Icons.flag_outlined, phoneLabel: 'Events'),
  activity('Activity', Icons.receipt_long_outlined),
  recurring(
    'Recurring',
    Icons.event_repeat_outlined,
    onPhoneBar: false,
    columnWidth: _Destination.readingColumnWidth,
  ),
  banks('Banks', Icons.account_balance_outlined, onPhoneBar: false),
  categories('Categories', Icons.label_outline, onPhoneBar: false),
  settings(
    'Settings',
    Icons.settings_outlined,
    onPhoneBar: false,
    columnWidth: _Destination.readingColumnWidth,
  );

  static const readingColumnWidth =
      ELayout.contentMaxWidth + 2 * ELayout.spaceLg;
}

class const FinanceNavigation({super.key}) extends StatefulWidget {
  @override
  State<FinanceNavigation> createState() => _FinanceNavigationState();
}

class _FinanceNavigationState() extends State<FinanceNavigation> {
  _Destination _active = _Destination.overview;
  _Destination _exploreOrigin = _Destination.overview;
  bool _showCategoryFirst = false;
  final _stacks = <_Destination, GlobalKey<NavigatorState>>{
    _Destination.overview: GlobalKey<NavigatorState>(),
  };

  void _show(_Destination destination, {bool fromComparison = false}) {
    if (destination == _active) {
      _stacks[destination]?.currentState?.popUntil((route) => route.isFirst);
    }
    if (_active == destination) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      if (destination == _Destination.explore) {
        if (fromComparison) {
          _exploreOrigin = _active;
          _showCategoryFirst = _active == _Destination.overview;
          _stacks[destination] = GlobalKey<NavigatorState>();
        }
      }
      _stacks.putIfAbsent(destination, () => GlobalKey<NavigatorState>());
      _active = destination;
    });
  }

  void _exploreSelection() => _show(_Destination.explore, fromComparison: true);

  void _openComparisonActivity(SelectedSpendingCategory? category) {
    _stacks[_Destination.explore]!.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => ActivityScreen(comparison: true, category: category),
      ),
    );
  }

  Widget _root(_Destination destination) => switch (destination) {
    _Destination.overview => OverviewScreen(
      onExploreSelected: _exploreSelection,
    ),
    _Destination.explore => ExploreScreen(
      showSelectedCategoryFirst: _showCategoryFirst,
      onActivitySelected: _openComparisonActivity,
      onBack: () => _show(_exploreOrigin),
    ),
    _Destination.plan => const RetirementScreen(),
    _Destination.activity => const ActivityScreen(),
    _Destination.recurring => const RecurringPaymentsScreen(),
    _Destination.banks => const BanksScreen(),
    _Destination.events => const LifeEventsScreen(),
    _Destination.categories => const CategoriesScreen(),
    _Destination.settings => const SettingsScreen(),
  };

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final bool sidebar = width >= 720;
    final double railWidth = sidebar ? 174 : 0;
    return EScaffoldShell(
      contentMaxWidth: double.infinity,
      bottomBar: sidebar ? null : _phoneTabs(),
      sidebar: EShellSidebar(
        width: railWidth,
        child: sidebar ? _sidebar() : null,
      ),
      body: _destinations(),
    );
  }

  Widget _destinations() => IndexedStack(
    index: _active.index,
    children: [
      for (final destination in _Destination.values)
        TickerMode(
          enabled: _active == destination,
          child: _centeredColumn(destination),
        ),
    ],
  );

  Widget _centeredColumn(_Destination destination) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: destination.columnWidth),
      child: _stack(destination),
    ),
  );

  Widget _stack(_Destination destination) {
    final GlobalKey<NavigatorState>? key = _stacks[destination];
    if (key == null) return const SizedBox.shrink();
    return Navigator(
      key: key,
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => _root(destination),
      ),
    );
  }

  Widget _phoneTabs() {
    final List<_Destination> primary = _Destination.values
        .where((item) => item.onPhoneBar)
        .toList();
    return ETabBar(
      tabs: [
        for (final item in primary)
          ETab(icon: item.icon, label: item.phoneLabel ?? item.label),
        const ETab(icon: Icons.more_horiz, label: 'More'),
      ],
      selectedIndex: _active.onPhoneBar
          ? primary.indexOf(_active)
          : primary.length,
      onSelected: (index) {
        if (index == primary.length) {
          _showManagementMenu();
          return;
        }
        _show(primary[index]);
      },
    );
  }

  Future<void> _showManagementMenu() async {
    final _Destination? destination = await showModalBottomSheet<_Destination>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in _Destination.values.where(
                (item) => !item.onPhoneBar,
              ))
                ListTile(
                  leading: Icon(item.icon),
                  title: Text(item.label),
                  selected: _active == item,
                  onTap: () => Navigator.pop(context, item),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && destination != null) _show(destination);
  }

  Widget _sidebar() => DecoratedBox(
    decoration: const BoxDecoration(
      color: EColors.background,
      border: Border(right: BorderSide(color: EColors.border)),
    ),
    child: SafeArea(
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 18),
        children: [
          for (final item in _Destination.values) ...[
            if (item == _Destination.banks) const Divider(height: 32),
            _sidebarItem(item),
          ],
        ],
      ),
    ),
  );

  Widget _sidebarItem(_Destination item) {
    final bool selected = item == _active;
    final Color color = selected ? EColors.accent : EColors.textSecondary;
    final Widget icon = Icon(item.icon, size: 21, color: color);
    final Widget label = Text(
      item.label,
      textAlign: TextAlign.center,
      style: EText.body.medium.copyWith(
        color: color,
        fontWeight: selected ? FontWeight.w700 : EText.emphasisWeight,
      ),
    );
    return Semantics(
      selected: selected,
      button: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Material(
          borderRadius: BorderRadius.circular(10),
          color: selected ? color.withValues(alpha: .13) : Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _show(item),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                spacing: 10,
                children: [
                  icon,
                  Flexible(child: label),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
