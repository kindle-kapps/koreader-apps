# Apps para KOReader

[English](README.md) · **Español**

Un sistema de apps para [KOReader](https://github.com/koreader/koreader) en lectores de tinta electrónica, con las primeras apps. Cada app es un plugin normal de KOReader: copias su carpeta y aparece en la cuadrícula de **K-Apps**.

Hecho y probado en un Kindle de 8.ª generación (600×800) con jailbreak, KOReader 2026.07 y [SimpleUI](https://github.com/doctorhetfield-cmd/simpleui.koplugin). Todas las apps están en inglés y en español: por defecto siguen el idioma de KOReader, y puedes elegir uno en **K-Apps** → ajustes → idioma.

| Plugin | Qué hace |
|---|---|
| `kapps.koplugin` | **K-Apps**. Lanzador de apps: muestra en una cuadrícula los plugins marcados como app (kapp = true en su _meta.lua) e instala más desde la tienda. |
| `kappbackup.koplugin` | **K-Backup**. Crea copias locales fechadas del progreso guardado, notas, ajustes, estadísticas y KApps. |
| `kappbattery.koplugin` | **K-System**. Historial de batería, memoria, CPU, temperatura, espacio y procesos. |
| `kappcalc.koplugin` | **K-Calculator**. Calculadora sencilla con teclas grandes: suma, resta, multiplicación, división y porcentajes. |
| `kappcalendar.koplugin` | **K-Calendar**. Calendario mensual, eventos locales y sincronización manual desde documents/calendar.ics. |
| `kappclipboard.koplugin` | **K-Clipboard**. Edita y fija textos, intercámbialos con el PC y comparte por QR. |
| `kappdesk.koplugin` | **K-Desk**. Lectura diaria, progreso del libro, reloj, tiempo y agenda. |
| `kappdiagnostics.koplugin` | **K-Diagnostics**. Prueba grises, zonas táctiles, batería y wifi con un informe local. |
| `kappdoom.koplugin` | **K-DOOM**. Juega a DOOM o Freedoom en el Kindle y vuelve a KOReader al salir. |
| `kappfonts.koplugin` | **K-Fonts**. Prueba fuentes instaladas, guarda favoritas y aplica una a los paneles. |
| `kapphoy.koplugin` | **K-Dashboard**. Actividad, estado y consumo del PC por SSH. |
| `kapplogs.koplugin` | **K-Logs**. Filtra, busca y exporta entradas recientes del registro de KOReader. |
| `kappmagic.koplugin` | **K-Magic**. Busca cartas y precios en Scryfall, organiza mazos y cuenta vidas en mesa para 2 a 6 jugadores. |
| `kappmines.koplugin` | **K-Minesweeper**. Descubre las casillas seguras, marca las minas y mejora tus tiempos. |
| `kapppet.koplugin` | **K-Pet**. Cría una mascota leyendo, desbloquea accesorios y sigue tu progreso diario. |
| `kappprensa.koplugin` | **K-Newsstand**. Periódicos y revistas: léelos en línea o descárgalos como libro para leer sin conexión. Tu favorito se descarga solo cada día cuando hay wifi. |
| `kappquotes.koplugin` | **K-Quotes**. Explora subrayados, busca notas y redescubre una cita al día. |
| `kapprandom.koplugin` | **K-Random**. Elige un libro al azar según estado, tema y tiempo restante estimado. |
| `kappreposo.koplugin` | **K-Sleep**. Elige qué muestra el Kindle al apagar la pantalla: la portada del libro, tu progreso, información del Kindle, una imagen de internet o tus propias imágenes. |
| `kappstorage.koplugin` | **K-Explorer**. Explora y copia documentos por lotes, compara duplicados y analiza el espacio. |
| `kappstudio.koplugin` | **K-Studio**. Personaliza la cuadrícula, iconos, tipografía y contraste de K-Apps y comparte temas. |
| `kapptodo.koplugin` | **K-Todo**. Tareas, compra y hábitos diarios con filtros y edición. |
| `kapptransfer.koplugin` | **K-Transfer**. Recibe libros mediante QR y un navegador en una red wifi de confianza. |
| `kappwrapped.koplugin` | **K-Wrapped**. Tu año lector con gráficas por mes, rachas, día récord y libros más leídos. |
| `kappdiscover.koplugin` | **K-Discover**. Busca títulos, autores, géneros e ISBN en Open Library. Guarda tu lista de deseos y lee las sinopsis disponibles. |
| `kappwiki.koplugin` | **K-Wiki**. Busca en Wikipedia en español o inglés y guarda el texto de los artículos para leer sin conexión. |
| `kappremote.koplugin` | **K-Remote**. Controla música, presentaciones y ventanas del PC con un panel de seis botones personalizables. |
| `kappriftbound.koplugin` | **K-Riftbound**. Lleva el marcador de un duelo 1 contra 1, busca cartas en Riftcodex, guarda favoritas y crea mazos. |

En K-Riftbound, toca un nombre para cambiarlo. Cada jugador toca su izquierda para restar y su derecha para sumar. Toca un campo para tomar o soltar el control. Los puntos se anotan a mano, incluido el último. Busca cartas por su nombre en inglés. Las cartas guardadas conservan el texto sin conexión. Las imágenes necesitan wifi.

K-Discover y K-Wiki envían las búsquedas al servicio elegido cuando lo solicitas. Abre la sinopsis antes de guardar el libro para conservarla sin conexión. K-Wiki guarda el texto en la carpeta de ajustes de KOReader. Elimina la copia local para volver a descargar el artículo actualizado.

Actualiza primero el lanzador a **K-Apps 1.4** y reinicia KOReader. Se conservan los identificadores, las apps fijadas y los ajustes. K-System sustituye a K-Battery y K-Explorer a K-Storage. El resumen de Hoy pasa a K-Desk. El antiguo plugin de Hoy ofrece ahora K-Dashboard para el PC. La biblioteca está en `/mnt/us/documents`.

- **K-System** guarda hasta 240 muestras, cada media hora mientras KOReader está activo y en cambios de suspensión y carga. La estimación incluye el reposo. Hace falta una bajada de dos puntos en al menos media hora.
- **K-Wrapped** y **K-Desk** leen las estadísticas guardadas. El recuento anual incluye libros empezados. En K-Desk, toca la meta para cambiarla. El reloj se actualiza con el lector despierto. Solo si solicitas el tiempo se envía la ciudad a wttr.in. La agenda y las tareas se comparten con K-Calendar y K-Todo.
- **K-Explorer** analiza los documentos sin borrar nada. Al pulsar Duplicados compara por SHA-256 los archivos no vacíos del mismo tamaño. Puede tardar con colecciones grandes.
- **K-Transfer** recibe un libro por envío de hasta 128 MiB. Inicia la recepción, muestra el QR y escanéalo desde el móvil en la misma red. Usa una red de confianza porque HTTP no cifra el envío. El enlace caduca a los diez minutos, al salir o al suspender. No sobrescribe archivos.
- **K-Backup** crea carpetas en `koreader/backups` con los datos ya guardados, ajustes generales, ajustes Lua de primer nivel, estadísticas, metadatos de lectura y plugins KApps. No incluye los libros ni la carpeta SSH. Los ajustes pueden contener datos privados. Copia la carpeta fechada al ordenador. Para restaurar, cierra KOReader, conserva una copia del estado actual y copia los archivos deseados a sus rutas equivalentes en `koreader` y `documents`. Las carpetas .partial están incompletas.
- **K-Calendar** vuelve a leer `documents/calendar.ics` al tocar Sincronizar ICS. Reemplaza solo los eventos importados. Admite hasta 2 MiB, fecha de inicio, hora original y título, sin expandir repeticiones ni convertir zonas horarias.
- **K-Quotes** usa los subrayados ya guardados en el formato de anotaciones actual. **K-Random** busca en título, autor, palabras clave y ruta. El filtro de duración supone dos minutos por página y excluye libros sin paginación conocida.

## Conexión con el PC

En [Kindle Manager](https://github.com/kindle-kapps/kindle-manager) 0.5.0 o posterior, abre **K-Apps → Conexión con PC** para enviar estadísticas, compartir una ventana, activar K-Remote o intercambiar texto sin usar la terminal. Para ver una ventana en el lector, elige **K-Dashboard → Pantalla del PC**. Pulsa Detener en Manager para finalizar el envío. El catálogo y la configuración del lanzador están en la misma sección.

### Windows

Usa [tools/KApps-PC.ps1](tools/KApps-PC.ps1) en PowerShell con un Kindle ya emparejado mediante OpenSSH. El ZIP incluye el script en PC. Activa wifi y SSH en KOReader, sustituye IP_KINDLE por la dirección del lector y ejecuta el comando elegido desde la carpeta del script. Puedes ajustar la clave y el puerto con -Key y -Port.

```powershell
.\KApps-PC.ps1 -Mode Dashboard -Kindle IP_KINDLE -Status "Compilando"
.\KApps-PC.ps1 -Mode Send -Kindle IP_KINDLE
.\KApps-PC.ps1 -Mode Receive -Kindle IP_KINDLE
.\KApps-PC.ps1 -Mode Remote -Kindle IP_KINDLE
```

### Linux

Ejecuta los ejemplos desde `tools/` en el repositorio (`cd tools`) o desde `PC/` en el ZIP descomprimido (`cd PC`).

Usa [tools/kapps-pc.sh](tools/kapps-pc.sh) con Bash y OpenSSH tras emparejar el lector y verificar su clave de host. Activa la wifi y SSH en KOReader. Dashboard usa Python 3 para JSON. Instala wl-clipboard y wtype en Wayland (requiere teclado virtual), o xclip o xsel y xdotool en X11. Sustituye IP_KINDLE por la dirección del lector. Los valores predeterminados son `--key ~/.ssh/kindle_ed25519` y `--port 2222`. Usa `--once` para una muestra o `--dry-run` para imprimir los atajos.

```bash
./kapps-pc.sh --mode dashboard --kindle IP_KINDLE --status "Compilando"
./kapps-pc.sh --mode send --kindle IP_KINDLE
./kapps-pc.sh --mode receive --kindle IP_KINDLE
./kapps-pc.sh --mode remote --kindle IP_KINDLE
```

Remote funciona hasta que pulses Ctrl+C. Deja en primer plano la aplicación que quieras controlar. Los botones de presentación envían teclas a la ventana activa. Usa `-DryRun` para ver las acciones sin pulsar teclas. En **Mi panel → Editar**, toca un botón y elige su sustituto en un perfil. Solo se admiten los atajos predefinidos en el script.

Dashboard envía CPU, memoria, disco, número de procesos, tiempo encendido y un mensaje opcional cada 30 segundos hasta pulsar Ctrl+C. Con -Once solo envía una muestra. K-Dashboard conserva la última en disco e indica si está desactualizada. Send envía el texto del portapapeles del PC. Pulsa Desde PC en K-Clipboard para recogerlo. Para el sentido inverso pulsa Hacia PC y ejecuta Receive. Los archivos de intercambio son de texto plano (máximo 32 KiB). Los textos fijados se guardan en los ajustes y en las copias de seguridad. Evita fijar secretos.

## Personalización y herramientas

- K-Studio cambia la cuadrícula, iconos, paneles comunes y widgets de K-Desk. El archivo JSON guarda la distribución y el estilo, sin la fuente ni la selección de widgets. K-Fonts permite probar fuentes instaladas. Estos ajustes se aplican dentro de K-Apps y conservan la tipografía de los libros y la interfaz global de SimpleUI.
- En K-Explorer marca los archivos, entra en la carpeta de destino y pulsa Copiar aquí. Se omiten los nombres existentes y los metadatos de lectura. K-Logs exporta el registro filtrado en el lector. Revísalo antes de compartirlo.
- K-Pet usa las estadísticas guardadas y puede aparecer en la pantalla de información de K-Sleep. K-Diagnostics incluye pruebas visuales, cuadrícula táctil, sensor de batería y una comprobación opcional de DNS.
- En **K-Magic → Partida**, toca la mitad izquierda o derecha de tus vidas para restar o sumar. Mantén pulsado para cambiar cinco. Toca tu nombre para editarlo o girar tu puesto. Veneno y Comandante abren contadores independientes. El daño de comandante también resta vidas. El botón central permite elegir de dos a seis puestos y las vidas iniciales. Historial guarda los últimos 100 cambios y Deshacer revierte un toque.
- K-Magic envía las búsquedas de cartas a [Scryfall](https://scryfall.com). Los textos y precios corresponden a una edición concreta en el momento de la consulta. Las imágenes necesitan conexión. Los mazos y las puntuaciones son locales. Es una herramienta no oficial e independiente de Wizards of the Coast y Scryfall.

## Instalación

### Opción 1: con Kindle Manager (recomendada)

[Kindle Manager](https://github.com/kindle-kapps/kindle-manager) es un programa para Windows y Linux que gestiona Kindles con jailbreak y KOReader. Instala la tienda por ti, sin copiar carpetas.

1. **Linux** — Descarga la [compilación para Linux](https://github.com/kindle-kapps/kindle-manager/actions/workflows/ci.yml) y descomprime el paquete. En Debian/Ubuntu instala con `sudo apt install ./Kindle*.deb` y abre Kindle Manager, o ejecuta `chmod +x ./Kindle*.AppImage` y abre la AppImage con doble clic.
   **Windows** — Descarga `Kindle-Manager-<versión>.exe` de la [última versión](https://github.com/kindle-kapps/kindle-manager/releases/latest) y ábrelo.
2. Conecta el Kindle por USB, o por wifi con el servidor SSH de KOReader activado.
3. Ve a **Herramientas → Tienda de apps para KOReader** y pulsa **Instalar**.
4. Reinicia KOReader (por wifi el programa te ofrece un botón; por USB, expulsa el Kindle y reinicia KOReader en él).
5. Abre **K-Apps** y toca **+** para instalar las apps que quieras (mira más abajo).

### Opción 2: copiar las carpetas a mano

1. Copia las carpetas `.koplugin` que quieras en `koreader/plugins/`. `kapps.koplugin` hace falta para ver la cuadrícula; el resto de apps la necesitan.
2. Reinicia KOReader.
3. Abre la cuadrícula desde el menú de herramientas → **K-Apps**.

Con SimpleUI, el lanzador registra además una acción **K-Apps**: añádela a la barra inferior en los ajustes de SimpleUI y las apps se abren dentro de la interfaz, con la barra visible. Sin SimpleUI se abren a pantalla completa.

### Instalar más apps desde el lector

Con el lanzador instalado, toca **+** arriba en la cuadrícula de **K-Apps**. Verás todas las apps de este repositorio con su versión y si ya la tienes o hay una actualización. Toca **Instalar** o **Actualizar** y reinicia KOReader. El propio lanzador sale el primero, así que la tienda también se actualiza a sí misma. Necesita wifi y solo se conecta cuando abres esa pantalla. Las apps se descargan de GitHub a una carpeta temporal, se comprueban y solo entonces se mueven a `koreader/plugins/`.

Para quitar una app, mantenla pulsada en la cuadrícula → **Borrar**, o borra su carpeta.

## Crear tu propia app

Una app es un plugin de KOReader con unas claves más en `_meta.lua`:

```lua
return {
    fullname = "Mi app",          -- nombre en la cuadrícula
    description = [[Qué hace.]],
    kapp = true,                  -- marca el plugin como app
    kapp_order = 50,              -- menor sale antes
    kapp_version = "1.0",
    kapp_author = "tú",
    kapp_icon = "icon.svg",       -- dentro de la carpeta del plugin (svg o png)
}
```

En `main.lua`, implementa `onKAppLaunch()`; el lanzador lo llama al tocar la app.

```lua
function MiApp:onKAppLaunch()
    UIManager:show(MiPantalla:new{})
    return true
end
```

Para que tu app salga en la tienda **+**, regenera `apps.json` con `python tools/build_index.py` (mira [CONTRIBUTING](CONTRIBUTING.md#contribuir-español)). Añade `kapp_name_en` y `kapp_description_en` con el nombre y la descripción en inglés, y traduce todos los textos visibles (mira [CONTRIBUTING](CONTRIBUTING.md#traducciones)). No pongas una clave `name` en `_meta.lua`: rompe el cargador de plugins. Para que la pantalla se vea dentro de SimpleUI con sus barras, regístrala con `require("infra/sui_core").BarInjection.register{ ... }` (mira cualquiera de estas apps).

## Colaborar

¿Quieres añadir una app o corregir una? Haz un fork del repositorio, trabaja en una rama y abre un pull request. Los pasos completos, las normas que deben cumplir las apps y cómo funcionan las traducciones están en [CONTRIBUTING.md](CONTRIBUTING.md#contribuir-español).

## Notas

- **K-Newsstand** lee el RSS público de cada web y, si solo trae un resumen, la página de la noticia. Algunas webs bloquean esa página; en esas ediciones se guarda el resumen y se indica. Las noticias son de sus medios: esto es un lector para uso personal. Los feeds cambian; si una fuente deja de funcionar, abre un issue.
- **Modo oscuro.** K-Newsstand puede quitar el modo oscuro mientras lees noticias para que las fotos no salgan en negativo. K-Sleep muestra las imágenes con sus colores reales.
- Las apps solo tocan los ajustes de KOReader y sus archivos en `koreader/` y `documents/`. No necesitan acceso root.

## Licencia

[MIT](LICENSE)
