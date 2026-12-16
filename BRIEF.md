# Brief del Proyecto — Addons para World of Warcraft: Forever

> **Nota para futuras sesiones:** Este documento es el contexto vivo del proyecto. Léelo al iniciar una nueva sesión y actualízalo cuando cambie la configuración, se creen addons o se publiquen nuevas versiones.

## 1. Objetivo del workspace
Diseñar, desarrollar, probar, mantener y publicar addons para **World of Warcraft: Forever**, manteniendo una estructura limpia, compatible con las restricciones del cliente y lista para distribuirse en **CurseForge**.

---

## 2. Configuración del entorno
Completa estos datos cuando los tengas a mano (puedes pedirle al agente que los actualice por ti):

- **Ruta local de `Interface/AddOns`:** `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`
- **Versión de `Interface` / Build confirmada:** `16001` (`1.60.1 71139`)
- **Autor / Usuario en CurseForge:** `FcoJequier`
- **Cuenta / Organización en GitHub:** `FcoJequier` (`https://github.com/FcoJequier/wow-forever-addons`)
- **Método de despliegue local preferido:** `Junction (vía scripts/Deploy-Addon.ps1, con fallback a Copy)`

---

## 3. Catálogo de addons

| Nombre | Carpeta | Estado | CurseForge Project ID | Descripción |
| :--- | :--- | :--- | :--- | :--- |
| `EnchantQueue` | `addons/EnchantQueue` | `MVP v0.1.0 (Pendiente prueba in-game)` | `PENDIENTE` | Cola de encantamientos en lote 100% ToS-compliant acoplada a ProfessionsFrame. |
| `BagCheck` | `addons/BagCheck` | `Aprobado en CurseForge como BagCheck (v0.3.4 live; v0.5.2 empaquetado localmente, pendiente subir a CurseForge)` | `1873404` | Rebrand completo a BagCheck (`BagCheck.toc`, `BagCheckDB`/`BagCheckCharDB`, `/bagcheck` y `/bc`), localización automática en 5 idiomas (`en`/`es`/`pt`/`fr`/`de`), ventana de `484px` con controles `-`/`+`/`x` siempre visibles, buscador limpio sin botón `Add`, monedas nativas oro/plata/cobre, botón claro `Ver precios en AH` (`Check AH Prices`) + pop-up modal `Confirmar compra` / `Cancelar` sin falsos positivos de subida de precio, seguimiento y sincronización de buzón (`MAIL_INBOX_UPDATE`), apertura/cierre automático en Subasta, guía interactiva de 6 pasos con spotlight dorado `3px`/halo/flecha animada (Paso 4 cubre ambos botones AH), icono personalizado, catálogo Classic + Forever (266 ítems verificados), auto-reparar/vender y alertas. |

---

## 4. Consideraciones técnicas de WoW: Forever
- **Cliente híbrido:** Combina estructura y APIs modernas (namespaces `C_*`) con mecánicas y contenido Classic-era. Al portar addons antiguos de Classic o Retail, revisar APIs obsoletas y firmas nuevas.
- **Verificado en Build `1.60.1 (71139)` (`Interface 16001`):**
  - La interfaz de profesiones usa `Blizzard_Professions` (`ProfessionsFrame`).
  - Encantamiento funciona sin *Vellums* (aplicación directa sobre objetos en bolsas o equipados) usando `C_TradeSkillUI.CraftEnchant`, `C_Item.ReplaceEnchant` y `transaction:GetEnchantAllocation()`, que devuelve un `ItemMixin`.
- **Restricciones en combate:** *Forever* restringe/protege información sensible en combate (salud, nombres, amenaza, combat log). Los addons deben degradar con elegancia fuera/dentro de combate y respetar `InCombatLockdown()` para evitar *taint* o errores de UI.
- **Depuración recomendada en el cliente:**
  - Activar errores de Lua: `/console scriptErrors 1`
  - Recargar interfaz tras cambios: `/reload`
  - Recomendado tener instalados **BugGrabber** + **BugSack** en el cliente de pruebas para capturar trazas completas.

---

## 5. Flujo de publicación en CurseForge
1. **Crear el proyecto (una sola vez):** en [authors.curseforge.com](https://authors.curseforge.com/), crear el proyecto bajo la categoría correspondiente de WoW y copiar el **Project ID**.
2. **Registrar el ID en el código:** añadir `## X-Curse-Project-ID: <ID>` en el `.toc` y actualizar la tabla de la sección 3 de este brief.
3. **Empaquetado:** usar `.pkgmeta` compatible con `BigWigsMods/packager` (por GitHub Actions al crear un tag `vX.Y.Z`) o generar un `.zip` limpio donde la raíz contenga únicamente la carpeta `<AddonName>/`.
4. **Checklist pre-release:**
   - [ ] `## Interface:` actualizado en el `.toc`
   - [ ] Sin errores de Lua con `/console scriptErrors 1`
   - [ ] `CHANGELOG.md` y `## Version:` actualizados
   - [ ] Probado en el cliente de WoW: Forever dentro y fuera de combate
