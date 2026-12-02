import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/admin_records.dart';
import '../data/admin_repository.dart';
import '../../listings/presentation/app_config_providers.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(),
);

final adminDashboardStatsProvider = FutureProvider(
  (ref) => ref.watch(adminRepositoryProvider).getDashboardStats(),
);

final superAdminAnalyticsProvider = FutureProvider<SuperAdminAnalyticsData>((
  ref,
) async {
  final platform = await ref
      .watch(adminRepositoryProvider)
      .getPlatformAnalytics();
  final config = await ref.watch(appConfigProvider.future);
  return SuperAdminAnalyticsData(
    platform: platform,
    activeCategories: config.categories.where((item) => item.active).length,
    activeAreas: config.areas.where((item) => item.active).length,
  );
});
