import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'art_image.dart';
import 'common.dart';
import 'error_state.dart';

/// 탭 머리글: 제목(굵게) + 부제(작게), 오른쪽 위젯(SPEC_UI 1-5 AppBar).
class TabHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const TabHeader({super.key, required this.title, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space4, AppSpace.space5, AppSpace.space3),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.title.copyWith(color: c.g900)),
                if (subtitle != null) Text(subtitle!, style: AppText.caption.copyWith(color: c.g600)),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// 불러오기 → 로딩(스켈레톤) / 오류(ErrorState, 다시 시도) / 내용.
class LoadView<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload) builder;
  const LoadView({super.key, required this.load, required this.builder});

  @override
  State<LoadView<T>> createState() => _LoadViewState<T>();
}

class _LoadViewState<T> extends State<LoadView<T>> {
  late Future<T> _future = widget.load();

  void _reload() => setState(() {
        _future = widget.load();
      });

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorState.fromError(snap.error, onRetry: _reload);
          if (!snap.hasData) {
            // ListView 안에 들어가도 되도록 Column(min)으로 그린다.
            return const Padding(
              padding: EdgeInsets.all(AppSpace.space5),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch, // 가운데 정렬 Column 안에서도 폭을 채운다
                children: [SkeletonBox(height: 160), SizedBox(height: AppSpace.space3), SkeletonBox(height: 220)],
              ),
            );
          }
          return widget.builder(context, snap.data as T, _reload);
        },
      );
}

/// 목록 행: 왼쪽 라벨 g600, 오른쪽 값 굵게(SPEC_UI 1-5 ListRow).
class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  const InfoRow(this.label, this.value, {super.key, this.valueColor});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.space2),
      child: Row(
        children: [
          Text(label, style: AppText.body.copyWith(color: c.g600)),
          const SizedBox(width: AppSpace.space4),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: AppText.body.copyWith(color: valueColor ?? c.g900, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

/// 가운데 아이콘(회색 48) + 한 줄 문구(SPEC_UI 1-5 EmptyState).
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  /// 빈 상태 그림 이름(assets/images/art, docs/image-prompts.md). 없으면 아이콘
  final String? art;
  const EmptyState({super.key, required this.icon, required this.message, this.art});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.all(AppSpace.space6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (art != null)
            ArtImage(art!, height: 140, fallback: Icon(icon, size: 48, color: c.g400))
          else
            Icon(icon, size: 48, color: c.g400),
          const SizedBox(height: AppSpace.space3),
          Text(message, textAlign: TextAlign.center, style: AppText.bodySm.copyWith(color: c.g600)),
        ],
      ),
    );
  }
}

/// 카드 제목.
class CardTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const CardTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.space3),
        child: Row(children: [
          Expanded(child: Text(text, style: AppText.subtitle.copyWith(color: context.colors.g900))),
          ?trailing,
        ]),
      );
}
