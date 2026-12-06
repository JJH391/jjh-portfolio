import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/random_names.dart';
import '../../models/creation.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/error_state.dart';
import 'pick_sheet.dart';

/// C2 기본 정보(SPEC C2, SPEC_UI 4-1).
class BasicInfoStep extends StatefulWidget {
  final ApiClient api;
  final CreationDraft draft;
  final Map<String, dynamic>? lastSetup;
  final String? nameError;
  final VoidCallback onPositionChanged;
  final VoidCallback onNameEdited;
  final VoidCallback onNext;

  const BasicInfoStep({
    super.key,
    required this.api,
    required this.draft,
    required this.lastSetup,
    required this.nameError,
    required this.onPositionChanged,
    required this.onNameEdited,
    required this.onNext,
  });

  @override
  State<BasicInfoStep> createState() => _BasicInfoStepState();
}

class _BasicInfoStepState extends State<BasicInfoStep> {
  final _random = Random();
  bool _loadedLast = false; // 불러오기를 눌렀는지(버튼 문구·안내)
  late final TextEditingController _name = TextEditingController(text: widget.draft.nickname);
  late final TextEditingController _jersey = TextEditingController(text: widget.draft.jerseyNumber?.toString() ?? '');
  final Map<String, List<School>> _schools = {};
  Object? _schoolError;

  CreationDraft get d => widget.draft;

  @override
  void initState() {
    super.initState();
    _loadSchools();
  }

  @override
  void dispose() {
    _name.dispose();
    _jersey.dispose();
    super.dispose();
  }

  Future<void> _loadSchools() async {
    final country = d.startCountry;
    setState(() => _schoolError = null);
    try {
      if (!_schools.containsKey(country)) {
        final res = await widget.api.get('/api/schools?country=$country') as Map<String, dynamic>;
        _schools[country] = (res['items'] as List).map((e) => School.fromJson(e as Map<String, dynamic>)).toList();
      }
      final list = _schools[country]!;
      if (list.isNotEmpty && !list.any((s) => s.id == d.schoolId)) {
        d.schoolId = list.first.id;
        d.schoolName = list.first.name;
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => _schoolError = e);
    }
  }

  /// 지난 설정 불러오기: 이름·등번호·포지션·손·국적·시작 국가·학교·아바타를 채운다(플레이 스타일은 후보가 새로 뽑히므로 복원하지 않음).
  void _applyLast() {
    d.applyLastSetup(widget.lastSetup!);
    _loadedLast = true;
    showToast(context, "지난 설정을 불러왔어요");
    _name.text = d.nickname;
    _jersey.text = d.jerseyNumber?.toString() ?? '';
    widget.onPositionChanged();
    widget.onNameEdited();
    _loadSchools();
  }

  /// 랜덤(번들 A, 원작과 같게): 국적·시작 국가·포지션·주로 쓰는 손·이름(국적에 맞게)·등번호·학교를 모두 새로 뽑는다.
  /// 시작 국가는 대개 국적과 같고(4번 중 3번), 손은 오른손이 더 많다(5번 중 4번).
  Future<void> _randomize() async {
    final codes = countries.keys.toList();
    d.nationality = codes[_random.nextInt(codes.length)];
    final start = _random.nextInt(4) < 3 ? d.nationality : codes[_random.nextInt(codes.length)];
    if (start != d.startCountry) {
      d.startCountry = start;
      d.schoolId = null;
      d.schoolName = null;
    }
    final pos = positions.keys.toList();
    d.position = pos[_random.nextInt(pos.length)];
    d.hand = _random.nextInt(5) < 4 ? 'RIGHT' : 'LEFT';
    d.nickname = randomName(d.nationality, _random);
    d.jerseyNumber = _random.nextInt(100);
    _name.text = d.nickname;
    _jersey.text = '${d.jerseyNumber}';
    widget.onPositionChanged();
    widget.onNameEdited();
    setState(() {});
    await _loadSchools();
    final list = _schools[d.startCountry];
    if (list != null && list.isNotEmpty && mounted) {
      final s = list[_random.nextInt(list.length)];
      setState(() {
        d.schoolId = s.id;
        d.schoolName = s.name;
      });
    }
  }

  Future<void> _pickPosition() async {
    final picked = await showPickSheet<String>(
      context,
      title: '포지션',
      items: [for (final e in positions.entries) PickItem(e.key, '${e.key} ${e.value}')],
      selected: d.position,
    );
    if (picked != null && picked != d.position) {
      setState(() => d.position = picked);
      widget.onPositionChanged();
    }
  }

