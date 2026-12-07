import 'package:arunika_app/data/api/category_api.dart';
import 'package:arunika_app/data/repositories/category_repository.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:mocktail/mocktail.dart';

/// `GET /categories` stand-in: returns [rows], or throws when [rows] is null.
class FakeCategoryApi extends Mock implements CategoryApi {
  List<Map<String, dynamic>>? rows;

  FakeCategoryApi([this.rows = const []]);

  @override
  Future<List<dynamic>> getCategories() async {
    final r = rows;
    if (r == null) throw Exception('offline');
    return r;
  }
}

/// Registers a Belajar menu backed by [api] (an empty menu by default, so
/// every card keeps its built-in title and icon).
CategoryRepository registerBelajarMenu([FakeCategoryApi? api]) {
  final repo = CategoryRepository(api ?? FakeCategoryApi());
  locator.registerSingleton<CategoryRepository>(repo);
  return repo;
}
