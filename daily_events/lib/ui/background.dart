import 'package:flutter/material.dart';

import 'theme.dart';

enum MonetScene {
  pond('assets/backgrounds/monet-pond-v1.png'),
  willow('assets/backgrounds/monet-willow-v1.png'),
  mist('assets/backgrounds/monet-mist-v1.png');

  const MonetScene(this.asset);
  final String asset;
}

class MonetBackdrop extends StatelessWidget {
  const MonetBackdrop({super.key, required this.scene, required this.child});
  final MonetScene scene;
  final Widget child;

  static ImageProvider<Object> imageFor(MonetScene scene) =>
      ResizeImage(AssetImage(scene.asset), width: 720);

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: paper,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: Image(
                image: imageFor(scene),
                fit: BoxFit.cover,
                alignment: Alignment.center,
                filterQuality: FilterQuality.low,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ),
        child,
      ],
    ),
  );
}
