import 'dart:io';

import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/ui/share_card.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum ShareTarget { wa, social, other }

class ShareCardState extends Equatable {
  final ShareTarget target;
  final CardShape shape;
  final String themeKey;
  final bool showName;
  final bool showSize;
  final bool premium;
  final bool publicCheckOn;
  final bool rendering;
  final String? error;

  const ShareCardState({
    this.target = ShareTarget.wa,
    this.shape = CardShape.sq,
    this.themeKey = 'krem',
    this.showName = true,
    this.showSize = false,
    this.premium = false,
    this.publicCheckOn = true,
    this.rendering = false,
    this.error,
  });

  bool get isPublic => target != ShareTarget.wa;

  /// Whether the privacy check runs before the share sheet.
  bool get needsCheck => isPublic && publicCheckOn;

  ShareCardState copyWith({
    ShareTarget? target,
    CardShape? shape,
    String? themeKey,
    bool? showName,
    bool? showSize,
    bool? publicCheckOn,
    bool? rendering,
    String? error,
    bool clearError = false,
  }) => ShareCardState(
    target: target ?? this.target,
    shape: shape ?? this.shape,
    themeKey: themeKey ?? this.themeKey,
    showName: showName ?? this.showName,
    showSize: showSize ?? this.showSize,
    premium: premium,
    publicCheckOn: publicCheckOn ?? this.publicCheckOn,
    rendering: rendering ?? this.rendering,
    error: clearError ? null : (error ?? this.error),
  );

  @override
  List<Object?> get props => [target, shape, themeKey, showName, showSize, premium, publicCheckOn, rendering, error];
}

class ShareCardCubit extends Cubit<ShareCardState> {
  final MomenEventQueue events;

  /// Shares the rendered file through the OS share sheet.
  final Future<void> Function(File file) share;

  /// Saves the file to the gallery.
  final Future<void> Function(File file) saveToGallery;

  ShareCardCubit({
    required bool premium,
    required bool publicCheckOn,
    required this.events,
    required this.share,
    required this.saveToGallery,
    String initialTheme = 'krem',
  }) : super(ShareCardState(premium: premium, publicCheckOn: publicCheckOn, themeKey: initialTheme));

  static CardShape defaultShape(ShareTarget t) => switch (t) {
    ShareTarget.wa => CardShape.sq,
    ShareTarget.social => CardShape.tall,
    ShareTarget.other => CardShape.port,
  };

  void setTarget(ShareTarget t) => emit(state.copyWith(target: t, shape: defaultShape(t)));
  void setShape(CardShape s) => emit(state.copyWith(shape: s));
  void setTheme(String key) => emit(state.copyWith(themeKey: key));
  void setShowName(bool v) => emit(state.copyWith(showName: v));
  void setShowSize(bool v) => emit(state.copyWith(showSize: v));

  String get destination => switch (state.target) {
    ShareTarget.wa => 'whatsapp',
    ShareTarget.social => 'social',
    ShareTarget.other => 'other',
  };

  /// Hands a rendered card to the share sheet, deletes the temp file, counts it.
  Future<void> shareFile(File file) async {
    emit(state.copyWith(rendering: true, clearError: true));
    try {
      await share(file);
      await events.add('card_shared', {'dest': destination, 'shape': state.shape.name, 'theme': state.themeKey});
    } finally {
      if (file.existsSync()) await file.delete();
      emit(state.copyWith(rendering: false));
    }
  }

  Future<void> saveFile(File file) async {
    emit(state.copyWith(rendering: true, clearError: true));
    try {
      await saveToGallery(file);
      await events.add('card_shared', {'dest': 'gallery', 'shape': state.shape.name, 'theme': state.themeKey});
    } catch (_) {
      emit(state.copyWith(error: 'Belum bisa menyimpan ke galeri. Izinkan akses foto, lalu coba lagi.'));
    } finally {
      if (file.existsSync()) await file.delete();
      emit(state.copyWith(rendering: false));
    }
  }

  static Future<bool> defaultPublicCheck(MomenApi api, String childId) async {
    try {
      return (await api.settings(childId)).publicCheckOn;
    } catch (_) {
      return true;
    }
  }
}
