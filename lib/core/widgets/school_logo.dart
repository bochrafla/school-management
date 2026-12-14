import 'package:flutter/material.dart';

/// The school logo. Replace assets/images/logo.png with the real logo (square PNG, transparent
/// background, at least 512x512); no code change is needed.
class SchoolLogo extends StatelessWidget {
  const SchoolLogo({super.key, this.size = 72});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'شعار مدرسة عمر بن الخطاب',
        image: true,
        child: Image.asset('assets/images/logo.png', width: size, height: size, filterQuality: FilterQuality.medium),
      );
}
