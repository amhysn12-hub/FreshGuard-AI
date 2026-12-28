import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../theme/app_theme.dart';
import '../../../localization/app_strings.dart';
import '../../auth/registration_data.dart';
import '../../auth/server_auth.dart';

class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({super.key, required this.profile, this.server});
  final ServerAuth? server;
  final MerchantProfile profile;
  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  bool picking = false;
  Future<void> _choose() async {
    if (picking) return;
    setState(() => picking = true);
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 640,
        maxHeight: 640,
        requestFullMetadata: false,
      );
      if (photo == null || !mounted) return;
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      final decoded = await decodeImageFromList(bytes);
      decoded.dispose();
      final server = widget.server;
      if (server == null) {
        widget.profile.avatar = bytes;
      } else {
        await server.saveAvatar(widget.profile, bytes);
      }
      if (mounted) {
        setState(() {});
      }
    } catch (_) {
      if (!mounted) return;
      final t = AppStrings(
        Localizations.localeOf(context).languageCode == 'ar',
      );
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.photoError)));
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final bytes = widget.profile.avatar;
    return Center(
      child: Stack(
        children: [
          Container(
            width: 116,
            height: 116,
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x190A4550),
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: ClipOval(
              child: bytes == null
                  ? const ColoredBox(
                      color: Color(0xFFD9F1EA),
                      child: Icon(Icons.person_rounded, color: green, size: 78),
                    )
                  : Image.memory(bytes, fit: BoxFit.cover),
            ),
          ),
          PositionedDirectional(
            bottom: 0,
            end: 0,
            child: IconButton(
              tooltip: t.editPhoto,
              onPressed: picking ? null : _choose,
              style: IconButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white, width: 3),
              ),
              icon: picking
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.edit_outlined, size: 19),
            ),
          ),
        ],
      ),
    );
  }
}
