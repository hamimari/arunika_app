/// Parameters of the cubit factories registered in the locator.
class HuntEditorArgs {
  final String mapId;
  final String? huntId;
  final bool roleSwap;

  const HuntEditorArgs({
    required this.mapId,
    this.huntId,
    this.roleSwap = false,
  });
}

/// An own hunt ([huntId]) or a received one ([shareId]).
class PlayArgs {
  final String? huntId;
  final String? shareId;

  const PlayArgs({this.huntId, this.shareId})
    : assert((huntId == null) != (shareId == null));
}
