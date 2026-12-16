# Apps para KOReader

[English](README.md) · **Español**

Un sistema de apps para [KOReader](https://github.com/koreader/koreader) en lectores de tinta electrónica, con las primeras apps. Cada app es un plugin normal de KOReader: copias su carpeta y aparece en la cuadrícula de **K-Apps**.

Hecho y probado en un Kindle de 8.ª generación (600×800) con jailbreak, KOReader 2026.07 y [SimpleUI](https://github.com/doctorhetfield-cmd/simpleui.koplugin). Todas las apps están en inglés y en español: por defecto siguen el idioma de KOReader, y puedes elegir uno en **K-Apps** → ajustes → idioma.

## Descarga e instalación

[KApps 2.2.0](https://github.com/kindle-kapps/koreader-apps/releases/tag/v2.2.0) · [Sumas de verificación SHA-256](https://github.com/kindle-kapps/koreader-apps/releases/download/v2.2.0/SHA256SUMS.txt)

| Descarga | Elige este paquete si… |
|---|---|
| [ZIP Launcher](https://github.com/kindle-kapps/koreader-apps/releases/download/v2.2.0/KApps-2.2.0-Launcher.zip) | Quieres el lanzador y la tienda para instalar aplicaciones por wifi. |
| [ZIP Full](https://github.com/kindle-kapps/koreader-apps/releases/download/v2.2.0/KApps-2.2.0-Full.zip) | Quieres el lanzador, las 27 aplicaciones y los dos scripts de PC en una sola descarga. |
| [ZIP PC](https://github.com/kindle-kapps/koreader-apps/releases/download/v2.2.0/KApps-2.2.0-PC.zip) | Ya tienes las aplicaciones en el lector y solo necesitas las [herramientas para Windows o Linux](#conexión-con-el-pc). |

### Instalar con Kindle Manager

[Kindle Manager 0.5.0](https://github.com/kindle-kapps/kindle-manager/releases/tag/v0.5.0) instala el lanzador en un Kindle con jailbreak y KOReader. Elige una descarga de 64 bits. En Linux, ejecuta los comandos en la carpeta de descargas.

- **Windows** · Descarga el [ejecutable portátil](https://github.com/kindle-kapps/kindle-manager/releases/download/v0.5.0/Kindle-Manager-0.5.0.exe) y ábrelo con doble clic. SmartScreen puede mostrar un aviso porque el archivo no está firmado.
- **Debian o Ubuntu** · Descarga el [.deb](https://github.com/kindle-kapps/kindle-manager/releases/download/v0.5.0/Kindle-Manager-0.5.0-amd64.deb), ejecuta `sudo apt install ./Kindle-Manager-0.5.0-amd64.deb` y abre Kindle Manager desde el menú de aplicaciones.
- **Linux AppImage** · Instala FUSE 2, curl, util-linux y el cliente de OpenSSH. Descarga la [AppImage](https://github.com/kindle-kapps/kindle-manager/releases/download/v0.5.0/Kindle-Manager-0.5.0-x86_64.AppImage), ejecuta `chmod +x Kindle-Manager-0.5.0-x86_64.AppImage` y ábrela con `./Kindle-Manager-0.5.0-x86_64.AppImage`.

1. Elige **Dispositivo**. Sal de KOReader y conecta un cable USB de datos. En Linux, monta el Kindle en el gestor de archivos o pulsa **Montar Kindle** en el asistente de conexión. Si ya lo has vinculado, también puedes usar el servidor SSH de KOReader por wifi.
2. Abre **K-Apps → Lanzador** y pulsa **Instalar K-Apps**. Para elegir aplicaciones individuales, abre **K-Apps → Catálogo de apps**.
3. Si usas USB, expulsa el Kindle y reinicia KOReader. Si usas wifi, reinicia KOReader desde su menú. Abre **K-Apps** desde el menú de herramientas.

### Instalar a mano desde un ZIP

1. Haz una copia de seguridad de la carpeta de KOReader, sal de KOReader y conecta el lector por USB.
2. Descomprime **Launcher** o **Full** en el PC. Copia la carpeta `koreader` extraída a la raíz del lector. Combina las carpetas y conserva los demás plugins. Comprueba que existe `koreader/plugins/kapps.koplugin/main.lua`. Deja `PC/` en el ordenador.
3. Expulsa el lector, reinicia KOReader y abre **Herramientas → K-Apps**.

Con SimpleUI, el lanzador registra además una acción **K-Apps**: añádela a la barra inferior en los ajustes de SimpleUI y las apps se abren dentro de la interfaz, con la barra visible. Sin SimpleUI se abren a pantalla completa.

### Instalar más apps desde el lector

Con el lanzador instalado, toca **+** arriba en la cuadrícula de **K-Apps**. Verás todas las apps de este repositorio con su versión y si ya la tienes o hay una actualización. Toca **Instalar** o **Actualizar** y reinicia KOReader. El propio lanzador sale el primero, así que la tienda también se actualiza a sí misma. Necesita wifi y solo se conecta cuando abres esa pantalla. Las apps se descargan de GitHub a una carpeta temporal, se comprueban y solo entonces se mueven a `koreader/plugins/`.

Para quitar una app, mantenla pulsada en la cuadrícula → **Borrar**, o borra su carpeta.

## Aplicaciones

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

Actualiza primero el lanzador de **K-Apps** y reinicia KOReader. Se conservan los identificadores, las apps fijadas y los ajustes. K-System sustituye a K-Battery y K-Explorer a K-Storage. El resumen de Hoy pasa a K-Desk. El antiguo plugin de Hoy ofrece ahora K-Dashboard para el PC. La biblioteca está en `/mnt/us/documents`.

- **K-System** guarda hasta 240 muestras, cada media hora mientras KOReader está activo y en cambios de suspensión y carga. La estimación incluye el reposo. Hace falta una bajada de dos puntos en al menos media hora.
- **K-Wrapped** y **K-Desk** leen las estadísticas guardadas. El recuento anual incluye libros empezados. En K-Desk, toca la meta para cambiarla. El reloj se actualiza con el lector despierto. Solo si solicitas el tiempo se envía la ciudad a wttr.in. La agenda y las tareas se comparten con K-Calendar y K-Todo.
- **K-Explorer** analiza los documentos sin borrar nada. Al pulsar Duplicados compara por SHA-256 los archivos no vacíos del mismo tamaño. Puede tardar con colecciones grandes.
- **K-Transfer** recibe un libro por envío de hasta 128 MiB. Inicia la recepción, muestra el QR y escanéalo desde el móvil en la misma red. Usa una red de confianza porque HTTP no cifra el envío. El enlace caduca a los diez minutos, al salir o al suspender. No sobrescribe archivos.
- **K-Backup** crea carpetas en `koreader/backups` con los datos ya guardados, ajustes generales, ajustes Lua de primer nivel, estadísticas, metadatos de lectura y plugins KApps. No incluye los libros ni la carpeta SSH. Los ajustes pueden contener datos privados. Copia la carpeta fechada al ordenador. Para restaurar, cierra KOReader, conserva una copia del estado actual y copia los archivos deseados a sus rutas equivalentes en `koreader` y `documents`. Las carpetas .partial están incompletas.
- **K-Calendar** vuelve a leer `documents/calendar.ics` al tocar Sincronizar ICS. Reemplaza solo los eventos importados. Admite hasta 2 MiB, fecha de inicio, hora original y título, sin expandir repeticiones ni convertir zonas horarias.
- **K-Quotes** usa los subrayados ya guardados en el formato de anotaciones actual. **K-Random** busca en título, autor, palabras clave y ruta. El filtro de duración supone dos minutos por página y excluye libros sin paginación conocida.

## Conexión con el PC

En [Kindle Manager](https://github.com/kindle-kapps/kindle-manager) 0.5.0 o posterior, abre **K-Apps → Conexión con PC** para enviar estadísticas, compartir una ventana, activar K-Remote o intercambiar texto sin usar la terminal. Para ver una ventana en el lector, elige **K-Dashboard → Pantalla del PC**. Pulsa Detener en Manager para finalizar el envío. El catálogo y la configuración del lanzador están en la misma sección.

Para usar la terminal, descomprime el ZIP **PC** o **Full** en el ordenador. Ambos scripts necesitan una clave SSH autorizada en el Kindle. Puedes instalar la clave pública desde **Asistente de conexión → Instalar clave por USB** en Kindle Manager.

Antes de ejecutar los scripts, activa la wifi y el servidor SSH de KOReader. Abre PowerShell o una terminal de Linux con el cliente de OpenSSH instalado. Sustituye `IP_KINDLE` por la dirección del Kindle. Si usas otro puerto u otra clave, indica los mismos valores aquí y en el script.

```sh
ssh -p 2222 -i ~/.ssh/kindle_ed25519 root@IP_KINDLE
```

Compara la huella digital con una de confianza para ese Kindle. Si coincide, escribe `yes` cuando OpenSSH lo solicite para guardar la clave del servidor en `known_hosts` para esa dirección y ese puerto. Escribe `exit` para desconectarte. Ambos scripts requieren que la clave esté guardada y no pueden pedirte que la aceptes.

### Windows

Activa el cliente OpenSSH de Windows y abre PowerShell en la carpeta `PC` del ZIP descomprimido. Si has clonado el repositorio, abre `tools`. Puedes cambiar la clave y el puerto con `-Key` y `-Port`. Ejecuta los comandos de uno en uno.

```powershell
.\KApps-PC.ps1 -Mode Dashboard -Kindle IP_KINDLE -Status "Compilando"
.\KApps-PC.ps1 -Mode Send -Kindle IP_KINDLE
.\KApps-PC.ps1 -Mode Receive -Kindle IP_KINDLE
.\KApps-PC.ps1 -Mode Remote -Kindle IP_KINDLE
```

### Linux

Abre una terminal en la carpeta `PC/` del ZIP descomprimido o en `tools/` si has clonado el repositorio. Instala Bash, el cliente de OpenSSH, util-linux y Python 3 para Dashboard. En X11, usa xclip o xsel para el portapapeles y xdotool para los atajos. En Wayland, instala wl-clipboard y wtype. El compositor debe admitir teclados virtuales.

Da permiso de ejecución al script una vez y elige un comando. Para cambiar la clave y el puerto, usa `--key` y `--port`.

```bash
chmod +x kapps-pc.sh
./kapps-pc.sh --mode dashboard --kindle IP_KINDLE --status "Compilando"
./kapps-pc.sh --mode send --kindle IP_KINDLE
./kapps-pc.sh --mode receive --kindle IP_KINDLE
./kapps-pc.sh --mode remote --kindle IP_KINDLE
```

Remote funciona hasta que pulses Ctrl+C. Deja en primer plano la aplicación que quieras controlar. Los botones de presentación envían teclas a la ventana activa. Usa `-DryRun` (Windows) o `--dry-run` (Linux) para ver las acciones sin pulsar teclas. En **Mi panel → Editar**, toca un botón y elige su sustituto en un perfil. Solo se admiten los atajos predefinidos en el script.

Dashboard envía CPU, memoria, disco, número de procesos, tiempo encendido y un mensaje opcional cada 30 segundos hasta pulsar Ctrl+C. Con `-Once` (Windows) o `--once` (Linux) solo envía una muestra. K-Dashboard conserva la última en disco e indica si está desactualizada. Send envía el texto del portapapeles del PC. Pulsa Desde PC en K-Clipboard para recogerlo. Para el sentido inverso pulsa Hacia PC y ejecuta Receive. Los archivos de intercambio son de texto plano (máximo 32 KiB). Los textos fijados se guardan en los ajustes y en las copias de seguridad. Evita fijar secretos.

## Personalización y herramientas

- K-Studio cambia la cuadrícula, iconos, paneles comunes y widgets de K-Desk. El archivo JSON guarda la distribución y el estilo, sin la fuente ni la selección de widgets. K-Fonts permite probar fuentes instaladas. Estos ajustes se aplican dentro de K-Apps y conservan la tipografía de los libros y la interfaz global de SimpleUI.
- En K-Explorer marca los archivos, entra en la carpeta de destino y pulsa Copiar aquí. Se omiten los nombres existentes y los metadatos de lectura. K-Logs exporta el registro filtrado en el lector. Revísalo antes de compartirlo.
- K-Pet usa las estadísticas guardadas y puede aparecer en la pantalla de información de K-Sleep. K-Diagnostics incluye pruebas visuales, cuadrícula táctil, sensor de batería y una comprobación opcional de DNS.
- En **K-Magic → Partida**, toca la mitad izquierda o derecha de tus vidas para restar o sumar. Mantén pulsado para cambiar cinco. Toca tu nombre para editarlo o girar tu puesto. Veneno y Comandante abren contadores independientes. El daño de comandante también resta vidas. El botón central permite elegir de dos a seis puestos y las vidas iniciales. Historial guarda los últimos 100 cambios y Deshacer revierte un toque.
- K-Magic envía las búsquedas de cartas a [Scryfall](https://scryfall.com). Los textos y precios corresponden a una edición concreta en el momento de la consulta. Las imágenes necesitan conexión. Los mazos y las puntuaciones son locales. Es una herramienta no oficial e independiente de Wizards of the Coast y Scryfall.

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
