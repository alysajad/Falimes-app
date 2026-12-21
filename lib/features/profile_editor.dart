import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../data/calendar.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../shared/profile_picture.dart';
import '../theme/falimees_theme.dart';

class ProfileEditor extends StatefulWidget {
  const ProfileEditor({super.key, required this.store});
  final FalimeesStore store;
  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  final form = GlobalKey<FormState>();
  final fields = <String, TextEditingController>{};
  late JsonRow original;
  String gender = 'prefer_not_to_say';
  String? avatar, photoId, error;
  Uint8List? photo;
  bool busy = false;
  String requestId = const Uuid().v4();
  @override
  void initState() {
    super.initState();
    original = Map.of(widget.store.snapshot!.profile);
    gender = original['gender'] ?? 'prefer_not_to_say';
    avatar = original['avatar_id'];
    photoId = original['profile_photo_id'];
    for (final key in [
      'full_name',
      'phone',
      'address',
      'birth_date',
      'emergency_name',
      'emergency_phone',
      'guardian_name',
      'guardian_phone',
    ]) {
      fields[key] = TextEditingController(text: '${original[key] ?? ''}');
    }
    if (original['birth_date'] != null) {
      fields['birth_date']!.text = dateLabel(original['birth_date']);
    }
    // Preserve legacy combined contact text; never guess its country code.
    if (fields['emergency_name']!.text.isEmpty) {
      final parts = '${original['emergency_contact'] ?? ''}'.split(' · ');
      fields['emergency_name']!.text = parts.first;
      if (parts.length > 1) fields['emergency_phone']!.text = parts.last;
    }
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  void edited() => requestId = const Uuid().v4();
  JsonRow get picture => {
    ...original,
    'avatar_id': avatar,
    'profile_photo_id': photoId,
  };

  Future<void> pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );
      if (picked == null) return;
      final input = await picked.readAsBytes();
      if (input.length > 12000000) {
        throw const FormatException('Choose an image smaller than 12 MB.');
      }
      final info = img.findDecoderForData(input)?.startDecode(input);
      if (info == null || info.width * info.height > 20000000) {
        throw const FormatException(
          'Choose a JPEG or PNG below 20 megapixels.',
        );
      }
      final decoded = img.decodeImage(input);
      if (decoded == null) {
        throw const FormatException('This image could not be read.');
      }
      final image = img.copyResizeCropSquare(
        img.bakeOrientation(decoded),
        size: 512,
      );
      image.exif = img.ExifData();
      var bytes = img.encodeJpg(image, quality: 85);
      for (
        var quality = 75;
        bytes.length > 150000 && quality >= 45;
        quality -= 10
      ) {
        bytes = img.encodeJpg(image, quality: quality);
      }
      if (bytes.length > 150000) {
        throw const FormatException('Choose a smaller photo.');
      }
      if (mounted) {
        setState(() {
          photo = bytes;
          photoId = null;
          avatar = null;
          error = null;
          edited();
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = readableError(e));
    }
  }

