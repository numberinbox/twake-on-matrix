import 'package:flutter/material.dart';
import 'package:linagora_design_flutter/colors/linagora_state_layer.dart';
import 'package:twake_chat/widgets/app_bars/twake_app_bar_style.dart';
import 'package:twake_chat/widgets/twake_components/floating_capsule.dart';

/// An icon action of a phone header, in a floating capsule. Goes in
/// `TwakeAppBar.capsuleActions`.
class TwakeAppBarAction extends StatelessWidget {
  const TwakeAppBarAction({
    super.key,
    this.icon,
    this.image,
    required this.tooltip,
    required this.onPressed,
    this.backgroundGradient,
    this.foregroundColor,
  }) : assert(icon != null || image != null);

  final IconData? icon;

  /// Drawn instead of [icon].
  final Widget? image;
  final String tooltip;
  final Gradient? backgroundGradient;
  final Color? foregroundColor;

  /// Null greys the icon out.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return SizedBox.square(
      dimension: TwakeAppBarStyle.capsuleSize,
      child: FloatingCapsule(
        gradient: onPressed == null ? null : backgroundGradient,
        child: IconButton(
          tooltip: tooltip,
          iconSize: TwakeAppBarStyle.capsuleIconSize,
          color: foregroundColor ?? onSurface,
          disabledColor: onSurface.withValues(
            alpha: LinagoraStateLayer.disabledContentOpacity,
          ),
          icon: image ?? Icon(icon),
          onPressed: onPressed,
        ),
      ),
    );
  }
}
