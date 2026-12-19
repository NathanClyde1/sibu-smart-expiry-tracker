import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_expiry_guide/core/food_categories.dart';

void main() {
  group('FoodCategories.resolve', () {
    test('keyword match wins over stored category', () {
      final spec = FoodCategories.resolve('fresh milk', 'Produce');
      expect(spec.category, FoodCategory.dairy);
      expect(spec.label, 'Dairy & Eggs');
      expect(spec.illustration, 'assets/illustrations/dairy.png');
    });

    test('maps common produce names', () {
      expect(FoodCategories.resolve('tomato', '').category, FoodCategory.produce);
      expect(FoodCategories.resolve('Red Apple', '').category, FoodCategory.produce);
      expect(
        FoodCategories.resolve('apple', '').illustration,
        'assets/illustrations/fruit.png',
      );
      expect(
        FoodCategories.resolve('kangkung', '').illustration,
        'assets/illustrations/greens.png',
      );
    });

    test('maps bakery and snacks', () {
      expect(
        FoodCategories.resolve('gardenia bread', '').category,
        FoodCategory.bakery,
      );
      expect(
        FoodCategories.resolve('biscuits', '').category,
        FoodCategory.snacks,
      );
      expect(
        FoodCategories.resolve('biscuits', '').icon,
        Icons.cookie_outlined,
      );
    });

    test('maps meat, beverages and leftovers', () {
      expect(
        FoodCategories.resolve('chicken breast', '').category,
        FoodCategory.meatSeafood,
      );
      expect(FoodCategories.resolve('iced tea', '').category, FoodCategory.beverages);
      expect(FoodCategories.resolve('yesterday leftovers', '').category, FoodCategory.prepared);
      expect(FoodCategories.resolve('rice', '').category, FoodCategory.pantry);
    });

    test('falls back to the stored category string', () {
      final spec = FoodCategories.resolve('mystery pack', 'Seafood');
      expect(spec.category, FoodCategory.meatSeafood);
      expect(spec.label, 'Meat & Seafood');
    });

    test('unknown items fall back to Other with a neutral badge', () {
      final spec = FoodCategories.resolve('thingamajig', '');
      expect(spec.category, FoodCategory.other);
      expect(spec.label, 'Other');
      expect(spec.tint, const Color(0xFFEFF1F0));
      expect(spec.icon, Icons.inventory_2_outlined);
      expect(spec.illustration, isNull);
    });
  });
}
