class StoryItem {
  final String id;
  final String title;
  final String imageUrl;
  final bool isSpecial;

  const StoryItem({
    required this.id,
    required this.title,
    required this.imageUrl,
    this.isSpecial = false,
  });
}
