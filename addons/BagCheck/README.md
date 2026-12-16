# BagCheck

Asistente de preparación pre-salida para **World of Warcraft: Forever** (`Interface 16001`), 100% fuera de combate.

## Características (v0.5.2)
- **Localización automática en 5 idiomas:** Detecta automáticamente el idioma del cliente vía `GetLocale()` (**Inglés** `enUS`/`enGB`, **Español** `esES`/`esMX`, **Portugués** `ptBR`, **Francés** `frFR` y **Alemán** `deDE`), con selector manual desde **Opciones** o `/bc lang`.
- **Interfaz intuitiva con barra etiquetada, buscador limpio y estado vacío accionable:** Ventana de `484px` con controles de fila `-` / `+` / `x` siempre visibles (incluso durante el modo Subasta), barra superior etiquetada (**`Presets`**, **`Plantillas`**, **`Opciones`** y **`? Guía`**), buscador limpio sin botón redundante (`[ Buscar... ] x [10]`) y botones clicables en el estado vacío para aplicar un preset de clase o abrir la guía al instante.
- **Tutorial interactivo de 6 pasos (`? Guía` / `/bc tutorial`):** Guía paso a paso orientada al valor, con foco dorado de alto contraste (`3px` + halo + flecha animada sin bloquear clics), posicionamiento sin solapamientos e icono nativo de confirmación de WoW (`¡Probado!`) al interactuar con cada sección.
- **Monedas nativas de WoW:** Precios de vendedor y Subasta formateados con iconos nativos de oro, plata y cobre (`UI-GoldIcon` / `UI-SilverIcon` / `UI-CopperIcon`).
- **Buscador con autocompletado (1 clic + `Enter`):** Busca por nombre (con o sin tildes) o ID exacto entre **265 consumibles/reactivos Classic y WoW: Forever (`1.60.1`)** más cualquier ítem aprendido automáticamente en bolsas, vendedor o AH.
- **Learn AH / Aprender AH (`/bc learnah` / `/bc indexah`):** Botón y tooltip claros para la indexación única en la Casa de Subastas. Escanea *Consumibles*, *Comercio*, *Munición* y *Varios* y aprende los ítems custom de **WoW: Forever** publicados en tu servidor; basta con ejecutarlo **una sola vez por reino** (o tras una actualización de contenido).
- **Perfiles, presets por nivel/rol y plantillas compartidas:** Organiza listas para *Mazmorra*, *Raid*, *Farmeo*, elige tu rol con **`Presets`** (escalado automático al nivel de tu personaje) o compártelas entre alters con **`Plantillas`**.
- **Interfaz nativa de Blizzard:** Ventana con `BasicFrameTemplateWithInset`, barras de progreso por ítem, bordes de calidad, y badges de **Durabilidad**, **Bolsas libres** y **Buff temporal de arma**.
- **Reabastecimiento en 1 clic:**
  - **Vendedor:** Botón **Comprar faltantes** con vista previa/costo, caché de precios NPC y opciones de **auto-reparar** y **auto-vender basura gris**.
  - **Banco:** Botón **Retirar faltantes** para mover exactamente las unidades que te faltan.
  - **Casa de Subastas (AH):**
    - **Apertura y cierre automáticos en Subasta:** BagCheck se abre automáticamente al abrir la AH (y se cierra al salir si se abrió de forma automática), configurable en **Opciones** (*Abrir BagCheck automáticamente en la Subasta*).
    - **Pop-up claro de compra y verificación de precios:** **Ver precios en AH** (`Check AH Prices`) escanea rápidamente (`0.08s` en AH moderna), compara contra tu historial y precios NPC (`Vend!`) y habilita **`Comprar`** (`Buy`) en cada fila. Al pulsar **`Comprar`**, se abre un pop-up centrado con el costo total en monedas nativas, avisos si el precio subió o supera tu tope de sobreprecio (`Shift+clic` para forzar), y botones **`Confirmar compra`** / **`Cancelar`** (`ESC` cancela limpio). Toda compra se ejecuta exclusivamente bajo clic del jugador (`ConfirmCommoditiesPurchase` / `PlaceBid`).
    - **Seguimiento de buzón (`MAIL_INBOX_UPDATE`):** Registra lo comprado en Subasta y sincroniza tu correo al abrir el buzón para mostrar `(Correo: N)` / **`En correo`** (`In Mail`) y evitar compras duplicadas.
- **Alertas inteligentes y Opciones nativas:** Avisos fuera de combate en *Ready Check* y al entrar a instancia, configurables desde *Opciones → AddOns → BagCheck* (botón `Opciones` o `/bc options`).
- **Botón de minimapa:** Clic izquierdo abre/cierra la ventana; clic derecho cambia de perfil; arrastrar reposiciona el botón.
- **Seguro en combate:** Pasa automáticamente a modo solo lectura durante `InCombatLockdown()`.

## Comandos
> Nota: `/prep` y `/prepcheck` se mantienen como alias heredados compatibles con versiones anteriores.

- `/bagcheck` o `/bc` — Abre o cierra la ventana.
- `/bc show` | `/bc hide` — Muestra u oculta la ventana.
- `/bc profile <nombre>` — Selecciona o crea un perfil.
- `/bc add <itemID|link> [cantidad]` — Agrega o actualiza un ítem en el perfil activo.
- `/bc preset [rol]` — Aplica el preset escalado por nivel y rol (`MELEE`, `CASTER`, `HEALER`, `TANK`, `RANGED`, `GUN`).
- `/bc template save [nombre] | load <nombre> | list` — Gestiona plantillas compartidas entre personajes.
- `/bc tutorial` (o `/bc guide`, `/bc guia`) — Abre o cierra la guía interactiva de 6 pasos.
- `/bc lang [auto|en|es|pt|fr|de]` — Muestra o cambia el idioma del addon.
- `/bc options` o `/bc config` — Abre el panel de Opciones nativo.
- `/bc ah` — Muestra el estado del backend de Subasta y cuántos ítems hay en caché.
- `/bc learnah` (o `/bc indexah`) — Indexa en el autocompletado los ítems de WoW: Forever listados en la AH.
- `/bc minimap` — Muestra u oculta el botón del minimapa.
- `/bc resetpos` — Centra la ventana en pantalla.
- `/bc debug` — Activa o desactiva trazas de depuración.

## Despliegue local
Desde la raíz del repositorio:
```powershell
powershell -ExecutionPolicy Bypass -File scripts/Deploy-Addon.ps1 -AddonName BagCheck
```
Luego ejecuta `/reload` dentro del cliente de WoW: Forever.
