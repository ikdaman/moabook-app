import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:moabook_reading_ui/moabook_reading_ui.dart';

import '../../../data/datasource/feedback_datasource.dart';
import '../provider/feedback_provider.dart';

class FeedbackInboxScreen extends ConsumerStatefulWidget {
  const FeedbackInboxScreen({super.key});

  @override
  ConsumerState<FeedbackInboxScreen> createState() =>
      _FeedbackInboxScreenState();
}

class _FeedbackInboxScreenState extends ConsumerState<FeedbackInboxScreen> {
  static const _palette = DesignPalette(Mood.a);
  static const _pageSize = 20;
  final _scroll = ScrollController();
  int _offset = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _showPage(int offset) {
    _scroll.jumpTo(0);
    setState(() => _offset = offset);
  }

  @override
  Widget build(BuildContext context) {
    final provider = feedbackPageProvider(_offset);
    final page = ref.watch(provider);

    return Theme(
      data: _palette.theme,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: _palette.background,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            tooltip: '뒤로',
            onPressed: () => context.pop(),
            icon: DesignIcon('chevron-left', color: _palette.ink),
          ),
          actions: [
            IconButton(
              tooltip: '새로고침',
              onPressed: page.isLoading ? null : () => ref.invalidate(provider),
              icon: Icon(Icons.refresh, color: _palette.ink),
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: SafeArea(
          top: false,
          child: RefreshIndicator(
            onRefresh: () async {
              // The error state below provides feedback if refreshing fails.
              final refresh = ref.refresh(provider.future);
              try {
                await refresh;
              } catch (_) {}
            },
            child: ListView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              children: [
                Text(
                  '내 건의사항',
                  style: _palette.text(28, weight: 700, serif: true),
                ),
                const SizedBox(height: 17),
                Divider(height: 1, thickness: 1.5, color: _palette.ink),
                const SizedBox(height: 22),
                ...page.when(
                  loading: () => [
                    const Center(child: CircularProgressIndicator()),
                  ],
                  error: (_, _) => [
                    Text(
                      '건의사항을 불러오지 못했어요.',
                      style: _palette.text(14, color: _palette.muted),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => ref.invalidate(provider),
                        child: const Text('다시 시도'),
                      ),
                    ),
                  ],
                  data: (feedback) => _entries(feedback),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _entries(FeedbackPage page) => [
    if (page.items.isEmpty && _offset == 0)
      Text('보낸 건의사항이 아직 없어요.', style: _palette.text(14, color: _palette.muted)),
    for (final entry in page.items) ...[
      _entry(entry),
      const SizedBox(height: 12),
    ],
    if (_offset > 0 || page.hasMore)
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: _offset == 0
                ? null
                : () => _showPage(_offset - _pageSize),
            child: const Text('이전'),
          ),
          TextButton(
            onPressed: page.hasMore
                ? () => _showPage(_offset + _pageSize)
                : null,
            child: const Text('다음'),
          ),
        ],
      ),
  ];

  Widget _entry(FeedbackEntry entry) {
    final date = entry.createdAt.toLocal();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _palette.card,
        border: Border.all(color: _palette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                '${date.year}.${date.month}.${date.day}',
                style: _palette.text(12, color: _palette.muted),
              ),
              Text(
                entry.reply == null ? '답변 대기' : '답변 완료',
                style: _palette.text(12, weight: 600),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(entry.body, style: _palette.text(14)),
          if (entry.reply case final reply?) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: _palette.line),
            const SizedBox(height: 12),
            Text('모아북 답변', style: _palette.text(13, weight: 600)),
            const SizedBox(height: 4),
            Text(reply, style: _palette.text(14)),
          ],
        ],
      ),
    );
  }
}
