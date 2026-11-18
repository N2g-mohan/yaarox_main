import '../Api_services/api_config.dart';

// ---------------------------------------------------------------------------
// Helper Parsers
// ---------------------------------------------------------------------------

int _parseInt(dynamic value, [int defaultValue = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? defaultValue;
  return defaultValue;
}

double _parseDouble(dynamic value, [double defaultValue = 0.0]) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? defaultValue;
  return defaultValue;
}

DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}

String? _parseProfilePicture(dynamic raw) {
  if (raw == null) return null;
  final str = raw.toString().trim();
  if (str.isEmpty || str == 'null' || str == 'undefined') return null;
  final abs = getAbsoluteImageUrl(str);
  return abs.isNotEmpty ? abs : null;
}

/// ---------------------------------------------------------------------------
/// 1. CHALLENGE TEMPLATE MODEL
/// Matches backend `models/ChallengeTemplate.js`
/// ---------------------------------------------------------------------------

class ChallengeTemplateModel {
  final String id;
  final String title;
  final String category;
  final String description;
  final String difficulty; // easy, medium, hard, expert
  final String type; // fixed, personalized, ai_recommended
  final String status; // draft, published, active, completed, expired, archived
  final int duration;
  final String durationUnit; // hours, days, weeks, monthly
  final String taskMode; // single, daily
  final DateTime? startAt;
  final DateTime? endAt;
  final int totalRoxReward;
  final int totalXpReward;
  final String image;
  final bool isFeatured;
  final int taskCount;

  // Joined/Participation state if provided in overview
  final bool isJoined;
  final String? userStatus; // joined, in_progress, completed, expired, abandoned
  final int completedTaskCount;
  final int totalTaskCount;

  ChallengeTemplateModel({
    required this.id,
    required this.title,
    required this.category,
    this.description = '',
    this.difficulty = 'easy',
    this.type = 'fixed',
    this.status = 'active',
    this.duration = 1,
    this.durationUnit = 'days',
    this.taskMode = 'single',
    this.startAt,
    this.endAt,
    this.totalRoxReward = 0,
    this.totalXpReward = 0,
    this.image = '',
    this.isFeatured = false,
    this.taskCount = 0,
    this.isJoined = false,
    this.userStatus,
    this.completedTaskCount = 0,
    this.totalTaskCount = 0,
  });

  factory ChallengeTemplateModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['challengeId'] ?? json['_id'] ?? json['id'] ?? '';
    final isJoined = json['isJoined'] == true || json['userStatus'] != null;

    return ChallengeTemplateModel(
      id: rawId.toString(),
      title: json['title']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      difficulty: json['difficulty']?.toString().toLowerCase() ?? 'easy',
      type: json['type']?.toString() ?? 'fixed',
      status: json['status']?.toString() ?? 'active',
      duration: _parseInt(json['duration'], 1),
      durationUnit: json['durationUnit']?.toString() ?? 'days',
      taskMode: json['taskMode']?.toString() ?? 'single',
      startAt: _parseDateTime(json['startAt']),
      endAt: _parseDateTime(json['endAt']),
      totalRoxReward: _parseInt(json['totalRoxReward'] ?? json['totalCoins'] ?? json['roxReward']),
      totalXpReward: _parseInt(json['totalXpReward'] ?? json['xpReward']),
      image: json['image']?.toString() ?? '',
      isFeatured: json['isFeatured'] == true,
      taskCount: _parseInt(json['taskCount'] ?? json['totalTaskCount']),
      isJoined: isJoined,
      userStatus: json['userStatus']?.toString() ?? json['status']?.toString(),
      completedTaskCount: _parseInt(json['completedTaskCount']),
      totalTaskCount: _parseInt(json['totalTaskCount']),
    );
  }

  double get progressPercentage {
    if (totalTaskCount <= 0) return 0.0;
    return (completedTaskCount / totalTaskCount).clamp(0.0, 1.0);
  }

  bool get isCompleted => userStatus == 'completed' || (totalTaskCount > 0 && completedTaskCount >= totalTaskCount);
}

