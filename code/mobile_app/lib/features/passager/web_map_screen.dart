import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../../core/config/env.dart';
import '../../models/service_message.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../widgets/carte_unibus.dart';
import 'map_panels.dart';
import 'map_screen.dart' show kFloatingNavSpace;
import 'student_style.dart';
import 'transit_providers.dart';

/// Onglet Carte de la version web (D-37) : la carte Mapbox officielle de
/// l'équipe occupe tout l'écran. Elle a déjà ses outils (recherche d'un car,
/// fonds de carte, 3D, zoom, fiches avec temps d'arrivée), on n'y pose que
/// les annonces de l'administration.
class StudentWebMapScreen extends ConsumerStatefulWidget {
  const StudentWebMapScreen({super.key});

  @override
  ConsumerState<StudentWebMapScreen> createState() => _StudentWebMapScreenState();
}

class _StudentWebMapScreenState extends ConsumerState<StudentWebMapScreen> {
  String? _token;
  Timer? _tokenTimer;
  ServiceMessage? _message;
  DateTime? _messageAt;

  @override
  void initState() {
    super.initState();
    _readToken();
    // Le jeton expire après 15 min : vérifié chaque minute et renouvelé
    // d'avance, puis transmis à la carte (qui rouvre sa connexion).
    _tokenTimer = Timer.periodic(const Duration(minutes: 1), (_) => _readToken());
  }

  Future<void> _readToken() async {
    final auth = ref.read(authControllerProvider);
    final stored = await ref.read(apiClientProvider).freshAccessToken();
    final token = stored ?? (auth is AuthSignedIn ? auth.session.accessToken : null);
    if (mounted && token != _token) setState(() => _token = token);
  }

  @override
  void dispose() {
    _tokenTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<ServiceMessage>>(serviceMessagesProvider, (_, next) {
      final m = next.value;
      if (m != null) {
        setState(() {
          _message = m;
          _messageAt = DateTime.now();
        });
      }
    });
    final navSpace = kFloatingNavSpace + MediaQuery.paddingOf(context).bottom;

    return ColoredBox(
      color: StudentColors.night,
      child: Stack(
        children: [
          Positioned.fill(
            child: CarteUniBus(
              accessToken: _token,
              demo: Env.demo,
              mapboxToken: Env.hasMapbox ? Env.mapboxToken : '',
              bottomInset: navSpace,
            ),
          ),
          if (_message != null)
            Positioned(
              left: 14,
              right: 14,
              bottom: navSpace + 12,
              // Posée sur l'iframe de la carte : l'intercepteur lui rend ses clics.
              child: PointerInterceptor(
                child: ServiceMessageCard(
                  message: _message!,
                  receivedAt: _messageAt ?? DateTime.now(),
                  onClose: () => setState(() => _message = null),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
