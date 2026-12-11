import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unibus_mobile/features/authentication/road_stage.dart';

void main() {
  group('Chorégraphie ordinateur', () {
    const t = StageTimeline.wide(stop: 0.5);

    test('la route se dessine avant que le car arrive', () {
      final f = t.at(0.2);
      expect(f.reveal, inExclusiveRange(0, 1));
      expect(f.bus, isNull);
      expect(f.card, 0);
    });

    test('le car porte la carte jusqu\'à l\'arrêt, puis la déplie', () {
      final driving = t.at(1.5);
      expect(driving.bus, inExclusiveRange(0, 0.5));
      expect(driving.card, 0);
      expect(t.at(2.3).bus, 0.5);
      expect(t.at(3.0).card, 1);
    });

    test('la carte reste en place pendant les passages suivants, toutes les 5 s', () {
      for (final s in [5.5, 7.0, 10.5, 12.0, 30.0]) {
        expect(t.at(s).card, 1, reason: 't = $s');
      }
      final a = t.at(t.loopStart + 1).bus;
      final b = t.at(t.loopStart + 1 + t.period).bus;
      expect(a, isNotNull);
      expect(b, closeTo(a!, 1e-9));
      expect(t.at(t.loopStart + t.pass + 0.5).bus, isNull);
    });

    test('départ : le car revient, replie la carte et part en marche arrière', () {
      const leftAt = 20.0;
      final arriving = t.leaving(leftAt + 0.2, leftAt);
      expect(arriving.card, 1);
      expect(t.leaving(leftAt + 0.7, leftAt).card, inExclusiveRange(0, 1));
      final reversing = t.leaving(leftAt + 1.4, leftAt);
      expect(reversing.reversing, isTrue);
      expect(reversing.card, 0);
      expect(reversing.bus, lessThan(0.5));
      final end = t.leaving(leftAt + t.leaveDuration, leftAt);
      expect(end.bus, closeTo(0, 1e-9));
      expect(end.busOpacity, closeTo(0, 1e-9));
    });
  });

  group('Chorégraphie téléphone', () {
    const t = StageTimeline.narrow();

    test('le car miniature passe toutes les 10 s et le formulaire reste visible', () {
      expect(t.period, 10);
      expect(t.at(0.5).bus, isNull);
      expect(t.at(2).bus, isNotNull);
      expect(t.at(6).bus, isNull);
      expect(t.at(12).bus, isNotNull);
      expect(t.at(2).card, 1);
    });

    test('départ : le formulaire s\'efface pendant que le car recule', () {
      final f = t.leaving(30.5, 30);
      expect(f.reversing, isTrue);
      expect(f.card, inExclusiveRange(0, 1));
      expect(t.leaving(30 + t.leaveDuration, 30).card, 0);
    });
  });

  Widget app(Size size, RoadStageController c, {bool still = false}) => MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: child!,
    ),
    home: RoadStage(
      controller: c,
      title: 'Connexion',
      subtitle: 'Sous-titre',
      child: const Text('formulaire'),
    ),
  );

  testWidgets('téléphone : titre en haut, formulaire dessous, départ terminé', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = RoadStageController();
    await tester.pumpWidget(app(const Size(390, 844), c));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Connexion'), findsOneWidget);
    expect(find.text('formulaire'), findsOneWidget);
    expect(tester.takeException(), isNull);

    var done = false;
    c.leave().then((_) => done = true);
    await tester.pump(const Duration(milliseconds: 600));
    expect(done, isFalse);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(done, isTrue);
  });

  testWidgets('ordinateur : la carte arrive avec le car puis devient utilisable', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = RoadStageController();
    await tester.pumpWidget(app(const Size(1440, 900), c));
    await tester.pump(const Duration(milliseconds: 300));
    // Carte repliée : on ne peut pas encore la toucher.
    expect(find.text('formulaire').hitTestable(), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('formulaire').hitTestable(), findsOneWidget);
    expect(find.text('Votre car,\nen temps réel.'), findsOneWidget);

    var done = false;
    c.leave().then((_) => done = true);
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(done, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mouvements réduits : tout est posé et le départ est immédiat', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = RoadStageController();
    await tester.pumpWidget(app(const Size(1440, 900), c, still: true));
    await tester.pump();
    expect(find.text('formulaire').hitTestable(), findsOneWidget);
    var done = false;
    c.leave().then((_) => done = true);
    await tester.pump();
    expect(done, isTrue);
  });
}
