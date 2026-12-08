import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

ValueListenable<EdgeInsets> createPlatformSafeAreaInsets() =>
    _WebSafeAreaInsets();

/// Reads the insets off an invisible element whose padding is set to the
/// `env(safe-area-inset-*)` values, and again whenever the window changes
/// size or orientation.
class _WebSafeAreaInsets extends ValueNotifier<EdgeInsets> {
  _WebSafeAreaInsets() : super(EdgeInsets.zero) {
    try {
      final probe = web.document.createElement('div') as web.HTMLElement;
      probe.style
        ..position = 'fixed'
        ..visibility = 'hidden'
        ..pointerEvents = 'none'
        ..paddingTop = 'env(safe-area-inset-top, 0px)'
        ..paddingRight = 'env(safe-area-inset-right, 0px)'
        ..paddingBottom = 'env(safe-area-inset-bottom, 0px)'
        ..paddingLeft = 'env(safe-area-inset-left, 0px)';
      web.document.documentElement?.appendChild(probe);
      _probe = probe;
      final listener = ((web.Event _) => _read()).toJS;
      web.window.addEventListener('resize', listener);
      web.window.addEventListener('orientationchange', listener);
      _read();
    } on Object {
      // No insets is a safe answer.
    }
  }

  web.HTMLElement? _probe;

  void _read() {
    final probe = _probe;
    if (probe == null) return;
    try {
      final style = web.window.getComputedStyle(probe);
      double px(String text) =>
          double.tryParse(text.replaceAll('px', '').trim()) ?? 0;
      value = EdgeInsets.fromLTRB(
        px(style.paddingLeft),
        px(style.paddingTop),
        px(style.paddingRight),
        px(style.paddingBottom),
      );
    } on Object {
      // Keep the last known insets.
    }
  }
}
