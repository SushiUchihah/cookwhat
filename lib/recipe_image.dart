import 'package:flutter/material.dart';
import 'package:cookwhat/config.dart';

// Shown until a recipe has a real photo
const _emoji = {
  'Chicken': '🍗', 'Noodles': '🍜', 'Morning Glory': '🥬', 'Sandwich': '🥪',
  'Egg': '🍳', 'Tomato': '🍅', 'Potato': '🥔', 'Tom Yum': '🍲', 'Beef': '🥩',
  'Pork': '🥓', 'Rice': '🍚', 'Tuna': '🐟', 'Bread': '🍞', 'Sausage': '🌭',
};

String _slug(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

/// Recipe photo, in this order:
///  1. image_url starting with http  -> from the internet
///  2. image_url starting with /     -> uploaded to our server (/uploads/...)
///  3. `assets/recipes/{recipe-name-slug}.jpg`  (e.g. assets/recipes/egg-fried-rice.jpg)
///  4. a coloured placeholder with a food emoji
Widget recipeImage(Map r, {double? width, double height = 160}) {
  final url = (r['image_url'] ?? '').toString().trim();
  final cats = (r['categories'] as List?) ?? const [];
  final emoji = cats.map((c) => _emoji[c]).firstWhere((e) => e != null, orElse: () => '🍽️')!;

  Widget placeholder() => Container(
        width: width,
        height: height,
        color: const Color(0xFFFFEDB8), // butter yellow
        alignment: Alignment.center,
        child: Text(emoji, style: TextStyle(fontSize: height * 0.45)),
      );

  if (url.startsWith('http') || url.startsWith('/')) {
    return Image.network(url.startsWith('/') ? '$baseUrl$url' : url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        // in a web browser, show images from sites that block app access as normal web images
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        loadingBuilder: (c, child, p) => p == null ? child : placeholder(),
        errorBuilder: (c, e, s) => placeholder());
  }
  final name = (r['slug'] ?? _slug('${r['name'] ?? ''}')).toString();
  if (name.isEmpty) return placeholder();
  return Image.asset('assets/recipes/$name.jpg',
      width: width, height: height, fit: BoxFit.cover, errorBuilder: (c, e, s) => placeholder());
}
