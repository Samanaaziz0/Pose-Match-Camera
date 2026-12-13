import '../pose/pose_math.dart';
import '../pose/pose_models.dart';
import '../pose/session_controller.dart';

class AppSettings {
  bool onboarded = false;
  bool guest = false;
  bool voiceEnabled = true;
  double voiceVolume = 1;
  double voiceRate = 0.48;
  bool frontCamera = true;
  bool highQuality = false;
  bool autoCapture = true;
  bool showSkeleton = true;
  bool showOverlay = true;
  double overlayOpacity = 0.9;
  bool mirrorPose = false;
  int countdown = 3;
  double normalThreshold = 60;
  double smartThreshold = 80;
  Strictness strictness = Strictness.balanced;
  int theme = 0; // 0 system, 1 light, 2 dark
  bool cloudBackup = false;
  String displayName = '';
  String avatarFile = '';

  Map<String, dynamic> toJson() => {
        'onboarded': onboarded,
        'guest': guest,
        'voiceEnabled': voiceEnabled,
        'voiceVolume': voiceVolume,
        'voiceRate': voiceRate,
        'frontCamera': frontCamera,
        'highQuality': highQuality,
        'autoCapture': autoCapture,
        'showSkeleton': showSkeleton,
        'showOverlay': showOverlay,
        'overlayOpacity': overlayOpacity,
        'mirrorPose': mirrorPose,
        'countdown': countdown,
        'normalThreshold': normalThreshold,
        'smartThreshold': smartThreshold,
        'strictness': strictness.name,
        'theme': theme,
        'cloudBackup': cloudBackup,
        'displayName': displayName,
        'avatarFile': avatarFile,
      };

  static AppSettings fromJson(Map<String, dynamic> j) {
    final s = AppSettings();
    bool b(String k, bool d) => j[k] as bool? ?? d;
    double n(String k, double d) => (j[k] as num?)?.toDouble() ?? d;
    s.onboarded = b('onboarded', s.onboarded);
    s.guest = b('guest', s.guest);
    s.voiceEnabled = b('voiceEnabled', true);
    s.voiceVolume = n('voiceVolume', s.voiceVolume);
    s.voiceRate = n('voiceRate', s.voiceRate);
    s.frontCamera = b('frontCamera', s.frontCamera);
    s.highQuality = b('highQuality', s.highQuality);
    s.autoCapture = b('autoCapture', s.autoCapture);
    s.showSkeleton = b('showSkeleton', s.showSkeleton);
    s.showOverlay = b('showOverlay', s.showOverlay);
    s.overlayOpacity = n('overlayOpacity', s.overlayOpacity);
    s.mirrorPose = b('mirrorPose', s.mirrorPose);
    s.countdown = n('countdown', 3).toInt();
    s.normalThreshold = n('normalThreshold', 60);
    s.smartThreshold = n('smartThreshold', 80);
    s.strictness = Strictness.values.firstWhere(
        (e) => e.name == j['strictness'],
        orElse: () => Strictness.balanced);
    s.theme = n('theme', 0).toInt();
    s.cloudBackup = b('cloudBackup', s.cloudBackup);
    s.displayName = j['displayName'] as String? ?? '';
    s.avatarFile = j['avatarFile'] as String? ?? '';
    return s;
  }
}

const categories = ['General', 'Portrait', 'Full body', 'Casual', 'Formal', 'Fun'];

class Inspiration {
  Inspiration({
    required this.id,
    required this.file,
    required this.title,
    required this.category,
    required this.pose,
    required this.createdAt,
    this.favorite = false,
  });

  final String id;
  final String file;
  String title;
  String category;
  final PoseData pose;
  final DateTime createdAt;
  bool favorite;

  Map<String, dynamic> toJson() => {
        'id': id,
        'file': file,
        'title': title,
        'category': category,
        'pose': pose.toJson(),
        'createdAt': createdAt.toIso8601String(),
        'favorite': favorite,
      };

