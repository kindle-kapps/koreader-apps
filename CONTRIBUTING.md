# Contributing

**English** · [Español](#contribuir-español)

New apps, fixes and translations are welcome. Everything goes through a fork and a pull request (PR). If you work with an AI coding agent, point it to [AGENTS.md](AGENTS.md): it has the conventions every app follows.

## Add a new app

1. **Fork** this repository on GitHub (button *Fork*, top right) and clone your fork:
   ```sh
   git clone https://github.com/<your-user>/koreader-apps.git
   cd koreader-apps
   git checkout -b app/<app-name>
   ```
2. **Create the plugin folder** `k<appname>.koplugin/` with at least:
   - `_meta.lua` with the app keys (see [README](README.md#make-your-own-app)): `fullname`, `description`, `kapp = true`, `kapp_order`, `kapp_version`, `kapp_author`, `kapp_icon`, and the English keys `kapp_name_en` / `kapp_description_en`.
   - `main.lua` implementing `onKAppLaunch()`.
   - `icon.svg`: 24×24, black strokes/fills set on every element, no background.
   - `k<appname>_es.lua` with the Spanish translations (see *Translations* below).
3. **Test it on a real device or the KOReader emulator**: copy the folder into `koreader/plugins/`, restart KOReader, open it from **Apps**. Check it in English and Spanish (Apps → settings → language), in night mode, and that KOReader's `crash.log` has no new errors.
4. **Update the store index** so the app shows in **Apps** → **+**: stage your files and regenerate `apps.json` (needs Python 3):
   ```sh
   git add k<appname>.koplugin
   python tools/build_index.py
   ```
   Do this again after any change to an app's files, and bump `kapp_version` when you change an existing app.
5. **Commit and push** to your fork:
   ```sh
   git add k<appname>.koplugin apps.json
   git commit -m "Add <App name> app"
   git push -u origin app/<app-name>
   ```
6. **Open a PR** from your branch to `main` of this repository. In the description say what the app does, the device and KOReader version you tested on, and add a screenshot.

One app per PR. Fixes to an existing app go in their own PR too.

## Rules for apps

- Folder and module names must be unique: prefix files you `require` with the app name (`kmyapp_utils.lua`, not `utils.lua`), because KOReader shares the module cache between plugins.
- Never put a `name` key in `_meta.lua`: it breaks KOReader's plugin loader.
- Only write inside `koreader/` (settings, your own data folder) and `documents/`. No root access, no system files.
- Network access only when the user asks for it or after they turn on an automatic feature. No tracking, no analytics.
- Do not include content you have no right to redistribute, and do not scrape sites that forbid it or sit behind a paywall.
- Keep it light: the target is a 512 MB e-ink reader. Free image buffers you create.

## Translations

All code is in English: comments, variable and function names, log messages and source strings. Every user-visible string must exist in English and Spanish. Source strings are written in English and wrapped in `_()`; the Spanish text lives in `k<appname>_es.lua`, keyed by the English string. The language follows the **Apps** setting (automatic, Español, English); automatic follows KOReader's language. See any app in this repo for the ten-line helper.

To add another language, open an issue first so the helper can be extended for all apps at once.

---

## Publish a release

Push one new stable tag from the reviewed commit on `main`. Replace `vX.Y.Z` with the next unused distribution version.

```sh
git fetch origin main --tags
git tag -a vX.Y.Z origin/main -m "KApps vX.Y.Z"
git push origin refs/tags/vX.Y.Z
```

[CI](.github/workflows/ci.yml) tests the apps and PC scripts before publishing Launcher, Full, PC and `SHA256SUMS.txt`. The tag names the distribution. Individual plugin versions still come from their metadata. Pull requests and pushes to `main` only build a preview (`v0.0.0`). To preview locally, run `python3 tools/package_release.py v0.0.0 ../kapps-preview` from the repository root. It packages the committed files.

The job compares the draft’s uploaded hashes before publishing and never replaces an existing release. If an upload fails, inspect the draft and remove only the incomplete draft before rerunning the failed job on the original tag. Download all three ZIPs and run `sha256sum -c SHA256SUMS.txt` in the same folder to verify them.

## Contribuir (español)

Se aceptan apps nuevas, correcciones y traducciones. Todo entra con un fork y un pull request (PR). Si trabajas con un agente de IA, indícale [AGENTS.md](AGENTS.md): recoge las convenciones que siguen todas las apps.

### Añadir una app nueva

1. **Haz un fork** de este repositorio en GitHub (botón *Fork*, arriba a la derecha) y clónalo:
   ```sh
   git clone https://github.com/<tu-usuario>/koreader-apps.git
   cd koreader-apps
   git checkout -b app/<nombre-de-la-app>
   ```
2. **Crea la carpeta del plugin** `k<nombre>.koplugin/` con, como mínimo:
   - `_meta.lua` con las claves de app (mira el [README](README.es.md#crear-tu-propia-app)): `fullname`, `description`, `kapp = true`, `kapp_order`, `kapp_version`, `kapp_author`, `kapp_icon`, y las claves en inglés `kapp_name_en` / `kapp_description_en`.
   - `main.lua` con la función `onKAppLaunch()`.
   - `icon.svg`: 24×24, con trazo y relleno negros en cada elemento y sin fondo.
   - `k<nombre>_es.lua` con las traducciones al español (mira *Traducciones*).
3. **Pruébala en un dispositivo o en el emulador de KOReader**: copia la carpeta en `koreader/plugins/`, reinicia KOReader y ábrela desde **Apps**. Compruébala en inglés y en español (Apps → ajustes → idioma), en modo oscuro, y que el `crash.log` de KOReader no tenga errores nuevos.
4. **Actualiza el índice de la tienda** para que la app salga en **Apps** → **+**: añade tus archivos y regenera `apps.json` (hace falta Python 3):
   ```sh
   git add k<nombre>.koplugin
   python tools/build_index.py
   ```
   Repítelo tras cualquier cambio en los archivos de una app, y sube `kapp_version` cuando cambies una app existente.
5. **Haz commit y súbela** a tu fork:
   ```sh
   git add k<nombre>.koplugin apps.json
   git commit -m "Add <Nombre> app"
   git push -u origin app/<nombre-de-la-app>
   ```
6. **Abre un PR** desde tu rama hacia `main` de este repositorio. En la descripción cuenta qué hace la app, en qué dispositivo y versión de KOReader la probaste, y añade una captura.

Una app por PR. Las correcciones de una app existente van también en su propio PR.

### Normas para las apps

- Nombres de carpeta y de módulos únicos: pon el nombre de la app delante de los archivos que cargues con `require` (`kmiapp_utils.lua`, no `utils.lua`), porque KOReader comparte la caché de módulos entre plugins.
- Nunca pongas una clave `name` en `_meta.lua`: rompe el cargador de plugins de KOReader.
- Escribe solo dentro de `koreader/` (ajustes, tu carpeta de datos) y `documents/`. Sin root y sin tocar archivos del sistema.
- Acceso a la red solo cuando el usuario lo pida o tras activar él una función automática. Nada de rastreo ni analíticas.
- No incluyas contenido que no puedas redistribuir ni extraigas datos de webs que lo prohíban o tengan muro de pago.
- Que sea ligera: el objetivo es un lector de tinta con 512 MB. Libera los búferes de imagen que crees.

### Traducciones

Todo el código va en inglés: comentarios, nombres de variables y funciones, mensajes de log y textos fuente. Todos los textos visibles deben existir en inglés y en español. Los textos se escriben en inglés dentro de `_()`; el español va en `k<nombre>_es.lua`, con el texto en inglés como clave. El idioma sigue el ajuste de **Apps** (automático, Español, English); en automático sigue el idioma de KOReader. Cualquier app de este repositorio trae el pequeño ayudante de diez líneas.

Para añadir otro idioma, abre primero un issue y así se amplía el ayudante para todas las apps a la vez.

### Publicar una versión

Desde el commit revisado de `main`, sube una sola etiqueta nueva. Sustituye `vX.Y.Z` por la siguiente versión disponible del paquete.

```sh
git fetch origin main --tags
git tag -a vX.Y.Z origin/main -m "KApps vX.Y.Z"
git push origin refs/tags/vX.Y.Z
```

La [CI](.github/workflows/ci.yml) prueba las apps y los scripts de PC antes de publicar Launcher, Full, PC y `SHA256SUMS.txt`. La etiqueta identifica la distribución. Cada plugin conserva la versión de sus metadatos. Los PR y los cambios de `main` solo generan paquetes de prueba (`v0.0.0`). Para probar en local, ejecuta `python3 tools/package_release.py v0.0.0 ../kapps-preview` desde la raíz del repositorio. Usa los archivos del último commit.

El flujo comprueba las sumas del borrador antes de publicarlo y conserva las versiones existentes. Si falla la subida, revisa el borrador y elimina solo el borrador incompleto antes de repetir el trabajo fallido con la etiqueta original. Descarga los tres ZIP y ejecuta `sha256sum -c SHA256SUMS.txt` en la misma carpeta para verificarlos.
