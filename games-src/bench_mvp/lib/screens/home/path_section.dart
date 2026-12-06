import 'package:flutter/material.dart';

import '../../models/format.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../theme/motion.dart';
import '../../widgets/art_image.dart';
import '../../widgets/common.dart';
import '../../widgets/signature_pad.dart';
import '../../widgets/tab_page.dart';

const _proKinds = {'PRO', 'DRAFT', 'SEMIPRO', 'RENEWAL'};

/// T1 A) 다음 진로 단계: 길/제안 목록(SPEC T1, SPEC_UI 4-4). 진급·대학은 T1a 시트, 프로 계열은 F1 계약 시트.
/// 마지막 남은 선택지는 거절할 수 없다(api-spec 가정 P3).
class PathSection extends StatefulWidget {
  final ApiClient api;
  final String nickname;
  final VoidCallback onDecided; // 진로가 정해지면 시즌 탭을 다시 불러온다(→ B 단계)
  const PathSection({super.key, required this.api, required this.nickname, required this.onDecided});

  @override
  State<PathSection> createState() => _PathSectionState();
}

class _PathSectionState extends State<PathSection> {
  int _reload = 0;

  Future<List<Map<String, dynamic>>> _load() async =>
      ((await widget.api.get('/api/career/paths') as Map<String, dynamic>)['items'] as List).cast<Map<String, dynamic>>();

  void _refresh() => setState(() => _reload++);

  Future<void> _open(Map<String, dynamic> item, int count) async {
    final pro = _proKinds.contains(item['kind']);
    final decided = await showAppSheet<Object>(
      context,
      dismissible: !pro, // 제안(계약) 시트만 스크림 터치로 닫히지 않는다(SPEC_UI 2장 시트 규칙)
      builder: (_) => pro
          ? OfferSheet(api: widget.api, offerId: item['id'] as int, nickname: widget.nickname, canDecline: count > 1)
          : PathChoiceSheet(api: widget.api, item: item),
    );
    if (!mounted) return;
    if (decided is ContractSigned) {
      // 계약 시트가 닫힌 뒤 "{팀}와 계약했어요" 시트가 새로 올라온다(SPEC 부록 E 계약 시트, SPEC_UI 4-5 토스트).
      await showAppSheet<void>(context, builder: (_) => ContractNewsSheet(signed: decided, nickname: widget.nickname));
      if (!mounted) return;
      showToast(context, '계약을 마쳤어요'); // 시트 아래에 가려지지 않게 시트를 닫은 뒤 띄운다
      widget.onDecided();
    } else if (decided == true) {
      widget.onDecided();
    } else {
      _refresh(); // 거절·만료 뒤 목록 갱신
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('다음 이야기', style: AppText.bodySm.copyWith(color: c.blueInk, fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpace.space1),
            const CardTitle('다음 진로'),
            Text('대회 성적과 활약을 지켜본 학교와 구단에서 연락이 왔어요.', style: AppText.body.copyWith(color: c.g600)),
          ]),
        ),
        const SizedBox(height: AppSpace.space3),
        LoadView<List<Map<String, dynamic>>>(
          key: ValueKey(_reload),
          load: _load,
          builder: (context, items, _) {
            final anyPro = items.any((i) => _proKinds.contains(i['kind']));
            return AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CardTitle(anyPro ? '도착한 제안 ${items.length}개' : '고를 수 있는 길 ${items.length}개'),
                if (items.isEmpty)
                  Text('아직 도착한 제안이 없어요. 다음 시즌에 더 좋은 활약을 보여 주세요.',
                      style: AppText.bodySm.copyWith(color: c.g600))
                else ...[
                  for (final i in items)
                    InkWell(
                      onTap: () => _open(i, items.length),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: AppSpace.space3),
                        child: Row(children: [
                          TeamMark(name: (i['team'] as Map?)?['name'] as String? ?? i['title'] as String),
                          const SizedBox(width: AppSpace.space3),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(i['title'] as String,
                                  style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700)),
                              if (i['subtitle'] != null)
                                Text(i['subtitle'] as String,
                                    style: AppText.bodySm.copyWith(color: c.g600), maxLines: 2, overflow: TextOverflow.ellipsis),
                            ]),
                          ),
                          if (i['chanceLabel'] != null)
                            Padding(
                              padding: const EdgeInsets.only(left: AppSpace.space2),
                              child: Text('${i['chanceLabel']}', style: AppText.bodySm.copyWith(color: c.blueInk, fontWeight: FontWeight.w700)),
                            ),
                          Icon(Icons.chevron_right_rounded, color: c.g400),
                        ]),
                      ),
                    ),
                  if (anyPro)
                    Text('시즌이 끝나면 사라져요', style: AppText.caption.copyWith(color: c.g500)),
                ],
              ]),
            );
          },
        ),
      ],
    );
  }
}

