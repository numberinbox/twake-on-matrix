import 'package:flutter/foundation.dart';

/// True while a call rings, so that a host app can bring the chat on screen:
/// the ring shows inside the chat.
final hostCallRinging = ValueNotifier<bool>(false);
