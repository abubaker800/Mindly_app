import 'package:flutter/material.dart';

import '../../widgets/common/limits_form.dart';

/// Full-screen editor for the daily limit, unlock duration and reels goal.
class LimitsScreen extends StatelessWidget {
  const LimitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manage limits')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: const [LimitsForm()],
      ),
    );
  }
}
