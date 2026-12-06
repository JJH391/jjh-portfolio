import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 사용자가 준비하는 그림 자리(docs/image-prompts.md). `assets/images/art/{name}.png`가 있으면 그림,
/// 없으면 fallback(없으면 테마 색 원 + 아이콘)을 그린다. 파일이 없어도 앱이 멈추지 않는다.
class ArtImage extends StatelessWidget {
  final String name;
  final double? height;
  final IconData icon;
  final Widget? fallback;
  final String? semanticLabel;

  /// 기본은 잘리지 않게(contain). cover면 자리를 꽉 채우고 넘치는 부분은 잘린다(가운데 기준, 부르는 쪽에서 클립).
  final BoxFit fit;
  const ArtImage(this.name,
      {super.key, this.height, this.icon = Icons.sports_basketball_rounded, this.fallback, this.semanticLabel, this.fit = BoxFit.contain});

  static String path(String name) => 'assets/images/art/$name.png';

  /// 원본(1254px)을 화면에 보이는 크기에 맞춰 줄여서 읽는다(메모리 절약, 계단 현상 방지).
  static int? decodeSize(BuildContext context, double logical) {
    if (!logical.isFinite || logical <= 0) return null;
    return (logical * MediaQuery.devicePixelRatioOf(context)).round();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      image: true,
      label: semanticLabel,
      child: SizedBox(
        height: height,
        child: LayoutBuilder(builder: (context, box) {
          final side = [box.maxWidth, box.maxHeight, height ?? double.infinity].where((v) => v.isFinite).fold<double>(
              double.infinity, (a, b) => a < b ? a : b);
          final placeholder = fallback ??
              Builder(builder: (context) {
                final s = (side.isFinite ? side : 160.0).clamp(48.0, 220.0) * .7;
                return Center(
                  child: Container(
                    width: s,
                    height: s,
                    decoration: BoxDecoration(color: c.blue50, shape: BoxShape.circle),
                    child: Icon(icon, size: s * .5, color: c.blueInk),
                  ),
                );
              });
          // cover는 가로를 꽉 채우므로 자리 가로 기준으로 디코딩(짧은 쪽 기준이면 흐려짐)
          final decodeW = fit == BoxFit.cover ? (box.maxWidth.isFinite ? box.maxWidth : side) : side;
          return Image.asset(
            path(name),
            fit: fit,
            alignment: Alignment.center,
            width: fit == BoxFit.cover && box.maxWidth.isFinite ? box.maxWidth : null,
            height: fit == BoxFit.cover && box.maxHeight.isFinite ? box.maxHeight : null,
            // 큰 원본을 작게 줄일 때 계단처럼 깨지지 않게 medium 보간 + 줄여서 디코딩
            filterQuality: FilterQuality.medium,
            cacheWidth: decodeW.isFinite ? decodeSize(context, decodeW) : null,
            errorBuilder: (_, _, _) => placeholder,
          );
        }),
      ),
    );
  }
}
