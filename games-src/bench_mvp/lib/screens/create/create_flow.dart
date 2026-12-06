import 'package:flutter/material.dart';

import '../../models/creation.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../theme/motion.dart';
import '../../widgets/career_exists_sheet.dart';
import '../../widgets/common.dart';
import '../start_gate.dart';
import 'avatar_step.dart';
import 'basic_info_step.dart';
import 'confirm_sheet.dart';
import 'focus_step.dart';
import 'style_step.dart';

/// 선수 만들기 4단계(사용자 결정): 기본 정보 → 플레이 스타일 → 집중 육성 → 아바타 + 확인 시트.
/// 단계가 넘어갈 때마다 입력값을 기기에 임시 저장하고, 뒤로 가도 값과 후보를 유지한다(SPEC_UI 2-5, 4-1).
class CreateFlow extends StatefulWidget {
  final ApiClient api;
  const CreateFlow({super.key, required this.api});

  @override
  State<CreateFlow> createState() => _CreateFlowState();
}

class _CreateFlowState extends State<CreateFlow> {
  late final CreationDraft draft;
  Map<String, dynamic>? lastSetup;
  CandidateBatch? batch; // 뒤로 갔다 와도 같은 후보(SPEC_UI 4-1 C3)
  int step = 0;
  String? nameError;
  bool forceNewBatch = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.api.session.readJson(CreationDraft.storageKey);
    draft = saved == null ? CreationDraft() : CreationDraft.fromJson(saved);
    lastSetup = widget.api.session.readJson(CreationDraft.lastSetupKey);
  }

  void _save() => widget.api.session.writeJson(CreationDraft.storageKey, draft.toJson());

  bool _forward = true;

  void _go(int next) {
    _save();
    setState(() {
      _forward = next >= step;
      step = next;
    });
  }

  void _back() {
    if (step == 0) {
      Navigator.of(context).maybePop();
    } else {
      _go(step - 1);
    }
  }

  /// 포지션이 바뀌면 이전 후보는 쓸 수 없다(후보는 포지션별로 뽑힌다).
  void _onPositionChanged() {
    batch = null;
    draft.candidateId = null;
    draft.styleName = null;
    draft.trainingTargets = [];
  }

  Candidate? get _selected => batch?.candidates.where((c) => c.id == draft.candidateId).firstOrNull;

  Future<void> _openConfirm() async {
    final candidate = _selected;
    if (candidate == null) return _go(1);
    await showAppSheet<void>(
      context,
      builder: (_) => ConfirmSheet(draft: draft, candidate: candidate, onStart: _create),
    );
  }

  /// C5 "고1 시즌 시작": 선수 만들기 → 고1 시즌 진행(api-spec 4-2) → 시작 화면 판정으로 이동.
  Future<void> _create(BuildContext sheetContext) async {
    final api = widget.api;
    try {
      await api.post('/api/career', draft.toCreateBody());
    } on ApiException catch (e) {
      if (!mounted || !sheetContext.mounted) return;
      switch (e.code) {
        case 'CAREER_EXISTS':
          Navigator.of(sheetContext).pop();
          return showCareerExistsSheet(context, widget.api);
        case 'CANDIDATE_EXPIRED':
          Navigator.of(sheetContext).pop();
          showToast(context, '후보가 만료됐어요. 다시 뽑을게요', error: true);
          batch = null;
          forceNewBatch = true;
          draft.candidateId = null;
          return _go(1);
        case 'VALIDATION_ERROR' when e.fieldErrors.containsKey('nickname') || e.fieldErrors.containsKey('jerseyNumber'):
          Navigator.of(sheetContext).pop();
          setState(() => nameError = nicknameErrorText(e.fieldErrors));
          return _go(0);
        default:
          showToast(context, '선수를 만들지 못했어요. 다시 시도해 주세요.', error: true);
          return;
      }
    }
    await api.session.writeJson(CreationDraft.lastSetupKey, draft.toLastSetup());
    await api.session.remove(CreationDraft.storageKey);
    try {
      await api.post('/api/career/season/advance');
    } on ApiException {
      // 커리어는 만들어졌다. 시즌 진행 실패는 시작 화면 판정(홈)에서 다시 시도할 수 있다.
    }
    if (mounted) _restart();
  }

  void _restart() => Navigator.of(context)
      .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => StartGate(api: widget.api)), (_) => false);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final body = switch (step) {
      0 => BasicInfoStep(
          api: widget.api,
          draft: draft,
          lastSetup: lastSetup,
          nameError: nameError,
          onPositionChanged: _onPositionChanged,
          onNameEdited: () => setState(() => nameError = null),
          onNext: () => _go(1),
        ),
      1 => StyleStep(
          api: widget.api,
          draft: draft,
          batch: batch,
          forceNew: forceNewBatch,
          onBatch: (b) {
            batch = b;
            forceNewBatch = false;
          },
          onNext: () => _go(2),
        ),
      2 => FocusStep(draft: draft, candidate: _selected!, onNext: () => _go(3)),
      _ => AvatarStep(draft: draft, onNext: _openConfirm),
    };
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: SafeArea(
          child: MaxWidth(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.space2, AppSpace.space2, AppSpace.space5, 0),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: '뒤로',
                        icon: Icon(Icons.arrow_back_ios_new_rounded, color: c.g900, size: 22),
                        onPressed: _back,
                      ),
                      const SizedBox(width: AppSpace.space2),
                      Expanded(child: StepIndicator(current: step + 1)),
                    ],
                  ),
                ),
                // m-step-in / m-step-back: 앞으로 가면 오른쪽에서, 뒤로 가면 왼쪽에서 들어온다.
                Expanded(
                  child: AnimatedSwitcher(
                    duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.step,
                    switchInCurve: AppMotion.ease,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, anim) {
                      final incoming = child.key == ValueKey(step);
                      final dx = (incoming == _forward) ? .12 : -.12;
                      return FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween(begin: Offset(dx, 0), end: Offset.zero).animate(anim),
                          child: child,
                        ),
                      );
                    },
                    child: KeyedSubtree(key: ValueKey(step), child: body),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 서버 fieldErrors의 문구 중 SPEC_UI 4-1에 정한 문구만 쓴다. 그 밖이면 기본 문구.
String nicknameErrorText(Map<String, String> fieldErrors) {
  const known = {
    '이름을 입력하세요.',
    '이름은 32자까지 입력할 수 있어요.',
    '사용할 수 없는 글자가 있어요.',
    '사용할 수 없는 이름이에요.',
    '등번호는 0~99 사이로 입력해 주세요.',
  };
  final text = fieldErrors['nickname'] ?? fieldErrors['jerseyNumber'];
  return known.contains(text) ? text! : '사용할 수 없는 이름이에요.';
}
