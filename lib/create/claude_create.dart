import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// The model Create asks for in a debug build.
///
/// A release build never gets this far: the call below is skipped when
/// [kDebugMode] is false, and the key is not in the program either.
const claudeCreateModel = 'claude-sonnet-4-5';

/// The key, or null when this is not a debug build or the machine has
/// not been given one. [debug] is passed in so a test can prove a
/// release build reads nothing, without looking at this machine.
String? keyFromEnvironment(Map<String, String> env, {required bool debug}) {
  if (!debug) return null;
  final key = env['RIFFSTER_ANTHROPIC_KEY'];
  if (key == null || key.isEmpty) return null;
  return key;
}

/// Sends [prompt] to Claude and returns the reply text.
///
/// The key is read from this machine and put on the request. It is
/// never written to a file, a log, or the reply. A release build
/// refuses before any of that, because [kDebugMode] is false there.
Future<String> askClaude(String prompt) async {
  final key = keyFromEnvironment(Platform.environment, debug: kDebugMode);
  if (key == null) {
    throw StateError('Set RIFFSTER_ANTHROPIC_KEY on this machine.');
  }
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse('https://api.anthropic.com/v1/messages'),
    );
    request.headers.set('x-api-key', key);
    request.headers.set('anthropic-version', '2023-06-01');
    request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
    request.add(
      utf8.encode(
        jsonEncode({
          'model': claudeCreateModel,
          'max_tokens': 1200,
          'messages': [
            {'role': 'user', 'content': prompt},
          ],
        }),
      ),
    );
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != 200) {
      throw StateError('Claude did not answer.');
    }
    return _replyText(body);
  } on StateError {
    rethrow;
  } catch (_) {
    throw StateError('Could not reach Claude.');
  } finally {
    client.close();
  }
}

String _replyText(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! Map) throw StateError('Claude did not answer.');
  final content = decoded['content'];
  if (content is! List || content.isEmpty) {
    throw StateError('Claude did not answer.');
  }
  final first = content.first;
  if (first is! Map) throw StateError('Claude did not answer.');
  final text = first['text'];
  if (text is! String || text.isEmpty) {
    throw StateError('Claude did not answer.');
  }
  return text;
}
