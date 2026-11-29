import 'package:student_academic_planner/app/app_text.dart';
import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/student_course_session.dart';
import '../../services/role_data_paths.dart';
import '../../services/firebase_runtime_config.dart';
import '../focus/focus_time_screen.dart';
import 'ai_interactive_quiz_screen.dart';
import 'ai_question_bank_screen.dart';

/// Shared AI Assistant for Student and Teacher experiences.
///
/// Features:
/// - Streaming Gemini chat.
/// - Stop and continue response.
/// - Image and document attachments.
/// - File summarization.
/// - Student timetable scanning and course import.
/// - Teacher difficulty selection and Question Bank.
/// - Interactive quizzes.
/// - AI-generated study plans.
/// - Text-to-speech.
class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({
    super.key,
    required this.userType,
  });

  final String userType;

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  static const String _modelName = 'gemini-3.5-flash-lite';

  static const List<String> _difficultyLevels = <String>[
    'Easy',
    'Medium',
    'Hard',
    'Mixed',
  ];

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  final FlutterTts _flutterTts = FlutterTts();

  final List<_AiMessage> _messages = <_AiMessage>[];

  ChatSession? _chat;

  bool _isSending = false;
  bool _isScanning = false;
  bool _isSpeaking = false;

  int? _speakingMessageIndex;
  int _speechGeneration = 0;

  // A cancellable iterator allows Stop Response to stop receiving chunks.
  StreamIterator<GenerateContentResponse>? _activeResponseIterator;

  // The last completed conversation history is preserved when a response stops.
  List<Content>? _historyBeforeActiveRequest;

  int _chatRequestGeneration = 0;
  String _streamingAnswer = '';

  String _selectedDifficulty = 'Medium';

  bool get _isTeacher => widget.userType.trim().toLowerCase() == 'teacher';

  FirebaseAI _firebaseAi() {
    final app =
        useFirebaseEmulators ? Firebase.app(firebaseAiAppName) : Firebase.app();
    return FirebaseAI.googleAI(app: app);
  }

  bool get _supportsFirebaseAi {
    if (kIsWeb) return false;

    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  GenerativeModel _createChatModel() {
    final instruction = _isTeacher
        ? 'You are Nexora Teaching Assistant, a practical assistant for teachers. '
            'Help teachers create classroom quizzes, exam questions, multiple-choice '
            'questions, true/false questions, short-answer questions, answer keys, '
            'brief explanations, marking schemes, rubrics, lesson plans, class activities, '
            'and revision worksheets. If the teacher has not provided essential details '
            'such as subject, topic, grade level, difficulty, number of questions, or marks, '
            'ask concise follow-up questions or state reasonable assumptions clearly. '
            'For generated questions, separate the student-facing questions from the answer '
            'key so the teacher can copy them safely. Reply in the language used by the '
            'teacher. If the teacher writes in Arabic, use clear, friendly Arabic and '
            'Egyptian Arabic when natural. Never claim to know a syllabus or curriculum '
            'unless provided. Be accurate and say when uncertain.'
        : 'You are Nexora, a helpful and careful academic study assistant for students. '
            'Explain concepts clearly, give examples, create practice questions, summarize '
            'study material, and suggest realistic study plans. Reply in the language used '
            'by the student. If the student writes in Arabic, use clear, friendly Arabic '
            'and Egyptian Arabic when natural. Do not claim to know a course syllabus, '
            'deadline, or timetable unless the student provides it. Be honest when '
            'uncertain, and encourage learning rather than simply doing graded work dishonestly.';

    return _firebaseAi().generativeModel(
      model: _modelName,
      systemInstruction: Content.system(instruction),
      generationConfig: GenerationConfig(
        temperature: 0.55,
        maxOutputTokens: 8192,
      ),
    );
  }

  @override
  void initState() {
    super.initState();

    // Read long responses in ordered chunks so the entire answer is spoken.
    unawaited(_flutterTts.awaitSpeakCompletion(true).then<void>((_) {}));

    _messages.add(
      _AiMessage(
        text: _isTeacher
            ? 'Hi! I’m your Nexora Teaching Assistant. Ask me to create quizzes, exam questions, answer keys, marking schemes, lesson plans, or classroom activities. Tell me the subject and grade level to get started.'
            : 'Hi! I’m your Nexora study assistant. Ask me to explain a topic, create practice questions, summarize notes, or help organize your study plan. You can also scan a timetable image or PDF from your gallery, camera, or Downloads.',
        isUser: false,
      ),
    );

    if (_supportsFirebaseAi) {
      try {
        _chat = _createChatModel().startChat();
      } catch (error, stackTrace) {
        debugPrint('[NEXORA AI] Could not initialize chat: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  @override
  void dispose() {
    _speechGeneration++;
    _chatRequestGeneration++;

    final activeIterator = _activeResponseIterator;
    _activeResponseIterator = null;

    if (activeIterator != null) {
      unawaited(activeIterator.cancel().then<void>((_) {}));
    }

    unawaited(_flutterTts.stop().then<void>((_) {}));

    _messageController.dispose();
    _scrollController.dispose();

    super.dispose();
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _appendAssistantMessage(String text) {
    if (!mounted) return;

    setState(() {
      _messages.add(
        _AiMessage(
          text: text,
          isUser: false,
        ),
      );
    });

    _scrollToLatest();
  }

  bool _looksLikeAssessmentRequest(String text) {
    final lower = text.toLowerCase();

    final englishRequest = RegExp(
      r'\b(quiz|exam|test|assessment|question|questions|worksheet|multiple[- ]choice|mcq|answer key|marking scheme)\b',
    ).hasMatch(lower);

    final arabicRequest = RegExp(
      r'(كويز|اختبار|امتحان|أسئلة|اسئلة|سؤال|ورقة عمل|نموذج إجابة|نموذج اجابة|درجات)',
    ).hasMatch(text);

    return englishRequest || arabicRequest;
  }

  String _requestWithDifficulty(String text) {
    if (!_isTeacher || !_looksLikeAssessmentRequest(text)) {
      return text;
    }

    final direction = switch (_selectedDifficulty) {
      'Easy' =>
        'Use EASY difficulty: focus on core concepts, direct recall, and straightforward applications suitable for the stated grade level.',
      'Medium' =>
        'Use MEDIUM difficulty: balance concept understanding, application, and a few reasoning steps suitable for the stated grade level.',
      'Hard' =>
        'Use HARD difficulty: require deeper understanding, multi-step reasoning, and challenging but fair distractors suitable for the stated grade level.',
      'Mixed' =>
        'Use MIXED difficulty: include a balanced progression from easy to medium to hard questions, and label sections by difficulty where useful.',
      _ => 'Use MEDIUM difficulty.',
    };

    return '$text\n\nTeacher-selected question difficulty: $_selectedDifficulty. '
        '$direction Do not ask the teacher to choose a difficulty level again. '
        'Keep the student-facing questions separate from the answer key and verify that the answer key is correct.';
  }

  String _prepareTextForSpeech(String text) {
    return text
        .replaceAll(RegExp(r'```[^\n]*'), '')
        .replaceAll(RegExp(r'[`*_]+'), '')
        .replaceAll(RegExp(r'^\s{0,3}#{1,6}\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*[-•]\s+', multiLine: true), '')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  List<String> _splitSpeechText(
    String text, {
    int maxChunkLength = 2200,
  }) {
    final chunks = <String>[];

    final words =
        text.trim().split(RegExp(r'\s+')).where((word) => word.isNotEmpty);

    var current = '';

    for (final word in words) {
      if (word.length > maxChunkLength) {
        if (current.isNotEmpty) {
          chunks.add(current);
          current = '';
        }

        for (var start = 0; start < word.length; start += maxChunkLength) {
          final end = start + maxChunkLength < word.length
              ? start + maxChunkLength
              : word.length;

          chunks.add(word.substring(start, end));
        }

        continue;
      }

      final candidate = current.isEmpty ? word : '$current $word';

      if (candidate.length > maxChunkLength && current.isNotEmpty) {
        chunks.add(current);
        current = word;
      } else {
        current = candidate;
      }
    }

    if (current.isNotEmpty) {
      chunks.add(current);
    }

    return chunks;
  }

  Future<void> _speakMessage(
    String text,
    int messageIndex,
  ) async {
    if (text.trim().isEmpty) return;

    final generation = ++_speechGeneration;

    try {
      await _flutterTts.stop();
    } catch (_) {
      // A stop failure should not prevent a new reading attempt.
    }

    if (!mounted || generation != _speechGeneration) return;

    setState(() {
      _isSpeaking = true;
      _speakingMessageIndex = messageIndex;
    });

    try {
      await _flutterTts.awaitSpeakCompletion(true);
      await _flutterTts.setSpeechRate(0.46);
      await _flutterTts.setPitch(1.0);
      await _flutterTts.setVolume(1.0);

      final containsArabic = RegExp(r'[\u0600-\u06FF]').hasMatch(text);
      final preferredLanguage = containsArabic ? 'ar-EG' : 'en-US';

      dynamic languageResult;

      try {
        languageResult = await _flutterTts.setLanguage(preferredLanguage);
      } catch (_) {
        languageResult = false;
      }

      if (languageResult != true && languageResult != 1 && containsArabic) {
        try {
          await _flutterTts.setLanguage('ar');
        } catch (_) {
          // Keep the device's default voice if Arabic is unavailable.
        }
      }

      final readableText = _prepareTextForSpeech(text);
      final chunks = _splitSpeechText(readableText);

      for (final chunk in chunks) {
        if (!mounted || generation != _speechGeneration) break;

        await _flutterTts.speak(chunk);
      }
    } catch (error, stackTrace) {
      debugPrint('[NEXORA AI] Text-to-speech failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted && generation == _speechGeneration) {
        _showMessage(
          'Could not read this answer aloud. Check that your device has a text-to-speech voice installed.',
        );
      }
    } finally {
      if (mounted && generation == _speechGeneration) {
        setState(() {
          _isSpeaking = false;
          _speakingMessageIndex = null;
        });
      }
    }
  }

  Future<void> _stopSpeaking() async {
    _speechGeneration++;

    try {
      await _flutterTts.stop();
    } catch (error) {
      debugPrint('[NEXORA AI] Could not stop speech: $error');
    }

    if (!mounted) return;

    setState(() {
      _isSpeaking = false;
      _speakingMessageIndex = null;
    });
  }

  Widget _buildDifficultySelector(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(
              Icons.tune_rounded,
              color: colors.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(
                    'Question difficulty',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  AppText(
                    'Used for quizzes and exam questions',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedDifficulty,
                isDense: true,
                borderRadius: BorderRadius.circular(12),
                items: _difficultyLevels
                    .map(
                      (level) => DropdownMenuItem<String>(
                        value: level,
                        child: AppText(level),
                      ),
                    )
                    .toList(),
                onChanged: _isSending || _isScanning
                    ? null
                    : (value) {
                        if (value == null) return;

                        setState(() {
                          _selectedDifficulty = value;
                        });
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendMessage({
    String? suggestion,
    bool showUserMessage = true,
  }) async {
    if (_isSending || _isScanning) return;

    final text = (suggestion ?? _messageController.text).trim();

    if (text.isEmpty) return;

    if (!_supportsFirebaseAi) {
      _showMessage(
        'Firebase AI Logic is not available for this app target. '
        'Run Nexora on Android, iOS, or macOS to test the AI feature.',
      );
      return;
    }

    final requestGeneration = ++_chatRequestGeneration;

    setState(() {
      if (showUserMessage) {
        _messages.add(
          _AiMessage(
            text: text,
            isUser: true,
          ),
        );

        _messageController.clear();
      }

      _isSending = true;
      _streamingAnswer = '';
    });

    _scrollToLatest();

    StreamIterator<GenerateContentResponse>? iterator;

    try {
      _chat ??= _createChatModel().startChat();

      // Keep the last completed conversation state so a stopped response
      // can be continued without retaining an incomplete turn.
      _historyBeforeActiveRequest = _chat!.history.toList(growable: false);

      final requestText = _requestWithDifficulty(text);

      iterator = StreamIterator<GenerateContentResponse>(
        _chat!.sendMessageStream(
          Content.text(requestText),
        ),
      );

      _activeResponseIterator = iterator;

      while (await iterator.moveNext()) {
        if (!mounted || requestGeneration != _chatRequestGeneration) {
          return;
        }

        final chunkText = iterator.current.text;

        if (chunkText == null || chunkText.isEmpty) continue;

        setState(() {
          _streamingAnswer += chunkText;
        });

        _scrollToLatest();
      }

      if (!mounted || requestGeneration != _chatRequestGeneration) {
        return;
      }

      final answer = _streamingAnswer.trim();

      setState(() {
        _messages.add(
          _AiMessage(
            text: answer.isEmpty
                ? 'I could not generate a text answer for that request. Please try rephrasing it.'
                : answer,
            isUser: false,
          ),
        );

        _streamingAnswer = '';
      });

      _scrollToLatest();
    } catch (error, stackTrace) {
      if (requestGeneration != _chatRequestGeneration) return;

      debugPrint('[NEXORA AI] Chat request failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      final partialAnswer = _streamingAnswer.trim();

      setState(() {
        if (partialAnswer.isNotEmpty) {
          _messages.add(
            _AiMessage(
              text:
                  '$partialAnswer\n\nThe response ended early because of an error.',
              isUser: false,
            ),
          );
        } else {
          _messages.add(
            const _AiMessage(
              text:
                  'I couldn’t reach the AI service. Please check your internet '
                  'connection, Firebase AI Logic setup, and App Check configuration. '
                  'If the problem continues, send the error from the Debug Console.',
              isUser: false,
            ),
          );
        }

        _streamingAnswer = '';
      });

      _scrollToLatest();
    } finally {
      if (iterator != null && identical(_activeResponseIterator, iterator)) {
        _activeResponseIterator = null;

        try {
          await iterator.cancel();
        } catch (_) {
          // The stream may already be complete or canceled.
        }
      }

      if (requestGeneration == _chatRequestGeneration) {
        _historyBeforeActiveRequest = null;

        if (mounted) {
          setState(() {
            _isSending = false;
          });
        }
      }
    }
  }

  /// Cancels the active Gemini stream and keeps any text already received.
  Future<void> _stopGenerating() async {
    if (!_isSending) return;

    final previousHistory = _historyBeforeActiveRequest ?? const <Content>[];

    final iterator = _activeResponseIterator;

    // Invalidate callbacks before canceling so later chunks cannot update UI.
    _chatRequestGeneration++;
    _activeResponseIterator = null;
    _historyBeforeActiveRequest = null;

    try {
      await iterator?.cancel();
    } catch (error) {
      debugPrint('[NEXORA AI] Could not cancel response stream: $error');
    }

    // Restore the last completed chat history to avoid keeping an incomplete
    // response in the active ChatSession.
    try {
      _chat = _createChatModel().startChat(
        history: previousHistory,
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[NEXORA AI] Could not restore chat history after stop: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      _chat = null;
    }

    if (!mounted) return;

    final partialAnswer = _streamingAnswer.trim();

    setState(() {
      if (partialAnswer.isNotEmpty) {
        _messages.add(
          _AiMessage(
            text: partialAnswer,
            isUser: false,
            canContinue: true,
          ),
        );
      }

      _streamingAnswer = '';
      _isSending = false;
    });

    _scrollToLatest();
    _showMessage('AI response stopped.');
  }

  Future<void> _continueStoppedResponse(int messageIndex) async {
    if (_isSending || messageIndex < 0 || messageIndex >= _messages.length) {
      return;
    }

    final stoppedMessage = _messages[messageIndex];

    if (stoppedMessage.isUser || !stoppedMessage.canContinue) return;

    String originalRequest = '';

    for (var index = messageIndex - 1; index >= 0; index--) {
      if (_messages[index].isUser) {
        originalRequest = _messages[index].text;
        break;
      }
    }

    final partial = stoppedMessage.text.trim();

    if (partial.isEmpty) {
      _showMessage(
        'There is no partial response to continue. Please send the request again.',
      );
      return;
    }

    setState(() {
      _messages[messageIndex] = _AiMessage(
        text: stoppedMessage.text,
        isUser: false,
        canContinue: false,
      );
    });

    final continuationPrompt = '''
Continue an answer that was stopped by the user.
Do not repeat the content already written.
Continue directly from the final incomplete thought or next item, preserving the same format and difficulty.
If this is a numbered list, continue at the next missing number.
If the answer already reached its natural conclusion, state that it is complete.

Original user request:
$originalRequest

Text already provided (context only; do not repeat it):
${partial.length > 7000 ? partial.substring(partial.length - 7000) : partial}

Continue now from the next point.
''';

    await _sendMessage(
      suggestion: continuationPrompt,
      showUserMessage: false,
    );
  }

  Future<void> _openQuestionBank() async {
    if (!_isTeacher) {
      _showMessage('The Question Bank is available in Teacher mode.');
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AiQuestionBankScreen(
          role: widget.userType,
        ),
      ),
    );
  }

  CollectionReference<Map<String, dynamic>>? get _savedQuizzesCollection {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return null;

    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('roles')
        .doc(widget.userType.toLowerCase())
        .collection('ai_quizzes');
  }

  bool _looksLikeSavedQuiz(String text) {
    return RegExp(
      r'(answer key|correct answer|multiple.choice|question \d+|exam questions|quiz|نموذج الإجابة|الإجابة الصحيحة|السؤال \d+|اختبار|امتحان|اختيار من متعدد)',
      caseSensitive: false,
    ).hasMatch(text);
  }

  Future<void> _saveQuizToQuestionBank(int messageIndex) async {
    if (!_isTeacher || messageIndex < 0 || messageIndex >= _messages.length) {
      return;
    }

    final message = _messages[messageIndex];

    if (message.isUser || !_looksLikeSavedQuiz(message.text)) {
      _showMessage('This response does not look like a quiz or exam yet.');
      return;
    }

    final collection = _savedQuizzesCollection;

    if (collection == null) {
      _showMessage('Please sign in again before saving a quiz.');
      return;
    }

    String sourcePrompt = '';

    for (var index = messageIndex - 1; index >= 0; index--) {
      if (_messages[index].isUser) {
        sourcePrompt = _messages[index].text;
        break;
      }
    }

    final firstHeading = message.text
        .split('\n')
        .map(
          (line) => line.replaceFirst(RegExp(r'^\s*#{1,6}\s*'), '').trim(),
        )
        .firstWhere(
          (line) => line.isNotEmpty,
          orElse: () => 'Saved AI Quiz',
        );

    final title = firstHeading.length > 100
        ? firstHeading.substring(0, 100)
        : firstHeading;

    try {
      await collection.add(<String, dynamic>{
        'title': title,
        'content': message.text,
        'sourcePrompt': sourcePrompt,
        'difficulty': _selectedDifficulty,
        'role': widget.userType.toLowerCase(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      _showMessage('Quiz saved to your Question Bank.');
    } catch (error, stackTrace) {
      debugPrint('[NEXORA AI] Save quiz failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      _showMessage(
        'Could not save the quiz. Check Firestore security rules and try again.',
      );
    }
  }

  Future<void> _startInteractiveQuiz() async {
    if (_isSending || _isScanning) return;

    if (!_supportsFirebaseAi) {
      _showMessage(
        'Interactive quizzes require a supported Firebase AI Logic platform.',
      );
      return;
    }

    final topicController = TextEditingController();
    var questionCount = 5;

    final request = await showDialog<_InteractiveQuizRequest>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const AppText('Create an interactive quiz'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: topicController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: localizeUiText('Topic or chapter'),
                  hintText: localizeUiText('e.g. Object-Oriented Programming'),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<int>(
                initialValue: questionCount,
                decoration: InputDecoration(
                  labelText: localizeUiText('Number of questions'),
                  border: OutlineInputBorder(),
                ),
                items: const [5, 10, 15, 20]
                    .map(
                      (questionAmount) => DropdownMenuItem<int>(
                        value: questionAmount,
                        child: AppText('$questionAmount questions'),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;

                  setDialogState(() {
                    questionCount = value;
                  });
                },
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppText('Difficulty: $_selectedDifficulty'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const AppText('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final topic = topicController.text.trim();

                if (topic.isEmpty) return;

                Navigator.of(dialogContext).pop(
                  _InteractiveQuizRequest(
                    topic: topic,
                    questionCount: questionCount,
                  ),
                );
              },
              child: const AppText('Generate quiz'),
            ),
          ],
        ),
      ),
    );

    topicController.dispose();

    if (request == null || !mounted) return;

    setState(() {
      _isScanning = true;
    });

    _showMessage('Generating your interactive quiz…');

    try {
      final model = _firebaseAi().generativeModel(
        model: _modelName,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          temperature: 0.25,
          maxOutputTokens: 8192,
        ),
      );

      final prompt = '''
Create an objectively correct multiple-choice practice quiz.

Topic: ${request.topic}
Number of questions: ${request.questionCount}
Difficulty: $_selectedDifficulty
Role: ${_isTeacher ? 'teacher creating a preview for students' : 'student practicing'}

Return ONLY valid JSON and no Markdown, in this exact structure:
{
  "title": "Quiz title",
  "questions": [
    {
      "question": "Question text",
      "options": ["Option A", "Option B", "Option C", "Option D"],
      "answerIndex": 0,
      "explanation": "Short explanation"
    }
  ]
}

Rules:
- Each question must have exactly four distinct options.
- answerIndex must be an integer from 0 through 3.
- explanation must explain the correct choice.
- The questions array must contain exactly ${request.questionCount} questions.
- Do not put the answer directly into the question stem.
- Use the selected difficulty consistently.
- Avoid duplicate questions.
''';

      final response = await model.generateContent(
        <Content>[Content.text(prompt)],
      );

      final raw = response.text?.trim();

      if (raw == null || raw.isEmpty) {
        throw const FormatException('The AI returned an empty quiz.');
      }

      final decoded = jsonDecode(_extractJsonObject(raw));

      if (decoded is! Map<String, dynamic> || decoded['questions'] is! List) {
        throw const FormatException(
          'The AI returned an invalid quiz format.',
        );
      }

      final rawQuestions = decoded['questions'] as List;
      final questions = <InteractiveQuizQuestion>[];

      for (final item in rawQuestions) {
        if (item is! Map) continue;

        final question = (item['question'] ?? '').toString().trim();
        final options = item['options'];
        final answerIndex = item['answerIndex'];

        if (question.isEmpty ||
            options is! List ||
            options.length != 4 ||
            answerIndex is! int ||
            answerIndex < 0 ||
            answerIndex > 3) {
          continue;
        }

        final normalizedOptions =
            options.map((value) => value.toString().trim()).toList();

        if (normalizedOptions.any((value) => value.isEmpty)) {
          continue;
        }

        questions.add(
          InteractiveQuizQuestion(
            question: question,
            options: normalizedOptions,
            answerIndex: answerIndex,
            explanation: (item['explanation'] ?? '').toString().trim(),
          ),
        );
      }

      if (questions.length < request.questionCount) {
        throw FormatException(
          'Only ${questions.length} valid questions were returned. Please try again.',
        );
      }

      if (!mounted) return;

      setState(() {
        _isScanning = false;
      });

      final result = await Navigator.of(context).push<String>(
        MaterialPageRoute<String>(
          builder: (_) => AiInteractiveQuizScreen(
            title: (decoded['title'] ?? request.topic).toString(),
            topic: request.topic,
            difficulty: _selectedDifficulty,
            questions:
                questions.take(request.questionCount).toList(growable: false),
          ),
        ),
      );

      if (result != null && mounted) {
        _appendAssistantMessage(result);
      }
    } catch (error, stackTrace) {
      debugPrint('[NEXORA AI] Interactive quiz failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _isScanning = false;
      });

      _appendAssistantMessage(
        'Could not create the interactive quiz. Please try again. Details: $error',
      );
    }
  }

  String _dateOnlyString(DateTime value) {
    final date = DateUtils.dateOnly(value);
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '${date.year}-$month-$day';
  }

  String _timeString(TimeOfDay value) {
    return '${value.hour.toString().padLeft(2, '0')}:'
        '${value.minute.toString().padLeft(2, '0')}';
  }

  DateTime? _parsePlannedDateTime(
    Object? dateValue,
    Object? timeValue,
  ) {
    final dateText = (dateValue ?? '').toString().trim();
    final timeText = (timeValue ?? '').toString().trim();

    final date = DateTime.tryParse(dateText);
    final parts = timeText.split(':');

    if (date == null || parts.length != 2) return null;

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);

    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return null;
    }

    return DateTime(
      date.year,
      date.month,
      date.day,
      hour,
      minute,
    );
  }

  Future<void> _buildAndSaveStudyPlan() async {
    if (_isSending || _isScanning) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage(
        'Please sign in again before creating a study plan.',
      );
      return;
    }

    final topicsController = TextEditingController();
    final deadlinesController = TextEditingController();

    var days = 7;
    var hoursPerDay = 2;

    var startDate = DateUtils.dateOnly(
      DateTime.now().add(const Duration(days: 1)),
    );

    var preferredTime = const TimeOfDay(hour: 17, minute: 0);

    final request = await showDialog<_StudyPlanRequest>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const AppText('Build a study plan'),
          content: SizedBox(
            width: MediaQuery.sizeOf(context).width * 0.82,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: topicsController,
                    autofocus: true,
                    minLines: 2,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: localizeUiText('Subjects or topics'),
                      hintText: localizeUiText(
                          'e.g. OOP, Database, Software Engineering'),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: deadlinesController,
                    minLines: 1,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText:
                          localizeUiText('Exam dates or priorities (optional)'),
                      hintText: localizeUiText('e.g. Database exam in 4 days'),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: days,
                    decoration: InputDecoration(
                      labelText: localizeUiText('Plan duration'),
                      border: OutlineInputBorder(),
                    ),
                    items: const [3, 5, 7]
                        .map(
                          (durationDays) => DropdownMenuItem<int>(
                            value: durationDays,
                            child: AppText('$durationDays days'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          days = value;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: hoursPerDay,
                    decoration: InputDecoration(
                      labelText:
                          localizeUiText('Available study time each day'),
                      border: OutlineInputBorder(),
                    ),
                    items: const [1, 2, 3, 4, 5, 6]
                        .map(
                          (availableHours) => DropdownMenuItem<int>(
                            value: availableHours,
                            child: AppText(
                              '$availableHours ${availableHours == 1 ? 'hour' : 'hours'}',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          hoursPerDay = value;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_today_rounded),
                    title: const AppText('Start date'),
                    subtitle: AppText(
                      MaterialLocalizations.of(context)
                          .formatMediumDate(startDate),
                    ),
                    onTap: () async {
                      final chosen = await showDatePicker(
                        context: dialogContext,
                        initialDate: startDate,
                        firstDate: DateUtils.dateOnly(DateTime.now()),
                        lastDate: DateTime.now().add(
                          const Duration(days: 365),
                        ),
                      );

                      if (chosen != null) {
                        setDialogState(() {
                          startDate = DateUtils.dateOnly(chosen);
                        });
                      }
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.schedule_rounded),
                    title: const AppText('Preferred study time'),
                    subtitle: AppText(preferredTime.format(context)),
                    onTap: () async {
                      final chosen = await showTimePicker(
                        context: dialogContext,
                        initialTime: preferredTime,
                      );

                      if (chosen != null) {
                        setDialogState(() {
                          preferredTime = chosen;
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const AppText('Cancel'),
            ),
            FilledButton.icon(
              onPressed: topicsController.text.trim().isEmpty
                  ? null
                  : () {
                      Navigator.of(dialogContext).pop(
                        _StudyPlanRequest(
                          topics: topicsController.text.trim(),
                          deadlines: deadlinesController.text.trim(),
                          days: days,
                          hoursPerDay: hoursPerDay,
                          startDate: startDate,
                          preferredTime: preferredTime,
                        ),
                      );
                    },
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const AppText('Generate plan'),
            ),
          ],
        ),
      ),
    );

    topicsController.dispose();
    deadlinesController.dispose();

    if (request == null || !mounted) return;

    setState(() {
      _isScanning = true;
    });

    _showMessage(
      'Building a plan and checking your saved courses and tasks…',
    );

    try {
      final coursesCollection = RoleDataPaths.coursesCollection(
        userId: user.uid,
        role: widget.userType,
      );

      final tasksCollection = RoleDataPaths.tasksCollection(
        userId: user.uid,
        role: widget.userType,
      );

      final courseSnapshot = await coursesCollection.get();
      final taskSnapshot = await tasksCollection.get();

      final courseDocs = courseSnapshot.docs;

      final courseLines = courseDocs
          .map((doc) {
            final name = (doc.data()['name'] ?? '').toString().trim();

            return name.isEmpty ? '' : '- $name (courseId: ${doc.id})';
          })
          .where((line) => line.isNotEmpty)
          .join('\n');

      final existingTaskLines = taskSnapshot.docs
          .map((doc) => doc.data())
          .where((task) => task['isDone'] != true)
          .take(50)
          .map((task) {
        final due = task['dueDate'];

        final dueText = due is Timestamp
            ? due.toDate().toIso8601String()
            : (due ?? '').toString();

        return '- ${(task['title'] ?? 'Untitled task').toString()} | due: $dueText';
      }).join('\n');

      final endDate = request.startDate.add(
        Duration(days: request.days - 1),
      );

      final model = _firebaseAi().generativeModel(
        model: _modelName,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          temperature: 0.25,
          maxOutputTokens: 8192,
        ),
      );

      final prompt = '''
Build a realistic study schedule that can be converted into app tasks.

Topics provided by the student: ${request.topics}
Optional deadlines and priorities: ${request.deadlines.isEmpty ? 'None provided' : request.deadlines}
Start date: ${_dateOnlyString(request.startDate)}
End date: ${_dateOnlyString(endDate)}
Preferred first session time: ${_timeString(request.preferredTime)}
Maximum available time per day: ${request.hoursPerDay} hours
Current date/time: ${DateTime.now().toIso8601String()}

Existing courses from this student's Courses list:
${courseLines.isEmpty ? '(No saved courses)' : courseLines}

Existing unfinished tasks; avoid duplicating these and respect their deadlines:
${existingTaskLines.isEmpty ? '(No unfinished tasks found)' : existingTaskLines}

Return ONLY valid JSON without Markdown:
{
  "title": "Study plan title",
  "sessions": [
    {
      "title": "Study session title",
      "date": "YYYY-MM-DD",
      "startTime": "HH:mm",
      "minutes": 45,
      "courseName": "Course name or empty",
      "priority": "low|medium|high",
      "notes": "Specific achievable learning goal"
    }
  ]
}

Rules:
- Create 1 to 3 sessions per day and keep their total duration within the daily availability.
- Every date must be within the chosen date range and no session can be in the past.
- Use 24-hour HH:mm times, preferably around the selected time; spread multiple sessions apart and keep sessions between 08:00 and 22:00.
- Use a courseName from the existing course list when an exact match is available; otherwise use a name/topic supplied by the student.
- Each session should be 25 to 120 minutes, and the daily total cannot exceed ${request.hoursPerDay * 60} minutes.
- Do not repeat the same course/session title on the same day.
- Prioritize the nearest exam/deadline.
- Do not invent exact exam dates not provided by the student.
- Keep notes short and actionable.
- Return at least one session per day where practical.
''';

      final response = await model.generateContent(
        <Content>[Content.text(prompt)],
      );

      final raw = response.text?.trim();

      if (raw == null || raw.isEmpty) {
        throw const FormatException('The AI returned an empty plan.');
      }

      final decoded = jsonDecode(_extractJsonObject(raw));

      if (decoded is! Map<String, dynamic> || decoded['sessions'] is! List) {
        throw const FormatException(
          'The AI returned an invalid study-plan structure.',
        );
      }

      final sessions = <_ProposedStudySession>[];
      final seen = <String>{};

      for (final item in decoded['sessions'] as List) {
        if (item is! Map) continue;

        final title = (item['title'] ?? '').toString().trim();
        final courseName = (item['courseName'] ?? '').toString().trim();
        final notes = (item['notes'] ?? '').toString().trim();

        final priorityText =
            (item['priority'] ?? 'medium').toString().toLowerCase();

        final minutesValue = item['minutes'];
        final minutes =
            minutesValue is int ? minutesValue : int.tryParse('$minutesValue');

        final start = _parsePlannedDateTime(
          item['date'],
          item['startTime'],
        );

        if (title.isEmpty ||
            start == null ||
            minutes == null ||
            minutes < 25 ||
            minutes > 120) {
          continue;
        }

        if (DateUtils.dateOnly(start).isBefore(request.startDate) ||
            DateUtils.dateOnly(start).isAfter(endDate)) {
          continue;
        }

        if (start.isBefore(DateTime.now())) continue;
        if (start.hour < 8 || start.hour >= 22) continue;

        final uniqueKey = '${_normaliseName(title)}|${_dateOnlyString(start)}|'
            '${_timeString(TimeOfDay.fromDateTime(start))}';

        if (!seen.add(uniqueKey)) continue;

        sessions.add(
          _ProposedStudySession(
            title: title,
            startsAt: start,
            minutes: minutes,
            courseName: courseName,
            notes: notes,
            priority: {'low', 'medium', 'high'}.contains(priorityText)
                ? priorityText
                : 'medium',
          ),
        );
      }

      sessions.sort(
        (a, b) => a.startsAt.compareTo(b.startsAt),
      );

      // Validate the generated plan locally: daily budget and overlaps.
      final acceptedSessions = <_ProposedStudySession>[];
      final minutesByDay = <String, int>{};
      final sessionsByDay = <String, List<_ProposedStudySession>>{};

      for (final session in sessions) {
        final dayKey = _dateOnlyString(session.startsAt);

        final endMinute = session.startsAt.hour * 60 +
            session.startsAt.minute +
            session.minutes;

        if (endMinute > 22 * 60) continue;

        final usedMinutes = minutesByDay[dayKey] ?? 0;

        if (usedMinutes + session.minutes > request.hoursPerDay * 60) {
          continue;
        }

        final sameDay = sessionsByDay[dayKey] ?? <_ProposedStudySession>[];

        final overlaps = sameDay.any((existing) {
          final existingEnd = existing.startsAt.add(
            Duration(minutes: existing.minutes),
          );

          final newEnd = session.startsAt.add(
            Duration(minutes: session.minutes),
          );

          return session.startsAt.isBefore(existingEnd) &&
              newEnd.isAfter(existing.startsAt);
        });

        if (overlaps) continue;

        acceptedSessions.add(session);
        minutesByDay[dayKey] = usedMinutes + session.minutes;

        sessionsByDay
            .putIfAbsent(dayKey, () => <_ProposedStudySession>[])
            .add(session);
      }

      sessions
        ..clear()
        ..addAll(acceptedSessions);

      if (sessions.isEmpty) {
        throw const FormatException(
          'No valid future study sessions were generated within the selected time limits. Please try a different time or date range.',
        );
      }

      if (!mounted) return;

      final selectedSessions = await _reviewStudyPlan(
        title: (decoded['title'] ?? 'My study plan').toString(),
        sessions: sessions,
      );

      if (!mounted || selectedSessions == null || selectedSessions.isEmpty) {
        return;
      }

      final batch = FirebaseFirestore.instance.batch();

      for (final session in selectedSessions) {
        QueryDocumentSnapshot<Map<String, dynamic>>? matchingCourse;

        if (session.courseName.trim().isNotEmpty) {
          for (final courseDocument in courseDocs) {
            final name =
                (courseDocument.data()['name'] ?? '').toString().trim();

            if (_normaliseName(name) == _normaliseName(session.courseName)) {
              matchingCourse = courseDocument;
              break;
            }
          }
        }

        final reference = tasksCollection.doc();

        batch.set(reference, <String, dynamic>{
          'title': session.title.trim(),
          'course': session.courseName,
          'courseId': matchingCourse?.id,
          'type': 'Study',
          'notes': [
            if (session.notes.isNotEmpty) session.notes,
            'AI study plan session: ${session.minutes} minutes.',
          ].join('\n'),
          'dueDate': Timestamp.fromDate(session.startsAt),
          'priority': session.priority,
          'isDone': false,
          'reminderAt': null,
          'aiGenerated': true,
          'studyPlanTitle': (decoded['title'] ?? 'My study plan').toString(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      if (!mounted) return;

      _appendAssistantMessage(
        'Saved ${selectedSessions.length} study sessions as tasks. '
        'They are now available in My Tasks and the calendar. '
        'You can edit their dates, titles, priorities, and course links at any time.',
      );

      _showMessage(
        '${selectedSessions.length} study sessions added to My Tasks.',
      );
    } catch (error, stackTrace) {
      debugPrint('[NEXORA AI] Study plan build/save failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _appendAssistantMessage(
          'I could not build or save this study plan. Check the connection and Firestore access, then try again. Details: $error',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isScanning = false;
        });
      }
    }
  }

  Future<List<_ProposedStudySession>?> _reviewStudyPlan({
    required String title,
    required List<_ProposedStudySession> sessions,
  }) async {
    final editable = sessions.map((session) => session.copy()).toList();

    return showDialog<List<_ProposedStudySession>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final selectedCount =
              editable.where((session) => session.selected).length;
          final screenSize = MediaQuery.sizeOf(context);
          final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
          final dialogHeight = (screenSize.height - keyboardInset - 200)
              .clamp(80, 520)
              .toDouble();

          return AlertDialog(
            scrollable: true,
            title: AppText(
              'Review ${title.trim().isEmpty ? 'study plan' : title}',
            ),
            content: SizedBox(
              width: screenSize.width * 0.82,
              height: dialogHeight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppText(
                    'Review the suggested sessions. Only selected sessions will be saved as tasks.',
                  ),
                  const SizedBox(height: 8),
                  AppText('$selectedCount of ${editable.length} selected'),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: editable.length,
                      itemBuilder: (context, index) {
                        final session = editable[index];

                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Checkbox(
                                      value: session.selected,
                                      onChanged: (value) {
                                        setDialogState(() {
                                          session.selected = value ?? false;
                                        });
                                      },
                                    ),
                                    Expanded(
                                      child: TextFormField(
                                        key: ObjectKey(session),
                                        initialValue: session.title,
                                        decoration: InputDecoration(
                                          labelText:
                                              localizeUiText('Task title'),
                                          isDense: true,
                                        ),
                                        onChanged: (value) {
                                          session.title = value;
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      start: 48,
                                      bottom: 4,
                                    ),
                                    child: AppText(
                                      '${MaterialLocalizations.of(context).formatMediumDate(session.startsAt)} · '
                                      '${TimeOfDay.fromDateTime(session.startsAt).format(context)} · '
                                      '${session.minutes} min\n'
                                      '${session.courseName.isEmpty ? 'No course linked' : session.courseName} · '
                                      '${session.priority} priority',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ),
                                if (session.notes.isNotEmpty)
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        start: 48,
                                        bottom: 4,
                                      ),
                                      child: AppText(
                                        session.notes,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const AppText('Cancel'),
              ),
              FilledButton.icon(
                onPressed: selectedCount > 0 &&
                        editable
                            .where((session) => session.selected)
                            .every((session) => session.title.trim().isNotEmpty)
                    ? () => Navigator.of(dialogContext).pop(
                          editable
                              .where(
                                (session) =>
                                    session.selected &&
                                    session.title.trim().isNotEmpty,
                              )
                              .toList(),
                        )
                    : null,
                icon: const Icon(Icons.playlist_add_check_rounded),
                label: const AppText('Save selected tasks'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openFocusTime() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const FocusTimeScreen(),
      ),
    );
  }

  Future<void> _chooseAndScanTimetable() async {
    if (_isScanning || _isSending) return;

    if (_isTeacher) {
      _showMessage(
        'Teacher timetable import is not enabled yet. You can use the AI chat to create questions and lesson plans.',
      );
      return;
    }

    if (!_supportsFirebaseAi) {
      _showMessage(
        'Timetable scanning requires Firebase AI Logic on Android, iOS, or macOS.',
      );
      return;
    }

    final source = await _chooseTimetableSource();

    if (source == null || !mounted) return;

    String pickedFileName;
    Uint8List? pickedBytes;

    try {
      if (source == _TimetableSource.files) {
        // Native file browser supports Downloads and other file locations.
        final result = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: <String>[
            'jpg',
            'jpeg',
            'png',
            'webp',
            'pdf',
          ],
          allowMultiple: false,
          withData: true,
        );

        if (result == null || result.files.isEmpty || !mounted) {
          return;
        }

        final file = result.files.single;
        pickedFileName = file.name;

        final selectedBytes = file.bytes;

        if (selectedBytes == null) {
          _showMessage(
            'Could not read this file. Try selecting it again from Downloads.',
          );
          return;
        }

        pickedBytes = selectedBytes;
      } else {
        final image = await _imagePicker.pickImage(
          source: source == _TimetableSource.camera
              ? ImageSource.camera
              : ImageSource.gallery,
          imageQuality: 82,
          maxWidth: 2000,
          maxHeight: 2000,
        );

        if (image == null || !mounted) return;

        pickedFileName = image.name;
        pickedBytes = await image.readAsBytes();
      }
    } catch (error, stackTrace) {
      debugPrint('[NEXORA AI] Timetable file selection failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          'Could not open that file. Try Browse files and select a JPG, PNG, WebP, or PDF.',
        );
      }

      return;
    }

    if (!mounted) return;

    final fileBytes = pickedBytes;
    final mimeType = _mimeTypeFor(pickedFileName);

    if (mimeType == null) {
      _showMessage('Please choose a JPG, PNG, WebP, or PDF file.');
      return;
    }

    setState(() {
      _isScanning = true;
    });

    List<_TimetableEntry> entries;

    try {
      const maxFileBytes = 12 * 1024 * 1024;

      if (fileBytes.length > maxFileBytes) {
        throw const _TimetableScanException(
          'This file is over 12 MB. Choose a smaller PDF/image or a clearer, closer photo.',
        );
      }

      final scanModel = _firebaseAi().generativeModel(
        model: _modelName,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          temperature: 0.1,
          maxOutputTokens: 4096,
        ),
      );

      const prompt = '''
Read this university or school timetable image or PDF and extract actual course/class entries.

Return each scheduled occurrence as a separate entry. If the same course appears on two days, keep both entries so the student can review them.

Do not include breaks, lunch periods, decorative headings, or teacher names as courses.
Transcribe only what is visible.
Never guess missing days, times, or locations; use an empty string when the value is missing or unclear.

Return ONLY valid JSON, with no Markdown fences or extra text, in exactly this shape:
{
  "entries": [
    {
      "courseName": "Database",
      "day": "Sunday",
      "startTime": "10:00",
      "endTime": "11:00",
      "location": "Room 12"
    }
  ]
}

Every entry must contain all five string fields: courseName, day, startTime, endTime, and location.
Use empty strings for unknown day/time/location.
If no courses are visible, return {"entries":[]}.

Return day as a weekday name and times in 24-hour HH:mm format when they are visible. Preserve empty strings for unknown values.

The reviewed course names and timetable occurrences will be saved to the student's Courses collection.
''';

      debugPrint(
        '[NEXORA AI] Timetable request: MIME=$mimeType, bytes=${fileBytes.length}',
      );

      final response = await scanModel.generateContent(
        <Content>[
          Content.multi(
            <Part>[
              const TextPart(prompt),
              InlineDataPart(mimeType, fileBytes),
            ],
          ),
        ],
      );

      final rawResponse = response.text?.trim();

      if (rawResponse == null || rawResponse.isEmpty) {
        throw const _TimetableScanException(
          'The AI did not return any timetable entries. Try a clearer image or PDF.',
        );
      }

      final cleanedJson = _extractJsonObject(rawResponse);
      final decoded = jsonDecode(cleanedJson);

      if (decoded is! Map<String, dynamic>) {
        throw const _TimetableScanException(
          'The timetable response was not in the expected format. Try again.',
        );
      }

      final rawEntries = decoded['entries'];

      if (rawEntries is! List) {
        throw const _TimetableScanException(
          'No course list was found in the AI response. Try again with a clearer file.',
        );
      }

      entries = <_TimetableEntry>[];

      for (final item in rawEntries) {
        if (item is! Map) continue;

        final name = (item['courseName'] ?? '').toString().trim();

        if (name.isEmpty) continue;

        entries.add(
          _TimetableEntry(
            courseName: name,
            day: (item['day'] ?? '').toString().trim(),
            startTime: (item['startTime'] ?? '').toString().trim(),
            endTime: (item['endTime'] ?? '').toString().trim(),
            location: (item['location'] ?? '').toString().trim(),
          ),
        );
      }
    } catch (error, stackTrace) {
      debugPrint('[NEXORA AI] Timetable scan failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _isScanning = false;

        _messages.add(
          _AiMessage(
            text: error is _TimetableScanException
                ? error.message
                : 'Gemini could not process this file request. Try a JPG or PNG under 12 MB. '
                    'If it happens again, send the [NEXORA AI] Timetable request and Timetable scan failed lines from the Debug Console.',
            isUser: false,
          ),
        );
      });

      _scrollToLatest();
      return;
    }

    if (!mounted) return;

    setState(() {
      _isScanning = false;

      _messages.add(
        _AiMessage(
          text: entries.isEmpty
              ? 'I couldn’t identify any course names in that file. Try a clearer image or PDF with the table headings visible.'
              : 'I found ${entries.length} timetable ${entries.length == 1 ? 'entry' : 'entries'}. Please review the names before adding courses. Repeated entries can represent the same course on different days.',
          isUser: false,
        ),
      );
    });

    _scrollToLatest();

    if (entries.isEmpty) return;

    final selectedEntries = await _reviewTimetableEntries(entries);

    if (!mounted || selectedEntries == null || selectedEntries.isEmpty) {
      return;
    }

    await _importCoursesFromEntries(selectedEntries);
  }

  Future<void> _openAttachmentMenu() async {
    if (_isSending || _isScanning) return;

    final selectedTool = await showModalBottomSheet<_AssistantTool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final colors = Theme.of(sheetContext).colorScheme;

        Widget sectionLabel(String title) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppText(
                title,
                style: Theme.of(sheetContext).textTheme.labelLarge?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          );
        }

        Widget toolTile({
          required IconData icon,
          required String title,
          required String subtitle,
          required _AssistantTool tool,
        }) {
          return ListTile(
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                icon,
                color: colors.onPrimaryContainer,
              ),
            ),
            title: AppText(
              title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: AppText(subtitle),
            onTap: () => Navigator.of(sheetContext).pop(tool),
          );
        }

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.78,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.attach_file_rounded,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 10),
                        AppText(
                          'Tools & attachments',
                          style: Theme.of(sheetContext)
                              .textTheme
                              .titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    ),
                  ),
                  sectionLabel('FILES'),
                  toolTile(
                    icon: Icons.add_photo_alternate_outlined,
                    title: 'Upload image or PDF',
                    subtitle: 'Camera, gallery, Downloads, or Files',
                    tool: _AssistantTool.uploadAttachment,
                  ),
                  toolTile(
                    icon: Icons.summarize_outlined,
                    title: 'Summarize a file',
                    subtitle: 'Summarize a PDF, text, Markdown, or CSV file',
                    tool: _AssistantTool.summarizeFile,
                  ),
                  if (!_isTeacher)
                    toolTile(
                      icon: Icons.document_scanner_rounded,
                      title: 'Scan my timetable',
                      subtitle: 'Read course names, days, times, and locations',
                      tool: _AssistantTool.scanTimetable,
                    ),
                  if (_isTeacher)
                    toolTile(
                      icon: Icons.bookmarks_outlined,
                      title: 'Question Bank',
                      subtitle: 'Open your saved quizzes and exams',
                      tool: _AssistantTool.questionBank,
                    ),
                  const Divider(height: 18),
                  sectionLabel('STUDY & TEACHING TOOLS'),
                  toolTile(
                    icon: Icons.quiz_outlined,
                    title: 'Create a quiz',
                    subtitle: _isTeacher
                        ? 'Generate questions and a separate answer key'
                        : 'Practice questions with answers and explanations',
                    tool: _AssistantTool.createQuiz,
                  ),
                  if (!_isTeacher)
                    toolTile(
                      icon: Icons.fact_check_outlined,
                      title: 'Take an interactive quiz',
                      subtitle: 'Answer one question at a time and get a score',
                      tool: _AssistantTool.interactiveQuiz,
                    ),
                  if (_isTeacher) ...[
                    toolTile(
                      icon: Icons.assignment_outlined,
                      title: 'Create exam questions',
                      subtitle: 'Question types, marks, and answer key',
                      tool: _AssistantTool.createExamQuestions,
                    ),
                    toolTile(
                      icon: Icons.menu_book_outlined,
                      title: 'Plan a lesson',
                      subtitle: 'Objectives, timing, and classroom activities',
                      tool: _AssistantTool.planLesson,
                    ),
                  ] else ...[
                    toolTile(
                      icon: Icons.lightbulb_outline_rounded,
                      title: 'Explain a topic',
                      subtitle: 'Step-by-step explanation with examples',
                      tool: _AssistantTool.explainTopic,
                    ),
                    toolTile(
                      icon: Icons.calendar_month_outlined,
                      title: 'Plan my study week',
                      subtitle: 'Build a realistic weekly study plan',
                      tool: _AssistantTool.studyPlan,
                    ),
                    toolTile(
                      icon: Icons.style_outlined,
                      title: 'Create flashcards',
                      subtitle:
                          'Turn a topic or notes into question-and-answer cards',
                      tool: _AssistantTool.flashcards,
                    ),
                    toolTile(
                      icon: Icons.timer_rounded,
                      title: 'Start Focus Time',
                      subtitle: 'Open your focus timer and break sessions',
                      tool: _AssistantTool.focusTime,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );

    if (!mounted || selectedTool == null) return;

    switch (selectedTool) {
      case _AssistantTool.uploadAttachment:
        await _chooseAndSendAttachment(summarizeOnly: false);
        break;

      case _AssistantTool.summarizeFile:
        await _chooseAndSendAttachment(summarizeOnly: true);
        break;

      case _AssistantTool.scanTimetable:
        await _chooseAndScanTimetable();
        break;

      case _AssistantTool.createQuiz:
        await _sendMessage(
          suggestion: _isTeacher
              ? 'Create a quiz for my class. Ask me for the subject, topic, grade level, and number of questions if missing. Include student-facing questions first and a separate answer key with explanations. Respect the difficulty level selected in Nexora.'
              : 'Create a practice quiz for me. Ask for the topic if I have not provided one, and include answers with short explanations after the questions.',
        );
        break;

      case _AssistantTool.createExamQuestions:
        await _sendMessage(
          suggestion:
              'Help me prepare exam questions for my class. Ask for the subject, topic, grade level, question count, question types, and marks if they are not clear. Respect the difficulty level selected in Nexora. Put the student-facing questions first and a separate answer key and marking scheme after them.',
        );
        break;

      case _AssistantTool.planLesson:
        await _sendMessage(
          suggestion:
              'Create a lesson plan with learning objectives, a timed lesson outline, classroom activities, and a short exit ticket. Ask me for the topic and grade level if needed.',
        );
        break;

      case _AssistantTool.explainTopic:
        await _sendMessage(
          suggestion:
              'Explain a difficult study topic in simple steps, include an example, and finish with a short check-your-understanding question.',
        );
        break;

      case _AssistantTool.studyPlan:
        await _buildAndSaveStudyPlan();
        break;

      case _AssistantTool.flashcards:
        await _sendMessage(
          suggestion:
              'Create useful study flashcards from the topic or notes I provide. Format each card as Question and Answer, and do not invent details from an unspecified syllabus.',
        );
        break;

      case _AssistantTool.interactiveQuiz:
        await _startInteractiveQuiz();
        break;

      case _AssistantTool.questionBank:
        await _openQuestionBank();
        break;

      case _AssistantTool.focusTime:
        await _openFocusTime();
        break;
    }
  }

  Future<_AttachmentSource?> _chooseAttachmentSource() async {
    final canUseCamera = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    return showModalBottomSheet<_AttachmentSource>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canUseCamera)
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const AppText('Take a photo'),
                onTap: () => Navigator.of(sheetContext).pop(
                  _AttachmentSource.camera,
                ),
              ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const AppText('Choose image from gallery'),
              onTap: () => Navigator.of(sheetContext).pop(
                _AttachmentSource.gallery,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open_rounded),
              title: const AppText('Browse files'),
              subtitle: const AppText(
                'Choose an image or PDF from Downloads or Files',
              ),
              onTap: () => Navigator.of(sheetContext).pop(
                _AttachmentSource.files,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseAndSendAttachment({
    required bool summarizeOnly,
  }) async {
    if (_isSending || _isScanning) return;

    if (!_supportsFirebaseAi) {
      _showMessage(
        'File analysis requires Firebase AI Logic on Android, iOS, or macOS.',
      );
      return;
    }

    late String fileName;
    late Uint8List bytes;

    String? textContent;
    late final String mimeType;

    try {
      if (summarizeOnly) {
        final result = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: <String>[
            'pdf',
            'txt',
            'md',
            'csv',
            'jpg',
            'jpeg',
            'png',
            'webp',
          ],
          allowMultiple: false,
          withData: true,
        );

        if (result == null || result.files.isEmpty || !mounted) {
          return;
        }

        final file = result.files.single;
        fileName = file.name;

        final selectedBytes = file.bytes;

        if (selectedBytes == null) {
          _showMessage(
            'Could not read this file. Select it again from Downloads.',
          );
          return;
        }

        bytes = selectedBytes;
      } else {
        final source = await _chooseAttachmentSource();

        if (source == null || !mounted) return;

        if (source == _AttachmentSource.files) {
          final result = await FilePicker.pickFiles(
            type: FileType.custom,
            allowedExtensions: <String>[
              'jpg',
              'jpeg',
              'png',
              'webp',
              'pdf',
            ],
            allowMultiple: false,
            withData: true,
          );

          if (result == null || result.files.isEmpty || !mounted) {
            return;
          }

          final file = result.files.single;
          fileName = file.name;

          final selectedBytes = file.bytes;

          if (selectedBytes == null) {
            _showMessage(
              'Could not read this file. Select it again from Downloads.',
            );
            return;
          }

          bytes = selectedBytes;
        } else {
          final image = await _imagePicker.pickImage(
            source: source == _AttachmentSource.camera
                ? ImageSource.camera
                : ImageSource.gallery,
            imageQuality: 85,
            maxWidth: 2200,
            maxHeight: 2200,
          );

          if (image == null || !mounted) return;

          fileName = image.name;
          bytes = await image.readAsBytes();
        }
      }
    } catch (error, stackTrace) {
      debugPrint('[NEXORA AI] Attachment selection failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          'Could not open the selected file. Try another image or PDF.',
        );
      }

      return;
    }

    if (!mounted) return;

    const maxFileBytes = 12 * 1024 * 1024;

    if (bytes.length > maxFileBytes) {
      _showMessage(
        'This file is larger than 12 MB. Choose a smaller file.',
      );
      return;
    }

    final lowerName = fileName.toLowerCase();

    final isText = lowerName.endsWith('.txt') ||
        lowerName.endsWith('.md') ||
        lowerName.endsWith('.csv');

    if (isText) {
      late final String decodedText;

      try {
        decodedText = utf8.decode(
          bytes,
          allowMalformed: true,
        );
      } catch (error) {
        debugPrint('[NEXORA AI] Could not decode text file: $error');

        _showMessage(
          'Could not read the text file. Try saving it as UTF-8, TXT, or CSV.',
        );

        return;
      }

      if (decodedText.trim().isEmpty) {
        _showMessage('This text file is empty. Choose another file.');
        return;
      }

      const maxTextCharacters = 40000;

      textContent = decodedText.length > maxTextCharacters
          ? '${decodedText.substring(0, maxTextCharacters)}\n\n'
              '[File text truncated to fit this request.]'
          : decodedText;

      mimeType = lowerName.endsWith('.csv')
          ? 'text/csv'
          : lowerName.endsWith('.md')
              ? 'text/markdown'
              : 'text/plain';
    } else {
      final detectedMimeType = _mimeTypeFor(fileName);

      if (detectedMimeType == null) {
        _showMessage(
          'Supported files: JPG, PNG, WebP, PDF, TXT, Markdown, and CSV.',
        );
        return;
      }

      mimeType = detectedMimeType;
    }

    final prompt = summarizeOnly
        ? 'Summarize the attached file clearly. Use a short overview, section headings, key ideas, important definitions, examples, and a concise list of takeaways. Do not invent information that is not in the file. If any text is unreadable, say so.'
        : 'Analyze the attached file and help me understand it. If it contains study notes, explain the key concepts and provide a useful summary. If it contains questions, solve or explain them step by step. If it contains a timetable, identify the visible subjects, days, times, and locations but do not save anything automatically. State clearly if any part is unreadable.';

    final visibleMessage = summarizeOnly
        ? '📎 $fileName\nPlease summarize this file.'
        : '📎 $fileName\nPlease analyze this attachment.';

    final Content requestContent;

    if (textContent != null) {
      requestContent = Content.text(
        '$prompt\n\nFile name: $fileName\n\nFile contents:\n$textContent',
      );
    } else {
      requestContent = Content.multi(
        <Part>[
          TextPart('$prompt\n\nFile name: $fileName'),
          InlineDataPart(mimeType, bytes),
        ],
      );
    }

    await _streamAttachmentRequest(
      visibleUserMessage: visibleMessage,
      content: requestContent,
    );
  }

  Future<void> _streamAttachmentRequest({
    required String visibleUserMessage,
    required Content content,
  }) async {
    if (_isSending || _isScanning) return;

    final requestGeneration = ++_chatRequestGeneration;

    setState(() {
      _messages.add(
        _AiMessage(
          text: visibleUserMessage,
          isUser: true,
        ),
      );

      _isSending = true;
      _streamingAnswer = '';
    });

    _scrollToLatest();

    StreamIterator<GenerateContentResponse>? iterator;

    try {
      _chat ??= _createChatModel().startChat();

      _historyBeforeActiveRequest = _chat!.history.toList(growable: false);

      iterator = StreamIterator<GenerateContentResponse>(
        _chat!.sendMessageStream(content),
      );

      _activeResponseIterator = iterator;

      while (await iterator.moveNext()) {
        if (!mounted || requestGeneration != _chatRequestGeneration) {
          return;
        }

        final chunkText = iterator.current.text;

        if (chunkText == null || chunkText.isEmpty) continue;

        setState(() {
          _streamingAnswer += chunkText;
        });

        _scrollToLatest();
      }

      if (!mounted || requestGeneration != _chatRequestGeneration) {
        return;
      }

      final answer = _streamingAnswer.trim();

      setState(() {
        _messages.add(
          _AiMessage(
            text: answer.isEmpty
                ? 'I could not read this file content. Try another supported file.'
                : answer,
            isUser: false,
          ),
        );

        _streamingAnswer = '';
      });

      _scrollToLatest();
    } catch (error, stackTrace) {
      if (requestGeneration != _chatRequestGeneration) return;

      debugPrint('[NEXORA AI] File request failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      final partialAnswer = _streamingAnswer.trim();

      setState(() {
        _messages.add(
          _AiMessage(
            text: partialAnswer.isNotEmpty
                ? '$partialAnswer\n\nThe file response ended early because of an error.'
                : 'Could not analyze this file. Check the file type, internet connection, Firebase AI Logic, and App Check settings.',
            isUser: false,
          ),
        );

        _streamingAnswer = '';
      });

      _scrollToLatest();
    } finally {
      if (iterator != null && identical(_activeResponseIterator, iterator)) {
        _activeResponseIterator = null;

        try {
          await iterator.cancel();
        } catch (_) {
          // The stream may already be completed or canceled.
        }
      }

      if (requestGeneration == _chatRequestGeneration) {
        _historyBeforeActiveRequest = null;

        if (mounted) {
          setState(() {
            _isSending = false;
          });
        }
      }
    }
  }

  Future<_TimetableSource?> _chooseTimetableSource() async {
    final canUseCamera = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    return showModalBottomSheet<_TimetableSource>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (canUseCamera)
                  ListTile(
                    leading: const Icon(Icons.photo_camera_outlined),
                    title: const AppText('Take a photo'),
                    onTap: () => Navigator.of(sheetContext).pop(
                      _TimetableSource.camera,
                    ),
                  ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const AppText('Choose from gallery'),
                  subtitle: const AppText(
                    'Photos already visible in your gallery',
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(
                    _TimetableSource.gallery,
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.folder_open_rounded),
                  title: const AppText('Browse files'),
                  subtitle: const AppText(
                    'Choose an image or PDF from Downloads or Files',
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(
                    _TimetableSource.files,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String? _mimeTypeFor(String fileName) {
    final lowerName = fileName.toLowerCase();

    if (lowerName.endsWith('.jpg') || lowerName.endsWith('.jpeg')) {
      return 'image/jpeg';
    }

    if (lowerName.endsWith('.png')) return 'image/png';
    if (lowerName.endsWith('.webp')) return 'image/webp';
    if (lowerName.endsWith('.pdf')) return 'application/pdf';
    if (lowerName.endsWith('.txt')) return 'text/plain';
    if (lowerName.endsWith('.md')) return 'text/markdown';
    if (lowerName.endsWith('.csv')) return 'text/csv';

    return null;
  }

  String _extractJsonObject(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');

    if (start < 0 || end <= start) {
      throw const _TimetableScanException(
        'The AI response did not contain a valid JSON object. Please scan again.',
      );
    }

    return raw.substring(start, end + 1);
  }

  Future<List<_TimetableEntry>?> _reviewTimetableEntries(
    List<_TimetableEntry> entries,
  ) async {
    final editableEntries = entries.map((entry) => entry.copy()).toList();

    return showDialog<List<_TimetableEntry>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final hasSelected = editableEntries.any(
              (entry) => entry.selected && entry.courseName.trim().isNotEmpty,
            );
            final screenSize = MediaQuery.sizeOf(context);
            final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
            final dialogHeight = (screenSize.height - keyboardInset - 200)
                .clamp(80, 420)
                .toDouble();
            final dialogWidth =
                (screenSize.width - 96).clamp(220, 560).toDouble();

            return AlertDialog(
              scrollable: true,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              title: const AppText('Review detected courses'),
              content: SizedBox(
                width: dialogWidth,
                height: dialogHeight,
                child: Column(
                  children: [
                    const AppText(
                      'Review the course names and meeting details. Selected days and times will be saved to your weekly timetable.',
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: editableEntries.isEmpty
                          ? const Center(
                              child: AppText('No entries left to review.'),
                            )
                          : ListView.builder(
                              itemCount: editableEntries.length,
                              itemBuilder: (context, index) {
                                final entry = editableEntries[index];

                                final detailParts = <String>[
                                  if (entry.day.isNotEmpty) entry.day,
                                  if (_timeLabel(entry).isNotEmpty)
                                    _timeLabel(entry),
                                  if (entry.location.isNotEmpty) entry.location,
                                ];

                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Checkbox(
                                              value: entry.selected,
                                              onChanged: (value) {
                                                setDialogState(() {
                                                  entry.selected =
                                                      value ?? false;
                                                });
                                              },
                                            ),
                                            Expanded(
                                              child: TextFormField(
                                                key: ObjectKey(entry),
                                                initialValue: entry.courseName,
                                                textCapitalization:
                                                    TextCapitalization.words,
                                                decoration: InputDecoration(
                                                  labelText: localizeUiText(
                                                      'Course name'),
                                                  isDense: true,
                                                ),
                                                onChanged: (value) {
                                                  entry.courseName = value;
                                                },
                                              ),
                                            ),
                                            IconButton(
                                              tooltip:
                                                  localizeUiText('Remove row'),
                                              onPressed: () {
                                                setDialogState(() {
                                                  editableEntries
                                                      .removeAt(index);
                                                });
                                              },
                                              icon: const Icon(
                                                Icons.close_rounded,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (detailParts.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsetsDirectional
                                                .fromSTEB(
                                              48,
                                              4,
                                              4,
                                              4,
                                            ),
                                            child: Align(
                                              alignment: AlignmentDirectional
                                                  .centerStart,
                                              child: AppText(
                                                detailParts.join(' • '),
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const AppText('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: hasSelected
                      ? () => Navigator.of(dialogContext).pop(
                            editableEntries
                                .where(
                                  (entry) =>
                                      entry.selected &&
                                      entry.courseName.trim().isNotEmpty,
                                )
                                .toList(growable: false),
                          )
                      : null,
                  icon: const Icon(Icons.playlist_add_check_rounded),
                  label: const AppText('Add selected courses and sessions'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _timeLabel(_TimetableEntry entry) {
    if (entry.startTime.isNotEmpty && entry.endTime.isNotEmpty) {
      return '${entry.startTime} – ${entry.endTime}';
    }

    if (entry.startTime.isNotEmpty) return entry.startTime;
    if (entry.endTime.isNotEmpty) return entry.endTime;

    return '';
  }

  Future<void> _importCoursesFromEntries(
    List<_TimetableEntry> entries,
  ) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage('Please sign in again before adding courses.');
      return;
    }

    final collection = RoleDataPaths.coursesCollection(
      userId: user.uid,
      role: widget.userType,
    );

    try {
      final currentCourses = await collection.get();
      final existingByName =
          <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
      for (final document in currentCourses.docs) {
        final key = _normaliseName((document.data()['name'] ?? '').toString());
        if (key.isNotEmpty) existingByName[key] = document;
      }

      final newReferencesByName =
          <String, DocumentReference<Map<String, dynamic>>>{};
      final namesToAdd = <String, String>{};
      final scheduleByName = <String, List<Map<String, dynamic>>>{};
      final changedSchedules = <String>{};
      var savedSessions = 0;
      var skippedScheduleEntries = 0;

      for (final entry in entries) {
        final name = entry.courseName.trim().replaceAll(RegExp(r'\s+'), ' ');
        if (name.isEmpty) continue;
        final key = _normaliseName(name);
        final existing = existingByName[key];
        final reference = existing?.reference ??
            newReferencesByName.putIfAbsent(key, () => collection.doc());
        final currentSchedule = scheduleByName.putIfAbsent(key, () {
          final stored = existing?.data()['timetableEntries'];
          if (stored is List) {
            return stored
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList();
          }
          return <Map<String, dynamic>>[];
        });

        if (existing == null) namesToAdd[key] = name;

        final weekday = StudentCourseSession.parseWeekday(entry.day);
        final startMinutes = StudentCourseSession.parseTime(entry.startTime);
        final endMinutes = entry.endTime.trim().isEmpty
            ? null
            : StudentCourseSession.parseTime(entry.endTime);
        if (weekday == null ||
            startMinutes == null ||
            (entry.endTime.trim().isNotEmpty &&
                (endMinutes == null || endMinutes <= startMinutes))) {
          skippedScheduleEntries++;
          continue;
        }

        final scheduleEntry = <String, dynamic>{
          'weekday': weekday,
          'startMinutes': startMinutes,
          if (endMinutes != null) 'endMinutes': endMinutes,
          'location': entry.location.trim(),
        };
        final matchingIndex = currentSchedule.indexWhere((saved) =>
            saved['weekday'] == weekday &&
            saved['startMinutes'] == startMinutes &&
            saved['endMinutes'] == endMinutes);
        if (matchingIndex >= 0 &&
            (currentSchedule[matchingIndex]['location'] ?? '')
                    .toString()
                    .trim()
                    .toLowerCase() ==
                entry.location.trim().toLowerCase()) {
          skippedScheduleEntries++;
          continue;
        }

        if (matchingIndex >= 0) {
          currentSchedule[matchingIndex] = scheduleEntry;
        } else {
          currentSchedule.add(scheduleEntry);
        }
        changedSchedules.add(key);
        savedSessions++;
        // Keep the reference in the map even when this course already exists.
        newReferencesByName.putIfAbsent(key, () => reference);
      }

      final batch = FirebaseFirestore.instance.batch();
      for (final entry in namesToAdd.entries) {
        final reference = newReferencesByName[entry.key]!;
        batch.set(reference, <String, dynamic>{
          'name': entry.value,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          if (scheduleByName[entry.key]!.isNotEmpty)
            'timetableEntries': scheduleByName[entry.key],
        });
      }
      for (final key in changedSchedules) {
        if (namesToAdd.containsKey(key)) continue;
        batch.update(existingByName[key]!.reference, {
          'timetableEntries': scheduleByName[key],
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      if (namesToAdd.isNotEmpty || changedSchedules.isNotEmpty) {
        await batch.commit();
      }

      if (!mounted) return;

      final savedCourses = namesToAdd.length;
      final message = savedCourses == 0 && savedSessions == 0
          ? 'No new courses or timetable sessions were added. The selected courses or meeting times already exist or could not be read.'
          : 'Added $savedCourses ${savedCourses == 1 ? 'course' : 'courses'} and saved $savedSessions ${savedSessions == 1 ? 'weekly class session' : 'weekly class sessions'} to your timetable.'
              '${skippedScheduleEntries > 0 ? ' Skipped $skippedScheduleEntries duplicate or unreadable ${skippedScheduleEntries == 1 ? 'schedule entry' : 'schedule entries'}.' : ''}';

      _appendAssistantMessage(message);

      _showMessage(
        savedCourses == 0 && savedSessions == 0
            ? 'No new timetable information to add.'
            : 'Courses and timetable saved successfully.',
      );
    } catch (error, stackTrace) {
      debugPrint('[NEXORA AI] Course import failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      _appendAssistantMessage(
        'I read the timetable, but could not save the courses. Check your connection and Firestore access, then try again.',
      );
    }
  }

  String _normaliseName(String value) {
    return value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: AppText(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  colors.primaryContainer,
                  colors.secondaryContainer,
                ],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: colors.surface.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 27,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        _isTeacher
                            ? 'Nexora Teaching Assistant'
                            : 'Nexora AI Assistant',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: colors.onPrimaryContainer,
                                ),
                      ),
                      const SizedBox(height: 3),
                      AppText(
                        _isTeacher
                            ? 'Create assessments, review files, and plan lessons with Gemini'
                            : 'Chat, upload study files, and scan your timetable',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onPrimaryContainer,
                            ),
                      ),
                    ],
                  ),
                ),
                if (_isTeacher)
                  IconButton(
                    tooltip: localizeUiText('Open Question Bank'),
                    onPressed: _openQuestionBank,
                    icon: const Icon(Icons.bookmarks_outlined),
                    color: colors.onPrimaryContainer,
                  ),
              ],
            ),
          ),
        ),
        if (_isTeacher) _buildDifficultySelector(context),
        if (!_supportsFirebaseAi)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.errorContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: AppText(
                'Firebase AI Logic is supported here on Android, iOS, and macOS. '
                'The native Windows build cannot run this AI plugin. Open Nexora on a supported target to test chat and timetable scanning.',
                style: TextStyle(
                  color: colors.onErrorContainer,
                ),
              ),
            ),
          ),
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            itemCount: _messages.length + (_isSending ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= _messages.length) {
                if (_streamingAnswer.isEmpty) {
                  return _thinkingBubble(context);
                }

                return _streamingBubble(
                  context,
                  _streamingAnswer,
                );
              }

              return _messageBubble(
                context,
                _messages[index],
                index,
              );
            },
          ),
        ),
        if (_messages.length == 1 && _supportsFirebaseAi)
          _buildSuggestions(context),
        if (_isSpeaking)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.tonalIcon(
                onPressed: _stopSpeaking,
                icon: const Icon(Icons.stop_rounded),
                label: const AppText('Stop reading'),
                style: FilledButton.styleFrom(
                  foregroundColor: colors.error,
                ),
              ),
            ),
          ),
        _buildComposer(context),
      ],
    );
  }

  Widget _streamingBubble(
    BuildContext context,
    String text,
  ) {
    final colors = Theme.of(context).colorScheme;

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: _messageMaxWidth(context),
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest,
            borderRadius: const BorderRadiusDirectional.only(
              topStart: Radius.circular(18),
              topEnd: Radius.circular(18),
              bottomStart: Radius.circular(5),
              bottomEnd: Radius.circular(18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(
                text,
                style: TextStyle(
                  height: 1.4,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                    ),
                  ),
                  SizedBox(width: 8),
                  AppText('Generating…'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thinkingBubble(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
              ),
            ),
            SizedBox(width: 10),
            AppText('Thinking...'),
          ],
        ),
      ),
    );
  }

  Widget _messageBubble(
    BuildContext context,
    _AiMessage message,
    int messageIndex,
  ) {
    final colors = Theme.of(context).colorScheme;
    final isUser = message.isUser;

    final isThisMessageSpeaking =
        _isSpeaking && _speakingMessageIndex == messageIndex;

    return Align(
      alignment: isUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: _messageMaxWidth(context),
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: isUser ? colors.primary : colors.surfaceContainerHighest,
            borderRadius: BorderRadiusDirectional.only(
              topStart: const Radius.circular(18),
              topEnd: const Radius.circular(18),
              bottomStart: Radius.circular(isUser ? 18 : 5),
              bottomEnd: Radius.circular(isUser ? 5 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(
                message.text,
                style: TextStyle(
                  height: 1.4,
                  color: isUser ? colors.onPrimary : colors.onSurface,
                ),
              ),
              if (!isUser && message.canContinue) ...[
                const SizedBox(height: 6),
                AppText(
                  'Response stopped. Continue from this point when ready.',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _isSending
                        ? null
                        : () => _continueStoppedResponse(messageIndex),
                    icon: const Icon(
                      Icons.play_arrow_rounded,
                      size: 18,
                    ),
                    label: const AppText('Continue response'),
                  ),
                ),
              ],
              if (!isUser &&
                  _isTeacher &&
                  _looksLikeSavedQuiz(message.text)) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => _saveQuizToQuestionBank(messageIndex),
                    icon: const Icon(
                      Icons.bookmark_add_outlined,
                      size: 18,
                    ),
                    label: const AppText('Save to Question Bank'),
                  ),
                ),
              ],
              if (!isUser) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: isThisMessageSpeaking
                        ? _stopSpeaking
                        : () => _speakMessage(
                              message.text,
                              messageIndex,
                            ),
                    style: TextButton.styleFrom(
                      foregroundColor:
                          isThisMessageSpeaking ? colors.error : colors.primary,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      isThisMessageSpeaking
                          ? Icons.stop_circle_outlined
                          : Icons.volume_up_rounded,
                      size: 18,
                    ),
                    label: AppText(
                      isThisMessageSpeaking ? 'Stop reading' : 'Read aloud',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSuggestions(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: _isTeacher
            ? <Widget>[
                ActionChip(
                  avatar: const Icon(
                    Icons.quiz_outlined,
                    size: 18,
                  ),
                  label: const AppText('Create a quiz'),
                  onPressed: _isSending || _isScanning
                      ? null
                      : () => _sendMessage(
                            suggestion:
                                'Help me create a classroom quiz for my students. If the subject, topic, grade level, or question count is missing, ask me for it. Use the difficulty level selected in the Nexora difficulty control. Include student-facing questions separately from the answer key, with brief explanations.',
                          ),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.assignment_outlined,
                    size: 18,
                  ),
                  label: const AppText('Create exam questions'),
                  onPressed: _isSending || _isScanning
                      ? null
                      : () => _sendMessage(
                            suggestion:
                                'Help me prepare exam questions for my class. Ask me for the subject, topic, grade level, number of questions, question types, and marks if they are not clear. Use the difficulty level selected in the Nexora difficulty control. Include a separate answer key and marking scheme.',
                          ),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.menu_book_outlined,
                    size: 18,
                  ),
                  label: const AppText('Plan a lesson'),
                  onPressed: _isSending || _isScanning
                      ? null
                      : () => _sendMessage(
                            suggestion:
                                'Help me design a lesson plan with learning objectives, a timed lesson outline, classroom activities, and a short exit ticket. Ask for the topic and grade level if needed.',
                          ),
                ),
              ]
            : <Widget>[
                ActionChip(
                  avatar: const Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 18,
                  ),
                  label: const AppText('Explain a topic'),
                  onPressed: _isSending || _isScanning
                      ? null
                      : () => _sendMessage(
                            suggestion:
                                'Explain a difficult study topic in simple steps and give an example.',
                          ),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.quiz_outlined,
                    size: 18,
                  ),
                  label: const AppText('Create a quiz'),
                  onPressed: _isSending || _isScanning
                      ? null
                      : () => _sendMessage(
                            suggestion:
                                'Create a short 5-question practice quiz. Include the answer key after the questions.',
                          ),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.calendar_month_outlined,
                    size: 18,
                  ),
                  label: const AppText('Plan my study week'),
                  onPressed:
                      _isSending || _isScanning ? null : _buildAndSaveStudyPlan,
                ),
              ],
      ),
    );
  }

  Widget _buildComposer(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 380 ||
        MediaQuery.textScalerOf(context).scale(1) > 1.15;

    final disabled = !_supportsFirebaseAi || _isSending || _isScanning;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: colors.outlineVariant),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton.filledTonal(
            tooltip: localizeUiText('Attach files and tools'),
            onPressed: disabled ? null : _openAttachmentMenu,
            icon: const Icon(Icons.attach_file_rounded),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: _messageController,
              enabled: _supportsFirebaseAi && !_isSending && !_isScanning,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
              decoration: InputDecoration(
                hintText: localizeUiText('Ask Nexora AI...'),
                filled: true,
                fillColor:
                    colors.surfaceContainerHighest.withValues(alpha: 0.55),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (_isSending)
            compact
                ? IconButton.filledTonal(
                    tooltip: localizeUiText('Stop generating'),
                    onPressed: _stopGenerating,
                    style: IconButton.styleFrom(
                      backgroundColor: colors.errorContainer,
                      foregroundColor: colors.onErrorContainer,
                    ),
                    icon: const Icon(Icons.stop_rounded),
                  )
                : FilledButton.tonalIcon(
                    onPressed: _stopGenerating,
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.errorContainer,
                      foregroundColor: colors.onErrorContainer,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                    ),
                    icon: const Icon(
                      Icons.stop_rounded,
                      size: 19,
                    ),
                    label: const AppText('Stop'),
                  )
          else
            IconButton.filled(
              tooltip: localizeUiText('Send message'),
              onPressed: disabled ? null : () => _sendMessage(),
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
        ],
      ),
    );
  }

  double _messageMaxWidth(BuildContext context) =>
      (MediaQuery.sizeOf(context).width * 0.84).clamp(0, 760).toDouble();
}

enum _TimetableSource {
  camera,
  gallery,
  files,
}

enum _AttachmentSource {
  camera,
  gallery,
  files,
}

enum _AssistantTool {
  uploadAttachment,
  summarizeFile,
  scanTimetable,
  createQuiz,
  createExamQuestions,
  planLesson,
  explainTopic,
  studyPlan,
  flashcards,
  interactiveQuiz,
  questionBank,
  focusTime,
}

class _AiMessage {
  const _AiMessage({
    required this.text,
    required this.isUser,
    this.canContinue = false,
  });

  final String text;
  final bool isUser;
  final bool canContinue;
}

class _StudyPlanRequest {
  const _StudyPlanRequest({
    required this.topics,
    required this.deadlines,
    required this.days,
    required this.hoursPerDay,
    required this.startDate,
    required this.preferredTime,
  });

  final String topics;
  final String deadlines;
  final int days;
  final int hoursPerDay;
  final DateTime startDate;
  final TimeOfDay preferredTime;
}

class _ProposedStudySession {
  _ProposedStudySession({
    required this.title,
    required this.startsAt,
    required this.minutes,
    required this.courseName,
    required this.notes,
    required this.priority,
    this.selected = true,
  });

  String title;
  final DateTime startsAt;
  final int minutes;
  final String courseName;
  final String notes;
  final String priority;
  bool selected;

  _ProposedStudySession copy() {
    return _ProposedStudySession(
      title: title,
      startsAt: startsAt,
      minutes: minutes,
      courseName: courseName,
      notes: notes,
      priority: priority,
      selected: selected,
    );
  }
}

class _InteractiveQuizRequest {
  const _InteractiveQuizRequest({
    required this.topic,
    required this.questionCount,
  });

  final String topic;
  final int questionCount;
}

class _TimetableEntry {
  _TimetableEntry({
    required this.courseName,
    this.day = '',
    this.startTime = '',
    this.endTime = '',
    this.location = '',
    this.selected = true,
  });

  String courseName;
  final String day;
  final String startTime;
  final String endTime;
  final String location;
  bool selected;

  _TimetableEntry copy() {
    return _TimetableEntry(
      courseName: courseName,
      day: day,
      startTime: startTime,
      endTime: endTime,
      location: location,
      selected: selected,
    );
  }
}

class _TimetableScanException implements Exception {
  const _TimetableScanException(this.message);

  final String message;

  @override
  String toString() => message;
}
