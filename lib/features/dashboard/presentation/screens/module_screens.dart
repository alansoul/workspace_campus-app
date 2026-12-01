import 'package:flutter/material.dart';
import '../../../academics/presentation/screens/campus_academics_screen.dart';
import '../../../chat/presentation/screens/campus_chat_screen.dart';
import '../../../freelance/presentation/screens/campus_freelance_screen.dart';

class DedicatedAcademicsScreen extends StatelessWidget {
  const DedicatedAcademicsScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return CampusAcademicsScreen(initialTab: initialTab);
  }
}

class DedicatedChannelsScreen extends StatelessWidget {
  const DedicatedChannelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CampusChatScreen();
  }
}

class DedicatedFreelanceScreen extends StatelessWidget {
  const DedicatedFreelanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CampusFreelanceScreen();
  }
}