import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../services/app_settings.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/tab_page.dart';
import '../ranking_screen.dart';

/// 설정·공지·가이드·공략·정보 페이지·리그와 구단(SPEC D1·W1·W2·N3·M1·D-5, 부록 D-3, api-spec 15장 P28).

/// "## 소제목"과 줄바꿈만 있는 본문을 그린다.
class SimpleDoc extends StatelessWidget {
  final String body;
  const SimpleDoc(this.body, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final line in body.split('\n'))
        if (line.startsWith('## '))
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.space4, bottom: AppSpace.space1),
            child: Text(line.substring(3), style: AppText.subtitle.copyWith(color: c.g900)),
          )
        else if (line.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.space1),
            child: Text(line, style: AppText.body.copyWith(color: c.g700)),
          ),
    ]);
  }
}

/// 상단 고정 줄(부록 D-3): 공지(안 읽으면 빨간 점), 설정. 언어·SNS·후원 링크는 만들지 않는다.
class TopActions extends StatelessWidget {
  final ApiClient api;
  final bool active;
  final VoidCallback onRestart;
  const TopActions({super.key, required this.api, required this.active, required this.onRestart});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(mainAxisAlignment: MainAxisAlignment.end, children: [
      FutureBuilder<dynamic>(
        future: api.get('/api/notices'),
        builder: (context, snap) => ValueListenableBuilder<Set<int>>(
          valueListenable: AppSettings.readNotices,
          builder: (context, read, _) {
            final ids = snap.hasData ? (snap.data as List).map((n) => (n as Map)['id'] as int) : const <int>[];
            final unread = ids.any((id) => !read.contains(id));
            return IconButton(
              tooltip: unread ? '공지, 새 글 있음' : '공지',
              onPressed: () => showNoticesSheet(context, api),
              icon: Badge(isLabelVisible: unread, backgroundColor: c.red, smallSize: 8, child: const Icon(Icons.notifications_none_rounded)),
            );
          },
        ),
      ),
      IconButton(
        tooltip: '설정',
        onPressed: () => showSettingsSheet(context, api, active: active, onRestart: onRestart),
        icon: const Icon(Icons.settings_outlined),
      ),
    ]);
  }
}

// ---------- 설정 ----------

