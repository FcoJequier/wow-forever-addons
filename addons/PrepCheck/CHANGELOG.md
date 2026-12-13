# Changelog

## [0.3.4] - 2026-12-13
### Fixed
- **Conflictos de apilamiento en presets (`ItemCatalog.lua`):**
  - Eliminados los pergaminos redundantes (`Scroll of Strength/Agility/Intellect`) en roles que ya incluyen el elixir equivalente del mismo stat.
  - Eliminados los contrapesos (`Weightstone`) de **Chamán Mejora** (sobrescriben el imbuido de arma de clase) y **Druida Feral** (no aplican en forma de oso/gato).
  - Depurados los elixires potencialmente solapados en **Melee** (`Elixir of Ferocity`) y **Tanque** (`Elixir of the Grizzly`, `Elixir of the Phalanx`). Todos los ítems siguen disponibles en el buscador para agregarlos manualmente.

## [0.3.3] - 2026-12-13
### Added
- **Catálogo WoW: Forever (`1.60.1`) verificado desde los 1,641 ítems de la AH:** Incorporados **62 nuevos consumibles verificados** (total **265 ítems únicos**), incluyendo líneas completas de:
  - *Arcane Elixir* (`Minor`, `Lesser`, `Arcane`, `Greater Arcane`), *Cleric's Elixir*, *Mageblood Elixir*, *Elixir of Intellect/Spirit/Fortitude/Ferocity/Grizzly/Phalanx/Nature Power*.
  - Pociones *Frenzy*, *Spellblasting* y *Mender's* (los 6 rangos de cada una).
  - *Natural Flasks* (`Accuracy`, `Aggression`, `Precision`, `Swiftness`) y comidas Forever (`Steaming Stag Steak`, `Swiftstrike Steak`, `Savory Stag Sliders`, etc.).
  - *Oils* (`Shadow Oil`, `Frost Oil`, `Oil of Immolation`) y **Wizard/Mana Oils de Enchanting en los 4 tiers de nivel**.
- **Presets de clase/rol/nivel completos con consumibles Forever:** Todos los roles ahora incluyen sus elixires, pociones de burst (*Frenzy*/*Spellblasting*/*Mender's*), *Mageblood* (híbridos/casters/healers), *Oils* de Enchanting, elixires de poder elemental/sombras/fuego y *Flasks* en nivel 58+.

## [0.3.2] - 2026-12-13
### Fixed
- **Indexador de AH (`Indexar AH`):** Corregido el corte en ~260 ítems. Ahora resuelve nombres asíncronos mediante `ITEM_KEY_ITEM_INFO_RECEIVED` / `GET_ITEM_INFO_RECEIVED` (`C_Item.RequestLoadItemDataByID`), escanea las categorías reales de Forever (*Consumibles*, *Comercio*, *Munición*, *Varios*), amplía la paginación a 60 páginas con throttle de `0.65s` + reintento, y muestra progreso en vivo (`Index: N...`) en el botón.
- **Presets por nivel y rol (botón `P`):** Ahora escalan automáticamente según `UnitLevel("player")` (tiers `1–19`, `20–34`, `35–49`, `50–60`), abren un popover para elegir rol (ej. Chamán: *Mejora*, *Elemental*, *Restauración*), incluyen checkbox **Reemplazar lista actual** y completan todos los pilares (pociones, agua/comida, vendas, elixires, pergaminos, buff de arma y reactivos desbloqueados por nivel).

## [0.3.1] - 2026-12-13
### Added
- **Ítems custom de WoW: Forever (`1.60.1`) en el catálogo:** Agregados 13 consumibles y reactivos verificados desde `DBCache.bin` del cliente (`Minor Arcane Elixir`, `Potion of Predatory Senses`, `Squall-breakers Potion`, `Drinkable Stratholme Holy Water`, `Occult Poison I/II`, `Gustberry Juice`, `Warm Apple Juice`, `Swiftfeather Arrow`, `Swiftstrike Shot`, `High-Yield/Ez-Thro Radiation Bomb`, `Seed of Renewal`), elevando el catálogo base a **191 ítems**.
- **Indexador nativo de AH (`Indexar AH` / `/prep indexah`):** Escanea en 1 clic *Consumibles*, *Munición*, *Reactivos* y *Comercio* vía `C_AuctionHouse.SendBrowseQuery` (más aprendizaje pasivo mientras navegas la AH) para poblar el autocompletado con todos los ítems de **WoW: Forever** publicados en tu servidor.

## [0.3.0] - 2026-12-13
### Added
- **Buscador con autocompletado en vivo (1 clic):** Nuevo `ItemCatalog.lua` con **178 consumibles/reactivos Classic** (pociones, elixires, comida/agua, vendas, venenos, aceites, munición, reactivos y pergaminos) más caché dinámica que memoriza ítems vistos en bolsas, vendedor y AH. Clic en una sugerencia agrega el ítem de inmediato usando la cantidad indicada.
- **Rediseño visual nativo de Blizzard:** `PrepCheckFrame` actualizado a `BasicFrameTemplateWithInset` (con fallback seguro a `BackdropTemplate`), barras de progreso `StatusBar` por ítem, bordes de icono según calidad y barra de estado de cabecera.
- **Presets rápidos por clase (`P` / `/prep preset`):** Precarga consumibles y reactivos recomendados para las 9 clases Classic sin pisar cantidades mayores.
- **Auto-reparar y auto-vender basura gris (opcionales):** Configurables desde Opciones, con resumen de oro en el chat.
- **Alertas inteligentes:** Avisos discretos en `READY_CHECK` y al entrar a mazmorra/raid (cooldown anti-spam de 15s y apertura automática opcional).
- **Chequeo de buff temporal de arma:** Badge opcional en cabecera (`GetWeaponEnchantInfo`) para venenos, piedras y aceites.
- **Tope de sobreprecio en AH:** Marca en rojo las ofertas por encima de `+X%` sobre el historial y bloquea la compra accidental (con `Shift+clic` en `$` para forzar).
- **Panel de Opciones nativo (`O` / `/prep options`):** Integrado en *Opciones → AddOns → PrepCheck* con checkboxes y controles numéricos para umbrales y automatizaciones.

## [0.2.0] - 2026-12-01
### Added
- **Casa de Subastas (AH):** Búsqueda secuencial de ítems faltantes, comparación automática contra promedio histórico (`ahPrices`) y precio de vendedor NPC (`vendorPrices`), y compra en 1 clic (con confirmación explícita en commodities modernos o compra directa en listado Classic).
- **Drag & drop en toda la ventana:** Ahora puedes soltar ítems desde tus bolsas sobre cualquier parte del panel o lista, no solo sobre el campo de texto.
- **Plantillas compartidas (botón `T`):** Guarda y carga listas entre alters desde el popover lateral o vía `/prep template`.

## [0.1.0] - 2026-12-01
### Added
- MVP inicial de **PrepCheck** para **World of Warcraft: Forever** (`Interface: 16001`).
- Perfiles por personaje (`Mazmorra`, `Raid`, `Farmeo` por defecto) con creación, borrado y ciclado rápido.
- Ventana flotante compacta (`/prep` o botón de minimapa) con estado por ítem (`actual/objetivo`), conteo en banco, durabilidad más baja y espacios libres en bolsas.
- Carga de ítems por arrastre desde bolsas, itemID, itemLink o Shift-clic con foco en el campo de entrada.
- Reabastecimiento en 1 clic al abrir un vendedor (*Comprar faltantes*) o el banco (*Retirar faltantes*), 100% fuera de combate y bajo acción explícita del jugador.
