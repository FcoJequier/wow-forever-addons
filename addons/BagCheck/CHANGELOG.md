# Changelog

## [0.5.2] - 2026-12-15
### Fixed
- **Corrección del falso positivo de subida de precio (`Auction.lua`):** `COMMODITY_PRICE_UPDATED` ahora compara el total real cotizado contra el total estimado del escaneo (`totalPrice > scannedTotal`) en lugar de comparar contra el primer precio unitario mínimo, evitando alertas falsas al cruzar varios lotes.
- **Tutorial Paso 4 completo (`Tutorial.lua`):** El foco dorado de la guía ahora envuelve todo el pie de página (`mf.footer`) destacando juntos **`Ver precios en AH`** (`Check AH Prices`) y **`Aprender AH`** (`Learn AH`).

### Improved
- **Pop-up modal de confirmación de compra (`UI.lua` / `Auction.lua`):** Al pulsar **`Comprar`** (`Buy`) en cualquier fila se abre `BagCheckBuyConfirmPopup` centrado sobre la ventana (con ícono, cantidad, monedas nativas oro/plata/cobre, alerta clara solo si el precio subió o supera tu tope, y botones **`Confirmar compra`** / **`Cancelar`**, cerrando limpio con `ESC`). Se elimina la pre-cotización automática en segundo plano y las mutaciones del footer.
- **Botón principal de Subasta más claro (`Locale.lua`):** **`Buscar faltantes en AH`** pasa a **`Ver precios en AH (%d)`** / **`Check AH Prices (%d)`** con tooltip explicativo.

## [0.5.1] - 2026-12-15
### Improved
- **Foco dorado de alto contraste en la guía interactiva (`Tutorial.lua`):** El resaltado de cada paso ahora combina un borde dorado sólido de `3px` (`BORDER_THICKNESS = 3`), un halo exterior difuminado de `6px` (`haloFrame`) con pulso animado y una flecha indicadora animada (`arrowTex` con `UI-SpellbookIcon-NextPage-Up`, con `EnableMouse(false)` para no bloquear clics).
- **Monedas nativas de WoW en precios (`Compat.lua`):** `Compat.FormatMoney` ahora usa los iconos nativos de oro, plata y cobre de Blizzard (`UI-GoldIcon`, `UI-SilverIcon`, `UI-CopperIcon`) con formato compacto (`0c`, `45c`, `25s`, `1g`, `1g 25s 45c`, omitiendo ceros intermedios).
- **Pre-cotización AH silenciosa y escaneo moderno más rápido (`Auction.lua` / `UI.lua`):** `Auction.GetPendingPurchase`, `Auction.GetRowBuyState` y `Auction.GetNextBuyableSummary` ocultan la pre-cotización silenciosa (`isPreQuote`) mientras está en estado `"quoting"`, eliminando el parpadeo de `"Consultando precio..."` / `"Checking price..."` tras escanear. Además, el escaneo en AH moderna acelera el intervalo entre consultas a `0.08s` (`0.30s` en legacy) y lanza `PreQuoteNextBuyable` tras `0.05s` al finalizar escaneo o compra.
- **Barra de búsqueda más limpia (`UI.lua`):** Eliminado el botón redundante `Añadir` / `Add` junto al buscador (`[ Buscar... ] x [10]`); hacer clic en una sugerencia o pulsar **Enter** añade el ítem directamente.

