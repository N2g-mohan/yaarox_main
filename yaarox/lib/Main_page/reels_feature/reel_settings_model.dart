class ReelSettingsModel {
  ReelSettingsModel({
    this.caption = '',
    this.location = '',
    this.tags = '',
    this.privacy = 'Public',
    this.allowComments = true,
    this.hideLikes = false,
    this.allowRemix = true,
    this.allowDownload = true,
    this.allowDuet = true,
    this.uploadHD = true,
    this.saveDraft = false,
    this.schedulePost = false,
    this.scheduledAt,
    this.speed = 1.0,
    this.muteOriginalAudio = false,
    this.originalAudioVolume = 1.0,
    this.musicVolume = 0.8,
    this.fadeIn = false,
    this.fadeOut = false,
    this.selectedMusic,
    this.selectedMusicPath,
    this.thumbnailPath,
    this.editSessionId,
  });

  String caption;
  String location;
  String tags;
  String privacy;

  bool allowComments;
  bool hideLikes;
  bool allowRemix;
  bool allowDownload;
  bool allowDuet;

  bool uploadHD;
  bool saveDraft;
  bool schedulePost;

  DateTime? scheduledAt;

  double speed;
  bool muteOriginalAudio;
  double originalAudioVolume;
  double musicVolume;

  bool fadeIn;
  bool fadeOut;

  String? selectedMusic;
  String? selectedMusicPath;
  String? thumbnailPath;
  String? editSessionId;

  ReelSettingsModel copyWith({
    String? caption,
    String? location,
    String? tags,
    String? privacy,
    bool? allowComments,
    bool? hideLikes,
    bool? allowRemix,
    bool? allowDownload,
    bool? allowDuet,
    bool? uploadHD,
    bool? saveDraft,
    bool? schedulePost,
    DateTime? scheduledAt,
    double? speed,
    bool? muteOriginalAudio,
    double? originalAudioVolume,
    double? musicVolume,
    bool? fadeIn,
    bool? fadeOut,
    String? selectedMusic,
    String? selectedMusicPath,
    String? thumbnailPath,
    String? editSessionId,
    bool clearScheduledAt = false,
    bool clearMusic = false,
    bool clearThumbnail = false,
  }) {
    return ReelSettingsModel(
      caption: caption ?? this.caption,
      location: location ?? this.location,
      tags: tags ?? this.tags,
      privacy: privacy ?? this.privacy,
      allowComments: allowComments ?? this.allowComments,
      hideLikes: hideLikes ?? this.hideLikes,
      allowRemix: allowRemix ?? this.allowRemix,
      allowDownload: allowDownload ?? this.allowDownload,
      allowDuet: allowDuet ?? this.allowDuet,
      uploadHD: uploadHD ?? this.uploadHD,
      saveDraft: saveDraft ?? this.saveDraft,
      schedulePost: schedulePost ?? this.schedulePost,
      scheduledAt: clearScheduledAt ? null : scheduledAt ?? this.scheduledAt,
      speed: speed ?? this.speed,
      muteOriginalAudio: muteOriginalAudio ?? this.muteOriginalAudio,
      originalAudioVolume: originalAudioVolume ?? this.originalAudioVolume,
      musicVolume: musicVolume ?? this.musicVolume,
      fadeIn: fadeIn ?? this.fadeIn,
      fadeOut: fadeOut ?? this.fadeOut,
      selectedMusic: clearMusic ? null : selectedMusic ?? this.selectedMusic,
      selectedMusicPath: clearMusic
          ? null
          : selectedMusicPath ?? this.selectedMusicPath,
      thumbnailPath: clearThumbnail
          ? null
          : thumbnailPath ?? this.thumbnailPath,
      editSessionId: editSessionId ?? this.editSessionId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'caption': caption,
      'location': location,
      'tags': tags,
      'privacy': privacy,
      'allowComments': allowComments,
      'hideLikes': hideLikes,
      'allowRemix': allowRemix,
      'allowDownload': allowDownload,
      'allowDuet': allowDuet,
      'uploadHD': uploadHD,
      'saveDraft': saveDraft,
      'schedulePost': schedulePost,
      'scheduledAt': scheduledAt?.toIso8601String(),
      'speed': speed,
      'muteOriginalAudio': muteOriginalAudio,
      'originalAudioVolume': originalAudioVolume,
      'musicVolume': musicVolume,
      'fadeIn': fadeIn,
      'fadeOut': fadeOut,
      'selectedMusic': selectedMusic,
      'selectedMusicPath': selectedMusicPath,
      'thumbnailPath': thumbnailPath,
      'editSessionId': editSessionId,
    };
  }

  factory ReelSettingsModel.fromJson(Map<String, dynamic> json) {
    return ReelSettingsModel(
      caption: json['caption']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      tags: json['tags']?.toString() ?? '',
      privacy: json['privacy']?.toString() ?? 'Public',
      allowComments: _toBool(json['allowComments'], true),
      hideLikes: _toBool(json['hideLikes'], false),
      allowRemix: _toBool(json['allowRemix'], true),
      allowDownload: _toBool(json['allowDownload'], true),
      allowDuet: _toBool(json['allowDuet'], true),
      uploadHD: _toBool(json['uploadHD'], true),
      saveDraft: _toBool(json['saveDraft'], false),
      schedulePost: _toBool(json['schedulePost'], false),
      scheduledAt: DateTime.tryParse(json['scheduledAt']?.toString() ?? ''),
      speed: _toDouble(json['speed'], 1),
      muteOriginalAudio: _toBool(json['muteOriginalAudio'], false),
      originalAudioVolume: _toDouble(
        json['originalAudioVolume'],
        1,
      ).clamp(0.0, 1.0),
      musicVolume: _toDouble(json['musicVolume'], 0.8).clamp(0.0, 1.0),
      fadeIn: _toBool(json['fadeIn'], false),
      fadeOut: _toBool(json['fadeOut'], false),
      selectedMusic: json['selectedMusic']?.toString(),
      selectedMusicPath: json['selectedMusicPath']?.toString(),
      thumbnailPath: json['thumbnailPath']?.toString(),
      editSessionId: json['editSessionId']?.toString(),
    );
  }

  static bool _toBool(dynamic initialValue, bool fallback) {
    if (initialValue is bool) return initialValue;

    final normalized = initialValue?.toString().toLowerCase();

    if (normalized == 'true') return true;
    if (normalized == 'false') return false;

    return fallback;
  }

  static double _toDouble(dynamic initialValue, double fallback) {
    if (initialValue is num) return initialValue.toDouble();

    return double.tryParse(initialValue?.toString() ?? '') ?? fallback;
  }
}
