import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/avatar_upload_service.dart';
import '../../utils/app_colors.dart';

/// A circular avatar widget with a camera-badge overlay.
/// Calls [onUploaded] with the new public URL after a successful upload.
class AvatarPicker extends StatefulWidget {
  final String? currentUrl;
  final void Function(String newUrl) onUploaded;
  final double radius;

  const AvatarPicker({
    super.key,
    required this.currentUrl,
    required this.onUploaded,
    this.radius = 45,
  });

  @override
  State<AvatarPicker> createState() => _AvatarPickerState();
}

class _AvatarPickerState extends State<AvatarPicker> {
  bool _uploading = false;
  File? _localFile;

  Future<void> _pick(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 800,
    );
    if (picked == null) return;

    setState(() {
      _localFile = File(picked.path);
      _uploading = true;
    });

    try {
      final url = await AvatarUploadService.uploadAvatar(_localFile!);
      widget.onUploaded(url);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: ${e.toString()}')),
        );
        setState(() => _localFile = null);
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _showSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(context);
                _pick(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(context);
                _pick(ImageSource.gallery);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasLocal = _localFile != null;
    final hasRemote =
        widget.currentUrl != null && widget.currentUrl!.isNotEmpty;

    return GestureDetector(
      onTap: _uploading ? null : _showSourceSheet,
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          CircleAvatar(
            radius: widget.radius,
            backgroundColor: AppColors.primaryBlue.withOpacity(0.15),
            backgroundImage: hasLocal
                ? FileImage(_localFile!) as ImageProvider
                : hasRemote
                    ? NetworkImage(widget.currentUrl!)
                    : null,
            child: (!hasLocal && !hasRemote)
                ? Icon(Icons.person_outline,
                    color: AppColors.primaryBlue, size: widget.radius * 0.9)
                : null,
          ),
          if (_uploading)
            Positioned.fill(
              child: CircleAvatar(
                radius: widget.radius,
                backgroundColor: Colors.black38,
                child: const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2.5),
                ),
              ),
            ),
          if (!_uploading)
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: AppColors.primaryBlue,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(Icons.camera_alt,
                  color: Colors.white, size: 14),
            ),
        ],
      ),
    );
  }
}
