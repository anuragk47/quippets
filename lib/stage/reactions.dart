import 'dart:math';

import '../core/lines.dart';
import 'face.dart';
import 'wear.dart';

/// The feeling that goes with what a pet just said (the stage, and widget
/// reactions picked when lines are queued).
String moodFor(Line l, Random rng) {
  String pick(List<String> o) => o[rng.nextInt(o.length)];
  switch (l.cat) {
    case Cat.pun:
      return pick([Mood.joy, Mood.laugh, Mood.laugh, Mood.wink, Mood.cheeky]);
    case Cat.fortune:
      return pick([Mood.excited, Mood.curious, Mood.mischief]);
    case Cat.quote:
      return pick([Mood.bliss, Mood.bliss, Mood.cool]);
    case Cat.pep:
      return pick([Mood.excited, Mood.excited, Mood.joy]);
    case Cat.roast:
      return pick([Mood.smug, Mood.mischief, Mood.sassy, Mood.cheeky, Mood.wink]);
    case Cat.take:
      return pick([Mood.smug, Mood.sassy, Mood.cool, Mood.grumpy, Mood.mischief]);
    case Cat.cheesy:
      return pick([Mood.love, Mood.love, Mood.shy]);
    case Cat.fact:
      return pick([Mood.surprised, Mood.excited, Mood.idea]);
    case Cat.word:
    case Cat.day:
      return pick([Mood.curious, Mood.curious, Mood.idea]);
    case Cat.riddle:
    case Cat.quiz:
      return pick([Mood.curious, Mood.idea]);
    case Cat.office:
      return pick([Mood.smug, Mood.bored, Mood.wink, Mood.grumpy, Mood.nervous, Mood.sassy]);
    case Cat.rap:
      return pick([Mood.cool, Mood.cool, Mood.joy, Mood.mischief, Mood.smug]);
    default:
      return pick([Mood.happy, Mood.happy, Mood.joy, Mood.wink, Mood.excited]);
  }
}

/// What the pet puts on for a line, if anything. About half the time, so
/// it stays a surprise; some go with the face it pulls.
String? wearFor(Line l, String mood, Random rng) {
  final r = rng.nextDouble();
  String? one(List<(double, String)> odds) {
    var acc = 0.0;
    for (final (p, w) in odds) {
      acc += p;
      if (r < acc) return w;
    }
    return null;
  }

  switch (l.cat) {
    case Cat.rap:
      return one([(.5, Wear.shadesChain), (.25, Wear.headphones)]);
    case Cat.roast:
      return one([(.25, Wear.shades), (.2, mood == Mood.mischief ? Wear.crown : Wear.shadesChain)]);
    case Cat.take:
      return one([(.3, Wear.shades), (.25, Wear.crown)]);
    case Cat.office:
      return one([(.45, Wear.badge), (.15, Wear.glasses)]);
    case Cat.fact:
    case Cat.word:
    case Cat.day:
      return one([(.35, Wear.glasses), (.15, Wear.gradCap)]);
    case Cat.quiz:
    case Cat.riddle:
      return one([(.25, Wear.gradCap), (.25, Wear.glasses)]);
    case Cat.fortune:
      return one([(.4, Wear.wizardHat), (.15, Wear.sparkles)]);
    case Cat.quote:
      return one([(.25, Wear.wizardHat), (.25, Wear.sparkles)]);
    case Cat.pep:
      return one([(.2, Wear.sparkles), (.15, Wear.crown)]);
    case Cat.cheesy:
      return one([(.45, Wear.heartShades)]);
    case Cat.pun:
      return one([(.3, Wear.partyHat)]);
    default:
      return null;
  }
}
