import 'package:flutter/material.dart';

/// The places in the app, in the order the rail lists them.
enum AppArea {
  home(label: 'Home', icon: Icons.home_rounded),
  songs(label: 'Songs', icon: Icons.queue_music_rounded),
  practice(label: 'Practice', icon: Icons.speed_rounded),
  build(label: 'Build', icon: Icons.dashboard_customize_rounded),
  create(label: 'Create', icon: Icons.auto_awesome_rounded),
  library(label: 'Library', icon: Icons.collections_bookmark_rounded);

  const AppArea({required this.label, required this.icon});

  final String label;
  final IconData icon;
}
