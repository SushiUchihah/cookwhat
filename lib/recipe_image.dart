import 'package:flutter/material.dart';
import 'package:cookwhat/config.dart';

const _emoji = {
  'Chicken': '🍗', 'Noodles': '🍜', 'Morning Glory': '🥬', 'Sandwich': '🥪',
  'Egg': '🍳', 'Tomato': '🍅', 'Potato': '🥔', 'Tom Yum': '🍲', 'Beef': '🥩',
  'Pork': '🥓', 'Rice': '🍚', 'Tuna': '🐟', 'Bread': '🍞', 'Sausage': '🌭',
};

String _slug(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

Widget recipeImage(Map r, {double? width, double height = 160}) {
  final url = (r['image_url'] ?? '').toString().trim();
  final cats = (r['categories'] as List?) ?? const [];
  final emoji = cats.map((c) => _emoji[c]).firstWhere((e) => e != null, orElse: () => '🍽️')!;

  Widget placeholder() => Container(
        width: width,
        height: height,
        color: const Color(0xFFFFEDB8),
        alignment: Alignment.center,
        child: Text(emoji, style: TextStyle(fontSize: height * 0.45)),
      );

  if (url.startsWith('http') || url.startsWith('/')) {
    return Image.network(url.startsWith('/') ? '$baseUrl$url' : url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        loadingBuilder: (c, child, p) => p == null ? child : placeholder(),
        errorBuilder: (c, e, s) => placeholder());
  }
  final name = (r['slug'] ?? _slug('${r['name'] ?? ''}')).toString();
  if (name.isEmpty) return placeholder();
  return Image.asset('assets/recipes/$name.jpg',
      width: width, height: height, fit: BoxFit.cover, errorBuilder: (c, e, s) => placeholder());
}
