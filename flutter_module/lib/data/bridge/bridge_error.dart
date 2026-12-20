import 'package:flutter/services.dart';

enum BridgeErrorCode {
  noExtensions,
  providerDown,
  timeout,
  notFound,
  noSources,
  cancelled,
  unknown,
}

class BridgeError implements Exception {
  const BridgeError({
    required this.code,
    required this.message,
  });

  final BridgeErrorCode code;
  final String message;

  factory BridgeError.fromPlatformException(PlatformException e) {
    final parsedCode = switch (e.code) {
      'noExtensions' => BridgeErrorCode.noExtensions,
      'providerDown' => BridgeErrorCode.providerDown,
      'timeout' => BridgeErrorCode.timeout,
      'notFound' => BridgeErrorCode.notFound,
      'noSources' => BridgeErrorCode.noSources,
      'cancelled' => BridgeErrorCode.cancelled,
      _ => BridgeErrorCode.unknown,
    };
    return BridgeError(
      code: parsedCode,
      message: e.message ?? 'Unexpected bridge error (${e.code}).',
    );
  }

  String get humanMessage => switch (code) {
        BridgeErrorCode.noExtensions =>
          'No extensions installed yet. Add a repository and install an extension to browse and stream.',
        BridgeErrorCode.providerDown =>
          'This provider did not respond. Try another provider or retry.',
        BridgeErrorCode.timeout =>
          'Provider request timed out. Check your connection and retry.',
        BridgeErrorCode.notFound => message,
        BridgeErrorCode.noSources =>
          'No playable sources were found for this title.',
        BridgeErrorCode.cancelled => 'Cancelled.',
        BridgeErrorCode.unknown => message,
      };

  @override
  String toString() => 'BridgeError(${code.name}): $message';
}
