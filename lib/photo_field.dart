import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cookwhat/api.dart';
import 'package:cookwhat/recipe_image.dart';

/// Photo preview with Gallery / Camera / Remove. Uploads the picked photo and
/// reports the new URL through [onChanged] ('' when removed).
class PhotoField extends StatefulWidget {
  final String url;
  final ValueChanged<String> onChanged;
  final ValueChanged<bool>? onUploading;
  final List<String> categories; // only for the placeholder emoji
  const PhotoField({
    super.key,
    required this.url,
    required this.onChanged,
    this.onUploading,
    this.categories = const [],
  });

  @override
  State<PhotoField> createState() => _PhotoFieldState();
}

class _PhotoFieldState extends State<PhotoField> {
  bool _uploading = false;

  void _setUploading(bool v) {
    setState(() => _uploading = v);
    widget.onUploading?.call(v);
  }

  Future<void> _pick(ImageSource source) async {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1280, // keeps uploads small and fast
      imageQuality: 80,
    );
    if (file == null) return; // cancelled
    _setUploading(true);
    try {
      widget.onChanged(await uploadPhoto(file.path));
    } on ApiError catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) _setUploading(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(alignment: Alignment.center, children: [
          recipeImage({'image_url': widget.url, 'categories': widget.categories},
              width: double.infinity, height: 180),
          if (_uploading)
            Container(
              height: 180,
              color: Colors.black38,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        OutlinedButton.icon(
          onPressed: _uploading ? null : () => _pick(ImageSource.gallery),
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Gallery'),
        ),
        OutlinedButton.icon(
          onPressed: _uploading ? null : () => _pick(ImageSource.camera),
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Camera'),
        ),
        if (widget.url.isNotEmpty)
          TextButton(
            onPressed: _uploading ? null : () => widget.onChanged(''),
            child: const Text('Remove'),
          ),
      ]),
    ]);
  }
}
