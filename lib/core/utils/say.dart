import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// One short message at the bottom of the screen, optionally with Undo.
void say(String message, {VoidCallback? undo}) {
  final context = Get.context;
  if (context == null) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        // Without this, a bar with an action stays until it is dismissed.
        persist: false,
        duration: Duration(seconds: undo == null ? 3 : 5),
        action: undo == null
            ? null
            : SnackBarAction(label: 'Undo', onPressed: undo),
      ),
    );
}
