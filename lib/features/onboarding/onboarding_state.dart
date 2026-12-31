import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/orva_repository.dart';
import '../../core/domain/onboarding.dart';

/// Resolves whether the app must show onboarding, only the terms gate, or the
/// main shell. Terms acceptance is the hard gate before using the app.
final onboardingGateProvider = FutureProvider<OnboardingGate>((ref) async {
  return ref.watch(repositoryProvider).getOnboardingGate();
});
