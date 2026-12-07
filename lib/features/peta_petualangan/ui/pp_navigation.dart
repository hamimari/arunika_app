import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/hunt_repository.dart';
import 'pp_theme.dart';

/// Pushes a screen of the feature on the Belajar tab's own navigator.
Future<T?> ppPush<T>(BuildContext context, String name, Widget page) =>
    Navigator.of(context).push<T>(
      MaterialPageRoute<T>(
        settings: RouteSettings(name: name),
        builder: (_) => page,
      ),
    );

/// Asks the server parent gate when a call needs it.
AskGate askGate(BuildContext context) =>
    () async => context.mounted
    ? locator<ServerParentGate>().ensureToken(context)
    : null;

/// Upgrade offers are only ever reached through the parent gate; no child
/// screen shows a price (design D-LIMITS).
Future<void> openPremium(BuildContext context) async {
  if (await askGate(context)() == null || !context.mounted) return;
  await GoRouter.of(context).push('/premium');
}

/// Shows [child] only after the parent passes the gate; leaving the gate
/// leaves the screen.
class PpGated extends StatefulWidget {
  final WidgetBuilder builder;

  const PpGated({super.key, required this.builder});

  @override
  State<PpGated> createState() => _PpGatedState();
}

class _PpGatedState extends State<PpGated> {
  bool _passed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    if (!mounted) return;
    final token = await locator<ServerParentGate>().ensureToken(context);
    if (!mounted) return;
    if (token == null) {
      Navigator.of(context).pop();
    } else {
      setState(() => _passed = true);
    }
  }

  @override
  Widget build(BuildContext context) => _passed
      ? widget.builder(context)
      : const Scaffold(
          backgroundColor: PpColors.page,
          body: Center(
            child: CircularProgressIndicator(color: PpColors.primary),
          ),
        );
}

/// Loading and "not here any more" states shared by the screens.
class PpStatusPage extends StatelessWidget {
  final String title;
  final String? message;

  const PpStatusPage({super.key, required this.title, this.message});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PpColors.page,
    appBar: ppAppBar(title),
    body: Center(
      child: message == null
          ? const CircularProgressIndicator(color: PpColors.primary)
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                message!,
                textAlign: TextAlign.center,
                style: ppText(15),
              ),
            ),
    ),
  );
}

void ppSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
