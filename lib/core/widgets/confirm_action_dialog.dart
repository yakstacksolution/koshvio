import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/error_messages.dart';
import 'koshvio_dialog.dart';

/// Shows a confirmation dialog. When the user confirms, [action] runs while a
/// circular progress indicator is shown on the confirm button. The dialog stays
/// open and shows an inline error message if [action] throws. Returns `true`
/// only when the action completed successfully.
Future<bool> showConfirmActionDialog(
  BuildContext context, {
  required String title,
  required String message,
  required Future<void> Function() action,
  String confirmLabel = 'Delete',
  String cancelLabel = 'Cancel',
  Color confirmColor = AppColors.cashOut,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ConfirmActionDialog(
      title: title,
      message: message,
      action: action,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      confirmColor: confirmColor,
    ),
  );
  return result ?? false;
}

class _ConfirmActionDialog extends StatefulWidget {
  final String title;
  final String message;
  final Future<void> Function() action;
  final String confirmLabel;
  final String cancelLabel;
  final Color confirmColor;

  const _ConfirmActionDialog({
    required this.title,
    required this.message,
    required this.action,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.confirmColor,
  });

  @override
  State<_ConfirmActionDialog> createState() => _ConfirmActionDialogState();
}

class _ConfirmActionDialogState extends State<_ConfirmActionDialog> {
  bool _isProcessing = false;
  String? _error;

  Future<void> _confirm() async {
    setState(() {
      _isProcessing = true;
      _error = null;
    });
    try {
      await widget.action();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _error = friendlyErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return KoshvioDialog(
      title: widget.title,
      icon: Icons.warning_amber_rounded,
      accentColor: widget.confirmColor,
      actions: [
        TextButton(
          onPressed: _isProcessing
              ? null
              : () => Navigator.of(context).pop(false),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(
          onPressed: _isProcessing ? null : _confirm,
          style: FilledButton.styleFrom(backgroundColor: widget.confirmColor),
          child: _isProcessing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(widget.confirmLabel),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(
              _error!,
              style: const TextStyle(color: AppColors.danger, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }
}
