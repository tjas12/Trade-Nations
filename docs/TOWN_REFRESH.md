# Town controls and visual refresh

These are interface choices for the offline project. They add no historical unlocks, production rules or assets from the archived app.

## Using the controls

- Tap **Town → Work** to see unstaffed buildings, items awaiting pickup and the next production or tax timer. Tap **+ Worker** or **+ Hauler** to assign one free villager. Tap the building name to find it on the map and open its details. A blue cap marks a free villager, a green cap marks a worker and a straw hat marks a hauler.
- Tap the quantity above a building to collect there. **Collect** on the toolbar picks up across town. Any goods that exceed storage capacity remain on site. Tax earnings and goods are listed separately.
- **Town → Storage** lists stock against capacity. **Market** on a row takes you to that good. The quantity controls preview the payout. **Max** selects up to 100 whole units, and only **Sell** makes the sale. The quantity returns to one after selling.
- **Build** groups the catalog into House, Work, Shops, Storage, Decor and Town. Tap an unavailable card to see its missing materials or prerequisite. The first Small Cottage is marked as the starter home. Use the existing Town Hall's Overview for civic upgrades.
- On a landscape phone, tap **More** or swipe the toolbar sideways for the remaining actions. **Center** returns to the settlement. Pending level rewards appear when you return to the map. Wait for **Offline: ready** before disconnecting.

## Compatibility and implementation

The game keeps save version 5, all existing level data, local autosaves and the same background pause behavior. There are no new save fields, remote calls, accounts or dependencies. Presentation code reads the current town, including existing aliases and earned unlocks.

- `scripts/ui/town_activity.gd` describes pickup, capacity, staffing, cycle and tax state. Paid jobs continue to use their reserved inputs and selected recipes. The work list orders tasks on opening and keeps row positions stable during live updates.
- `scripts/ui/town_board.gd` resolves each action against the current building ID. If the action changed between touch down and release, the row refreshes and waits for another tap.
- `scripts/ui/town_panels.gd` keeps the market heading, Close and receipt outside the scrolling goods list. The existing market manager checks and executes the sale.
- `assets/ui/villagers.svg` and `assets/ui/town_icons.svg` are original vector sheets made for this project. Villager offsets and footsteps affect drawing only. The meadow uses a cached surface and shared corner colors. The source archive and converted artwork are unchanged.

## Verification

Run `python tools/validate_godot.py --godot godot --graphical` with the project's Godot version. The Town scenario uses an isolated test town. It checks on-map pickup, jobs, changing action targets, full storage, exact payouts, tax collection, removing a site, and landscape layout with all materials unlocked. Graphical runs save town screenshots in `.validation/`. The existing browser test checks the exported app's IndexedDB save and offline recovery.

For physical-device checks, see [MOBILE_TESTING.md](../MOBILE_TESTING.md). Include a short swipe through the new drawers and a return to an existing town after closing the app. Automated desktop tests do not establish physical iPhone performance.
