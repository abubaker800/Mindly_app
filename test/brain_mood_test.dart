import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/brain_mood.dart';

void main() {
  test('reel counts map to the right brain mood', () {
    expect(BrainMoodLogic.fromReels(0), BrainMood.fresh);
    expect(BrainMoodLogic.fromReels(10), BrainMood.fresh);
    expect(BrainMoodLogic.fromReels(11), BrainMood.normal);
    expect(BrainMoodLogic.fromReels(30), BrainMood.normal);
    expect(BrainMoodLogic.fromReels(31), BrainMood.tired);
    expect(BrainMoodLogic.fromReels(50), BrainMood.tired);
    expect(BrainMoodLogic.fromReels(51), BrainMood.exhausted);
  });
}
