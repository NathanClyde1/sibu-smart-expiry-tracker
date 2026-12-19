import 'package:flutter/material.dart';

/// Food categorisation for pantry items — one 3-tier resolver shared by the
/// dashboard rows and tiles so any product (tomatoes, biscuits, chicken,
/// leftovers...) gets a sensible category, pastel tint and icon without
/// hand-fixing individual items.
///
/// Tiers, in order:
/// 1. Item-name keyword rules (specific icon/illustration wins).
/// 2. The item's stored category string (synonym match).
/// 3. [FoodCategory.other] — neutral soft-grey badge, never a wrong guess.
enum FoodCategory {
  produce,
  dairy,
  bakery,
  meatSeafood,
  pantry,
  snacks,
  beverages,
  prepared,
  other,
}

/// How one category renders: display label, soft pastel thumbnail tint,
/// icon colour and default icon.
class FoodCategorySpec {
  const FoodCategorySpec({
    required this.category,
    required this.label,
    required this.tint,
    required this.iconColor,
    required this.icon,
    this.illustration,
  });

  final FoodCategory category;
  final String label;
  final Color tint;
  final Color iconColor;
  final IconData icon;

  /// Optional raster illustration shown instead of the icon.
  final String? illustration;

  FoodCategorySpec withIllustration(String? illustration) =>
      FoodCategorySpec(
        category: category,
        label: label,
        tint: tint,
        iconColor: iconColor,
        icon: icon,
        illustration: illustration,
      );
}

class _KeywordRule {
  const _KeywordRule(this.keywords, this.category, {this.illustration});

  final List<String> keywords;
  final FoodCategory category;
  final String? illustration;
}

abstract final class FoodCategories {
  static const _styles = <FoodCategory, FoodCategorySpec>{
    FoodCategory.produce: FoodCategorySpec(
      category: FoodCategory.produce,
      label: 'Produce',
      tint: Color(0xFFE7F4EA),
      iconColor: Color(0xFF2E7D4F),
      icon: Icons.eco_outlined,
    ),
    FoodCategory.dairy: FoodCategorySpec(
      category: FoodCategory.dairy,
      label: 'Dairy & Eggs',
      tint: Color(0xFFE8F1FB),
      iconColor: Color(0xFF3A6EA5),
      icon: Icons.egg_alt_outlined,
    ),
    FoodCategory.bakery: FoodCategorySpec(
      category: FoodCategory.bakery,
      label: 'Bakery',
      tint: Color(0xFFFBF0E0),
      iconColor: Color(0xFFB4700F),
      icon: Icons.bakery_dining_outlined,
    ),
    FoodCategory.meatSeafood: FoodCategorySpec(
      category: FoodCategory.meatSeafood,
      label: 'Meat & Seafood',
      tint: Color(0xFFFBE9E7),
      iconColor: Color(0xFFB4433A),
      icon: Icons.set_meal_outlined,
    ),
    FoodCategory.pantry: FoodCategorySpec(
      category: FoodCategory.pantry,
      label: 'Pantry',
      tint: Color(0xFFF3EEE4),
      iconColor: Color(0xFF8A6D3B),
      icon: Icons.kitchen_outlined,
    ),
    FoodCategory.snacks: FoodCategorySpec(
      category: FoodCategory.snacks,
      label: 'Snacks',
      tint: Color(0xFFF0E9F8),
      iconColor: Color(0xFF7A5BA6),
      icon: Icons.cookie_outlined,
    ),
    FoodCategory.beverages: FoodCategorySpec(
      category: FoodCategory.beverages,
      label: 'Beverages',
      tint: Color(0xFFE4F3F6),
      iconColor: Color(0xFF2E7D8A),
      icon: Icons.emoji_food_beverage_outlined,
    ),
    FoodCategory.prepared: FoodCategorySpec(
      category: FoodCategory.prepared,
      label: 'Prepared',
      tint: Color(0xFFF2ECF9),
      iconColor: Color(0xFF6B4FA3),
      icon: Icons.dinner_dining_outlined,
    ),
    FoodCategory.other: FoodCategorySpec(
      category: FoodCategory.other,
      label: 'Other',
      tint: Color(0xFFEFF1F0),
      iconColor: Color(0xFF6F7A71),
      icon: Icons.inventory_2_outlined,
    ),
  };

