import 'package:meta/meta.dart';

import 'question.dart';

/// Aggregates the questions that define a questionnaire flow.
@immutable
class Questionnaire {
  const Questionnaire({
    required this.id,
    required this.title,
    required this.questions,
    this.description,
  }) : assert(questions.length > 0, 'A questionnaire must contain questions.');

  final String id;
  final String title;
  final String? description;
  final List<Question> questions;
}
