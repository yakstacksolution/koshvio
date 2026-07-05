import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/unit_entity.dart';
import '../bloc/unit/unit_bloc.dart';
import '../bloc/unit/unit_event.dart';
import '../bloc/unit/unit_state.dart';
import '../inventory_context.dart';

class UnitManagementPage extends StatelessWidget {
  const UnitManagementPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ctx = InventoryContext.of(context);
    return BlocProvider(
      create: (_) => sl<UnitBloc>()..add(LoadUnitsRequested(ctx.shopId)),
      child: _UnitView(ctx: ctx),
    );
  }
}

class _UnitView extends StatelessWidget {
  const _UnitView({required this.ctx});

  final InventoryContext ctx;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Units'),
        elevation: 0,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context),
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add),
        label: const Text('Add unit'),
      ),
      body: BlocConsumer<UnitBloc, UnitState>(
        listener: (context, state) {
          if (state.status == UnitStatus.failure) {
            AppUtils.showSnackBar(
              context,
              MsgType.error,
              state.errorMessage ?? 'Error',
            );
          }
        },
        builder: (context, state) {
          if (state.status == UnitStatus.loading && state.units.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.units.isEmpty) {
            return const _EmptyHint(
              icon: Icons.straighten_rounded,
              message: 'No units yet. Add your first unit.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: state.units.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _UnitCard(
              unit: state.units[i],
              onEdit: () => _openEditor(context, unit: state.units[i]),
            ),
          );
        },
      ),
    );
  }

  void _openEditor(BuildContext context, {UnitEntity? unit}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: context.read<UnitBloc>(),
        child: _UnitEditorSheet(ctx: ctx, unit: unit),
      ),
    );
  }
}

class _UnitCard extends StatelessWidget {
  const _UnitCard({required this.unit, required this.onEdit});

  final UnitEntity unit;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                Row(
                  children: [
                    Text(
                      unit.name,
                      style: textTheme.bodyTextMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (unit.isSystem)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'System',
                          style: textTheme.bodyTextSmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Short: ${unit.shortName}',
                  style: textTheme.bodyTextSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (!unit.isSystem) ...[
            IconButton(
              onPressed: onEdit,
              icon: const Icon(
                Icons.edit_outlined,
                size: 19,
                color: AppColors.textSecondary,
              ),
            ),
            IconButton(
              onPressed: () =>
                  context.read<UnitBloc>().add(DeleteUnitRequested(unit.id)),
              icon: const Icon(
                Icons.delete_outline,
                size: 19,
                color: AppColors.danger,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _UnitEditorSheet extends StatefulWidget {
  const _UnitEditorSheet({required this.ctx, this.unit});

  final InventoryContext ctx;
  final UnitEntity? unit;

  @override
  State<_UnitEditorSheet> createState() => _UnitEditorSheetState();
}

class _UnitEditorSheetState extends State<_UnitEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.unit?.name ?? '',
  );
  late final TextEditingController _short = TextEditingController(
    text: widget.unit?.shortName ?? '',
  );

  bool get _isEditing => widget.unit != null;

  @override
  void dispose() {
    _name.dispose();
    _short.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final bloc = context.read<UnitBloc>();
    if (_isEditing) {
      bloc.add(
        UpdateUnitRequested(
          unitId: widget.unit!.id,
          name: _name.text.trim(),
          shortName: _short.text.trim(),
        ),
      );
    } else {
      bloc.add(
        AddUnitRequested(
          businessId: widget.ctx.businessId,
          shopId: widget.ctx.shopId,
          name: _name.text.trim(),
          shortName: _short.text.trim(),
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
                _isEditing ? 'Edit unit' : 'Add unit',
                style: KoshvioTheme.getTextTheme(
                  context,
                ).bodyTextLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _name,
                labelText: 'Unit name',
                hintText: 'e.g. Carton',
                icon: Icons.straighten_rounded,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: _short,
                labelText: 'Short name',
                hintText: 'e.g. ctn',
                icon: Icons.short_text_rounded,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Short name is required'
                    : null,
              ),
              const SizedBox(height: 20),
              CustomButton(
                text: _isEditing ? 'Save' : 'Add unit',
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

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: AppColors.muted),
          const SizedBox(height: 12),
          Text(
            message,
            style: KoshvioTheme.getTextTheme(
              context,
            ).bodyTextMedium?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
