import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('tndice/screen');

/// Android cuts the connection of an app soon after the screen goes dark.
Future<void> keepScreenOn({required bool isOn}) async {
  try {
    await _channel.invokeMethod<void>('keepOn', isOn);
  } on MissingPluginException {
    // Only Android has it
  }
}
