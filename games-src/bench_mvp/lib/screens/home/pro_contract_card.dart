import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/tab_page.dart';

/// 프로 시즌 탭의 계약 카드(SPEC 부록 E, api-spec 10장 P20~P22):
/// 명성, 연봉 인상 협상 요청(시즌당 1회), 병역 신청(한국 국적 미필), 국가대표 은퇴 선언.
class ProContractCard extends StatefulWidget {
  final ApiClient api;
  final Map<String, dynamic> pro;
  final VoidCallback onChanged;
  final int index;
  const ProContractCard({super.key, required this.api, required this.pro, required this.onChanged, this.index = 0});

  @override
  State<ProContractCard> createState() => _ProContractCardState();
}

class _ProContractCardState extends State<ProContractCard> {
  String? _busy;

  static String _message(Object e) => switch (e) {
        ApiException(code: 'REQUEST_LIMIT') => '연봉 협상은 한 시즌에 한 번만 요청할 수 있어요.',
        ApiException(code: 'MILITARY_REJECTED') => '상무 선발 기준(27세 이하, 종합 능력치 55)에 맞지 않아요.',
        ApiException(code: 'STATE_INVALID') => '지금은 요청할 수 없어요. 화면을 새로 불러올게요.',
        ApiException(code: ApiException.network) => '인터넷에 연결되지 않았어요',
        _ => '일시적인 문제가 생겼어요',
      };

  Future<void> _run(String key, Future<String?> Function() action) async {
    if (_busy != null) return;
    setState(() => _busy = key);
    try {
      final toast = await action();
      if (!mounted) return;
      if (toast != null) showToast(context, toast);
      widget.onChanged();
    } catch (e) {
      if (!mounted) return;
      showToast(context, _message(e), error: true);
      if (e is ApiException && e.code == 'STATE_INVALID') widget.onChanged();
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<bool> _confirm(String title, String body, String ok) async {
    final r = await showAppSheet<bool>(context, builder: (_) => _ConfirmSheet(title: title, body: body, ok: ok));
    return r == true;
  }

  Future<void> _raise() => _run('raise', () async {
        final r = await widget.api.post('/api/career/raise-request') as Map<String, dynamic>;
        return r['result'] == 'ACCEPTED' ? '연봉 협상이 받아들여졌어요' : '구단이 협상을 거절했어요';
      });

  Future<void> _enlist(String type) async {
    final sangmu = type == 'SANGMU';
    final ok = await _confirm(
      sangmu ? '상무에 지원할까요?' : '현역으로 입대할까요?',
      sangmu
          ? '두 시즌 동안 상무에서 뛰어요. 그동안 구단 연봉은 받지 않고 계약 기간도 멈춰요.'
          : '두 시즌 동안 공식 경기에 나설 수 없어요. 그동안 구단 연봉은 받지 않고 계약 기간도 멈춰요.',
      sangmu ? '지원하기' : '입대하기',
    );
    if (!ok || !mounted) return;
    await _run(type, () async {
      await widget.api.post('/api/career/military/apply', {'type': type});
      return sangmu ? '상무 복무를 시작해요' : '현역 복무를 시작해요';
    });
  }

  Future<void> _retireNational() async {
    final ok = await _confirm('국가대표에서 은퇴할까요?', '선언하면 다시 대표팀에 뽑히지 않아요. 되돌릴 수 없어요.', '은퇴 선언');
    if (!ok || !mounted) return;
    await _run('national', () async {
      await widget.api.post('/api/career/national/retire');
      return '국가대표 은퇴를 선언했어요';
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pro = widget.pro;
    final raiseResult = pro['raiseResult'] as String?;
    final military = pro['militaryStatus'] as String?;
    return AppCard(
      index: widget.index,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const CardTitle('계약'),
        InfoRow('명성', '${pro['fame']} · ${pro['fameLabel']}'),
        const SizedBox(height: AppSpace.space3),
        Text('잘한 시즌 직후에 요청하면 받아들여질 가능성이 높아요. 30대에는 구단이 신중해져요.',
            style: AppText.caption.copyWith(color: c.g500)),
        const SizedBox(height: AppSpace.space3),
        if (pro['raiseAvailable'] == true)
          PrimaryButton(label: '연봉 인상 협상 요청', secondary: true, loading: _busy == 'raise', onPressed: _raise)
        else if (raiseResult != null)
          Text(raiseResult, style: AppText.body.copyWith(color: c.g700)),
        if (pro['canEnlist'] == true) ...[
          const SizedBox(height: AppSpace.space4),
          Text('병역', style: AppText.label.copyWith(color: c.g900)),
          const SizedBox(height: AppSpace.space2),
          Text('30세까지 미루면 현역으로 입대해요. 상무는 27세까지 지원할 수 있어요.',
              style: AppText.caption.copyWith(color: c.g500)),
          const SizedBox(height: AppSpace.space3),
          Row(children: [
            Expanded(child: PrimaryButton(label: '상무 지원', secondary: true, loading: _busy == 'SANGMU',
                onPressed: () => _enlist('SANGMU'))),
            const SizedBox(width: AppSpace.space3),
            Expanded(child: PrimaryButton(label: '현역 입대', secondary: true, loading: _busy == 'ACTIVE',
                onPressed: () => _enlist('ACTIVE'))),
          ]),
        ] else if (military == 'ACTIVE' || military == 'SANGMU') ...[
          const SizedBox(height: AppSpace.space3),
          Text('${pro['military']}', style: AppText.body.copyWith(color: c.g700)),
        ],
        const SizedBox(height: AppSpace.space4),
        if (pro['nationalRetired'] == true)
          Text('국가대표에서 은퇴했어요', style: AppText.caption.copyWith(color: c.g500))
        else
          PrimaryButton(label: '국가대표 은퇴 선언', secondary: true, loading: _busy == 'national', onPressed: _retireNational),
      ]),
    );
  }
}

class _ConfirmSheet extends StatelessWidget {
  final String title;
  final String body;
  final String ok;
  const _ConfirmSheet({required this.title, required this.body, required this.ok});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
            Expanded(child: PrimaryButton(label: '취소', secondary: true, onPressed: () => Navigator.of(context).pop(false))),
            const SizedBox(width: AppSpace.space3),
            Expanded(child: PrimaryButton(label: ok, onPressed: () => Navigator.of(context).pop(true))),
          ]),
        ]),
      ),
    );
  }
}
