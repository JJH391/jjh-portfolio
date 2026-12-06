import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class PickItem<T> {
  final T value;
  final String label;
  final String? subtitle;
  final String? leading; // 로고가 없을 때 첫 글자 원형
  const PickItem(this.value, this.label, {this.subtitle, this.leading});
}

/// 포지션·국가·학교 선택. 현재 선택에 체크, 검색은 입력 즉시 필터링(초성 포함), 결과 없음 문구(SPEC_UI 4-1 C2).
Future<T?> showPickSheet<T>(BuildContext context,
    {required String title, required List<PickItem<T>> items, T? selected, bool searchable = false}) {
  return showAppSheet<T>(context, builder: (_) => _PickSheet<T>(title: title, items: items, selected: selected, searchable: searchable));
}

class _PickSheet<T> extends StatefulWidget {
  final String title;
  final List<PickItem<T>> items;
  final T? selected;
  final bool searchable;
  const _PickSheet({required this.title, required this.items, required this.selected, required this.searchable});

  @override
  State<_PickSheet<T>> createState() => _PickSheetState<T>();
}

class _PickSheetState<T> extends State<_PickSheet<T>> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final q = _query.text.trim();
    final shown = q.isEmpty ? widget.items : widget.items.where((i) => matchesSearch(i.label, q)).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.space6, AppSpace.space4, AppSpace.space3, 0),
            child: Row(children: [
              Expanded(child: Text(widget.title, style: AppText.subtitle.copyWith(color: c.g900))),
              const SheetCloseButton(),
            ]),
          ),
          if (widget.searchable)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space2, AppSpace.space5, AppSpace.space2),
              child: TextField(
                controller: _query,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: '검색',
                  prefixIcon: Icon(Icons.search_rounded, color: c.g500),
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '지우기',
                          icon: Icon(Icons.cancel_rounded, color: c.g400),
                          onPressed: () => setState(_query.clear),
                        ),
                ),
              ),
            ),
          Flexible(
            child: shown.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(AppSpace.space6),
                    child: Text('검색 결과가 없어요', textAlign: TextAlign.center, style: AppText.bodySm.copyWith(color: c.g600)),
                  )
                : ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: AppSpace.space6),
                    children: [
                      for (final i in shown)
                        ListTile(
                          minTileHeight: 52,
                          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.space6),
                          leading: i.leading == null
                              ? null
                              : CircleAvatar(
                                  radius: 16,
                                  backgroundColor: c.g100,
                                  child: Text(i.leading!, style: AppText.caption.copyWith(color: c.g700)),
                                ),
                          title: Text(i.label, style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600)),
                          subtitle: i.subtitle == null ? null : Text(i.subtitle!, style: AppText.caption.copyWith(color: c.g500)),
                          trailing: i.value == widget.selected ? Icon(Icons.check_rounded, color: c.blue, semanticLabel: '선택됨') : null,
                          onTap: () => Navigator.of(context).pop(i.value),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

const _chosung = ['ㄱ', 'ㄲ', 'ㄴ', 'ㄷ', 'ㄸ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅃ', 'ㅅ', 'ㅆ', 'ㅇ', 'ㅈ', 'ㅉ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ'];

/// 한글 음절을 초성으로 바꾼다. 한글이 아니면 그대로(소문자).
String toChosung(String s) => s.runes.map((r) {
      if (r >= 0xAC00 && r <= 0xD7A3) return _chosung[(r - 0xAC00) ~/ 588];
      return String.fromCharCode(r).toLowerCase();
    }).join();

/// 그대로 포함되거나, 검색어가 초성만으로 이루어졌을 때 초성 열에 포함되면 맞음.
bool matchesSearch(String label, String query) {
  final q = query.toLowerCase();
  if (label.toLowerCase().contains(q)) return true;
  final onlyChosung = q.runes.every((r) => _chosung.contains(String.fromCharCode(r)) || r == 0x20);
  return onlyChosung && toChosung(label).contains(q);
}
