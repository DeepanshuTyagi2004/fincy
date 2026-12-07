import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'inbox_store.dart';

const _offKey = 'notice_kinds_off';

/// Which notice types reach the inbox. All on until the user turns one off;
/// the store keeps the kinds that are off, so a new kind starts on.
class NoticePrefsNotifier extends Notifier<Set<InboxKind>> {
  @override
  Set<InboxKind> build() {
    _load();
    return Set.of(InboxKind.values);
  }

  Future<void> _load() async {
    try {
      final stored = await ref.read(keyStoreProvider).read(_offKey);
      if (stored == null || !ref.mounted) return;
      final off = utf8.decode(stored).split(',');
      state = {
        for (final k in InboxKind.values)
          if (!off.contains(k.name)) k,
      };
    } on Object {
      // Unreadable counts as all on: no notice is lost.
    }
  }

  Future<void> set(InboxKind kind, bool on) async {
    final next = {...state};
    on ? next.add(kind) : next.remove(kind);
    final off = [
      for (final k in InboxKind.values)
        if (!next.contains(k)) k.name,
    ];
    await ref.read(keyStoreProvider).write(_offKey, utf8.encode(off.join(',')));
    state = next;
  }
}

final noticePrefsProvider =
    NotifierProvider<NoticePrefsNotifier, Set<InboxKind>>(
      NoticePrefsNotifier.new,
    );
