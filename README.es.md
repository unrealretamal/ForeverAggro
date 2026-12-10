# ForeverAggro

[Read in English](README.md)

ForeverAggro es un addon gratuito de World of Warcraft para **WoW Forever** (`## Interface: 16001`, `## AllowLoadGameType: camelot`). Trae el sistema visual de amenaza moderno a los servidores clásicos sobre el cliente actual: barras y bordes de color en las placas de nombre enemigas, medidor de amenaza de grupo sobre tu objetivo y avisos en el centro de la pantalla.

## Características

- **Amenaza en placas de nombre**: Barra de amenaza, porcentaje y borde de color alrededor de la barra de vida de cada enemigo, con parpadeo cuando estás a punto de pillar o perder el aggro.
- **Personalización de placas (1.1.0+)**: Configura la posición de la barra (debajo o encima de la vida), desplazamiento horizontal/vertical, grosor de barra, ubicación del porcentaje (`LEFT`, `RIGHT`, `INSIDE` u oculto), tamaño de fuente, barra gris al `0%` en combate sobre enemigos sin amenaza y gradiente de color de verde a rojo.
- **Detección automática de tanque**: Detecta automáticamente el rol de tanque mediante el rol asignado en grupo (`TANK`), Actitud defensiva (Guerrero), Forma de oso / oso temible (Druida) o Furia Justa (Paladín), además de permitir modo manual (`/aggro tanque auto|on|off`).
- **Medidor del objetivo**: Muestra la amenaza de todo el grupo o banda y sus mascotas sobre tu objetivo hostil actual, con límite de filas, escala, ancho y posición arrastrable.
- **Avisos en pantalla y sonidos**: Texto grande en el centro de la pantalla al acercarte o pillar aggro (DPS) o al empezar a perderlo / perderlo (tanque). Incluye interruptor general de sonido, canal de audio (`General`/`Efectos`/`Diálogo`), selección de sonido por cada aviso (incluido «Ninguno» para silenciar avisos concretos), sonidos nativos del juego, compatibilidad opcional con `LibSharedMedia-3.0` y el sonido incluido «uwu onii-chan» (`Media/uwu.ogg`).
- **Panel de opciones nativo y comandos**: Integración con la API de Ajustes de Blizzard y comandos `/aggro` y `/faggro`.
- **Ventaja del tanque (1.2.0+)**: Una segunda barra fina con tu amenaza como % de la del siguiente jugador, igual que el número de amenaza del propio juego cuando tanqueas.
- **Enemigos sueltos (1.2.0+)**: Un icono de aviso en los enemigos que pegan a alguien del grupo que no es tanque.
- **Medidor estilo retail (1.2.0+)**: Modo opcional «solo en combate» con desvanecido, iconos de clase y compatibilidad con el modo Edición.
- **Perfiles (1.2.0+)**: Por personaje, automáticos al tanquear o hacer daño/curar, y exportables e importables como texto.
- **Asistente y diagnóstico (1.2.0+)**: Asistente al instalarlo por primera vez y `/aggro diag` para informar de fallos.
- **11 idiomas**: Detección automática según el idioma del cliente, selector manual y respaldo en inglés.
- **Seguro frente a valores secretos**: Diseñado para las reglas de addons de Midnight en WoW Forever, evitando errores cuando el juego oculta valores de amenaza.

## Capturas de pantalla

Las capturas se guardarán en [`docs/screenshots/`](docs/screenshots/) (marcadores de posición pendientes antes del lanzamiento):

- `docs/screenshots/nameplates.png` — Placas de nombre enemigas con barra de amenaza, porcentaje y borde de color.
- `docs/screenshots/meter.png` — Medidor de amenaza del objetivo en grupo.
- `docs/screenshots/alert.png` — Aviso en el centro de la pantalla.
- `docs/screenshots/options.png` — Panel nativo de opciones.

## Instalación

### Gestores de addons (recomendado)

Una vez publicado, podrás instalar y actualizar **ForeverAggro** desde:

- CurseForge (WoW Forever) — *enlace pendiente*
- Wago Addons — *enlace pendiente*
- WoWInterface — *enlace pendiente*

### Instalación manual

1. Descarga el archivo `.zip` de la última versión desde GitHub Releases o un portal de addons.
2. Extrae la carpeta `ForeverAggro` dentro de `Interface/AddOns/` de tu cliente de WoW Forever, de modo que exista `Interface/AddOns/ForeverAggro/ForeverAggro.toc`.
3. Reinicia el juego o escribe `/reload` en el chat.

## Comandos de barra

Acepta tanto `/aggro` como `/faggro`, con subcomandos en español e inglés:

