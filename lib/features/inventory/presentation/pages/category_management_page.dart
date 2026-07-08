import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/confirm_action_dialog.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/category_entity.dart';
import '../bloc/category/category_bloc.dart';
import '../bloc/category/category_event.dart';
import '../bloc/category/category_state.dart';
import '../inventory_context.dart';

class CategoryManagementPage extends StatelessWidget {
  const CategoryManagementPage({super.key});

  @override
  Widget build(BuildContext context) {
    final inventoryContext = InventoryContext.of(context);
    return BlocProvider(
      create: (_) =>
          sl<CategoryBloc>()
            ..add(LoadCategoriesRequested(inventoryContext.shopId)),
      child: _CategoryView(inventoryContext: inventoryContext),
    );
  }
}

class _CategoryView extends StatelessWidget {
  const _CategoryView({required this.inventoryContext});

  final InventoryContext inventoryContext;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Categories'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add category'),
      ),
      body: BlocConsumer<CategoryBloc, CategoryState>(
        listener: (context, state) {
          if (state.status == CategoryStatus.failure) {
            AppUtils.showSnackBar(
              context,
              MsgType.error,
              state.errorMessage ?? 'Unable to update categories',
            );
          }
        },
        builder: (context, state) {
          if (state.status == CategoryStatus.loading &&
              state.categories.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2.5),
            );
          }
          if (state.categories.isEmpty) {
            return _EmptyCategories(onAdd: () => _openEditor(context));
          }

          final categories = [...state.categories]
            ..sort((a, b) {
              if (a.active != b.active) return a.active ? -1 : 1;
              return a.name.toLowerCase().compareTo(b.name.toLowerCase());
            });
          final assignedProducts = categories.fold<int>(
            0,
            (sum, category) => sum + category.productCount,
          );

          return RefreshIndicator(
            onRefresh: () async => context.read<CategoryBloc>().add(
              LoadCategoriesRequested(inventoryContext.shopId),
            ),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                if (state.status == CategoryStatus.saving)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: LinearProgressIndicator(
                      minHeight: 2,
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                _CategoriesSummary(
                  total: categories.length,
                  active: state.activeCategories.length,
                  products: assignedProducts,
                ),
                const SizedBox(height: 24),
                const _SectionHeader(
                  title: 'Product categories',
                  subtitle: 'Organize products for faster browsing and sales',
                ),
                const SizedBox(height: 9),
                _CategoryList(
                  categories: categories,
                  onEdit: (category) =>
                      _openEditor(context, category: category),
                  onToggle: (category, active) => context
                      .read<CategoryBloc>()
                      .add(ToggleCategoryActiveRequested(category.id, active)),
                  onDelete: (category) => _confirmDelete(context, category),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openEditor(BuildContext context, {CategoryEntity? category}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: context.read<CategoryBloc>(),
        child: _CategoryEditorSheet(
          inventoryContext: inventoryContext,
          category: category,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    CategoryEntity category,
  ) async {
    if (category.productCount > 0) {
      AppUtils.showSnackBar(
        context,
        MsgType.info,
        'Move or remove products from this category before deleting it',
      );
      return;
    }
    final bloc = context.read<CategoryBloc>();
    await showConfirmActionDialog(
      context,
      title: 'Delete category?',
      message: 'Delete “${category.name}”? This action cannot be undone.',
      confirmLabel: 'Delete category',
      action: () async => bloc.add(DeleteCategoryRequested(category.id)),
    );
  }
}

class _CategoriesSummary extends StatelessWidget {
  const _CategoriesSummary({
    required this.total,
    required this.active,
    required this.products,
  });

  final int total;
  final int active;
  final int products;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.category_outlined,
                  color: AppColors.primaryDark,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Catalog organization',
                      style: textTheme.bodyTextMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Keep products structured and easy to find',
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: AppColors.border),
          const SizedBox(height: 13),
          Row(
            children: [
              _SummaryValue(value: '$total', label: 'Total'),
              const _SummaryDivider(),
              _SummaryValue(value: '$active', label: 'Active'),
              const _SummaryDivider(),
              _SummaryValue(value: '$products', label: 'Products'),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyTextLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: textTheme.bodyMiniSubTitle?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryDivider extends StatelessWidget {
  const _SummaryDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 28, color: AppColors.border);
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textTheme.bodyTextMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: textTheme.bodyTextSmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _CategoryList extends StatelessWidget {
  const _CategoryList({
    required this.categories,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final List<CategoryEntity> categories;
  final ValueChanged<CategoryEntity> onEdit;
  final void Function(CategoryEntity category, bool active) onToggle;
  final ValueChanged<CategoryEntity> onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            for (var index = 0; index < categories.length; index++) ...[
              _CategoryRow(
                category: categories[index],
                onEdit: () => onEdit(categories[index]),
                onToggle: (active) => onToggle(categories[index], active),
                onDelete: () => onDelete(categories[index]),
              ),
              if (index != categories.length - 1)
                const Divider(height: 1, indent: 68, endIndent: 14),
            ],
          ],
        ),
      ),
    );
  }
}

enum _CategoryAction { edit, activate, deactivate, delete }

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final CategoryEntity category;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final name = category.name.trim();
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();
    final productLabel = category.productCount == 1 ? 'product' : 'products';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: category.active
                      ? AppColors.primaryLight
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  initial,
                  style: textTheme.bodyTextMedium?.copyWith(
                    color: category.active
                        ? AppColors.primaryDark
                        : AppColors.textSecondary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            category.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyTextMedium?.copyWith(
                              color: category.active
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (!category.active) ...[
                          const SizedBox(width: 7),
                          const _InactiveBadge(),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${category.productCount} $productLabel',
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<_CategoryAction>(
                tooltip: 'Category actions',
                color: AppColors.card,
                icon: const Icon(
                  Icons.more_vert_rounded,
                  color: AppColors.textSecondary,
                  size: 21,
                ),
                onSelected: (action) {
                  switch (action) {
                    case _CategoryAction.edit:
                      onEdit();
                    case _CategoryAction.activate:
                      onToggle(true);
                    case _CategoryAction.deactivate:
                      onToggle(false);
                    case _CategoryAction.delete:
                      onDelete();
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: _CategoryAction.edit,
                    child: _MenuAction(
                      icon: Icons.edit_outlined,
                      label: 'Edit category',
                    ),
                  ),
                  PopupMenuItem(
                    value: category.active
                        ? _CategoryAction.deactivate
                        : _CategoryAction.activate,
                    child: _MenuAction(
                      icon: category.active
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      label: category.active ? 'Mark inactive' : 'Mark active',
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: _CategoryAction.delete,
                    child: _MenuAction(
                      icon: Icons.delete_outline_rounded,
                      label: category.productCount > 0
                          ? 'Delete (in use)'
                          : 'Delete category',
                      destructive: true,
                      muted: category.productCount > 0,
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
}

class _InactiveBadge extends StatelessWidget {
  const _InactiveBadge();

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'Inactive',
        style: textTheme.bodyMiniSubTitle?.copyWith(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _MenuAction extends StatelessWidget {
  const _MenuAction({
    required this.icon,
    required this.label,
    this.destructive = false,
    this.muted = false,
  });

  final IconData icon;
  final String label;
  final bool destructive;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final color = muted
        ? AppColors.muted
        : destructive
        ? AppColors.danger
        : AppColors.textPrimary;
    return Row(
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(width: 11),
        Text(
          label,
          style: textTheme.bodyTextSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _EmptyCategories extends StatelessWidget {
  const _EmptyCategories({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(21),
              ),
              child: const Icon(
                Icons.category_outlined,
                size: 31,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'No product categories',
              style: textTheme.bodyTextLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Create a category to keep products organized and easy to find.',
              textAlign: TextAlign.center,
              style: textTheme.bodyTextSmall?.copyWith(
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add category'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryEditorSheet extends StatefulWidget {
  const _CategoryEditorSheet({required this.inventoryContext, this.category});

  final InventoryContext inventoryContext;
  final CategoryEntity? category;

  @override
  State<_CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends State<_CategoryEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.category?.name ?? '',
  );

  bool get _isEditing => widget.category != null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final bloc = context.read<CategoryBloc>();
    if (_isEditing) {
      bloc.add(
        UpdateCategoryRequested(
          categoryId: widget.category!.id,
          name: _name.text.trim(),
        ),
      );
    } else {
      bloc.add(
        AddCategoryRequested(
          businessId: widget.inventoryContext.businessId,
          shopId: widget.inventoryContext.shopId,
          name: _name.text.trim(),
        ),
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return SafeArea(
      top: false,
      bottom: true,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _isEditing ? 'Edit category' : 'Add category',
                  style: textTheme.bodyTextLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isEditing
                      ? 'Update how this category appears across the shop.'
                      : 'Use a clear name customers and staff can recognize.',
                  style: textTheme.bodyTextSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                CustomTextField(
                  controller: _name,
                  labelText: 'Category name',
                  hintText: 'e.g. Dairy',
                  icon: Icons.category_outlined,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Category name is required'
                      : null,
                ),
                const SizedBox(height: 20),
                CustomButton(
                  text: _isEditing ? 'Save changes' : 'Add category',
                  onPressed: _save,
                  minHeight: 50,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
