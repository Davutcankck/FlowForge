import 'llm_client.dart';

/// Otomatik birim testleri için deterministik sahte [LlmClient] (SDD 14.2 & 14.6).
class FakeLlmClient implements LlmClient {
  FakeLlmClient({
    List<String> responses = const [],
    this.onComplete,
  }) : _responses = List<String>.from(responses);

  final List<String> _responses;
  final Future<String> Function(String prompt, int callIndex)? onComplete;

  final List<String> _recordedPrompts = <String>[];
  final List<int> _recordedMaxTokens = <int>[];
  int _cursor = 0;

  List<String> get recordedPrompts => List.unmodifiable(_recordedPrompts);
  List<int> get recordedMaxTokens => List.unmodifiable(_recordedMaxTokens);
  int get callCount => _recordedPrompts.length;

  @override
  Future<String> complete(String prompt, {int maxTokens = 64}) async {
    final callIndex = _recordedPrompts.length;
    _recordedPrompts.add(prompt);
    _recordedMaxTokens.add(maxTokens);

    if (onComplete != null) {
      return onComplete!(prompt, callIndex);
    }

    if (_cursor >= _responses.length) {
      throw StateError(
        'FakeLlmClient cevap kuyruğu tükendi (çağrı #${callIndex + 1}).',
      );
    }

    return _responses[_cursor++];
  }
}
