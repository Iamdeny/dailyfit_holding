import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/models/story_item.dart';

class StoriesBar extends StatelessWidget {
  const StoriesBar({super.key});

  static const List<StoryItem> mockStories = [
    StoryItem(
      id: '1',
      title: '🔥 Дроп дня',
      imageUrl:
          'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?w=300',
      isSpecial: true,
    ),
    StoryItem(
      id: '2',
      title: '☕ Кофе 1+1',
      imageUrl:
          'https://images.unsplash.com/photo-1509042239860-f550ce710b93?w=300',
    ),
    StoryItem(
      id: '3',
      title: '🥗 ЗОЖ Сеты',
      imageUrl:
          'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?w=300',
    ),
    StoryItem(
      id: '4',
      title: '🍕 Новинки',
      imageUrl:
          'https://images.unsplash.com/photo-1534308983496-4fabb1a015ee?w=300',
    ),
  ];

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
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Открыта история: ${story.title}'),
                    duration: const Duration(seconds: 1),
                  ),
                );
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
                              colors: [Colors.redAccent, Colors.orangeAccent],
                            )
                          : LinearGradient(
                              colors: [
                                Colors.grey.shade300,
                                Colors.grey.shade400
                              ],
                            ),
                    ),
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                      ),
                      padding: const EdgeInsets.all(2),
                      child: ClipOval(
                        child: Image.network(
                          story.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: Colors.orange.shade100,
                            child: const Icon(Icons.flash_on,
                                color: Colors.orange),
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
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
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
