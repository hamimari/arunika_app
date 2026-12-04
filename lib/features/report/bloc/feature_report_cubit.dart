import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class FeatureReportState<T> {
  final T? data;
  final bool failed;

  const FeatureReportState({this.data, this.failed = false});

  bool get loading => data == null && !failed;
}

/// One detail page's data.
class FeatureReportCubit<T> extends Cubit<FeatureReportState<T>> {
  final Future<T> Function() _load;

  FeatureReportCubit(this._load) : super(FeatureReportState<T>());

  Future<void> load() async {
    emit(FeatureReportState<T>());
    try {
      final data = await _load();
      if (!isClosed) emit(FeatureReportState<T>(data: data));
    } catch (e) {
      AppLogger.warning('Report page not loaded', name: 'Report', error: e);
      if (!isClosed) emit(FeatureReportState<T>(failed: true));
    }
  }
}
