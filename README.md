# ShadyDealer

[![CI](https://github.com/Kdcargill/ShadyDealer/actions/workflows/ci.yml/badge.svg)](https://github.com/Kdcargill/ShadyDealer/actions/workflows/ci.yml)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![CurseForge](https://img.shields.io/badge/CurseForge-ShadyDealer-F16436?logo=curseforge&logoColor=white)](https://www.curseforge.com/wow/addons/shadydealer)

A rogue supplies addon for **World of Warcraft: Forever**. It has its own menu window, drawn to look like EllesmereUI's options panel: a sidebar, a header with tabs, striped rows, switches, sliders and dropdowns, kept compact (760 x 480, slim rows). Every slider's number box can be typed in too: click it, type a number, and press Enter (Escape puts the old one back). Stock targets go up to 1000 that way, past the slider's 100. It is not part of EllesmereUI. If EllesmereUI is installed, ShadyDealer only borrows its accent color and font so the two match. Without it, ShadyDealer uses EllesmereUI's default bronze for WoW Forever.

<p align="center">
  <img src="screenshots/steps-guide.png" alt="The step-by-step restock guide: an arrow, the distance, the next vendor and what to buy there" width="419">
  &nbsp;
  <img src="screenshots/tracker-bar.png" alt="The tracker bar: the Restock strip, the vendor and Pick Lock buttons and poison counts with the main and off hand ones marked" width="195">
</p>

## What it does
- **Tracks stock.** It counts Flash Powder (Vanish), Blinding Powder (Blind), Thistle Tea and every poison against a "keep this many" target you set. For poisons it counts only your best known rank, unless you turn that off.
- **Thistle Tea.** Kept at 5 by default. If your character has Cooking and the Thistle Tea recipe, the guide plans cooking it: Swiftthistle from the Auction House, Refreshing Spring Water from a vendor, then cook (open Cooking once so ShadyDealer sees the recipe). Without Cooking or the recipe, it sends you to the Auction House to buy the tea, and clicking it on the bar there opens its buy page.
- **Warns you.** It tells you when supplies run low (half the target by default), when a weapon has no poison, and when a poison is about to wear off. The warning shows on screen in the menu's font, with a sound and a line in chat. Move the alert text anywhere and change its size under Settings > Alerts > Alert Text (Move shows a sample to drag; the up and down arrows on its right side and the left and right arrows under its bottom right corner nudge it 1 pixel at a time, or 10 with Shift, next to its X and Y from the middle of the screen; then Done), or with `/shady alerts`. If EllesmereUI's AuraBuff Reminders already reminds you about weapon poisons (its Weapon Imbues switch), ShadyDealer's two weapon warnings start off so you don't get both; switch them on under Alerts and Bar > Alerts if you want them anyway.
- **Finds the nearest vendor.** The coin pouch on the tracker bar (or `/shady vendor`) works out what you need, finds the closest vendor of your faction that sells the most of it, and puts a waypoint on your map. **An arrow pops up** in a small window: it turns to point at the vendor as you move, counts down the distance, shows the vendor's name and spot, and closes itself when you get there. Drag it anywhere; its size and an off switch are under Vendors > Auto Buy. If TomTom is installed, its arrow shows too. The Vendors > Nearest Vendor page lists the eight closest vendors, each with a Waypoint button.
- **Buys for you.** When you talk to a vendor, it buys Flash Powder and the reagents for the poisons you're short on, in exact amounts: vials the vendor lists in bundles of 5 are bought one at a time, so making 3 poisons buys 3 vials, not 5. Above a gold limit you set, it asks first.
- **Helps you craft.** The Craft buttons open Poisons and make what you're short, as far as your reagents go. See [Restock everything, the quick way](#restock-everything-the-quick-way).
- **Tracker bar.** It shows your weapon poison timers, an icon with a count for each supply, and the vendor button. Icons sit five to a row in two blocks: on top the weapon icons, supplies (Flash Powder, Blinding Powder, Thistle Tea) and the vendor button; below, on a row of their own, the poisons (Instant, Deadly, Crippling, Mind-numbing and Wound). Further ones flow down into new rows (Icons per row under Alerts and Bar > Tracker Bar). Left-click a poison to put it on your main hand, right-click for your off hand, and middle-click to make more. Clicking puts on the highest rank you carry; making more always makes the highest rank you know (ShadyDealer remembers your recipes each time the Poisons window is open). Drag the bar by the strip above it. A small **Restock** strip on top shows how many supplies are short ("Restock (3)"); click it for the step-by-step guide to get everything, worked out from where you are (click again to work it out again; close the guide with its X or Escape). Right-click the bar for a menu of what it shows (the Restock strip included): the main and off hand poison icons (off by default when EllesmereUI's buff reminders already remind you about weapon poisons), Blinding Powder, the vendor button, and Lock.
- **Fastest route with Shortest Path Forever.** If Shortest Path Forever is installed, ShadyDealer hands it the vendor and its arrow follows that fastest route (flight paths, boats, zeppelins, portals) instead of pointing straight at the vendor. The arrow points at the next turn, shows the time left, and shows the step to take ("Fly to Crossroads"); the step-by-step guide shows it as "Next: ..." and lists the route's legs under the step under way ("Walk to Orgrimmar flight master", "Fly to Crossroads", "Walk to Rekkul", each with its time). If Shortest Path Forever hasn't learned any of this character's flight points on the continent, it can only plan walking: ShadyDealer says so in chat once per session and shows "Sync flights: open a flight master's map in ..." in the guide. Shortest Path's own arrow is hidden while ShadyDealer's is up and comes back when it closes. Without it, or with the switch off (Vendors > Auto Buy), the arrow points straight at the vendor.
- **Bank and alts.** Supplies in your bank count toward your targets (the game knows your bank once you've opened it), and the step-by-step guide adds a "Take ... from your bank" step at the nearest banker. Open the bank with the guide open and exactly the amounts listed move to your bags (switch: Take supplies out of my bank). Turn on **Put my extras in the bank** under Vendors > Auto Buy and it works the other way too: open the bank, and any powder, tea or poison beyond the number you keep goes in. Your mailbox counts too: what you buy at the Auction House arrives by mail, so the guide adds a "Take ... from your mailbox" step instead of telling you to buy it again, and moves on once it is in your bags (it counts each Auction House purchase the moment the game confirms it, says so in chat, and reads your mail each time you open a mailbox). With Syndicator installed, vendor and Auction House steps note which of your other characters hold the item ("Dust of Decay on Bankalt 40") so you can mail it over.
- **Picks lockboxes and sends them back.** When a friend mails you a locked box, a small window opens beside the mailbox: keep clicking its one button to take the box out, pick it, and mail it back unopened to whoever sent it (you pay the postage). The game won't mail a box in the first moments after it's picked, so the window counts down and sends it for you. The letter says "Lockpicking brought to you by The ShadyDealer", which you can switch off. It keeps track of who sent each box, leaves boxes above your Lockpicking in the mail, and Skip leaves one alone. The ShadyDealer button in the mailbox's title bar opens the window any time. The Pick Lock button on the tracker bar does the same for locked boxes in your bags, one click per box, without opening them. In a trade, a Pick Lock icon shows beside the window when the other player puts a locked box in the "Will not be traded" slot: it glows when you can pick it, and tells you the skill it needs when you can't. Before you mail lockboxes: some players have [reported economy holds](https://us.forums.blizzard.com/en/wow/t/2426335) on their accounts after mailing them. Blizzard hasn't confirmed a link; picking boxes in a trade avoids the mail altogether.
- **Restocker.** If Restocker also restocks an item, ShadyDealer buys only what Restocker won't, and says once which items overlap.
- **Gold and prices.** ShadyDealer remembers what vendors charge (or reads Auctionator's vendor prices). The guide shows each step's cost and the whole trip's total, and warns in red when you don't have the gold. With Auctionator's Auction House prices, when you're going to the Auction House anyway (for Fadeleaf, which no vendor sells), it buys anything cheaper there too; it never adds an Auction House trip for something a vendor on your way sells.
- **Before a dungeon.** Entering a dungeon or joining a group: a note of any supplies that are low ("Entering a dungeon: low on Flash Powder 4/20"). A supply is low at or below half its target (10 or fewer when you keep 20); change the share with Low at % of target under Supplies.
- **Knows Reagent Economy.** With that Legacy perk your poisons need no reagents, so ShadyDealer stops shopping for them and goes straight to making the poisons. One click on Make starts a batch, and rolling the mouse wheel or tapping Space makes the rest (the game wants one press per free poison). Vanish needs no Flash Powder either, so that's left out too. Blinding Powder and Thistle Tea are restocked as usual.
- **New poison ranks.** When you reach the level for a better rank of a poison you track, ShadyDealer says your trainer can teach it, and the guide puts "Learn ..." before the shopping, at the nearest rogue trainer, buying reagents for the new rank.
- **`/sd status`.** Lists what ShadyDealer sees: your recipes and trainable ranks, what you'd buy and where, and whether Shortest Path Forever (and flight point sync), EllesmereUI's reminders, Syndicator, Auctionator, Restocker and TomTom are there.
- **Step-by-step guide.** Click to make something while you're short on reagents (a poison's middle-click, Blinding Powder, or Craft in the menu) and a window opens in the middle of the screen with every step to reach your target: what you can already make from your bags, which vendor to visit and what to buy there, what to get at the Auction House, then what to make with it. The current step has an arrow pointing the way and a button for it (Show on the map, Buy it now at an open vendor, Fill it in at the Auction House, or Make). Steps tick themselves off as your bags fill, and the nearest vendor, bank and Auction House are picked again whenever you reach a new zone. `/sd steps` opens it for everything at once, worked out from where you are; the switch is under Vendors > Auto Buy.
- **Shops at the Auction House.** Blinding Powder sits on the bar even before you learn it. Click it while the Auction House is open and it opens the Fadeleaf buy page with the amount you need already filled in (enough for what's missing from your Blinding Powder target, minus the Fadeleaf in your bags; 1 Fadeleaf makes 3, and it crafts in whole batches, so at most 2 extra). You still press Buy Now yourself.
- **Profiles.** Your settings and where the tracker bar, arrow, guide and menu sit on screen are saved for your whole account, in profiles. Every character starts on the shared Default profile, so set ShadyDealer up once and it's the same on all your rogues. The Profiles page in the menu (or `/sd profile`) switches a character to another profile, makes a new one (a copy of the one in use), gives a character its own, copies settings from another profile, or deletes one. Which poison recipes each rogue knows stays per character. Coming from 1.0.x: the first character you log in on becomes Default, and each other character's old settings are kept as a profile named after it.

- **Minimap button.** A round rogue icon (daggers in green poison flame) on the minimap: left-click opens the menu, right-click shows the way to the nearest vendor, hover lists what you need, drag to move it around the edge. EllesmereUI's minimap picks it up into its buttons section like other addon buttons. It's also in the game's addon menu (the puzzle piece), and Settings > Tracker Bar has a switch to hide it.

## Restock everything, the quick way
1. Click the **Restock** strip on the tracker bar (or type `/sd steps`). The guide lists everything you're short on, in order: what you can make from your bags right now, then your mailbox and bank, vendors and the Auction House, then what those trips were for.
2. Follow the arrow. At an open vendor or bank, the guide takes or buys the exact amounts.
3. At each **Make** step, click **Make** once and stand still. If the click only opens the Poisons window, click again.
   - **With reagents:** the whole batch is made from that one click.
   - **With the Legacy perk Reagent Economy:** the game makes one free poison per press, so after the click keep rolling the mouse wheel (or tapping Space). Each poison starts when the one before it finishes, and it stops at your target. Keep the pointer off the Poisons window, where the wheel scrolls the recipe list. The button counts down what's left; click it to stop.
4. When a poison is done, the guide moves to the next one. Click **Make** again.

<img src="screenshots/steps-free-poisons.png" alt="The guide with Reagent Economy: straight to making the poisons, one click and then the mouse wheel" width="406">

**Why is there no Create All for free poisons?** The game doesn't allow it. With Reagent Economy, its own Poisons window drops the Create All button, and it makes one free poison per craft no matter how many an addon asks for. Each craft also needs a real click or key press behind it, so no addon can carry on by itself after one click. One click and then the wheel is the quickest way the game permits.

Your wheel and Space go back to normal as soon as a batch ends, when you close Poisons or enter combat, or after 20 seconds without a craft. Reported by players: free poisons don't raise your Poisons skill, so level it before taking the perk.

## Commands
`/shady` or `/sd` opens or closes the menu window. It's also in the game's Options > AddOns list. Either one works with the other commands: `/shady vendor`, `/shady arrow` (hide the arrow, or show the way again), `/shady list`, `/shady steps` (step-by-step guide for everything), `/shady status` (what ShadyDealer sees), `/shady buy`, `/shady bar`, `/shady alerts` (move the alert text) and `/shady profile` (the Profiles page).

## Screenshots
| | |
|---|---|
| ![Supplies: how many powders to keep](screenshots/supplies-stock.png) | ![Supplies: poisons to keep, with Craft buttons](screenshots/supplies-poisons.png) |
| **Supplies.** Set how many of each powder and poison to keep; craft or find a seller from the same row. | **Poisons.** Your best rank of each poison, what's missing, and which poison goes on each weapon. |
| ![Vendors: shopping list and nearest vendors](screenshots/vendors.png) | ![Alerts: dungeon check, low supplies, poison timers](screenshots/alerts.png) |
| **Vendors.** The shopping list and the nearest vendors that sell it, each with a waypoint. | **Alerts.** Warnings before a dungeon, when supplies run low, and when poisons wear off. |
| ![Tracker bar settings](screenshots/tracker-bar-settings.png) | ![A Pick Lock icon beside the trade window](screenshots/lockbox-trade.png) |
| **Tracker bar.** Size, layout and which buttons show. | **Lockboxes in trades.** The Pick Lock icon glows when you can pick the box in the "Will not be traded" slot. |

![The lockbox window beside the mailbox](screenshots/lockbox-mail.png)

**Lockboxes by mail.** One button takes the box out, picks it, and mails it back unopened to whoever sent it.

## Install
**Easiest:** install ShadyDealer from [CurseForge](https://www.curseforge.com/wow/addons/shadydealer) with the CurseForge app, which also keeps it up to date.

**By hand:**
1. Download the latest `ShadyDealer-v….zip` from [Releases](https://github.com/Kdcargill/ShadyDealer/releases) (or the Files tab on CurseForge).
2. Unzip it into `World of Warcraft\_forever_\Interface\AddOns\` so you have `AddOns\ShadyDealer\ShadyDealer.toc`.
3. Restart the game or type `/reload`, then type `/sd`.

Installing from a copy of this repository works too: copy the folder (without `tools/` and `.github/`) to `AddOns\ShadyDealer`.

## Works with (all optional)
| Addon | What ShadyDealer does with it |
|---|---|
| EllesmereUI | Borrows its accent color and font; turns its own weapon alerts off when EllesmereUI's buff reminders already remind you |
| Shortest Path Forever | Follows its fastest route (flights, boats, portals) with ShadyDealer's own arrow |
| TomTom | Adds a TomTom waypoint too |
| Syndicator | Shows which of your other characters hold an item |
| Auctionator | Auction House and vendor prices for costs and the cheaper source |
| Restocker | Leaves the items Restocker restocks to Restocker |

## Known limitations
- The Craft button: it opens the profession through the game's crafting functions, which Forever may handle differently. You can always craft in the Poisons tab of the professions window.

- Built for WoW: Forever (Interface 16001). Other clients are untested.

## Bugs and ideas
Open an [issue](https://github.com/Kdcargill/ShadyDealer/issues/new/choose). For a Lua error, include the text from BugSack, and the output of `/sd status`.

Want to help? See [CONTRIBUTING.md](CONTRIBUTING.md).

## Credits and license
- Vendor, auctioneer, trainer and banker locations come from the QuestieDB database that ships with Questie.
- Which continent each flight point is on comes from Shortest Path Forever's flight data (`tools/extract_taxi.py`).
- Works alongside, but does not need: EllesmereUI, Shortest Path Forever, TomTom, Syndicator, Auctionator and Restocker.

ShadyDealer is released under the GNU General Public License v3.0 or later (see `LICENSE`), the same license as the data it builds on.
