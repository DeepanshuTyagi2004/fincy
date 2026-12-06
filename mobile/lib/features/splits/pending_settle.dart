import 'dart:convert';

import '../../app/key_store.dart';

/// A UPI payment Fincy opened and has not yet been told the outcome of. It is
/// kept on the phone until the user answers "Did you pay?", so a lock, a
/// restart or a long stay in the UPI app cannot lose the question (and with it
/// the settlement of money that did move).
class PendingSettle {
  const PendingSettle({
    required this.personId,
    required this.name,
    required this.paise,
    this.groupId,
  });

  final String personId;
  final String name;
  final int paise;
  final String? groupId;

  Map<String, Object?> toJson() => {
    'personId': personId,
    'name': name,
    'paise': paise,
    'groupId': ?groupId,
  };
}

/// Reads and writes the one [PendingSettle]. Every call is best effort: a key
/// store that fails costs the question, never the payment screen.
class PendingSettleStore {
  const PendingSettleStore(this._keys);

  static const _name = 'pending_settle';
  final KeyStore _keys;

  Future<PendingSettle?> read() async {
    try {
      final bytes = await _keys.read(_name);
      if (bytes == null || bytes.isEmpty) return null;
      final m = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      return PendingSettle(
        personId: m['personId']! as String,
        name: m['name']! as String,
        paise: m['paise']! as int,
        groupId: m['groupId'] as String?,
      );
    } on Object {
      return null;
    }
  }

  Future<void> write(PendingSettle value) async {
    try {
      await _keys.write(_name, utf8.encode(jsonEncode(value.toJson())));
    } on Object {
      // See above.
    }
  }

  /// The store cannot delete: an empty value stands for none.
  Future<void> clear() async {
    try {
      await _keys.write(_name, const []);
    } on Object {
      // See above.
    }
  }
}
