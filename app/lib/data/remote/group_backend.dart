import 'group_models.dart';

/// Server side of profiles and groups. Supabase in the app, a fake in tests.
///
/// Every call needs a connection and throws [GroupException] with a Dutch
/// message when it fails.
abstract interface class GroupBackend {
  /// Anonymous sign-in on first use; afterwards the saved session. Returns the user id.
  Future<String> ensureSignedIn();

  Future<void> saveProfile(Profile profile);

  Future<Group> createGroup({
    required String name,
    required String areaId,
    DateTime? startsOn,
    DateTime? endsOn,
  });

  Future<Group> joinGroup(String code);

  /// Null when the group no longer exists or you are no longer a member.
  Future<Group?> fetchGroup(String groupId);

  Future<List<GroupMember>> members(String groupId);

  Future<void> leaveGroup(String groupId);

  /// Only for who made the group. Returns the closed group.
  Future<Group> closeGroup(String groupId);

  /// All groups I am (still) a member of, newest first: the group history.
  Future<List<Group>> myGroups();

  /// Per member: totals over the group's period, for the vacation report.
  Future<List<ReportRow>> groupReport(String groupId);
}
