import 'package:arunika_app/features/peta_petualangan/render/layer_transition.dart';
import 'package:arunika_app/features/peta_petualangan/render/tilt_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('matrix values', () {
    final m = TiltView.matrix();
    final expected = Matrix4.identity()
      ..setEntry(3, 2, 0.0012)
      ..rotateX(0.80);
    expect(m.storage, expected.storage);
    expect(m.entry(3, 2), closeTo(0.0012 * 0.6967067, 1e-6));
    expect(m.entry(1, 1), closeTo(0.6967067, 1e-6));
    expect(m.entry(2, 1), closeTo(0.7173561, 1e-6));
  });

  testWidgets('toggling keeps the child mounted', (tester) async {
    var inits = 0;
    Widget view(bool enabled) => MaterialApp(
      home: TiltView(
        enabled: enabled,
        sky: true,
        child: _Probe(onInit: () => inits++),
      ),
    );
    Transform tilt() =>
        tester.widget<Transform>(find.byKey(const ValueKey('pp-tilt')));

    await tester.pumpWidget(view(false));
    expect(tilt().transform, Matrix4.identity());
    await tester.pumpWidget(view(true));
    expect(tilt().transform.storage, TiltView.matrix().storage);
    await tester.pumpWidget(view(false));
    expect(inits, 1);
  });

  testWidgets('layer switch zooms to 1.15 and back', (tester) async {
    expect(LayerTransition.scaleAt(0), 1);
    expect(LayerTransition.scaleAt(0.5), closeTo(1.15, 1e-9));
    expect(LayerTransition.scaleAt(1), 1);

    Widget view(String layer) => MaterialApp(
      home: LayerTransition(layerId: layer, child: Text(layer)),
    );
    await tester.pumpWidget(view('luar'));
    await tester.pumpWidget(view('dalam'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('luar'), findsOneWidget);
    expect(find.text('dalam'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('luar'), findsNothing);
  });
}

class _Probe extends StatefulWidget {
  final VoidCallback onInit;
  const _Probe({required this.onInit});

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 10, height: 10);
}
