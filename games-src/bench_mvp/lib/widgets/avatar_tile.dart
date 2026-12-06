import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 아바타. 픽셀 아바타 이미지가 아직 없어 단색 + 이니셜로 대신한다(SPEC 부록 D C1 폴백).
/// 색은 테마 토큰에서 번호 순서로 고른다.
class AvatarTile extends StatelessWidget {
  final int avatarId;
  final String name;
  final double size;
  final bool showNumber;
  const AvatarTile({super.key, required this.avatarId, required this.name, required this.size, this.showNumber = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final palette = [c.blue, c.inkNavy, c.red, c.gold, c.g700];
    final bg = palette[(avatarId - 1) % palette.length];
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return Semantics(
      label: '아바타 $avatarId',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * .22)),
        child: Stack(
          children: [
            // 사용자 준비 그림 assets/images/avatars/avatar_NN.png(docs/image-prompts.md). 없으면 이름 첫 글자
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(size * .22),
                child: Image.asset(
                  "assets/images/avatars/avatar_${avatarId.toString().padLeft(2, "0")}.png",
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(), // 1254px 원본을 보이는 크기로 줄여 읽기
                  errorBuilder: (_, _, _) =>
                      Center(child: Text(initial, style: AppText.title.copyWith(color: c.onBlue, fontSize: size * .4))),
                ),
              ),
            ),
            if (showNumber)
              Positioned(
                right: 6,
                bottom: 4,
                child: Text('$avatarId', style: AppText.label.copyWith(color: c.onBlue.withValues(alpha: .8))),
              ),
          ],
        ),
      ),
    );
  }
}
