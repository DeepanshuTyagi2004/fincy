import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../app/api/api_exception.dart';
import '../../app/key_store.dart';
import 'splits_repository.dart';

/// Secure-storage name of the saves sent with no answer yet (named for
/// settle-ups, which were kept here first).
const saveTriesKey = 'settle_tries';

/// The client id of each split or settle-up that was sent and not answered. A
/// form opened again after a lost reply, even after the app was killed, sends
/// the same id, so the server saves once (or says it already holds it, when the
/// form changed). An answer drops the id: the next save is a new one.
///
/// A settle-up is known by the person's id, a split by its content
/// ([splitTryKey]): a different split gets its own id.
///
/// Best effort: with a store that fails, the id lasts as long as its form.
class SaveTries {
  const SaveTries(this._keys);

  final KeyStore _keys;

  /// The unanswered id for [key], or [fresh], kept from now on.
  Future<String> idFor(String key, {required String fresh}) async {
    final tries = await _read();
    final earlier = tries[key];
    if (earlier != null) return earlier;
    await _write({...tries, key: fresh});
    return fresh;
  }

  /// Keeps what was sent with [id], beside the ids: after a lost reply it is
  /// how the saved record is found again.
  Future<void> sent(String id, String what) async {
    final tries = await _read();
    final all = {...await sentWith(id), what};
    await _write({...tries, 'sent:$id': jsonEncode(all.toList())});
  }

  /// Everything sent with [id].
  Future<List<String>> sentWith(String id) async {
    final kept = (await _read())['sent:$id'];
    return kept == null ? const [] : (jsonDecode(kept) as List).cast<String>();
  }

  /// The server answered for [id].
  Future<void> forget(String id) async {
    final tries = await _read();
    final before = tries.length;
    tries.removeWhere((key, kept) => kept == id || key == 'sent:$id');
    if (tries.length != before) await _write(tries);
  }

  Future<Map<String, String>> _read() async {
    try {
      final bytes = await _keys.read(saveTriesKey);
      if (bytes == null || bytes.isEmpty) return {};
      return (jsonDecode(utf8.decode(bytes)) as Map<String, Object?>)
          .cast<String, String>();
    } on Object {
      return {};
    }
  }

  Future<void> _write(Map<String, String> tries) async {
    try {
      await _keys.write(saveTriesKey, utf8.encode(jsonEncode(tries)));
    } on Object {
      // See the class: the form still holds its id.
    }
  }
}

/// What makes a split the same one when its form is opened again: the group,
/// money, people, note, day and the payment [txnId] it is split from. Only a
/// hash is kept. Photos are left out: a new form uploads them again under new
/// ids, so counting them would save the split twice; the server, which does
/// count them, answers that the earlier try was saved.
String splitTryKey(SplitRequest request, {required int? txnId}) {
  final content = [
    request.groupId,
    request.paise,
    request.payerUserId,
    [for (final s in request.shares) '${s.userId}:${s.paise}']..sort(),
    request.note,
    request.occurredOn?.toIso8601String(),
    txnId,
  ];
  return sha256.convert(utf8.encode(jsonEncode(content))).toString();
}

/// Whether [e] says what became of the request's id. No reply and a server
/// error do not; nor does a 401, 408 or 429, which are answered before the
/// server looks the id up, so an earlier try may still be saved.
bool answersClientId(ApiException e) =>
    e.status >= 400 &&
    e.status < 500 &&
    !const [401, 408, 429].contains(e.status);
