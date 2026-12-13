# PrepCheck

Asistente de preparación pre-salida para **World of Warcraft: Forever** (`Interface 16001`), 100% fuera de combate.

## Características (v0.3.3)
- **Buscador con autocompletado (1 clic):** Busca por nombre (inglés/español) o ID entre **265 consumibles/reactivos Classic y WoW: Forever (`1.60.1`)** (incluyendo líneas completas de *Arcane/Cleric/Mageblood*, *Frenzy/Spellblasting/Mender's*, *Natural Flasks* y *Oils* de Enchanting) más cualquier ítem aprendido automáticamente en bolsas, vendedor o AH.
- **Indexador de AH (`Indexar AH` / `/prep indexah`):** Al abrir la Casa de Subastas, indexa con paginación completa y progreso en vivo (*Consumibles*, *Comercio*, *Munición*, *Varios*), resolviendo nombres asíncronos automáticamente.
- **Perfiles, presets por nivel/rol y plantillas compartidas:** Organiza listas para *Mazmorra*, *Raid*, *Farmeo*, elige tu rol con el botón **`P`** (escalado automático al nivel de tu personaje) o compártelas entre alters con el botón **`T`**.
- **Interfaz nativa de Blizzard:** Ventana con `BasicFrameTemplateWithInset`, barras de progreso por ítem, bordes de calidad, y badges de **Durabilidad**, **Bolsas libres** y **Buff temporal de arma**.
- **Reabastecimiento en 1 clic:**
  - **Vendedor:** Botón **Comprar faltantes** con vista previa/costo, caché de precios NPC y opciones de **auto-reparar** y **auto-vender basura gris**.
  - **Banco:** Botón **Retirar faltantes** para mover exactamente las unidades que te faltan.
  - **Casa de Subastas (AH):** **Buscar faltantes en AH**, comparación contra historial y vendedor NPC (`Vend!`), **protección contra sobreprecio** (`+X% !`, `Shift+clic` en `$` para forzar) y compra con confirmación explícita.
- **Alertas inteligentes y Opciones nativas:** Avisos fuera de combate en *Ready Check* y al entrar a instancia, configurables desde *Opciones → AddOns → PrepCheck* (botón `O` o `/prep options`).
- **Botón de minimapa:** Clic izquierdo abre/cierra la ventana; clic derecho cambia de perfil; arrastrar reposiciona el botón.
- **Seguro en combate:** Pasa automáticamente a modo solo lectura durante `InCombatLockdown()`.

## Comandos
- `/prep` o `/prepcheck` — Abre o cierra la ventana.
- `/prep profile <nombre>` — Selecciona o crea un perfil.
- `/prep add <itemID|link> [cantidad]` — Agrega o actualiza un ítem en el perfil activo.
- `/prep preset` — Aplica el preset recomendado para tu clase.
- `/prep options` o `/prep config` — Abre el panel de Opciones nativo.
- `/prep template save [nombre] | load <nombre> | list` — Gestiona plantillas compartidas entre personajes.
- `/prep ah` — Muestra el backend de Subasta detectado, si está abierta y cuántos ítems hay en caché.
- `/prep indexah` — Indexa en el autocompletado los ítems de WoW: Forever listados en la AH.
- `/prep minimap` — Muestra u oculta el botón del minimapa.
- `/prep resetpos` — Centra la ventana en pantalla.
- `/prep debug` — Activa o desactiva trazas de depuración.

## Despliegue local
Desde la raíz del repositorio:
```powershell
powershell -ExecutionPolicy Bypass -File scripts/Deploy-Addon.ps1 -AddonName PrepCheck
```
Luego ejecuta `/reload` dentro del cliente de WoW: Forever.
