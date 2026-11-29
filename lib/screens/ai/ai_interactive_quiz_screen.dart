import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

class InteractiveQuizQuestion {
  const InteractiveQuizQuestion({
    required this.question,
    required this.options,
    required this.answerIndex,
    required this.explanation,
  });

  final String question;
  final List<String> options;
  final int answerIndex;
  final String explanation;
}

/// One-question-at-a-time quiz runner. The answer key is only revealed after
/// the student submits the quiz.
class AiInteractiveQuizScreen extends StatefulWidget {
  const AiInteractiveQuizScreen({
    super.key,
    required this.title,
    required this.topic,
    required this.difficulty,
    required this.questions,
  });

  final String title;
  final String topic;
  final String difficulty;
  final List<InteractiveQuizQuestion> questions;

  @override
  State<AiInteractiveQuizScreen> createState() =>
      _AiInteractiveQuizScreenState();
}

class _AiInteractiveQuizScreenState extends State<AiInteractiveQuizScreen> {
  final Map<int, int> _answers = <int, int>{};

  int _currentIndex = 0;
  bool _showResults = false;

  int get _score => widget.questions.asMap().entries.where((entry) {
        return _answers[entry.key] == entry.value.answerIndex;
      }).length;

  void _finishQuiz() {
    setState(() => _showResults = true);
  }

  void _closeWithSummary() {
    Navigator.of(context).pop<String>(
      'Interactive quiz “${widget.title}” completed: '
      '$_score/${widget.questions.length}. '
      'Open the quiz result screen to review the correct answers '
      'and explanations.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: AppText(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: _showResults ? _buildResults(context) : _buildQuestion(context),
      ),
    );
  }

  Widget _buildQuestion(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final question = widget.questions[_currentIndex];
    final selected = _answers[_currentIndex];
    final progress = (_currentIndex + 1) / widget.questions.length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppText(
                      'Question ${_currentIndex + 1} '
                      'of ${widget.questions.length}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  Chip(
                    label: AppText(widget.difficulty),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: progress,
                minHeight: 7,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              AppText(
                question.question,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.35,
                    ),
              ),
              const SizedBox(height: 20),

              // RadioGroup manages the selected value and change handler
              // for all RadioListTile widgets inside this group.
              RadioGroup<int>(
                groupValue: selected,
                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    _answers[_currentIndex] = value;
                  });
                },
                child: Column(
                  children: [
                    for (var index = 0;
                        index < question.options.length;
                        index++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          elevation: 0,
                          color: selected == index
                              ? colors.primaryContainer
                              : colors.surfaceContainerHighest.withValues(
                                  alpha: 0.45,
                                ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: selected == index
                                  ? colors.primary
                                  : colors.outlineVariant,
                              width: selected == index ? 1.7 : 1,
                            ),
                          ),
                          child: RadioListTile<int>(
                            value: index,
                            title: AppText(question.options[index]),
                            controlAffinity: ListTileControlAffinity.leading,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _currentIndex == 0
                    ? null
                    : () {
                        setState(() => _currentIndex--);
                      },
                icon: const Icon(Icons.chevron_left_rounded),
                label: const AppText('Previous'),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: selected == null
                    ? null
                    : _currentIndex == widget.questions.length - 1
                        ? _finishQuiz
                        : () {
                            setState(() => _currentIndex++);
                          },
                icon: Icon(
                  _currentIndex == widget.questions.length - 1
                      ? Icons.check_rounded
                      : Icons.chevron_right_rounded,
                ),
                label: AppText(
                  _currentIndex == widget.questions.length - 1
                      ? 'Submit quiz'
                      : 'Next',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResults(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final percentage = (100 * _score / widget.questions.length).round();
    final summaryCard = Card(
      elevation: 0,
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              Icon(
                percentage >= 70
                    ? Icons.emoji_events_rounded
                    : Icons.school_rounded,
                size: 46,
                color: colors.onPrimaryContainer,
              ),
              const SizedBox(height: 10),
              AppText(
                'Your result',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: colors.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 4),
              AppText(
                '$_score / ${widget.questions.length}  •  $percentage%',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: colors.onPrimaryContainer,
                      fontWeight: FontWeight.w900,
                    ),
              ),
              const SizedBox(height: 4),
              AppText(
                '${widget.topic} · ${widget.difficulty}',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.onPrimaryContainer),
              ),
            ],
          ),
        ),
      ),
    );

    return Column(
      children: [
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            itemCount: widget.questions.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, listIndex) {
              if (listIndex == 0) return summaryCard;

              final index = listIndex - 1;
              final question = widget.questions[index];
              final chosen = _answers[index];
              final correct = chosen == question.answerIndex;

              return Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            correct
                                ? Icons.check_circle_rounded
                                : Icons.cancel_rounded,
                            color: correct ? colors.primary : colors.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: AppText(
                              'Question ${index + 1}: '
                              '${question.question}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      AppText(
                        'Your answer: ${chosen == null ? 'Not answered' : question.options[chosen]}',
                      ),
                      AppText(
                        'Correct answer: '
                        '${question.options[question.answerIndex]}',
                        style: TextStyle(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (question.explanation.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        AppText(question.explanation),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _closeWithSummary,
              icon: const Icon(Icons.done_rounded),
              label: const AppText('Finish review'),
            ),
          ),
        ),
      ],
    );
  }
}