  /// Name keywords, most specific first. Illustrations reuse the existing
  /// dashboard art where a match exists.
  static const _keywordRules = <_KeywordRule>[
    _KeywordRule(
      ['egg'],
      FoodCategory.dairy,
      illustration: 'assets/illustrations/eggs.png',
    ),
    _KeywordRule(
      [
        'milk', 'cheese', 'yogurt', 'yoghurt', 'butter', 'cream', 'santan',
        'margarine',
      ],
      FoodCategory.dairy,
      illustration: 'assets/illustrations/dairy.png',
    ),
    _KeywordRule(
      [
        'juice', 'tea', 'coffee', 'soda', 'drink', 'water', 'smoothie',
        'cordial',
      ],
      FoodCategory.beverages,
    ),
    _KeywordRule(
      [
        'apple', 'pear', 'orange', 'grape', 'mango', 'watermelon', 'banana',
        'pineapple', 'papaya', 'durian', 'lemon', 'lime', 'strawberry',
      ],
      FoodCategory.produce,
      illustration: 'assets/illustrations/fruit.png',
    ),
    _KeywordRule(
      [
        'spinach', 'kangkung', 'cabbage', 'lettuce', 'salad', 'herb', 'greens',
        'leafy',
      ],
      FoodCategory.produce,
      illustration: 'assets/illustrations/greens.png',
    ),
    _KeywordRule(
      [
        'tomato', 'potato', 'carrot', 'onion', 'garlic', 'broccoli', 'cucumber',
        'chili', 'chilli', 'corn', 'pumpkin', 'long bean', 'bean sprout',
      ],
      FoodCategory.produce,
    ),
    _KeywordRule(
      [
        'bread', 'bun', 'toast', 'croissant', 'bagel', 'muffin', 'cake',
        'pastry', 'roll',
      ],
      FoodCategory.bakery,
      illustration: 'assets/illustrations/bakery.png',
    ),
    _KeywordRule(
      [
        'biscuit', 'cookie', 'cracker', 'chips', 'crisps', 'snack', 'wafer',
      ],
      FoodCategory.snacks,
    ),
    _KeywordRule(
      [
        'chicken', 'beef', 'pork', 'mutton', 'lamb', 'fish', 'prawn', 'shrimp',
        'crab', 'squid', 'seafood', 'meat', 'duck',
      ],
      FoodCategory.meatSeafood,
    ),
    _KeywordRule(
      ['leftover', 'cooked', 'meal', 'takeaway', 'takeout', 'prepared'],
      FoodCategory.prepared,
    ),
    _KeywordRule(
      ['paste', 'sauce', 'sambal', 'curry', 'laksa', 'jam', 'honey'],
      FoodCategory.pantry,
      illustration: 'assets/illustrations/paste_jar.png',
    ),
    _KeywordRule(
      [
        'rice', 'noodle', 'pasta', 'oil', 'flour', 'sugar', 'salt', 'spice',
        'cereal', 'oats', 'canned', 'tinned', 'instant',
      ],
      FoodCategory.pantry,
    ),
  ];

  /// Synonyms for the free-text `pantry_items.category` column.
  static const _categorySynonyms = <String, FoodCategory>{
    'produce': FoodCategory.produce,
    'fruit': FoodCategory.produce,
    'vegetable': FoodCategory.produce,
    'veg': FoodCategory.produce,
    'greens': FoodCategory.produce,
    'dairy': FoodCategory.dairy,
    'milk': FoodCategory.dairy,
    'eggs': FoodCategory.dairy,
    'bakery': FoodCategory.bakery,
    'bread': FoodCategory.bakery,
    'meat': FoodCategory.meatSeafood,
    'seafood': FoodCategory.meatSeafood,
    'fish': FoodCategory.meatSeafood,
    'poultry': FoodCategory.meatSeafood,
    'pantry': FoodCategory.pantry,
    'staple': FoodCategory.pantry,
    'staples': FoodCategory.pantry,
    'groceries': FoodCategory.pantry,
    'snack': FoodCategory.snacks,
    'snacks': FoodCategory.snacks,
    'biscuit': FoodCategory.snacks,
    'beverage': FoodCategory.beverages,
    'beverages': FoodCategory.beverages,
    'drink': FoodCategory.beverages,
    'prepared': FoodCategory.prepared,
    'leftover': FoodCategory.prepared,
    'leftovers': FoodCategory.prepared,
    'cooked': FoodCategory.prepared,
    'other': FoodCategory.other,
  };

  /// Resolve the display spec for an item: name keywords first, then the
  /// stored category string, then [FoodCategory.other].
  static FoodCategorySpec resolve(String name, String category) {
    final n = name.toLowerCase();
    for (final rule in _keywordRules) {
      for (final keyword in rule.keywords) {
        if (n.contains(keyword)) {
          return _styles[rule.category]!.withIllustration(rule.illustration);
        }
      }
    }

    final c = category.toLowerCase().trim();
    if (_categorySynonyms.containsKey(c)) {
      return _styles[_categorySynonyms[c]]!;
    }
    for (final entry in _categorySynonyms.entries) {
      if (c.contains(entry.key)) {
        return _styles[entry.value]!;
      }
    }

    return _styles[FoodCategory.other]!;
  }
}
