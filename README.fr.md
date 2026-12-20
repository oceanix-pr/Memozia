<p align="center"><img src="docs/assets/logo.png" width="88" alt="Memozia"></p>

<h1 align="center">Memozia</h1>

<p align="center"><strong>Enregistrez votre réunion. Retrouvez la transcription, le résumé et les prochaines actions au même endroit.</strong><br>Un assistant de réunion natif pour macOS avec transcription et résumés sur l’appareil, et connexion facultative à d’autres services locaux ou dans le cloud.</p>

<p align="center" dir="ltr"><a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a> · <a href="README.es.md">Español</a> · Français<br>
  <a href="README.ru.md">Русский</a> · <a href="README.ar.md">العربية</a> · <a href="README.th.md">ไทย</a> · <a href="README.ms.md">Bahasa Melayu</a> · <a href="README.vi.md">Tiếng Việt</a> · <a href="docs/PRODUCT_REFERENCE.md#繁體中文">繁體中文</a></p>

![Memozia en mode normal avec le résumé de la réunion, les décisions clés et les tâches à vérifier](docs/assets/screenshots/fr/03-summary.png)

## Premiers pas

1. **Installez la version d’aperçu** (puce Apple, macOS 15 ou ultérieur). Téléchargez le fichier `-arm64.zip` depuis [Releases](https://github.com/oceanix-pr/Memozia/releases), décompressez-le et déplacez `Memozia.app` dans Applications.
2. **Enregistrez ou importez.** Ouvrez l’app, acceptez la politique de confidentialité, puis lancez un enregistrement ou glissez un fichier audio ou vidéo dans la fenêtre. Pour un nouvel enregistrement, choisissez une réunion en ligne ou en présentiel.
3. **Transcrivez.** Sélectionnez l’enregistrement et cliquez sur **Transcrire**. Le mode normal utilise la reconnaissance vocale locale du système à partir de macOS 26, et WhisperKit sur les versions antérieures. Suivez les indications pour préparer les composants ou modèles de langue nécessaires.
4. **Vérifiez et passez à l’action.** Utilisez le traitement en un clic ou générez le résumé séparément. Téléchargez le modèle intégré Qwen3.5-2B si nécessaire, relisez le résumé et les tâches, puis confirmez avant l’écriture dans Rappels.

## De la réunion aux prochaines actions

Comparez la transcription horodatée, avec identification des intervenants, à l’enregistrement original. Lisez le résumé, vérifiez les tâches proposées et choisissez ce que vous souhaitez envoyer dans Rappels de macOS.

<table>
  <tr>
    <td width="50%"><a href="docs/assets/screenshots/fr/02-transcript.png"><img src="docs/assets/screenshots/fr/02-transcript.png" alt="Transcription avec des repères temporels et l’indication de l’intervenant pour chaque passage"></a></td>
    <td width="50%"><a href="docs/assets/screenshots/fr/04-action-items.png"><img src="docs/assets/screenshots/fr/04-action-items.png" alt="Trois tâches à vérifier avec leurs responsables et le bouton d’envoi vers Rappels"></a></td>
  </tr>
  <tr><td align="center">Relire la transcription</td><td align="center">Vérifier les tâches</td></tr>
</table>

## Commencez simplement, puis allez plus loin

- **Mode normal :** enregistrement, transcription, résumés, tâches, captures et notes dans une interface simplifiée. La [bibliothèque](docs/assets/screenshots/fr/01-workspace.png) réunit enregistrements et notes dans une liste avec recherche.
- **Mode pro :** modèles personnalisés, empreintes vocales, dictionnaires, analyse vidéo, enregistrement d’écran, opérations groupées et édition détaillée. Activez-le dans **Réglages → À propos**. Les deux modes partagent les mêmes enregistrements et notes.
- **Choisissez vos modèles :** utilisez le Qwen3.5-2B local intégré, connectez [Ollama ou LM Studio](docs/articles/local-meeting-notes.md), ou configurez un fournisseur cloud. Le mode pro accepte aussi des points de terminaison personnalisés compatibles avec OpenAI.
- **Langues :** choisissez parmi [21 paramètres régionaux pour l’interface](docs/PRODUCT_REFERENCE.md#état-actuel-de-la-prise-en-charge-multilingue) dans Réglages → À propos. Sélectionnez les langues de transcription et de résumé dans les réglages vocaux. Les liens en haut de page donnent accès aux autres versions de cette présentation.

<details>
<summary>Visite de l’interface en 24 secondes</summary>

[![Visite de Memozia avec la bibliothèque, la transcription par intervenant, le résumé et la vérification des tâches](docs/assets/demo/memozia-workflow.gif)](docs/assets/demo/memozia-workflow.mp4)

[Voir ou télécharger le MP4](docs/assets/demo/memozia-workflow.mp4). Ce diaporama sans son montre l’interface en anglais. Toutes les captures illustrent les étapes à partir d’une réunion fictive. La durée du diaporama ne reflète pas la vitesse d’inférence du modèle.

</details>

## Remerciements pour la conception

Merci à DickWu d’avoir créé [Apple Design Skill](https://github.com/dickwu/apple-design-skill), qui nous a servi de référence pour évaluer l’interface macOS de Memozia à la lumière des Human Interface Guidelines d’Apple.

## Premier lancement et configuration

La version d’aperçu utilise une signature ad hoc et n’est pas notariée par Apple. Si macOS bloque son ouverture, consultez les [instructions d’Apple](https://support.apple.com/fr-fr/102445). Xcode n’est pas nécessaire pour utiliser l’app.

Les autorisations sont demandées au moment d’utiliser chaque fonction : microphone ou audio système pour l’enregistrement, accès à l’écran pour la capture, et Rappels pour l’export des tâches. Des modèles peuvent devoir être téléchargés avant le traitement local. Le modèle intégré fonctionne dans l’app ; Ollama et LM Studio nécessitent leur propre service local en cours d’exécution. Le menu d’aide propose un guide de démarrage adapté au mode actuel.

## Traitement des données

Les enregistrements et les notes sont conservés localement par défaut. La transcription cloud envoie l’audio ; un modèle distant de langage ou de vision reçoit le contenu nécessaire à la requête. La pseudonymisation locale du texte ne s’applique ni à l’audio, ni aux images, ni aux images vidéo. Les clés d’API et de chiffrement sont stockées dans le Trousseau macOS. Les téléchargements de modèles et les recherches de mises à jour utilisent aussi le réseau.

## En savoir plus et contribuer

- [Notes de réunion locales](docs/articles/local-meeting-notes.md) · [Microphone et audio système](docs/articles/macos-audio-capture.md) · [Enregistrements longs et récupération](docs/articles/long-recording-recovery.md) (en anglais)
- [Référence du produit en français](docs/PRODUCT_REFERENCE.md#français) · [Compiler le code source](docs/BUILDING.md) · [Guide de contribution](CONTRIBUTING.md)
- Bugs et suggestions : [oceanix-pr@outlook.com](mailto:oceanix-pr@outlook.com).
- [Politique de sécurité](SECURITY.md) · [Mentions relatives aux tiers](THIRD_PARTY_NOTICES.md)

Le code source est publié sous [licence MIT](LICENSE). Les bibliothèques tierces, dictionnaires et modèles téléchargés séparément conservent leurs propres licences. La licence du code n’accorde aucun droit de marque sur le nom ou l’icône de Memozia.
