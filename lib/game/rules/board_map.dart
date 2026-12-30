import 'dart:math';

const ladders = {4: 25, 13: 46, 33: 49, 50: 69, 74: 92};
const snakes = {27: 5, 43: 18, 65: 52, 87: 57, 99: 81, 79: 39};
const jumps = {...ladders, ...snakes};

({int x, int y}) cell(int number) {
  RangeError.checkValueInInterval(number, 1, 100);
  final row = (number - 1) ~/ 10, column = (number - 1) % 10;
  return (x: row.isOdd ? 9 - column : column, y: 9 - row);
}

List<int> walkPath(int from, int die, [int limit = 100]) {
  RangeError.checkValueInInterval(from, 0, limit - 1);
  RangeError.checkValueInInterval(die, 1, 6);
  return List.generate(die, (i) => limit - (limit - from - i - 1).abs());
}

final _random = Random.secure();
int fairDie() => _random.nextInt(6) + 1;
