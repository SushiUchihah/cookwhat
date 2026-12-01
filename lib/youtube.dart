import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// The 11-character video id from any YouTube link, or null if it isn't one.
/// Works with youtube.com/watch?v=ID, youtu.be/ID, /shorts/ID, /embed/ID, /live/ID, m.youtube.com.
String? youtubeId(String? url) {
  final m = RegExp(
    r'^https?://(?:www\.|m\.)?(?:youtube\.com/(?:watch\?(?:.*&)?v=|shorts/|embed/|live/)|youtu\.be/)([\w-]{11})',
  ).firstMatch((url ?? '').trim());
  return m?.group(1);
}

/// Video thumbnail with a play button. Tapping opens the YouTube app (or the browser).
class YoutubeCard extends StatelessWidget {
  final String url;
  const YoutubeCard({super.key, required this.url});

  Future<void> _open(BuildContext context) async {
    final ok = await launchUrl(Uri.parse(url.trim()), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Could not open the video')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = youtubeId(url);
    if (id == null) return const SizedBox.shrink();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(fit: StackFit.expand, children: [
              Image.network(
                'https://img.youtube.com/vi/$id/hqdefault.jpg',
                fit: BoxFit.cover,
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                errorBuilder: (c, e, s) => Container(color: Colors.black12),
              ),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.play_arrow, color: Colors.white, size: 36),
                ),
              ),
            ]),
          ),
          const ListTile(
            dense: true,
            leading: Icon(Icons.smart_display, color: Colors.red),
            title: Text('Watch how to make it'),
            subtitle: Text('Opens in YouTube'),
            trailing: Icon(Icons.open_in_new),
          ),
        ]),
      ),
    );
  }
}

/// Text field for a YouTube link that checks the link as you type.
class YoutubeField extends StatelessWidget {
  final TextEditingController controller;
  const YoutubeField({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(
          labelText: 'YouTube video (optional)',
          hintText: 'https://youtu.be/…',
          prefixIcon: Icon(Icons.smart_display_outlined),
          border: OutlineInputBorder(),
        ),
        validator: (v) => (v == null || v.trim().isEmpty || youtubeId(v) != null)
            ? null
            : 'Paste a YouTube video link (youtube.com/watch?v=… or youtu.be/…)',
      );
}
