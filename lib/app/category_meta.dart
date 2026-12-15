import 'package:flutter/material.dart';

class CategoryMeta {
  const CategoryMeta(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

const categoryMeta = <String, CategoryMeta>{
  'food': CategoryMeta('Food', Icons.restaurant_rounded, Color(0xFFFF7043)),
  'groceries':
      CategoryMeta('Groceries', Icons.shopping_basket_rounded, Color(0xFF66BB6A)),
  'transport':
      CategoryMeta('Transport', Icons.directions_bus_rounded, Color(0xFF42A5F5)),
  'shopping':
      CategoryMeta('Shopping', Icons.shopping_bag_rounded, Color(0xFFAB47BC)),
  'bills': CategoryMeta('Bills', Icons.receipt_long_rounded, Color(0xFFFFB300)),
  'entertainment':
      CategoryMeta('Fun', Icons.movie_rounded, Color(0xFFEC407A)),
  'health': CategoryMeta('Health', Icons.favorite_rounded, Color(0xFF26A69A)),
  'other': CategoryMeta('Other', Icons.category_rounded, Color(0xFF90A4AE)),
};

CategoryMeta metaFor(String category) =>
    categoryMeta[category] ?? categoryMeta['other']!;