import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/app_identity.dart';
import 'package:finances/ui/retirement/fire_outlook_card.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/category_spend_pace.dart';
import 'package:finances/ui/categories/categories_spending_pane.dart';
import 'package:finances/ui/categories/category_browse_list.dart';
import 'package:finances/ui/categories/category_detail_screen.dart';
import 'package:finances/ui/categories/category_editor_sheet.dart';
import 'package:finances/ui/categories/category_list_sections.dart';
import 'package:finances/ui/widgets/app_primary_button.dart';

import 'categories_providers.dart';

class const CategoriesScreen() extends ConsumerWidget {
  static const _rightPaneWidth = 640.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesListProvider);
    final pacesAsync = ref.watch(categorySpendPacesProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: EAppHeader(
        eyebrow: AppIdentity.displayName,
        title: 'Categories',
        extraActionLines: 1,
        leading: const ESyncPhaseIcon(),
        automaticallyImplyLeading: false,
        actions: [
          const FireOutlookCard(),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add category',
            onPressed: () => CategoryEditorSheet.show(context, ref: ref),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: _body(
          context,
          ref,
          categoriesAsync: categoriesAsync,
          pacesAsync: pacesAsync,
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref, {
    required AsyncValue<List<SpendCategory>> categoriesAsync,
    required AsyncValue<CategorySpendPaces> pacesAsync,
  }) {
    if (categoriesAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (categoriesAsync.hasError) {
      return Center(
        child: Text(
          '${categoriesAsync.error}',
          style: EText.body.medium.copyWith(color: EColors.danger),
        ),
      );
    }

    final categories = categoriesAsync.requireValue;
    if (categories.isEmpty) return _emptyState(context, ref);

    final CategorySpendPaces spendPaces =
        pacesAsync.asData?.value ?? CategorySpendPaces.none;
    final pacesByCategoryId = {
      for (final spendPace in spendPaces.paces) spendPace.categoryId: spendPace,
    };
    final sections = CategoryListSections.from(
      categories: categories,
      pacesByCategoryId: pacesByCategoryId,
    ).sections;

    return ESplitPanes(
      kind: ESplitPanesKind.browse,
      initialSizedWidth: _rightPaneWidth,
      maxSizedWidth: _rightPaneWidth,
      left: CategoryBrowseList(
        sections: sections,
        pacesByCategoryId: pacesByCategoryId,
        onCategorySelected: (category) =>
            CategoryDetailScreen.show(context, categoryId: category.id),
      ),
      right: CategoriesSpendingPane(
        pacesByCategoryId: pacesByCategoryId,
        excludedFromLifestyleMonthlyCents: spendPaces
            .excludedFromLifestyleMonthlyCents(CategorySpendWindow.oneYear),
      ),
    );
  }

  Widget _emptyState(BuildContext context, WidgetRef ref) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(ELayout.spaceXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('No categories yet', style: EText.section),
            ELayout.vSpace.sm,
            Text(
              'Add categories to organize spending.',
              style: EText.body.medium,
              textAlign: TextAlign.center,
            ),
            ELayout.vSpace.lg,
            AppPrimaryButton(
              onPressed: () => CategoryEditorSheet.show(context, ref: ref),
              child: const Text('Add category'),
            ),
          ],
        ),
      ),
    );
  }
}
