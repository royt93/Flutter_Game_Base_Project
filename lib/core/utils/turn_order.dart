import 'sdk_result.dart';

/// One participant in a [TurnOrder]: a unique [id] and a [speed] (higher
/// acts earlier in a round).
class TurnEntry {
  const TurnEntry(this.id, this.speed);

  final String id;
  final int speed;

  @override
  bool operator ==(Object other) =>
      other is TurnEntry && other.id == id && other.speed == speed;

  @override
  int get hashCode => Object.hash(id, speed);

  @override
  String toString() => 'TurnEntry($id, speed $speed)';
}

/// Who acts next in a turn-based game. Only the ORDER lives here: actions,
/// damage, status effects and AI belong to the game, which keeps its own map
/// from a participant's id to its character.
///
/// Play goes in rounds. In each round everyone acts once, fastest first; equal
/// speeds act in the order they were added. When the last participant of a
/// round has acted, the next round starts and the order is worked out again
/// from the current speeds and participants, so [round] counts up forever.
/// [current] is whose turn it is (`null` when there is nobody) and [next]
/// moves on and returns the new current one.
///
/// Changes mid-round:
/// - [add] puts a newcomer among those still waiting, before the first waiting
///   participant that is slower than it (at the end if none is), and it gets
///   its turn this round. If nobody was there it becomes current at once.
/// - [remove] takes a participant out. Removing the current one passes the
///   turn to the next waiting one straight away (or starts a new round if
///   that was the last of the round); nobody else is skipped or repeated.
/// - [delay] sends someone who has not acted yet to the end of this round.
///
/// [peek] tells you the next turns, including into the following rounds,
/// exactly as [next] will deliver them if nothing changes in between.
///
/// [toJson] and [restore] save and resume a battle mid-round.
///
/// The constructor, [add] and [peek] throw [ArgumentError] for a blank or
/// duplicate id or a bad count (programming mistakes); [restore] reads untrusted
/// data and never throws.
class TurnOrder {
  TurnOrder([List<TurnEntry> entries = const []]) {
    for (final e in entries) {
      _register(e);
    }
    _order = _sorted();
  }

  /// The most turns [peek] will list at once.
  static const int maxPeek = 1000;

  // Registration order matters: it breaks speed ties in every new round.
  final List<TurnEntry> _entries = [];

  // This round's order, including those who already acted; [_index] is the
  // current one. Always holds exactly the registered ids.
  List<String> _order = [];
  int _index = 0;
  int _round = 1;

  void _register(TurnEntry e) {
    if (e.id.trim().isEmpty) {
      throw ArgumentError.value(e.id, 'id', 'must not be blank');
    }
    if (_entries.any((x) => x.id == e.id)) {
      throw ArgumentError.value(e.id, 'id', 'is already in the turn order');
    }
    _entries.add(e);
  }

  List<String> _sorted() {
    final withSeq = [
      for (var i = 0; i < _entries.length; i++) (_entries[i], i),
    ];
    withSeq.sort((a, b) {
      final bySpeed = b.$1.speed.compareTo(a.$1.speed);
      return bySpeed != 0 ? bySpeed : a.$2.compareTo(b.$2);
    });
    return [for (final (e, _) in withSeq) e.id];
  }

  int _speedOf(String id) => _entries.firstWhere((e) => e.id == id).speed;

  /// The participant whose turn it is, or `null` when there is nobody.
  String? get current => _order.isEmpty ? null : _order[_index];

  /// The number of the round in progress, starting at 1.
  int get round => _round;

  /// How many participants there are.
  int get length => _entries.length;

  /// The participants in the order they were added.
  List<String> get ids => List<String>.unmodifiable(_entries.map((e) => e.id));

  /// Whether [id] is taking part.
  bool contains(String id) => _entries.any((e) => e.id == id);

  /// Moves to the next turn and returns who has it, or `null` when there is
  /// nobody. After the last participant of a round, a new round starts.
  String? next() {
    if (_order.isEmpty) return null;
    _index++;
    if (_index >= _order.length) _startNewRound();
    return _order[_index];
  }

  void _startNewRound() {
    _round++;
    _order = _sorted();
    _index = 0;
  }

