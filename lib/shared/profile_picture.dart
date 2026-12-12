import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme/falimees_theme.dart';

import '../data/profile_values.dart';
export '../data/profile_values.dart';

class ProfilePicture extends StatefulWidget {
  const ProfilePicture({
    super.key,
    required this.profile,
    this.store,
    this.bytes,
    this.size = 56,
  });
  final JsonRow profile;
  final FalimeesStore? store;
  final Uint8List? bytes;
  final double size;
  @override
  State<ProfilePicture> createState() => _ProfilePictureState();
}

class _ProfilePictureState extends State<ProfilePicture> {
  Future<Uint8List>? photo;
  String? loadedPhotoId;
  void load() {
    final id = widget.profile['profile_photo_id'];
    loadedPhotoId = id;
    photo = id != null && widget.store != null
        ? widget.store!.readMedia('$id')
        : null;
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant ProfilePicture old) {
    super.didUpdateWidget(old);
    if (loadedPhotoId != widget.profile['profile_photo_id'] ||
        old.store != widget.store) {
      load();
    }
  }

  Widget fallback() {
    final id = widget.profile['avatar_id'];
    if (profileAvatars.containsKey(id)) {
      return Image.asset(
        'assets/illustrations/avatars/$id.png',
        fit: BoxFit.contain,
      );
    }
    final name = '${widget.profile['full_name'] ?? ''}'.trim();
    return Center(
      child: Text(
        name.isEmpty ? 'F' : name.characters.first.toUpperCase(),
        style: TextStyle(
          fontSize: widget.size * .4,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(widget.size * .3),
      child: Container(
        width: widget.size,
        height: widget.size,
        color: Palette.mint,
        child: widget.bytes != null
            ? Image.memory(widget.bytes!, fit: BoxFit.cover)
            : photo == null
            ? fallback()
            : FutureBuilder<Uint8List>(
                future: photo,
                builder: (context, state) => state.hasData
                    ? Image.memory(state.data!, fit: BoxFit.cover)
                    : fallback(),
              ),
      ),
    ),
  );
}
