import 'package:flutter/material.dart';
import '../api_service.dart';

class UserAvatar extends StatelessWidget {
  final String? photoPath;
  final String name;
  final double radius;

  const UserAvatar({
    super.key,
    required this.photoPath,
    required this.name,
    this.radius = 44,
  });

  @override
  Widget build(BuildContext context) {
    final path = photoPath;
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();

    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.primary,
      foregroundImage: path == null ? null : NetworkImage('${ApiService.baseUrl}$path'),
      onForegroundImageError: path == null ? null : (_, _) {},
      child: Text(
        initial,
        style: TextStyle(
          fontSize: radius * 0.8 ,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }
}