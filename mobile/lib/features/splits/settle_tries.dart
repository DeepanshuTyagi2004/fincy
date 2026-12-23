import 'dart:convert';

import '../../app/api/api_exception.dart';
import '../../app/key_store.dart';

/// Secure-storage name of the settle-ups sent with no answer yet.
const settleTriesKey = 'settle_tries';

/// The client id of each settle-up that was sent and not answered, by the
/// person's id. A form opened again after a lost reply, even after the app was
/// killed, sends the same id, so the server saves once (or says it already
/// holds it, when the form changed). An answer drops the id: the next
/// settle-up is a new one.
///
/// Best effort: with a store that fails, the id lasts as long as its form.
class SettleTries {
  const SettleTries(this._keys);

  final KeyStore _keys;

  /// The unanswered id for [personId], or [fresh], kept from now on.
  Future<String> idFor(String personId, {required String fresh}) async {
    final tries = await _read();
    final earlier = tries[personId];
    if (earlier != null) return earlier;
    await _write({...tries, personId: fresh});
    return fresh;
  }

  /// The server answered for [personId]'s id.
  Future<void> forget(String personId) async {
    final tries = await _read();
    if (tries.remove(personId) != null) await _write(tries);
  }

  Future<Map<String, String>> _read() async {
    try {
      final bytes = await _keys.read(settleTriesKey);
      if (bytes == null || bytes.isEmpty) return {};
      return (jsonDecode(utf8.decode(bytes)) as Map<String, Object?>)
          .cast<String, String>();
    } on Object {
      return {};
    }
  }

  Future<void> _write(Map<String, String> tries) async {
    try {
      await _keys.write(settleTriesKey, utf8.encode(jsonEncode(tries)));
    } on Object {
      // See the class: the form still holds its id.
    }
  }
}

/// Whether [e] says what became of the request's id. No reply and a server
/// error do not; nor does a 401, 408 or 429, which are answered before the
/// server looks the id up, so an earlier try may still be saved.
bool answersClientId(ApiException e) =>
    e.status >= 400 &&
    e.status < 500 &&
    !const [401, 408, 429].contains(e.status);
