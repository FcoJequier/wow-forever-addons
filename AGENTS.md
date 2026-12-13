# Reglas del proyecto: WoW Forever Addons

Este archivo se carga automáticamente en cada sesión de Antigravity cuando esta carpeta es el workspace activo.

## Idioma y comunicación
- Responde al usuario siempre en **español**.
- El código Lua, los identificadores de la API de WoW y los metadatos estándar de `.toc`/`.pkgmeta` van en inglés (los comentarios técnicos pueden ir en español o inglés según convenga).

## Protocolo de inicio de sesión
- Antes de empezar cualquier tarea nueva sobre un addon o configuración, lee [BRIEF.md](./BRIEF.md) para conocer:
  - La ruta local de `Interface/AddOns` del usuario y la versión de `Interface` confirmada.
  - El catálogo de addons activos, sus estados y sus Project IDs en CurseForge.
  - Las decisiones o preferencias acumuladas del proyecto.
- Cuando se cree un nuevo addon, se obtenga un `Project ID` de CurseForge o cambie el estado de un proyecto, actualiza la tabla correspondiente en `BRIEF.md`.

## Cliente objetivo: World of Warcraft: Forever
- **TOC Interface:** Usa `## Interface: 16001` por defecto, pero verifica siempre contra el valor confirmado en `BRIEF.md` o el cliente instalado del usuario.
- **Arquitectura híbrida:** *Forever* corre sobre un cliente de estructura moderna (soporta namespaces `C_*` modernos) aplicado a un mundo Classic-era.
- **Restricciones de combate:** En *Forever* el acceso a datos sensibles durante combate (vida, nombres, amenaza, combat log / damage meters) está restringido o protegido. No diseñes lógica que dependa de leer valores secretos/protegidos en combate; maneja valores nulos o protegidos de forma segura y respeta `InCombatLockdown()`.

## Convenciones de Lua (WoW / Lua 5.1)
- No contamines el entorno global (`_G`). Usa `local addonName, ns = ...` para compartir estado entre archivos del mismo addon.
- Inicializa `SavedVariables` y `SavedVariablesPerCharacter` dentro del evento `ADDON_LOADED` comprobando `if arg1 == addonName then ... end`.
- Evita *taint* en combate: no modifiques frames protegidos ni atributos seguros mientras `InCombatLockdown()` sea `true`.
- Desregistra eventos que ya no necesites (por ejemplo, `ADDON_LOADED` tras inicializar) y evita `OnUpdate` sin *throttling*.

## Estructura estándar de cada addon
Cada addon vive bajo `addons/<AddonName>/`:
```text
addons/<AddonName>/
├── <AddonName>.toc
├── Core.lua
├── README.md
├── CHANGELOG.md
├── LICENSE
└── .pkgmeta
```
- El nombre de la carpeta y el del archivo `.toc` deben coincidir exactamente (`<AddonName>/<AddonName>.toc`).

## Publicación en CurseForge
- Incluye `## X-Curse-Project-ID: <ID>` en el `.toc` en cuanto exista el proyecto en CurseForge.
- Mantén `.pkgmeta` compatible con `BigWigsMods/packager` (excluyendo archivos de desarrollo si corresponde) y usa tags semánticos `vX.Y.Z` para releases automáticos mediante GitHub Actions o empaquetado `.zip` limpio.
