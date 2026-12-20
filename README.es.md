<p align="center"><img src="docs/assets/logo.png" width="88" alt="Memozia"></p>

<h1 align="center">Memozia</h1>

<p align="center"><strong>Graba tu reunión. Reúne la transcripción, el resumen y los próximos pasos.</strong><br>Un asistente de reuniones nativo para macOS con transcripción y resúmenes en el dispositivo, y conexión opcional a otros servicios locales o en la nube.</p>

<p align="center" dir="ltr"><a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a> · Español · <a href="README.fr.md">Français</a><br>
  <a href="README.ru.md">Русский</a> · <a href="README.ar.md">العربية</a> · <a href="README.th.md">ไทย</a> · <a href="README.ms.md">Bahasa Melayu</a> · <a href="README.vi.md">Tiếng Việt</a> · <a href="docs/PRODUCT_REFERENCE.md#繁體中文">繁體中文</a></p>

![Memozia en modo normal con el resumen de la reunión, las decisiones clave y las tareas por revisar](docs/assets/screenshots/es/03-summary.png)

## Primeros pasos

1. **Instala la versión preliminar** (chip de Apple, macOS 15 o posterior). Descarga el archivo `-arm64.zip` de [Releases](https://github.com/oceanix-pr/Memozia/releases), descomprímelo y mueve `Memozia.app` a Aplicaciones.
2. **Graba o importa.** Abre la app, acepta la política de privacidad e inicia una grabación o arrastra un archivo de audio o vídeo a la ventana. Para grabar, elige una reunión en línea o presencial.
3. **Transcribe.** Selecciona la grabación y pulsa **Transcribir**. El modo normal usa el reconocimiento de voz local de macOS 26 o posterior; en sistemas anteriores usa WhisperKit. Sigue las indicaciones para preparar los componentes o modelos de idioma necesarios.
4. **Revisa y actúa.** Usa el procesamiento con un clic o genera el resumen por separado. Descarga el modelo integrado Qwen3.5-2B cuando se solicite, revisa el resumen y las tareas, y confirma antes de escribir en Recordatorios.

## De la reunión a los próximos pasos

Contrasta la transcripción, con marcas de tiempo y hablantes, con la grabación original. Lee el resumen, revisa las tareas propuestas y decide qué enviar a Recordatorios de macOS.

<table>
  <tr>
    <td width="50%"><a href="docs/assets/screenshots/es/02-transcript.png"><img src="docs/assets/screenshots/es/02-transcript.png" alt="Transcripción con marcas de tiempo y una etiqueta de hablante en cada intervención"></a></td>
    <td width="50%"><a href="docs/assets/screenshots/es/04-action-items.png"><img src="docs/assets/screenshots/es/04-action-items.png" alt="Tres tareas pendientes de revisión con sus responsables y el botón para enviarlas a Recordatorios"></a></td>
  </tr>
  <tr><td align="center">Revisar la transcripción</td><td align="center">Comprobar las tareas</td></tr>
</table>

## Empieza con lo esencial y amplía cuando lo necesites

- **Modo normal:** grabación, transcripción, resúmenes, tareas, capturas y notas en una interfaz sencilla. La [biblioteca](docs/assets/screenshots/es/01-workspace.png) reúne grabaciones y notas en una lista con búsqueda.
- **Modo profesional:** añade modelos personalizados, huellas de voz, diccionarios, análisis de vídeo, grabación de pantalla, operaciones por lotes y edición detallada. Actívalo en **Ajustes → Acerca de**. Ambos modos comparten las mismas grabaciones y notas.
- **Elige tus modelos:** usa el Qwen3.5-2B local integrado, conecta [Ollama o LM Studio](docs/articles/local-meeting-notes.md) o configura un proveedor en la nube. El modo profesional también admite endpoints personalizados compatibles con OpenAI.
- **Idiomas:** elige entre [21 configuraciones regionales de interfaz](docs/PRODUCT_REFERENCE.md#estado-actual-del-soporte-multilingüe) en Ajustes → Acerca de. Selecciona los idiomas de transcripción y resumen en los ajustes de voz. Los enlaces de arriba llevan a las demás versiones de esta página.

<details>
<summary>Recorrido de 24 segundos por la interfaz</summary>

[![Recorrido por la biblioteca de Memozia, la transcripción con hablantes, el resumen y la revisión de tareas](docs/assets/demo/memozia-workflow.gif)](docs/assets/demo/memozia-workflow.mp4)

[Ver o descargar el MP4](docs/assets/demo/memozia-workflow.mp4). Esta presentación sin sonido muestra la interfaz en inglés. Todas las capturas usan una reunión de trabajo ficticia para ilustrar el proceso. La duración de la presentación no refleja la velocidad de inferencia del modelo.

</details>

## Agradecimientos de diseño

Gracias a DickWu por crear [Apple Design Skill](https://github.com/dickwu/apple-design-skill), una referencia para revisar la interfaz de Memozia en macOS a partir de las Human Interface Guidelines de Apple.

## Primer inicio y configuración

La versión preliminar usa firma ad hoc y no está notarizada por Apple. Si macOS bloquea su apertura, consulta la [guía de Apple](https://support.apple.com/es-es/102445). No necesitas Xcode para usar la app.

Los permisos se solicitan al usar cada función: micrófono o audio del sistema para grabar, acceso a la pantalla para capturar y Recordatorios para exportar tareas. Puede ser necesario descargar modelos antes del procesamiento local. El modelo integrado funciona dentro de la app; Ollama y LM Studio necesitan su propio servicio local en ejecución. El menú de ayuda incluye la guía de primeros pasos del modo actual.

## Cómo se tratan tus datos

Las grabaciones y notas se guardan localmente de forma predeterminada. La transcripción en la nube sube el audio. Un modelo remoto de lenguaje o visión recibe el contenido necesario para la petición. El enmascaramiento local de datos personales en el texto no se aplica al audio, las imágenes ni los fotogramas de vídeo. Las claves de API y cifrado se guardan en el Llavero de macOS. La descarga de modelos y la búsqueda de actualizaciones también usan la red.

## Más información y colaboración

- [Notas de reunión locales](docs/articles/local-meeting-notes.md) · [Micrófono y audio del sistema](docs/articles/macos-audio-capture.md) · [Grabaciones largas y recuperación](docs/articles/long-recording-recovery.md) (en inglés)
- [Referencia del producto en español](docs/PRODUCT_REFERENCE.md#español) · [Compilar desde el código fuente](docs/BUILDING.md) · [Guía de contribución](CONTRIBUTING.md)
- Errores y sugerencias: [oceanix-pr@outlook.com](mailto:oceanix-pr@outlook.com).
- [Política de seguridad](SECURITY.md) · [Avisos de terceros](THIRD_PARTY_NOTICES.md)

El código fuente se publica bajo la [licencia MIT](LICENSE). Las bibliotecas, los diccionarios y los modelos descargados por separado conservan sus propias licencias. La licencia del código no concede derechos de marca sobre el nombre ni el icono de Memozia.
