import 'package:arunika_app/features/momen/bloc/momen_setup_cubit.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:arunika_app/di/locator.dart';

/// Shows "{Ayah} ingin melihat Momen di HP baru" once per device and session.
class DeviceApprovalListener extends StatefulWidget {
  final Widget child;
  const DeviceApprovalListener({super.key, required this.child});

  @override
  State<DeviceApprovalListener> createState() => _DeviceApprovalListenerState();
}

class _DeviceApprovalListenerState extends State<DeviceApprovalListener> {
  static final _asked = <String>{};
  late final PendingDevices _pending = locator<PendingDevices>();

  @override
  void initState() {
    super.initState();
    _pending.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _pending.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (!mounted) return;
    for (final d in _pending.value) {
      if (_asked.add(d.id)) {
        showDeviceApprovalSheet(context, d);
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<void> showDeviceApprovalSheet(BuildContext context, MomenDeviceInfo device) {
  final setup = context.read<MomenSetupCubit>();
  return showModalBottomSheet<void>(
    context: context,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${device.authorLabel.display} ingin melihat Momen di HP baru', textAlign: TextAlign.center, style: reportText(18, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text('Izinkan hanya kalau HP itu memang milik keluarga Bunda.', textAlign: TextAlign.center, style: reportText(13)),
            const SizedBox(height: 14),
            MomenButton('Izinkan', onTap: () async {
              Navigator.pop(c);
              await setup.approve(device);
            }),
            const SizedBox(height: 8),
            MomenButton('Tolak', primary: false, onTap: () async {
              Navigator.pop(c);
              await setup.reject(device);
            }),
          ],
        ),
      ),
    ),
  );
}
