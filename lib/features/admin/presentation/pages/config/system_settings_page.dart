import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../../core/utils/app_utils.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/widgets/custom_button.dart';
import '../../../../../injection_container.dart';
import '../../widgets/admin_widgets.dart';

/// Platform-wide defaults stored in `admin_settings/system`.
class SystemSettingsPage extends StatefulWidget {
  const SystemSettingsPage({super.key});

  @override
  State<SystemSettingsPage> createState() => _SystemSettingsPageState();
}

class _SystemSettingsPageState extends State<SystemSettingsPage> {
  final _currencyController = TextEditingController();
  final _supportController = TextEditingController();
  final _reminderController = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  DocumentReference<Map<String, dynamic>> get _ref =>
      sl<FirebaseFirestore>().collection('admin_settings').doc('system');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _currencyController.dispose();
    _supportController.dispose();
    _reminderController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final doc = await _ref.get();
    final data = doc.data() ?? {};
    _currencyController.text = data['currency'] as String? ?? 'Rs.';
    _supportController.text = data['support_contact'] as String? ?? '';
    _reminderController.text =
        '${(data['expiry_reminder_days'] as num?)?.toInt() ?? 7}';
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _ref.set({
        'currency': _currencyController.text.trim(),
        'support_contact': _supportController.text.trim(),
        'expiry_reminder_days':
            int.tryParse(_reminderController.text.trim()) ?? 7,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (mounted) {
        AppUtils.showSnackBar(context, MsgType.success, 'Settings saved');
      }
    } catch (e) {
      if (mounted) AppUtils.showSnackBar(context, MsgType.error, '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomAppBar(title: 'System settings'),
      body: _loading
          ? const AdminLoading()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                AdminSection(
                  title: 'Platform defaults',
                  child: Column(
                    children: [
                      TextField(
                        controller: _currencyController,
                        decoration: const InputDecoration(
                          labelText: 'Currency symbol',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _reminderController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Subscription expiry reminder (days)',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _supportController,
                        decoration: const InputDecoration(
                          labelText: 'Support contact (shown to blocked shops)',
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                CustomButton(
                  text: 'Save settings',
                  onPressed: _save,
                  isLoading: _saving,
                  minHeight: 50,
                ),
              ],
            ),
    );
  }
}
