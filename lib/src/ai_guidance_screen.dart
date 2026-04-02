import 'package:flutter/material.dart';

import 'ai_guidance_repository.dart';
import 'ai_guidance_service.dart';
import 'app_state.dart';
import 'design_system.dart';

class AiGuidanceScreen extends StatefulWidget {
  const AiGuidanceScreen({super.key});

  @override
  State<AiGuidanceScreen> createState() => _AiGuidanceScreenState();
}

class _AiGuidanceScreenState extends State<AiGuidanceScreen> {
  static const AiGuidanceRepository _guidanceRepository =
      AiGuidanceRepository();
  static const AiGuidanceService _guidanceService = AiGuidanceService();
  static const List<String> _suggestedQuestions = [
    'What should I do first?',
    'Do I need IELTS?',
    'What documents are usually required?',
    'How should I prepare for a motivation letter?',
  ];

  final TextEditingController _questionController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  Stream<GuidanceHistorySnapshot>? _historyStream;
  String _streamKey = '';
  bool _isSending = false;
  List<GuidanceMessageRecord> _localHistory = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateProvider.of(context);
    final nextKey = [
      state.profile.remoteDocumentId,
      state.profile.accountEmail,
      state.profile.fullName,
    ].join('|');
    if (_historyStream == null || _streamKey != nextKey) {
      _streamKey = nextKey;
      _historyStream = _guidanceRepository.watchHistory(state);
    }
  }

  @override
  void dispose() {
    _questionController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _submitQuestion(
    String question,
    GuidanceHistorySnapshot snapshot,
    AppState state,
  ) async {
    final trimmedQuestion = question.trim();
    if (trimmedQuestion.isEmpty || _isSending) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isSending = true);

    final reply = await _guidanceService.generateReply(
      question: trimmedQuestion,
      profile: state.profile,
      testProgress: state.testProgress,
    );
    final formattedAnswer = _formatReply(reply);

    var saved = false;
    if (snapshot.usingFirestoreData &&
        snapshot.userId != null &&
        snapshot.userId!.isNotEmpty) {
      saved = await _guidanceRepository.saveExchange(
        userId: snapshot.userId!,
        question: trimmedQuestion,
        answer: formattedAnswer,
      );
    }

    if (!saved) {
      setState(() {
        _localHistory = [
          ..._localHistory,
          GuidanceMessageRecord(
            documentId: 'local_${DateTime.now().microsecondsSinceEpoch}',
            userId: snapshot.userId ?? 'local_user',
            question: trimmedQuestion,
            answer: formattedAnswer,
            createdAt: DateTime.now(),
          ),
        ];
      });
    }

    _questionController.clear();
    if (mounted) {
      setState(() => _isSending = false);
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: StreamBuilder<GuidanceHistorySnapshot>(
          stream: _historyStream,
          initialData: GuidanceHistorySnapshot.empty(
            userId: state.profile.remoteDocumentId,
          ),
          builder: (context, snapshot) {
            final historySnapshot = snapshot.data?.usingFirestoreData == true
                ? snapshot.data!
                : GuidanceHistorySnapshot.empty(
                    userId: state.profile.remoteDocumentId,
                  );
            final history = historySnapshot.usingFirestoreData
                ? historySnapshot.history
                : _localHistory;

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                    children: [
                      ScreenHeader(
                        title: 'AI Guidance',
                        subtitle:
                            'Ask focused admission questions and get lightweight guidance that keeps you moving.',
                        onBack: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(height: 16),
                      const GlassCard(child: _GuidanceDisclaimer()),
                      const SizedBox(height: 16),
                      Text(
                        'Suggested questions',
                        style: AppText.title.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: _suggestedQuestions
                            .map(
                              (question) => SecondaryAction(
                                label: question,
                                icon: Icons.auto_awesome_rounded,
                                onTap: () => _submitQuestion(
                                  question,
                                  historySnapshot,
                                  state,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 18),
                      if (history.isEmpty)
                        const GlassCard(child: _EmptyGuidanceState())
                      else
                        ...history.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _GuidanceExchangeCard(message: item),
                          ),
                        ),
                      if (_isSending)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: GlassCard(
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppColors.primary,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Preparing focused guidance...',
                                    style: AppText.body,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                    child: GlassCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _questionController,
                              minLines: 1,
                              maxLines: 4,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (value) => _submitQuestion(
                                value,
                                historySnapshot,
                                state,
                              ),
                              decoration: const InputDecoration(
                                hintText:
                                    'Ask about documents, IELTS, essays, or next steps...',
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          GradientButton(
                            label: _isSending ? 'Thinking...' : 'Send',
                            icon: Icons.send_rounded,
                            onTap: _isSending
                                ? null
                                : () => _submitQuestion(
                                    _questionController.text,
                                    historySnapshot,
                                    state,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _formatReply(AiGuidanceReply reply) {
    final nextSteps = reply.nextSteps.map((item) => '• $item').join('\n');
    return '${reply.title}\n\n${reply.body}\n\nNext steps\n$nextSteps';
  }
}

class _GuidanceDisclaimer extends StatelessWidget {
  const _GuidanceDisclaimer();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Important note', style: AppText.title.copyWith(fontSize: 18)),
        const SizedBox(height: 8),
        const Text(
          'AI guidance is supportive and meant to simplify your next step. Always verify deadlines, test rules, and document requirements on official university websites.',
          style: AppText.body,
        ),
      ],
    );
  }
}

class _EmptyGuidanceState extends StatelessWidget {
  const _EmptyGuidanceState();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.forum_rounded,
          color: AppColors.textSecondary,
          size: 30,
        ),
        const SizedBox(height: 10),
        Text(
          'No guidance history yet',
          style: AppText.title.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 6),
        const Text(
          'Use one of the suggested questions or ask your own. This page stays lightweight on purpose, so it supports your workflow instead of replacing it.',
          style: AppText.body,
        ),
      ],
    );
  }
}

class _GuidanceExchangeCard extends StatelessWidget {
  const _GuidanceExchangeCard({required this.message});

  final GuidanceMessageRecord message;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 320),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              message.question,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                height: 1.45,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'AdmitPath guidance',
                    style: AppText.title.copyWith(fontSize: 17),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                message.answer,
                style: AppText.body.copyWith(
                  color: AppColors.textPrimary,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