Future<void> showSettingsSheet(BuildContext context, ApiClient api, {required bool active, required VoidCallback onRestart}) {
  return showAppSheet<void>(context, builder: (sheet) {
    final c = sheet.colors;
    void go(Widget screen) {
      Navigator.of(sheet).pop();
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    }

    Widget item(IconData icon, String title, String sub, VoidCallback onTap) => ListTile(
          minVerticalPadding: AppSpace.space3,
          leading: Icon(icon, color: c.g700),
          title: Text(title, style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600)),
          subtitle: Text(sub, style: AppText.caption.copyWith(color: c.g600)),
          onTap: onTap,
        );
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space5, AppSpace.space5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('설정 및 저장', style: AppText.subtitle.copyWith(color: c.g900)),
          const SizedBox(height: AppSpace.space4),
          Text('화면 모드', style: AppText.caption.copyWith(color: c.g600)),
          const SizedBox(height: AppSpace.space2),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: AppSettings.themeMode,
            builder: (_, mode, _) => SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('시스템')),
                ButtonSegment(value: ThemeMode.light, label: Text('라이트')),
                ButtonSegment(value: ThemeMode.dark, label: Text('다크')),
              ],
              selected: {mode},
              showSelectedIcon: false,
              onSelectionChanged: (v) => _save(sheet, () => AppSettings.setThemeMode(api, v.first)),
            ),
          ),
          const SizedBox(height: AppSpace.space4),
          // 글자 크기(필수 3): 바꾸면 즉시 전체 화면에 적용하고 서버에 저장
          Text('글자 크기', style: AppText.caption.copyWith(color: c.g600)),
          const SizedBox(height: AppSpace.space2),
          ValueListenableBuilder<FontSize>(
            valueListenable: AppSettings.fontSize,
            builder: (_, size, _) => SegmentedButton<FontSize>(
              segments: [for (final f in FontSize.values) ButtonSegment(value: f, label: Text(f.label, maxLines: 1, softWrap: false))],
              selected: {size},
              showSelectedIcon: false,
              onSelectionChanged: (v) => _save(sheet, () => AppSettings.setFontSize(api, v.first)),
            ),
          ),
          const SizedBox(height: AppSpace.space3),
          item(Icons.menu_book_outlined, '게임 가이드', '시작부터 은퇴까지', () => go(GameGuideScreen(api: api))),
          item(Icons.lightbulb_outline_rounded, '공략', '커리어를 키우는 팁', () => go(GuideListScreen(api: api))),
          item(Icons.shield_outlined, '리그 & 구단', '리그와 구단 둘러보기', () => go(LeaguesScreen(api: api))),
          item(Icons.leaderboard_outlined, '랭킹', '오늘의 MVP · 베스트 5', () => go(RankingScreen(api: api))),
          item(Icons.campaign_outlined, '의견 보내기', '버그 제보와 개선 아이디어', () => showFeedbackSheet(sheet, api)),
          item(Icons.restart_alt_rounded, '새로운 인생 시작', '현재 커리어를 초기화합니다', () async {
            final ok = await _confirm(sheet, '새로운 인생을 시작할까요?', '진행 중인 커리어가 지워지고 되돌릴 수 없어요. 은퇴한 커리어 기록은 남아요.', '초기화');
            if (ok != true) return;
            try {
              await api.delete('/api/career');
            } on ApiException catch (e) {
              if (e.code != 'NO_CAREER') {
                if (sheet.mounted) showToast(sheet, '초기화하지 못했어요', error: true);
                return;
              }
            }
            if (sheet.mounted) Navigator.of(sheet).pop();
            onRestart();
          }),
          if (active)
            item(Icons.flag_outlined, '은퇴하기', '선수 생활을 마무리하고 기록을 남깁니다', () async {
              final ok = await _confirm(sheet, '선수 생활을 마무리할까요?', '이후에는 경기를 진행할 수 없습니다. 은퇴 기록은 보관됩니다.', '확인');
              if (ok != true) return;
              try {
                await api.post('/api/career/retire');
              } on ApiException {
                if (sheet.mounted) showToast(sheet, '은퇴 처리에 실패했어요. 시즌 결과를 먼저 확인해 주세요.', error: true);
                return;
              }
              if (sheet.mounted) Navigator.of(sheet).pop();
              onRestart();
            }),
          const SizedBox(height: AppSpace.space3),
          Wrap(spacing: AppSpace.space2, children: [
            for (final p in const [('about', '서비스 소개'), ('privacy', '개인정보처리방침'), ('terms', '이용약관'), ('contact', '문의')])
              TextButton(onPressed: () => go(ContentPageScreen(api: api, slug: p.$1, title: p.$2)), child: Text(p.$2)),
          ]),
          Text('구단·대회 명칭과 로고의 권리는 각 권리자에게 있습니다.', style: AppText.caption.copyWith(color: c.g600)),
        ]),
      ),
    );
  });
}

/// 설정 저장 실패(서버)면 화면은 이전 값으로 돌아가고 토스트로 알린다. 연결 불가는 NetworkGuard가 따로 안내한다.
Future<void> _save(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } on ApiException catch (e) {
    if (e.code == ApiException.network || e.code == ApiException.timeout) return;
    if (context.mounted) showToast(context, '설정을 저장하지 못했어요', error: true);
  }
}

