# AGENTS.md — project guide for AI assistants

Read this file fully before changing anything. Written 2027-01-02.

## Owner and goal
- Owner communicates in **Uzbek**; reply in Uzbek.
- App idea, as the owner asked: a Godot world map. Click a country to see annual income, spending and debt
  (income sources, what money was spent on, who is owed how much), top products and who buys them,
  what share of a product is bought from which country, competitors and who leads, disputes
  (reasons, measures taken), alliances (reasons: economic, military, technological).
- Data must come **only from open official sources**. Never invent numbers or political claims.
- Design to keep: **pure black background with smooth white lines**.
- Languages: Uzbek, English, Russian, Chinese, Korean, Spanish.
- Owner wants to get updates in the installed APK without downloading files by hand.

## Stack
Godot **4.8**, GDScript, `gl_compatibility` renderer. All UI is built in code. Code comments are in Uzbek.
No external addons. Android package: `com.asadbek.dunyoxaritasi`.

## Files
| File | Purpose |
|---|---|
| `boot.tscn`, `boot.gd` | Entry point. Downloads `update.pck` from the latest GitHub release, loads it, opens `main.tscn` |
| `main.tscn`, `main.gd` | Map, UI, all tabs, data fetching |
| `charts.gd` | Line and bar chart control |
| `hs.gd`, `hs.json` | Names of the 97 HS product chapters, 6 languages |
| `i18n.json` | UI strings: `t[key]` is an array in the order of `langs` (uz, en, ru, zh, ko, es) |
| `relations.json` | Hand-curated blocs and disputes with source links |
| `countries_1..4.json` | Map data from Natural Earth: `iso`, `n` (Comtrade numeric code), `name{lang}`, `c` (label lon/lat), `p` (rings). Split to keep files under 64 KB |
| `export_presets.cfg` | Android preset; `include_filter` must keep `*.json,version.txt` |
| `version.txt` | `0` in the repo; CI writes the run number |
| `tools/collect.py` | Data collector run by CI |
| `.github/workflows/android.yml` | Builds APK + `update.pck` + `version.json`, publishes release `v<run>` |
| `.github/workflows/data.yml` | Runs the collector (Mon and Thu 01:00 UTC, on `tools/**` changes, or manually), pushes to branch `data` |

## Tabs in main.gd
Budget `show_budget` · Exports/Imports `show_trade` (product click: `show_product`) · Debt `show_debt` ·
Rivals `show_rivals` · Relations `show_relations` · Sea trade `show_sea` · FX rates `show_fx`.

## Data
| Data | Source |
|---|---|
| Budget, revenue, spending, central government debt | World Bank API, WDI |
| External public debt by creditor | World Bank IDS (source 6); low/middle-income countries only |
| Trade by partner and HS chapter | UN Comtrade public preview (no key, max 500 rows, rate limited) |
| Seaborne trade, chokepoints | IMF PortWatch ArcGIS: `Daily_Ports_Data`, `Daily_Chokepoints_Data`, `PortWatch_chokepoints_database` |
| FX rates | Central Bank of Uzbekistan JSON (fetched live) |

### How caching works (important)
`fetch()` order: device cache `user://<md5(url)>.json` (1 day) → file `<md5(url)>.json` on branch `data` →
live API → stale device cache.
`tools/collect.py` names files by the md5 of **the exact URL string the app builds**.
If you change a URL in `main.gd`, change it in `collect.py` too, or the database is silently missed.
Not pre-collected (always live): product-by-partner queries, FX rates.

### Rivals
Not an official ranking. For the country's top 4 export chapters, every reporter is ranked; overlap score
is the sum of `min(own, theirs)`. Keep the on-screen disclaimer.

### relations.json
`blocs[]`: `name`, `kind`, `why` (each `{lang: text}`), `url`, `m` (ISO3 members), `id` (only `EU`).
`tensions[]`: `a`, `b` (ISO3 lists, or `["EU"]`), `title`, `why`, `measures[]` (`{lang: text}`), `src` (`[label, url]`).
Every dispute needs a source link; mark press sources as press.

## Release and update flow
1. Push to `main` (not only `*.md`) → `android.yml` publishes a release with the APK, pack and version.
2. Installed app compares `releases/latest/download/version.json` with its version, downloads and
   verifies `update.pck` (sha256), and loads it.
3. `boot.gd` writes `user://booting` before loading a pack and `main.gd` deletes it once started;
   if it is still there next launch, the pack is discarded. Do not remove this.
4. Changes to `boot.gd`, permissions, package or Godot version need a new APK.
- The repo must stay **public**: the app reads releases and branch `data` without a token.
- If CI fails, it publishes a prerelease `log-<run>` with the end of the build log.

## Status on 2027-01-02
Working: APK build (release v3); World Bank collection (all countries); PortWatch (180 countries, 28 chokepoints).
Debt: 108 requests succeeded, 69 returned no JSON (probably mostly high-income countries, not confirmed).
**Not yet verified:** Comtrade collection (no files published at time of writing), the app on a real phone
with live data, and the auto-update on a phone. Check `meta.json` on branch `data` for current state.

## Known issues
- `YEARS` in `main.gd` is fixed at 2025, 2024, 2023, while `collect.py` derives years from today's date.
  They match in 2027 only; make the app derive them too.
- The APK is debug-signed with a new key on every build unless secret `KEYSTORE_BASE64` is set
  (alias `androiddebugkey`, password `android`), so installing a newer APK requires uninstalling first.
- Only 5 disputes are entered; military conflicts are not covered. Bloc membership lists were not each
  verified against official sites.
- Translations were machine-written by an AI and not reviewed by native speakers.
- CJK text relies on system fonts.

## Ideas discussed, not built
Side-by-side country comparison, wider dispute coverage, flags, Uzbek search aliases, app icon,
permanent signing key, feed of official trade and sanctions announcements.

## Testing
Open in Godot 4.8 and press F5 (the update check is skipped in the editor). Headless check:
`godot --headless --import` then `godot --headless --quit-after 120`; there must be no script errors.
