# Apps para KOReader

[English](README.md) · **Español**

Un sistema de apps para [KOReader](https://github.com/koreader/koreader) en lectores de tinta electrónica, con las primeras apps. Cada app es un plugin normal de KOReader: copias su carpeta y aparece en la cuadrícula de **Apps**.

Hecho y probado en un Kindle de 8.ª generación (600×800) con jailbreak, KOReader 2026.07 y [SimpleUI](https://github.com/doctorhetfield-cmd/simpleui.koplugin). Todas las apps están en inglés y en español: por defecto siguen el idioma de KOReader, y puedes elegir uno en **Apps** → ajustes → idioma.

| Plugin | Qué hace |
|---|---|
| `kapps.koplugin` | Lanzador **Apps**. Cuadrícula con todas las apps instaladas, búsqueda, filtros (todas, fijadas, nuevas), orden, fijar arriba y ficha de cada app (versión, autor, fecha de instalación, borrar). Su botón **+** abre **Añadir apps**, que instala y actualiza las apps de este repositorio. |
| `kapphoy.koplugin` | **Hoy**. Hora, batería, lo que estás leyendo y cuánto has leído hoy. |
| `kappprensa.koplugin` | **Kiosco**. 16 periódicos y revistas españoles. Léelos en línea o descarga la edición de hoy como EPUB con imágenes para leer sin conexión. Tu favorito se descarga solo una vez al día cuando hay wifi. |
| `kappreposo.koplugin` | **Reposo**. Elige qué se ve al apagar la pantalla: portada del libro, progreso de lectura, una página de información (hora, libro actual, lectura de hoy, batería y espacio), una imagen de internet, una imagen al azar de una carpeta o nada. |
| `kappcalc.koplugin` | **Calculadora**. Una calculadora sencilla con teclas grandes: +, −, ×, ÷, porcentaje y cambio de signo, respetando la prioridad de las operaciones. Tras **=**, el siguiente operador sigue a partir del resultado. |
| `kappmines.koplugin` | **Buscaminas**. Descubre las casillas seguras, marca las minas y mejora tus tiempos. Elige una dificultad o personaliza el tablero. |
| `kappdoom.koplugin` | **DOOM**. Juega a DOOM, DOOM II o Freedoom en el Kindle básico de 8.ª generación con arranque automático de KOReader. Consulta la [instalación del motor](https://github.com/u0f/kindle-doom#install). |
| `kappbattery.koplugin` | **K-Battery**. Historial de batería, ritmo de descarga y autonomía estimada. |
| `kappwrapped.koplugin` | **K-Wrapped**. Tu año lector con gráficas por mes, rachas, día récord y libros más leídos. |
| `kappdesk.koplugin` | **K-Desk**. Reloj, tiempo a petición, agenda, tareas y objetivo de lectura. |
| `kappstorage.koplugin` | **K-Storage**. Consulta espacio por formato, archivos grandes y copias idénticas sin borrar nada. |
| `kapptransfer.koplugin` | **K-Transfer**. Recibe libros mediante QR y un navegador en una red wifi de confianza. |
| `kappbackup.koplugin` | **K-Backup**. Crea copias locales fechadas del progreso guardado, notas, ajustes, estadísticas y KApps. |
| `kapptodo.koplugin` | **K-Todo**. Tareas, compra y hábitos diarios con filtros y edición. |
| `kappcalendar.koplugin` | **K-Calendar**. Calendario mensual, eventos locales y sincronización manual desde documents/calendar.ics. |
| `kappquotes.koplugin` | **K-Quotes**. Explora subrayados, busca notas y redescubre una cita al día. |
| `kapprandom.koplugin` | **K-Random**. Elige un libro al azar según estado, tema y tiempo restante estimado. |

Las diez apps K- requieren **Apps 1.3** o posterior. Actualiza primero el lanzador y reinicia KOReader. Estas apps buscan libros en `/mnt/us/documents` del Kindle.

- **K-Battery** guarda hasta 240 muestras, cada media hora mientras KOReader está activo y en cambios de suspensión y carga. La estimación incluye el reposo. Hace falta una bajada de dos puntos en al menos media hora.
- **K-Wrapped** y **K-Desk** leen las estadísticas guardadas. El recuento anual incluye libros empezados. En K-Desk, toca la meta para cambiarla. El reloj se actualiza con el lector despierto. Solo si solicitas el tiempo se envía la ciudad a wttr.in. La agenda y las tareas se comparten con K-Calendar y K-Todo.
- **K-Storage** analiza los documentos sin borrar nada. Al pulsar Duplicados compara por SHA-256 los archivos no vacíos del mismo tamaño. Puede tardar con colecciones grandes.
- **K-Transfer** recibe un libro por envío de hasta 128 MiB. Inicia la recepción, muestra el QR y escanéalo desde el móvil en la misma red. Usa una red de confianza porque HTTP no cifra el envío. El enlace caduca a los diez minutos, al salir o al suspender. No sobrescribe archivos.
- **K-Backup** crea carpetas en `koreader/backups` con los datos ya guardados, ajustes generales, ajustes Lua de primer nivel, estadísticas, metadatos de lectura y plugins KApps. No incluye los libros ni la carpeta SSH. Los ajustes pueden contener datos privados. Copia la carpeta fechada al ordenador. Para restaurar, cierra KOReader, conserva una copia del estado actual y copia los archivos deseados a sus rutas equivalentes en `koreader` y `documents`. Las carpetas .partial están incompletas.
- **K-Calendar** vuelve a leer `documents/calendar.ics` al tocar Sincronizar ICS. Reemplaza solo los eventos importados. Admite hasta 2 MiB, fecha de inicio, hora original y título, sin expandir repeticiones ni convertir zonas horarias.
- **K-Quotes** usa los subrayados ya guardados en el formato de anotaciones actual. **K-Random** busca en título, autor, palabras clave y ruta. El filtro de duración supone dos minutos por página y excluye libros sin paginación conocida.

## Instalación

### Opción 1: con Kindle Manager (recomendada)

[Kindle Manager](https://github.com/u0f/kindle-manager) es un programa para Windows que gestiona Kindles con jailbreak y KOReader. Instala la tienda por ti, sin copiar carpetas.

1. Descarga `Kindle-Manager-<versión>.exe` de la [última versión](https://github.com/u0f/kindle-manager/releases/latest) y ábrelo.
2. Conecta el Kindle por USB, o por wifi con el servidor SSH de KOReader activado.
3. Ve a **Herramientas → Tienda de apps para KOReader** y pulsa **Instalar**.
4. Reinicia KOReader (por wifi el programa te ofrece un botón; por USB, expulsa el Kindle y reinicia KOReader en él).
5. Abre **Apps** y toca **+** para instalar las apps que quieras (mira más abajo).

### Opción 2: copiar las carpetas a mano

1. Copia las carpetas `.koplugin` que quieras en `koreader/plugins/`. `kapps.koplugin` hace falta para ver la cuadrícula; el resto de apps la necesitan.
2. Reinicia KOReader.
3. Abre la cuadrícula desde el menú de herramientas → **Apps**.

Con SimpleUI, el lanzador registra además una acción **Apps**: añádela a la barra inferior en los ajustes de SimpleUI y las apps se abren dentro de la interfaz, con la barra visible. Sin SimpleUI se abren a pantalla completa.

### Instalar más apps desde el lector

Con el lanzador instalado, toca **+** arriba en la cuadrícula de **Apps**. Verás todas las apps de este repositorio con su versión y si ya la tienes o hay una actualización. Toca **Instalar** o **Actualizar** y reinicia KOReader. El propio lanzador sale el primero, así que la tienda también se actualiza a sí misma. Necesita wifi y solo se conecta cuando abres esa pantalla. Las apps se descargan de GitHub a una carpeta temporal, se comprueban y solo entonces se mueven a `koreader/plugins/`.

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

- **Kiosco** lee el RSS público de cada web y, si solo trae un resumen, la página de la noticia. Algunas webs bloquean esa página; en esas ediciones se guarda el resumen y se indica. Las noticias son de sus medios: esto es un lector para uso personal. Los feeds cambian; si una fuente deja de funcionar, abre un issue.
- **Modo oscuro.** Kiosco puede quitar el modo oscuro mientras lees noticias para que las fotos no salgan en negativo. Reposo muestra las imágenes con sus colores reales.
- Las apps solo tocan los ajustes de KOReader y sus archivos en `koreader/` y `documents/`. No necesitan acceso root.

## Licencia

[MIT](LICENSE)