Future<bool?> _confirm(BuildContext context, String title, String body, String ok) => showAppSheet<bool>(context, builder: (s) {
      final c = s.colors;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space5, AppSpace.space6),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.subtitle.copyWith(color: c.g900)),
            const SizedBox(height: AppSpace.space3),
            Text(body, style: AppText.body.copyWith(color: c.g700)),
            const SizedBox(height: AppSpace.space5),
            Row(children: [
              Expanded(child: PrimaryButton(label: '취소', secondary: true, onPressed: () => Navigator.of(s).pop(false))),
              const SizedBox(width: AppSpace.space3),
              Expanded(child: PrimaryButton(label: ok, onPressed: () => Navigator.of(s).pop(true))),
            ]),
          ]),
        ),
      );
    });

// ---------- 공지 ----------

Future<void> showNoticesSheet(BuildContext context, ApiClient api) => showAppSheet<void>(context, builder: (sheet) {
      final c = sheet.colors;
      return SafeArea(
        top: false,
        child: LoadView<dynamic>(
          load: () => api.get('/api/notices'),
          builder: (ctx, data, _) {
            final list = (data as List).cast<Map<String, dynamic>>();
            return ValueListenableBuilder<Set<int>>(
              valueListenable: AppSettings.readNotices,
              builder: (ctx, read, _) => ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space5, AppSpace.space5),
                children: [
                  Text('공지', style: AppText.subtitle.copyWith(color: c.g900)),
                  const SizedBox(height: AppSpace.space3),
                  // 부록 D-3: 첫 줄은 의견 보내기(우리 앱은 앱 안의 설문 시트로 연결)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    minVerticalPadding: AppSpace.space3,
                    leading: Icon(Icons.campaign_outlined, color: c.blueInk),
                    title: Text('NEW · 의견 보내기', style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600)),
                    subtitle: Text('버그 제보와 개선 아이디어', style: AppText.caption.copyWith(color: c.g600)),
                    onTap: () => showFeedbackSheet(ctx, api),
                  ),
                  for (final n in list)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      minVerticalPadding: AppSpace.space3,
                      leading: Text('${n['emoji']}', style: const TextStyle(fontSize: 22)),
                      title: Text('${n['title']}', style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600)),
                      subtitle: Text('패치노트 · ${n['date']}', style: AppText.caption.copyWith(color: c.g600)),
                      trailing: read.contains(n['id']) ? null : Container(width: 8, height: 8, decoration: BoxDecoration(color: c.red, shape: BoxShape.circle)),
                      onTap: () {
                        AppSettings.markRead(n['id'] as int);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ContentPageScreen(api: api, path: '/api/notices/${n['id']}', title: '공지')));
                      },
                    ),
                ],
              ),
            );
          },
        ),
      );
    });

// ---------- 게임 가이드·공략·정보 페이지 ----------

class _Page extends StatelessWidget {
  final String title;
  final Widget child;
  const _Page({required this.title, required this.child});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(child: MaxWidth(child: child)),
      );
}

class GameGuideScreen extends StatelessWidget {
  final ApiClient api;
  const GameGuideScreen({super.key, required this.api});

  @override
  Widget build(BuildContext context) => _Page(
        title: '게임 가이드',
        child: LoadView<dynamic>(
          load: () => api.get('/api/game-guide'),
          builder: (context, data, _) => ListView(
            padding: const EdgeInsets.all(AppSpace.space5),
            children: [
              Text('벤치에서 NBA MVP까지', style: AppText.title.copyWith(color: context.colors.g900)),
              for (final s in (data as List).cast<Map<String, dynamic>>()) SimpleDoc('## ${s['title']}\n${s['body']}'),
            ],
          ),
        ),
      );
}

class GuideListScreen extends StatefulWidget {
  final ApiClient api;
  const GuideListScreen({super.key, required this.api});

  @override
  State<GuideListScreen> createState() => _GuideListScreenState();
}

class _GuideListScreenState extends State<GuideListScreen> {
  String? _cat;

