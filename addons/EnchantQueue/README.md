# EnchantQueue

[![WoW: Forever](https://img.shields.io/badge/WoW%3A%20Forever-1.60.1%20(Interface%2016001)-blue)](#compatibility)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)

Batch enchanting queue panel docked to the Enchanting window (`ProfessionsFrame`) for **World of Warcraft: Forever** — **100% ToS-compliant (1 hardware event = 1 action)**.

> *(Español más abajo / Spanish documentation below)*

---

## English

### Overview
In Classic-era Enchanting (without Enchanting Vellums), enchanting multiple pieces of gear or repeating enchants on target items requires repeatedly selecting the recipe, clicking **Enchant**, clicking the target item in your bags or character sheet, and confirming enchant replacements.

**EnchantQueue** streamlines this workflow with a clean queue panel attached to the `Blizzard_Professions` Enchanting UI. You build a list of enchant tasks once and step through the queue using a single dedicated button.

### 100% Legal & ToS-Compliant
- **1 Hardware Event = 1 Action:** EnchantQueue **never** automates clicks, hooks protected hardware functions, or runs background auto-craft loops.
- Every click on the **Enchant Next** action button executes **at most one** protected API action:
  1. `C_TradeSkillUI.CraftEnchant` onto the queued target item (`ItemMixin` allocation), **or**
  2. `C_Item.ReplaceEnchant` when an item already has an enchant and awaits replacement confirmation.
- **Combat Safe:** Respects `InCombatLockdown()` and never modifies protected frames during combat.

### Compatibility
- **Client:** World of Warcraft: Forever — **Build 1.60.1 (71139)**
- **TOC Interface:** `16001`
- **Architecture:** Uses the hybrid `Blizzard_Professions` API (`C_TradeSkillUI.CraftEnchant`, `C_Item.ReplaceEnchant`, `transaction:GetEnchantAllocation()` returning `ItemMixin`), designed for Classic-era enchanting without Vellums.

### How to Use (Step by Step)
1. Open your **Enchanting** profession window (`ProfessionsFrame`). The **EnchantQueue** panel opens alongside it (or toggle it with `/eq`).
2. Select the enchant recipe you want to apply in the Professions UI.
3. Add the target item(s) (from your bags or equipped slots) and desired quantity/entries to the queue.
4. Click the queue's **Action / Enchant Next** button once per step:
   - First click casts the enchant on the next queued target item.
   - If the target item already has an existing enchant, click once more to confirm `ReplaceEnchant`.
5. Repeat clicking until the queue is finished. You can clear, remove, or pause items in the queue at any time.

### Slash Commands
- `/eq show` | `toggle` — Toggle the EnchantQueue panel.
- `/eq reset` — Reset queue progress.
- `/eq bind <KEY>` — Set or inspect the keyboard shortcut (default `SPACE`, also configurable directly from the panel).
- `/eq macro` — Create or show the `/click EnchantQueueActionButton` macro.
- `/enchantqueue` — Full alias for `/eq`.

### Installation
- **CurseForge:** Install via the CurseForge app or extract the release `.zip` into your `_forever_\Interface\AddOns\` folder so that `EnchantQueue\EnchantQueue.toc` exists.
- **Local Development (PowerShell):** From the repository root, run:
  ```powershell
  .\scripts\Deploy-Addon.ps1 -AddonName EnchantQueue
  ```
  Then type `/reload` in-game.

---

## Español

### ¿Qué hace EnchantQueue?
En la era Classic (sin pergaminos / *Vellums*), encantar varios objetos o repetir encantamientos sobre equipo requiere seleccionar manualmente la receta, pulsar **Encantar**, hacer clic en el objeto objetivo y confirmar el reemplazo cada vez.

**EnchantQueue** acopla un panel de cola de encantamientos a la ventana de profesión (`ProfessionsFrame`) para que puedas preparar tus objetivos una sola vez y ejecutarlos en orden desde un único botón.

### 100% Legal y compatible con las normas (ToS-Compliant)
- **1 evento de hardware = 1 acción:** EnchantQueue **no** automatiza clics, **no** encadena acciones ni ejecuta bucles sin interacción del jugador.
- Cada clic del usuario ejecuta **como máximo una** acción:
  1. Lanzar el encantamiento (`C_TradeSkillUI.CraftEnchant`) sobre el objeto objetivo en cola (`ItemMixin`), **o**
  2. Confirmar el reemplazo (`C_Item.ReplaceEnchant`) si el objeto ya poseía un encantamiento previo.
- **Seguro en combate:** Respeta `InCombatLockdown()` y evita modificar frames protegidos durante combate.

### Compatibilidad
- **Cliente:** World of Warcraft: Forever — **Build 1.60.1 (71139)**
- **TOC Interface:** `16001`
- **APIs verificadas:** `Blizzard_Professions`, `C_TradeSkillUI.CraftEnchant`, `C_Item.ReplaceEnchant`, `transaction:GetEnchantAllocation()` (`ItemMixin`), sin *Vellums*.

### Cómo usarlo paso a paso
1. Abre tu ventana de **Encantamiento** (`ProfessionsFrame`). El panel de **EnchantQueue** aparecerá acoplado (o puedes mostrarlo/ocultarlo con `/eq`).
2. Selecciona la receta de encantamiento que quieres aplicar.
3. Añade a la cola el objeto o los objetos objetivo (desde tus bolsas o equipo equipado).
4. Haz clic en el botón de ejecución de la cola **una vez por cada paso**:
   - Un clic aplica el encantamiento al siguiente objeto de la cola.
   - Si el objeto ya tenía un encantamiento, haz un clic adicional para confirmar el reemplazo (`ReplaceEnchant`).
5. Repite hasta completar la cola.

### Comandos
- `/eq show` | `toggle` — Muestra u oculta el panel.
- `/eq reset` — Reinicia el progreso de la cola.
- `/eq bind <TECLA>` — Configura o muestra el atajo de teclado (por defecto `SPACE`, también configurable con un clic desde el panel sin usar la rueda del ratón).
- `/eq macro` — Crea o muestra la macro `/click EnchantQueueActionButton`.
- `/enchantqueue` — Alias completo de `/eq`.

### Licencia
Distribuido bajo la licencia [MIT](./LICENSE).
