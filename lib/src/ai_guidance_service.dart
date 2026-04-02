import 'dart:async';

import 'models.dart';

class AiGuidanceReply {
  const AiGuidanceReply({
    required this.title,
    required this.body,
    required this.nextSteps,
  });

  final String title;
  final String body;
  final List<String> nextSteps;
}

class AiGuidanceService {
  const AiGuidanceService();

  Future<AiGuidanceReply> generateReply({
    required String question,
    required UserProfile profile,
    required TestProgress testProgress,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    final normalized = question.toLowerCase();

    if (normalized.contains('first') || normalized.contains('start')) {
      return AiGuidanceReply(
        title: 'Start with the foundation',
        body:
            'Focus on the three things that unlock the rest of your admission plan: finish your profile, shortlist universities that fit your budget and goals, and create your first deadline list.',
        nextSteps: [
          profile.fullName.isEmpty
              ? 'Complete your profile details so the app can personalize advice.'
              : 'Review your profile and make sure your goals are current.',
          profile.targetCountry.isEmpty
              ? 'Choose a target country and degree level.'
              : 'Save 3 to 5 universities in ${profile.targetCountry}.',
          'Add the next important deadline so your plan has a real timeline.',
        ],
      );
    }

    if (normalized.contains('ielts') ||
        normalized.contains('toefl') ||
        normalized.contains('duolingo') ||
        normalized.contains('english')) {
      final scoreLabel = testProgress.score.trim().isEmpty
          ? 'No score saved yet'
          : '${testProgress.examType} ${testProgress.score.trim()}';
      return AiGuidanceReply(
        title: 'Check the language requirement early',
        body:
            'Many universities accept IELTS, TOEFL, or Duolingo, but the exact requirement depends on the country, program, and whether you studied in English before. Your current record is: $scoreLabel.',
        nextSteps: [
          'Open University Match and compare language requirements on saved options.',
          testProgress.status == TestStatus.notTaken
              ? 'Plan a test date now so it does not delay your application.'
              : 'Verify whether your current score meets each university requirement.',
          'Always confirm the exact score rules on the official university admissions page.',
        ],
      );
    }

    if (normalized.contains('document')) {
      return const AiGuidanceReply(
        title: 'Typical admission documents',
        body:
            'Most international applications ask for a passport copy, transcript, diploma or certificate, English test results, motivation letter, recommendation letter, and sometimes a CV or portfolio.',
        nextSteps: [
          'Start with passport, transcript, and language proof first.',
          'Use the Documents page to track what is missing, uploaded, or completed.',
          'Check each university page for extras like portfolios, notarization, or translations.',
        ],
      );
    }

    if (normalized.contains('motivation') || normalized.contains('essay')) {
      return AiGuidanceReply(
        title: 'Build a focused motivation letter',
        body:
            'A strong motivation letter explains why this program fits your goals, what evidence from your academics or activities supports that fit, and what you want to do after graduation.',
        nextSteps: [
          'Write one paragraph for your motivation, one for your preparation, and one for why this university fits.',
          'Keep examples specific: projects, competitions, leadership, volunteering, or coursework.',
          'After drafting, compare it with the exact prompt on the university website and revise for fit.',
        ],
      );
    }

    return AiGuidanceReply(
      title: 'Focused guidance',
      body:
          'AdmitPath can help you think through the next step, but official university pages should always be your final source for requirements, deadlines, and document rules.',
      nextSteps: [
        'Ask about deadlines, tests, documents, or essays for a more targeted answer.',
        profile.targetCountry.isEmpty
            ? 'Add your target country to improve future guidance.'
            : 'Review your saved universities and choose one to prioritize.',
        'Use the roadmap after each answer so guidance turns into action.',
      ],
    );
  }
}
