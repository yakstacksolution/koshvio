import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/utils/app_utils.dart';
import '../../../../../core/widgets/confirm_action_dialog.dart';
import '../../../../../core/widgets/koshvio_dialog.dart';
import '../../../../../injection_container.dart';
import '../../widgets/admin_widgets.dart';

enum TaxonomyKind { category, unit }

extension on TaxonomyKind {
  String get collection =>
      this == TaxonomyKind.category ? 'admin_categories' : 'admin_units';
  String get title => this == TaxonomyKind.category ? 'Categories' : 'Units';
  String get singular => this == TaxonomyKind.category ? 'category' : 'unit';
  IconData get icon => this == TaxonomyKind.category
      ? Icons.category_rounded
      : Icons.straighten_rounded;
}

/// Manages a global taxonomy list (categories / units) that shops can draw on.
class TaxonomyPage extends StatelessWidget {
  const TaxonomyPage({super.key, required this.kind});
  final TaxonomyKind kind;

  @override
  Widget build(BuildContext context) {
    final firestore = sl<FirebaseFirestore>();
    final ref = firestore.collection(kind.collection).orderBy('name');

    return Scaffold(
      backgroundColor: adminScaffold(context),
      appBar: CustomAppBar(title: kind.title),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, firestore),
        icon: const Icon(Icons.add_rounded),
        label: Text('Add ${kind.singular}'),
      ),
      body: SafeArea(
        top: false,
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: ref.snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const AdminLoading();
            }
            if (snapshot.hasError) {
              return AdminErrorState(message: '${snapshot.error}');
            }
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return AdminEmptyState(
                icon: kind.icon,
                title: 'No ${kind.title.toLowerCase()} yet',
                subtitle: 'Tap "Add ${kind.singular}" to create one.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
              itemCount: docs.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                if (i == 0) {
                  return _TaxonomyHeader(kind: kind, count: docs.length);
                }
                final doc = docs[i - 1];
                final name = doc.data()['name'] as String? ?? '';
                return _TaxonomyTile(
                  kind: kind,
                  name: name,
                  onDelete: () => _delete(context, doc),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final name = doc.data()['name'] as String? ?? kind.singular;
    final ok = await showConfirmActionDialog(
      context,
      title: 'Delete ${kind.singular}',
      message: 'Delete "$name" from global ${kind.title.toLowerCase()}?',
      confirmLabel: 'Delete',
      confirmColor: AppColors.danger,
      action: () => doc.reference.delete(),
    );
    if (ok && context.mounted) {
      AppUtils.showSnackBar(
        context,
        MsgType.success,
        '${kind.singular} deleted',
      );
    }
  }

  Future<void> _add(BuildContext context, FirebaseFirestore firestore) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => KoshvioDialog(
        title: 'Add ${kind.singular}',
        icon: Icons.add_circle_outline_rounded,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
        child: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: '${kind.title} name'),
        ),
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      await firestore.collection(kind.collection).add({
        'name': name,
        'name_lower': name.toLowerCase(),
        'active': true,
        'created_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (context.mounted) AppUtils.showSnackBar(context, MsgType.error, '$e');
    }
  }
}

class _TaxonomyHeader extends StatelessWidget {
  const _TaxonomyHeader({required this.kind, required this.count});

  final TaxonomyKind kind;
  final int count;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(kind.icon, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$count ${kind.title.toLowerCase()} configured',
              style: TextStyle(
                color: adminPrimaryText(context),
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TaxonomyTile extends StatelessWidget {
  const _TaxonomyTile({
    required this.kind,
    required this.name,
    required this.onDelete,
  });

  final TaxonomyKind kind;
  final String name;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: adminScaffold(context),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: adminBorderColor(context)),
            ),
            child: Icon(kind.icon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: adminPrimaryText(context),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.danger,
            ),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
