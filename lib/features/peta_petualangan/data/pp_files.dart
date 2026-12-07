import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// `getApplicationSupportDirectory()/pp_media/`: private to the app and
/// outside backups.
Future<Directory> ppMediaRoot() async => Directory(
  p.join((await getApplicationSupportDirectory()).path, 'pp_media'),
);