/// ---------------------------------------------------------------------------
/// 2. CHALLENGE TASK MODEL
/// Matches backend `models/ChallengeTask.js` & `models/UserChallengeTask.js`
/// ---------------------------------------------------------------------------

class TaskUserProgressModel {
  final int current;
  final int target;
  final String status; // locked, available, in_progress, pending_verification, completed, failed
  final DateTime? completedAt;
  final DateTime? verifiedAt;

  TaskUserProgressModel({
    this.current = 0,
    this.target = 1,
    this.status = 'available',
    this.completedAt,
    this.verifiedAt,
  });

  factory TaskUserProgressModel.fromJson(Map<String, dynamic>? json) {
    if (json == null) return TaskUserProgressModel();
    return TaskUserProgressModel(
      current: _parseInt(json['current'] ?? json['currentProgress']),
      target: _parseInt(json['target'] ?? json['targetProgress'], 1),
      status: json['status']?.toString() ?? 'available',
      completedAt: _parseDateTime(json['completedAt']),
      verifiedAt: _parseDateTime(json['verifiedAt']),
    );
  }

  bool get isCompleted => status == 'completed' || current >= target;
  bool get isLocked => status == 'locked';
  bool get isPendingVerification => status == 'pending_verification';
}

class ChallengeTaskModel {
  final String taskId;
  final String type; // PROFILE_NAME, CREATE_POST, QUIZ_COMPLETE, DAILY_CHECKIN, etc.
  final String title;
  final String description;
  final int target;
  final String unit;
  final int roxReward;
  final int xpReward;
  final bool isRequired;
  final int order;
  final TaskUserProgressModel userProgress;

  ChallengeTaskModel({
    required this.taskId,
    required this.type,
    required this.title,
    this.description = '',
    this.target = 1,
    this.unit = 'count',
    this.roxReward = 0,
    this.xpReward = 0,
    this.isRequired = true,
    this.order = 0,
    TaskUserProgressModel? userProgress,
  }) : userProgress = userProgress ?? TaskUserProgressModel();

