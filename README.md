## VoxIA – Voice-first questionnaires powered by Gemini Live

Voxia helps you run voice-to-voice questionnaires powered by Gemini Live. It
encapsulates the session orchestration, local persistence of answers, and the
integration glue you need to stream audio to and from the Gemini Live API while
keeping the codebase scalable and testable.

## Highlights

- Clean architecture split across application, domain, and infrastructure
	layers.
- `QuestionnaireOrchestrator` handles session lifecycle (start, per-question
	turns, end) and works with any `VoiceInteractor` implementation.
- `GeminiLiveVoiceInteractor` bridges the orchestrator with a streaming
	`GeminiLiveClient` so questions are spoken aloud and answers captured from the
	microphone.
- `SharedPreferencesResponseRepository` stores answers locally per session.
- `GeminiLiveWebSocketClient` gives you a ready-to-use WebSocket adapter for the
	Gemini Live streaming endpoint (October 2024 schema).

## Installation

Add VoxIA to your `pubspec.yaml`:

```yaml
dependencies:
	voxia:
		git:
			url: https://github.com/your-org/voxia.git
```

Provide your Gemini API key via runtime configuration (for example with dotenv
or your app's secure storage).

## Quick start

```dart
import 'dart:async';
import 'dart:typed_data';

import 'package:voxia/voxia.dart';

class MicrophoneRecorder {
	Future<Stream<Uint8List>> start(Question question) async {
		// Replace with the audio recorder of your choice.
		throw UnimplementedError();
	}
}

final recorder = MicrophoneRecorder();
final responseRepository = SharedPreferencesResponseRepository();
final liveClient = GeminiLiveWebSocketClient(apiKey: '<GEMINI_API_KEY>');

Future<void> runQuestionnaire() async {
	final voiceInteractor = GeminiLiveVoiceInteractor(
		client: liveClient,
		audioStreamFactory: (question) => recorder.start(question),
		audioOutputHandler: (audioBytes) async {
			// Push chunks to your audio player widget/service.
		},
	);

	final orchestrator = QuestionnaireOrchestrator(
		voiceInteractor: voiceInteractor,
		repository: responseRepository,
	);

	final questionnaire = Questionnaire(
		id: 'onboarding',
		title: 'Onboarding survey',
		questions: const [
			Question(id: 'name', prompt: '¿Cómo te llamas?'),
			Question(id: 'mood', prompt: '¿Cómo te sientes hoy?'),
		],
	);

	final result = await orchestrator.run(
		questionnaire: questionnaire,
		systemPrompt: 'Eres un asistente amable que conversa en español latino.',
	);

	result.when(
		success: (session) {
			// Session responses are persisted; you still get them in-memory:
			for (final response in session.responses) {
				print('${response.questionId}: ${response.response}');
			}
		},
		failure: (error, stackTrace) {
			// Surface errors to the UI / crash reporting.
			print('Session failed: $error');
		},
	);
}
```

## Architecture overview

- **Domain** – Pure entities (`Question`, `Questionnaire`, `ResponseRecord`) and
	repository contracts.
- **Application** – The `QuestionnaireOrchestrator` coordinates a session via a
	`VoiceInteractor` and a `ResponseRepository`.
- **Infrastructure** – Gemini Live adapters (`GeminiLiveClient`,
	`GeminiLiveVoiceInteractor`, `GeminiLiveWebSocketClient`) and local storage
	(`SharedPreferencesResponseRepository`).

Swap any piece (e.g. a different persistence strategy or a mock interactor) for
unit testing or platform-specific integrations.

## Gemini Live integration tips

1. Capture microphone audio at 16 kHz mono PCM to match the default WebSocket
	 payload (`audio/pcm;rate=16000`).
2. Send audio chunks as soon as they are available to keep latency low.
3. Play `GeminiLiveAudioEvent` frames immediately for uninterrupted speech.
4. Refresh your API key securely; do not bundle it in the app binary.

## Testing

```sh
flutter test
```

The provided unit test demonstrates how to exercise the orchestrator with fake
adapters. For end-to-end tests, mock the `GeminiLiveClient` to avoid network
calls while keeping the audio pipelines intact.
