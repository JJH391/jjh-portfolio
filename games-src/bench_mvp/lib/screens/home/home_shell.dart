import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../start_gate.dart';
import '../info/info_screens.dart';
import 'home_tab.dart';
import 'player_tab.dart';
import 'season_tab.dart';
import 'reaction_tab.dart';
import 'record_tab.dart';

/// 하단 탭 5개: 홈 · 반응 · 시즌 · 선수 · 기록(SPEC 2장, SPEC_UI 1-5 TabBar).
class HomeShell extends StatefulWidget {
  final ApiClient api;
  final int initialTab;
  const HomeShell({super.key, required this.api, this.initialTab = 0});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _tab = widget.initialTab;
  int _reload = 0; // 탭을 다시 열 때마다 새로 불러온다
  DateTime? _lastBack;

  void _select(int i) => setState(() {
        _tab = i;
        _reload++;
      });

  /// 상태가 바뀌는 요청(시즌 진행, 은퇴) 뒤에는 시작 화면 판정으로 다시 들어간다(flowStage 기준).
  void restart() => Navigator.of(context)
      .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => StartGate(api: widget.api)), (_) => false);

  /// 홈 탭에서 뒤로가기 1회 → 토스트, 2초 안에 한 번 더 → 종료. 다른 탭이면 홈으로(SPEC_UI 2-12).
  void _onBack() {
    if (_tab != 0) return _select(0);
    final now = DateTime.now();
    if (_lastBack != null && now.difference(_lastBack!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    showToast(context, '한 번 더 누르면 종료돼요');
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final key = ValueKey(_reload);
    final body = switch (_tab) {
      0 => HomeTab(key: key, api: api, onOpenSeason: () => _select(2), onRestart: restart),
      1 => ReactionTab(key: key, api: api),
      2 => SeasonTab(key: key, api: api, onRestart: restart),
      3 => PlayerTab(key: key, api: api),
      _ => RecordTab(key: key, api: api),
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: MaxWidth(
            child: Column(children: [
              // 상단 고정 줄: 공지·설정(부록 D-3, P28)
              TopActions(api: api, active: true, onRestart: restart),
              Expanded(child: body),
            ]),
          ),
        ),
        bottomNavigationBar: _TabBar(current: _tab, onSelect: _select),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  final int current;
  final ValueChanged<int> onSelect;
  const _TabBar({required this.current, required this.onSelect});

  static const _items = [
    ('홈', Icons.home_outlined, Icons.home_rounded),
    ('반응', Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded),
    ('시즌', Icons.calendar_today_outlined, Icons.calendar_today_rounded),
    ('선수', Icons.person_outline_rounded, Icons.person_rounded),
    ('기록', Icons.bar_chart_rounded, Icons.bar_chart_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.radiusTab)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: Semantics(
                    selected: i == current,
                    button: true,
                    label: '${_items[i].$1} 탭',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: () => onSelect(i),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(i == current ? _items[i].$3 : _items[i].$2, size: 24, color: i == current ? c.g900 : c.g400),
                          const SizedBox(height: 2),
                          Text(_items[i].$1, style: AppText.label.copyWith(color: i == current ? c.g900 : c.g400)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
