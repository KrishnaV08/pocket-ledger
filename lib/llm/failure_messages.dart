import 'llm_backend.dart';

const genericFailure =
    'I couldn’t understand that one. Rephrase it, or add it manually.';

/// Friendly, actionable text for a failed AI call.
/// [validating] is true while testing a key in Settings.
String describeFailure(
  Object error, {
  String? providerLabel,
  bool validating = false,
}) {
  if (error is! LlmException) return genericFailure;
  final who = providerLabel ?? 'the AI';

  switch (error.kind) {
    case LlmFailureKind.invalidKey:
      return validating
          ? '$who rejected this key. Check that you copied all of it and that it is a $who key.'
          : 'Your $who API key was rejected. Check or replace it in Settings.';
    case LlmFailureKind.rateLimited:
      if (error.message.contains('no remaining credit')) {
        return validating
            ? 'The key works, but $who says this account has no credit or quota left.'
            : 'Your $who account is out of credit or quota. Top it up, or pick another model in Settings.';
      }
      return validating
          ? '$who says you are sending too many requests right now. The key may be fine.'
          : 'Too many requests to $who. Wait a minute and try again.';
    case LlmFailureKind.offline:
      return validating
          ? 'No internet connection, so I couldn’t check the key. Connect and try again.'
          : 'You’re offline. Connect to the internet, or switch to the on-device model in Settings.';
    case LlmFailureKind.timeout:
      return '$who is taking too long to answer. Try again in a moment.';
    case LlmFailureKind.unsupported:
      return validating
          ? 'This model can’t be used here: ${error.message}'
          : 'This model can’t be used: ${error.message}. Pick another one in Settings.';
    case LlmFailureKind.badResponse:
      return validating
          ? 'This model didn’t return the structured JSON the app needs. Try another model.'
          : 'The AI sent an answer I couldn’t use. Try again, rephrase, or add it manually.';
  }
}