/// 로고가 없으면 첫 글자 원형(SPEC_UI 1-5 TeamLogo 폴백).
class TeamMark extends StatelessWidget {
  final String name;
  final double size;
  const TeamMark({super.key, required this.name, this.size = 40});

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: size / 2,
        backgroundColor: context.colors.g100,
        child: Text(name.characters.first, style: AppText.bodySm.copyWith(color: context.colors.g700, fontWeight: FontWeight.w700)),
      );
}

/// T1a 길 확정 시트: 제목, 설명, "닫기" / "선택하기".
class PathChoiceSheet extends StatefulWidget {
  final ApiClient api;
  final Map<String, dynamic> item;
  const PathChoiceSheet({super.key, required this.api, required this.item});

  @override
  State<PathChoiceSheet> createState() => _PathChoiceSheetState();
}

class _PathChoiceSheetState extends State<PathChoiceSheet> {
  bool _busy = false;

  Future<void> _choose() async {
    setState(() => _busy = true);
    try {
      await widget.api.post('/api/career/offers/${widget.item['id']}/accept', {});
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e.code == 'OFFER_EXPIRED') {
        Navigator.of(context).pop(false);
        showToast(context, '만료된 제안이에요.', error: true);
      } else if (e.code == 'STATE_INVALID') {
        Navigator.of(context).pop(true);
        showToast(context, '화면이 최신이 아니었어요. 새로 불러올게요.');
      } else {
        showToast(context, '일시적인 문제가 생겼어요', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space5, AppSpace.space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.item['title'] as String, style: AppText.subtitle.copyWith(color: c.g900)),
            const SizedBox(height: AppSpace.space2),
            Text('${widget.item['subtitle'] ?? ''}', style: AppText.body.copyWith(color: c.g600)),
            const SizedBox(height: AppSpace.space6),
            Row(children: [
              Expanded(
                child: PrimaryButton(label: '닫기', secondary: true, onPressed: _busy ? null : () => Navigator.of(context).pop()),
              ),
              const SizedBox(width: AppSpace.space3),
              Expanded(child: PrimaryButton(label: '선택하기', loading: _busy, onPressed: _choose)),
            ]),
          ],
        ),
      ),
    );
  }
}

/// F1 제안(계약) 시트(SPEC F1, 부록 E 계약 시트, SPEC_UI 4-5). × 또는 "거절하기"로만 닫힌다.
class OfferSheet extends StatefulWidget {
  final ApiClient api;
  final int offerId;
  final String nickname;
  final bool canDecline;
  const OfferSheet({super.key, required this.api, required this.offerId, required this.nickname, required this.canDecline});

  @override
  State<OfferSheet> createState() => _OfferSheetState();
}

class _OfferSheetState extends State<OfferSheet> {
  final _sig = SignatureController();
  bool _busy = false;
  bool _sigError = false;

  @override
  void initState() {
    super.initState();
    _sig.addListener(() => setState(() => _sigError = false));
  }

