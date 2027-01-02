import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'activity/activity_screen.dart';
import 'banks/banks_screen.dart';
import 'categories/categories_screen.dart';
import 'life_events/life_events_screen.dart';
import 'more/destination_summaries.dart';
import 'more/more_screen.dart';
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
  final bool inSidebar = true,
  final String? phoneLabel,

  /// Widest the screen grows before it sits centered beside the sidebar.
  final double columnWidth = 1280,
}) {
  overview('Overview', Icons.insights),
  explore('Explore', Icons.travel_explore),
  plan('Plan', Icons.trending_up),
  events('Life Events', Icons.flag_outlined, phoneLabel: 'Events'),
  activity('Activity', Icons.receipt_long_outlined),
  more(
    'More',
    Icons.more_horiz,
    inSidebar: false,
    columnWidth: _Destination.readingColumnWidth,
  ),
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

  Widget _root(BuildContext context, _Destination destination) {
    final VoidCallback? backToMore = _showsSidebar(context)
        ? null
        : () => _show(_Destination.more);
    return switch (destination) {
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
      _Destination.more => _moreScreen(),
      _Destination.recurring => RecurringPaymentsScreen(onBack: backToMore),
      _Destination.banks => BanksScreen(onBack: backToMore),
      _Destination.events => const LifeEventsScreen(),
      _Destination.categories => CategoriesScreen(onBack: backToMore),
      _Destination.settings => SettingsScreen(onBack: backToMore),
    };
  }

  Widget _moreScreen() => MoreScreen(
    cards: [
      for (final (destination, summary) in const [
        (_Destination.recurring, RecurringSummary()),
        (_Destination.banks, BanksSummary()),
        (_Destination.categories, CategoriesSummary()),
        (_Destination.settings, SettingsSummary()),
      ])
        MoreDestinationCard(
          icon: destination.icon,
          title: destination.label,
          summary: summary,
          onSelected: () => _show(destination),
        ),
    ],
  );

  bool _showsSidebar(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 720;

  @override
  Widget build(BuildContext context) {
    final bool sidebar = _showsSidebar(context);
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
        builder: (context) => _root(context, destination),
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
      ],
      selectedIndex: primary.indexOf(
        _active.onPhoneBar ? _active : _Destination.more,
      ),
      onSelected: (index) => _show(primary[index]),
    );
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
          for (final item in _Destination.values.where(
            (item) => item.inSidebar,
          )) ...[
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
