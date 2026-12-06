import 'package:flutter/material.dart';

import '../../data/turning_art.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../theme/motion.dart';
import '../../widgets/art_image.dart';
import '../../widgets/common.dart';
import '../../widgets/tab_page.dart';

/// 전환점(SPEC E1·E2, 부록 E, SPEC_UI 4-4, api-spec 9-2).
/// 시즌 탭 A(다음 진로) 위에 붙는다. PENDING이면 카드 + "이야기 확인하기", 시즌 탭에 처음 들어오면 시트를 자동으로 연다.
/// 선택은 즉시 확정. CHOSEN이면 "나의 선택" 결과(E2)와 "다음"(앱에서만 닫음, P11).
class TurningPointSection extends StatefulWidget {
  final ApiClient api;
  final String nickname;
  final bool autoOpen;
  const TurningPointSection({super.key, required this.api, required this.nickname, this.autoOpen = true});

  /// "다음"을 누른 전환점 ID(앱을 켜 둔 동안만 기억).
  static final Set<int> dismissed = {};

  @override
  State<TurningPointSection> createState() => _TurningPointSectionState();
}

class _TurningPointSectionState extends State<TurningPointSection> {
  Map<String, dynamic>? _tp;
  bool _loaded = false;
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final tp = await widget.api.get('/api/career/turning-point') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _tp = tp;
        _loaded = true;
      });
      if (widget.autoOpen && !_opened && tp['status'] == 'PENDING') {
        _opened = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _open());
      }
    } on ApiException {
      // 404 NO_TURNING_POINT 또는 오류: 카드를 보이지 않는다(시즌 탭의 다른 내용은 그대로).
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _open() async {
    final tp = _tp;
    if (tp == null || !mounted) return;
    final result = await showAppSheet<Map<String, dynamic>>(
      context,
      builder: (_) => TurningPointSheet(api: widget.api, tp: tp, nickname: widget.nickname),
    );
    if (result != null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final tp = _tp;
    if (!_loaded || tp == null) return const SizedBox.shrink();
    if (tp['status'] == 'CHOSEN') {
      if (TurningPointSection.dismissed.contains(tp['id'])) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.space3),
        child: TurningPointResultCard(
          title: tp['title'] as String,
          result: tp['result'] as Map<String, dynamic>,
          onNext: () => setState(() => TurningPointSection.dismissed.add(tp['id'] as int)),
        ),
      );
    }
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.space3),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const _Chip('전환점'),
            const SizedBox(width: AppSpace.space2),
            Semantics(label: '새 알림', child: CircleAvatar(radius: 4, backgroundColor: c.red)),
          ]),
          const SizedBox(height: AppSpace.space2),
          Text(tp['title'] as String, style: AppText.subtitle.copyWith(color: c.g900)),
          const SizedBox(height: AppSpace.space4),
          PrimaryButton(label: '이야기 확인하기', secondary: true, onPressed: _open),
        ]),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  const _Chip(this.text);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.space3, vertical: 4),
        decoration: BoxDecoration(color: context.colors.gold50, borderRadius: BorderRadius.circular(AppRadius.radiusChip)),
        child: Text(text, style: AppText.label.copyWith(color: context.colors.g800, fontSize: 12)),
      );
}

/// 종류별 기본 그림(P18: 이벤트 그림이 아직 없음).
IconData _kindIcon(String? kind) => switch (kind) {
      'growth' => Icons.fitness_center_rounded,
      'relationship' => Icons.favorite_rounded,
      'career' => Icons.workspace_premium_rounded,
      'injury' => Icons.healing_rounded,
      'focus' => Icons.track_changes_rounded,
      _ => Icons.auto_stories_rounded,
    };

/// E1 전환점 시트: 그림, "이름 · 전환점", 제목, 설명, 선택지 카드, 안내, "나중에 생각하기", ×.
/// 선택지를 누르면 바로 확정한다(되돌릴 수 없음, 중복 탭 막음). 결과 Map을 돌려준다.
class TurningPointSheet extends StatefulWidget {
  final ApiClient api;
  final Map<String, dynamic> tp;
  final String nickname;
  const TurningPointSheet({super.key, required this.api, required this.tp, required this.nickname});

  @override
  State<TurningPointSheet> createState() => _TurningPointSheetState();
}

class _TurningPointSheetState extends State<TurningPointSheet> {
  int? _busy;

