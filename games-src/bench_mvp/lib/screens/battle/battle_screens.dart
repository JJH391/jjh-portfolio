import 'package:flutter/material.dart';

import '../../models/creation.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/avatar_tile.dart';
import '../../widgets/common.dart';
import '../../widgets/tab_page.dart';

/// 대결 1단계(pvp-설계.md 5장, ui-spec V0~V3). 서버가 결과를 계산하고 앱은 보여 주기만 한다.

Future<void> openBattle(BuildContext context, ApiClient api) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => BattleScreen(api: api)));

/// V0 홈 "대결" 카드.
class BattleCard extends StatelessWidget {
  final ApiClient api;
  const BattleCard({super.key, required this.api});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.space3),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const CardTitle('대결'),
          Text('내 선수로 다른 사람이 키운 선수와 한 판 붙어 봐요. 결과는 서버가 계산해요.',
              style: AppText.bodySm.copyWith(color: c.g600)),
          const SizedBox(height: AppSpace.space4),
          PrimaryButton(label: '상대 고르기', onPressed: () => openBattle(context, api)),
        ]),
      ),
    );
  }
}

String statusLabel(String s) => switch (s) { 'ACTIVE' => '진행 중', 'RETIRED' => '은퇴', _ => '랭킹' };

/// V0-1(내 선수 고르기) → V1(상대 고르기). 내 선수가 2명 이상이면 처음에 V0-1을 보여 준다.
class BattleScreen extends StatefulWidget {
  final ApiClient api;
  const BattleScreen({super.key, required this.api});

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  int? _careerId;
  bool _picking = true;
  int _version = 0;

  Future<Map<String, dynamic>> _load() async {
    try {
      return await widget.api.get('/api/battles/opponents${_careerId == null ? '' : '?myCareerId=$_careerId'}')
          as Map<String, dynamic>;
    } on ApiException catch (e) {
      if (e.code == 'NO_CAREER') return const {'noCareer': true};
      rethrow;
    }
  }

  void _pick(int careerId) => setState(() {
        _careerId = careerId;
        _picking = false;
        _version++;
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: MaxWidth(
          child: LoadView<Map<String, dynamic>>(
            key: ValueKey(_version),
            load: _load,
            builder: (context, data, reload) {
              if (data['noCareer'] == true) {
                return ListView(padding: const EdgeInsets.all(AppSpace.space5), children: [
                  const _Back(),
                  Text('대결에 내보낼 선수가 없어요. 먼저 선수를 만들어 주세요.',
                      style: AppText.body.copyWith(color: context.colors.g700)),
                ]);
              }
              final players = (data['myPlayers'] as List).cast<Map<String, dynamic>>();
              if (_picking && players.length > 1) return _PlayerPick(players: players, onPick: _pick);
              return _OpponentList(
                api: widget.api,
                data: data,
                canSwitch: players.length > 1,
                onSwitch: () => setState(() => _picking = true),
                reload: () => setState(() => _version++),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back();

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.chevron_left_rounded),
          label: const Text('돌아가기'),
        ),
      );
}

/// V0-1 내 선수 고르기.
class _PlayerPick extends StatelessWidget {
  final List<Map<String, dynamic>> players;
  final ValueChanged<int> onPick;
  const _PlayerPick({required this.players, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space2, AppSpace.space5, AppSpace.space6),
      children: [
        const _Back(),
        Text('어떤 선수로 나갈까요?', style: AppText.title.copyWith(color: c.g900)),
        const SizedBox(height: AppSpace.space1),
        Text('은퇴한 선수는 가장 좋았던 때(최고 OVR)의 능력치로 나가요.', style: AppText.bodySm.copyWith(color: c.g600)),
        const SizedBox(height: AppSpace.space4),
        for (final p in players)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.space2),
            child: _Row(
              avatarId: p['avatarId'] as int,
              name: p['nickname'] as String,
              position: p['position'] as String,
              lines: ['${statusLabel(p['status'] as String)} · OVR ${p['ovr']}'],
              onTap: () => onPick(p['careerId'] as int),
            ),
          ),
      ],
    );
  }
}

