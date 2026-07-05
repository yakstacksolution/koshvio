import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_switch.dart';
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
    final ctx = InventoryContext.of(context);
    return BlocProvider(
      create: (_) =>
          sl<CategoryBloc>()..add(LoadCategoriesRequested(ctx.shopId)),
      child: _CategoryView(ctx: ctx),
    );
  }
}

class _CategoryView extends StatelessWidget {
  const _CategoryView({required this.ctx});

  final InventoryContext ctx;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Categories'),
        elevation: 0,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context),
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add),
        label: const Text('Add category'),
      ),
      body: BlocConsumer<CategoryBloc, CategoryState>(
        listener: (context, state) {
          if (state.status == CategoryStatus.failure) {
            AppUtils.showSnackBar(
              context,
              MsgType.error,
              state.errorMessage ?? 'Error',
            );
          }
        },
        builder: (context, state) {
          if (state.status == CategoryStatus.loading &&
              state.categories.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.categories.isEmpty) {
            return Center(
              child: Text(
                'No categories yet. Add your first category.',
                style: KoshvioTheme.getTextTheme(
                  context,
                ).bodyTextMedium?.copyWith(color: AppColors.textSecondary),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: state.categories.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _CategoryCard(
              category: state.categories[i],
              onEdit: () => _openEditor(context, category: state.categories[i]),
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
        child: _CategoryEditorSheet(ctx: ctx, category: category),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.onEdit});

  final CategoryEntity category;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.name,
                  style: textTheme.bodyTextMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${category.productCount} products',
                  style: textTheme.bodyTextSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          CustomSwitchWidget(
            value: category.active,
            onChanged: (v) => context.read<CategoryBloc>().add(
              ToggleCategoryActiveRequested(category.id, v),
            ),
          ),
          IconButton(
            onPressed: onEdit,
            icon: const Icon(
              Icons.edit_outlined,
              size: 19,
              color: AppColors.textSecondary,
            ),
          ),
          IconButton(
            onPressed: () => context.read<CategoryBloc>().add(
              DeleteCategoryRequested(category.id),
            ),
            icon: const Icon(
              Icons.delete_outline,
              size: 19,
              color: AppColors.danger,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryEditorSheet extends StatefulWidget {
  const _CategoryEditorSheet({required this.ctx, this.category});

  final InventoryContext ctx;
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
          businessId: widget.ctx.businessId,
          shopId: widget.ctx.shopId,
          name: _name.text.trim(),
        ),
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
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
                style: KoshvioTheme.getTextTheme(
                  context,
                ).bodyTextLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _name,
                labelText: 'Category name',
                hintText: 'e.g. Dairy',
                icon: Icons.category_outlined,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),
              const SizedBox(height: 20),
              CustomButton(
                text: _isEditing ? 'Save' : 'Add category',
                onPressed: _save,
                minHeight: 50,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
