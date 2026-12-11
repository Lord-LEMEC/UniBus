# Extraits du cahier des charges
**4.3 Carte** : visualisation des bus, direction, ligne, arrêts et fiche
d'information du bus. Positions actualisées par Socket.IO.
**Fiche bus** : identifiant, ligne, destination, vitesse si disponible, prochain
arrêt, distance restante, ETA et dernière actualisation.
**Notifications** : approche d'un bus, retard important, interruption d'une
ligne, incident et annonce administrative.
L'interface doit afficher explicitement si la position est récente, ancienne ou
indisponible. Une ancienne position ne doit jamais être présentée comme en direct.
**6.4** « position non actualisée » + heure de dernière réception (30 s).
**7** L'ETA est une estimation ; indisponible ou peu fiable si données insuffisantes.