/// 목록 한 줄(아바타, 이름, 포지션, 설명). dim이면 흐리게.
class _Row extends StatelessWidget {
  final int avatarId;
  final String name;
  final String position;
  final List<String> lines;
  final bool dim;
  final VoidCallback? onTap;
  const _Row({required this.avatarId, required this.name, required this.position, required this.lines, this.dim = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: dim ? .45 : 1,
      child: Material(
        color: c.card,
        borderRadius: BorderRadius.circular(AppRadius.radiusLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.radiusLg),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.space3),
            child: Row(children: [
              AvatarTile(avatarId: avatarId, name: name, size: 44),
              const SizedBox(width: AppSpace.space3),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: AppSpace.space2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(name, style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700)),
                    PositionBadge(position),
                  ]),
                  for (final l in lines) Text(l, style: AppText.caption.copyWith(color: c.g600)),
                ]),
              ),
              if (onTap != null) Icon(Icons.chevron_right_rounded, color: c.g400),
            ]),
          ),
        ),
      ),
    );
  }
}

/// V1 상대 고르기.
class _OpponentList extends StatelessWidget {
  final ApiClient api;
  final Map<String, dynamic> data;
  final bool canSwitch;
  final VoidCallback onSwitch;
  final VoidCallback reload;
  const _OpponentList({required this.api, required this.data, required this.canSwitch, required this.onSwitch, required this.reload});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final me = data['me'] as Map<String, dynamic>;
    final suggested = (data['suggested'] as List).cast<Map<String, dynamic>>();
    final items = (data['items'] as List).cast<Map<String, dynamic>>();
    Widget row(Map<String, dynamic> o) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.space2),
          child: _Row(
            avatarId: o['avatarId'] as int,
            name: o['nickname'] as String,
            position: o['position'] as String,
            dim: o['available'] != true,
            lines: [
              '최고 OVR ${o['peakOvr']} · 예상 승률 ${o['winChance']}%',
              if (o['reason'] != null) o['reason'] as String,
            ],
            onTap: o['available'] == true
                ? () async {
                    final done = await showBattleConfirm(context, api, me, o);
                    if (done) reload();
                  }
                : null,
          ),
        );
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space2, AppSpace.space5, AppSpace.space6),
      children: [
        const _Back(),
        Text('상대 고르기', style: AppText.title.copyWith(color: c.g900)),
        const SizedBox(height: AppSpace.space3),
        _Row(
          avatarId: me['avatarId'] as int,
          name: me['nickname'] as String,
          position: me['position'] as String,
          lines: ['내 선수 · ${statusLabel(me['status'] as String)} · OVR ${me['ovr']}'],
        ),
        if (canSwitch)
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: onSwitch, child: const Text('선수 바꾸기'))),
        const SizedBox(height: AppSpace.space3),
        if (suggested.isNotEmpty) ...[
          Text('비슷한 상대', style: AppText.subtitle.copyWith(color: c.g900)),
          const SizedBox(height: AppSpace.space2),
          for (final o in suggested) row(o),
          const SizedBox(height: AppSpace.space3),
        ],
        Text('전체 상대 ${data['total']}명', style: AppText.subtitle.copyWith(color: c.g900)),
        const SizedBox(height: AppSpace.space2),
        if (items.isEmpty)
          Text('아직 대결할 수 있는 선수가 없어요. 랭킹에 선수가 올라오면 붙을 수 있어요.', style: AppText.bodySm.copyWith(color: c.g600)),
        for (final o in items) row(o),
        const SizedBox(height: AppSpace.space2),
        Text('상대는 랭킹에 오른 다른 사람의 선수예요. 예상 승률은 능력치로 어림한 값이에요.',
            style: AppText.caption.copyWith(color: c.g500)),
      ],
    );
  }
}

/// V2 대결 확인 시트. 대결했으면 true.
Future<bool> showBattleConfirm(BuildContext context, ApiClient api, Map<String, dynamic> me, Map<String, dynamic> opp) async {
  final r = await showAppSheet<bool>(context, builder: (_) => _ConfirmSheet(api: api, me: me, opp: opp));
  return r == true;
}

class _ConfirmSheet extends StatefulWidget {
  final ApiClient api;
  final Map<String, dynamic> me;
  final Map<String, dynamic> opp;
  const _ConfirmSheet({required this.api, required this.me, required this.opp});