  factory ChallengeTaskModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['taskId'] ?? json['_id'] ?? json['id'] ?? '';
    return ChallengeTaskModel(
      taskId: rawId.toString(),
      type: json['type']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      target: _parseInt(json['target'] ?? json['targetProgress'], 1),
      unit: json['unit']?.toString() ?? 'count',
      roxReward: _parseInt(json['roxReward']),
      xpReward: _parseInt(json['xpReward']),
      isRequired: json['isRequired'] != false,
      order: _parseInt(json['order']),
      userProgress: json['userProgress'] is Map<String, dynamic>
          ? TaskUserProgressModel.fromJson(json['userProgress'])
          : TaskUserProgressModel(
              current: _parseInt(json['currentProgress']),
              target: _parseInt(json['targetProgress'] ?? json['target'], 1),
              status: json['status']?.toString() ?? 'available',
              completedAt: _parseDateTime(json['completedAt']),
              verifiedAt: _parseDateTime(json['verifiedAt']),
            ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 3. USER CHALLENGE PARTICIPATION MODEL
/// Matches backend `models/UserChallenge.js`
/// ---------------------------------------------------------------------------

class UserParticipationModel {
  final bool isJoined;
  final String? status; // joined, in_progress, completed, expired, abandoned
  final DateTime? joinedAt;
  final DateTime? expiresAt;
  final DateTime? completedAt;
  final int completedTaskCount;
  final int totalTaskCount;
  final int totalRoxEarned;
  final int totalXpEarned;
  final bool rewardClaimed;
  final DateTime? rewardClaimedAt;

  UserParticipationModel({
    this.isJoined = false,
    this.status,
    this.joinedAt,
    this.expiresAt,
    this.completedAt,
    this.completedTaskCount = 0,
    this.totalTaskCount = 0,
    this.totalRoxEarned = 0,
    this.totalXpEarned = 0,
    this.rewardClaimed = false,
    this.rewardClaimedAt,
  });

  factory UserParticipationModel.fromJson(Map<String, dynamic>? json) {
    if (json == null) return UserParticipationModel();
    return UserParticipationModel(
      isJoined: json['isJoined'] == true || json['status'] != null,
      status: json['status']?.toString(),
      joinedAt: _parseDateTime(json['joinedAt']),
      expiresAt: _parseDateTime(json['expiresAt']),
      completedAt: _parseDateTime(json['completedAt']),
      completedTaskCount: _parseInt(json['completedTaskCount']),
      totalTaskCount: _parseInt(json['totalTaskCount']),
      totalRoxEarned: _parseInt(json['totalRoxEarned']),
      totalXpEarned: _parseInt(json['totalXpEarned']),
      rewardClaimed: json['rewardClaimed'] == true,
      rewardClaimedAt: _parseDateTime(json['rewardClaimedAt']),
    );
  }

  double get progressPercentage {
    if (totalTaskCount <= 0) return 0.0;
    return (completedTaskCount / totalTaskCount).clamp(0.0, 1.0);
  }

  bool get isCompleted => status == 'completed' || (totalTaskCount > 0 && completedTaskCount >= totalTaskCount);
}

class ChallengeDetailResult {
  final ChallengeTemplateModel challenge;
  final UserParticipationModel participation;

  ChallengeDetailResult({
    required this.challenge,
    required this.participation,
  });

  factory ChallengeDetailResult.fromJson(Map<String, dynamic> json) {
    return ChallengeDetailResult(
      challenge: ChallengeTemplateModel.fromJson(
        Map<String, dynamic>.from(json['challenge'] ?? {}),
      ),
      participation: UserParticipationModel.fromJson(
        json['participation'] is Map<String, dynamic> ? Map<String, dynamic>.from(json['participation']) : null,
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 4. USER STATS OVERVIEW MODEL
/// Matches backend `getChallengeOverview` response user section
/// ---------------------------------------------------------------------------

class ChallengeOverviewUserData {
  final String userId;
  final String username;
  final String profilePicture;
  final int roxBalance;
  final int xp;
  final int level;
  final List<dynamic> badges;

  ChallengeOverviewUserData({
    required this.userId,
    required this.username,
    this.profilePicture = '',
    this.roxBalance = 0,
    this.xp = 0,
    this.level = 1,
    this.badges = const [],
  });

  factory ChallengeOverviewUserData.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return ChallengeOverviewUserData(userId: '', username: '');
    }
    return ChallengeOverviewUserData(
      userId: json['userId']?.toString() ?? json['_id']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      profilePicture: json['profilePicture']?.toString() ?? '',
      roxBalance: _parseInt(json['roxBalance'] ?? json['coins'] ?? json['tokens']),
      xp: _parseInt(json['xp']),
      level: _parseInt(json['level'], 1),
      badges: (json['badges'] as List<dynamic>?) ?? [],
    );
  }
}

class ChallengeOverviewResult {
  final ChallengeOverviewUserData user;
  final List<ChallengeTemplateModel> challenges;

  ChallengeOverviewResult({
    required this.user,
    required this.challenges,
  });

  factory ChallengeOverviewResult.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] is Map<String, dynamic> ? Map<String, dynamic>.from(json['user']) : null;
    final list = (json['challenges'] as List<dynamic>?)
            ?.map((e) => ChallengeTemplateModel.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        [];

    return ChallengeOverviewResult(
      user: ChallengeOverviewUserData.fromJson(userMap),
      challenges: list,
    );
  }
}

/// ---------------------------------------------------------------------------
/// 5. PERSONALIZED MISSION MODEL
/// Matches backend `models/UserChallenge.js` personalized challenges & service
/// ---------------------------------------------------------------------------

class PersonalizedMissionModel {
  final String type;
  final String title;
  final String description;
  final int target;
  final int roxReward;
  final int xpReward;
  final int currentProgress;
  final bool isCompleted;

  PersonalizedMissionModel({
    required this.type,
    required this.title,
    this.description = '',
    this.target = 1,
    this.roxReward = 0,
    this.xpReward = 0,
    this.currentProgress = 0,
    this.isCompleted = false,
  });

  factory PersonalizedMissionModel.fromJson(Map<String, dynamic> json) {
    final target = _parseInt(json['target'], 1);
    final current = _parseInt(json['currentProgress']);
    final isCompleted = json['isCompleted'] == true || current >= target;

    return PersonalizedMissionModel(
      type: json['type']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      target: target,
      roxReward: _parseInt(json['roxReward']),
      xpReward: _parseInt(json['xpReward']),
      currentProgress: current,
      isCompleted: isCompleted,
    );
  }
}

/// ---------------------------------------------------------------------------
/// 6. TASK VERIFICATION RESULT MODEL
/// Matches backend `verifyTask` response
/// ---------------------------------------------------------------------------

class TaskVerificationResult {
  final bool success;
  final bool verified;
  final int currentProgress;
  final int targetProgress;
  final bool taskCompleted;
  final bool challengeCompleted;
  final int roxEarned;
  final int xpEarned;
  final String message;

  TaskVerificationResult({
    required this.success,
    required this.verified,
    this.currentProgress = 0,
    this.targetProgress = 1,
    this.taskCompleted = false,
    this.challengeCompleted = false,
    this.roxEarned = 0,
    this.xpEarned = 0,
    this.message = '',
  });

  factory TaskVerificationResult.fromJson(Map<String, dynamic> json) {
    return TaskVerificationResult(
      success: json['success'] != false,
      verified: json['verified'] == true || json['taskCompleted'] == true,
      currentProgress: _parseInt(json['currentProgress']),
      targetProgress: _parseInt(json['targetProgress'], 1),
      taskCompleted: json['taskCompleted'] == true,
      challengeCompleted: json['challengeCompleted'] == true,
      roxEarned: _parseInt(json['roxEarned']),
      xpEarned: _parseInt(json['xpEarned']),
      message: json['message']?.toString() ?? '',
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7. 7-DAY CHALLENGE MODELS
/// Matches backend `challengeDailyProgressController.js` & `sevenDayLeaderboardController.js`
/// ---------------------------------------------------------------------------

class SevenDayTaskModel {
  final String taskId;
  final String type;
  final String title;
  final String description;
  final int currentProgress;
  final int targetProgress;
  final String status;
  final int roxReward;
  final int xpReward;

  SevenDayTaskModel({
    required this.taskId,
    required this.type,
    required this.title,
    this.description = '',
    this.currentProgress = 0,
    this.targetProgress = 1,
    this.status = 'available',
    this.roxReward = 0,
    this.xpReward = 0,
  });

  factory SevenDayTaskModel.fromJson(Map<String, dynamic> json) {
    final taskObj = json['taskId'] is Map<String, dynamic> ? json['taskId'] : json;
    return SevenDayTaskModel(
      taskId: (taskObj['_id'] ?? taskObj['taskId'] ?? json['_id'] ?? '').toString(),
      type: taskObj['type']?.toString() ?? json['type']?.toString() ?? '',
      title: taskObj['title']?.toString() ?? json['title']?.toString() ?? '',
      description: taskObj['description']?.toString() ?? json['description']?.toString() ?? '',
      currentProgress: _parseInt(json['currentProgress']),
      targetProgress: _parseInt(json['targetProgress'] ?? taskObj['target'], 1),
      status: json['status']?.toString() ?? 'available',
      roxReward: _parseInt(taskObj['roxReward'] ?? json['roxReward']),
      xpReward: _parseInt(taskObj['xpReward'] ?? json['xpReward']),
    );
  }

  bool get isCompleted => status == 'completed' || currentProgress >= targetProgress;
}

class SevenDayDaySummary {
  final int dayNumber;
  final String status; // completed, missed, pending, locked, in_progress
  final bool isCompleted;
  final DateTime? completedAt;

  SevenDayDaySummary({
    required this.dayNumber,
    this.status = 'pending',
    this.isCompleted = false,
    this.completedAt,
  });

  factory SevenDayDaySummary.fromJson(Map<String, dynamic> json) {
    return SevenDayDaySummary(
      dayNumber: _parseInt(json['dayNumber'], 1),
      status: json['status']?.toString() ?? 'pending',
      isCompleted: json['isCompleted'] == true || json['status'] == 'completed',
      completedAt: _parseDateTime(json['completedAt']),
    );
  }
}

class SevenDayProgressResult {
  final int currentDay;
  final int totalDays;
  final int completedDays;
  final int missedDays;
  final int pendingDays;
  final bool allDaysCompleted;
  final bool eligibleForCompletion;
  final bool rewardClaimed;
  final List<SevenDayDaySummary> dailySummary;
  final List<SevenDayTaskModel> currentDayTasks;

  SevenDayProgressResult({
    this.currentDay = 1,
    this.totalDays = 7,
    this.completedDays = 0,
    this.missedDays = 0,
    this.pendingDays = 7,
    this.allDaysCompleted = false,
    this.eligibleForCompletion = false,
    this.rewardClaimed = false,
    this.dailySummary = const [],
    this.currentDayTasks = const [],
  });

  factory SevenDayProgressResult.fromJson(Map<String, dynamic> json) {
    final list = (json['dailySummary'] as List<dynamic>?)
            ?.map((e) => SevenDayDaySummary.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        [];

    final tasks = (json['currentDayTasks'] ?? json['dayProgress']?['currentDayTasks'] as List<dynamic>?)
            ?.map((e) => SevenDayTaskModel.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        [];

    return SevenDayProgressResult(
      currentDay: _parseInt(json['currentDay'] ?? json['dayNumber'], 1),
      totalDays: _parseInt(json['totalDays'], 7),
      completedDays: _parseInt(json['completedDays']),
      missedDays: _parseInt(json['missedDays']),
      pendingDays: _parseInt(json['pendingDays'], 7),
      allDaysCompleted: json['allDaysCompleted'] == true,
      eligibleForCompletion: json['eligibleForCompletion'] == true,
      rewardClaimed: json['rewardClaimed'] == true,
      dailySummary: list,
      currentDayTasks: tasks,
    );
  }
}

class SevenDayLeaderboardEntry {
  final int rank;
  final String userId;
  final String username;
  final String fullName;
  final String? profilePicture;
  final int completedDays;
  final double percentage;
  final DateTime? lastCompletedAt;
  final bool isYou;

  SevenDayLeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.username,
    required this.fullName,
    this.profilePicture,
    this.completedDays = 0,
    this.percentage = 0.0,
    this.lastCompletedAt,
    this.isYou = false,
  });

  factory SevenDayLeaderboardEntry.fromJson(Map<String, dynamic> json, [String currentUserId = '']) {
    final userObj = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : (json['userId'] is Map<String, dynamic> ? json['userId'] as Map<String, dynamic> : null);

    final rawUserId = (userObj?['_id'] ?? userObj?['id'] ?? json['userId'] ?? json['id'] ?? '').toString();
    final rawUsername = (userObj?['username'] ?? json['username'] ?? 'User').toString();
    final rawFullName = (userObj?['fullName'] ?? userObj?['name'] ?? json['fullName'] ?? json['name'] ?? rawUsername).toString();
    final rawPic = userObj?['profilePicture'] ?? userObj?['avatar'] ?? userObj?['avatarUrl'] ?? json['profilePicture'] ?? json['avatar'];

    return SevenDayLeaderboardEntry(
      rank: _parseInt(json['rank'], 1),
      userId: rawUserId,
      username: rawUsername,
      fullName: rawFullName,
      profilePicture: _parseProfilePicture(rawPic),
      completedDays: _parseInt(json['completedDays']),
      percentage: _parseDouble(json['percentage'] ?? json['completionPercentage']),
      lastCompletedAt: _parseDateTime(json['lastCompletedAt']),
      isYou: currentUserId.isNotEmpty && rawUserId == currentUserId,
    );
  }
}

/// ---------------------------------------------------------------------------
/// 8. MONTHLY CHALLENGE MODELS (Exactly 30 Days)
/// Matches backend `monthlyChallengeController.js`
/// ---------------------------------------------------------------------------

class MonthlyDaySummary {
  final int dayNumber;
  final String status; // completed, missed, pending, active, locked
  final bool isCompleted;
  final DateTime? completedAt;

  MonthlyDaySummary({
    required this.dayNumber,
    this.status = 'pending',
    this.isCompleted = false,
    this.completedAt,
  });

  factory MonthlyDaySummary.fromJson(Map<String, dynamic> json) {
    return MonthlyDaySummary(
      dayNumber: _parseInt(json['dayNumber'] ?? json['day'], 1),
      status: json['status']?.toString() ?? 'pending',
      isCompleted: json['isCompleted'] == true || json['status'] == 'completed',
      completedAt: _parseDateTime(json['completedAt']),
    );
  }
}

class MonthlyProgressResult {
  final int currentDay;
  final int totalDays;
  final int completedDays;
  final int missedDays;
  final int pendingDays;
  final bool allDaysCompleted;
  final bool challengeWindowExpired;
  final bool eligibleForCompletion;
  final bool rewardClaimed;
  final DateTime? startAt;
  final DateTime? endAt;
  final List<MonthlyDaySummary> days;

  MonthlyProgressResult({
    this.currentDay = 1,
    this.totalDays = 30,
    this.completedDays = 0,
    this.missedDays = 0,
    this.pendingDays = 30,
    this.allDaysCompleted = false,
    this.challengeWindowExpired = false,
    this.eligibleForCompletion = false,
    this.rewardClaimed = false,
    this.startAt,
    this.endAt,
    this.days = const [],
  });

  factory MonthlyProgressResult.fromJson(Map<String, dynamic> json) {
    final dayList = (json['days'] as List<dynamic>?)
            ?.map((e) => MonthlyDaySummary.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        [];

    return MonthlyProgressResult(
      currentDay: _parseInt(json['currentDay'], 1),
      totalDays: _parseInt(json['totalDays'], 30),
      completedDays: _parseInt(json['completedDays']),
      missedDays: _parseInt(json['missedDays']),
      pendingDays: _parseInt(json['pendingDays'], 30),
      allDaysCompleted: json['allDaysCompleted'] == true,
      challengeWindowExpired: json['challengeWindowExpired'] == true,
      eligibleForCompletion: json['eligibleForCompletion'] == true,
      rewardClaimed: json['rewardClaimed'] == true,
      startAt: _parseDateTime(json['startAt']),
      endAt: _parseDateTime(json['endAt']),
      days: dayList,
    );
  }
}

/// ---------------------------------------------------------------------------
/// 9. LEADERBOARD & RANK MODELS
/// Matches backend `leaderboardController.js`
/// ---------------------------------------------------------------------------

class LeaderboardEntryModel {
  final int rank;
  final String userId;
  final String username;
  final String fullName;
  final String? profilePicture;
  final int roxEarned;
  final int xpEarned;
  final int completedTaskCount;
  final int totalTaskCount;
  final double percentage;
  final DateTime? lastCompletedAt;
  final bool isYou;

  LeaderboardEntryModel({
    required this.rank,
    required this.userId,
    required this.username,
    required this.fullName,
    this.profilePicture,
    this.roxEarned = 0,
    this.xpEarned = 0,
    this.completedTaskCount = 0,
    this.totalTaskCount = 0,
    this.percentage = 0.0,
    this.lastCompletedAt,
    this.isYou = false,
  });

  factory LeaderboardEntryModel.fromJson(Map<String, dynamic> json, [String currentUserId = '']) {
    final userObj = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : (json['userId'] is Map<String, dynamic> ? json['userId'] as Map<String, dynamic> : null);

    final rawUserId = (userObj?['_id'] ?? userObj?['id'] ?? json['userId'] ?? json['_id'] ?? json['id'] ?? '').toString();
    final rawUsername = (userObj?['username'] ?? json['username'] ?? 'User').toString();
    final rawFullName = (userObj?['fullName'] ?? userObj?['name'] ?? json['fullName'] ?? json['name'] ?? rawUsername).toString();
    final rawPic = userObj?['profilePicture'] ?? userObj?['avatar'] ?? userObj?['avatarUrl'] ?? json['profilePicture'] ?? json['avatar'];

    return LeaderboardEntryModel(
      rank: _parseInt(json['rank'], 1),
      userId: rawUserId,
      username: rawUsername,
      fullName: rawFullName,
      profilePicture: _parseProfilePicture(rawPic),
      roxEarned: _parseInt(json['totalRoxEarned'] ?? json['roxEarned'] ?? json['points'] ?? json['coins']),
      xpEarned: _parseInt(json['totalXpEarned'] ?? json['xpEarned'] ?? json['xp']),
      completedTaskCount: _parseInt(json['completedTaskCount'] ?? json['completedDays']),
      totalTaskCount: _parseInt(json['totalTaskCount'] ?? json['totalDays'] ?? 30),
      percentage: _parseDouble(json['percentage'] ?? json['completionPercentage']),
      lastCompletedAt: _parseDateTime(json['lastCompletedAt'] ?? json['completedAt']),
      isYou: currentUserId.isNotEmpty && rawUserId == currentUserId,
    );
  }
}

class UserRankModel {
  final int rank;
  final String userId;
  final String username;
  final String fullName;
  final String? profilePicture;
  final int roxEarned;
  final int xpEarned;
  final int completedTaskCount;
  final int totalTaskCount;
  final double percentage;

  UserRankModel({
    required this.rank,
    required this.userId,
    required this.username,
    required this.fullName,
    this.profilePicture,
    this.roxEarned = 0,
    this.xpEarned = 0,
    this.completedTaskCount = 0,
    this.totalTaskCount = 0,
    this.percentage = 0.0,
  });

  factory UserRankModel.fromJson(Map<String, dynamic> json) {
    final userObj = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : (json['userId'] is Map<String, dynamic> ? json['userId'] as Map<String, dynamic> : null);

    final rawUserId = (userObj?['_id'] ?? userObj?['id'] ?? json['userId'] ?? json['_id'] ?? '').toString();
    final rawUsername = (userObj?['username'] ?? json['username'] ?? 'You').toString();
    final rawFullName = (userObj?['fullName'] ?? userObj?['name'] ?? json['fullName'] ?? json['name'] ?? rawUsername).toString();
    final rawPic = userObj?['profilePicture'] ?? userObj?['avatar'] ?? userObj?['avatarUrl'] ?? json['profilePicture'] ?? json['avatar'];

    return UserRankModel(
      rank: _parseInt(json['rank'], 1),
      userId: rawUserId,
      username: rawUsername,
      fullName: rawFullName,
      profilePicture: _parseProfilePicture(rawPic),
      roxEarned: _parseInt(json['totalRoxEarned'] ?? json['roxEarned'] ?? json['coins']),
      xpEarned: _parseInt(json['totalXpEarned'] ?? json['xpEarned'] ?? json['xp']),
      completedTaskCount: _parseInt(json['completedTaskCount'] ?? json['completedDays']),
      totalTaskCount: _parseInt(json['totalTaskCount'] ?? 7),
      percentage: _parseDouble(json['percentage'] ?? json['completionPercentage']),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 10. WINNER MODELS
/// Matches backend `winnerController.js` (challenge, weekly, monthly, highest_streak, luckiest, top_creator)
/// ---------------------------------------------------------------------------

class WinnerDataModel {
  final String? id;
  final String winnerType;
  final String userId;
  final String username;
  final String fullName;
  final String? profilePicture;
  final int roxReward;
  final int xpReward;
  final DateTime? selectedAt;
  final int? streak;
  final String? prizeText;

  WinnerDataModel({
    this.id,
    required this.winnerType,
    required this.userId,
    required this.username,
    required this.fullName,
    this.profilePicture,
    this.roxReward = 0,
    this.xpReward = 0,
    this.selectedAt,
    this.streak,
    this.prizeText,
  });

  factory WinnerDataModel.fromJson(Map<String, dynamic> json) {
    final userObj = json['userId'] is Map<String, dynamic>
        ? json['userId'] as Map<String, dynamic>
        : (json['user'] is Map<String, dynamic> ? json['user'] as Map<String, dynamic> : json);

    final rawUserId = (userObj['_id'] ?? userObj['id'] ?? json['userId'] ?? '').toString();
    final rawUsername = (userObj['username'] ?? json['username'] ?? 'Winner').toString();
    final rawFullName = (userObj['fullName'] ?? userObj['name'] ?? json['fullName'] ?? json['name'] ?? rawUsername).toString();
    final rawPic = userObj['profilePicture'] ?? userObj['avatar'] ?? userObj['avatarUrl'] ?? json['profilePicture'] ?? json['avatar'];

    return WinnerDataModel(
      id: json['_id']?.toString() ?? json['id']?.toString(),
      winnerType: json['winnerType']?.toString() ?? 'challenge',
      userId: rawUserId,
      username: rawUsername,
      fullName: rawFullName,
      profilePicture: _parseProfilePicture(rawPic),
      roxReward: _parseInt(json['roxReward'] ?? json['rewardRox'] ?? json['coins']),
      xpReward: _parseInt(json['xpReward'] ?? json['rewardXp'] ?? json['xp']),
      selectedAt: _parseDateTime(json['selectedAt'] ?? json['createdAt']),
      streak: json['streak'] is int ? json['streak'] : null,
      prizeText: json['prizeText']?.toString() ?? (json['roxReward'] != null ? '${json['roxReward']} ROX' : null),
    );
  }
}

class ChallengeWinnerResult {
  final bool hasWinner;
  final WinnerDataModel? winner;

  ChallengeWinnerResult({
    required this.hasWinner,
    this.winner,
  });

  factory ChallengeWinnerResult.fromJson(Map<String, dynamic> json) {
    final hasWinner = json['hasWinner'] == true || json['winner'] != null;
    final winnerMap = json['winner'] is Map<String, dynamic> ? Map<String, dynamic>.from(json['winner']) : null;

    return ChallengeWinnerResult(
      hasWinner: hasWinner,
      winner: winnerMap != null ? WinnerDataModel.fromJson(winnerMap) : null,
    );
  }
}

/// ---------------------------------------------------------------------------
/// 11. QUIZ MODELS
/// Matches backend `quizController.js`
/// ---------------------------------------------------------------------------

class QuizQuestionModel {
  final String questionId;
  final String question;
  final List<String> options;

  QuizQuestionModel({
    required this.questionId,
    required this.question,
    required this.options,
  });

  factory QuizQuestionModel.fromJson(Map<String, dynamic> json) {
    return QuizQuestionModel(
      questionId: (json['questionId'] ?? json['_id'] ?? '').toString(),
      question: json['question']?.toString() ?? '',
      options: (json['options'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
    );
  }
}

class QuizStartResult {
  final String attemptId;
  final String challengeId;
  final List<QuizQuestionModel> questions;

  QuizStartResult({
    required this.attemptId,
    required this.challengeId,
    required this.questions,
  });

  factory QuizStartResult.fromJson(Map<String, dynamic> json) {
    final list = (json['questions'] as List<dynamic>?)
            ?.map((e) => QuizQuestionModel.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        [];
    return QuizStartResult(
      attemptId: (json['attemptId'] ?? json['_id'] ?? '').toString(),
      challengeId: json['challengeId']?.toString() ?? '',
      questions: list,
    );
  }
}

class QuizSubmitResult {
  final int score;
  final int totalQuestions;
  final bool passed;
  final int roxEarned;
  final int xpEarned;
  final String message;

  QuizSubmitResult({
    this.score = 0,
    this.totalQuestions = 0,
    this.passed = false,
    this.roxEarned = 0,
    this.xpEarned = 0,
    this.message = '',
  });

  factory QuizSubmitResult.fromJson(Map<String, dynamic> json) {
    return QuizSubmitResult(
      score: _parseInt(json['score']),
      totalQuestions: _parseInt(json['totalQuestions']),
      passed: json['passed'] == true,
      roxEarned: _parseInt(json['roxEarned']),
      xpEarned: _parseInt(json['xpEarned']),
      message: json['message']?.toString() ?? '',
    );
  }
}
