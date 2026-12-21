import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/wolt_colors.dart';
import '../../domain/models/story_item.dart';

class StoriesBar extends StatelessWidget {
  const StoriesBar({super.key});

  static const List<StoryItem> mockStories = [
    StoryItem(
      id: '1',
      title: 'Дроп дня',
      imageUrl:
          'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?w=300',
      isSpecial: true,
    ),
    StoryItem(
      id: '2',
      title: 'Кофе 1+1',
      imageUrl:
          'https://images.unsplash.com/photo-1509042239860-f550ce710b93?w=300',
    ),
    StoryItem(
      id: '3',
      title: 'ЗОЖ Сеты',
      imageUrl:
          'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?w=300',
    ),
    StoryItem(
      id: '4',
      title: 'Новинки',
      imageUrl:
          'https://images.unsplash.com/photo-1534308983496-4fabb1a015ee?w=300',
    ),
  ];

  void _openStoryPromo(BuildContext context, StoryItem story) {
    showModalBottomSheet(
      context: context,
      backgroundColor: WoltColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: WoltColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Text(
              story.title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Доставим свежие продукты и горячие блюда из ближайшего даркстора за 15 минут!',
              style: TextStyle(fontSize: 14, color: WoltColors.textSecondary),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: WoltColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Перейти к покупкам',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 100,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: mockStories.length,
        itemBuilder: (context, index) {
          final story = mockStories[index];
          return Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                _openStoryPromo(context, story);
              },
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: story.isSpecial
                          ? const LinearGradient(
                              colors: [WoltColors.primary, Color(0xFF00C2FF)],
                            )
                          : const LinearGradient(
                              colors: [WoltColors.border, WoltColors.border],
                            ),
                    ),
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: WoltColors.surface,
                      ),
                      padding: const EdgeInsets.all(2),
                      child: ClipOval(
                        child: Image.network(
                          story.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: WoltColors.primaryLight,
                            child: const Icon(Icons.bolt,
                                color: WoltColors.primary),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: 72,
                    child: Text(
                      story.title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: WoltColors.textMain,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
