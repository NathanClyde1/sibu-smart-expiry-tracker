import 'package:flutter/material.dart';

class InventoryLocation {
  const InventoryLocation({
    required this.name,
    required this.itemCount,
    required this.icon,
  });

  final String name;
  final int itemCount;
  final IconData icon;
}
