import 'package:flutter/material.dart';

class Responsive {
  static double width(BuildContext context) => MediaQuery.sizeOf(context).width;

  static bool isTablet(BuildContext context) => width(context) >= 600;

  static bool isWide(BuildContext context) => width(context) >= 900;

  static int gridColumns(
    BuildContext context, {
    int phone = 2,
    int tablet = 3,
    int wide = 4,
  }) {
    final w = width(context);
    if (w >= 960) return wide;
    if (w >= 600) return tablet;
    return phone;
  }
}

class CenteredMaxWidth extends StatelessWidget {
  final double maxWidth;
  final Widget child;

  const CenteredMaxWidth({
    super.key,
    this.maxWidth = 820,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
