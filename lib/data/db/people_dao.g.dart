// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'people_dao.dart';

// ignore_for_file: type=lint
mixin _$PeopleDaoMixin on DatabaseAccessor<AppDatabase> {
  $CongregationsTable get congregations => attachedDatabase.congregations;
  $GroupsTable get groups => attachedDatabase.groups;
  $PeopleTable get people => attachedDatabase.people;
  PeopleDaoManager get managers => PeopleDaoManager(this);
}

class PeopleDaoManager {
  final _$PeopleDaoMixin _db;
  PeopleDaoManager(this._db);
  $$CongregationsTableTableManager get congregations =>
      $$CongregationsTableTableManager(_db.attachedDatabase, _db.congregations);
  $$GroupsTableTableManager get groups =>
      $$GroupsTableTableManager(_db.attachedDatabase, _db.groups);
  $$PeopleTableTableManager get people =>
      $$PeopleTableTableManager(_db.attachedDatabase, _db.people);
}
