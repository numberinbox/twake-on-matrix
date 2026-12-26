import 'package:flutter/material.dart';

/// The theme chat is showing, for a host app that draws around it. Chat has its
/// own light and dark setting, which the host can't otherwise see.
final hostTheme = ValueNotifier<ThemeData?>(null);

class ShareThemeWithHost extends StatelessWidget {
  const ShareThemeWithHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // After the frame: the host rebuilds on this, which a build may not ask.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      hostTheme.value = theme;
    });
    return child;
  }
}
