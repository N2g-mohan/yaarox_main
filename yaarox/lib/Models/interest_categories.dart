import 'dart:math';

class InterestCategory {
  const InterestCategory({
    required this.name,
    required this.subtitle,
    required this.icon,
  });

  final String name;
  final String subtitle;
  final String icon;
}

const interestCategories = <InterestCategory>[
  InterestCategory(
    name: 'Lifestyle',
    subtitle: 'Daily life and routines',
    icon: 'L',
  ),
  InterestCategory(
    name: 'Music',
    subtitle: 'Songs and performances',
    icon: 'M',
  ),
  InterestCategory(
    name: 'Comedy',
    subtitle: 'Funny moments and memes',
    icon: 'C',
  ),
  InterestCategory(
    name: 'Gaming',
    subtitle: 'Games, streams and esports',
    icon: 'G',
  ),
  InterestCategory(
    name: 'Technology',
    subtitle: 'Coding, gadgets and AI',
    icon: 'T',
  ),
  InterestCategory(
    name: 'Education',
    subtitle: 'Learn something new',
    icon: 'E',
  ),
  InterestCategory(
    name: 'Fitness',
    subtitle: 'Training and wellbeing',
    icon: 'F',
  ),
  InterestCategory(name: 'Food', subtitle: 'Recipes and food spots', icon: 'F'),
  InterestCategory(
    name: 'Travel',
    subtitle: 'Places and adventures',
    icon: 'T',
  ),
  InterestCategory(
    name: 'Art & Design',
    subtitle: 'Creative work and ideas',
    icon: 'A',
  ),
  InterestCategory(
    name: 'Business',
    subtitle: 'Work, money and startups',
    icon: 'B',
  ),
  InterestCategory(name: 'Fashion', subtitle: 'Style and beauty', icon: 'F'),
  InterestCategory(name: 'Pets', subtitle: 'Animals and companions', icon: 'P'),
  InterestCategory(
    name: 'Sports',
    subtitle: 'Games and competition',
    icon: 'S',
  ),
  InterestCategory(
    name: 'Entertainment',
    subtitle: 'Movies and pop culture',
    icon: 'E',
  ),
];

List<String> defaultInterestNames() {
  final values = interestCategories.map((category) => category.name).toList();
  values.shuffle(Random());
  return values.take(3).toList();
}

List<String> normalizeInterestNames(Iterable<dynamic> values) {
  final names = <String>[];
  for (final value in values) {
    final raw = value.toString().trim();
    final match = interestCategories.where(
      (category) => category.name.toLowerCase() == raw.toLowerCase(),
    );
    if (match.isNotEmpty && !names.contains(match.first.name)) {
      names.add(match.first.name);
    }
  }
  return names.length >= 3 ? names : defaultInterestNames();
}