## [0.5.0] - 2026-12-15
### Added
- **Compra en 1 clic en Subasta con pre-cotización segura (`Auction.lua`):** Tras escanear faltantes, `Auction.PreQuoteNextBuyable()` pre-cotiza en segundo plano el siguiente commodity comprable (respetando la restricción de evento de hardware: `ConfirmCommoditiesPurchase()` solo se ejecuta dentro de `Auction.ConfirmPendingPurchase()` bajo clic directo del jugador). Si el precio real sube frente al escaneo o supera el tope de sobreprecio, pausa la compra y pide confirmación explícita (**`¡Subió!`** / **`Price up!`** o **`Confirmar`** / **`Confirm`**). También añade un botón rápido inferior (**`Comprar: <Ítem> xN (<Precio>)`** + **`X`** para cancelar) mediante `Auction.GetNextBuyableSummary()` y `Auction.HandleRowBuyClick()`.
- **Seguimiento de buzón y sincronización en vivo (`Profiles.lua` / `Restock.lua`):** Registra automáticamente los ítems comprados en Subasta en `BagCheckCharDB.mailCounts` (`Profiles.RecordPurchasedMail`, `Profiles.GetMailCount`) y sincroniza el estado real al abrir o actualizar el buzón (`MAIL_SHOW` / `MAIL_INBOX_UPDATE` vía `Profiles.SyncMailbox`). Las filas muestran la etiqueta `(Correo: N)` / `(Mail: N)` y estado **`En correo`** / **`In Mail`** (`entry.inMail`, `entry.ahMissing`, `summary.ahMissingTotal`, `summary.mailPendingTotal`), evitando escaneos o compras duplicadas antes de recoger el correo.
- **Apertura y cierre automáticos en la Casa de Subastas (`Auction.lua` / `UI.lua` / `Options.lua` / `Core.lua`):** Nuevos callbacks internos `BAGCHECK_AH_OPENED` y `BAGCHECK_AH_CLOSED` y nueva opción `autoOpenAtAH = true` (`OPT_AUTO_OPEN_AT_AH` en **Opciones**) para abrir BagCheck automáticamente al interactuar con la Subasta y cerrarlo al salir si fue abierto automáticamente.

### Improved
- **Controles `-` / `+` / `x` siempre visibles junto a `Comprar` (`UI.lua`):** Ventana ampliada a `484px` (`FRAME_WIDTH = 484`) para mantener visibles los botones de ajuste de cantidad y borrado en todo momento, incluso con las columnas de precio y compra de Subasta activas.
- **Botón de compra en Subasta etiquetado (`UI.lua` / `Auction.lua` / `Locale.lua`):** Sustituido el antiguo botón `$` por un botón claro y localizado (`Auction.GetRowBuyState`) con estados **`Comprar`** (`Buy`), **`Confirmar`** (`Confirm`), **`¡Subió!`** (`Price up!`), **`...`** y **`En correo`** (`In Mail`), además de tooltips actualizados en los 5 idiomas.

## [0.4.1] - 2026-12-15
### Fixed
- **Filtro estricto de nivel en presets (Niv. 1–60):** Los presets iniciales ya no incluyen consumibles u objetos inutilizables para personajes de nivel bajo.

### Improved
- **Guía interactiva de 6 pasos centrada en el jugador (`Tutorial.lua`):** Nuevo paso de bienvenida ("¿Qué hace BagCheck?") antes de recorrer Presets, búsqueda, reabastecimiento, estado de bolsas y opciones.
- **Icono personalizado de BagCheck:** Nuevo icono en la lista de AddOns (`IconTexture`) y en el botón del minimapa alineado al borde real del minimapa, con soporte para minimapas cuadrados.

## [0.4.0] - 2026-12-15
### Changed
- **Rebrand completo a BagCheck:** Carpeta y manifiesto renombrados a `addons/BagCheck/` y `BagCheck.toc`, con nuevas SavedVariables (`BagCheckDB` y `BagCheckCharDB`).
- **Comandos principales actualizados:** `/bagcheck` y `/bc` pasan a ser los comandos principales (`/prep` y `/prepcheck` se mantienen como alias heredados de compatibilidad).

### Added
- **Localización automática en 5 idiomas (`Locale.lua`):** Detección automática mediante `GetLocale()` para **Inglés** (`enUS`/`enGB`), **Español** (`esES`/`esMX`), **Portugués** (`ptBR`), **Francés** (`frFR`) y **Alemán** (`deDE`), más selector manual en **Opciones** y comando `/bc lang [auto|en|es|pt|fr|de]`.

