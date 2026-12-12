import 'package:flutter_native_contact_picker/model/contact.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'system_contact.dart';

/// One contact the user chose: a name and the numbers it has (there may be
/// none, or several).
class PickedContact {
  const PickedContact({required this.name, required this.numbers});

  final String name;
  final List<String> numbers;
}

/// Opens the phone's own contact picker; null when the user backs out. The
/// platform boundary: tests override [contactPickerProvider].
typedef ContactPicker = Future<PickedContact?> Function();

/// The real [ContactPicker]. It is the system picker (Android `ACTION_PICK`,
/// iOS `CNContactPickerViewController`): the user chooses one contact and the
/// app only ever sees that one, so Fincy needs no contacts permission
/// (`GOOGLE_PLAY_COMPLIANCE.md` 3.3).
Future<PickedContact?> pickContactFromSystem({
  Future<Contact?> Function() select = selectSystemContact,
}) async {
  final contact = await select();
  if (contact == null) return null;
  final numbers = [
    for (final n in contact.phoneNumbers ?? const <String>[])
      if (n.trim().isNotEmpty) n.trim(),
  ];
  final name = contact.fullName?.trim() ?? '';
  return PickedContact(
    name: name.isEmpty && numbers.isNotEmpty ? numbers.first : name,
    numbers: numbers,
  );
}

final contactPickerProvider = Provider<ContactPicker>(
  (ref) => pickContactFromSystem,
);
