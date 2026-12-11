/// A day mission. The player picks one option. Money goes into the pot.
/// Some options can win a shield: immunity from murder that night.
class MissionOption {
  const MissionOption({
    required this.label,
    required this.detail,
    required this.pot,
    this.risk = 0,
    this.shield = false,
  });

  final String label;
  final String detail;
  final int pot;

  /// Chance (0..1) that the option fails and pays half.
  final double risk;

  /// True if this option can win a shield.
  final bool shield;
}

class Mission {
  const Mission({
    required this.id,
    required this.title,
    required this.brief,
    required this.options,
    required this.successLine,
    required this.failLine,
  });

  final String id;
  final String title;
  final String brief;
  final List<MissionOption> options;
  final String successLine;
  final String failLine;
}

const List<Mission> kMissions = [
  Mission(
    id: 'boat',
    title: 'The Boat on the Loch',
    brief:
        'A rowing boat sits on the cold water. The group must bring back two chests before the mist closes in. One person must row alone in the small boat.',
    options: [
      MissionOption(
        label: 'Row alone in the small boat',
        detail: 'The chests are heavy. The mist is close. Big reward.',
        pot: 9000,
        risk: 0.4,
        shield: true,
      ),
      MissionOption(
        label: 'Stay on the shore and pull the rope',
        detail: 'Safer work, smaller reward.',
        pot: 5000,
      ),
      MissionOption(
        label: 'Watch the tree line and keep count',
        detail: 'Someone must guard the path. You learn who moves.',
        pot: 6000,
      ),
    ],
    successLine:
        'The chests are on the shore and the mist lifts. The group cheers.',
    failLine:
        'The small boat takes on water. One chest is lost to the loch.',
  ),
  Mission(
    id: 'armoury',
    title: 'The Armoury Pass',
    brief:
        'Five armoury passes hang on the wall. Each pass opens the shield room for one person only. The group must also carry the gold up the stairs.',
    options: [
      MissionOption(
        label: 'Take a pass and go to the shield room',
        detail: 'A shield is yours tonight, if you get there first.',
        pot: 3000,
        shield: true,
      ),
      MissionOption(
        label: 'Carry the gold with the group',
        detail: 'The pot grows. No shield for you.',
        pot: 8000,
      ),
      MissionOption(
        label: 'Take a pass and give it to someone else',
        detail: 'You lose the shield but gain a friend.',
        pot: 4000,
      ),
    ],
    successLine: 'The gold reaches the hall. The pot is heavier.',
    failLine: 'A bag splits on the stairs. Some coins roll into the dark.',
  ),
  Mission(
    id: 'graveyard',
    title: 'The Grave Dig',
    brief:
        'Ten shallow graves are marked in the castle graveyard. Each holds a number. Only one number opens the vault.',
    options: [
      MissionOption(
        label: 'Dig alone, fast, in the far corner',
        detail: 'You work quicker alone. The risk is the cold and the dark.',
        pot: 8500,
        risk: 0.35,
        shield: true,
      ),
      MissionOption(
        label: 'Dig with a partner you trust',
        detail: 'Slower, but you see how your partner behaves.',
        pot: 6500,
      ),
      MissionOption(
        label: 'Search the chapel instead',
        detail: 'Quiet work. A small reward.',
        pot: 4500,
      ),
    ],
    successLine: 'The vault opens. The group fills two sacks with coins.',
    failLine: 'The vault number is wrong. The group leaves with almost nothing.',
  ),
  Mission(
    id: 'library',
    title: 'The Riddle Wall',
    brief:
        'A wall of riddles blocks the library door. One answer opens it. Every wrong answer costs the group time.',
    options: [
      MissionOption(
        label: 'Answer all the riddles yourself',
        detail: 'Glory or blame. All eyes on you.',
        pot: 7500,
        risk: 0.3,
        shield: true,
      ),
      MissionOption(
        label: 'Split the riddles with the group',
        detail: 'A steady reward and a fair share of the blame.',
        pot: 6000,
      ),
      MissionOption(
        label: 'Let someone else answer, and watch',
        detail: 'You learn more by listening.',
        pot: 3500,
      ),
    ],
    successLine: 'The door opens on the first try. The library is full of silver.',
    failLine: 'The last riddle is wrong. The door stays shut.',
  ),
  Mission(
    id: 'tower',
    title: 'The Tower Climb',
    brief:
        'A flag hangs at the top of the tower. The wind is strong. The stairs are narrow and dark.',
    options: [
      MissionOption(
        label: 'Climb to the top',
        detail: 'The highest reward, and the highest fall.',
        pot: 9500,
        risk: 0.4,
        shield: true,
      ),
      MissionOption(
        label: 'Hold the rope at the bottom',
        detail: 'Someone must hold the rope. Small reward.',
        pot: 4000,
      ),
      MissionOption(
        label: 'Count the group at each landing',
        detail: 'You keep a list of who is missing and when.',
        pot: 5500,
      ),
    ],
    successLine: 'The flag comes down. The group shouts into the wind.',
    failLine: 'The flag tears away. The climb is wasted.',
  ),
];