  @override
  State<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<_ConfirmSheet> {
  bool _busy = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      final b = await widget.api.post('/api/battles', {
        'myCareerId': widget.me['careerId'],
        'opponentEntryId': widget.opp['entryId'],
      }) as Map<String, dynamic>;
      if (!mounted) return;
      final nav = Navigator.of(context);
      nav.pop(true);
      await nav.push(MaterialPageRoute(builder: (_) => BattleResultScreen(battle: b)));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context, switch (e.code) {
        'SAME_OPPONENT_TODAY' => '오늘은 이미 이 선수와 대결했어요. 내일 다시 도전해 주세요.',
        'SELF_OPPONENT' => '내 선수와는 대결할 수 없어요.',
        _ => '대결을 시작하지 못했어요. 잠시 뒤 다시 시도해 주세요.',
      }, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final my = (widget.me['attrs'] as List).cast<int>();
    final op = (widget.opp['attrs'] as List).cast<int>();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space2, AppSpace.space5, AppSpace.space5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Align(alignment: Alignment.centerRight, child: SheetCloseButton()),
          Text('${widget.me['nickname']} vs ${widget.opp['nickname']}', style: AppText.title.copyWith(color: c.g900)),
          const SizedBox(height: AppSpace.space1),
          Text('OVR ${widget.me['ovr']} vs ${widget.opp['peakOvr']}', style: AppText.bodySm.copyWith(color: c.g600)),
          const SizedBox(height: AppSpace.space4),
          Row(children: [
            const Spacer(),
            _Legend(color: c.blue, label: '나'),
            const SizedBox(width: AppSpace.space3),
            _Legend(color: c.g400, label: '상대'),
          ]),
          for (var i = 0; i < 6; i++) _CompareRow(label: attributeLabels[attributes[i]]!, my: my[i], opp: op[i]),
          const SizedBox(height: AppSpace.space4),
          Container(
            padding: const EdgeInsets.all(AppSpace.space3),
            decoration: BoxDecoration(color: c.blue50, borderRadius: BorderRadius.circular(AppRadius.radiusSm)),
            child: Text('예상 승률 ${widget.opp['winChance']}% · 예상일 뿐이에요. 결과는 경기에서 정해져요.',
                style: AppText.bodySm.copyWith(color: c.blueInk)),
          ),
          const SizedBox(height: AppSpace.space4),
          PrimaryButton(label: '대결 시작', loading: _busy, onPressed: _busy ? null : _start),
        ]),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 4),
        Text(label, style: AppText.caption.copyWith(color: context.colors.g600)),
      ]);
}

