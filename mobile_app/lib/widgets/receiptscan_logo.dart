import 'package:flutter/material.dart';

class ReceiptScanLogo extends StatelessWidget {
  const ReceiptScanLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/branding/app_icon_trimmed.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
  }
}
