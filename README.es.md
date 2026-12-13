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
