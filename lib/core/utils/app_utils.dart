import 'package:flutter/material.dart';
import 'top_snack_bar.dart';

enum MsgType { success, error, info }

class AppUtils {
  AppUtils._();

  static void showSnackBar(
    BuildContext context,
    MsgType msgType,
    String message, {
    Object? key,
  }) {
    // Create a unique key based on message content to prevent duplicates
    final messageKey = key ?? '${msgType.name}_${message.hashCode}';

    showTopSnackBar(
      Overlay.of(context),
      msgType == MsgType.error
          ? CustomSnackBar.error(message: message)
          : msgType == MsgType.success
          ? CustomSnackBar.success(message: message)
          : CustomSnackBar.info(message: message),
      key: messageKey,
    );
  }
}
