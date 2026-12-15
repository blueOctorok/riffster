import 'package:flutter/foundation.dart';
import 'package:riffster/create/riffster_create.dart';
import 'package:riffster/music/create_riff.dart';

/// Create's line to the AI, for tests. The replies are canned and
/// nothing is sent anywhere.
class FakeCreate extends ChangeNotifier implements CreateService {
  /// [replies] are handed out in order, one for each request. An entry
  /// that is a [CreateFailure] is thrown, the way the site refuses.
  FakeCreate({List<Object> replies = const [], this.left}) {
    this.replies.addAll(replies);
  }

  final replies = <Object>[];

  /// Every request sent, in order.
  final requests = <CreateRequest>[];

  @override
  int? left;

  @override
  Future<void> refreshLeft() async {}

  @override
  Future<String> send(CreateRequest request) async {
    requests.add(request);
    if (replies.isEmpty) {
      throw const CreateFailure('The test gave no reply for this request.');
    }
    final reply = replies.removeAt(0);
    if (reply is CreateFailure) throw reply;
    // A first try takes a generation. A second try rides on the first.
    final before = left;
    if (before != null && !request.secondTry) {
      left = before - 1;
      notifyListeners();
    }
    return reply as String;
  }
}
