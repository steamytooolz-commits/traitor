import 'dart:math';

/// A player's secret side in the game.
enum Role {
  faithful,
  traitor;

  String get label => this == Role.traitor ? 'Traitor' : 'Faithful';
  String get lightLabel => this == Role.traitor ? 'dark' : 'light';
}

/// How a player left the castle.
enum ExitKind { none, banished, murdered, quit }

class Player {
  Player({
    required this.id,
    required this.name,
    required this.age,
    required this.job,
    required this.personality,
    required this.voice,
    required this.colorIndex,
    required this.isPlayer,
    required this.role,
    this.alive = true,
    this.hasShield = false,
    this.shieldPublic = false,
    this.exit = ExitKind.none,
    this.exitDay,
    this.revealedRole,
    this.recruited = false,
    this.suspicionSeed = 0.3,
  });

  final String id;
  final String name;
  final int age;
  final String job;
  final String personality;

  /// Short note used in model prompts, e.g. "warm, talks fast, jokes a lot".
  final String voice;
  final int colorIndex;
  final bool isPlayer;

  Role role;
  bool alive;
  bool hasShield;
  bool shieldPublic;
  ExitKind exit;
  int? exitDay;
  Role? revealedRole;
  bool recruited;
  double suspicionSeed;

  String get firstName => name.split(' ').first;

  String get initials {
    final parts = name.split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  String get shortDescription => '$age, $job';

  String get exitLabel {
    switch (exit) {
      case ExitKind.banished:
        return 'Banished on day $exitDay';
      case ExitKind.murdered:
        return 'Murdered on night $exitDay';
      case ExitKind.quit:
        return 'Left the castle';
      case ExitKind.none:
        return '';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'age': age,
        'job': job,
        'personality': personality,
        'voice': voice,
        'colorIndex': colorIndex,
        'isPlayer': isPlayer,
        'role': role.name,
        'alive': alive,
        'hasShield': hasShield,
        'shieldPublic': shieldPublic,
        'exit': exit.name,
        if (exitDay != null) 'exitDay': exitDay,
        if (revealedRole != null) 'revealedRole': revealedRole!.name,
        'recruited': recruited,
        'suspicionSeed': suspicionSeed,
      };

  factory Player.fromJson(Map<String, dynamic> json) => Player(
        id: json['id'] as String,
        name: json['name'] as String,
        age: json['age'] as int,
        job: json['job'] as String,
        personality: json['personality'] as String? ?? '',
        voice: json['voice'] as String? ?? '',
        colorIndex: json['colorIndex'] as int? ?? 0,
        isPlayer: json['isPlayer'] as bool? ?? false,
        role: Role.values.firstWhere((r) => r.name == json['role'],
            orElse: () => Role.faithful),
        alive: json['alive'] as bool? ?? true,
        hasShield: json['hasShield'] as bool? ?? false,
        shieldPublic: json['shieldPublic'] as bool? ?? false,
        exit: ExitKind.values.firstWhere(
          (e) => e.name == json['exit'],
          orElse: () => ExitKind.none,
        ),
        exitDay: json['exitDay'] as int?,
        revealedRole: json['revealedRole'] == null
            ? null
            : Role.values.firstWhere((r) => r.name == json['revealedRole'],
                orElse: () => Role.faithful),
        recruited: json['recruited'] as bool? ?? false,
        suspicionSeed: (json['suspicionSeed'] as num?)?.toDouble() ?? 0.3,
      );
}

/// One invented cast member of the nine AI players.
class CastMember {
  const CastMember(
    this.name,
    this.age,
    this.job,
    this.personality,
    this.voice,
  );

  final String name;
  final int age;
  final String job;
  final String personality;
  final String voice;
}

/// The invented castle cast. No real contestants are used.
const List<CastMember> kCast = [
  CastMember(
    'Maggie Blythe',
    61,
    'Retired head teacher',
    'Kind but sharp. She notices who talks too much.',
    'calm, uses long words, asks careful questions',
  ),
  CastMember(
    'Dermot Quinn',
    44,
    'Ferry captain',
    'Blunt and steady. He hates drama.',
    'short sentences, plain speech, a little gruff',
  ),
  CastMember(
    'Priya Raman',
    29,
    'Junior doctor',
    'Quick and precise. She argues with facts.',
    'fast, precise, likes lists and numbers',
  ),
  CastMember(
    'Callum Fraser',
    35,
    'Joiner',
    'Quiet and watchful. Slow to trust.',
    'few words, long pauses, dry humour',
  ),
  CastMember(
    'Nadia Osei',
    38,
    'Wedding planner',
    'Warm and social. She knows everyone\'s business.',
    'warm, chatty, names people a lot',
  ),
  CastMember(
    'Trev Hobbs',
    52,
    'Pub landlord',
    'Jokes to hide what he really thinks.',
    'jokey, teasing, calls people "mate"',
  ),
  CastMember(
    'Elsie Whitmore',
    24,
    'Barista and part-time actor',
    'Big feelings and bigger stories.',
    'dramatic, emotional, talks with her hands',
  ),
  CastMember(
    'Ravi Patel',
    31,
    'Data analyst',
    'Talks in numbers. A little cold.',
    'cool, logical, speaks about patterns',
  ),
  CastMember(
    'Bernie Doyle',
    47,
    'School caretaker',
    'Motherly, but she keeps score.',
    'friendly, firm, protective of the quiet ones',
  ),
];

/// Nine AI players in a stable order.
List<Player> buildAiPlayers({Random? rng}) {
  final random = rng ?? Random();
  final order = List<int>.generate(kCast.length, (i) => i)..shuffle(random);
  return List<Player>.generate(kCast.length, (i) {
    final c = kCast[order[i]];
    return Player(
      id: 'p${i + 1}',
      name: c.name,
      age: c.age,
      job: c.job,
      personality: c.personality,
      voice: c.voice,
      colorIndex: order[i],
      isPlayer: false,
      role: Role.faithful,
      suspicionSeed: 0.2 + random.nextDouble() * 0.45,
    );
  });
}