  Future<void> _pickCountry({required bool start}) async {
    final picked = await showPickSheet<String>(
      context,
      title: start ? '시작 국가' : '국적',
      items: [for (final e in countries.entries) PickItem(e.key, '${e.value.$1} ${e.value.$2}')],
      selected: start ? d.startCountry : d.nationality,
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        if (picked != d.startCountry) {
          d.startCountry = picked;
          d.schoolId = null;
          d.schoolName = null;
        }
      } else {
        d.nationality = picked;
      }
    });
    if (start) _loadSchools();
  }

  Future<void> _pickSchool() async {
    final list = _schools[d.startCountry];
    if (list == null) return;
    final picked = await showPickSheet<String>(
      context,
      title: '고등학교',
      searchable: true,
      items: [for (final s in list) PickItem(s.id, s.name, subtitle: s.subtitle, leading: s.name.characters.first)],
      selected: d.schoolId,
    );
    if (picked == null) return;
    final s = list.firstWhere((s) => s.id == picked);
    setState(() {
      d.schoolId = s.id;
      d.schoolName = s.name;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canNext = d.trimmedName.isNotEmpty && d.schoolId != null;
    final last = widget.lastSetup;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space5, AppSpace.space5, AppSpace.space5),
            children: [
              Row(
                children: [
                  Expanded(child: Text('고1, 16세에서 시작해요', style: AppText.bodySm.copyWith(color: c.g600))),
                  TextButton.icon(
                    onPressed: _randomize,
                    icon: Icon(Icons.shuffle_rounded, size: 18, color: c.g700),
                    label: Text('랜덤', style: AppText.bodySm.copyWith(color: c.g700, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              Text('어떤 선수로 살아볼까요?', style: AppText.title.copyWith(color: c.g900)),
              const SizedBox(height: AppSpace.space5),
              if (last != null) ...[
                _LastSetupCard(
                  summary: [last['nickname'], positions[last['position']], last['schoolName']].whereType<String>().join(' · '),
                  loaded: _loadedLast,
                  onLoad: _applyLast,
                ),
                const SizedBox(height: AppSpace.space3),
              ],
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _name,
                        maxLength: 32,
                        textInputAction: TextInputAction.next,
                        style: AppText.subtitle.copyWith(color: c.g900),
                        decoration: InputDecoration(
                          labelText: '이름',
                          counterText: '',
                          // 키보드에서 글자가 깨져 들어오면(U+FFFD) 바로 알린다. 서버도 이 글자를 거절한다.
                          errorText: widget.nameError ??
                              (_name.text.contains('�') ? '글자가 깨져 들어왔어요. 지우고 다시 입력해 주세요.' : null),
                        ),
                        onChanged: (v) {
                          d.nickname = v;
                          widget.onNameEdited();
                          setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpace.space4),
                    SizedBox(
                      width: 72,
                      child: TextField(
                        controller: _jersey,
                        keyboardType: TextInputType.number,
                        maxLength: 2,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                        style: AppText.subtitle.copyWith(color: c.g900),
                        decoration: const InputDecoration(labelText: '등번호', hintText: '9', counterText: ''),
                        onChanged: (v) => d.jerseyNumber = int.tryParse(v),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.space3),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.spaceCardX, vertical: AppSpace.space2),
                child: Column(
                  children: [
                    _Row(
                      label: '포지션',
                      onTap: _pickPosition,
                      value: Row(mainAxisSize: MainAxisSize.min, children: [
                        PositionBadge(d.position),
                        const SizedBox(width: AppSpace.space2),
                        Text(positions[d.position]!, style: _valueStyle(c)),
                      ]),
                    ),
                    _divider(c),
                    _Row(label: '주로 쓰는 손', value: _HandToggle(value: d.hand, onChanged: (h) => setState(() => d.hand = h))),
                    _divider(c),
                    _Row(label: '국적', onTap: () => _pickCountry(start: false), value: Text(countryLabel(d.nationality), style: _valueStyle(c))),
                    _divider(c),
                    _Row(label: '시작 국가', onTap: () => _pickCountry(start: true), value: Text(countryLabel(d.startCountry), style: _valueStyle(c))),
                    _divider(c),
                    _Row(
                      label: '고등학교',
                      onTap: _schoolError == null ? _pickSchool : _loadSchools,
                      value: _schoolError != null
                          ? Text('다시 불러오기', style: _valueStyle(c).copyWith(color: c.blue))
                          : d.schoolName == null
                              ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.blue))
                              : Flexible(child: Text(d.schoolName!, overflow: TextOverflow.ellipsis, style: _valueStyle(c))),
                    ),
                  ],
                ),
              ),
              if (_schoolError != null) ...[
                const SizedBox(height: AppSpace.space3),
                Text(ErrorState.fromError(_schoolError, onRetry: _loadSchools).title,
                    style: AppText.bodySm.copyWith(color: c.red), textAlign: TextAlign.center),
              ],
            ],
          ),
        ),
        BottomCta(child: PrimaryButton(label: '다음', onPressed: canNext ? widget.onNext : null)),
      ],
    );
  }

  TextStyle _valueStyle(AppColors c) => AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700);
  Widget _divider(AppColors c) => Divider(height: 1, color: c.g100);
}

class _Row extends StatelessWidget {
  final String label;
  final Widget value;
  final VoidCallback? onTap;
  const _Row({required this.label, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          children: [
            Text(label, style: AppText.body.copyWith(color: c.g600)),
            const SizedBox(width: AppSpace.space3),
            Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [value])),
            if (onTap != null) Icon(Icons.keyboard_arrow_down_rounded, color: c.g500, size: 20),
          ],
        ),
      ),
    );
  }
}

class _HandToggle extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _HandToggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.g100, borderRadius: BorderRadius.circular(AppRadius.radiusSm)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in handLabels.entries)
            Semantics(
              selected: value == e.key,
              button: true,
              child: GestureDetector(
                onTap: () => onChanged(e.key),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: value == e.key ? c.card : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.radiusXs),
                  ),
                  child: Text(e.value,
                      style: AppText.bodySm.copyWith(
                          color: value == e.key ? c.g900 : c.g500, fontWeight: value == e.key ? FontWeight.w700 : FontWeight.w500)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LastSetupCard extends StatelessWidget {
  final String summary;
  final VoidCallback onLoad;
  final bool loaded;
  const _LastSetupCard({required this.summary, required this.onLoad, this.loaded = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.spaceCardX, vertical: AppSpace.space4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('지난 설정 불러오기', style: AppText.bodySm.copyWith(color: c.g600)),
                const SizedBox(height: 2),
                Text(summary, style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.space3),
          SizedBox(
            height: 40,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: c.blue,
                foregroundColor: c.onBlue,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.radiusSm)),
              ),
              onPressed: onLoad,
              child: Text(loaded ? '다시 불러오기' : '불러오기'),
            ),
          ),
        ],
      ),
    );
  }
}