| Español | Inglés | Efecto |
|---|---|---|
| *(sin argumentos)* / `ayuda` | *(sin argumentos)* / `help` | Muestra versión, rol actual, ajustes y lista de comandos. |
| `opciones` | `options` / `config` | Abre el panel de opciones (también desde el menú de addons del minimapa). |
| `mover` | `move` / `lock` / `unlock` | Bloquea o desbloquea el medidor para arrastrarlo con el ratón. |
| `tanque auto\|on\|off` | `tank auto\|on\|off` | Cambia el modo de detección de tanque (`auto`, `on` u `off`). |
| `placas` | `plates` | Activa o desactiva las barras y bordes en placas enemigas. |
| `medidor` | `meter` | Activa o desactiva la ventana del medidor del objetivo. |
| `aviso` | `alert` | Activa o desactiva los avisos de texto en pantalla. |
| `sonido` | `sound` | Interruptor general de los sonidos de aviso. Los avisos de texto siguen saliendo. |
| `solo` | `solo` | Activa o desactiva el addon en solitario sin mascota. |
| `nativo` | `native` / `numeric` | Activa o desactiva el porcentaje nativo de Blizzard (`threatShowNumeric`). |
| `cero` | `zero` | Activa o desactiva la barra gris al 0% en enemigos sin amenaza durante el combate. |
| `degradado` | `gradient` | Activa o desactiva el color de la barra de verde a rojo según el %. |
| `borde` | `border` | Activa o desactiva el borde de color alrededor de la vida. |
| `filas N` | `rows N` | Ajusta el máximo de filas del medidor (`1`–`25`, por defecto `6`). |
| `prueba` | `test` | Activa o detiene el modo prueba de 15 s (filas ficticias y aviso forzado). |
| `reset` | `reset` | Restablece la posición del medidor a su ubicación por defecto. |
| `diag` / `diagnostico` | `diag` | Muestra qué datos da el juego (legibles o secretos) y abre un cuadro para copiarlos en un informe de fallo. |
| `asistente` | `setup` / `wizard` | Abre el asistente de configuración inicial. |
| `perfil [NOMBRE]` | `profile [NAME]` | Muestra los perfiles o cambia a uno. |

La posición, desplazamiento y grosor de la barra, la posición y el tamaño del %, la escala y el ancho del medidor, el idioma y el sonido de cada aviso se ajustan en el panel de opciones.


## Leyenda de colores

### Daño / Sanador (DPS)

| Estado | Color | Comportamiento |
|---|---|---|
| `0` (Amenaza baja) | Gris | Sin borde; barra con tu % actual (o `0%` gris en combate si está activado). |
| `1` (A punto de pillar aggro) | Amarillo | Borde **parpadeante** y barra; aviso preventivo suave. |
| `2` (Aggro inestable) | Naranja | Borde fijo y barra; aviso de aggro. |
| `3` (Tienes el aggro) | Rojo | Borde fijo y barra; aviso de aggro. |

### Tanque (colores invertidos)

| Estado | Color | Comportamiento |
|---|---|---|
| `3` (Bicho bien sujeto) | Verde | Borde fijo y barra. |
| `2` (A punto de perderlo) | Amarillo | Borde **parpadeante** y barra; aviso de pérdida inminente. |
| `1` (Amenaza alta, sin aggro) | Naranja | Borde **parpadeante** y barra; aviso de aggro perdido. |
| `0` (Aggro perdido) | Rojo | Borde **parpadeante** y barra; aviso de aggro perdido. |

### Valores secretos

| Estado | Color | Comportamiento |
|---|---|---|
| Valor secreto | Morado | Borde y barra morados fijos; porcentaje en blanco; sin comparaciones ni avisos. |

## Valores secretos en WoW Forever

WoW Forever (`16001`) utiliza el cliente moderno con las reglas de addons de Midnight. En determinadas situaciones, los valores de amenaza llegan como **valores secretos**: datos opacos que los addons pueden pasar directamente a los widgets (`StatusBar:SetValue`, `FontString:SetFormattedText`/`SetText`), pero que no se pueden comparar, ordenar, concatenar, indexar ni usar en operaciones aritméticas.

ForeverAggro comprueba `issecretvalue()` antes de leer cualquier dato de unidad o amenaza:

- En las **placas de nombre**, la amenaza secreta se muestra con borde y barra morados pasando el valor directamente al widget.
- En el **medidor del objetivo**, si alguna entrada contiene un porcentaje o estado de tanque secreto, las filas se muestran en el orden de recorrido del grupo sin ordenar.
- Los **avisos** nunca se disparan a partir de valores secretos.

## Idiomas

ForeverAggro incluye los 11 idiomas oficiales del cliente en `Locales/`:

- `enUS` — English (idioma de referencia)
- `esES` — Español (España)
- `esMX` — Español (México)
- `deDE` — Deutsch
- `frFR` — Français
- `itIT` — Italiano
- `ptBR` — Português (Brasil)
- `ruRU` — Русский
- `koKR` — 한국어
- `zhCN` — 简体中文
- `zhTW` — 繁體中文

Cualquier clave sin traducir utiliza automáticamente el texto en inglés (`enUS`).

## Ejecutar pruebas

ForeverAggro cuenta con una suite de pruebas en Lua 5.1 puro con simulación de la API de WoW (incluidos proxies de valores secretos) en `tests/`:

```sh
lua5.1 tests/run.lua
```

Para ejecutar un único archivo de pruebas:

```sh
lua5.1 tests/run.lua spec_core
```

## Cómo aportar traducciones

1. Abre [`Locales/enUS.lua`](Locales/enUS.lua) y copia sus claves en el archivo `Locales/<código>.lua` correspondiente.
2. Mantén todos los marcadores de formato (`%s`, `%d`) en el mismo orden.
3. Guarda el archivo en UTF-8 sin BOM y con saltos de línea LF (`\n`).
4. Ejecuta `lua5.1 tests/run.lua` para comprobar que no hay errores de sintaxis ni de contrato.

## Apoyo al proyecto

ForeverAggro es totalmente gratuito, sin anuncios, sin funciones de pago y sin peticiones de donación dentro del juego. Si quieres apoyar el desarrollo de forma voluntaria y externa:

- Ko-fi: `https://ko-fi.com/PLACEHOLDER`
- Patreon: `https://www.patreon.com/PLACEHOLDER`

## Licencia

Distribuido bajo la [Licencia MIT](LICENSE). Copyright (c) 2026 Diego Ramos Retamal.
