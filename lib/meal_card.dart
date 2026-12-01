import 'package:flutter/material.dart';
import 'package:cookwhat/theme.dart';
import 'package:cookwhat/rating.dart';
import 'package:cookwhat/recipe_image.dart';

/// Big appetising meal card: photo on top with rating + time badges, details below.
class MealCard extends StatelessWidget {
  final Map recipe;
  final String? subtitle; // e.g. "Easy • Egg" or "by Phone T."
  final Widget? info; // e.g. "Buy: egg" / "Nothing to buy"
  final VoidCallback onTap;
  const MealCard({super.key, required this.recipe, required this.onTap, this.subtitle, this.info});

  @override
  Widget build(BuildContext context) {
    final r = recipe;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            recipeImage(r, width: double.infinity, height: 150),
            // soft shade at the bottom so the photo blends into the card
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.withValues(alpha: 0.18)],
                  ),
                ),
              ),
            ),
            Positioned(top: 10, left: 10, child: RatingBadge(r)),
            Positioned(
              top: 10,
              right: 10,
              child: _badge(Icons.timer_outlined, '${r['cook_minutes']} min'),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${r['name']}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.2)),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(subtitle!,
                    style: TextStyle(
                        fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
              if (info != null) ...[
                const SizedBox(height: 6),
                DefaultTextStyle.merge(style: const TextStyle(fontSize: 13), child: info!),
              ],
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _badge(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.yellow,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: AppColors.brown),
          const SizedBox(width: 3),
          Text(text,
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.brown)),
        ]),
      );
}

/// Little pill for "Nothing to buy" / "Buy: …" lines.
Widget infoPill(IconData icon, String text, Color color) => Row(children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: 4),
      Expanded(
        child: Text(text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      ),
    ]);