  @override
  void dispose() {
    _sig.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _load() async => await widget.api.get('/api/career/offers/${widget.offerId}') as Map<String, dynamic>;

  Future<void> _sign(Map<String, dynamic> offer, bool signatureRequired) async {
    setState(() => _busy = true);
    try {
      final body = signatureRequired ? {'signatureImage': await _sig.toPngDataUrl()} : <String, dynamic>{};
      await widget.api.post('/api/career/offers/${widget.offerId}/accept', body);
      if (!mounted) return;
      // 계약 시트를 닫고, 서명 획을 들고 나가 "계약했어요" 시트에서 다시 그린다.
      Navigator.of(context).pop(ContractSigned(
        offer: offer,
        strokes: signatureRequired ? [for (final s in _sig.strokes) List.of(s)] : null,
        size: signatureRequired ? _sig.size : null,
      ));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _handle(e);
    }
  }

  void _handle(ApiException e) {
    switch (e.code) {
      case 'SIGNATURE_REQUIRED':
        setState(() => _sigError = true);
        showToast(context, '서명을 해 주세요.', error: true);
      case 'OFFER_EXPIRED':
        Navigator.of(context).pop(false);
        showToast(context, '만료된 제안이에요.', error: true);
      case 'STATE_INVALID':
        Navigator.of(context).pop(true);
        showToast(context, '화면이 최신이 아니었어요. 새로 불러올게요.');
      default:
        showToast(context, e.code == ApiException.network ? '인터넷에 연결되지 않았어요' : '일시적인 문제가 생겼어요', error: true);
    }
  }

  Future<void> _decline() async {
    final ok = await showAppSheet<bool>(context, builder: (_) => const _DeclineConfirm());
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.api.post('/api/career/offers/${widget.offerId}/decline');
      if (mounted) Navigator.of(context).pop(false);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _handle(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      top: false,
      child: LoadView<Map<String, dynamic>>(
        load: _load,
        builder: (context, o, _) {
          final team = (o['team'] as Map?)?['name'] as String? ?? o['title'] as String;
          final league = o['leagueInfo'] as Map<String, dynamic>?;
          final needSig = o['signatureRequired'] == true;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space3, AppSpace.space6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TeamMark(name: team, size: 48),
                  const SizedBox(width: AppSpace.space4),
                  Expanded(
                    child: Text('${withJosa(team, '가', '이')}\n${widget.nickname} 선수를 영입하고 싶어요', style: AppText.subtitle.copyWith(color: c.g900)),
                  ),
                  const SheetCloseButton(),
                ]),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpace.space2),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const SizedBox(height: AppSpace.space2),
                    Text('${o['subtitle'] ?? ''}', style: AppText.bodySm.copyWith(color: c.g600)),
                    const SizedBox(height: AppSpace.space3),
                    InfoRow('이적료', formatWon(o['fee'] as num?)),
                    InfoRow('연봉', formatWon(o['wage'] as num?)),
                    InfoRow('계약 기간', o['years'] == null ? '-' : '${o['years']}시즌'),
                    InfoRow('영입 역할', roleLabel(o['role'] as String?), valueColor: c.blue),
                    InfoRow('현재 추정 가치', formatWon(o['marketValue'] as num?)),
                    if (league != null) ...[
                      const SizedBox(height: AppSpace.space2),
                      Container(
                        padding: const EdgeInsets.all(AppSpace.space4),
                        decoration: BoxDecoration(color: c.g50, borderRadius: BorderRadius.circular(AppRadius.radiusLg)),
                        child: Column(children: [
                          InfoRow('리그', '${league['league']} · ${league['division']}'),
                          InfoRow('지난 시즌 순위', league['lastSeasonRank'] == null ? '-' : '${league['lastSeasonRank']}위'),
                          InfoRow('팀 수', '${league['teamCount']}팀'),
                          InfoRow('계약 구단', team),
                          if (o['placement'] != null) InfoRow('배정', '${o['placement']}'),
                        ]),
                      ),
                    ],
                    const SizedBox(height: AppSpace.space4),
                    if (needSig) ...[
                      Text('아래 칸에 마우스나 손가락으로 직접 서명해 주세요.', style: AppText.bodySm.copyWith(color: c.g700)),
                      const SizedBox(height: AppSpace.space2),
                      SignaturePad(controller: _sig, error: _sigError),
                      Row(children: [
                        Expanded(
                          child: Text('직접 서명한 뒤 계약을 확정하세요', style: AppText.caption.copyWith(color: c.g500)),
                        ),
                        TextButton(
                          onPressed: _busy ? null : _sig.clear,
                          child: Text('지우고 다시 서명', style: AppText.bodySm.copyWith(color: c.g700)),
                        ),
                      ]),
                    ] else
                      Text('저장된 서명으로 계약해요', style: AppText.bodySm.copyWith(color: c.g600)),
                    const SizedBox(height: AppSpace.space4),
                    Row(children: [
                      if (widget.canDecline) ...[
                        Expanded(
                          flex: 2,
                          child: PrimaryButton(label: '거절하기', secondary: true, onPressed: _busy ? null : _decline),
                        ),
                        const SizedBox(width: AppSpace.space3),
                      ],
                      Expanded(
                        flex: 3,
                        child: PrimaryButton(
                          label: '계약하기',
                          loading: _busy,
                          onPressed: needSig && !_sig.isSigned ? null : () => _sign(o, needSig),
                        ),
                      ),
                    ]),
                  ]),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DeclineConfirm extends StatelessWidget {
  const _DeclineConfirm();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space5, AppSpace.space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('이 제안을 거절할까요? 다시 받을 수 없을 수도 있어요.', style: AppText.subtitle.copyWith(color: c.g900)),
            const SizedBox(height: AppSpace.space6),
            Row(children: [
              Expanded(child: PrimaryButton(label: '취소', secondary: true, onPressed: () => Navigator.of(context).pop(false))),
              const SizedBox(width: AppSpace.space3),
              Expanded(child: PrimaryButton(label: '거절', onPressed: () => Navigator.of(context).pop(true))),
            ]),
          ],
        ),
      ),
    );
  }
}

