import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/confirm_action_dialog.dart';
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
            return const _UnitsLoadingView();
          }
          if (state.units.isEmpty) {
            return _EmptyHint(onAdd: () => _openEditor(context));
          }
          final systemUnits =
              state.units.where((unit) => unit.isSystem).toList()
                ..sort(_sortUnits);
          final customUnits =
              state.units.where((unit) => !unit.isSystem).toList()
                ..sort(_sortUnits);
          return RefreshIndicator(
            onRefresh: () async =>
                context.read<UnitBloc>().add(LoadUnitsRequested(ctx.shopId)),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                if (state.status == UnitStatus.saving)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: LinearProgressIndicator(
                      minHeight: 2,
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                _UnitsSummary(
                  total: state.units.length,
                  custom: customUnits.length,
                  active: state.activeUnits.length,
                ),
                if (systemUnits.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const _ListSectionHeader(
                    title: 'System units',
                    subtitle: 'Built-in units available for every product',
                  ),
                  const SizedBox(height: 9),
                  _UnitGroup(
                    units: systemUnits,
                    onEdit: (_) {},
                    onToggle: (_, _) {},
                    onDelete: (_) {},
                  ),
                ],
                if (customUnits.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const _ListSectionHeader(
                    title: 'Custom units',
                    subtitle: 'Units created specifically for this shop',
                  ),
                  const SizedBox(height: 9),
                  _UnitGroup(
                    units: customUnits,
                    onEdit: (unit) => _openEditor(context, unit: unit),
                    onToggle: (unit, active) => context.read<UnitBloc>().add(
                      ToggleUnitActiveRequested(unit.id, active),
                    ),
                    onDelete: (unit) => _confirmDelete(context, unit),
                  ),
                ],
              ],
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

  Future<void> _confirmDelete(BuildContext context, UnitEntity unit) async {
    final bloc = context.read<UnitBloc>();
    await showConfirmActionDialog(
      context,
      title: 'Delete unit?',
      message:
          'Delete “${unit.name} (${unit.shortName})”? Products using this '
          'unit may need to be updated first.',
      confirmLabel: 'Delete unit',
      action: () async => bloc.add(DeleteUnitRequested(unit.id)),
    );
  }

  static int _sortUnits(UnitEntity a, UnitEntity b) =>
      a.name.toLowerCase().compareTo(b.name.toLowerCase());
}

class _UnitsSummary extends StatelessWidget {
  const _UnitsSummary({
    required this.total,
    required this.custom,
    required this.active,
  });

  final int total;
  final int custom;
  final int active;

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
        crossAxisAlignment: CrossAxisAlignment.start,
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
                  Icons.straighten_rounded,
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
                      'Measurement units',
                      style: textTheme.bodyTextMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Used for product quantities and stock',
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
              _SummaryValue(value: '$custom', label: 'Custom'),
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

class _ListSectionHeader extends StatelessWidget {
  const _ListSectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Row(
      children: [
        Expanded(
          child: Column(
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
          ),
        ),
      ],
    );
  }
}

class _UnitGroup extends StatelessWidget {
  const _UnitGroup({
    required this.units,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final List<UnitEntity> units;
  final ValueChanged<UnitEntity> onEdit;
  final void Function(UnitEntity unit, bool active) onToggle;
  final ValueChanged<UnitEntity> onDelete;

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
            for (var index = 0; index < units.length; index++) ...[
              _UnitRow(
                unit: units[index],
                onEdit: () => onEdit(units[index]),
                onToggle: (active) => onToggle(units[index], active),
                onDelete: () => onDelete(units[index]),
              ),
              if (index != units.length - 1)
                const Divider(height: 1, indent: 68, endIndent: 14),
            ],
          ],
        ),
      ),
    );
  }
}

enum _UnitAction { edit, activate, deactivate, delete }

class _UnitRow extends StatelessWidget {
  const _UnitRow({
    required this.unit,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final UnitEntity unit;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final shortName = unit.shortName.trim().isEmpty
        ? '—'
        : unit.shortName.trim();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: unit.isSystem ? null : onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: unit.isSystem
                      ? const Color(0xFFF1F5F9)
                      : AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  shortName.length > 4
                      ? shortName.substring(0, 4).toUpperCase()
                      : shortName.toUpperCase(),
                  maxLines: 1,
                  style: textTheme.bodyMiniSubTitle?.copyWith(
                    color: unit.isSystem
                        ? AppColors.textSecondary
                        : AppColors.primaryDark,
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
                            unit.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyTextMedium?.copyWith(
                              color: unit.active
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (!unit.active) ...[
                          const SizedBox(width: 7),
                          const _StatusBadge(label: 'Inactive'),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      unit.isSystem
                          ? '$shortName  •  System unit'
                          : '$shortName  •  Custom unit',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (unit.isSystem)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Tooltip(
                    message: 'System unit',
                    child: Icon(
                      Icons.lock_outline_rounded,
                      size: 18,
                      color: AppColors.muted,
                    ),
                  ),
                )
              else
                PopupMenuButton<_UnitAction>(
                  tooltip: 'Unit actions',
                  color: AppColors.card,
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: AppColors.textSecondary,
                    size: 21,
                  ),
                  onSelected: (action) {
                    switch (action) {
                      case _UnitAction.edit:
                        onEdit();
                      case _UnitAction.activate:
                        onToggle(true);
                      case _UnitAction.deactivate:
                        onToggle(false);
                      case _UnitAction.delete:
                        onDelete();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: _UnitAction.edit,
                      child: _MenuAction(
                        icon: Icons.edit_outlined,
                        label: 'Edit unit',
                      ),
                    ),
                    PopupMenuItem(
                      value: unit.active
                          ? _UnitAction.deactivate
                          : _UnitAction.activate,
                      child: _MenuAction(
                        icon: unit.active
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        label: unit.active ? 'Mark inactive' : 'Mark active',
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: _UnitAction.delete,
                      child: _MenuAction(
                        icon: Icons.delete_outline_rounded,
                        label: 'Delete unit',
                        destructive: true,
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

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label});

  final String label;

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
        label,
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
  });

  final IconData icon;
  final String label;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final color = destructive ? AppColors.danger : AppColors.textPrimary;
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

class _UnitsLoadingView extends StatelessWidget {
  const _UnitsLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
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
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Name is required'
                      : null,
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
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.onAdd});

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
                Icons.straighten_rounded,
                size: 31,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'No measurement units',
              style: textTheme.bodyTextLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Add a unit to define how product quantities are measured.',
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
              label: const Text('Add unit'),
            ),
          ],
        ),
      ),
    );
  }
}