  @override
  Widget build(BuildContext context) => _Page(
        title: '공략',
        child: LoadView<dynamic>(
          load: () => widget.api.get('/api/guides'),
          builder: (context, data, _) {
            final c = context.colors;
            final all = (data as List).cast<Map<String, dynamic>>();
            final cats = all.map((g) => g['category'] as String).toSet().toList();
            final shown = _cat == null ? all : all.where((g) => g['category'] == _cat).toList();
            return ListView(padding: const EdgeInsets.all(AppSpace.space5), children: [
              Wrap(spacing: AppSpace.space2, children: [
                ChoiceChip(label: const Text('전체'), selected: _cat == null, onSelected: (_) => setState(() => _cat = null)),
                for (final k in cats) ChoiceChip(label: Text(k), selected: _cat == k, onSelected: (_) => setState(() => _cat = k)),
              ]),
              const SizedBox(height: AppSpace.space3),
              for (final (i, g) in shown.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.space3),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.radiusCard),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ContentPageScreen(api: widget.api, path: '/api/guides/${g['slug']}', title: '공략'))),
                    child: AppCard(
                      index: i,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${g['category']} · ${g['minutes']}분', style: AppText.caption.copyWith(color: c.g600)),
                        Text('${g['title']}', style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700)),
                        Text('${g['summary']}', style: AppText.bodySm.copyWith(color: c.g700)),
                      ]),
                    ),
                  ),
                ),
            ]);
          },
        ),
      );
}

/// 공지 상세·공략 상세·정보 페이지 공용. path가 없으면 /api/pages/{slug}.
class ContentPageScreen extends StatelessWidget {
  final ApiClient api;
  final String? slug;
  final String? path;
  final String title;
  const ContentPageScreen({super.key, required this.api, this.slug, this.path, required this.title});

  @override
  Widget build(BuildContext context) => _Page(
        title: title,
        child: LoadView<dynamic>(
          load: () => api.get(path ?? '/api/pages/$slug'),
          builder: (context, data, _) {
            final c = context.colors;
            final d = data as Map<String, dynamic>;
            final meta = [if (d['category'] != null) d['category'], if (d['date'] != null) d['date'], if (d['minutes'] != null) '${d['minutes']}분']
                .join(' · ');
            return ListView(padding: const EdgeInsets.all(AppSpace.space5), children: [
              if (meta.isNotEmpty) Text(meta, style: AppText.caption.copyWith(color: c.g600)),
              Text('${d['emoji'] ?? ''}${d['emoji'] == null ? '' : ' '}${d['title']}', style: AppText.title.copyWith(color: c.g900)),
              SimpleDoc('${d['body']}'),
              const SizedBox(height: AppSpace.space5),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('게임으로 돌아가기')),
              ),
            ]);
          },
        ),
      );
}

// ---------- 리그와 구단 ----------

class LeaguesScreen extends StatefulWidget {
  final ApiClient api;
  const LeaguesScreen({super.key, required this.api});

  @override
  State<LeaguesScreen> createState() => _LeaguesScreenState();
}

class _LeaguesScreenState extends State<LeaguesScreen> {
  String _country = 'KR';
  String _q = '';

