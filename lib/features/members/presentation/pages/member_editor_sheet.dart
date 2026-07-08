import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/widgets/confirm_action_dialog.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_checkbox.dart';
import '../../../../core/widgets/custom_dropdown.dart';
import '../../../../core/widgets/custom_switch.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../domain/entities/member_entity.dart';
import '../bloc/member_bloc.dart';
import '../bloc/member_event.dart';

class MemberEditorSheet extends StatefulWidget {
  const MemberEditorSheet({super.key, required this.businessId, this.member});

  final String businessId;
  final MemberEntity? member;

  @override
  State<MemberEditorSheet> createState() => _MemberEditorSheetState();
}

class _MemberEditorSheetState extends State<MemberEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(
    text: widget.member?.email ?? '',
  );

  // Only owner/admin/staff are assignable; owner is reserved for the creator.
  static const _assignableRoles = [MemberRole.admin, MemberRole.staff];

  late MemberRole _role = widget.member?.role ?? MemberRole.staff;
  final Set<MemberPermission> _permissions = {};
  late bool _active = widget.member?.active ?? true;

  bool get _isEditing => widget.member != null;

  @override
  void initState() {
    super.initState();
    if (widget.member != null) {
      _permissions.addAll(widget.member!.permissions);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _save() {
    if (!_isEditing && !(_formKey.currentState?.validate() ?? false)) return;

    final bloc = context.read<MemberBloc>();
    if (_isEditing) {
      bloc.add(
        UpdateMemberRequested(
          businessId: widget.businessId,
          uid: widget.member!.uid,
          role: _role,
          permissions: _permissions,
          active: _active,
        ),
      );
    } else {
      bloc.add(
        AddMemberRequested(
          businessId: widget.businessId,
          email: _email.text.trim(),
          role: _role,
          permissions: _permissions,
        ),
      );
    }
    Navigator.of(context).pop();
  }

  Future<void> _remove() async {
    final bloc = context.read<MemberBloc>();
    final uid = widget.member!.uid;
    Navigator.of(context).pop();
    await showConfirmActionDialog(
      context,
      title: 'Remove member',
      message:
          'This person will lose access to this business. You can add them again later.',
      confirmLabel: 'Remove',
      action: () async => bloc.add(
        RemoveMemberRequested(businessId: widget.businessId, uid: uid),
      ),
    );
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
          child: SingleChildScrollView(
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
                    _isEditing ? 'Edit member' : 'Add member',
                    style: textTheme.bodyTextLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_isEditing)
                    _ReadonlyField(label: 'Member', value: widget.member!.email)
                  else
                    CustomTextField(
                      controller: _email,
                      labelText: 'Member email',
                      hintText: 'name@example.com',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        final value = v?.trim() ?? '';
                        if (value.isEmpty) return 'Email is required';
                        if (!value.contains('@') || !value.contains('.')) {
                          return 'Enter a valid email';
                        }
                        return null;
                      },
                    ),
                  const SizedBox(height: 14),
                  CustomDropdown<MemberRole>(
                    labelText: 'Role',
                    hintText: 'Select role',
                    icon: Icons.shield_outlined,
                    items: _assignableRoles,
                    value: _assignableRoles.contains(_role) ? _role : null,
                    itemLabelBuilder: (r) => r.label,
                    onChanged: (r) =>
                        setState(() => _role = r ?? MemberRole.staff),
                    validator: (_) => null,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _role == MemberRole.admin
                        ? 'Admins can manage the full inventory and team.'
                        : 'Staff can only do what you allow below.',
                    style: textTheme.bodyTextSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (_role == MemberRole.staff) ...[
                    const SizedBox(height: 14),
                    Text(
                      'PERMISSIONS',
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...MemberPermission.values.map(
                      (p) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: CustomCheckbox(
                          value: _permissions.contains(p),
                          label: p.label,
                          isExpanded: true,
                          onChanged: (checked) => setState(() {
                            if (checked == true) {
                              _permissions.add(p);
                            } else {
                              _permissions.remove(p);
                            }
                          }),
                        ),
                      ),
                    ),
                  ],
                  if (_isEditing) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Active',
                            style: textTheme.bodyTextMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        CustomSwitchWidget(
                          value: _active,
                          onChanged: (v) => setState(() => _active = v),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  CustomButton(
                    text: _isEditing ? 'Save changes' : 'Add member',
                    onPressed: _save,
                    minHeight: 50,
                  ),
                  if (_isEditing) ...[
                    const SizedBox(height: 10),
                    CustomButton(
                      text: 'Remove member',
                      onPressed: _remove,
                      isOutlined: true,
                      backgroundColor: Colors.transparent,
                      foregroundColor: AppColors.danger,
                      borderColor: AppColors.danger,
                      minHeight: 50,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadonlyField extends StatelessWidget {
  const _ReadonlyField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.bodyTextSmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            value,
            style: textTheme.bodyTextMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