class _CompareRow extends StatelessWidget {
  final String label;
  final int my;
  final int opp;
  const _CompareRow({required this.label, required this.my, required this.opp});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget bar(int v, Color color) => ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(value: (v / 100).clamp(0, 1).toDouble(), minHeight: 6, backgroundColor: c.g100, color: color),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        SizedBox(width: 64, child: Text(label, style: AppText.bodySm.copyWith(color: c.g700))),
        Expanded(child: Column(children: [bar(my, c.blue), const SizedBox(height: 3), bar(opp, c.g400)])),
        SizedBox(
          width: 64,
          child: Text('$my · $opp', textAlign: TextAlign.right, style: AppText.caption.copyWith(color: c.g800, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

/// V3 결과: 승패, 점수, 쿼터별 점수표, 하이라이트, 두 선수 기록.
class BattleResultScreen extends StatelessWidget {
  final Map<String, dynamic> battle;
  const BattleResultScreen({super.key, required this.battle});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final win = battle['result'] == 'WIN';
    final me = battle['me'] as Map<String, dynamic>;
    final opp = battle['opp'] as Map<String, dynamic>;
    final quarters = (battle['quarters'] as List).cast<Map<String, dynamic>>();
    final highlights = (battle['highlights'] as List).cast<String>();
    return Scaffold(
      body: SafeArea(
        child: MaxWidth(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space4, AppSpace.space5, AppSpace.space6),
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.space4, vertical: AppSpace.space1),
                  decoration: BoxDecoration(
                      color: win ? c.gold50 : c.g100, borderRadius: BorderRadius.circular(AppRadius.radiusLg)),
                  child: Text(win ? '승리' : '패배',
                      style: AppText.subtitle.copyWith(color: win ? c.g900 : c.g600)),
                ),
              ),
              const SizedBox(height: AppSpace.space3),
              Text('${battle['myScore']} : ${battle['oppScore']}',
                  textAlign: TextAlign.center, style: AppText.hero.copyWith(color: c.g900)),
              const SizedBox(height: AppSpace.space1),
              Text('${me['nickname']} 팀 vs ${opp['nickname']} 팀 · ${battle['battleDate']}',
                  textAlign: TextAlign.center, style: AppText.caption.copyWith(color: c.g600)),
              const SizedBox(height: AppSpace.space4),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const CardTitle('쿼터별 점수'),
                  _QuarterTable(me: me['nickname'] as String, opp: opp['nickname'] as String, quarters: quarters,
                      myScore: battle['myScore'] as int, oppScore: battle['oppScore'] as int),
                ]),
              ),
              const SizedBox(height: AppSpace.space3),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const CardTitle('하이라이트'),
                  for (final h in highlights)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.space2),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Padding(padding: const EdgeInsets.only(top: 7), child: Icon(Icons.circle, size: 6, color: c.blue)),
                        const SizedBox(width: AppSpace.space2),
                        Expanded(child: Text(h, style: AppText.body.copyWith(color: c.g800))),
                      ]),
                    ),
                ]),
              ),
              const SizedBox(height: AppSpace.space3),
              _LineCard(title: '내 선수', p: me),
              const SizedBox(height: AppSpace.space3),
              _LineCard(title: '상대 선수', p: opp),
              const SizedBox(height: AppSpace.space5),
              PrimaryButton(label: '다른 상대', onPressed: () => Navigator.of(context).pop()),
              const SizedBox(height: AppSpace.space2),
              PrimaryButton(
                label: '닫기',
                secondary: true,
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuarterTable extends StatelessWidget {
  final String me;
  final String opp;
  final List<Map<String, dynamic>> quarters;
  final int myScore;
  final int oppScore;
  const _QuarterTable({required this.me, required this.opp, required this.quarters, required this.myScore, required this.oppScore});

  static String head(int i) => i < 4 ? '${i + 1}Q' : (i == 4 ? '연장' : '연장${i - 3}');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    TextStyle s(bool bold) => AppText.bodySm.copyWith(color: bold ? c.g900 : c.g700, fontWeight: bold ? FontWeight.w700 : FontWeight.w500);
    Widget cell(String t, {bool bold = false, double w = 44}) =>
        SizedBox(width: w, child: Text(t, textAlign: TextAlign.center, style: s(bold)));
    Widget line(String name, List<int> v, int total, bool winner) => Row(children: [
          SizedBox(width: 88, child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: s(winner))),
          for (final x in v) cell('$x'),
          cell('$total', bold: true, w: 52),
        ]);
    // 연장이 붙으면 칸이 늘어나므로 좁은 화면·큰 글자에서는 가로로 밀어 본다.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const SizedBox(width: 88),
          for (var i = 0; i < quarters.length; i++) cell(head(i)),
          cell('합계', w: 52),
        ]),
        const SizedBox(height: AppSpace.space1),
        line(me, [for (final q in quarters) q['my'] as int], myScore, myScore > oppScore),
        const SizedBox(height: AppSpace.space1),
        line(opp, [for (final q in quarters) q['opp'] as int], oppScore, oppScore > myScore),
      ]),
    );
  }
}

class _LineCard extends StatelessWidget {
  final String title;
  final Map<String, dynamic> p;
  const _LineCard({required this.title, required this.p});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const keys = [('points', '득점'), ('rebounds', '리바운드'), ('assists', '어시스트'), ('steals', '스틸'), ('blocks', '블록')];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardTitle(title),
        Text('${p['nickname']} · ${p['position']} · OVR ${p['ovr']}', style: AppText.bodySm.copyWith(color: c.g600)),
        const SizedBox(height: AppSpace.space3),
        Wrap(spacing: AppSpace.space4, runSpacing: AppSpace.space2, children: [
          for (final (k, label) in keys)
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: AppText.caption.copyWith(color: c.g600)),
              Text('${p[k]}', style: AppText.subtitle.copyWith(color: c.g900)),
            ]),
        ]),
      ]),
    );
  }
}
