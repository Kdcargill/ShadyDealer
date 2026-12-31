# Changelog

All notable changes to ShadyDealer. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.6.0-beta.2] - 2026-12-31

### Fixed
- No more false "Low on ... 0/20" warnings when you walk out of a dungeon or go through any other loading screen. ShadyDealer now waits for your bags to load, and looks twice before it says you're low.

## [1.6.0-beta.1] - 2026-12-25

### Changed
- The guide puts what you can make right now first. Poisons, powder and tea you already carry the reagents for come before any trip to the bank, mailbox, trainer, vendor or Auction House, so a trip you can't make in a dungeon no longer holds them up. If your bags only cover part of a batch, the guide makes that part first and the rest after the trip.

## [1.5.0] - 2026-12-25

The same addon files as 1.5.0-beta.2, now for everyone. This covers everything since 1.4.0.

### Added
- Lockboxes by mail: when someone has mailed you a locked box, a small window opens beside the mailbox. Keep clicking its one button to take the box out, pick it, and send it back unopened to whoever sent it. It remembers the sender of each box, even two of the same kind from different people. Boxes above your Lockpicking stay in the mail, and Skip leaves one alone. The letter you send back says "Lockpicking brought to you by The ShadyDealer"; switch that off under Settings > Tracker Bar if you like. The game won't mail a box in the first moments after you pick it, so it keeps trying by itself for about a minute. If the mailbox refuses a box, it stays in your bags and you see the game's reason. A ShadyDealer button in the mailbox's title bar opens and closes the window any time, even with no lockboxes. Switch it off under Settings > Tracker Bar.
- A Pick Lock button on the tracker bar, next to the vendor button: each click picks the next locked box in your bags, one click per box, and never opens it. Hide it from the bar's right-click menu.
- A Pick Lock icon in trades: when the other player puts a locked box in the "Will not be traded" slot, the icon shows beside the trade window. It glows when you can pick the box; when you can't, it's grey, and hovering over it says why and how much Lockpicking the box needs.
- Put my extras in the bank: open the bank, and any Flash Powder, Blinding Powder, Thistle Tea or poison you carry beyond the number you keep goes in, splitting stacks so exactly your number stays in your bags. Supplies set to 0 and reagents are left alone. Off until you turn it on, under Vendors > Auto Buy.

### Changed
- With Reagent Economy, the guide's Make steps say why there's no Create All: the game makes only one free poison per press, for its own window and for addons.

### Fixed
- Finished steps in the guide keep the amount they started with: "Make 20 Wound Poison IV", not "Make 1".
- Supplies > Poisons shows "free to make" in full with Reagent Economy (the longer text was cut off).
- ShadyDealer notices every time you close the mailbox. When it missed that, it could think the mailbox was still open and not count what you bought at the Auction House as waiting in your mail.

### Known issues
- Before you mail lockboxes: some players have reported economy holds on their accounts after mailing them. Blizzard hasn't confirmed a link. ShadyDealer only mails a box when you click to send it back; to stay clear of the mail, switch the mailbox window off under Settings > Tracker Bar and pick boxes in trades instead.

## [1.4.0] - 2026-12-24

### Added
- Works with the Legacy perk Reagent Economy: while the game makes your poisons without reagents, ShadyDealer stops buying dusts, essences, Deathweed and vials for them, the guide goes straight to making them, and Craft no longer says you're out of reagents. It asks the game about each recipe, so Blinding Powder and Thistle Tea still get their ingredients. Flash Powder is no longer tracked, warned about or bought, because Vanish doesn't use it with the perk. Everything goes back to normal, with your own numbers, if you reset the perk. `/sd status` shows what the game reports.
- Make a whole batch of free poisons without hunting for the button: click Make in the guide (or middle-click the poison) once, then keep rolling the mouse wheel or tapping Space, and each turn makes the next one until you reach your target. The game makes only one free poison per press, so this is as close to Create All as an addon can get. Your wheel and Space go back to normal when it's done, when you click Make again, close Poisons or enter combat, or after 20 seconds without a craft.
- The guide's bank step takes the items out for you: open the bank with the guide open and exactly the amounts it lists move to your bags, splitting stacks when needed. The step also has a Take it out button while the bank is open. Turn it off with "Take supplies out of my bank" under Bank, Alts and Prices.

### Changed
- The guide's Make steps say the quickest way to craft: with Reagent Economy, click Make once and keep rolling the mouse wheel; otherwise, click Make once and stand still while it makes the whole batch.
- The low-supplies alert tells you to make your poisons when they're free, instead of pointing to a vendor.

## [1.3.3] - 2026-12-22

### Fixed
- Deadly Poison V no longer shows as something your rogue trainer can teach at level 60: it's learned from a book. The guide plans for Deadly Poison IV, and offers to train it if you haven't yet, until you know V.
- The Blinding Powder icon only shows on the tracker bar once you know Blind, and Blinding Powder isn't counted in Restock before then.

## [1.3.2] - 2026-12-19

Everything from tonight in one release (1.3.0 and 1.3.1 were withdrawn and folded in here).