  @override
  Widget build(BuildContext context) => _Page(
        title: '리그와 구단',
        child: LoadView<dynamic>(
          load: () => widget.api.get('/api/leagues'),
          builder: (context, data, _) {
            final c = context.colors;
            final leagues = (data as List).cast<Map<String, dynamic>>().where((l) => l['country'] == _country).toList();
            return ListView(padding: const EdgeInsets.all(AppSpace.space5), children: [
              Row(children: [
                DropdownButton<String>(
                  value: _country,
                  underline: const SizedBox.shrink(),
                  items: const [DropdownMenuItem(value: 'KR', child: Text('🇰🇷 대한민국')), DropdownMenuItem(value: 'US', child: Text('🇺🇸 미국'))],
                  onChanged: (v) => setState(() => _country = v ?? 'KR'),
                ),
                const SizedBox(width: AppSpace.space3),
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(labelText: '이름으로 찾기', prefixIcon: Icon(Icons.search_rounded)),
                    onChanged: (v) => setState(() => _q = v.trim()),
                  ),
                ),
              ]),
              for (final l in leagues) ...[
                const SizedBox(height: AppSpace.space4),
                Text('${l['name']} · ${l['division']}', style: AppText.subtitle.copyWith(color: c.g900)),
                for (final t in (l['teams'] as List).cast<Map<String, dynamic>>().where((t) => _q.isEmpty || (t['name'] as String).contains(_q)))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(backgroundColor: c.g100, child: Text('${t['shortName'] ?? t['name']}'.characters.first, style: AppText.bodySm.copyWith(color: c.g700))),
                    title: Text('${t['name']}', style: AppText.body.copyWith(color: c.g900)),
                    subtitle: Text('${l['division']} · 전력 ${t['strength']}', style: AppText.caption.copyWith(color: c.g600)),
                  ),
              ],
              const SizedBox(height: AppSpace.space4),
              Text('구단·대회 명칭과 로고의 권리는 각 권리자에게 있습니다.', style: AppText.caption.copyWith(color: c.g600)),
            ]);
          },
        ),
      );
}

// ---------- 의견 보내기(SPEC V1, api-spec 17장) ----------

Future<void> showFeedbackSheet(BuildContext context, ApiClient api) =>
    showAppSheet<void>(context, builder: (_) => _FeedbackSheet(api: api));

class _FeedbackSheet extends StatefulWidget {
  final ApiClient api;
  const _FeedbackSheet({required this.api});

  @override
  State<_FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<_FeedbackSheet> {
  static const _q1 = {'GREAT': '아주 재미있어요', 'GOOD': '재미있어요', 'OK': '보통이에요', 'BAD': '아쉬워요'};
  static const _q2 = {'EVENTS': '더 많은 사건과 선택', 'BALANCE': '성장·난이도 조정', 'SCREENS': '화면과 연출', 'BUGS': '버그 수정'};
  String? _a1;
  String? _a2;
  bool _busy = false;

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await widget.api.post('/api/feedback', {'q1': _a1, 'q2': _a2});
      if (!mounted) return;
      Navigator.of(context).pop();
      showToast(context, '의견을 보냈어요. 고마워요!');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e.code == ApiException.network || e.code == ApiException.timeout) return; // NetworkGuard가 안내
      showToast(context, e.code == 'FEEDBACK_LIMIT' ? '의견은 하루에 3번까지 보낼 수 있어요' : '의견을 보내지 못했어요', error: true);
    }
  }

  Widget _question(String title, Map<String, String> options, String? value, ValueChanged<String> onPick) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700)),
      const SizedBox(height: AppSpace.space2),
      Wrap(spacing: AppSpace.space2, runSpacing: AppSpace.space2, children: [
        for (final e in options.entries)
          ChoiceChip(label: Text(e.value), selected: value == e.key, onSelected: (_) => onPick(e.key)),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space5, AppSpace.space6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('설문', style: AppText.subtitle.copyWith(color: c.g900)),
          const SizedBox(height: AppSpace.space1),
          Text('답은 게스트 계정과 함께 저장되고 서비스 개선에만 써요.', style: AppText.caption.copyWith(color: c.g600)),
          const SizedBox(height: AppSpace.space4),
          _question('게임은 어땠나요?', _q1, _a1, (v) => setState(() => _a1 = v)),
          const SizedBox(height: AppSpace.space4),
          _question('가장 바라는 것은?', _q2, _a2, (v) => setState(() => _a2 = v)),
          const SizedBox(height: AppSpace.space5),
          Row(children: [
            Expanded(child: PrimaryButton(label: '닫기', secondary: true, onPressed: () => Navigator.of(context).pop())),
            const SizedBox(width: AppSpace.space3),
            Expanded(
              child: PrimaryButton(
                label: '보내기',
                loading: _busy,
                onPressed: _a1 == null || _a2 == null || _busy ? null : _send,
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
