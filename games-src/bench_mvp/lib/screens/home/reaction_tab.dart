import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/tab_page.dart';

/// X1 반응 탭(SPEC 5-10, 부록 D-3·E, api-spec 11장). 기사 카드는 누를 수 없고, 댓글 좋아요는 기기에만 저장하는 토글.
class ReactionTab extends StatefulWidget {
  final ApiClient api;
  const ReactionTab({super.key, required this.api});

  @override
  State<ReactionTab> createState() => _ReactionTabState();
}

class _ReactionTabState extends State<ReactionTab> {
  static const _likedKey = 'likedReactions';
  int? _seasonNo;
  Set<String> _liked = {};

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _liked = (p.getStringList(_likedKey) ?? []).toSet());
    });
  }

  Future<Map<String, dynamic>> _load() async =>
      await widget.api.get('/api/career/reactions${_seasonNo == null ? '' : '?seasonNo=$_seasonNo'}') as Map<String, dynamic>;

  Future<void> _toggle(int id) async {
    final key = '$id';
    setState(() => _liked.contains(key) ? _liked.remove(key) : _liked.add(key));
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_likedKey, _liked.toList());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LoadView<Map<String, dynamic>>(
      key: ValueKey(_seasonNo),
      load: _load,
      builder: (context, data, reload) {
        final seasons = (data['seasons'] as List).cast<Map<String, dynamic>>();
        final stories = (data['stories'] as List).cast<Map<String, dynamic>>();
        final current = data['seasonNo'] as int?;
        final label = seasons.where((s) => s['seasonNo'] == current).map((s) => s['seasonLabel'] as String).firstOrNull;
        return ListView(
          padding: const EdgeInsets.only(bottom: AppSpace.space6),
          children: [
            TabHeader(
              title: '언론·팬 반응',
              trailing: seasons.isEmpty
                  ? null
                  : PopupMenuButton<int>(
                      tooltip: '시즌 선택',
                      initialValue: current,
                      onSelected: (v) => setState(() => _seasonNo = v),
                      itemBuilder: (_) => [
                        for (final s in seasons) PopupMenuItem(value: s['seasonNo'] as int, child: Text(s['seasonLabel'] as String)),
                      ],
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(label ?? '', style: AppText.bodySm.copyWith(color: c.g700, fontWeight: FontWeight.w600)),
                          Icon(Icons.expand_more_rounded, color: c.g500),
                        ]),
                      ),
                    ),
            ),
            if (stories.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: EmptyState(icon: Icons.chat_bubble_outline_rounded, art: 'empty_reactions', message: '시즌이 끝나면 반응이 올라와요.'),
              ),
            for (final (i, s) in stories.indexed)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.space5, 0, AppSpace.space5, AppSpace.space3),
                child: _StoryCard(story: s, index: i, liked: _liked, onLike: _toggle),
              ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.space5),
              child: Text('실제 매체·커뮤니티 이름을 빌린 게임 속 가상 반응이에요',
                  textAlign: TextAlign.center, style: AppText.caption.copyWith(color: c.g500)),
            ),
          ],
        );
      },
    );
  }
}

class _Initial extends StatelessWidget {
  final String text;
  final bool press;
  const _Initial(this.text, {this.press = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CircleAvatar(
      radius: 16,
      backgroundColor: press ? c.blue50 : c.g100,
      child: Text(text.isEmpty ? '?' : text.characters.first,
          style: AppText.bodySm.copyWith(color: press ? c.blueInk : c.g700, fontWeight: FontWeight.w700)),
    );
  }
}

class _StoryCard extends StatelessWidget {
  final Map<String, dynamic> story;
  final int index;
  final Set<String> liked;
  final void Function(int id) onLike;
  const _StoryCard({required this.story, required this.index, required this.liked, required this.onLike});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final comments = (story['comments'] as List).cast<Map<String, dynamic>>();
    return AppCard(
      index: index,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _Initial(story['source'] as String, press: true),
          const SizedBox(width: AppSpace.space2),
          Text('${story['source']} · 기사', style: AppText.caption.copyWith(color: c.g600)),
          const Spacer(),
          Text('${story['timeLabel']}', style: AppText.caption.copyWith(color: c.g500)),
        ]),
        const SizedBox(height: AppSpace.space3),
        Text('${story['headline']}', style: AppText.subtitle.copyWith(color: c.g900)),
        const SizedBox(height: AppSpace.space2),
        Text('${story['body']}', style: AppText.body.copyWith(color: c.g700)),
        const SizedBox(height: AppSpace.space4),
        Divider(color: c.g100, height: 1),
        for (final cm in comments) ...[
          _CommentRow(comment: cm, liked: liked, onLike: onLike),
          for (final r in (cm['replies'] as List).cast<Map<String, dynamic>>())
            Padding(
              padding: const EdgeInsets.only(left: 40),
              child: _CommentRow(comment: r, liked: liked, onLike: onLike),
            ),
        ],
      ]),
    );
  }
}

class _CommentRow extends StatelessWidget {
  final Map<String, dynamic> comment;
  final Set<String> liked;
  final void Function(int id) onLike;
  const _CommentRow({required this.comment, required this.liked, required this.onLike});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final id = comment['id'] as int;
    final on = liked.contains('$id');
    final likes = (comment['likes'] as int) + (on ? 1 : 0);
    final tag = comment['tag'] as String?;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.space3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Initial(comment['author'] as String),
        const SizedBox(width: AppSpace.space2),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: AppSpace.space2, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('${comment['author']}', style: AppText.bodySm.copyWith(color: c.g900, fontWeight: FontWeight.w700)),
              if (tag != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: c.g100, borderRadius: BorderRadius.circular(6)),
                  child: Text(tag, style: AppText.label.copyWith(color: c.g700)),
                ),
            ]),
            const SizedBox(height: 2),
            Text('${comment['body']}', style: AppText.body.copyWith(color: c.g800)),
            const SizedBox(height: 2),
            Text('${comment['source']} · ${comment['timeLabel']}', style: AppText.caption.copyWith(color: c.g500)),
          ]),
        ),
        InkResponse(
          onTap: () => onLike(id),
          radius: 24,
          child: Semantics(
            button: true,
            label: on ? '좋아요 취소' : '좋아요',
            child: SizedBox(
              width: 48,
              height: 48,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(on ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 18, color: on ? c.red : c.g400),
                Text('$likes', style: AppText.label.copyWith(color: on ? c.red : c.g500)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