### Added
- Thistle Tea is a full supply now, kept at 5 by default (it was only counted before). With Cooking and the Thistle Tea recipe, Restock and the guide plan cooking it: Swiftthistle from the Auction House, Refreshing Spring Water from a vendor, then cook it in Cooking. Without Cooking or the recipe, they send you to the Auction House to buy the tea itself, and clicking it on the bar at the Auction House opens its buy page. A target you had already picked stays.
- Wound Poison and Mind-numbing Poison are tracked like the others, kept at 10 by default (they started at 0, so they never showed). A number you had already picked stays.

### Changed
- The tracker bar is five icons across in two blocks: supplies, weapon icons and the vendor button on top, and the poisons on a row of their own below. A bar you had set to a different width keeps it; the poisons still start their own row.

### Fixed
- Things you bought at the Auction House count while they wait in your mailbox. The guide shows a "Take ... from your mailbox" step instead of sending you back to buy them, and moves on to the next step once they're in your bags. ShadyDealer counts each purchase when the game confirms it (Buy Now on stacks, a buyout of a single auction, or a buyout in the classic Auction House window), says so in chat, and reads your mail whenever a mailbox is open (cash-on-delivery mail isn't counted until you pay).
- Clicking to make a poison while Cooking is open (or Thistle Tea while Poisons is open) switches the profession window to the right one instead of trying to craft in the wrong one; click again to make it. ShadyDealer now reads which profession is open the way WoW Forever reports it.

## [1.2.2] - 2026-12-17

### Fixed
- The step-by-step guide picks its vendors, bank and Auction House from where you are now. It works the steps out again each time you click Restock (or type `/sd steps`) and whenever you reach a new zone, so a guide opened in one place doesn't keep sending you to stops near where you were. A stop swapped for a nearer one is no longer ticked off as done. Clicking Restock while the guide is open no longer closes it: use its X or Escape.
- With "Buy where it's cheaper" on, the guide no longer adds an Auction House trip for something a vendor on your way sells (vials at the poison vendor). Cheaper things move to the Auction House only when you're going there anyway, for things no vendor sells such as Fadeleaf.

## [1.2.1] - 2026-12-16

### Changed
- Buying at a vendor gets the exact number you need, even for things the vendor lists in bundles of 5 (vials): making 3 poisons buys 3 vials instead of a bundle of 5, and the price is per vial. Restocker buys this way too.

## [1.2.0] - 2026-12-15

### Added
- The on-screen alerts can be moved and resized. Settings > Alerts > Alert Text has Move (drag a sample alert where you want it, nudge it 1 pixel at a time with the arrows (up and down on its right side, left and right under its bottom right corner), or 10 with Shift, and read its X and Y from the middle of the screen, then Done), Put it back and a size slider; `/sd alerts` opens the mover too. Each profile keeps its own place.

### Changed
- Alerts show in ShadyDealer's own text, in the menu's font and accent color, instead of the game's red error text. Up to three show at once, newest on top, and each fades after a few seconds.
- A supply now counts as low at half its target (10 or fewer when you keep 20), not a quarter. Settings that were left at the old 25% move to 50%; a percentage you chose is kept. The setting is now called "Low at % of target" (Supplies) and explains itself when you hover it.

### Fixed
- Joining a group or entering a dungeon called a supply low when it was only one or two short ("low on Flash Powder 19/20"). That note now lists only supplies that are actually low.

## [1.1.1] - 2026-12-14

### Fixed
- Clicking a poison on the tracker bar did nothing: left-click (main hand) and right-click (off hand) now put the poison on. The game runs these buttons when the mouse button goes down, and they only listened for it coming back up. Middle-click still makes more, once per click.

## [1.1.0] - 2026-12-13

### Added
- Profiles. Settings and the places of the tracker bar, arrow, guide and menu are saved for the whole account, and every character starts on a shared Default profile. A new Profiles page (also `/sd profile`) switches profiles, makes a new one, gives a character its own, copies another profile's settings, or deletes one. `/sd status` names the profile in use.

### Changed
- Settings moved from per character to account wide. The first character to log in after updating becomes the Default profile; other characters' old settings are kept as profiles named after them. Learned recipes stay per character; vendor prices seen are shared.

### Fixed
- The step-by-step guide's bottom line (the trip's cost) could spill below the window when it wrapped onto a second line.

## [1.0.1] - 2026-12-13
First release on CurseForge.

### Fixed
- The settings window showed the version as "vv1.0.0" in the release zip.

## [1.0.0] - 2026-12-13
First public release.

### Added
- Stock tracking for Flash Powder, Blinding Powder, Thistle Tea and every poison against targets you set, counting your best rank.
- Warnings for low supplies, unpoisoned weapons and poisons wearing off (off by default when EllesmereUI's reminders cover them).
- Nearest-vendor finder with an arrow, map waypoint and optional TomTom waypoint, and automatic buying at the vendor with a spending limit.
- Tracker bar with poison timers, counts, a Restock strip, a vendor button and a right-click menu.
- Step-by-step restock guide: trainer, bank, vendors, Auction House, then crafting, with an arrow and a button for each step.
- Crafting in whole batches (Blinding Powder makes 3 per Fadeleaf).
- Auction House shopping: fills in the amount of Fadeleaf you need.
- Shortest Path Forever support: the arrow and guide follow its fastest route, list its legs, and warn when flight points aren't synced.
- Bank and alt counts (Syndicator), Restocker sharing, costs and cheaper-source picking (Auctionator), a dungeon supply check, new rank alerts and `/sd status`.
- Its own EllesmereUI-style settings window and a minimap button.
