import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'safe_area_none.dart' if (dart.library.js_interop) 'safe_area_web.dart';

/// The parts of the screen taken by the notch, rounded corners and the home
/// bar, as the platform reports them.
///
/// Flutter leaves these at zero on the web, so the browser is asked through
/// CSS `env(safe-area-inset-*)`; the native apps get them from Flutter itself.
ValueListenable<EdgeInsets> createSafeAreaInsets() =>
    createPlatformSafeAreaInsets();

/// Adds [insets] to what `MediaQuery` already knows, so `SafeArea` keeps the
/// screens clear of them.
class SafeAreaInsetsScope extends StatelessWidget {
  const SafeAreaInsetsScope({
    super.key,
    required this.insets,
    required this.child,
  });

  final ValueListenable<EdgeInsets> insets;
  final Widget child;

  static double _larger(double a, double b) => a > b ? a : b;

  static EdgeInsets _merge(EdgeInsets a, EdgeInsets b) => EdgeInsets.fromLTRB(
    _larger(a.left, b.left),
    _larger(a.top, b.top),
    _larger(a.right, b.right),
    _larger(a.bottom, b.bottom),
  );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<EdgeInsets>(
      valueListenable: insets,
      builder: (context, extra, _) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            padding: _merge(media.padding, extra),
            viewPadding: _merge(media.viewPadding, extra),
          ),
          child: child,
        );
      },
    );
  }
}
