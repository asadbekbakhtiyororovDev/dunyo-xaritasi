# AGENTS.md — project guide for AI assistants

Read this file fully before changing anything. Updated 2027-01-02.

## Owner and goal
- Owner communicates in **Uzbek**; reply in Uzbek.
- Godot world map: click a country to see income, spending, debt, trade, rivals, disputes, alliances, military.
- Data must come **only from open official sources**. Never invent numbers or political claims.
- Design: **pure black background with smooth white lines**.
- Languages: uz, en, ru, zh, ko, es.
- Owner wants updates in the installed APK without downloading files by hand.

## Stack
Godot **4.8**, GDScript, `gl_compatibility`. UI built in code, comments in Uzbek. No addons. Package `com.asadbek.dunyoxaritasi`.

## Files
| File | Purpose |
|---|---|
| `boot.tscn`, `boot.gd` | Entry; downloads and loads `update.pck`, opens `main.tscn` |
| `main.tscn` | Root uses `extra.gd` |
| `extra.gd` → `military.gd` → `main.gd` | Script inheritance chain. extra: compare, panel resize, search suggestions, outdated mark, dynamic trade years. military: Military tab. main: map, UI, other tabs, fetching |
| `charts.gd`, `hs.gd`, `hs.json`, `i18n.json` | Charts, HS chapter names, UI strings (extra/military strings live in their scripts) |
| `relations.json` | Hand-curated blocs and disputes with source links |
| `countries_1..4.json` | Natural Earth map data |
| `icon.svg` | App icon |
| `tools/collect.py`, `tools/military.py`, `tools/models.py` | CI data collectors |
| `.github/workflows/android.yml`, `data.yml` | Release build; data collection into branch `data` |

## Data
- World Bank WDI/IDS (budget, debt, military spending from SIPRI, personnel from IISS), UN Comtrade public preview, IMF PortWatch, cbu.uz FX.
- UNROCA (`military.json`): equipment as reported by governments, non-commercial use only. Many states do not report.
- UCDP/PRIO Armed Conflict Dataset 26.1 (CC BY 4.0); URL is version-pinned in `military.py`.
- Nuclear warheads: SIPRI Yearbook 2026 estimates, hard-coded in `military.gd`; update yearly.
- No open official data on conventional bomb stocks; no official "strongest weapon" ranking, so none is shown.
- Model names link to Wikipedia search, labelled as unofficial.

## Caching
`fetch()`: device cache (1 day) → `<md5(url)>.json` on branch `data` → live API → stale cache. `collect.py` must build the exact same URL strings as the app. Military and compare queries are not pre-collected.

## Release
- Push to `main` (not only `*.md`) → APK, `update.pck`, `version.json` released as `v<run>`.
- APK is signed with secret `KEYSTORE_BASE64` (configured). Never commit the key.
- `boot.gd` removes a pack that failed to start (`user://booting`). Do not remove this.
- Changes to `boot.gd`, permissions, icon, package or Godot version need a new APK.
- Repo must stay public.

## Open items
- Flags not added.
- Only 5 disputes in `relations.json`; bloc memberships not all verified.
- Translations not reviewed by native speakers.
- Auto-update not yet confirmed on a phone.

## Testing
`godot --headless --import` then `godot --headless --quit-after 120`; no script errors allowed.