### Improved
- **Interfaz intuitiva con etiquetas (`UI.lua`):** Nueva barra de acciones con botones etiquetados (**`Presets`**, **`Templates` / `Plantillas`**, **`Options` / `Opciones`**, **`? Guide` / `? Guía`**) y botones de acción directa (*CTAs*) clicables en el estado vacío cuando la lista aún no tiene ítems.
- **Tutorial interactivo de 5 pasos orientado al valor (`Tutorial.lua`):** Rediseñado con posicionamiento inteligente sin solapamientos (*zero-overlap*) e icono nativo de confirmación de WoW (`¡Probado!` / `Tried!`).
- **Botón `Learn AH` (`Aprender AH`) más claro:** Etiqueta y tooltip mejorados para explicar de forma directa la indexación única de ítems propios de **WoW: Forever** en la Casa de Subastas (con alias `/bc learnah` y `/bc indexah`).

## [0.3.6] - 2026-12-15
### Added
- **Tutorial interactivo en 7 pasos (`Tutorial.lua`):** Nueva guía visual paso a paso con foco dorado (*golden spotlight*) sobre cada sección de la interfaz y posicionamiento dinámico adaptable a la ventana.
  - Se abre automáticamente en el primer uso (`tutorialSeen`).
  - Accesible en cualquier momento desde el botón **`?`** en la cabecera, mediante `/prep tutorial` (alias `/prep guia` y `/prep guide`), o desde el botón de acceso directo en el panel de **Opciones**.

### Improved
- **`Indexar AH` más claro:** Tooltip e información in-game mejorados para explicar exactamente qué hace (aprende ítems propios de WoW: Forever en la Subasta), cuándo ejecutarlo (una sola vez por reino o tras actualizaciones de contenido) y cuántos ítems hay en caché.
- **Estado vacío de la lista:** Añadida una pista útil para primeros usuarios cuando el perfil activo aún no tiene ítems configurados.

## [0.3.5] - 2026-12-15
### Fixed
- **Vendor restock (`Restock.lua`):** Fixed `BuyMerchantItem` receiving bundle counts instead of individual item units in `Interface 16001`, and reported only actual bought units/copper on partial failures.
- **Bank withdrawal (`Restock.lua` / `Compat.lua`):** Added cursor check, slot reservation (`FindEmptyBagSlot`) to prevent async collisions, partial-stack & specialty-bag detection, and stopped falsely reporting moved items when bags are full.
- **Auto-sell + auto-repair race (`Restock.lua` / `Compat.lua`):** Verified `MerchantFrame:IsShown()` before selling junk and delayed `RepairAllItems()` by `0.5s` when junk was sold so `GetMoney()` reflects the sale.
- **Auction House (`Auction.lua`):** Fixed `currentScanNeeded` staying stuck after scans, added mutual exclusion with `Indexar AH`, guarded scan/retry timers with tokens, ignored unsolicited browse events, prevented double-click duplicate `ConfirmCommoditiesPurchase`, added `6.0s` quote timeout, checked effective unit price against `overpriced` (blocking bait listings + re-checking on quote), and reset scan state/results on `AUCTION_HOUSE_CLOSED`.
- **UI, Popovers & Minimap (`UI.lua` / `MinimapButton.lua` / `Options.lua`):** Raised `PrepCheckFrame` strata to `"HIGH"` so it never clips behind `AuctionHouseFrame`, clamped popovers to screen, hid `presetPopover` on `OnHide`, fixed autocomplete click race (`0.25s` + `IsMouseOver`) and added `Enter` to pick the first suggestion, guarded templates button/save in combat, computed header badge widths dynamically, cleaned `MinimapButton` `OnUpdate` on `OnHide` and refreshed tooltip on right-click, and validated `Settings.RegisterAddOnCategory`.
- **Catalog, Presets & Core (`ItemCatalog.lua` / `Profiles.lua` / `Core.lua`):** Stopped deleted default profiles from resurrecting on `/reload`, added Spanish accent normalization and exact-ID priority in `Search()`, prevented `LearnItem` from overwriting curated/AH categories, fixed strict level gates in `GetClassPreset` (including Rogue Lv60 poisons), validated `/prep preset` roles, made `checkWeaponEnchant` opt-in (`false` by default) to avoid false alerts on low-level/casters, skipped instance alerts on UI reload, and added `schemaVersion = 4` migration.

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