  /// The next [count] turns after the current one, in order, running into the
  /// next rounds when needed. Calling [next] that many times gives the same
  /// ids as long as nothing is added, removed or delayed in between. Throws
  /// [ArgumentError] for a negative [count] or one above [maxPeek].
  List<String> peek([int count = 1]) {
    if (count < 0 || count > maxPeek) {
      throw ArgumentError.value(count, 'count', 'must be 0..$maxPeek');
    }
    if (_order.isEmpty || count == 0) return const [];
    final out = <String>[];
    for (var i = _index + 1; i < _order.length && out.length < count; i++) {
      out.add(_order[i]);
    }
    final fresh = _sorted();
    while (out.length < count) {
      for (final id in fresh) {
        if (out.length == count) break;
        out.add(id);
      }
    }
    return out;
  }

  /// Adds [entry]. Throws [ArgumentError] for a blank or already used id.
  void add(TurnEntry entry) {
    _register(entry);
    if (_order.isEmpty) {
      _order = [entry.id]; // _index is always 0 while empty
      return;
    }
    var at = _order.length;
    for (var i = _index + 1; i < _order.length; i++) {
      if (_speedOf(_order[i]) < entry.speed) {
        at = i;
        break;
      }
    }
    _order.insert(at, entry.id);
  }

  /// Takes [id] out. Returns `false` when there is no such participant.
  bool remove(String id) {
    final at = _order.indexOf(id);
    if (at < 0) return false;
    _entries.removeWhere((e) => e.id == id);
    _order.removeAt(at);
    if (_order.isEmpty) {
      _index = 0; // nobody left: the round number stays as it was
    } else if (at < _index) {
      _index--;
    } else if (_index >= _order.length) {
      // The current (last) one left: the round is over.
      _startNewRound();
    }
    return true;
  }

  /// Sends [id], who has not acted this round, to the end of the round.
  /// Delaying the current participant hands the turn to the next one. Returns
  /// `false` (and changes nothing) when there is no such participant, it has
  /// already acted, or it is already the last one to act this round.
  bool delay(String id) {
    final at = _order.indexOf(id);
    if (at < _index || at == _order.length - 1) return false;
    _order
      ..removeAt(at)
      ..add(id);
    return true;
  }

  /// The participants with their speeds, this round's order and where it has
  /// got to.
  Map<String, Object?> toJson() => {
    'round': _round,
    'index': _index,
    'order': List<String>.of(_order),
    'entries': [
      for (final e in _entries) {'id': e.id, 'speed': e.speed},
    ],
  };

  /// Loads a saved battle. Returns a failure, changing nothing, for anything
  /// missing, mistyped or inconsistent (a blank or repeated id, an order that is
  /// not exactly the participants, an index outside the order); never throws.
  SdkResult<void> restore(Map<String, Object?> json) {
    SdkResult<void> bad(String why) =>
        SdkFailure<void>(kind: SdkErrorKind.validation, message: why);
    final round = json['round'];
    final index = json['index'];
    final order = json['order'];
    final entries = json['entries'];
    if (round is! int || index is! int) {
      return bad('saved round and index must be integers');
    }
    if (order is! List || entries is! List) {
      return bad('saved order and entries must be lists');
    }
    if (round < 1) return bad('saved round must be at least 1');
    final parsed = <TurnEntry>[];
    final ids = <String>{};
    for (final item in entries) {
      if (item is! Map) return bad('a saved entry is not an object');
      final id = item['id'];
      final speed = item['speed'];
      if (id is! String || id.trim().isEmpty || speed is! int) {
        return bad('a saved entry needs a non-blank id and an integer speed');
      }
      if (!ids.add(id)) return bad('saved entry "$id" appears twice');
      parsed.add(TurnEntry(id, speed));
    }
    final savedOrder = <String>[];
    for (final id in order) {
      if (id is! String) return bad('a saved order item is not a string');
      savedOrder.add(id);
    }
    if (savedOrder.length != parsed.length || !ids.containsAll(savedOrder)) {
      return bad('saved order must list every entry exactly once');
    }
    if (savedOrder.toSet().length != savedOrder.length) {
      return bad('saved order lists someone twice');
    }
    final validIndex = savedOrder.isEmpty
        ? index == 0
        : index >= 0 && index < savedOrder.length;
    if (!validIndex) return bad('saved index is outside the order');
    _entries
      ..clear()
      ..addAll(parsed);
    _order = savedOrder;
    _index = index;
    _round = round;
    return const SdkSuccess<void>(null);
  }
}
