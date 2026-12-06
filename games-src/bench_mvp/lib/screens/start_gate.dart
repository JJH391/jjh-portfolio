import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../config.dart';

import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/error_state.dart';
import 'home/home_shell.dart';
import 'landing_screen.dart';
import 'result/season_result_screen.dart';
import 'retirement_screen.dart';

/// 시작 시 어디로 갈지(SPEC 2-3 S1, api-spec 3장).
enum StartDestination { landing, retirementSummary, seasonResult, path, home }

/// 게스트 토큰 확보 → 현재 커리어의 flowStage로 화면 결정.
/// 진행 중 커리어가 없으면(NO_CAREER) 은퇴 요약이 있는지 보고 은퇴 요약 또는 랜딩(2026-11-10 결정).
Future<StartDestination> resolveStart(ApiClient api) async {
  await api.ensureGuest();
  try {
    final career = await api.get('/api/career') as Map<String, dynamic>;
    return switch (career['flowStage'] as String) {
      'result' => StartDestination.seasonResult,
      'path' || 'contract' => StartDestination.path,
      _ => StartDestination.home,
    };
  } on ApiException catch (e) {
    if (e.code != 'NO_CAREER') rethrow;
  }
  try {
    await api.get('/api/career/retirement');
    return StartDestination.retirementSummary;
  } on ApiException catch (e) {
    if (e.status == 404) return StartDestination.landing;
    rethrow;
  }
}

class StartGate extends StatefulWidget {
  final ApiClient api;
  final bool allowForceLanding;
  const StartGate({super.key, required this.api, this.allowForceLanding = true});

  /// 시험에서 FORCE_LANDING을 흉내 낼 때만 쓴다.
  @visibleForTesting
  static bool? debugForceLanding;

  @visibleForTesting
  static void debugResetForceLanding() => _StartGateState._forceLandingUsed = false;

  @override
  State<StartGate> createState() => _StartGateState();
}

class _StartGateState extends State<StartGate> {
  late Future<StartDestination> _future;

  /// 개발용 FORCE_LANDING은 앱을 켠 뒤 첫 시작 화면에서 한 번만 쓴다.
  /// (시즌 진행·결과 확인·은퇴 뒤 다시 판정할 때마다 랜딩으로 돌아가던 버그, 2026-11-11 녹화 115112)
  static bool _forceLandingUsed = false;
  late final bool _showForcedLanding;

  @override
  void initState() {
    super.initState();
    _showForcedLanding = kDebugMode && (StartGate.debugForceLanding ?? AppConfig.forceLanding) && widget.allowForceLanding && !_forceLandingUsed;
    if (_showForcedLanding) _forceLandingUsed = true;
    _future = resolveStart(widget.api);
  }

  // setState 안에서 Future를 돌려주지 않게 블록으로 쓴다(LoadView와 같은 버그).
  void _retry() => setState(() {
        _future = resolveStart(widget.api);
      });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StartDestination>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(body: SafeArea(child: ErrorState.fromError(snap.error, onRetry: _retry)));
        }
        if (!snap.hasData) {
          // 스켈레톤(필수 5): 판정 중에도 회색 틀
          return const Scaffold(body: SafeArea(child: Padding(padding: EdgeInsets.all(AppSpace.space5), child: Column(children: [SkeletonBox(height: 56), SizedBox(height: AppSpace.space3), SkeletonBox(height: 180), SizedBox(height: AppSpace.space3), SkeletonBox(height: 120)]))));
        }
        final api = widget.api;
        if (_showForcedLanding) return LandingScreen(api: api);
        return switch (snap.data!) {
          StartDestination.landing => LandingScreen(api: api),
          StartDestination.retirementSummary => RetirementScreen(api: api),
          StartDestination.seasonResult => SeasonResultScreen(api: api),
          StartDestination.path => HomeShell(api: api, initialTab: 2),
          StartDestination.home => HomeShell(api: api),
        };
      },
    );
  }
}
