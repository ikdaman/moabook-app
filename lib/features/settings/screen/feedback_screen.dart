import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:moabook_reading_ui/moabook_reading_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../shared/widgets/keyboard_dismisser.dart';
import '../provider/feedback_provider.dart';

class FeedbackScreen extends ConsumerStatefulWidget {
  const FeedbackScreen({super.key});

  @override
  ConsumerState<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends ConsumerState<FeedbackScreen> {
  static const _palette = DesignPalette(Mood.a);
  static const _maxLength = 2000;

  final _message = TextEditingController();
  String? _pendingMessage;
  String? _requestId;
  String? _error;
  bool _sending = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final message = _message.text.trim();
    if (message.isEmpty || message.runes.length > _maxLength) {
      setState(() {
        _error = message.isEmpty
            ? '건의사항을 입력해주세요.'
            : '건의사항을 $_maxLength자 이내로 입력해주세요.';
      });
      return;
    }

    if (_pendingMessage != message) {
      _pendingMessage = message;
      _requestId = const Uuid().v4();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _error = null;
      _sending = true;
    });

    try {
      await ref
          .read(feedbackDataSourceProvider)
          .submit(requestId: _requestId!, body: message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = '건의사항을 보내지 못했어요. 다시 시도해주세요.';
      });
      return;
    }

    if (!mounted) return;
    ref.invalidate(feedbackPageProvider);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('건의사항을 보냈어요.')));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: _palette.line),
    );

    return PopScope(
      canPop: !_sending,
      child: Theme(
        data: _palette.theme,
        child: Scaffold(
          backgroundColor: _palette.background,
          appBar: AppBar(
            backgroundColor: _palette.background,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              tooltip: '뒤로',
              onPressed: _sending ? null : () => context.pop(),
              icon: DesignIcon('chevron-left', color: _palette.ink),
            ),
          ),
          body: KeyboardDismisser(
            child: SafeArea(
              top: false,
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
                children: [
                  Text(
                    '건의사항 보내기',
                    style: _palette.text(28, weight: 700, serif: true),
                  ),
                  const SizedBox(height: 17),
                  Divider(height: 1, thickness: 1.5, color: _palette.ink),
                  const SizedBox(height: 22),
                  Text(
                    '모아북을 쓰면서 불편했거나 바라는 점을 알려주세요.',
                    style: _palette.text(14, color: _palette.muted),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _message,
                    readOnly: _sending,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    minLines: 5,
                    maxLines: 8,
                    style: _palette.text(15),
                    onChanged: (_) => setState(() => _error = null),
                    decoration: InputDecoration(
                      labelText: '건의사항',
                      alignLabelWithHint: true,
                      filled: true,
                      fillColor: _palette.card,
                      border: outline,
                      enabledBorder: outline,
                      counterText: '${_message.text.runes.length}/$_maxLength',
                      errorText: _error,
                      errorMaxLines: 2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _sending ? null : _send,
                    style: FilledButton.styleFrom(
                      backgroundColor: _palette.button,
                      foregroundColor: _palette.onButton,
                      shape: const RoundedRectangleBorder(),
                      minimumSize: const Size(0, 48),
                      textStyle: _palette.text(14, weight: 600),
                    ),
                    child: Text(_sending ? '보내는 중…' : '보내기'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