  factory Inspiration.fromJson(Map<String, dynamic> j) => Inspiration(
        id: j['id'] as String,
        file: j['file'] as String,
        title: j['title'] as String,
        category: j['category'] as String,
        pose: PoseData.fromJson(j['pose'] as Map<String, dynamic>),
        createdAt: DateTime.parse(j['createdAt'] as String),
        favorite: j['favorite'] as bool? ?? false,
      );
}

Map<String, double> _anglesToJson(Map<Feature, double> m) =>
    {for (final e in m.entries) e.key.name: e.value};

Map<Feature, double> _anglesFromJson(Map<String, dynamic>? j) => {
      for (final f in Feature.values)
        if (j != null && j[f.name] != null) f: (j[f.name] as num).toDouble(),
    };

class Photo {
  Photo({
    required this.id,
    required this.file,
    required this.inspirationId,
    required this.sessionId,
    required this.mode,
    required this.score,
    required this.fullMatch,
    required this.target,
    required this.user,
    required this.createdAt,
    this.favorite = false,
    this.album = '',
    this.ai = false,
  });

  final String id;
  final String file;
  final String inspirationId;
  final String sessionId;
  final CaptureMode mode;
  final double score;
  final bool fullMatch;
  final Map<Feature, double> target;
  final Map<Feature, double> user;
  final DateTime createdAt;
  bool favorite;
  String album;
  final bool ai;

  /// A quick photo taken during a Smart Capture session (not the AI photo).
  bool get quick => mode == CaptureMode.smart && !ai;

  Map<String, dynamic> toJson() => {
        'id': id,
        'file': file,
        'inspirationId': inspirationId,
        'sessionId': sessionId,
        'mode': mode.name,
        'score': score,
        'fullMatch': fullMatch,
        'target': _anglesToJson(target),
        'user': _anglesToJson(user),
        'createdAt': createdAt.toIso8601String(),
        'favorite': favorite,
        'album': album,
        'ai': ai,
      };

  factory Photo.fromJson(Map<String, dynamic> j) => Photo(
        id: j['id'] as String,
        file: j['file'] as String,
        inspirationId: j['inspirationId'] as String,
        sessionId: j['sessionId'] as String,
        mode: CaptureMode.values.byName(j['mode'] as String),
        score: (j['score'] as num).toDouble(),
        fullMatch: j['fullMatch'] as bool,
        target: _anglesFromJson(j['target'] as Map<String, dynamic>?),
        user: _anglesFromJson(j['user'] as Map<String, dynamic>?),
        createdAt: DateTime.parse(j['createdAt'] as String),
        favorite: j['favorite'] as bool? ?? false,
        album: j['album'] as String? ?? '',
        ai: j['ai'] as bool? ?? false,
      );
}

class SessionRecord {
  SessionRecord({
    required this.id,
    required this.inspirationId,
    required this.mode,
    required this.startedAt,
    required this.captures,
    required this.bestScore,
    required this.adapted,
  });

  final String id;
  final String inspirationId;
  final CaptureMode mode;
  final DateTime startedAt;
  final int captures;
  final double bestScore;
  final bool adapted;

  Map<String, dynamic> toJson() => {
        'id': id,
        'inspirationId': inspirationId,
        'mode': mode.name,
        'startedAt': startedAt.toIso8601String(),
        'captures': captures,
        'bestScore': bestScore,
        'adapted': adapted,
      };

  factory SessionRecord.fromJson(Map<String, dynamic> j) => SessionRecord(
        id: j['id'] as String,
        inspirationId: j['inspirationId'] as String,
        mode: CaptureMode.values.byName(j['mode'] as String),
        startedAt: DateTime.parse(j['startedAt'] as String),
        captures: (j['captures'] as num).toInt(),
        bestScore: (j['bestScore'] as num).toDouble(),
        adapted: j['adapted'] as bool,
      );
}
