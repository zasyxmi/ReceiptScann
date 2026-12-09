import 'package:flutter/material.dart';

IconData receiptCategoryIcon(String category) => switch (category) {
  'Food & Beverage' => Icons.restaurant_outlined,
  'Groceries' => Icons.shopping_cart_outlined,
  'Transportation' => Icons.directions_car_outlined,
  'Shopping' => Icons.shopping_bag_outlined,
  'Healthcare' => Icons.medical_services_outlined,
  'Entertainment' => Icons.movie_outlined,
  'Bills & Utilities' => Icons.receipt_long_outlined,
  _ => Icons.category_outlined,
};
