import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

ValueListenable<EdgeInsets> createPlatformSafeAreaInsets() =>
    ValueNotifier(EdgeInsets.zero);