  Future<void> choosePicture() async {
    final recommendation = gender == 'female'
        ? 'woman'
        : gender == 'male'
        ? 'man'
        : 'neutral';
    final ids = [
      ...profileAvatars.keys.where((id) => id.startsWith(recommendation)),
      ...profileAvatars.keys.where((id) => !id.startsWith(recommendation)),
    ];
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .8,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Your profile picture',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Choose any avatar, or upload your own photo.',
                    style: TextStyle(fontSize: 12, color: Palette.muted),
                  ),
                  const SizedBox(height: 18),
                  LayoutBuilder(
                    builder: (context, bounds) {
                      final columns =
                          MediaQuery.textScalerOf(context).scale(11) > 15
                          ? 2
                          : 3;
                      final width =
                          (bounds.maxWidth - (columns - 1) * 8) / columns;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 10,
                        children: [
                          for (final id in ids)
                            SizedBox(
                              width: width,
                              child: Semantics(
                                selected:
                                    avatar == id &&
                                    photoId == null &&
                                    photo == null,
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.all(6),
                                    backgroundColor:
                                        avatar == id &&
                                            photoId == null &&
                                            photo == null
                                        ? Palette.mint
                                        : Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      side: BorderSide(
                                        color:
                                            avatar == id &&
                                                photoId == null &&
                                                photo == null
                                            ? Palette.deepGreen
                                            : Colors.transparent,
                                      ),
                                    ),
                                  ),
                                  onPressed: () => Navigator.pop(context, id),
                                  child: Column(
                                    children: [
                                      SizedBox(
                                        height: 76,
                                        child: Image.asset(
                                          'assets/illustrations/avatars/$id.png',
                                          fit: BoxFit.contain,
                                          cacheWidth: 256,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${profileAvatars[id]} avatar',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context, 'photo'),
                    icon: const Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 19,
                    ),
                    label: const Text('Upload photo'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, 'initials'),
                    child: const Text('Use initials'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'photo') {
      await pickPhoto();
      return;
    }
    setState(() {
      avatar = choice == 'initials' ? null : choice;
      photo = null;
      photoId = null;
      edited();
    });
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (photo != null && photoId == null) {
        photoId = await widget.store.upload('avatar', original['id'], photo!);
      }
      final values = <String, dynamic>{
        for (final f in fields.entries) f.key: f.value.text.trim(),
      };
      values['birth_date'] = dateInput(
        parseDisplayDay(fields['birth_date']!.text)!,
      );
      for (final key in ['phone', 'emergency_phone', 'guardian_phone']) {
        values[key] = normalizedPhone(values[key]);
      }
      values.addAll({
        'gender': gender,
        'avatar_id': avatar,
        'profile_photo_id': photoId,
        'emergency_contact':
            '${values['emergency_name']} · ${values['emergency_phone']}',
      });
      await widget.store.command(
        'profile.update',
        values,
        requestId: requestId,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = readableError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(
    String key,
    String label, {
    bool required = true,
    bool phoneField = false,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: fields[key],
      enabled: !busy,
      maxLines: lines,
      style: const TextStyle(fontSize: 14),
      keyboardType: phoneField ? TextInputType.phone : TextInputType.text,
      onChanged: (_) => edited(),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: label,
        hintText: phoneField ? '+91 98765 43210' : null,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        errorMaxLines: 2,
      ),
      validator: (v) {
        if (phoneField) {
          return phoneError(
            v,
            required:
                required ||
                (key == 'guardian_phone' &&
                    fields['guardian_name']!.text.trim().isNotEmpty),
          );
        }
        if ((required ||
                (key == 'guardian_name' &&
                    fields['guardian_phone']!.text.trim().isNotEmpty)) &&
            (v == null || v.trim().isEmpty)) {
          return 'This field is required.';
        }
        if (key == 'full_name' && v!.trim().length < 2) {
          return 'Enter your full name.';
        }
        return null;
      },
    ),
  );
  Widget section(String title) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 16),
    child: Text(
      title,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text(
          'Edit profile',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        automaticallyImplyLeading: !busy,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ProfilePicture(
                          profile: picture,
                          store: widget.store,
                          bytes: photo,
                          size: 72,
                        ),
                        TextButton.icon(
                          onPressed: busy ? null : choosePicture,
                          icon: const Icon(
                            Icons.photo_camera_outlined,
                            size: 18,
                          ),
                          label: const Text('Change picture'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    field('full_name', 'Full name'),
                    DropdownButtonFormField<String>(
                      initialValue: gender,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Gender'),
                      items: profileGenders.entries
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                          )
                          .toList(),
                      onChanged: busy
                          ? null
                          : (v) => setState(() {
                              gender = v!;
                              edited();
                            }),
                    ),
                    const SizedBox(height: 14),
                    field('phone', 'Phone', phoneField: true),
                    section('Personal details'),
                    field('address', 'Address', lines: 2),
                    TextFormField(
                      controller: fields['birth_date'],
                      readOnly: true,
                      enabled: !busy && original['verified_birth_date'] == null,
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'Date of birth',
                        helperText: original['verified_birth_date'] == null
                            ? 'Minimum age 16'
                            : 'Verified · Contact staff for corrections',
                        suffixIcon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                        ),
                      ),
                      validator: (v) {
                        final range = boundsFor('birth_date', DateTime.now());
                        return range.contains(parseDisplayDay(v))
                            ? null
                            : range.message;
                      },
                      onTap: () async {
                        final now = DateTime.now();
                        final range = boundsFor('birth_date', now);
                        final date = await showDatePicker(
                          context: context,
                          currentDate: hostelDay(now),
                          initialDate: range.clamp(
                            parseDisplayDay(fields['birth_date']!.text) ??
                                DateTime.utc(2000),
                          ),
                          firstDate: range.first,
                          lastDate: range.last,
                        );
                        if (date != null && mounted) {
                          setState(() {
                            fields['birth_date']!.text = dateLabel(
                              dateInput(date),
                            );
                            edited();
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 20),
                    section('Emergency contact'),
                    field('emergency_name', 'Contact name'),
                    field(
                      'emergency_phone',
                      'Emergency phone',
                      phoneField: true,
                    ),
                    section('Guardian · optional'),
                    field('guardian_name', 'Guardian name', required: false),
                    field(
                      'guardian_phone',
                      'Guardian phone',
                      required: false,
                      phoneField: true,
                    ),
                    const Text(
                      'Changes to verified birth dates or guardian contacts need review.',
                      style: TextStyle(fontSize: 12, color: Palette.muted),
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            error!,
                            style: const TextStyle(color: Palette.error),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 12,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: busy ? null : save,
                style: FilledButton.styleFrom(
                  backgroundColor: Palette.forest,
                  foregroundColor: Colors.white,
                ),
                child: Text(busy ? 'Saving…' : 'Save'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
