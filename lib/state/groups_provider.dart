import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repos/groups_repository.dart';
import 'dashboard_provider.dart';
import 'db_provider.dart';

final groupsRepositoryProvider = Provider<GroupsRepository>(
  (ref) => GroupsRepository(
    ref.watch(dbProvider),
    ref.watch(congregationsRepositoryProvider),
    ref.watch(syncScribeProvider),
  ),
);
