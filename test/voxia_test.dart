import 'package:flutter_test/flutter_test.dart';
import 'package:voxia/voxia.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QuestionnaireOrchestrator', () {
    test('collects responses and saves them through the repository', () async {
      final repository = _InMemoryResponseRepository();
      final voiceInteractor = _FakeVoiceInteractor(
        responses: <String, String>{
          'q1': 'Sample answer 1',
          'q2': 'Sample answer 2',
        },
      );

      final orchestrator = QuestionnaireOrchestrator(
        voiceInteractor: voiceInteractor,
        repository: repository,
        now: () => DateTime(2024, 05, 12, 10),
      );

      final questionnaire = Questionnaire(
        id: 'quest-1',
        title: 'Basic Survey',
        questions: const <Question>[
          Question(id: 'q1', prompt: 'How are you?'),
          Question(id: 'q2', prompt: 'What is your favourite color?'),
        ],
      );

      final result = await orchestrator.run(
        questionnaire: questionnaire,
        systemPrompt: 'Be concise.',
        sessionId: 'session-123',
      );

      expect(result.isSuccess, isTrue);

      final success = result as AsyncSuccess<QuestionnaireSessionResult>;
      expect(success.data.responses.length, 2);
      expect(repository.savedResponses['session-123']?.length, 2);
      expect(
        repository.savedResponses['session-123']?.first.response,
        'Sample answer 1',
      );
      expect(voiceInteractor.openedSessions.contains('session-123'), isTrue);
      expect(voiceInteractor.closedSessions.contains('session-123'), isTrue);
    });
  });
}

class _InMemoryResponseRepository implements ResponseRepository {
  final Map<String, List<ResponseRecord>> savedResponses = <String, List<ResponseRecord>>{};

  @override
  Future<void> init() async {}

  @override
  Future<void> saveResponse({
    required String sessionId,
    required ResponseRecord record,
  }) async {
    final list = savedResponses.putIfAbsent(sessionId, () => <ResponseRecord>[]);
    list.add(record);
  }

  @override
  Future<List<ResponseRecord>> loadResponses(String sessionId) async =>
      savedResponses[sessionId] ?? <ResponseRecord>[];

  @override
  Future<void> clearSession(String sessionId) async {
    savedResponses.remove(sessionId);
  }
}

class _FakeVoiceInteractor implements VoiceInteractor {
  _FakeVoiceInteractor({required this.responses});

  final Map<String, String> responses;
  final Set<String> openedSessions = <String>{};
  final Set<String> closedSessions = <String>{};

  @override
  Future<void> openSession({required String sessionId, String? systemPrompt}) async {
    openedSessions.add(sessionId);
  }

  @override
  Future<ResponseRecord> conductTurn({
    required String sessionId,
    required Question question,
  }) async {
    final answer = responses[question.id] ?? '';
    return ResponseRecord(
      questionId: question.id,
      response: answer,
      recordedAt: DateTime(2024, 05, 12, 10),
    );
  }

  @override
  Future<void> closeSession({required String sessionId}) async {
    closedSessions.add(sessionId);
  }
}
