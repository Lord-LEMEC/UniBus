import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unibus_mobile/features/passager/profile_card.dart';
import 'package:unibus_mobile/features/passager/student_style.dart';
import 'package:unibus_mobile/models/user.dart';
import 'package:unibus_mobile/providers/auth_provider.dart';
import 'package:unibus_mobile/providers/core_providers.dart';

void main() {
  group('ProfileCardStyle', () {
    test('aller-retour de chaque rendu', () {
      for (final s in [
        const ProfileCardStyle(CardFinish.glass),
        const ProfileCardStyle(CardFinish.simple),
        for (var i = 0; i < StudentColors.cardPalettes.length; i++) ProfileCardStyle(CardFinish.palette, i),
      ]) {
        expect(ProfileCardStyle.decode(s.encode()), s);
      }
    });

    test('valeur absente, illisible ou palette inconnue : verre liquide', () {
      for (final raw in [null, '', 'neon', 'palette:', 'palette:x', 'palette:-1', 'palette:99']) {
        expect(ProfileCardStyle.decode(raw), ProfileCardStyle.initial, reason: '$raw');
      }
    });
  });

  test('le choix est gardé sur le téléphone, pour chaque compte', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ProviderContainer make(String userId) => ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authControllerProvider.overrideWith(() => _SignedIn(userId)),
      ],
    );

    final first = make('e1');
    expect(first.read(profileCardStyleProvider), ProfileCardStyle.initial);
    first.read(profileCardStyleProvider.notifier).choose(const ProfileCardStyle(CardFinish.palette, 2));
    first.dispose();

    final again = make('e1');
    expect(again.read(profileCardStyleProvider), const ProfileCardStyle(CardFinish.palette, 2));
    again.dispose();

    final other = make('e2');
    addTearDown(other.dispose);
    expect(other.read(profileCardStyleProvider), ProfileCardStyle.initial);
  });

  testWidgets('toucher une palette change la carte', (tester) async {
    final semantics = tester.ensureSemantics();
    var style = ProfileCardStyle.initial;
    await tester.pumpWidget(
      MaterialApp(
        theme: studentTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ListView(
              children: [
                ProfileCard(user: null, style: style),
                ProfileCardPicker(style: style, onChanged: (s) => setState(() => style = s)),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Palette Aurore'));
    await tester.pumpAndSettle();
    expect(style, const ProfileCardStyle(CardFinish.palette, 2));
    expect(find.bySemanticsLabel(RegExp('Carte du profil, rendu Aurore')), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Rendu Simple'));
    await tester.pumpAndSettle();
    expect(style.finish, CardFinish.simple);
    semantics.dispose();
  });
}

/// Étudiant déjà connecté (pas de lecture du stockage chiffré).
class _SignedIn extends AuthController {
  _SignedIn(this.id);
  final String id;

  @override
  AuthState build() => AuthSignedIn(
    AuthSession(
      accessToken: 'a',
      refreshToken: 'r',
      user: AppUser(id: id, name: 'Awa Démo', email: 'etudiant@demo.unibus', role: UserRole.student),
    ),
  );
}