/// 계약을 마친 결과: 제안 내용과 방금 그린 서명(첫 계약일 때만).
class ContractSigned {
  final Map<String, dynamic> offer;
  final List<List<Offset>>? strokes;
  final Size? size;
  const ContractSigned({required this.offer, this.strokes, this.size});
}

/// "{팀}와 계약했어요" 시트(SPEC 부록 E 계약 시트). 계약 시트가 닫힌 뒤 아래에서 새로 올라온다.
/// 계약 소식 카드(프로 계약 칩, 팀, 한 줄 소식)가 톡 올라오고, 카드 안에서 방금 한 서명이 다시 그려진다.
/// 언론·팬 반응 목록은 반응 기능(2차)이 생기면 이 카드 아래에 붙인다.
class ContractNewsSheet extends StatelessWidget {
  final ContractSigned signed;
  final String nickname;
  const ContractNewsSheet({super.key, required this.signed, required this.nickname});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final o = signed.offer;
    final team = (o['team'] as Map?)?['name'] as String? ?? o['title'] as String;
    final years = o['years'];
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space3, AppSpace.space6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: Text('${withJosa(team, '와', '과')} 계약했어요', style: AppText.subtitle.copyWith(color: c.g900))),
              const SheetCloseButton(),
            ]),
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.space2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('새 팀에서 다음 시즌을 준비해요.', style: AppText.bodySm.copyWith(color: c.g600)),
                const SizedBox(height: AppSpace.space3),
                const ArtImage('contract_signed', height: 150, icon: Icons.handshake_rounded),
                const SizedBox(height: AppSpace.space4),
                Rise(
                  index: 1,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpace.space5),
                    decoration: BoxDecoration(color: c.blue50, borderRadius: BorderRadius.circular(AppRadius.radiusCard)),
                    child: Column(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.space2, vertical: 2),
                        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(AppRadius.radiusXs)),
                        child: Text('프로 계약', style: AppText.label.copyWith(color: c.blueInk)),
                      ),
                      const SizedBox(height: AppSpace.space3),
                      _PopIn(child: TeamMark(name: team, size: 56)),
                      const SizedBox(height: AppSpace.space2),
                      Text(team, style: AppText.bodySm.copyWith(color: c.g700, fontWeight: FontWeight.w600)),
                      const SizedBox(height: AppSpace.space2),
                      Text(
                        '$nickname, ${withJosa(team, '와', '과')} ${years == null ? '' : '$years시즌 '}계약에 서명',
                        textAlign: TextAlign.center,
                        style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700),
                      ),
                      if (signed.strokes != null) ...[
                        const SizedBox(height: AppSpace.space3),
                        SizedBox(
                          height: 72,
                          child: SignatureReplay(strokes: signed.strokes!, size: signed.size!, background: false),
                        ),
                      ],
                    ]),
                  ),
                ),
                const SizedBox(height: AppSpace.space3),
                Rise(
                  index: 3,
                  child: Column(children: [
                    InfoRow('연봉', formatWon(o['wage'] as num?)),
                    InfoRow('계약 기간', years == null ? '-' : '$years시즌'),
                    InfoRow('영입 역할', roleLabel(o['role'] as String?), valueColor: c.blue),
                  ]),
                ),
                const SizedBox(height: AppSpace.space5),
                PrimaryButton(label: '확인', onPressed: () => Navigator.of(context).pop()),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// 작게 시작해 톡 커지며 나타난다(result-badge-pop 같은 스케일 팝).
class _PopIn extends StatelessWidget {
  final Widget child;
  const _PopIn({required this.child});

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: const Interval(.3, 1, curve: Curves.easeOutBack),
      builder: (_, s, c) => Transform.scale(scale: s, child: c),
      child: child,
    );
  }
}