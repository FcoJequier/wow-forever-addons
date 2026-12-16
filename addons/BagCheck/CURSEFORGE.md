# BagCheck

**BagCheck** (`v0.5.2`) is a lightweight, 100% out-of-combat preparation checklist for **World of Warcraft: Forever** (`Interface 16001`). Build role- and level-appropriate consumable lists in seconds, check durability and bag space at a glance, and restock from **Vendors**, your **Bank**, or the **Auction House** in one click.

> **Upgrading from v0.3.4 (`PrepCheck`)?** BagCheck `v0.5.2` uses the `BagCheck/` addon folder (`BagCheck.toc`, `BagCheckDB`/`BagCheckCharDB`) and `/bagcheck` / `/bc` primary commands (`/prep` and `/prepcheck` remain active as legacy aliases). If you still have the old `Interface\AddOns\PrepCheck\` folder from `v0.3.4`, you can safely delete it after installing `BagCheck/`.

### What's New in v0.5.2
- **Clean Purchase Confirmation Pop-Up (`Confirm Buy` / `Cancel`):** Clicking **`Buy`** on any row opens a dedicated confirmation pop-up right over BagCheck showing the item, quantity, native gold/silver/copper total, and clear warnings if the live price jumped or exceeds your cap (`ESC` cancels cleanly).
- **Fixed False "Price Rose" Warnings:** Live commodity quotes now compare the actual total cost against your scanned total instead of only the cheapest single unit, preventing false warnings when buying across multiple stacks.
- **Clearer AH Action Button (`Check AH Prices`):** Renamed `"Scan Missing on AH"` to **`Check AH Prices (N)`** with an explanatory tooltip, and updated Tutorial Step 4 to highlight both bottom AH buttons together.

### Earlier in v0.5.1 & v0.5.0
- **High-Contrast Tutorial Spotlight & Animated Arrow:** The 6-step interactive guide now highlights UI targets with a crisp `3px` solid gold border, a soft pulsing outer halo, and an animated pointer arrow that never blocks clicks.
- **Native WoW Coin Icons:** Vendor estimates and Auction House prices now render with Blizzard's native **Gold / Silver / Copper** coin icons in a compact format instead of `g`/`s`/`c` letters.
- **Silent AH Pre-Quoting & Snappier Modern Scans:** Background pre-quoting stays completely silent after scanning (no `"Checking price..."` flash on buttons), while modern AH scans step faster (`0.08s` between queries) and pre-quote the next buyable item in `0.05s` right after scanning or buying.
- **Cleaner Search Bar (`[ Search... ] x [10]`):** Removed the redundant **Add** button — just type to pick from live autocomplete suggestions or press **Enter** to add items straight to your list.

### Earlier in v0.5.0
- **Mailbox Tracking (Never Double-Buy):** Items you purchase on the AH are tracked as waiting in your mailbox (**`(Mail: N)`** / **`In Mail`**) and synced automatically whenever you open your mailbox, so BagCheck never re-scans or buys items you already have waiting to be looted.
- **Always-Visible Row Controls (`-` / `+` / `x`):** Expanded the checklist window to `484px` so you can adjust quantities or remove items anytime, even while Auction House prices and **`Buy`** buttons are shown.
- **Auto-Open & Auto-Close at the Auction House:** BagCheck now opens automatically when you visit an Auctioneer (and closes when you walk away if it opened automatically). Can be toggled anytime in **Options**.

### Earlier in v0.4.1 & v0.4.0
- **Strict Lv. 1–60 Preset Filtering & 6-Step Interactive Guide:** Level-safe starter presets and a zero-overlap 6-step walkthrough (`? Guide` / `/bc tutorial`) with native `Tried!` badges.
- **Automatic 5-Language Support & Custom Icon:** Auto-detects **English**, **Spanish**, **Portuguese**, **French**, and **German** (`GetLocale()`), with labeled toolbar buttons (`Presets`, `Templates`, `Options`, `? Guide`), clickable empty-state CTAs, clearer `Learn AH`, and a custom BagCheck icon.

![BagCheck v0.5.2 Presets and UI](https://raw.githubusercontent.com/FcoJequier/wow-forever-addons/main/docs/images/bagcheck-presets.jpg)

---

## Quick Start (3 Steps)

1. **Open BagCheck:** Type `/bagcheck` or `/bc` (or click the **minimap button** — or just open the **Auction House**). Follow the **6-step interactive guide** on your first launch, or click **`? Guide`** anytime.
2. **Load your preset:** Click **`Presets`** in the toolbar (or the empty-state CTA), choose your **role** (e.g. Shaman: *Enhancement / Elemental / Restoration*), and BagCheck fills a **conflict-free** list scaled to your exact character level.
3. **Learn your server's Auction House items (once per realm):** Next time you visit the AH, click **`Learn AH`** (or type `/bc learnah`). **This is a one-time WoW: Forever item indexer** — it scans *Consumables*, *Trade Goods*, *Ammo*, and *Miscellaneous* so custom Forever items appear in live autocomplete search. You only need to run it once per realm (or after server content updates).

---

## How to Use Every Feature

### 1. Adding Items (No Item IDs Needed)
- **Live Autocomplete Search:** Type 2+ letters in the search bar (accents optional, e.g. `pocion` finds `Poción`, `elixir` finds Forever elixirs). Click any suggestion (or press **Enter**) to add it immediately using the quantity in the box next to it.
- **Drag & Drop:** Drag any item from your bags and drop it anywhere on the BagCheck window.
- **Shift-Click / ID / Link:** Focus the search box and Shift-click an item, or paste an itemID/link.
- **Adjust Quantities:** Use `-` / `+` on any row (`Shift+Click` for ±5), or `x` to remove — always visible even while shopping at the AH.

### 2. Profiles & Shared Templates (`Templates`)
- Use **`<`** / **`>`** to switch profiles (*Mazmorra*, *Raid*, *Farmeo*, or create your own with **`+`** / delete with **`-`**).
- Click **`Templates`** to save your active profile as an **account-wide template** and load it on your alts.

### 3. Restocking in 1 Click (Out of Combat Only)
- **At a Vendor:** The footer button changes to **`Buy Missing (N)`** showing exact missing units and gold cost preview. Optional **Auto-Repair** and **Auto-Sell Junk** are available in **Options**.
- **At the Bank:** The footer button changes to **`Withdraw Missing (N)`** to pull exact missing quantities from your bank and bank bags (supports partial stacks and specialty bags).
- **At the Auction House:**
  - **Auto-Open / Auto-Close:** BagCheck opens automatically when you talk to an Auctioneer and closes when you leave (if auto-opened; toggleable in **Options**).
  - **`Learn AH` (One-Time WoW: Forever Item Indexer):** Click once per realm (or after server content updates) to teach BagCheck your server's custom WoW: Forever consumables, reagents, ammo, and trade goods for live search.
  - Click **`Check AH Prices (N)`** to look up cheapest prices for missing items (skipping units already waiting in your mailbox).
  - Each row shows the lowest unit price in native gold/silver/copper icons compared against your historical average (`-X%` green / `+X% !` red) and cached NPC vendor prices (`Vend!`).
  - Click **`Buy`** on any row to open the **Confirm Purchase** pop-up showing total cost and any price-jump or overprice warnings, then click **`Confirm Buy`** (or press `ESC` / **`Cancel`**).
  - **Mailbox Sync:** Purchased items are marked **`(Mail: N)`** / **`In Mail`** automatically and synced when you open your mailbox so you never buy twice.
  - **Overprice Shield:** Purchases above your configured `%` cap are flagged automatically to prevent bait listings. **Hold `Shift` while clicking `Buy`** to override.

![BagCheck v0.5.2 in the Auction House](https://raw.githubusercontent.com/FcoJequier/wow-forever-addons/main/docs/images/bagcheck-main.jpg)

### 4. Smart Alerts, Language & Native Options (`Options`)
- Open *Options → AddOns → BagCheck* (or click **`Options`** / type `/bc options`) to configure:
  - Addon language (`Auto`, `English`, `Español`, `Português`, `Français`, `Deutsch`)
  - Auto-open BagCheck at the Auction House (on by default)
  - Auto-repair & auto-sell junk at vendors
  - Discreet alerts on **Ready Check** and **dungeon/raid entry** (15s anti-spam cooldown)
  - Optional **weapon temporary enchant check** (off by default so low-level/caster characters don't get false warnings)
  - Minimum durability (`%`), minimum free bag slots, AH overprice cap (`%`), and minimap button visibility

---

## Slash Commands
- `/bagcheck` or `/bc` — Toggle the window (`/prep` and `/prepcheck` also work as legacy aliases)
- `/bc show` | `/bc hide` — Open or close the window
- `/bc profile <name>` — Select or create a profile
- `/bc add <itemID|link> [qty]` — Add/update an item (`0` removes it)
- `/bc preset [role]` — Apply a level/role preset (`MELEE`, `CASTER`, `HEALER`, `TANK`, `RANGED`, `GUN`)
- `/bc template save [name] | load <name> | list` — Manage shared templates
- `/bc tutorial` (or `/bc guide`) — Toggle the 6-step interactive guide
- `/bc lang [auto|en|es|pt|fr|de]` — View or change the addon language
- `/bc learnah` (or `/bc indexah`) — Learn WoW: Forever items from the open Auction House
- `/bc ah` — Show AH backend status and cached item count
- `/bc options` (or `/bc config`) — Open the native WoW Options panel
- `/bc minimap` — Toggle the minimap button
- `/bc resetpos` — Center the window on screen

---

## Recommended Media / Screenshots for CurseForge
Upload these captures under *CurseForge → Edit 'BagCheck' → Media*:
1. **Main checklist + AH window side-by-side** (showing labeled toolbar, quality borders, progress bars, durability/bags badges, and live AH prices)
2. **6-Step Interactive Guide + Presets popover**
3. **Autocomplete dropdown open** (typing `elixir` or `pocion` showing Forever items)
4. **Native Options panel (`Options`)**

---

## Safety & ToS Compliance
- **100% out-of-combat:** Automatically switches to read-only mode during `InCombatLockdown()`.
- **No unattended automation:** Every purchase, bank withdrawal, and scan requires an explicit user click.
- **Open Source (MIT License):** Bug reports and new WoW: Forever item IDs are welcome on [GitHub](https://github.com/FcoJequier/wow-forever-addons).
