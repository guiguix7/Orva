/// Version of the Terms of Use and Privacy Policy accepted by the user.
///
/// Increment this only when a material change requires a new explicit
/// acceptance. The accepted version is stored locally in `settings`.
const String orvaTermsVersion = '1.0';
const String orvaTermsUpdatedAt = '31/12/2026';

const String termsAcceptedSettingKey = 'terms_accepted_version';
const String onboardingCompletedSettingKey = 'onboarding_completed';

enum OnboardingAccess { onboarding, termsOnly, ready }

class OnboardingGate {
  const OnboardingGate(this.access);

  final OnboardingAccess access;
}
