# ForeverAggro — CurseForge Description

## English

Retail-style threat bars and coloured borders on enemy nameplates, a group target threat meter, and centre-screen aggro alerts for **WoW Forever** (`16001`).

### Features

- **Nameplate threat bars & borders**: Shows your threat bar, percentage, and threat-coloured border around enemy health bars, pulsing when you are about to pull or lose aggro.
- **Nameplate layout options**: Configure bar position (above/below), offsets, thickness, percentage placement, 0% combat bars on unthreatened mobs, and optional green-to-red gradient colouring.
- **Automatic tank detection**: Recognises group `TANK` assignment, Warrior Defensive Stance, Druid Bear / Dire Bear Form, and Paladin Righteous Fury, with manual `/aggro tank auto|on|off` override.
- **Target threat meter**: Displays threat for all party/raid members and pets on your target, with configurable row count, scale, width, and drag-and-drop placement.
- **Alerts & sounds**: Centre-screen aggro alerts with per-alert sound choices (master toggle, `"None"` mute per alert, built-in sounds, `LibSharedMedia-3.0`, and bundled `"uwu onii-chan"` cue).
- **11 languages & Settings panel**: Native Blizzard options UI plus `/aggro` (`/faggro`) commands in English and Spanish.
- **Secret-value safe**: Built for WoW Forever's Midnight rules so restricted threat values still display cleanly without Lua errors.

### Screenshots

Placeholders (`docs/screenshots/`):

- `nameplates.png` — Enemy nameplates with threat bars and coloured borders
- `meter.png` — Target threat meter during a group encounter
- `alert.png` — Centre-screen aggro alert
- `options.png` — Native Blizzard Settings options panel

### FAQ

**Why is the border purple?**  
On WoW Forever (`16001`), the client follows Midnight's addon rules and can deliver threat status as an opaque "secret value" that addons cannot inspect or compare. Instead of guessing or failing with Lua errors, ForeverAggro marks those nameplates with a steady purple border while still forwarding the threat value directly to the bar and percentage text.

**Why no exact numbers?**  
ForeverAggro shows the client's scaled threat percentage (`0%`–`100%`). When WoW Forever restricts threat data to secret values, Lua code cannot read, compare, or do arithmetic on raw numbers, so the target meter displays rows unsorted and avoids calculated threat totals.

**Does it work with Plater or Threat Plates?**  
Yes. ForeverAggro looks for the nameplate's health bar (`UnitFrame.healthBar`, `HealthBar`, or `HealthBarsContainer.healthBar`) inside a protected `pcall` and falls back to anchoring cleanly at the centre of the nameplate itself (`120×10`) if another nameplate addon blocks anchoring to its health bar. Forbidden plates are skipped. If you prefer your nameplate addon's own threat bar, turn off ForeverAggro's plates with `/aggro plates` and keep the meter and alerts.

### Support

ForeverAggro is free with no ads, paywalls, or in-game donation prompts. If you would like to support development externally:

- Ko-fi: `https://ko-fi.com/PLACEHOLDER`
- Patreon: `https://www.patreon.com/PLACEHOLDER`

---

## Español (España)

Barras de amenaza y bordes de color estilo retail en las placas de nombre enemigas, medidor de amenaza de grupo sobre el objetivo y avisos en pantalla para **WoW Forever** (`16001`).

### Características

- **Amenaza en placas de nombre**: Barra de amenaza, porcentaje y borde de color alrededor de la vida enemiga, con parpadeo cuando estás a punto de pillar o perder el aggro.
- **Personalización de placas**: Posición encima o debajo de la barra de vida, desplazamientos, grosor, ubicación del porcentaje, barra gris al `0%` en combate sobre enemigos sin amenaza y gradiente opcional de verde a rojo.
- **Detección automática de tanque**: Detecta el rol asignado en grupo (`TANK`), Actitud defensiva (Guerrero), Forma de oso / oso temible (Druida) y Furia Justa (Paladín), además de ajuste manual (`/aggro tanque auto|on|off`).
- **Medidor del objetivo**: Muestra la amenaza de todo el grupo o banda y sus mascotas sobre tu objetivo, con límite de filas, escala, ancho y posición arrastrable.
- **Avisos y sonidos**: Avisos en el centro de la pantalla con sonido configurable por cada alerta (interruptor general, opción «Ninguno» para silenciar avisos concretos, sonidos del juego, `LibSharedMedia-3.0` y el sonido incluido «uwu onii-chan»).
- **11 idiomas y panel de opciones**: Panel nativo de Ajustes de Blizzard y comandos `/aggro` (`/faggro`) en español e inglés.
- **Seguro frente a valores secretos**: Adaptado a las reglas de Midnight en WoW Forever para seguir mostrando la amenaza sin errores de Lua.

### Capturas de pantalla

Marcadores de posición (`docs/screenshots/`):

- `nameplates.png` — Placas de nombre enemigas con barra de amenaza y bordes de color
- `meter.png` — Medidor de amenaza del objetivo en grupo
- `alert.png` — Aviso de aggro en el centro de la pantalla
- `options.png` — Panel nativo de opciones

### Preguntas frecuentes (FAQ)

**¿Por qué el borde es morado?**  
En WoW Forever (`16001`), el cliente aplica las reglas de addons de Midnight y en ocasiones entrega el estado de amenaza como un «valor secreto» opaco que los addons no pueden leer ni comparar. En lugar de inventar el estado o lanzar errores de Lua, ForeverAggro marca esa placa con un borde morado fijo y pasa el valor directamente a la barra y al texto del porcentaje.

**¿Por qué no salen cifras exactas?**  
ForeverAggro muestra el porcentaje escalado de amenaza del cliente (`0%`–`100%`). Cuando WoW Forever entrega los datos como valores secretos, el código Lua no puede comparar ni operar con números reales, por lo que el medidor del objetivo muestra las filas sin ordenar y sin cálculos aritméticos.

**¿Funciona con Plater o Threat Plates?**  
Sí. ForeverAggro intenta anclarse a la barra de vida de la placa (`UnitFrame.healthBar`, `HealthBar` o `HealthBarsContainer.healthBar`) dentro de una llamada protegida `pcall` y, si otro addon de placas impide el anclaje, se ancla automáticamente al centro de la propia placa (`120×10`), ignorando las placas prohibidas. Si prefieres usar solo las barras de tu addon de placas, desactiva las de ForeverAggro con `/aggro placas` y conserva el medidor y los avisos.

### Apoyo

ForeverAggro es gratuito, sin anuncios, sin funciones de pago y sin peticiones de donación dentro del juego. Si quieres apoyar el desarrollo de forma externa:

- Ko-fi: `https://ko-fi.com/PLACEHOLDER`
- Patreon: `https://www.patreon.com/PLACEHOLDER`
