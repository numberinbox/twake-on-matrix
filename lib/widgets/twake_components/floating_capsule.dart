import 'package:flutter/material.dart';

/// A near-white, fully rounded surface floating over the page: the bottom bar
/// and the new chat button of the chat list.
class FloatingCapsule extends StatelessWidget {
  const FloatingCapsule({
    super.key,
    required this.child,
    this.padding,
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Gradient? gradient;

  static const _shadow = BoxShadow(
    color: Color(0x14000000),
    blurRadius: 20,
    offset: Offset(0, 4),
  );

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding ?? EdgeInsets.zero, child: child);
    return DecoratedBox(
      decoration: const ShapeDecoration(
        shape: StadiumBorder(),
        shadows: [_shadow],
      ),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: gradient == null
            ? content
            : Ink(
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  gradient: gradient,
                ),
                child: content,
              ),
      ),
    );
  }
}
