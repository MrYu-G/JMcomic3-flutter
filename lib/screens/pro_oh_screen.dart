import 'package:flutter/material.dart';

import 'pro_screen.dart';

/// The alternate platform keeps the smaller action set with the same lifecycle
/// and feedback ownership as the standard support page.
class ProOhScreen extends StatelessWidget {
  const ProOhScreen({super.key});

  @override
  Widget build(BuildContext context) => const ProScreen(showPatActions: false);
}
