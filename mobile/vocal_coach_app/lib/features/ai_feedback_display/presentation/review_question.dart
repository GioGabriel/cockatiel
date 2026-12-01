import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';

class ReviewQuestion extends StatefulWidget {
  const ReviewQuestion({super.key, required this.ask});

  final Future<String> Function(String question) ask;

  @override
  State<ReviewQuestion> createState() => _ReviewQuestionState();
}

class _ReviewQuestionState extends State<ReviewQuestion> {
  final _input = TextEditingController();
  bool _waiting = false;
  String? _answer;
  String? _error;

  Future<void> _send() async {
    if (_waiting || _input.text.trim().isEmpty) return;
    setState(() {
      _waiting = true;
      _answer = null;
      _error = null;
    });
    FocusScope.of(context).unfocus();
    try {
      final answer = await widget.ask(_input.text.trim());
      if (mounted) setState(() => _answer = answer);
    } catch (error) {
      if (mounted) {
        setState(() => _error = error is ApiException
            ? error.message
            : 'Coaching is temporarily unavailable. Try again.');
      }
    } finally {
      if (mounted) setState(() => _waiting = false);
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _input,
          enabled: !_waiting,
          onChanged: (_) => setState(() {}),
          minLines: 1,
          maxLines: 3,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Ask about this take',
            hintText: 'Which part should I practice first?',
          ),
        ),
        FilledButton(
          onPressed: _waiting || _input.text.trim().isEmpty ? null : _send,
          child: Text(_waiting ? 'Preparing answer…' : 'Ask Gemini'),
        ),
        if (_answer != null || _error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(liveRegion: true, child: Text(_answer ?? _error!)),
          ),
      ],
    );
  }
}
