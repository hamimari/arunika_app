import 'dart:typed_data';

import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/momen/bloc/moment_editor_cubit.dart';
import 'package:arunika_app/features/momen/bloc/moment_timeline_cubit.dart';
import 'package:arunika_app/features/momen/bloc/momen_setup_cubit.dart';
import 'package:arunika_app/features/momen/bloc/quick_save_prompt_cubit.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_media_store.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/drive/drive_auth.dart';
import 'package:arunika_app/features/momen/ui/moment_editor_screen.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Pushes a Momen page on the root navigator (like the other Tumbuh details).
/// The shell's cubits are re-provided, because a root-navigator route is not
/// below the shell's providers.
Future<T?> pushMomen<T>(BuildContext context, Widget page) {
  final growth = context.read<GrowthCubit?>();
  final timeline = context.read<MomentTimelineCubit?>();
  final setup = context.read<MomenSetupCubit?>();
  final prompt = context.read<QuickSavePromptCubit?>();
  return Navigator.of(context, rootNavigator: true).push<T>(
    MaterialPageRoute(
      builder: (_) => MultiBlocProvider(
        providers: [
          if (growth != null) BlocProvider<GrowthCubit>.value(value: growth),
          if (timeline != null) BlocProvider<MomentTimelineCubit>.value(value: timeline),
          if (setup != null) BlocProvider<MomenSetupCubit>.value(value: setup),
          if (prompt != null) BlocProvider<QuickSavePromptCubit>.value(value: prompt),
        ],
        child: page,
      ),
    ),
  );
}

/// Opens the editor for a new moment, or for [existing]. Returns true when saved.
Future<bool> openMomentEditor(
  BuildContext context, {
  Moment? existing,
  EditorPrefill? prefill,
  List<Uint8List> initialPhotos = const [],
}) async {
  final child = await MomenChild.first();
  if (child == null || !context.mounted) return false;
  final content = await locator<MomenContentRepository>().load();
  final connected = await locator<DriveAuth>().isConnected();
  if (!context.mounted) return false;
  final cubit = MomentEditorCubit(
    repo: locator<MomenRepository>(),
    mediaStore: locator<MomenMediaStore>(),
    keyring: locator<MomenKeyring>(),
    events: locator<MomenEventQueue>(),
    child: child,
    driveConnected: () => connected,
    existing: existing,
    prefill: prefill,
  );
  await cubit.init();
  if (initialPhotos.isNotEmpty) {
    await cubit.addPhotos(initialPhotos, fromGallery: prefill?.fromGallery ?? false);
  }
  if (!context.mounted) {
    await cubit.close();
    return false;
  }
  final result = await pushMomen<Object>(
    context,
    BlocProvider.value(
      value: cubit,
      child: MomentEditorScreen(content: content, mediaStore: locator<MomenMediaStore>()),
    ),
  );
  await cubit.close();
  if (result == 'nudge' && context.mounted) await showDriveNudge(context);
  return result != null;
}

/// After the 10th moment with no Drive connected.
Future<void> showDriveNudge(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (c) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Foto Momen belum dicadangkan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text(
            'Kalau HP hilang atau rusak, foto momen ikut hilang. Sambungkan Google Drive supaya foto aman.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          MomenButton('Sambungkan Google Drive', onTap: () async {
            Navigator.pop(c);
            await locator<DriveAuth>().connect();
          }),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Nanti saja')),
        ],
      ),
    ),
  ),
);
