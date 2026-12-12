import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

/// The calls into the image_picker plugin: the camera or the gallery, the
/// photo resized to [side] and compressed to [quality] on the phone.
Future<XFile?> pickSystemImage(
  ImageSource source, {
  required double side,
  required int quality,
}) {
  // Without this flag image_picker_android opens the document picker.
  final platform = ImagePickerPlatform.instance;
  if (platform is ImagePickerAndroid) platform.useAndroidPhotoPicker = true;
  return ImagePicker().pickImage(
    source: source,
    maxWidth: side,
    maxHeight: side,
    imageQuality: quality,
  );
}
