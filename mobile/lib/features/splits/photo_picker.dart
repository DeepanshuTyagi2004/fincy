import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import '../../app/theme/splits_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';

/// Asks the user for one photo: the bytes of a JPEG, or null when they back
/// out. A [square] pick is a group picture (smaller); otherwise a bill photo.
typedef PhotoPicker =
    Future<Uint8List?> Function(BuildContext context, {required bool square});

/// The photo picker the app uses; a test overrides it with a fake.
final photoPickerProvider = Provider<PhotoPicker>((ref) => pickPhoto);

/// A sheet with "Take photo" and "Choose from gallery". The camera is the
/// system camera intent and the gallery the system Photo Picker, so Fincy needs
/// no camera or media permission (`GOOGLE_PLAY_COMPLIANCE.md` 3.3). The photo
/// is resized and compressed on the phone before it is returned.
Future<Uint8List?> pickPhoto(
  BuildContext context, {
  required bool square,
}) async {
  final l10n = AppLocalizations.of(context);
  final source = await showFincyBottomSheet<ImageSource>(
    context,
    title: l10n.splitsPhotoAdd,
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.photo_camera_rounded),
          title: Text(l10n.splitsPhotoTake),
          onTap: () => Navigator.of(sheet).pop(ImageSource.camera),
        ),
        ListTile(
          leading: const Icon(Icons.photo_library_rounded),
          title: Text(l10n.splitsPhotoGallery),
          onTap: () => Navigator.of(sheet).pop(ImageSource.gallery),
        ),
      ],
    ),
  );
  if (source == null) return null;
  // Without this flag image_picker_android opens the document picker.
  final platform = ImagePickerPlatform.instance;
  if (platform is ImagePickerAndroid) platform.useAndroidPhotoPicker = true;
  final side = square
      ? SplitsTokens.groupPhotoMaxSide
      : SplitsTokens.photoMaxSide;
  final picked = await ImagePicker().pickImage(
    source: source,
    maxWidth: side,
    maxHeight: side,
    imageQuality: SplitsTokens.photoQuality,
  );
  if (picked == null) return null;
  try {
    return await picked.readAsBytes();
  } finally {
    // The copy image_picker made in the cache is not kept.
    try {
      File(picked.path).deleteSync();
    } on Object {
      // Already gone or not a file path: nothing to clean.
    }
  }
}
