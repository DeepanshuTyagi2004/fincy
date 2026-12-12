import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:flutter_native_contact_picker/model/contact.dart';

/// The one call into the contact picker plugin: the system picker, which
/// returns the single contact the user chose, or null when they back out.
Future<Contact?> selectSystemContact() =>
    FlutterNativeContactPicker().selectContact();