  Future<void> _choose(int index) async {
    if (_busy != null) return;
    setState(() => _busy = index);
    try {
      final r = await widget.api.post('/api/career/turning-point/choose', {'choiceIndex': index}) as Map<String, dynamic>;
      if (mounted) Navigator.of(context).pop(r);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = null);
      if (e.code == 'STATE_INVALID' || e.code == 'NO_TURNING_POINT') {
        Navigator.of(context).pop(<String, dynamic>{});
        showToast(context, '화면이 최신이 아니었어요. 새로 불러올게요.');
      } else {
        showToast(context, e.code == ApiException.network ? '인터넷에 연결되지 않았어요' : '일시적인 문제가 생겼어요', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tp = widget.tp;
    final choices = (tp['choices'] as List).cast<Map<String, dynamic>>();
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space4, AppSpace.space3, AppSpace.space6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Align(alignment: Alignment.centerRight, child: SheetCloseButton()),
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.space2),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // 그림 상자: 가로:세로 2:1, 둥근 모서리. 그림은 상자를 꽉 채우고(cover, 가운데 기준) 넘치는 부분은 잘린다.
              // 움직임 없음. 그림이 없으면 종류 아이콘(docs/image-prompts.md 7장).
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.radiusCard),
                child: AspectRatio(
                  aspectRatio: 2,
                  child: ColoredBox(
                    color: c.blue50,
                    child: TurningArt(
                      eventKey: tp['key'] as String?,
                      kind: tp['kind'] as String?,
                      fallback: Center(child: Icon(_kindIcon(tp['kind'] as String?), size: 56, color: c.blue)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.space4),
              Text('${widget.nickname} · 전환점', style: AppText.caption.copyWith(color: c.g600)),
              const SizedBox(height: AppSpace.space1),
              Text(tp['title'] as String, style: AppText.title.copyWith(color: c.g900)),
              const SizedBox(height: AppSpace.space2),
              Text(tp['text'] as String, style: AppText.body.copyWith(color: c.g600)),
              const SizedBox(height: AppSpace.space5),
              for (final ch in choices) ...[
                _ChoiceCard(
                  title: ch['title'] as String,
                  hint: ch['hint'] as String? ?? '',
                  busy: _busy == ch['index'],
                  disabled: _busy != null,
                  onTap: () => _choose(ch['index'] as int),
                ),
                const SizedBox(height: AppSpace.space3),
              ],
              Text('진로를 정하면 이번 전환점은 지나가요.',
                  textAlign: TextAlign.center, style: AppText.caption.copyWith(color: c.g500)),
              const SizedBox(height: AppSpace.space2),
              TextButton(
                onPressed: _busy != null ? null : () => Navigator.of(context).pop(),
                child: Text('나중에 생각하기', style: AppText.body.copyWith(color: c.g600, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  final String title;
  final String hint;
  final bool busy;
  final bool disabled;
  final VoidCallback onTap;
  const _ChoiceCard({required this.title, required this.hint, required this.busy, required this.disabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '$title. $hint',
      excludeSemantics: true,
      child: Material(
        color: busy ? c.blue50 : c.g50,
        borderRadius: BorderRadius.circular(AppRadius.radiusLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.radiusLg),
          onTap: disabled ? null : onTap,
          child: AnimatedContainer(
            duration: AppMotion.select,
            padding: const EdgeInsets.all(AppSpace.space4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.radiusLg),
              border: Border.all(color: busy ? c.blue : Colors.transparent, width: 2),
            ),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AppText.body.copyWith(color: busy ? c.blueInk : c.g900, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(hint, style: AppText.bodySm.copyWith(color: c.g600)),
                ]),
              ),
              if (busy) SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.blue)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// E2 "나의 선택": 제목, 효과 문구, 안내, "다음".
class TurningPointResultCard extends StatelessWidget {
  final String title;
  final Map<String, dynamic> result;
  final VoidCallback onNext;
  const TurningPointResultCard({super.key, required this.title, required this.result, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('나의 선택', style: AppText.bodySm.copyWith(color: c.blueInk, fontWeight: FontWeight.w600)),
        const SizedBox(height: AppSpace.space1),
        CardTitle(title),
        Text('${result['effectText']}', style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600)),
        const SizedBox(height: AppSpace.space2),
        Text('선택 결과가 반영됐어요. 다음 시즌의 역할을 바꾸는 선택은 새 시즌부터 적용돼요.',
            style: AppText.bodySm.copyWith(color: c.g600)),
        const SizedBox(height: AppSpace.space4),
        PrimaryButton(label: '다음', onPressed: onNext),
      ]),
    );
  }
}

/// 전환점 그림: 사건별 → 묶음별 → 종류별 그림 → 아이콘 순으로 있는 것을 쓴다(data/turning_art.dart).
/// 그림은 자리를 꽉 채운다(cover, 가운데 기준).
class TurningArt extends StatelessWidget {
  final String? eventKey;
  final String? kind;
  final Widget fallback;
  const TurningArt({super.key, required this.eventKey, required this.kind, required this.fallback});

  @override
  Widget build(BuildContext context) {
    final group = turningGroups[eventKey];
    const fit = BoxFit.cover;
    Widget art = ArtImage('event_${kind ?? 'growth'}', semanticLabel: '전환점 그림', fallback: fallback, fit: fit);
    if (group != null) art = ArtImage('turning/group_$group', semanticLabel: '전환점 그림', fallback: art, fit: fit);
    if (eventKey != null) art = ArtImage('turning/$eventKey', semanticLabel: '전환점 그림', fallback: art, fit: fit);
    return art;
  }
}
