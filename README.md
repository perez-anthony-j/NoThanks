![No Thanks!](.github/banner.png)

# No Thanks!

A loot filter addon for the WoW Forever client. Your rules leave junk on
the corpse or destroy it, and a blacklist handles the rest.

Write a rule and it decides for every item that matches: gray items worth less than a few
silver, cloth armor your warrior will never wear, anything below a level you set. Items a
rule matches stay on the corpse when you loot, or go to your bags and get destroyed. A
per-character blacklist names the one-off items no rule should have to describe.

![The Loot tab](.github/screenshots/loot.png)

## Install

Get it from CurseForge, or download a release zip from the
[releases page](https://github.com/perez-anthony-j/NoThanks/releases) and extract it into
`Interface/AddOns`, so that you end up with `Interface/AddOns/NoThanks`. Restart the
client.

The source tree is not installable as it is: the libraries the addon loads are not in the
repository, and only the release zip contains them.

An auction addon is optional. Auctionator, AuctionMaster, Auctioneer or TradeSkillMaster
supplies the auction column on the Loot tab and nothing else.

## Quick start

It does nothing until you write a rule or blacklist something. One person's trash is
another's reagent, so it ships empty.

1. Open the window with `/nothanks`, `/noty` or `/nt`, or click the minimap button.
2. On the **Rules** tab, press **Add a rule**. Click the gray square under **Quality is one
   of**, type `5s` in **Sell price at most**, and press **Save rule**.
3. Go and loot. The rule starts in **Test**, so it takes nothing and records what it would
   have taken.
4. Click the rule to read its matches in the side panel. When the list looks right, set
   **Run the rule in** to **Live** there.

For a single item, select its row on the **Loot** tab and press **Add to the blacklist**.

## Rules

A rule is a set of criteria and one action. Rules are edited in place on the Rules tab:
**Add a rule** opens a blank form at the top of the list, and clicking a rule opens its form
inside the rule's card. Click the rule again to collapse the form.

![The rule editor](.github/screenshots/rule-editor.png)

- **Quality is one of** — click any number of quality squares.
- **Item type** and **Item subtype** — the client's own categories, so **Armor** with
  **Cloth**, or **Trade Goods** with **Herb**.
- **Required level at most** — the level needed to use the item, not its item level.
- **Sell price at most** — the vendor price, typed the way the game writes it: `5g 20s`.
  A bare number is gold, so `1.5` is 1g 50s.
- **Then do this** — **Leave it** or **Destroy it**.
- **Run the rule in** — **Test** or **Live**.
- **This rule belongs to** — **Account** or **This character**.

A field left blank narrows nothing, and a rule with no criteria at all cannot be saved.
As you fill the form it counts how many of the items seen on this character would match
and lists up to 8 of them, so you can see how far a rule reaches before it runs once.

**Save rule** stores the form and **Cancel** closes it unchanged. If you open another rule
while the form has unsaved changes, the window asks whether to **Save** or **Discard** them.
**Delete** removes the rule after a confirmation inside the window.

### Test and Live

A new rule starts in **Test**. A test rule acts on nothing: it watches, and records what it
would have taken. Read that back on the Rules tab and in the Log, and switch the rule to
**Live** when the list looks right. The side panel's **Run the rule in** control takes
effect at once. The one in the form takes effect when you save.

Test and live are per character, as is **Run this rule**, the switch on each rule that
turns it off without deleting it. A rule you make live on your hunter is still in Test on your rogue
until you switch it there.

### Account and character rules

A rule is account-wide by default, so your hunter and your rogue share one set and each
decides which of them to use.

**This rule belongs to** set to **This character** keeps the rule on the character that
saved it. It is marked `character` in the list and your other characters never see it. Set
it back to **Account** and every character has it again.

### Order

![The Rules tab](.github/screenshots/rules.png)

Rules run top to bottom and the first match wins. A new rule goes to the top of the list.
The arrow buttons on each rule, **Move up** and **Move down**, reorder them. Order matters
when two rules match the same item and want different things — put the exception above the
broad rule.

A rule that can never be reached is marked with a `!`, and the reason is in the side panel
when you select the rule: something above it already matches everything it would. The same
marker appears when a live rule leaves items behind that your blacklist asked to destroy.

### Exempt items

Any rule can spare individual items. Select the rule, find the item under **Recent
matches** in the side panel, and click it with your **Quick-click modifier**. The rule
passes over that item from then on and the match is marked **Exempt**. Click it again to
undo, or use the **Remove exemption** button beside the item in the rule's form.

The side panel shows the rule's last 10 matches, and the form lists all of its exempt
items. Exempt items belong to the rule, and go with it when you delete it.

## The blacklist

The blacklist names single items, per character, and needs no criteria to match.

![The Blacklist tab](.github/screenshots/blacklist.png)

Select a row and the side panel shows the item's details and one button: **Add to the
blacklist** on the Loot tab, **Remove from the blacklist** on the Blacklist tab. For a
faster route, click the row with your **Quick-click modifier** — Shift, Ctrl or
right-click, whichever you set. It works both ways: on the Loot tab it blacklists, on the
Blacklist tab it takes the item back off.

To change several items at once, tick their checkboxes. A right-click or a modifier-click
on a row ticks it too, unless that click is your quick-click. With two or more rows ticked,
the side panel lists them with **Vendor total** and **Auction total**, one button that adds
or removes all of them, and **Clear selection**.

After items are added or removed, a notice appears in the window's bottom right corner for
about 6 seconds. Its **Undo** button puts the blacklist back as it was.

Rules run before the blacklist. If a rule matches an item, the rule's action is what
happens, so a rule set to **Leave it** will leave an item your blacklist would have
destroyed. The Rules tab shows the blacklist as the last step in its list.

Hold your **Loot all items with** modifier while looting to take everything and ignore
both.

## Destroying items

Nothing is destroyed until you turn on **Destroy items**, rules included. With it
off, a rule set to **Destroy it** leaves the item instead, and so does the blacklist.

With it on, items go to your bags and the next key press or mouse click destroys them,
with no prompt. It waits while you are in combat, dead, or holding an item on the cursor.
If 30 seconds pass after looting, the item stays in your bags.

It deletes a whole bag slot, not only the copy it just looted: the first slot it finds
holding that item, stack and all. Think twice before a rule destroys something you
stockpile.

**Destroy up to quality** has four choices, Poor to Rare, and starts at Common.
Nothing above it is destroyed, whichever decided it; such an item is left on the corpse.
Epic items and quest items are never destroyed.

## The window

- **Loot** lists what you have picked up, most recent first, with the vendor price and,
  when Auctionator, AuctionMaster, Auctioneer or TradeSkillMaster is installed, the
  auction price. `No data` means the price is not known yet. In the auction column,
  `BoP` means the item is Bind on Pickup and `Quest` means it is a quest item; neither
  can be auctioned. The **Session**, **7 days** and **All** control limits the list to
  this session, the last 7 days (the default), or the full history, which holds up to 500
  items. **Clear history** asks first, inside the window, then empties the list and
  leaves the rest alone. An item you blacklist moves to the next tab.
- **Blacklist** lists the items you named by hand, and how many times each was skipped.
- **Rules** holds your rules, in the order they run. The selected rule's recent matches
  are in the side panel.
- **Log** is the last 500 decisions on this character: what acted, what it did, when.
- **Options** holds the settings below.

Loot and Blacklist share a search box and a quality filter, and what you set on one tab
applies on the other. Click a column header to sort by that column, and click it again to
reverse the order. **Clear filters** appears while a search, a quality filter or a sort is
active and resets all three. The side panel shows the selected item's count and prices,
and on the Loot tab it names the rule that matches the item.

The **Color theme** option changes the window's colors. There are sixteen themes.

![The sixteen color themes](.github/screenshots/themes.png)

## Options

- **Loot all items with** — Shift, Ctrl or Alt. Hold it to take everything. Starts on
  Shift.
- **Apply rules and the blacklist to other addons** — some addons loot for you and would
  otherwise bypass the filter. It starts on; leave it on to apply your blacklist and your
  live rules to them.
- **Destroy items** and **Destroy up to quality** — see
  [Destroying items](#destroying-items).
- **Quick-click modifier** — Shift, Ctrl or right-click. Starts on Shift. On the Loot
  tab this key blacklists an item, on the Blacklist tab it removes one, and in a rule's
  matches it exempts an item or lets the rule apply again.
- **Show messages in** — **Chat**, **Top of screen** or **Off**. You can click item links
  only in chat. **Test** shows a sample.
- **Auction prices from** — the addon that fills the auction column: Auctionator,
  AuctionMaster, Auctioneer or TradeSkillMaster. Only installed addons are listed.
  **Automatic**, the default, uses the first one installed in that order and shows its
  name. The whole column comes from one addon. The setting is shared by all your
  characters.
- **Color theme** — one of sixteen themes. Starts on Ember, and a change applies at once.
- **Window scale** — 80% to 150%.
- **Show a minimap button** — on or off. Clicking it opens the window.

## Profiles, export and import

These sit on the Options tab, under Blacklist.

Your blacklist is per character. Profiles are saved account-wide, so you can snapshot one
character's list and apply it on another: name it and press **Save current**, then
**Apply** it elsewhere. Applying a profile adds its items and removes nothing. Profiles
cover the blacklist only. An account-wide rule needs no copying, because every character
you play has it already.

**Export** produces a string you can paste to someone else. It carries this character's
blacklist and the rules you can see, each with its exempt items — not your skip counts,
and not whether a rule runs live for you. Strings from earlier versions still import,
blacklist only.

**Import** opens a box for a pasted string, and **Review** shows what is in it before
anything changes. The blacklist is one line, with how many items are new to you. Each rule
is a line of its own:

- **New** — you have no rule with the same criteria and action. Ticked to start with.
- **You already have this rule** — same criteria, action and exempt items. It cannot be
  added again.
- **Replaces your exempt items, back to Test** — you have the rule, with different exempt
  items.
  Unticked to start with. Tick it and your rule's exempt items become the ones in the
  string. The rule stays where it is in your list and goes back to Test on this
  character, so it acts on nothing until you switch it to Live again.

Tick what you want, or use **Select all** and **Deselect all**, and press **Import**.
Items join your blacklist, and new rules go to the end of your list in Test, so an
imported rule acts on nothing until you switch it to Live. **Back** leaves everything as
it was.

Three things to know about importing rules. Every imported rule is account-wide, even one
that was character-only where it came from. Importing the same string twice adds nothing
the second time, because the review marks every rule as one you already have. And a
string holding a rule this version cannot read is refused whole, as is a string from a
newer version.

## Limits and safety

Quest items are never skipped or destroyed, whatever your rules and blacklist say, and
they are hidden from the Loot tab.

A rule that tests quality, required level or sell price needs the client to have seen the
item before. Until then the rule does not match and the item is looted, which is the safe
way round.

The addon only turns off Blizzard's auto-loot setting while your blacklist has something
in it or a live rule is enabled, and hands the setting back when there is nothing to do.
Rules left in test never take it.

The Log records the name a rule had when the line was written, so your history stays
readable after you edit or delete the rule behind it.

## Changelog and support

Changes for each version are in [CHANGELOG.md](CHANGELOG.md). Report bugs on the
[issue tracker](https://github.com/perez-anthony-j/NoThanks/issues).

## Contributing

The libraries are fetched by the packager at release time and are not in the repository.

Every pull request needs a change file. Run `just change <patch|minor|major>` to create
one in `changes/`, then replace its boilerplate line with the note players will read in
the changelog. The pull request check fails without it.

`just release` starts the release workflow on `main`. It takes the largest bump among the
change files as the new version, moves their notes into `CHANGELOG.md`, tags the release
and packages it.

## License

GPL-3.0-or-later. See `LICENSE`.

The bundled Barlow fonts are under the SIL Open Font License 1.1. See `Media/Fonts/OFL.txt`.
