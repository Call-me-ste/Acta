import 'dart:io';

import 'package:flutter/services.dart';

class ReminderPlatform {
  const ReminderPlatform();

  static const channel = MethodChannel('acta/reminders');

  Future<bool> acquire() async =>
      !Platform.isAndroid ||
      (await channel.invokeMethod<bool>('acquire') ?? false);

  Future<void> release() async {
    if (Platform.isAndroid) await channel.invokeMethod<void>('release');
  }

  Future<void> configure(bool enabled) async {
    if (Platform.isAndroid) {
      await channel.invokeMethod<void>('maintenance', enabled);
    }
  }

  Future<Map<String, Object?>?> status(List<String> channels) async {
    if (!Platform.isAndroid) return null;
    try {
      return await channel.invokeMapMethod<String, Object?>('status', channels);
    } on PlatformException {
      return null;
    }
  }

  Future<void> recordPreview(DateTime expected) async {
    if (!Platform.isAndroid) return;
    try {
      await channel.invokeMethod<void>(
          'recordPreview', expected.millisecondsSinceEpoch);
    } on PlatformException {
      // The alarm is already scheduled. Its delivery is independent of the
      // diagnostic record.
    } on MissingPluginException {
      return;
    }
  }

  Future<bool> open(String destination) async {
    if (!Platform.isAndroid) return false;
    try {
      return await channel.invokeMethod<bool>(destination) ?? false;
    } on PlatformException {
      return false;
    }
  }
}
