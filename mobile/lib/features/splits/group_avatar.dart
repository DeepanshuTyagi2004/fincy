import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../widgets/orb.dart';
import 'files_repository.dart';

/// The bytes of one uploaded photo. A file never changes, so it is kept.
final fileBytesProvider = FutureProvider.family<Uint8List, String>(
  (ref, id) => ref.watch(filesRepositoryProvider).bytes(id),
  retry: (_, _) => null,
);

/// A group's picture: its photo, round, or a random orb (stable from the group
/// id) when it has none, while the photo loads, or when it cannot load.
class GroupAvatar extends ConsumerWidget {
  const GroupAvatar({
    super.key,
    required this.groupId,
    this.photoFileId,
    required this.size,
  });

  final String groupId;
  final String? photoFileId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orb = Orb(id: groupId, size: size);
    final file = photoFileId;
    if (file == null) return orb;
    final bytes = ref.watch(fileBytesProvider(file)).value;
    if (bytes == null) return orb;
    return ClipOval(
      child: Image.memory(
        bytes,
        key: const ValueKey('group-photo'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => orb,
      ),
    );
  }
}
