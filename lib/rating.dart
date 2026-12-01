import 'package:flutter/material.dart';
import 'package:cookwhat/theme.dart';

/// Read-only stars, e.g. ★★★★☆ for 4.3 (half stars shown).
class Stars extends StatelessWidget {
  final double value;
  final double size;
  const Stars(this.value, {super.key, this.size = 16});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            value >= i
                ? Icons.star_rounded
                : value >= i - 0.5
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
            size: size,
            color: AppColors.star,
          ),
      ]);
}

/// Tap-to-rate stars (1-5).
class StarPicker extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const StarPicker({super.key, required this.value, required this.onChanged});

  static const labels = ['', 'Not good', 'Okay', 'Good', 'Very good', 'Delicious!'];

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              tooltip: '$i star${i > 1 ? 's' : ''}',
              iconSize: 40,
              padding: EdgeInsets.zero,
              onPressed: () => onChanged(i),
              icon: Icon(
                i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                color: AppColors.star,
              ),
            ),
        ]),
        Text(value == 0 ? 'Tap the stars' : labels[value],
            style: const TextStyle(fontWeight: FontWeight.w600)),
      ]);
}

/// Small "★ 4.5 (12)" badge for cards.
class RatingBadge extends StatelessWidget {
  final Map recipe;
  const RatingBadge(this.recipe, {super.key});

  @override
  Widget build(BuildContext context) {
    final avg = (recipe['avg_rating'] as num?)?.toDouble();
    final count = (recipe['rating_count'] as num?)?.toInt() ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.star_rounded, size: 15, color: AppColors.star),
        const SizedBox(width: 2),
        Text(
          avg == null ? 'New' : '${avg.toStringAsFixed(1)} ($count)',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.brown),
        ),
      ]),
    );
  }
}
