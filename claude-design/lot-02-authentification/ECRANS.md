# Écrans et états · Authentification (commun aux deux rôles)

## 1. Démarrage (splash)
Logo texte « UniBus », vérification de la session, puis redirection selon le rôle.

## 2. Connexion
- Champs : « E-mail ou identifiant », « Mot de passe » (afficher/masquer).
- Lien « Mot de passe oublié ? », bouton « Se connecter ».
- « Étudiant sans compte ? Créer un compte ».
- Mention : « Les comptes chauffeurs sont créés par l'administration. »
- États : chargement du bouton, erreur (identifiants faux, réseau, compte
  désactivé), champs vides.
- Mode démo seulement : « Comptes de démonstration (fictifs) » avec deux
  boutons Chauffeur / Étudiant.

## 3. Inscription étudiant
Champs : nom et prénoms, e-mail, numéro étudiant, téléphone (facultatif), mot de
passe (8 caractères mini avec un chiffre), confirmation. Case à cocher
obligatoire : « J'accepte que mes données (nom, e-mail, numéro étudiant) soient
utilisées uniquement pour le service UniBus. » Bouton « Créer mon compte ».
États : erreurs par champ, e-mail déjà utilisé, chargement.

## 4. Mot de passe oublié
Champ e-mail, bouton « Envoyer le lien ». Réponse **neutre** (même message que
le compte existe ou non) : « Si un compte correspond à cette adresse, un lien
de réinitialisation vient d'être envoyé. »
