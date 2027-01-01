# Changelog

BeebMod is built for WoW: Forever. Versions are `MAJOR.MINOR.PATCH`. The
0.1.0-beta versions were made during the game's beta.

## Unreleased

- **Lines another addon adds late join the item tooltip's box.** FojjiCore's
  BiS Manager writes where an item comes from and which enchant to use. Those
  lines were in a larger font under the vendor price.
- **No empty space over the other addons' lines on a set piece.**

## 1.36.0

- **The dock marks a number that needs you.** It turns amber or red behind the
  number:
  - Bags nearly full.
  - Gear at half durability or below. A broken piece says so.
  - Food or water down to 5. Everything you can use counts together.
  - Class reagents running low, and ammo at 200 or fewer.
  - FPS under 30, or latency of 250 ms or more.
- **Less lag with an item comparison open.** The tooltips do less work while
  they stay up.
- **Less work in crowded places.** BeebMod draws friendly nameplates a few at a
  time when many players appear. It also listens to fewer events from players
  around you. A Ledger with thousands of characters puts less load on the
  game.
- **Class reagents stay in the dock at 0.** They used to disappear when you
  ran out.
- **Nesingwary's Expedition is gone.** The journal of kills, its cards, its
  line in the dock and your kills on an enemy's tooltip are removed. FojjiCore
  already covers most of it. BeebMod no longer counts kills. The kills it had
  counted are deleted from your saved file the next time you log in.
- **The boss notes are gone too.** FojjiCore's Dungeon Journal has notes for
  each boss. The quest tracker still shows a dungeon's own quests while you
  are in it.
- **FojjiCore's small windows stand in the dock.** They are its dungeon bar,
  speedrun timer, Group XP window and guild queue for battlegrounds. They used
  to float beside it. They are under the quests, above the menu buttons. They
  work as before, and FojjiCore still decides when they show. Campfires open
  under Group XP. To have them float again, switch off FojjiCore on the Dock's
  page.
- **More is left to FojjiCore.** With FojjiCore on, BeebMod no longer shows
  these, because FojjiCore has them. Without it nothing changes:
  - The score, bases, flags and capture timers in a battleground. Both teams'
    levels and your team's item level stay.
  - The spells to train on the Experience tooltip.
  - Double right-click to fish. In FojjiCore, turn on "One-key fishing" and
    set "Fishing key" to "Double right-click".
- **FojjiCore's minimap pins stay where they belong.** Its waypoint, boats and
  gathering icons could be moved into the row along the bottom of the minimap
  and fade until you pointed at it.
- **FojjiCore's gear score can read a player BeebMod is reading too.** Both
  addons ask the game about the player you point at. They now share one
  answer.
- **A quest item names its quest once.** FojjiCore's "Needed for" line is left
  out of the tooltip when BeebMod already shows that quest.
- **Item comparisons count spell crit from an "Equip:" line.** Eye of the
  Beast gives 1% crit with spells. The game leaves that off its list of the
  item's stats, so the Healer and DPS tiles priced the trinket as if it had no
  crit. Spell hit from such a line counts now as well.
- **The Healer tile stands between a dungeon and a raid.** It priced every
  fight at three minutes, which favored mana regeneration. Half of it is now a
  pull of one minute. A paladin's Infusion of Light counts too.
- **Buffs and debuffs of a group member who left and came back.** The target
  frame could show each one twice, and pointing at one could name another. The
  frames now read them again when somebody goes out of sight or returns.
- **See who is being resurrected.** While someone in your group casts a
  resurrection, the icon pulses on the dead player's party or raid frame.
  It stays still once the offer is waiting for them. It goes by the caster's
  target, so a mouseover cast by someone else doesn't show.
- **Your own incoming heal is green.** Other healers' heals stay a faint
  class colour after it. Both used to be the same colour, so two heals on one
  player looked like one big heal of yours.
- **The dispel highlight leaves out debuffs nobody can dispel.** It goes by
  the game's own mark for them. Before, it lit up for any debuff of a type
  your class can remove.
- **Dungeon pins are gone from the world map.** Other addons, such as
  FojjiCore and OpenMap, already show where dungeons are. The switch and the
  line in the map's filter menu went with them. The XP tooltip still lists
  dungeons for your level.
- **Role icons on the raid frames.** Each member's shield, cross or sword is
  before their name, as on the party frames. It is a little smaller there.
- **Raid markers can sit above players in dungeons and raids.** The game draws
  friendly nameplates there and puts the marker left of the health bar. Turn
  on "Only names in dungeons and raids" under Nameplates to have it on top.
  Those nameplates then lose their health bar, level and buffs. It is off to
  begin with.
- **One repair message with FojjiCore.** Both addons repaired at a vendor and
  both said so in chat. If FojjiCore is set to repair or to sell grey items,
  BeebMod now leaves that to it.
- **One item level on a player's tooltip with FojjiCore.** FojjiCore's line
  now shows only the gear score, since BeebMod already has the item level
  above it.
- **Addon buttons that appear late join the row.** Core Loot Manager makes its
  minimap button several seconds after you log in, and it could stay on the
  minimap.
- **Stack bars no longer go missing after a login or `/reload`.** Seal stacks
  and the other stacks on the personal resource display could be gone for the
  whole session if the game was slow to load your talents. Stacks on enemy
  nameplates had the same problem.

## 1.35.1

- **Long names in the character window no longer cover the line below.** A
  currency such as Tarnished Undermine Real takes two lines, and its count
  now sits under both. Reputation, Skills and PvP do the same.
- **The Currency details pane keeps its order.** The description shows as
  soon as you open it, with the maximum under it. Before, the maximum could
  cover the count or drop to the bottom. The two checkboxes are smaller and
  have a margin, like Reputation's.
- **The open tab in the character window is marked.** It has a
  plate in your accent colour, and the other tabs are grey until you point at
  them. Stats, Titles and Sets have it as well.
- **Time to your next PvP rank counts time in battlegrounds only.** Queues and
  breaks used to be in it. It now comes from your average points and match
  length over your last 20 battlegrounds. Until you finish one after this
  update, it assumes 15 minutes a match and shows a "~".
- **The Reputation list scrolls to its end.** It stopped a few rows early and
  cut off the last ones.
- **Reputation and skill bars fill from end to end.** They used to start a
  little in from the left, and a full bar stopped short of the right. The
  dark shading at the ends of the colour is gone too.
- **Rows from other addons stay inside the item tooltip.** Core Loot Manager,
  FojjiCore and AtlasForever used to write theirs under the durability and
  vendor price. If two addons show the same price, such as "Auction" from
  Auctionator and FojjiCore, you see it once.

## 1.35.0

- **Gear tiles count the weapon in your off hand.** They used to treat that
  hand as empty, so any weapon for it showed as a large gain, even a worse
  one. The numbers for your main hand and other gear change a little too.
- **"Chance on hit" damage counts in the off hand.** The gear tiles used to
  count it in the main hand only.
- **Item level on players' tooltips.** It is under their talents.
  It shows a moment after you point at a player on your side within
  inspect range, out of combat. The game doesn't let addons inspect the
  other side.
- **Time to your next PvP rank.** The PvP line in the dock shows it after
  three battlegrounds that gave rank points, such as "5h 20m to rank 3".
  The rate comes from your last few hours of battlegrounds and queues.
  Points from quests count towards the rank but not the rate. Your points
  are in the tooltip. At the highest rank the game allows this week, the
  tooltip says so.
- **Smaller text for battleground objectives.** Long tower names in Alterac
  Valley no longer run into the countdown beside them.
- **A shorter PvP tooltip.** Under Battlegrounds it shows wins and losses for
  the level bracket you are in, not for every bracket you have played.

## 1.34.1

- **Buffs stay on the screen.** With the dock at the left edge of the
  screen, your buffs and debuffs now sit on its right. Before, they were
  drawn off the screen.
- **Closing Edit Mode in a fight no longer leaves two sets of unit frames.**
  The default frames are put away when the fight ends.
- **A skin you switch off stays off.** Changing a colour or the Size used to
  bring its background back over the default window.
- **Changes made in a fight are kept.** A new colour reaches the action
  buttons when the fight ends. A new Size reaches the buffs.
- **The BeebMod colours stay when you change one of them.** Picking a
  background used to turn the border to your class colour as well.
- **Movement keys work after you browse the Expedition with the arrow
  keys.** A fight that began at that moment could leave the open card
  holding the keyboard.
- **Auto-repair waits for the money from your grey items.** On a slow
  connection it could say you were short of gold.
- **Ledger clicks work while you type a note.** Clicking another card, a tag
  or a filter saves the note first.
- **Dragging an item in the bags shows where to drop it.** The square was
  missing with a reagent bag equipped.
- **Select text follows the chat you open.** The large chat window kept the
  words of the chat before it.
- **Moving the dock by the gold, Encounter or quest header no longer clicks
  it.**
- **An empty ammunition slot shows 0.**
- **A character met under two names keeps the newer zone.**

## 1.34.0

- **The DPS tile shows damage per mana.** Hold Shift on a piece of gear.
  Under DPS, "per mana" is the change in the damage a point of mana buys
  with your spells and seals. Swings cost no mana and are left out. A
  class that spends rage or energy has no such line.
- **Spirit on a piece of gear counts talents that keep mana coming while
  you cast.** With the paladin's Reverence, 30% of a piece's Spirit regen
  is now counted for the whole fight on the Healer and DPS tiles. The same
  goes for Meditation, Reflection, Arcane Meditation, Bestial Discipline
  and a mage's Mage Armor. Before, a piece's Spirit only counted for time
  spent not casting.
- **Gear that keeps mana coming while you cast is counted.** A set bonus,
  trinket or enchantment that says "Allows 15% of your Mana regeneration
  to continue while casting" is now worth that share of your Spirit regen
  on the tiles. Examples are three pieces of Stormrage Raiment or
  Vestments of Transcendence, Polished Driftwood Icon and the Faithful
  enchantment.
- **Raid markers are larger on party and raid frames.** They are now close
  to the size the game draws beside a nameplate.
- **A paladin's gear tiles know Judgement of Wisdom.** In a long fight the
  mana it gives back pays for more spells, so a fast weapon is worth more
  than before. It counts where the tiles use a long fight: the DPS tile at
  level 60 and threat in the Tank tile at any level. The mana comes back
  on 42% of swings and Holy Strikes, counted from a combat log of real
  fights.
- **Gear tiles count a chance to gain a stat.** An effect such as
  Lightforge Armor's five pieces, "Chance ... to increase your damage and
  healing ... by up to 65 for 10 sec", used to count for nothing. The game
  does not say how often these happen, so BeebMod takes one a minute. That
  makes 65 for 10 seconds worth about 11 all the time. Set bonuses and
  "Equip:" effects of this kind are both counted.

## 1.33.1

- **Addon buttons sit closer together in their line.** A row holds about
  a third more of them.
- **Gear tiles follow the December 14 and 18 patches.** Mortal Strike now
  deals 150% of weapon damage. A warrior's tiles count it. Changed set
  bonuses and enchantments are read from the new game data.

## 1.33.0

- **The aggro glow is as strong on every side.** It was stronger under a
  party frame than above it, most of all on a member with no mana bar.
- **Your target's white outline sits against the frame.** A thin gap
  showed between the two.
- **A bright line in the debuff's colour inside the frame's edge.** A
  frame with a debuff you can remove has a line one pixel thick round its
  health bar, in the colour of the debuff's type.
- **The debuff's glow inside the frame is larger and brighter.** It
  reaches twice as far into the health bar and starts at full strength.
- **Questie's icons on the minimap stay in sight.** Some of them were
  faded until you pointed at the minimap, as its corner buttons are. Map
  pins from Questie, HandyNotes, GatherMate2 and TomTom are now left alone.

## 1.32.0

- **Frosted glass over a frame with a debuff you can remove.** A
  debuff's colour can sit close to a class's colour, as a disease's brown
  does on a paladin's pink, and the mark was hard to see. Every type now
  also has the same pane over the health bar: a milky haze inside a thin
  bright rim.

## 1.31.0

- **Gear tiles show in a fight.** The game keeps your stats from addons
  while you fight, and the tiles went missing. They are now worked out
  from your stats as they were before the fight. If you swap a weapon
  mid-fight, the tiles compare against the old one until the fight ends.
- **A small shield can be seen on a unit frame.** A shield is now drawn
  at least 4 pixels wide. One as small as Seal of Fury's was too narrow
  to tell from none.
- **Aggro is a glow round the unit frame.** It was a line inside the
  edge, which covered a small shield at the end of the health bar. The
  white outline of your target shows over the glow. Raid frames keep
  the line inside the edge.
- **A debuff you can remove is a glow inside the health bar's edge.** It
  was a border round the frame. Its colour and pattern now cover the
  whole health bar on a party or raid frame; they covered the top half.
  A shield is drawn over them.
- **A shield is white stripes over the end of the health.** It ends
  where the health ends and starts at a white line, so it reads the
  same hurt or at full health. It was a honeycomb that moved from one
  end of the bar to the other.
- **Your own heal is drawn from the spell's tooltip.** While you cast a
  heal, the bar shows the middle of the tooltip's "X to Y" on the frame
  it is going to. The game's own figure came out short. Other healers'
  heals follow yours on the bar, as the game gives them. A buff on the
  target that adds to your heal, such as Oath of Light, is not counted.
- **A raid frame's aggro line is 1 pixel thick.** It was 2.
- **Raid frames show mana, rage or energy.** A thin bar runs along the
  bottom of each raid frame. The frame is the same size as before.
- **The Equipped tooltip no longer lies over the item's tooltip.** Near
  the right of the screen it could cover part of a recipe's tooltip.

## 1.30.0

- **Shift names what is in each gear tile.** Hold Shift on a piece of gear
  to see the parts of each number. Tank shows effective health, avoidance
  and threat. Healer shows healing, healing per mana and mana. DPS shows
  single and AoE. Avoidance is in points, the rest in percent. The card
  widens to fit the lines.
- **A swap and its reverse now agree.** A sword and shield in place of a
  two-hander could read Tank +88%, and the two-hander back read -38%,
  which is the way back from +60%. A tile's two parts are now multiplied
  instead of added, so both directions describe the same step. Small
  changes barely move.
- **Gear tiles with Resurrection Sickness.** The sickness takes 75% off
  your stats, damage, armor and resistances, and the tiles were worked
  out on those. A two-hander could read DPS +46% where it is worth +8%.
  The tiles are now worked out as if you were well.
- **Holy Shock counts in the DPS tile** for a paladin who knows it.
- **Enchants on a piece count.** Armor, stats and spell power from an
  enchant are part of what the piece is worth, on the worn piece and on
  the one you point at.
- **Gear tiles follow a talent change** without a reload.
- **Upgrades records are off unless you turn them on.** Fights and gear
  changes are saved only with "Upgrades records" on, on the Testing page.
  With it off, they are dropped when you log out.

## 1.29.1

- **The health line stays while a tooltip fades.** The health line on an
  enemy's tooltip emptied as soon as the pointer left the enemy. The
  tooltip itself stays up a moment longer. The line now keeps its last
  health until the tooltip is gone.

## 1.29.0

- **Gold farming.** The gold tooltip on the dock has a new Farming
  section. It shows the best drop to farm in your zone and the best in the
  world, each with its gold per hour, the enemy that drops it, the zone, the drop rate and whether it sells at auction or to a vendor. Prices are the auction price from your last Auctionator scan less
  the 5% cut, or the vendor price if that is higher. Junk always counts at
  its vendor price. An auction price counts only when at least 5 of the
  item were for sale. A price far above the item's recent days counts as
  the middle of those days instead. Only as many drops sell at the
  auction price as were for sale in the scan. The rest count at the vendor
  price. Without Auctionator,
  only vendor prices count. Enemies more than 4 levels above you are left
  out. Elites and dungeons are not covered.
  Drop rates are Classic's, so treat the gold per hour as an estimate.
  With Forever Drop Tables installed, the rates also follow what players
  have looted in WoW: Forever. The more corpses counted for an enemy, the
  more its rate follows them. The zones new to WoW: Forever (Mount
  Hyjal, Zephras Isle, Riverglades, Shen'dralas) are listed only with
  Forever Drop Tables, from its counts alone. An enemy there needs 10
  looted corpses and an item 3 drops. You
  can switch it off with "Gold farming" under Metrics on the Dock page.
- **Questie's quest text wraps on tooltips.** A long quest line that
  Questie writes on an enemy's tooltip now breaks between words. Before,
  only BeebMod's own quest lines did, so a long objective made the tooltip
  very wide. Questie's quest lines are also set in the size of BeebMod's
  own quest lines.
- **One tooltip at the minimap with Questie.** Pointing at an NPC's
  patrol path on the minimap showed Questie's tooltip and the game's own
  on top of each other. The game's is now hidden while Questie's is up.
- **Quest items show only on enemies known to drop them.** An enemy's
  tooltip showed a quest item when a word of the item's name was in the
  enemy's name or family. A kodo showed Kodo Bone, which is picked up off
  the ground. The line now shows only on an enemy the drop list names for
  the item, or one you have looted it from.
- **Bear and warrior threat on gear changes.** Maul counts the threat
  multiplier of 1.2 from the December 7 hotfixes. Maul, Swipe, Overpower
  and Thunder Clap had their multiplier on the first rank only. Every rank
  has it now.

## 1.28.1

- **Long quest objectives wrap on tooltips.** A long objective on an
  enemy's tooltip made the tooltip very wide. It now breaks onto a second
  line.
- **Gear changes follow the December patches.** Enemies outside dungeons
  hit 20% harder since December 1. The tank number on a gear tooltip now
  counts that. A paladin's Seal of Fury absorb is read from the seal's
  description, so it follows the game when the share changes. The balance
  druid's renamed talents are found again.

## 1.28.0

- **Mana on enemy nameplates.** An enemy that has mana shows it as a thin
  blue line along the bottom of its health bar. You can switch it off with
  "Mana on enemies" under Nameplates in the options.
- **Spells on the level tooltip.** The Experience tooltip on the dock has
  a new Spells section. "Ready to train" shows the icons of the spells
  your trainer can teach you now. Under it are the spells you get at the
  next level that has any. A number on an icon is the rank.

## 1.27.3

- **Party and raid frames show only the buffs you cast.** The buff
  pictures at the bottom right of a party or raid frame used to include
  elixirs, Find Herbs and other effects on you. They now show buffs from
  your class's spells, such as Mark of the Wild, Thorns and Rejuvenation.

## 1.27.2

- **Druids: an error in Cat Form and Bear Form.** Upgrades stopped with an
  error whenever a druid in a form looked at gear. It now works in a form.
  If you log in already in a form, the numbers for that form appear after
  you have left it once.

## 1.27.1

- **Arrow keys in the chat box.** Switching "Arrow keys in the chat box"
  off could stop plain arrow keys working in a chat box that another addon
  had already set up. The box now goes back to what it had.
- **Food and water.** After a fight the click to eat or drink could stay
  where the food or water cell had been, with nothing there to see. It is
  put away when the fight ends.
- **Less work and fewer frames for the stack displays.** The stack bars,
  stack counts and the stacks on nameplates made their frames twice at
  login and again whenever a switch was thrown. Frames are kept and used
  again now. Your talents are read once and kept until you move a point.
- **Wording.** A few option descriptions were tidied.

## 1.27.0

- **Stacks of your own buffs on the resource display.** The personal
  resource display now shows buffs that stack on you, in two places. A buff
  shows only when you have the talent or the spell that gives it. Each
  place has a switch under Resource display on the Unit frames page,
  "Stack bar" and "Stack count".
  - Under the mana bar, a bar cut into parts, one for each stack, with the
    buff's picture at its left. This is for what you build up and spend:
    the seal copies a paladin's Unsealed Wrath stores, a shaman's Maelstrom
    Weapon, a mage's Arcane Blast and Heating Up, a druid's Eclipse.
  - Above the health bar at its right end, in a fight only, the buff's
    picture and a count of its stacks out of the most there can be, such
    as 3/5. The count is on red with no stacks, yellow with some and green
    when full. This is for a
    paladin's Vengeance and Reckoning, a mage's Fingers of Frost, Flurry for
    warriors and shamans, a warrior's Gore Drinker, and a hunter's Sniper
    Shot.

- **Your stacks on an enemy, on its nameplate.** A debuff of yours that
  stacks shows as a small picture to the right of the enemy's nameplate,
  with the stack count on it. It is clear of your damage over time above
  the plate and the cast bar under it. The debuffs are a priest's Shadow
  Weaving, a mage's Winter's Chill and Improved Scorch, a warrior's Sunder
  Armor, a rogue's Deadly Poison and Wound Poison and a druid's Lacerate.
  Each shows only when you have the talent or
  the spell. The switch is "Your stacks on enemies" under Nameplates on the
  Unit frames page.
- **Timers for the debuffs you keep up.** A debuff you put on an enemy and
  put on again when it runs out has a gold bar above the enemy's nameplate
  that runs down with it, with your damage over time. The debuffs:
  - Paladin: the judgement your seal leaves (of the Crusader, of Light, of
    Wisdom, of Justice).
  - Warlock: your curse (of the Elements, Recklessness, Weakness, Tongues,
    Exhaustion), in one lane. Bane of Doom has a lane as damage.
  - Hunter: Hunter's Mark, and Scorpid Sting or Viper Sting in one lane.
  - Druid: Faerie Fire and Demoralizing Roar.
  - Warrior: Sunder Armor, Demoralizing Shout and Thunder Clap.
  - Rogue: Expose Armor and Hemorrhage.
  - Shaman: Stormstrike.
  - Priest: Vampiric Embrace.
- **A warlock's Bane of Agony has its timer back.** The game renamed Curse
  of Agony to Bane of Agony. BeebMod was still looking for the old name.
  Every spell name BeebMod looks for is now checked against the game's own
  list.
- **A switch for the spirit regen strip.** The strip on the resource
  display's mana bar that runs down for five seconds after you spend mana
  can be switched off. "Spirit regen strip" is under Resource display on
  the Unit frames page.
- **The paladin's seal bar is gone from the resource display.** The bar
  under the mana that ran down with your seal is removed. With the rows for
  stacks there were too many moving bars.

## 1.26.0

- **Food and water in the Metrics.** Two new cells show the best food and
  the best water in your bags and how many you have. Click a cell to eat or
  drink. A mage's conjured food and water come first. After that it is the
  highest level you can use. Point at a cell to see what else you carry.
  Classes with no mana get the water cell only while they carry water.
  Food and water new to WoW: Forever are not known yet. The switch is under
  Metrics on the Dock's page.
- **More quest items name their quest.** A quest item's tooltip had no quest
  row where no quest wrote the item's name out whole. Lamora's Key is for
  the quest "Admiral Lamora", which asks for "Lamora's Loot" and only says
  he has "the key on him". An item now gets the row when every word of its
  name is in one quest's text.
- **One quest row where one quest asks for the item.** Stoley's Bottle had a
  row for "Deliver to MacKinley" and a row for "Cuergo's Gold". Only the
  first asks for the bottle. The tooltip now names the quests that ask for
  an item and leaves out the ones that only start with it.

## 1.25.0

- **A quest item's tooltip names its quest.** The quest's name is in gold
  where the quest is in your log. Where it is not, the row says "Quest not
  taken" or "Quest done". An item for several quests shows up to three.
  Items new to WoW: Forever get their quests from QuestieDB's lists, which
  ship with BeebMod, so Questie does not have to be installed. Those lists
  have gaps, so they name a quest and never mark an item in the bags. The
  credit is at the foot of the Interface page in the options.

## 1.24.0

- **Quest items no quest uses are marked in the bags.** In the bags by
  category, a quest item that no quest in your log asks for is dimmed and
  wears a red sign. Its tooltip has a tag. "Quest done" means every quest
  the item is for is finished. "No quest" means none of its quests is in
  your log. An item whose quest BeebMod does not know is never marked,
  which covers the zones new to WoW: Forever. An item that starts a quest
  is never marked. No other addon is needed.

## 1.23.1

- **Quests show on enemies Questie does not know.** With Questie running,
  BeebMod leaves an enemy's quest rows to it. Questie has no lists for the
  zones new to WoW: Forever, so an enemy in Riverglades showed no quest at
  all. BeebMod now asks Questie whether it has anything for the enemy, and
  writes the rows itself where it has not.
- **Your quest shows on an enemy's tooltip while you are in a group.** In a
  group the game writes your name over your objectives, as it does for each
  member. BeebMod read every name as somebody else's and left your
  objectives out. It now knows your name from theirs.

## 1.23.0

- **A spirit regen strip on the personal resource display.** Spending mana
  stops the mana your spirit gives for five seconds. A thin strip along the
  bottom of the display's mana bar runs down over those five seconds. When
  it is gone, your spirit is giving mana again.
- **Old test dumps leave the saved file.** A button on the Testing page
  writes what it found into BeebMod's saved file, and it stayed there for
  good. A dump more than a week old is now removed when you log in. A
  battleground written down with the Record button is kept.

- **The new zones in the XP tooltip.** The four zones new to WoW: Forever
  were missing from the list of zones for your level. Riverglades is listed
  from level 36 to 44, Shen'dralas from 40 to 45 and Mount Hyjal from 55
  to 60. Zephras Isle is listed from 1 to 12 for a Skyborne.
- **Zone colours in the XP tooltip.** A zone is orange in the lowest third
  of its range, yellow in the middle third and green in the top third, the
  way a dungeon is. It used to be yellow in the lower half and green in the
  upper. A dungeon exactly a third of the way through its range is yellow.
  It was orange.
- **Seal of Command has no DPS figure.** Every rank showed the same DPS and
  a per mana figure. The seal's hit lands on a chance and is the same at
  every rank, so the tooltip shows its damage alone.
- **Six more spells lose a DPS figure they should not have had.** Seal of
  Fury, Seal of Martyrdom, Earth Shield, Sacred Shield, Blessing of
  Sacrifice and a pet's Furious Howl work on somebody's hit, the way Seal
  of Command does. Each shows its amount alone.
- **Bane of Doom's DPS is worked out over the minute it takes.** It was
  worked out over the global cooldown.
- **Your target's name is larger again.** The name over a friendly player or
  NPC grows when you select them, the way the game's own nameplates do. It
  stopped growing in 1.17.0, when friendly names were given one size at
  every distance.
- **The "Equipped" tooltip no longer lies over the item's tooltip.** Moving
  quickly from one item to another of the same slot could leave the
  "Equipped" tooltip with the game's own lines under BeebMod's figures, and
  placed on top of the item's tooltip.

## 1.22.0

- **Battleground teams on the dock.** In a battleground the dock shows both
  teams' average level. Your team's average item level is under them. At
  level 60 it shows the item level alone. The numbers are
  gray, green, blue or purple. For item level the colour says how your team
  compares with players BeebMod has read at the same levels. For level it
  says where the average sits in the bracket. Your team's gear is read from
  teammates within about 30 yards. An enemy's level is read once you see
  them. The game doesn't let addons inspect enemies, so there is no enemy
  item level. A switch on the Dock page, "Battleground teams", turns it off.
- **Arathi Basin on the dock.** The score, the match clock and each base
  with the side that holds it. A base being taken counts down the 60
  seconds until it falls. One line says which side wins and when, if every
  base stays as it is. The countdown starts when BeebMod sees the base
  change, so a base already being taken when you join has none.
- **Darkspear Islands, Warsong Gulch and Alterac Valley on the dock.**
  Darkspear Islands has the score, its four bases with capture countdowns,
  a win time and the wait for a captured flag to come back. Warsong Gulch
  has a row for each flag: at base, dropped, or who carries it. Alterac
  Valley lists the towers and graveyards being taken, each with its five
  minutes counting down. These three follow what is published about the
  game and have not been checked in a match yet.
- **The quest tracker in a battleground.** It lists the quests your log
  files under that battleground. The others are under one line that opens
  them, as in a dungeon.
- **Battleground wins and losses by bracket.** The PvP tooltip lists your
  matches under 10-19, 20-29, 30-39 and so on, where the "All" row was.
  Matches played before this version are counted in the bracket your
  character is in now.
- **A shorter dock in a battleground.** The Ledger and Expedition lines are
  hidden while you are in a battleground. They come back when you leave.
- **Chat text stays.** Chat lines no longer fade out two minutes after they
  arrive, which left gaps in the chat window. A switch on General, "Chat
  text stays", gives the game's fading back.
- **An enemy player's class colour.** The game keeps an enemy player's class
  from addons at times, which left their health bar red. The bar now takes
  its class colour from the game.

## 1.21.0

- **The personal resource display is a bit see-through**, so the ground
  under your character shows through it.
- **A paladin's seal on the personal resource display.** A bar under your
  health and mana has the seal's picture and runs down as the seal does. It
  flashes red in the last three seconds.
- **The enchant glow fits the character window.** The gold frame that
  flashes when an enchant or an item's buff goes on your gear was drawn
  bigger than the window and off to its left.

## 1.20.0

- **Reagent items stay lit while you drag the bags.** Dragging the bag
  window drew the reagent bag's items dim until you let go.
- **Stack sizes on item tooltips.** A stackable item in your bags says how
  many are in the stack and how many a stack holds, such as "Stack 7/20".
  Elsewhere it says "Stacks to 20".
- **A player with no guild has a header of the usual height.** With nothing
  under the name and tags, the coloured band was taller than on other
  tooltips.
- **A player's PvP rank and talents, without inspecting them.** When you
  point at a player of your own side near you, BeebMod asks the game about
  them the way the inspect window does. Their tooltip then has their rank,
  and the talent tree they have the most points in with the points in each
  tree, such as "Retribution 5/8/25". Your own tooltip has yours. The
  talents are kept until you log out.
- **PvP ranks in the Ledger.** A character's card in the Ledger's search
  has their rank after their level, where BeebMod has learned it. The
  charts have a PvP chart: how many characters hold each rank.
- **A player's PvP rank on a line of its own.** A player's tooltip has the
  game's insignia and the rank's name under their guild. It was a grey tag.
  Your own tooltip has yours too.
- **Arrow keys in the chat box.** While you type, the arrow keys move the
  cursor and go through what you typed before. The game wants Alt held for
  that. A switch for it is on the General page, on to begin with.

## 1.19.0

- **The reagent bag's items stay under other windows.** They were drawn on
  top of any window opened over the bags.
- **Addon buttons stay in sight in their line.** Some showed only while the
  mouse was over the minimap.
- **A player's PvP rank on their tooltip.** A player's tooltip has a tag
  with their rank. BeebMod learns a player's rank from a battleground's
  scoreboard or when you inspect them, and remembers it.
- **A player's title over their name.** A friendly player's nameplate has
  their title in small grey words above the name. A PvP rank is not
  written there.
- **Battlegrounds won and lost, on the PvP tooltip.** Each battleground has
  a row with its wins, losses and the share won, and a last row has them
  all together. Matches are counted from this version on, for each
  character.
- **Your own frame stays up in a raid.** It went away with the party column
  when you joined a raid or a battleground.
- **Players in a battleground get BeebMod's tooltip.** They had the game's
  plain one, on the raid frames too.
- **The other side in a battleground gets a class in the census.** Players
  read from the scoreboard were filed with no class. They are filled in the
  next time you see them on one.

## 1.18.3

- **Buying a bank bag slot works again.** With the category view on, the game
  refused the purchase and said BeebMod was blocked. BeebMod was opening the
  reagent bag itself, and the game treats what follows as an addon's doing.
  It no longer opens it.
- **The backpack key opens every bag in the category view.** The reagent
  bag's items are on the shelves only while the game has that bag open. So
  with a reagent bag worn, your backpack key now does what the game's Open
  All Bags key does. Your saved key bindings are not changed. The grid view
  leaves the key as it was.

- **How full your rest is, on the level tooltip.** A new Rested line says
  what share of the most rest you can hold you have, and how much experience
  that is. The bar only shows rest up to the end of your level. Ranks of
  Well Rested on the Legacy Tree raise the most you can hold, and the line
  counts them.
- **The bags open without a jump.** The category view was drawn at the
  wrong size for a moment each time the bags opened.

## 1.18.2

- **Reagent items stay bright in the category view.** After you sold, mailed
  or used an item, the reagent bag's items on the shelves went dim until the
  bags were opened again. They keep their full colour now.

## 1.18.1

- **The reagent bag is part of the category view.** Its items now sit on
  the shelves with the rest of your bags. Its own window no longer opens
  next to the backpack. The grid view still shows it apart.
- **A pet's loyalty fits in its tooltip.** The loyalty text was cut short on
  the dock's pet line. It has a line of its own now.

## 1.18.0

- **A line for a hunter's pet on the dock.** Under your level, while your
  pet is out: its name and level, how far it is through the level, and its
  mood with the game's own face. The bar is its experience. Point at the
  line for the damage it deals and whether it is gaining loyalty. Switch it
  off under Dock in the settings.
- **No doubled quests on unit tooltips with Questie.** With Questie loaded,
  each quest showed twice on an enemy's tooltip, once from BeebMod and once
  from Questie. BeebMod now leaves the quest lines to Questie. If you turn
  Questie's tooltips off in its options, BeebMod's lines come back.
- **The square for dropping an item works again.** In the category view the
  square that appears while you hold an item could refuse the drop. One of
  the game's bag buttons was sitting on it. With full bags the square no
  longer shows, since there is nowhere to put the item.

## 1.17.0

- **Bags by category.** The combined backpack now sorts your items onto
  shelves: New, Quest, Gear, Consumables, Crafting, Junk and Other, with
  Ammo and Shards for the classes that carry them. Each shelf has its name
  and count at the left. Click a shelf's name to fold or unfold it. The
  arrow next to the name shows which. Junk starts folded and
  shows what it sells for. At a vendor every shelf is open. Gear is grouped
  by equipment set, with each set's name over its items. Empty slots are
  not drawn. A line at the foot says how many are free and how many slots
  you have. Two buttons in the window's title switch between this and the
  grid you had before.
- **Your records are back in one place.** Since the game's update on
  November 20 the game no longer tells addons the name of your realm.
  BeebMod started a second, empty set of records that day. The Ledger, the
  Expedition and the census looked reset, and the money tooltip listed each
  character twice. Nothing was lost. At your next login BeebMod puts the two
  sets back together. Kills, sightings and notes from both are kept.
- **Bags open faster.** Opening the bags could hitch for a moment. The row
  of bag icons at the foot of the window was redrawn once for every item
  you carry. It is redrawn once now.
- **The bag search knows item tags.** Type `boe`, `bop`, `bou` or
  `soulbound` in the bag search to dim everything else. `set` finds items
  in an equipment set. A category name such as `junk` or `quest` works too.
  Add a name to narrow it: `boe sword`.
- **Smaller quest lines on unit tooltips.** A quest's name and objectives
  are a size smaller, so a long objective no longer makes the tooltip wide.
- **Money totals by faction.** Gold can't move between Alliance and Horde.
  If you have characters on both, the money tooltip now lists each side
  with its own total, your side first. The all-characters figure on the
  dock adds up your side only. Characters on another ruleset are no longer
  counted. A character's side is known once you have logged in on it or
  seen it in the census.
- **Friendly names keep one size.** A friendly player's or NPC's name above
  their head no longer jumps between sizes as they walk toward you or away.
- **Item tooltips always show the level an item requires.** It was shown
  only when your level was too low. It is red when you are too low and grey
  when you are not.

## 1.16.2

- **What loaded says more about a blocked action.** Some players have had
  an item refused when they used it from the bags, with a message that
  blames BeebMod. The cause is not found yet. If it happens to you, open
  the Testing page, press What loaded and send the chat lines with your
  report. They now show the code that led to the blocked action. They also
  name any addon that wrote on the game's bag slots, character window,
  equipped slots or popups.

## 1.16.1

- **The game's list of stat changes is back.** 1.16.0 hid it on the
  Equipped tooltip where the role numbers show. It is under an "If
  replaced" heading again.
- **Encounter notes: no tooltip on the tab while they are open.**
- **Fixed: a trinket that did not say it was one.** Some worn items had
  "Miscellaneous" under the name and no slot. The slot is now there, such
  as "Trinket".

## 1.16.0

- **Upgrades on gear tooltips.** A piece of gear now shows how much it
  would change you as a tank, a healer and a damage dealer, in percent. It
  is compared with what you wear in that slot. A ring or trinket has a row
  for each slot. So does a one-hand weapon where you hold a weapon in each
  hand. Hold Shift for the parts each number is made of. The
  switch is "Upgrades on gear tooltips" on the General page.
- **Upgrades: how the numbers are made.** The addon works out a fight with
  your own spells, at the amounts their descriptions give you now. It does
  the same with the new piece on and shows the difference. Below level 60
  the fight is as long as an enemy of your level lasts. At 60 it is three
  minutes. These are estimates. Only the paladin has been compared with
  real fights.
- **Upgrades: every class.** A shaman, druid or priest is priced by the
  way your talents say you fight. With no talents that mark a way, the
  better one for your gear is used. A druid's forms are counted after you
  have been in Cat Form and Bear Form once.
- **Upgrades: talents.** Talents that change what gear is worth are
  counted at your rank. These are the ones that change what a crit does,
  Toughness, Shield Specialization, the weapon specializations, and six
  of the paladin's own.
- **Upgrades: poisons and imbues.** A rogue's Instant or Deadly Poison and
  a shaman's Windfury or Flametongue are counted from what is on your
  weapons. One that has run out is taken to go on again.
- **Upgrades: what is not counted.** Totems, wands, heals over time,
  stances, and some abilities this game added. An item with an effect the
  addon cannot price says so on its tooltip.
- **Tooltips have a new look.** Items, spells, buffs, players, NPCs and
  world objects have a coloured band behind the name. Their figures are
  tiles. A player's band is in the class colour, with the level large and
  the health bar along the foot.
- **Recipes show what they make.** A recipe's tooltip shows the skill it
  needs, whether you can learn it, the item it makes and the materials. A
  recipe at a trainer shows the same card, without the skill and whether
  you can learn it.
- **Long names are never cut.** A long name is set smaller, then the
  tooltip is made wider.
- **A player you grouped with.** How often you grouped is on one line.
  Where and when is on the line under it, so a long place name no longer
  widens the tooltip.
- **Fixed: Questie's quest list over the dock.** After a /reload in a city
  Questie's list stayed on top of BeebMod's. It is now put away within a
  few seconds.
- **Fixed: dungeon kills named by a number.** A kill counted from loot
  inside a dungeon went in the Expedition journal as "#255069". It now has
  its name. Pages kept with a number are named a few seconds after login.
- **Fixed: dungeon enemies under "Unknown zone".** They are now filed under
  their dungeon.
- **Settings: a long description wraps.** It was cut short.

## 1.15.0

- **Your frame and the party move apart.** Your own frame was the top of
  the party column, so moving the player frame in Edit Mode moved the party
  too. They are now two blocks. Your frame goes where Edit Mode puts the
  player frame. The party goes where Edit Mode puts the party frames. After
  this update your party may sit in a new place. Move the party frames in
  Edit Mode to put it where you want it.
- **Macros show their name, and a mark.** A macro on an action bar now shows
  its name at the bottom of the button. It also has a small square in the
  top left corner, in the accent colour, so you can tell a macro from a
  spell.
- **Your own debuffs have a green border on the target.** They come first in
  the target's debuff row, as your buffs do. Up to eight of yours show, then
  up to eight from other people.
- **Fixed: every player's buff had the green border.** Only buffs cast by
  you or your pet have it now.
- **Fixed: boss notes opened on the wrong boss.** After a dungeon with
  kills in it, the next dungeon's notes skipped as many bosses as you had
  killed in the last one. A new dungeon now starts at its first boss.

## 1.14.0

- **Your own buffs have a green border on the target.** A buff you or your
  pet cast comes first in the target's buff row. Up to four of yours show,
  then up to eight from other people.
- **Ledger charts: Grouped.** A new chart on the left lists everyone you
  grouped with. Each person has a bar in their class colour for the number
  of groups. The list scrolls. Hover a bar for the last time and place.
- **Ledger charts: every chart scrolls.** Guild and Zone showed their ten
  largest. They now list the 100 largest, with the rest in one row at the
  end.
- **Ledger charts: taller, with a count.** The bars now fill the window. The
  line under them says how many guilds, zones, tags or
  people there are, or how many match your search.
- **Ledger charts: guild bars you can compare.** "No guild" and "Other
  guilds" were so large that every guild's bar was a sliver. Bars are now
  sized against the largest guild. The two grey rows stop at full width.
  Their numbers and percentages are unchanged.
- **Ledger charts: search.** Type in the box by Seen to keep only the bars
  with those words in their name. On Guild, Zone and Tags it looks through
  all of them. Search "olympus" on Guild to list every guild with Olympus
  in its name.
- **Ledger charts: Seen is a dropdown.** It has four new choices. You can
  count the characters seen in the past 12, 6, 3 or 1 hours. "Today" is now
  called "Day". The line under the bars now counts in minutes inside the
  first hour, as in "Half were last seen in the past 20 minutes".

## 1.13.0

- **Dungeon enemies have names in the journal.** The game hides an enemy's
  name inside a dungeon, so those kills went in the Expedition as a number
  such as #3653, with no zone, type or rank. Enemies from the original
  game's dungeons and raids now get their name, type, rank and levels from
  the VMaNGOS database. Kills already in your journal are filled in the next
  time you log in. Enemies from the dungeons new in Forever still show as a
  number, except their bosses.
- **Dungeon bosses count for everyone.** A dungeon kill only counted when you
  looted the corpse yourself. A boss in the encounter notes now counts when
  its fight is won. It is also marked as a dungeon boss, which no boss was
  before.
- **Encounter notes start over on a new run.** A second run of the same
  dungeon within 30 minutes kept the first run's kills. The notes opened on
  the last boss and stopped moving on. A fresh run now starts when a boss you
  already killed is fought again.
- **Encounter notes: back to your group's role.** A role you clicked stayed
  picked for good. Click your pick again to go back to the role from your
  group or the group finder.
- **All 40 nameplates are restyled.** Only the first 20 enemy nameplates were.
  In a crowd, some enemies kept the game's own nameplate.
- **Selling grey items counts items.** The chat line counted stacks, so three
  stacks of five read "Sold 3 grey items". It also counts only what the
  vendor took. If you close the window part-way, it still says what was sold.
- **No session resets.** A right-click on Experience, the gold or Pick Pocket
  no longer resets its session. Shift-right-clicking Pick Pocket twice no
  longer clears its all-time record. A new session still starts each time
  you log in.
- **Gold total.** Clicking the gold with one character no longer switches
  the total on for later.
- **Less work in the background.** The Expedition no longer checks friendly
  players five times a second. Dungeon pins are worked out once for each map
  instead of at every step of a zoom. Reputation, chat and the bag slots do
  less on the game's repeated events.
- **Fixed:** the Ledger could save a guild name or ID the game had hidden.
  The Expedition asked again and again for the text of a quest that has
  none.

## 1.12.1

- **Pick Pocket counts every pocket again.** Most pockets went uncounted:
  BeebMod waited for the loot window after the cast. The game can open the
  pocket a moment before it says the cast worked, and with auto loot it may
  send only the first of its two loot window signals. A pocket now counts in
  either order. The Testing page's Record button also saves the last few
  casts and loot windows, in case one is still missed. Your all-time record
  was not lost.

## 1.12.0

- **Dungeon entrances where the game puts them.** The map's entrance pins
  for the classic dungeons now use the game's own entrance points. Six were
  in the wrong place. The Stockade's pin was about 160 yards from its door. Some
  pins sit at the portal itself, deep in a cave or a mountain. The Deadmines'
  pin is down the mine from Moonbrook. Blackrock Mountain has two pins, one
  for Blackrock Depths and one for Blackrock Spire. The Hall of Thanes moved
  to where other map addons show it. The City of Dalaran also shows on the
  Alterac Mountains map.
- **Dungeon levels from the group finder.** Every dungeon's level range now
  matches the game's group finder, such as Wailing Caverns at 15-24. The
  Stockade, the Temple of Atal'Hakkar, Dire Maul and Stratholme go by other
  names in the finder, so they missed its ranges before. The finder also
  lists Gnomeregan as a raid at 40-49. BeebMod now reads only the dungeon.
- **A box for each quest objective.** Objectives on a tooltip were marked
  with "!", which looks like an NPC with a quest to give. Each one now has an
  empty box, which is ticked once it is done. When an enemy counts for two
  quests or more, each quest's name starts at the left edge, a size larger
  and in gold. Its objectives are set in under it.
- **Quest objects in the same style.** A sack, a crate or a plant you
  collect for a quest now shows its objective the way an enemy does: a row
  with its box and the count on the right, on the gold band. Objects that
  count for no quest are left as the game draws them.
- **Only your own objectives.** In a group the game lists every member's
  objectives on a tooltip. BeebMod now shows only yours.
- **An NPC's title is not a quest.** Protector Dorana's title, The People's
  Militia, is also the name of a quest. With that quest in your log, her
  level and her PvP line showed as quest objectives.
- **A quest item sold or destroyed counts again.** With one of three Murloc
  Eyes sold, the quest tracker still showed 3/3 and the quest ready to hand
  in. The tracker now counts the items in your bags too. An objective never
  shows more than you carry.
- **Talent names on talent tooltips.** A talent that teaches a spell, such
  as Seal of Command, showed its cost where its name should be. The tooltip
  now shows the talent's name with its rank under it.

## 1.11.0

- **Encounter notes beside the dock.** The notes are no longer in the dock
  under your quests. In a dungeon, a tab on the dock's edge shows which boss
  you are on, such as 2/6. Click it to open the notes in a panel beside the
  dock. Click it again to shut the panel. With the map in the dock, the
  panel starts under the map, clear of the game's buffs. It is as tall as
  its notes, down to the bottom of the screen. Click ENCOUNTER at its top to
  fold it down to the boss. With the dock on the left of the screen, the
  panel opens to its right.
- **Every zone and dungeon for your level.** The experience tooltip listed
  five zones and three dungeons. Now it lists every one in your range. The
  most at any level is eight zones or nine dungeons.

## 1.10.2

- **No error from a hidden name.** The game sometimes hides a player's name
  from addons. BeebMod tried to read it anyway, which raised an error when
  you pointed at a player, targeted one or heard one in chat. Now it passes
  over a hidden name, level or guild.
- **Long item names clear their DPS.** A long name, such as Edged Bastard
  Sword of the Monkey, ran under the DPS figure beside it. The tooltip now
  grows wide enough for the name and the figure.

## 1.10.1

- **No more stutter from the action bars.** They redrew every button each
  time the game changed one of them. That took long enough to feel as a
  short stutter, sometimes more than once a second. Now each button is
  dressed once. Later changes from the game leave BeebMod's look in place.
- **Quest items on the right enemies.** An enemy's tooltip shows a quest
  item only on the enemies that drop it. Fine Crab Chunks showed on every
  crab in Darkshore. Now they show on Reef Crawlers and Encrusted Tide
  Crawlers only. The list of who drops what comes from the VMaNGOS database.
  A quest item that is new to Forever is still matched by its name.

## 1.10.0

- **Gold on every character.** Point at your gold in the dock to see each
  character's gold and the total. Each character is counted once you log in
  on it. The ten richest are listed by name, with any others in one row.
  Click your gold to show the total in the dock instead. A pile of coins in
  front of the number marks the total. Click again for this character's gold.

## 1.9.0

- **Vendors.** When you open a vendor, BeebMod sells your grey items. Then
  it repairs your gear with your own gold. A line in chat says what it sold
  and what the repair cost. Hold Shift as you open the vendor to skip both.
  Each has a switch on General: Sell grey items and Repair at vendors.
- **Hunter pets.** The small square at the end of your pet's health bar now
  shows its happiness: green when happy, amber when content, red when
  unhappy. It never showed on this client, because BeebMod asked the game
  for happiness in an old way the game no longer answers.

## 1.8.2

- **Chat.** BeebMod now shortens channel names through the game's chat
  filters. Before, every line of chat ran as BeebMod's code, which the game
  logged as taint. The guild colours and web addresses go through the filters
  too. Channel names now have a space after the number, as in [1. Gen]. Lines
  that other addons print keep their guild names and addresses as printed.

## 1.8.1

- **Unit tooltips.** Some tooltip lines are hidden from addons, such as an
  enemy's name in a dungeon. On those lines the quest band and the line
  colours made errors the game kept quiet. Both now leave such a line alone.

## 1.8.0

- **Five zones for your level.** The Experience tooltip lists up to five
  questing zones instead of three. At level 16, Redridge Mountains and
  Stonetalon Mountains now show beside Westfall and Loch Modan. Dungeons
  stay at three.
- **Quest rows stand out on unit tooltips.** An objective and its count are
  a size larger than the other rows. A faint gold band lies behind them.
  The "100% Threat" line in a fight is no longer read as an objective.
- **Health on friendly nameplates.** A friend who has lost health gets a
  thin bar under their name, in the name's colour. At full health the bar
  is hidden. In dungeons, raids and battlegrounds the game draws friendly
  plates itself, so the bar shows only in the open world.
- **Character window.** Opening the Skills tab in a fight no longer gives an
  error. The skills list keeps the game's own row spacing to allow this.
  Each skill bar is a 3-pixel line under its own skill, in a light blue that
  shows on the dark panel. Before, it hung thick into the row below.

## 1.7.0

- **Encounter notes for every dungeon from the original game.** The notes
  now reach Scholomance. The new ones are Scarlet Monastery's Armory and
  Cathedral, Razorfen Downs, Uldaman, Zul'Farrak, Maraudon, the Temple of
  Atal'Hakkar, Blackrock Depths, both Blackrock Spires, the three wings of
  Dire Maul and both sides of Stratholme. The five new dungeons from level
  35 up have no notes yet. No guide has seen inside them.
- **Optional bosses wait their turn.** After a kill the notes move to the
  next boss most runs fight. A boss many runs skip, such as Cookie, shows
  when its fight starts.
- **Gold, silver and copper in the bags.** The coins under the combined
  backpack were all grey. They show in their own colours again.
- **A rail under the bag slots and coins.** The bag slots and the money now
  sit on a flat rail across the foot of the backpack, with a little room
  round them. The bag slots are a little smaller to make that room.
- **The Ledger's faction and gender shares no longer overlap.** With
  everyone on one side, "100% Alliance" ran into "0% Horde". A side with no
  one now shows no words. The bar still shows the split.

## 1.6.1

- **Encounter notes move on with each kill.** The notes follow the bosses
  as they die, in order. A kill moves them on even when the game's name for
  the fight differs from the notes'. A `/reload` inside a dungeon keeps the
  bosses you've killed. A boss's nameplate or your target no longer moves
  the notes.

## 1.6.0

- **Your group and raid on friendly nameplates.** A blue dot before a
  player's level marks someone in your group. An orange ring marks someone
  elsewhere in your raid. The colours are the game's party and raid chat
  colours. In dungeons, raids and battlegrounds the game draws friendly
  nameplates itself, so the dots show only outside them.
- **Role icons on the party frames.** Your frame and your party's show the
  role the group finder or the leader gave each of you, as the game's own
  party frames do. A tank gets a shield before the name. A healer gets a
  cross. Damage dealers get a sword.
- **No tooltip errors in dungeons.** Pointing at some units inside an
  instance raised a Lua error each time, because the game keeps who they are
  secret there. Those tooltips are now left as the game draws them.

## 1.5.1

- **Encounter notes switch on General.** The switch for the boss notes is
  now on the General page, under Dungeons. It's gone from the Dock page.
  The notes stay right under your quests wherever you drag the quest
  tracker.
- **Questie's icons stay on the map.** The addon buttons line took
  Questie's quest icons from the minimap. Map pins from Questie, GatherMate
  or HandyNotes are now left where they are.
- **One quest tracker with Questie.** Questie's tracker sat over the dock,
  showing the same quests as BeebMod's. While BeebMod's quest tracker is on,
  Questie's is hidden. Switch BeebMod's off and Questie's comes back.

## 1.5.0

- **Encounter notes.** In a dungeon, a new part of the dock under your
  quests shows notes for each boss. Some lines are for everyone. Others are
  for tanks, healers or DPS, or for a skill such as a kick or a curse
  removal, with the classes that have it. The notes open on the next boss
  alive. They switch to a boss when its fight starts and move on after a
  kill. The arrows show the others. Your role comes from your group or the
  group finder. Click Tank, Healer or DPS to pick another. The notes cover
  the 14 dungeons that start below level 30, from Ragefire Chasm to
  Razorfen Kraul and the Scarlet Monastery's Graveyard and Library. Switch
  them off on the Dock page.

- **A dungeon's own quests.** In a dungeon or raid, the quest tracker lists
  the quests the quest log files under that place, including ones you don't
  follow. Your other quests fold under a line such as "7 other quests".
  Click it to show them.

- **Smaller party numbers.** The health and mana numbers on party frames
  are a size smaller.

## 1.4.1

- **Raid marks on friendly nameplates.** A skull or other mark on a friendly
  NPC or player now shows over their name. Only enemy nameplates showed one.

- **Party numbers clear of the buff icons.** With health and mana numbers
  on, the numbers now sit above the row of buff and debuff icons. A buff
  such as Lightning Shield covered the mana number.

## 1.4.0

- **Druid mana in cat and bear form.** Your frame shows your mana as a thin
  blue line over the energy or rage bar while you are in form.

- **Shaman totems are back.** The game's totem buttons went away with its
  player frame, and with them the right-click that destroys a totem. They now
  sit just above your frame in the party column. Right-click one to destroy
  that totem.

- **Dungeon level ranges from the group finder.** The XP tooltip and the
  dungeon entrance pins now use the ranges the game's Looking For Group
  window shows. The Hall of Thanes is 13-20, for example, where BeebMod said
  13-18. A dungeon the group finder doesn't list for you keeps BeebMod's
  range.

- **Health and mana numbers on party frames.** A new switch under Party on
  the Unit frames page. With it on, your frame and your party's show health
  as a number in the bottom left and mana in the bottom right. Your own frame
  shows rage or energy too. It's off unless you turn it on.

- **Pick Pocket's right-click resets the session.** It used to clear the
  all-time record in one click. To clear that, Shift-right-click twice
  within 5 seconds. The tooltip says when the first click took.

- **A switch for dungeon entrances.** The pins have a row on the Game frames
  page. Switching Game frames off hides them and their line in the map's
  filter menu.

- **Quest item buttons stay visible in a fight.** When the quest list moved
  during a fight, a quest item's button went invisible but still worked. A
  click on what looked like an empty spot used the item. The button now stays
  where you can see it until the fight ends.

- **The census chart follows your accent colour.** Its level bars stayed
  green whatever colour you picked.

- **Text colours match across panels.** Greys and golds that were a shade
  apart from one panel to the next are now the same.

- **The buff tray reads your buffs less often.** It reads them only when you
  gain one, not every time one ticks or ends.

- **A smaller saved file.** A quest's text was saved once for every enemy it
  names. It is saved once now. Older records move over at your next login.

- **Wording.** The Nameplates line and the welcome window mention crowd
  control. The README lists dungeon entrances and double-click fishing.

## 1.3.0

- **No smudge on the dungeon entrance card.** Hovering over an entrance pin
  showed a green smudge next to the dungeon's name. The card leaves the
  picture off now.

- **The census counts people with no guild.** Its guild chart had a "No
  guild" row that only a `/who` filled, so most people sat under "Guild
  unknown". Someone you see with no guild line is looked at again 3 seconds
  later. If they still have none, they go under "No guild". Someone whose
  guild BeebMod already knows keeps it.

- **No empty slot in the buff tray.** A slot could stay empty between your
  permanent buffs and your timed ones. The game now places every icon in the
  row, weapon enchants too.

- **Crowd control timers on nameplates.** Your Sap, Polymorph, Fear and
  other crowd control now show above the enemy's plate as a light blue bar
  with the spell's icon. They sit under your damage over time, nearest the
  plate. They also show over your target and focus frames. Bosses don't
  get them.

- **The buff tray has no background.** In a fight the background couldn't
  change size with your buffs, so icons sat outside it. The icons now stand
  on their own, each with its black edge and its time under it.

## 1.2.0

- **Dungeon entrances on the world map.** Each dungeon's entrance has a pin
  on its zone's map and on the continent. Hover over one to see its name and
  level range. Scarlet Monastery and Blackrock Mountain list each dungeon
  inside. Untick "Dungeon Entrances" in the map's filter menu to hide them.

- **The realm by its ruleset.** The Ledger and the settings window showed the
  server's name for the realm, "CAMWOWUS2Realm1PvE". They now say
  "Forever PvE".

## 1.1.1

- **A bag you put on shows in its slot.** The bag slots under the backpack
  stayed empty after you put a bag on, until a reload. The bag window's
  restyle was fading BeebMod's own slot pictures along with the game's art.

- **Combo points only for rogues and druids.** Other classes, such as mages,
  had an empty row of combo points under the personal resource bars.

- **Channels with the same short name are told apart.** Two Trade channels
  both showed as "Trd". Each now adds a word from its full name, such as
  "Trd·City".

- **The buff tray keeps up with your buffs.** After a buff or debuff
  changed, icons and weapon enchants could sit outside the tray's border for
  a moment. Out of combat the border now changes size at the same moment.

## 1.1.0

- **Quest reagents on enemy tooltips.** A quest item the game doesn't tie to
  an enemy now shows on its tooltip, with your count. Small Spider Leg shows
  on spiders, for example. BeebMod matches the item's name to the enemy's
  name or family. It also remembers which enemies you looted the item from.

- **Kills on enemy tooltips are quieter.** The row with your kills and next
  mastery is now greyer and a little smaller than the quest rows. A faint
  line separates it from them.

- **Double-click to fish.** With a fishing pole equipped, double right-click
  the world to cast Fishing. It doesn't work in combat or on a person or NPC.
  Switch it off under General, in Fishing.

- **The queue eye shows on the minimap.** While you wait in a queue for a
  battleground or a group, its eye sits at the bottom middle of the minimap.
  It was hidden under the dock.

- **Raid frames follow Edit Mode in a raid.** They sat at the top of the
  screen. They now go where Edit Mode puts the raid frames.

## 1.0.2

- **Unit tooltips show all their rows again.** Some tooltips stopped after
  the name and tags. Quest objectives, your kills and the health line were
  missing. Tags ran past the tooltip's edge.

- **Bag slots show their bag again.** A bag in the slots under the backpack
  could show an empty slot. It now shows the bag's icon.

- **The welcome window waits for your intro.** On a new character's first
  login, the race intro closed it before you could see it. It now opens
  after the intro ends.

- **Cast bars say "Opening".** Opening a quest object said "Opening - No
  Text", the game's own name for that spell.

## 1.0.1

- **Bag window fixed for the latest game patch.** Item icons stay cropped and
  square. Empty slots stay plain. The game's new bag icons in empty slots are
  hidden.

- **Character sheet fixed for the same patch.** Item icons stay cropped and
  square. The race background behind your character stays off.

## 1.0.0

- **Out of beta.** BeebMod 1.0.0 is for the launch of WoW: Forever. The
  addon works the same as 0.1.0-beta.33.

## 0.1.0-beta.33

- **For the released game.** This version is for the released WoW: Forever
  client, build 1.60.1.70634. The addon works the same as 0.1.0-beta.32.

- **Beta records clear at launch.** Your first login on a launch realm
  clears the characters, notes and kills BeebMod kept on the beta realms.
  Your settings and the tags you made stay.

## 0.1.0-beta.32

- **"Can't use" tag on item tooltips.** A red tag on items your character
  can't use, such as a two-handed mace on a rogue. Words the game shows in
  red stay red.

- **An item's icon and numbers no longer stay on the next tooltip.** The
  icon sat outside the left edge of whatever tooltip came next.

## 0.1.0-beta.31

- **Plainer wording.** The settings, the first-login window, the dock's
  tooltips and both journals were reworded to lead with the thing, in the
  words players use. "Square minimap with coordinates" replaces "The game's
  minimap, square". "FPS and latency" replaces "Frame rate and latency".

- **The census charts** say "Race unknown for 70" under their bars, where
  they said "70 with no race on file".

## 0.1.0-beta.30

- **Unit frames follow Edit Mode.** Your party column (you at its top), the
  target, the raid, the bosses and your cast bar sit where Edit Mode puts
  the game's frames they replace. Move one in Edit Mode and BeebMod's
  follows, and the game's controller layout moves them too. While Edit Mode
  is open the game's frames show so you can drag them, and the dock drops
  behind them and fades so it doesn't cover any. Shift-drag still moves the
  main tanks.

- **The chat window respects Edit Mode.** Moved in Edit Mode, it stays
  where you leave it. Let go of it near the bottom-left corner and it goes
  flush into the corner straight away, so there's no gap while Edit Mode
  is open and no jump when it closes. A window never moved in Edit Mode
  sits in the corner as before.

- **BeebMod has an icon in the AddOn list,** a blue B, where it showed a
  question mark.

- **Controllers.** BeebMod's windows (the first-login window, the settings,
  the Ledger and the Expedition, the chat reader and the link box) tell the
  game when they open and close, so a controller's D-pad can move through
  their buttons, as it does in the game's own windows. The resource
  display's icon measures the enemy the game soft-targets for a controller
  when you have no target of your own.

## 0.1.0-beta.29

- **A note can't be lost from Find people.** Someone you wrote on, found
  through the census by a guild your Ledger hadn't seen, showed an empty
  note box, and clicking in and out of it wiped the note. Their card now
  shows your own note and tags.

- **Find people is quick on a big book.** A search read every character in
  the book at each letter and each click. On a book of 150,000 characters
  the first search is about five times faster, and asking again costs
  nothing.

- **Find people says when it found someone by their guild.** Searching
  "kitten" listed Brit Magoo with nothing to say why. The card now shows
  `<Discord Kittens>` after the level. People whose name starts with what
  you typed come first, then guild matches.

- **The Ledger's line no longer shows a gain at every login.** It counted
  the book's characters as new points each time you logged in or reloaded.

- **A new first-login window.** The five parts are a list on the left, each
  with its switch. Click one to see what it adds and four new pictures of
  it (five for the journals), with arrows to go through them. The keepers'
  quotes and the jokes are gone from it.

- **Plain words on the settings pages.** The Dock's, Unit frames' and Game
  frames' pages open with a line on what each does, as the journals' do.
  The jokes are gone ("Even the seventeen quests you swear you'll
  finish").

- **Made-up data no longer turns on the made-up party.** Made-up people
  on the Testing page is the one switch for that.

- **No more quotes from Hemet and Jorach.** The Ledger's and the
  Expedition's settings pages no longer open with a line from them, and a
  new rank's toast shows the rank and its badge without one.

- **/bt is the only command left.** It opens the window, as the cog does,
  whatever you type after it. Notes, tags and ratings are on a player's
  right-click menu, and Find people searches. Made-up data is a switch on
  the Testing page, and moving another book's characters in is a button
  there. The other commands are gone, and with them what only they did:
  pruning the census, and changing how many days the purge waits (90) or
  how many characters a book keeps (150,000).

- **Expedition**
  - In the list view, a row's border shows its mastery, as a card's does,
    and is thicker for each metal: bronze 1 pixel up to platinum 4. An
    elite's or a rare's name is in its rank's colour, as in the Rank
    column. The rows have more space between them.
  - The four metals are easier to tell apart: a darker bronze, a brighter
    gold, and an ice-blue platinum beside a plain silver. Cards, the list
    and the Masteries page use the same four.
  - A critter, a grey enemy or anything else killed with your first hit now
    counts when it was your target and you cast or swung in the 3 seconds
    before, so a Wrath still flying when the cast ended counts too. It
    counted before only if it gave XP or you looted it.
  - The Testing page's report says why your target's last death wasn't
    counted.
  - Azuregos's abilities no longer list Summon Player, a spell the server
    uses to run the fight. Nor do eight other enemies' that had it.
  - An enemy ability's DPS counts its cooldown. Stitches's Aura of Rot,
    38 damage every 3 seconds, shows 12.7 DPS. It showed 25.3, as if cast
    every 1.5 seconds.
  - The commendations for beasts of 5 and 10 families are Beast Watcher and
    Beast Scholar. They had the same names as the ranks Tracker and Trapper.
  - The Masteries page shows how far you are to each next mastery again,
    as 57 / 100 with a bar, and each tier's name is in its metal.
  - When the game says a boss fight was won after its kill was counted,
    the dock line and the rank toast follow at once.
  - A mastery or a rank is said once. It could be said again when an enemy
    turned out to be a boss or in a dungeon.
  - An enemy's level shows once it is known. One that had shown as ?? kept
    "Level ??" for good.
  - A kill is far less work with a big journal: a pack of 10 dying at once
    with 2,000 unique kills took about 30 ms, and now takes under 1 ms.
  - The map shows the dungeon's loading screen for dungeon enemies recorded
    before dungeons were noted.
  - A quest's lore is matched by whole words, so a rat no longer gets a
    quest about pirates.
  - Counts from 1,000 have commas, "1 point" is singular, and ranks are
    written "Rare elite", as on the unit tooltip.

- **Tooltips**
  - Item tooltips match the spell tooltips. A weapon's DPS, or armour's
    armor, and the item level (ILVL) sit at the right of the name. How it binds
    and whether it's unique are small tags under its kind, beside a taller
    icon. Damage, speed and the level you need are in a row of cells, and
    the stats are lines under them. An item with none of those, such as
    food, has no cells. The headings and tiles are gone.
  - The lines round an item's or a spell's cells are one pixel thick
    everywhere. At some interface scales one of them could come out two
    pixels thick.
  - The sell price shows once, in the footer. The game's own "Sell Price:"
    line came along under it with other addons' lines.
  - Renew and other heals worded "Heals the target of 45 damage" show HPS
    in green, not DPS in red.
  - A range such as Eviscerate's 6-11 damage counts as its middle, 8.5.
  - Garrote, Rupture and Rip show what they do a second over their
    duration: Garrote is 8.0 DPS, not 28.8.
  - Drain Life, Hellfire, Hurricane, Volley, Healing Stream Totem and
    Healthstone get their figures.
  - Damage dealt on each of many hits gets no DPS and no per mana: Thorns,
    Lightning Shield, Retribution Aura, Fire Shield, Holy Shield, Seal of
    Righteousness, Flametongue Weapon and Searing Totem. The damage of one
    hit still shows.
  - Blessing of Sanctuary shows its damage. A comma in its first sentence
    stopped it being read.
  - Lines other addons add to item and spell tooltips, such as an auction
    price, stay on the card.
  - The Equipped tooltip shows the item level.
  - Numbers from 1,000 have commas, as 1,400 HEALING.
  - A chat link's tooltip no longer keeps the last item's width and edge.
  - Recipes and other tooltips kept in the game's lines say BoE and BoP too.

- **Unit frames and nameplates**
  - The resource display's crosshair says how near your target is. Green
    crossed swords: in melee range. A green crosshair: in reach of your
    ranged attack or spells. A red no-action sign: too close to shoot or
    throw, too far to hit. A red crosshair: out of reach. A warrior's or
    rogue's ranged attack is Throw or Shoot, and a hunter's Auto Shot. A
    caster's is whichever of their spells reaches furthest, so talents that
    add range count. Melee is measured by the Attack button when Attack is
    on one of your action bars, as it is for a new character. Otherwise
    it's a warrior's Heroic Strike, a rogue's Sinister Strike, a hunter's
    Raptor Strike, a paladin's Holy Strike, or Claw or Maul in cat or bear
    form; a mage, priest or warlock without Attack on a bar gets no swords.
    Nothing is added to your bars. A friend gets the green crosshair in
    reach of your heals. With no target, or one the game isn't drawing, the
    crosshair is grey and faint as before.
  - Raid markers on nameplates follow when a mark is set or moved.
  - A nameplate changes when a duel starts or ends, or a player flags for
    PvP.
  - Nameplates choose the friend or enemy look as the game does. A neutral
    NPC and a player of the other faction who isn't flagged for PvP get the
    enemy look.
  - A block Shift-dragged at a Size other than 100% stays where you drop it.
  - Unit frames follow the Size down to 70%.
  - Main tanks get the HoT lane, as their raid frames do.
  - Debuffs on you with no duration show in the buff tray.
  - Your target's DoT timers stay on the target frame when its nameplate
    isn't one of BeebMod's.
  - A skull level is red on the target and boss frames, as on nameplates.
    Level colours change when you level. The target of target fades with
    range. Weapon enchant times read as the game's buff times do.
  - A class with no damage spells yet no longer makes new frames at every
    loading screen.
  - The damage meter adds no second per-second figure on DPS and HPS, with
    Compact or Complete numbers, or on interrupts and dispels. Its clock
    waits while the game's own shows.

- **Dock**
  - Pointing at the BeebMod name in the dock's header says how to move it:
    Shift-drag.
  - The game's addon compartment is back, first in the Addon buttons line.
    It shows when an addon is in it, and a click opens its menu as before.
    An addon that is only in the compartment can be opened again.
  - With the Dock switched off, the Expedition's and the Ledger's lines
    stay under the logo while their journals are on.
  - The bags tooltip lists a reagent only when you know a spell that takes
    it or you carry some. A level 10 druid saw every Rebirth seed in red,
    and "item 22147", a seed this client doesn't have.
  - Changing the Size keeps a dock at the right edge against it.
  - The top right corner of the screen takes clicks again. The game's old
    minimap holder caught them after the map moved into the dock.
  - The zone name is coloured for hostile, contested and sanctuary zones.
  - Map pins from other addons, such as Questie and HandyNotes, know the
    map is square.
  - Your PvP rank reads right once you have one: its name, its insignia and
    the next rank.
  - Reputation counts every faction that moved, losses too.
  - The quest tracker follows the quest you pick on the world map, and a
    timed quest's clock keeps running after you scroll past it.
  - The micro menu dresses every button, such as Legacy, and is laid out
    once a frame and never in a fight.
  - The performance tooltip's note matches its colours: above about 100 ms,
    casts and swings feel late.
  - The speed tooltip says when its figure is from your character sheet as
    it was last open.
  - The bag readout's second row is Special bags, since it counts quivers
    and soul bags too.
  - Pick Pocket's counts have commas, the Money tooltip names you in full,
    and The Deadmines is listed for levels 17 to 25.

- **Game frames**
  - Equipped items on the action bars get a green edge again.
  - The character sheet places the pet tab, and does less while open.
  - The bag window does less while you loot, and its drag strip is gone
    when you switch it off.
  - A menu is dressed once when it opens.

- **Census and Ledger**
  - Friends who are offline and people who sent you mail no longer count as
    seen.
  - "Was in Night Watch" keeps the time they were last seen in it.
  - The charts count once at a time, finish on a big book, and stop when
    you close the window. Tags past the eleventh share an "Other tags" row.
  - "Eyes Everywhere" asks for 125,000 characters. At 150,000 it was the
    book's own size limit, which a login trims below.
  - A tag name can be 20 letters, accents included.
  - Chat lines start with "Ledger:", and counts from 1,000 have commas.

- **At launch,** one chat line says the beta's records were cleared.

- **The download is about 1.3 MB smaller.** Fonts and art nothing used are
  gone, and the first-login window's pictures are compressed.

## 0.1.0-beta.28

- **The beta's records go when the game launches.** BeebMod files what it
  keeps about people, enemies and your characters under the realm's name.
  The first time you log in to a realm without "Beta" in its name, it drops
  everything filed under a beta realm: the characters seen, your notes and
  tags on them, every kill, both journals' ranks and commendations, and each
  beta character's XP, reputation, gold, clock, PvP and pickpocket records.
  Your settings stay, and so do the tags you created. Nothing changes while
  you play on the beta.

- **Item tooltips have a new layout**, and so do the Equipped tooltips that
  open beside them to compare. The item's icon sits beside its name, with
  its type, slot and item level under it. Something you don't wear says
  what kind of thing it is there instead, such as Consumable · Bandage or
  Trade Goods. How it binds is a small outlined
  tag (BoE, BoP, BoU or Soulbound), with the level it needs beside it.
  Under headings: a weapon's damage as three tiles (per second, a hit,
  speed), or a piece of armour's armour; its stats; and its effects, under
  Equip, Use, Chance on hit or Enchant, in the game's green. A wand's tile
  names its school, as Fire, a hit. A set's bonuses stay with the set's
  name and pieces. Flavour text is in italics. A potion, bandage, food or
  drink shows what it does at the right of its name: a bandage's 66
  healing over 6 sec as 11.0 HPS, a drink as MPS, a healing potion's 140
  to 180 as 160 HEALING. At the foot, on one line: a short bar of how worn
  it is with its durability beside it, and the sell price in coins; who
  made it under them. On an Equipped tooltip, what swapping would change
  sits under an "If replaced" heading of its own. The tooltip a chat link
  opens, and the Equipped tooltip beside it, have the same layout. A
  recipe, an item with a gem socket and a few other shapes keep the game's
  lines, restyled where they are.

- **Spell and buff tooltips have the item tooltips' layout.** The spell's
  icon sits beside its name, with its rank and range under it. At the right
  of the name is its DPS or HPS, in red or green; at the right of the rank,
  what it does for each point it costs, such as 1.72 PER MANA, in the
  resource's colour: blue for mana, yellow for energy, red for rage. Both
  are plain and right-aligned. Under them, the facts sit in a row of cells
  with thin lines between them: what it does on average, what it costs and
  how long it takes, such as 51.5 healing | 30 mana | 1.5 sec cast. The
  numbers are brighter than the words, a cost you can't pay is red, and
  cells that don't fit wrap to a second row. What the spell needs, such as
  a form or a weapon, comes after.
  - DPS goes by what runs out first. A caster can cast again as soon as a
    cast ends, until the mana runs out, so a mana spell's DPS and HPS are
    per second of casting, an instant counting as the 1.5 sec global
    cooldown. A spell that works over time has them over the time it
    lasts: Shadow Word: Pain's 30 damage over 18 sec is 1.7 DPS. A
    channelled spell counts the seconds it channels.
  - A rogue runs out of energy after two Sinister Strikes, so an energy
    ability's DPS is its damage per energy times the energy you get back a
    second, about 10. That is what it does over a whole fight: Backstab's
    95.5 damage for 60 energy is 15.9 DPS, Sinister Strike's 46.5 for 45 is
    10.3. Beside the rank is its damage per energy, as 1.03 per energy.
  - A rage ability's DPS is per second of the global cooldown, as a
    caster's is. One that lands on your next swing, such as Heroic Strike
    or Maul, takes the place of a swing you would have made anyway, so it
    counts only what it adds, as +11 damage, over the time of your swing.
    Beside the rank is its damage per rage.
  - The amount is read from the spell's description. A warrior's or
    rogue's attack that adds to your weapon counts your weapon's damage
    too, as 46.5 damage with your weapon. A spell with no amount, such as
    Power Word: Fortitude, has no figures.
  - The description is left out when it says no more than the line: one
    sentence with the amount, and after it at most how long. One that says
    more, or reaches more than one target, stays, a little smaller and
    quieter.
  - The numbers are the tooltip's own, so they leave out any bonus from
    your gear that the game leaves out of the tooltip.

  A buff or debuff has its type under its name, and what it does and the
  time it has left in the same cells, as 47 absorb | 25 sec remaining. One
  that works over time, such as Renew, shows its HPS or DPS at the right.
  Where the game names a debuff's type, such as Magic or Curse, the left
  edge is that type's colour. A linked spell gets the same
  layout, and so does a macro on your action bars that casts a spell. On
  an item tooltip, a weapon's DPS tile is faintly red, and a number too wide
  for its tile is set smaller.

- **Player nameplates show the guild.** On a friendly player's, it sits
  under the name in guild green, as <Codex>, on the same small line that
  shows a pet's owner. On an enemy player's, it sits under the health bar
  in the same green, and steps aside while they cast.

- **Tooltips are easier to read.** Unit and item tooltips are 94% opaque,
  where the panels are 76%, so the world no longer shows through the words.

- **Unit tooltips have a new layout.** Under the name and level, what a
  unit is and what state it is in are small tags, two or three on most
  tooltips. A player's class is the game's own class icon before their
  name, and their race is a grey tag in a word or two, as Skyborne; anything
  else has its type and family as grey tags. A player's tooltip has a faint
  crest of their side behind its right half, in Alliance blue or Horde red. Only the states
  you act on have a colour: PvP is red and Skinnable is tan. Under the tags
  is a player's guild or an NPC's job in guild green, as <Codex> or
  <Banker>, and anything else the game says, such as a reputation faction,
  is small print.
  Dead and Tapped are grey. Elite, Rare and Boss are a tag before the
  level, and elites and rares keep their gold and silver borders. Under
  the tags is one row for each thing worth knowing, each with a small
  picture: a quest objective and its count, your kills of an enemy and how
  far it is to its next mastery, and your note, tags, rating, groups and
  duels. The note sits inside the tooltip now, two lines at most. Something
  alive you can attack has its health as a thin line along the bottom.

- **The resource display shows whether your target is in reach.** A
  crosshair to the left of its bars lights while your main attack reaches
  your target, and is grey and faint while it doesn't or you have no
  target. A hunter's main attack is Auto Shot, so the crosshair also goes
  dark when the target is too close to shoot. A warrior's is Heroic Strike
  and a rogue's Sinister Strike, so theirs lights in melee. A caster's is
  their usual spell, such as Frostbolt or Shadow Bolt. Targeting a friend,
  a healer's is their heal.

- **Target frames fade by your class's reach.** The target, focus and boss
  frames used to fade past 28 yards for every class, and never in a fight.
  Now they fade when none of your class's skills reaches the unit, in a
  fight too. A hunter's target stays clear as far as Auto Shot reaches, and
  in melee for Raptor Strike. A warrior's stays clear in melee, and as far
  as Throw or Charge reaches.

- **The Expedition's tooltip lists the enemies you killed last.** Hover the
  Expedition's line in the dock. Under Last killed are the last three
  different enemies you killed, newest first, each with its kills and the
  next mastery. The list follows you from zone to zone. It used to show the
  three masteries you were closest to.

## 0.1.0-beta.27

- **The Expedition and Ledger windows have a new header.** The journal's
  name and tabs share the top row. Under it, your rank has a strip of its
  own: the badge, the bar to the next rank with your points, and three
  numbers. The Expedition shows kills, unique kills and points; the Ledger
  shows characters, characters seen today and points. The keeper's face and
  line are gone from the header, and he still speaks when you reach a rank.
  Each page has 28 pixels more room.

- **Panels show more of the world under them.** The dock, tooltips, bag
  window, unit frames, chat and the other panels are 76% opaque by default,
  down from 88%. A Background colour you picked on the General page keeps
  its own opacity.

- **The stats on the Character page sit closer together.** Lines are 15
  pixels apart instead of 23, and section headings 26 instead of 40, so
  more stats fit before the list scrolls. The text stays the same size.

- **The first line of a description is no longer cut off.** On the
  Reputation and Skills pages, the description beside the list lost the top
  half of its first line.

- **The minimap stays square when you turn Rotate Minimap on or off.**
  Before, it went round until the next zone change or zoom.

- **The minimap's corner icons fit their corners after the October 15
  patch.** The patch drew the tracking eye, the calendar and the mail
  envelope larger. BeebMod shrinks each to the size of the other corner
  icons, and the envelope stays in its corner when mail comes.

- **The day and night dial keeps its size at any minimap Size.** After the
  patch it was drawn too large or too small when the minimap's Size in Edit
  Mode was not 100%.

- **The backpack's slot order and the gamepad bag row are the game's own
  again.** The October 15 patch fixed both, so BeebMod no longer changes
  them.

## 0.1.0-beta.26

- **Combo points sit under the resource display again.** The game's
  October 8 patch added its own round combo points under the power bar, and
  BeebMod's row hung below them. The game's are hidden while the Resource
  display is on, and BeebMod's row is back under the bars.

- **The combined backpack looks as it did before the patch.** The patch
  left a gamepad bag button in the window's top right corner, over the end
  of the search box and the sort button. It also reversed the slot order, so
  the backpack started at the bottom right. The button is hidden when you
  play with a mouse, and the backpack's first slot is back at the top left.

- **The character window keeps its look after the patch.** The stone behind
  the stats and a new strip of rock over the model are hidden again. Your
  level beside your name is plain text again and no longer shows through
  other windows. A pet's level goes beside the name too, and the model's
  zoom and turn buttons are back at the top of the model.

- **The quest list says what kind of quest it is.** Elite, dungeon, PvP and
  raid quests show "(Elite)", "(Dungeon)", "(PvP)" or "(Raid)" after the
  title, as the game's own quest tracker now does. The quest's tooltip says
  it too.

## 0.1.0-beta.25

- **The Size on General is kept after a reload.** Since beta.24 the dock
  and its tooltips went back to 100% at every login, while the unit frames
  and buffs kept your Size.

- **A note written on a card keeps that player's name.** After you wrote on
  someone from the right-click menu, a note written on another player's card
  in Find people took the first player's name, class and guild.

- **Switching the Ledger off closes its window.** It stayed open, and its
  cards could still write notes and tags.

- **Turning the Dock back on keeps the journals' lines off** if you
  switched them off while the Dock was off.

- **The Ledger counts the census after it tidies.** A login counted the
  characters the census was about to drop for age or size, and a
  commendation reached that way was never said. A commendation or rank
  earned just before a loading screen is now said after it.

- **Notices light up the journals' lines again,** for the moment they show.

- **In the settings search,** Escape lets go of the keyboard when the box is
  empty, and words such as "off" no longer list every feature.

- **The gold and Pick Pocket tooltips update** when you right-click to
  reset them.

- **Chat lines and /bt help say Ledger,** not Census: "Ledger: auto-purge
  after 90 days".

- **Less work in a fight and in a city.** A kill no longer counts the whole
  Expedition journal twice. Threat changes repaint only the threat on unit
  frames and nameplates. Friendly NPCs are not watched as possible kills,
  and their nameplates read an NPC's title once. A name typed in Find people
  is not searched again every time someone walks past. The damage meter,
  the quest list and the Expedition's hidden model do less while nothing
  changes.

## 0.1.0-beta.24

- **Tag a player and write a note from the right-click menu.** Right-click
  a player's frame, or their name in chat or in a list, and point at
  **Ledger** at the foot of the menu. Tick a tag, rate them, or choose
  **Write a note**, which opens the note box under the frame. A click on
  **Ledger** itself opens the note box too, with every tag in it. When you have
  a note or tags on someone, their Ledger entry shows a mark, and so does
  the top right of the target frame. In this client, right-clicking a
  character in the world opens no menu, so use their frame or their name.

- **The dock's target row is gone.** The right-click menu replaces it. Your
  notes and tags still show on the player's tooltip.

- **Your level comes first in the dock.** Experience is a row of its own,
  taller than the others, with a larger shield, the time to your next level,
  a thicker bar and how much XP is left. PvP, Reputation and the journals'
  lines are slim lines under it, each with a thin bar in its own colour.

- **Shift-drag the dock by any of its lines.** The header, the meters, the
  readouts and the quest list's zone headings all move it with Shift held.
  Without the target row, there was little left to grab.

- **The Testing page is gone.** Its reports and records are for working on
  BeebMod, and the download leaves them out. Type /bt demo to fill every
  feature with made-up data, as its switch did.

- **Jorach sounds like himself.** His line for each Ledger rank is in his
  own voice, from Ravenholdt Manor and the Hall of Shadows: "Welcome,
  welcome, welcome!", "You have my ear", "We operate where others cannot".

- **Hemet sounds like himself.** His line for each Expedition rank is in
  the voice of his camp in Stranglethorn: "Jolly nice to make your
  acquaintance!", "old chap", the campfire, Barnil's mead and King
  Bangalash.

- **The dock's tooltips list things alike.** Under each heading, such as
  Honorable kills or Closest commendations, the rows step in a little and
  use the smaller type of Experience's Recommended content.

- **The cog stays in the dock's header.** After you flicked a switch in the
  settings, the next change of target hid it until you reloaded.

- **The Ledger has ranks and commendations,** as the Expedition does. Every
  100 characters you record is worth 1 point, a note 2 and a tag 1. There
  are 32 commendations, for characters recorded (up to 150,000), notes,
  tags, people you grouped with and duels won. The points set your rank,
  from Fledgling to Eye of Ravenholdt, with the Expedition's thresholds.
  Your characters on one realm share the rank. Commendations you had
  already earned are marked as earned, with no date.

- **The journals look alike.** The Expedition's window is 760 by 640, down
  from 1180 by 746, and the same size as the Ledger's. Over the tabs is the
  keeper's face, Hemet's or Jorach's, with a line from him for your rank.
  Your rank is at the top right; click it for the commendations. On every
  tab a list on the left picks what the page shows: the Field Journal's
  types or zones, the Ledger's charts, and who Find people shows. The
  Expedition's cards are three across, and its list drops the Family and
  Zone columns. The Commendations page is the same in both: the ten ranks
  across the top, the groups on the left, the commendations two across.

- **The Ledger has a line in the dock,** with your rank's badge, your rank
  and your points. Click it to open the Ledger. The chart button in the
  dock's header is gone.

- **Toasts are for new ranks.** A new rank's toast has a line from the
  journal's keeper under it. A commendation or a mastery shows on the
  journal's line in the dock for a few seconds instead, with no sound, and
  a click on the line opens it. With the line off, a small bar at the top
  of the screen shows it. Several at once are one notice, such as "3
  commendations +35". A unique kill raises the points on the line; the
  switch for a toast on every unique kill is gone.

- **The Ledger's ranks have badges,** drawn like the Expedition's, with
  ravens, keys and daggers in place of antlers and tusks. The top two
  ranks of both journals have a cut stone where a six-sided one was.

- **Switching the Dock off and on keeps the journals' lines.** The
  Expedition's line stayed hidden until you reloaded.

- **Search the settings.** The settings window has a search box in its title
  bar. Type a word, such as pets or gold, and BeebMod lists every part with
  that word in its name or its line, under its feature's name. Each has its
  switch, the same one as on its page. Press Escape, click the cross, or click
  a page on the rail to go back.

- **A simpler settings window.** BeebMod asks whether you want each part,
  not how each part should look. The rail lists General, then five features
  under two headings. Interface holds the Dock,
  Unit frames and Game frames. Journals holds the Ravenholdt Ledger and
  Nesingwary's Expedition. Each feature has one page, with its switch at the
  top and a switch for each part under it. The sub-tabs are gone: about 180
  controls on 26 pages became 58 on 6.

- **The Census is part of the Ledger.** Recording everyone you see is a
  switch on the Ledger's page. The Ledger's window has two tabs: Charts, and
  Find people, which used to sit under the Ledger's settings. If the Census
  was off, recording stays off.

- **Interface is called Game frames.**

- **The dock's order is on the Dock's page.** Drag a row there to move it in
  the dock. Experience, PvP and Reputation each move on their own now. The
  Expedition's line and the Ledger's are rows there too, with a switch
  each.

- **One Size, and one way to move things.** General has one Size for the
  dock, the unit frames, the buffs and the tooltips, taken from the dock's
  old size. Its Positions button puts the dock, the unit frames, the bag
  windows and the character sheet back where they start. Shift-drag moves
  the dock, as it does the unit frames, and the dock's lock switch is gone.

- **Most finer options are gone.** Each part does what its switch said by
  default. The quest tracker sorts by level under zone headings. Chat uses
  the game's own text size and timestamps. Every micro menu button shows.
  Tooltips sit in the corner. Every heal and damage over time has its lane,
  in the class's order. The game's XP, reputation and bag bars stay hidden
  while BeebMod's show. Saved answers to these are taken out of the saved
  file once.

- **Resets on a right-click.** Right-click the gold cell for a new session,
  or the Pick Pocket cell to clear its record. Right-click the XP line for a
  new session, as before.

- **New lines on each feature.** Each feature has a new line on its card and
  its page. The two journals' lines are in their keepers' voices: Lord
  Jorach Ravenholdt in the Alterac Mountains, and Hemet Nesingwary in
  Stranglethorn.

- **The first login shows five cards,** under the rail's two headings.

- **Guards in capitals show their directions picture.** Ironforge Guards in
  Ironforge showed none. BeebMod now knows a capital by the zone's name as
  well as its map, and reads a guard's name off its tooltip when the
  nameplate keeps it hidden.

- **Pictures on friendly NPCs, helped by the game.** BeebMod also asks the
  game for the cursor it shows over an NPC, which it takes from what the
  NPC does, so an NPC whose title says nothing BeebMod knows still gets a
  picture if it sells or trains. Repair, flight, inn and stable cursors say
  the role outright. A buy or trainer
  cursor says the family, and the NPC's title or name picks which: a
  banker, an auctioneer, a weapon merchant who repairs, a class trainer.
  Once you talk to an NPC, the game says exactly what it is, and BeebMod
  keeps that for every NPC of that kind. The pictures are 24 pixels, larger
  than the name, and a role the minimap's tracking menu lists wears the
  menu's own picture. Battlemasters have one now too.

- **Trainers show their profession's or class's icon.** An alchemy trainer
  shows the alchemy icon, and a mage trainer the mage icon, cut round to sit
  beside the other pictures. BeebMod reads the profession or class from the
  trainer's title, such as "Alchemy Trainer", "Expert Blacksmith" or "Mage
  Trainer". A trainer whose title names neither, such as a weapon master,
  keeps the tracking menu's picture. A trainer BeebMod learned about
  earlier gets its icon the next time you see it.

- **The note box lights up while you type in it.** It gets a lighter
  background and a border in your accent colour while it has the cursor.
  The border used to light for a moment and go dark again as the panel
  settled, so there was no sign the box was ready.

- **A full note says "Full".** A note holds 140 characters. At the limit,
  typing did nothing, and a small grey "0 left" was the only sign. The box
  now says "Full" in amber whenever the note is at the limit.

- **No inn picture on an assistant innkeeper.** The game doesn't let you
  talk to one. Its title still shows under its name.

- **An NPC's title shows under its name.** A friendly NPC's nameplate has
  its title on a smaller grey line under the name, such as "<Priest
  Trainer>" or "<Innkeeper>", written as the game writes it.

- **Friendly players' nameplates show their level.** It stands before the
  name, a size smaller, coloured by how far it is from yours, as on the unit
  frames. NPCs and pets have none.

- **A pet's nameplate says whose it is.** Under another player's pet or
  minion, a smaller line reads "<Luigi's pet>" or "<Luigi's minion>", taken
  from the pet's tooltip. Your own pet has no such line.

- **Friendly totems have no nameplate name.** With pets and minions
  switched on, the game may give every shaman's totems a plate. BeebMod
  leaves those blank.

- **No NPC cursor lookups in a fight.** It is not known whether the game
  blocks that lookup in combat, and a blocked one shows "Interface action
  failed because of an AddOn". An NPC first seen during a fight gets its
  picture from its title or name, and the cursor is checked after the
  fight.

- **Bigger names on friendly players' nameplates.** A player's name is 13
  pixels now, and the level before it 12. NPCs keep their smaller names.

- **The Ledger is the Ravenholdt Ledger.** It takes the name of Lord
  Jorach Ravenholdt's house of spies, neutral to both factions, as the
  Expedition takes Nesingwary's. Its colour is violet. The rail, the dock
  and the commands still say "Ledger".

## 0.1.0-beta.23

- **An NPC's title is back on its tooltip.** An innkeeper's tooltip said
  "Humanoid", with "Innkeeper" on a line of its own: this client writes an
  NPC's title without the angle brackets BeebMod looked for. The title
  shows as "<Innkeeper>" in place of the creature type again.

- **Weapon enchants show in the buff tray again.** A shaman's Rockbiter, a
  rogue's poison or a sharpening stone never reached the tray: BeebMod
  asked for them the old way, which this client doesn't use. They show now,
  with the enchant's own icon and its time left.

- **Friendly nameplates show just the name.** A friendly player's name is in
  their class colour. An NPC's is a size smaller, in a lighter face and a
  softer green, so players stand out and NPCs stay readable. There is no
  bar, level or figure, so friends stand apart from enemies and add little
  to the screen. An NPC who sells, repairs, trains, flies you, keeps an inn,
  a bank, an auction house or a stable, or gives directions as a guard in a
  capital, has the game's own picture for it before the name. BeebMod reads
  this from the subtitle under the NPC's name, as the English game writes
  it. Your target's name is underlined in white. A switch on the Nameplates
  page turns them off. In dungeons the game keeps friendly nameplates for
  itself, so they stay the game's there.

- **Nameplates for pets and minions.** A new switch on the Nameplates page,
  on by default, turns on the game's own setting for friendly players' pets
  and minions, and puts back what you had when you turn it off. Their names
  show in the NPC style.

- **Zones and dungeons for your level in the XP tooltip.** Hovering the XP
  line shows a Recommended content section: up to 3 questing zones and up to
  3 dungeons whose level range includes yours, each kind under its own small
  heading, set in a step with a line between, for your side, with the range
  beside each. The first of each is the one whose middle level is nearest
  yours. Each name is coloured by where your level sits in its range, in the
  quest colours: a dungeon orange, then yellow, then green through each
  third, so The Hall of Thanes (13-18) is orange at 13-14, yellow at 15-16
  and green at 17-18; a zone yellow for the first half and green for the
  second. The next dungeon, still above you, is coloured as a quest of its
  lowest level would be. A range's top level counts as done, so at level 10
  it lists the 10-20 zones, not the starting ones. With no dungeon in range
  yet, it names the next one if it starts within 5 levels. Zone ranges come
  from the game where it gives them, as its world map shows them, and from
  Classic's published ranges where it doesn't. The dungeons cover the 20
  Classic dungeons, Scarlet Monastery wing by wing, and the 9 new ones in
  WoW: Forever. It doesn't say yet which still have quests for you.

- **A shorter XP tooltip.** The XP left, the time to level, this session
  and XP per hour are gone from it. The dock's line already says how long
  the level will take.

- **Spell icons on cast bars, and a red rim on casts to stop.** The target,
  focus and boss frames and enemy nameplates show the spell's icon at the
  left of the cast bar, with its name after it. A cast the game marks as
  important, one that is lethal if not interrupted, gets a red rim round its
  bar. The game decides which casts those are; BeebMod keeps no list.

- **Plainer words.** Hints, labels and notes across BeebMod are shorter and
  use the words players use. The XP tooltip's right-click says "reset
  session". Click hints drop "the", as in "Click: open journal". The quest
  tracker's hints are "open in quest log", "hide objectives" (or "show
  objectives") and "untrack". The Performance tooltip explains itself in one
  short line, and "Mouseover cast" uses the game's own name for that
  setting.

- **Heal lanes blink in their last 3 seconds.** They started at 5; damage
  over time lanes already started at 3. A blink that lasts longer is easier
  to ignore. The two blink switches also say which bars they are for: heal
  over time on the Unit frames page, damage over time on the Nameplates
  page.

- **Bigger spell icons on damage over time lanes.** Each lane's icon is 4
  pixels taller than its bar now, 13 pixels on a nameplate and 14 on the
  focus and boss frames. The bars keep their height, centred in the lane
  beside the icon.

- **Shields are an ice-blue honeycomb.** A shield on a unit frame was a
  white wash after the health and read as more healing. It is drawn as a
  honeycomb now, ice blue with dark lines along it, in a one-pixel rim, so
  it shows on a white bar and on the empty part alike. While the shield fits
  in the health missing, it sits straight after the health and any heal
  coming in. When it is bigger than that, it shows whole instead, from the
  right end of the bar back over the health: a shield worth a third of your
  health covers the last third of the bar, even at full health. Short bars
  (raid cells, tanks, focus, bosses, pets and nameplates) use a finer
  honeycomb, so a shield there still shows several cells. Heals are also
  measured against the full width of the health bar; they were drawn a
  little short. The made-up people on the Testing page have shields, so you
  can see both ways a shield is drawn.

- **Debuff patterns at half size on raid cells.** Sparks, smoke, bubbles,
  spores and drips tell one debuff type from another. On a raid cell they
  sit in a band 18 pixels tall, which held only part of one bubble or drip,
  so every type looked like a plain wash. Raid and tank cells use patterns
  at half size now; party cells keep the full size.

- **Level colours follow Classic's rule everywhere.** Unit frames,
  nameplates and tooltips took a level's colour from the game, which on this
  client uses the modern rule, so an enemy four levels below you was yellow.
  Now they use the quest tracker's rule: yellow within two levels of yours,
  green below that within the game's green range, grey past that. At level
  9, a level 5 enemy is green.

- **No more "Interface action failed because of an AddOn" in fights.** Unit
  frames checked how far away their unit was, and the game blocks that check
  in a fight. They check only out of a fight now. Nothing you see changes,
  because the check never gave an answer in a fight.

## 0.1.0-beta.22

- **Enemy nameplates in BeebMod's style.** A new Nameplates module, under
  Unit frames. An enemy's plate has its level in a tab at the left, and its
  name and how much health it has left inside the bar. A ring shows when it
  is attacking you, a white outline marks your target, and gold or silver
  brackets mark an elite or a rare. Its casts show under the plate, and your
  damage over time shows above it in lanes as wide as the plate, on every
  enemy you have it on. While you have a target the other plates fade a
  little; a switch on the Nameplates page turns that off. Friendly plates
  stay as the game draws them.

- **An enemy's abilities are in view on its page.** They were a section of
  the lore and scrolled away with it. They have a panel of their own now,
  under the mastery ladder, and the lore starts under that. An enemy with
  no abilities has no panel.

- **A shorter target frame, its health as tall as yours.** The target
  frame is 200 wide instead of 220, and 7 taller, so its health bar is the
  same height as yours while its power bar keeps room for its figure. A
  cast covers the power bar, the same height. The target's target and
  your focus stay beside it, level with it.

- **Your target's damage over time is on its nameplate, not over your own
  bars.** Every enemy's plate shows your damage over time, your target's
  included, so the lanes over the personal resource display are gone. With
  the Nameplates module off, they show over the target frame again. The
  spells, their order and the blink are set on the Nameplates page now.

- **Damage over time lanes show the spell, and close up.** Each lane has
  the spell's picture at its left, and the lanes are taller to hold it.
  Only the spells that are up show, stacked in the order you set with no
  gaps between them; a spell that is not up no longer leaves an empty lane.
  A damage lane starts to blink in its last 3 seconds instead of 5; a
  heal's lane still starts at 5.

- **A smaller, quicker journal for a long career.** In a simulated level 60
  career of 44,000 kills, the Expedition's map pins took 1.9 MB of the
  saved file and 4.3 MB of memory. Each enemy's pins are one short string
  now, which brings the Expedition's share of the file to about 0.8 MB and
  its memory to 1.4 MB. A kill of an enemy already in the journal no longer
  counts the whole journal again for the commendations, so a kill takes a
  tenth of the time and no longer makes the game pause now and then. Older
  pins are packed the first time the journal loads.

- **Old Testing page records clear themselves.** A record is kept for a
  day, long enough to be read after the /reload that saves it, and dropped
  at the next load after that. They were 0.8 MB of a 3 MB saved file.

- **A pin for every kill on an enemy's map, all one size.** A kill close
  to one already marked was taken for the same camp and got no pin of its
  own, so eight kills could show three pins. Each kill gets its own pin
  now, for the last 100 kills of each enemy. The pins no longer shrink as
  there are more of them, and the first kill's is no longer larger. Kills
  already merged into one pin stay merged.

- **An enemy that comes as a man and as a woman can be shown as either.**
  Its card and its page in the Expedition wear a pair of marks, male and
  female. The lit one is the look shown. Click the other to see that one
  on the card, in the list and on the page, and the choice is kept. The
  game draws one of an enemy's looks at random each time, so BeebMod learns
  them from every portrait it draws, and asks for the other one in the
  background, out of combat, every few seconds. Enemies already in your
  journal get their marks without new kills; an enemy that only ever comes
  one way gets none.

- **No round band on the square minimap.** Where a quest area runs past
  the edge of the minimap, the game draws a hatched band along that edge.
  It drew it on a circle, the edge of the round minimap, so a ring ran
  through the middle of the square one. The band is gone; the quest areas
  themselves still reach the minimap's edges.

## 0.1.0-beta.21

- **The game's experience and reputation bars stay hidden when you unwatch
  a faction.** Unticking "Show as Experience Bar" left two empty bars
  across the top of the screen. BeebMod hid the bars' holders, and the
  game needs those to fade before it moves experience into the place the
  faction had. BeebMod now hides the bars inside and leaves the holders
  to the game.

- **Pet frames show the pet's power.** A thin bar along the bottom of each
  pet frame shows its mana, focus or other power. The frames are no
  taller, so the party column keeps its spacing.

- **An enemy's tooltip is drawn again when it should be.** The fix in
  beta.19 for lines such as "0/8 Large Candle" never worked. To redraw a
  tooltip, BeebMod asked the game which enemy it was for, and the game had
  forgotten once BeebMod restyled it. BeebMod now remembers the enemy
  itself. A note or a tag written while a tooltip is up, and a change to a
  tooltip setting, now show on it straight away too.

## 0.1.0-beta.20

- **Long quest lines wrap in the dock.** A quest title or objective too long
  for one line goes on to a second and a third, and the lines below move
  down to make room. A crossed-off objective stays on one line and ends in
  "...", and its line through now stops at the edge of the dock.

## 0.1.0-beta.19

- **The census window says where its characters come from.** A line under
  the title reads "Note: Only counts characters you've personally seen."
  The count is everyone you've come across, not the realm's population.

- **No count above the census bars.** "29,412 of 29,412 characters" said
  what the Characters tile already says. The bars start where it was. A
  filter's chip now sits on its own line above the bars, which move down
  to make room while a filter is on.

- **The gender bar splits male and female.** It was drawn as a share of
  every character, and most have no gender on file yet, so the bar was
  nearly empty while its words said 41% and 59%. It now splits only the
  characters whose gender is known, as the words do.

- **Quest items show on an enemy's tooltip.** An enemy that drops an item
  for a quest sometimes had no line such as "2/10 Fine Moonstalker Pelt".
  The game writes that line once it has loaded the item's name, and then
  draws the tooltip again. BeebMod's restyled tooltip made the game forget
  which tooltip to draw again. BeebMod now redraws it when the item's name
  arrives. Kill quests were never affected.

- **The damage meter's clock no longer covers "DPS".** The game keeps the
  width of the meter's type label secret, so the clock sat 8 pixels in.
  BeebMod now measures the label's words itself and puts the clock after
  them.

## 0.1.0-beta.18

- **An enemy's page lists its abilities again.** The list now comes from
  the VMaNGOS database, which knows the spells of 3,428 enemies, such as
  Banshee Curse for a Writhing Highborne. The game gives each spell's name
  and picture, and a spell Forever doesn't have is left out. The abilities
  are a row of icons; point at one to see the game's tooltip for it, as in
  your spellbook. Most dungeon
  and raid bosses aren't in the database's lists, so their pages have no
  abilities.

## 0.1.0-beta.17

- **One census for the realm.** Each ruleset has one realm, and BeebMod now
  keeps one book for it with no realm in any character's key. From the
  evening of September 30 the game handed back a player's surname where
  their realm goes, and 1,163 characters were filed under a realm named
  after their own surname ("Scotty Forever@Forever"). A version that
  read the realm's other spelling, ClassicBetaPvE, as a second realm split
  the book further. At the next login every character filed under a realm
  joins the rest, and two rows for one character become one.

- **Guild names in chat have one pair of brackets.** A recruiter's
  "<<True Freedom>>" reads as a green <True Freedom>.

- **The PvP line shows without opening the PvP tab first.** BeebMod asks the
  tab to write your rank and reads it from there.

- **An enemy's page no longer lists abilities.** The game hides an
  enemy's spells from addons, so the list stayed empty. In a fight with
  a Writhing Highborne, the game reported 8 enemy casts and hid the spell
  in every one.

- **The Ledger keeps duel scores.** Each duel you win or lose against a
  player counts on their row. Their tooltip and their card in the Ledger
  say "Won 3 of 4 duels · last 2 days ago". A switch on the Ledger's page
  turns it off.

- **One book for both factions.** A realm's Alliance and Horde books
  become one at the next login, the Ledger's with them. Each character
  keeps their own faction: from the character when you see them, from
  their race for the characters already in the book, and otherwise from
  the book they were in. The window's title names the realm alone.

- **A new census window.** Four tiles across the top show the realm at a
  glance: how many characters and how many were seen today, the Alliance
  and Horde split, the male and female split, and how many are at each
  level. Each tile is also its filter. Click Alliance, female or a level's
  column and every chart narrows to it; click it again to let it go. Each
  filter that is on shows as a chip beside the count, with an x to clear
  it. The charts are tabs, with Seen at the end of them. Pointing at a bar
  shows its count and share, and what a click on it does. The window is
  only as tall as its chart, and the line under the bars says "Half were
  last seen in the past 6 days".

- **The census tracks gender.** A character's gender is kept from when you
  first see them, so the gender tile fills in as you meet people.

- **Big numbers in the window's title have commas**: 26,210, not 26210.

- **Your own unit frame and your party's stay up.** After you switched a
  module or a feature, or dragged a tab, the next target change hid them.

- **The light and medium out-of-range fades hold.** A check four times a
  second set every faded frame back to the strong fade.

- **An interrupted cast flashes red for its moment** instead of going at
  once.

- **The Census, Ledger and Expedition pages show their feature's picture**
  at the top, as the Dock, Unit frames and Interface pages do. The Ledger's
  page scrolls by the picture's height, so its search keeps the room it
  had.

- **A feature's page shows its switch as it is.** Opening the window onto
  one said the feature was off while it was on. A page that is switched off
  no longer shows a scroll thumb.

- **With Tooltips off, the game's tooltip stays the game's.** BeebMod's
  background and border came back after each hover. The Tooltips page's
  preview now shows the guild in green after race and class, as the tooltip
  does.

- **With Bag window off, the game's quality glow stays on bag slots.** It
  went see-through after the next loot until a reload.

- **The Bags hover counts the same bags throughout.** The number of bags and
  their bars leave out soul, herb and reagent bags, as the free slots always
  did. Those bags have their own row.

- **The item level hover doesn't list the off hand as empty** when a
  two-hander fills it.

- **The mouse wheel zooms the camera over a quest list that fits.** It
  scrolls only a list too long for its space. A quest item's button no
  longer stays clickable and invisible after the tracker is switched off in
  a fight.

- **Menu bar pictures keep their size.** Each time the game gave a button a
  new picture, BeebMod cropped it again and it grew.

- **Typing [ in the Ledger's search no longer causes a Lua error.**

- **"My notes" and "you've noted" count only people you wrote on.** People
  you only grouped with are kept, and no longer listed there. A group made
  while the made-up data is on is no longer lost from your real Ledger.

- **The census leaves the book alone while it is off.** At login it still
  removed everyone it hadn't seen in 90 days, though while it is off it sees
  nobody. Names with
  accents, such as Zoë, now count as names. The guild roster is read when it
  arrives at login, not up to a minute later.

- **Switching census filters quickly no longer leaves "Counting..." over
  the chart.** Going back to a filter already counted, while another count
  ran, drew its chart under the dots.

- **Clicking a chart while the census counts no longer starts the count
  again.** A count made for an older filter is no longer drawn, and closing
  the census window stops its count.

- **Chat puts back only what it hid.** Switching off its side buttons showed
  a scrollbar and a jump-to-bottom that weren't showing before. Combat log
  lines are left as the game writes them.

- **Worldbreaker is for world bosses.** A raid boss counted for it. A
  character who earned it from a raid boss loses its 25 points.

- **New-enemy toasts show with commendation toasts off.** The commendations
  switch turned off both.

- **An enemy counted from its loot alone gets its name.** It went in the
  journal as a number. Its page says "Met in a raid" for a raid enemy, and
  "The game has no map of that place" where there is none.

- **"Played this session" carries through a /reload**, as the other session
  figures do.

- **The experience pace no longer jumps** after you switch Experience off and
  on, or when the game reports a level-up in two steps.

- **Two characters with one name on two realms keep separate PvP ranks.**

- **The damage meter keeps a past fight's label.** Switching a setting or
  the meter off wrote "Current" over it. A rate of 1,000 or more has commas.

- **/bt help names each command's module as its tab does.**

- **Wording.** Currency's description says what its hover shows: what you
  earned and spent. Reputation's no longer mentions a time to the next
  standing. The speed hover says "of running speed".

- **Less work while you play.**
  - Unit frames paint only what an event changed.
  - A target change no longer lays out the whole dock.
  - The Ledger's page no longer redraws every second in a city.
  - The journal searches, scrolls and loads faster with a large book.
  - Loading screens, equipping a gear set and the auction house cause
    fewer stutters.
  - Unit frames, the Expedition and the damage meter stop listening when
    they are switched off.

## 0.1.0-beta.16

- **An enemy's page lists the abilities you've seen it cast.** Each spell
  has its picture and how many times you saw it. BeebMod writes a spell
  down when an enemy you can see starts casting it, through its nameplate,
  your target or your focus. It doesn't look abilities up anywhere, so an
  enemy you have only fought in melee says "You haven't seen it cast a
  spell yet." The Testing page's Record button writes down how many casts
  were kept and how many the game kept secret.

- **A long note shows whole the first time you point at someone.** The
  first hover could cut it to one line ending in "...", and a second hover
  showed all of it.

- **A note holds 140 characters**, about five lines on the card over a
  tooltip. The note panel shows how many are left once 30 or fewer are. A
  note written before the limit keeps its length, and you can shorten it.

- **Saving a note with the Ledger's page closed skips redrawing its list.**
  The list waits until you open the page. Each save also times its steps,
  and the Testing page's Record button writes the last five into the saved
  file.

- **The Ledger remembers the people you grouped with.** A group counts once
  you've been together 5 minutes, or at once in a dungeon or a raid. Their
  tooltip and their card in the Ledger say "Grouped 3 times · last in The
  Deadmines, 2 days ago". A switch on the Ledger's page turns it off.

- **Guild names in chat are green.** A guild written in a line, such as
  <New Horizon>, is in the guild chat's green. The game's own <AFK> and
  <DND> are left as they are. Click the name to get /who g-"New Horizon"
  in the chat box, and press Enter to send it. The game doesn't let an
  addon send a /who itself. A switch on the Chat page turns it off.

- **Web addresses in chat are links.** Click one to open a box with the
  address in it, selected. Press Ctrl+C to copy it. This works for
  addresses that start with http or www, and for a name with an ending
  such as gofundme.com/f/... A switch on the Chat page turns it off.

- **Chat opens in a large window.** The expand mark, at the left of the
  marks in a chat window's corner, shows every line that window holds, and
  new ones as they arrive. Its links work as they do in chat. Shift and the
  wheel go to the top or the newest line, and Escape closes it. Its Select
  text button shows the same lines as plain words that you can select and
  copy with Ctrl+C.

- **The game's chat scrollbar stays hidden.** It came back each time you
  scrolled up, half outside the chat window, and went again when you
  pointed at it. While you are scrolled up, a mark in the window's
  bottom-right corner takes you to the newest line. It is an arrow down
  onto a line, and so is the newest-line mark at the top.

- **The Census's race chart says "Undead" and "Night Elf"**, where it
  showed the game's own words, "Scourge" and "NightElf".

- **A click on the dock's Reputation or PvP line opens that page** of the
  character window; a second click closes it. It does nothing in a fight,
  when the game will not let an addon open a window, and says so in chat.

- **A player's guild is green on their tooltip**, straight after race and
  class with no dot: "Dwarf Shaman <The Gnome Depot>", in the guild chat's
  green. The Ledger's card for a character shows it the same way.

- **A graph of the last two minutes in the frame rate and latency hover**:
  frame rate, home latency and world latency, a line each, each on its own
  scale, with a reading every two seconds, drawn again while the hover is
  open. The gauge, the house, the globe and their figures are in their
  line's colour, in the dock and in the hover, and a figure turns red only
  when it is bad (below 30 fps, or 250 ms and over). Amber is gone.

- **Frame rate and latency take two of the grid's three columns**, beside
  the last row's other cell when there is room, with a gauge before the
  frame rate: "45fps 39ms 93ms", each figure after its mark.

- **Tracker's badge is a single bird track**, three toes from a heel, in
  place of a trail of three paw prints that blurred at the dock's size.
- **The Expedition's toasts wear hunter icons**: a rifle for a mastery, the
  tracking eye for a new page in the journal, and a hunting horn for a
  commendation, in place of the creature type's icon.
- **The Testing page's Expedition preview reaches the Commendations page**:
  its badge, rank and row of ranks show the previewed rank.

- **The dock's Level, Reputation and PvP lines start with their titles**, as
  the Expedition's does: "Level · 46%", "Reputation · Darnassus" with the
  standing on the right, and "PvP · Sergeant" or "PvP · Civilian". The
  Expedition's line drops its "(2/10)" to match: "Expedition · Tracker".
  Each rank's number is on the line's hover.

- **The Level shield's rim changes every ten levels**, in the item quality
  colours: dark grey for 1-9, bright white for 10-19, green for 20-29, blue for 30-39,
  purple for 40-49, orange for 50-59, and at 60 gold with a crown, a double
  border and rivets.
- **The Testing page can preview the dock's shields.** A stepper each for
  Level, Reputation, PvP rank, PvP side and the Expedition steps through
  what that shield can be, from your own; Clear puts them all back.

- **The character sheet opens without an error.** The game now keeps some
  stats, such as defense, as secret numbers, and refused to work them out
  once BeebMod had changed how the stats list measures its lines. BeebMod
  leaves that list's workings alone now. The stats keep BeebMod's colours,
  sizes and resistance swatches, with the game's own spacing, and their
  sections no longer fold.

- **The Census no longer stalls the game.** A big book is counted a few
  milliseconds a frame. While a count you asked for runs, the charts are
  hidden and three dots pulse over "Counting 22,639 characters · 45%"; the
  charts appear when it is done. The recount every ten seconds while the
  window is open runs the same way, and swaps the charts when it is done.
  Counting is about twice as fast, because it reads only the six things a
  chart needs from each character. Switching between the Class, Race,
  Level and other charts reuses the same count. The Census and BeebMod
  windows count their characters from the list rather than reading each
  one, which also made opening the BeebMod window stall on a big book.
- **Your level on the dock's shield is easier to read**, in the game's own
  narrow figures at a larger size, so "60" fits, on a dark slate shield
  that no longer looks like the Expedition's leather badge.

## 0.1.0-beta.15

- **Frame rate and latency share one row of the dock's grid**, under the
  other readouts: "65 fps", then home latency after the house and world
  latency after the globe. Each figure still turns amber or red when it is
  worth noticing. They were three separate cells.

- **The PvP tab's rewards stay inside the character window.** "Next Rewards
  at Rank 1", the tabard and where to buy it now sit at the foot of the
  right-hand pane, with the rank's description above them. They hung below
  the window.
- **The game's reputation bar stays hidden when you watch a new faction.**
  The game fades a new bar in, and that brought the bar back while the
  Reputation line was showing.

- **Each line of the dock starts with a shield.** The Expedition's is your
  rank's badge. Level's is in Experience's colour with your level on it, and
  the line says how far through the level you are, such as "46%".
  Reputation's has a banner, in the colour of your standing. Only the shield
  is drawn, so it stays readable at that size.
- **A PvP line in the dock**, under the Level line, and on the Progress
  page with Level and Reputation. It shows your rank with the game's own insignia and your rank
  points, such as "0 / 750 pts", with a bar for how far through them you
  are. Before your first rank, its shield is your side's colour with two
  swords. Point at it for the next rank and your honorable kills today,
  yesterday and in all. The game shows rank points only in the PvP tab of
  your character window, so BeebMod reads them there each time the game
  writes them, and keeps them for each character. If the line is missing,
  open that tab once.

- **A commendation's toast opens that commendation.** Clicking it opens the
  Commendations page on the commendation's group, with every commendation
  shown, scrolled to it and outlined in gold. It opened the page as you
  last left it before.

## 0.1.0-beta.14

- **A target fades past 28 yards, whatever your class.** The target, focus
  and boss frames asked whether one of your spells would reach. A warrior's
  Throw and Charge refuse anything within 8 yards, so her target faded while
  she was hitting it. The frames now use the game's follow distance for
  everyone. Your party and raid still fade by the game's own range check.

## 0.1.0-beta.13

- **Each part of BeebMod is called inside by the name you see.** The
  Expedition, the Dock, tags and nine utilities had older names in the code
  and in your saved file. At your first login with this version, your
  switches, settings, tags, journal and commendations move to the new names;
  nothing is lost, and a second login changes nothing. After updating, quit
  and start the game again: several files moved, and `/reload` does not load
  new files.
- **`/bt tag [name] <tag>` puts a tag on someone or takes it off.** It was
  `/bt flag`, which still works.
- **A page opens by its title**: `/bt currency`, `/bt tooltips`,
  `/bt unitframes`, `/bt resourcedisplay`. The old short names, such as
  `/bt gold` and `/bt tips`, now search the Ledger instead.
- **The Commendations page's Points column says "Unique kills"**, where it
  still said "Kinds".
- **The top Expedition rank is Expedition Leader**, in place of Nesingwary's
  Equal. It still takes 3,600 points.
- **Each Expedition rank has a badge.** Greenhorn's is stitched leather with a
  paw print. Each rank after it adds something: iron, bronze, silver and then
  gold, spears, tusks, antlers and a ribbon, up to Expedition Leader's tiger
  stripes and jade. Your badge is large at the top of the Commendations page.
  Above the commendations, the ten ranks sit in a row: the ones you have
  reached are lit, yours glows gold, and the ones ahead are grey. Point at one
  to see the points it takes. The toast for a new rank shows its badge, and
  the Testing page has a button that shows it.

- **The Expedition is this character's alone.** The This character and All
  characters buttons are gone. The journal and the Commendations page show
  the character you are playing, and an enemy's page shows only your kills.
  Your other characters' journals are kept, and each shows when you play it.
- **A timed delivery shows its clock.** A quest that only asks you to carry
  something, such as Iverron's Antidote, counts as ready to hand in the moment
  you take it, and the tracker hid the clock of a ready quest. The clock now
  shows until the quest is handed in or fails. It is as large as the quest's
  title, in amber with a pocket watch before it and a band of the same colour
  behind it, and turns red in the last minute. The quest's tooltip counts
  down with it while it is open.
- **"Unique kills" in place of "kinds".** The Expedition's title reads "73
  kills (7 unique)", and the journal, the Commendations page, the toasts and
  the settings say "unique kill" where they said "kind of mob", and
  "enemy" where they said "mob". The Tooltips settings say "NPCs".
- **The Commendations page is redrawn.** A column down the left shows your
  rank and the points to the next, how many commendations you have earned of
  all there are, each group with its own count and bar, and where your points
  come from. Click a group to see it alone. The commendations are tiles three
  across; earned ones are lit, and say when they were earned and by which
  kill (for zone ones, in which zone). Kills from before this show only the
  date.
- **Your own unit frame shows the resting Zzz** while you are resting, as the
  game's player frame did.
- **The Field Journal's list is a table.** One row an enemy, with its face at
  the left, under column headings that stay put as you scroll: name, rank,
  type, family, level, zone, kills, mastery and points. Click a heading to
  sort by that column, and click it again to turn the order round.
- **An enemy's page can show where you killed it.** A Model · Map switch in the
  corner of the model's frame shows the map of the zone instead, with a dot
  for each place you killed it. The dots are round and see-through, and get
  smaller the more of them there are. The first kill's dot is larger. The
  mouse wheel zooms in on the map and a drag moves it; Reset view shows the
  whole zone again. Each kill's
  place is kept from now on, up to 25 places for an enemy; kills from before
  show only the first. An enemy met in a dungeon shows that dungeon's loading
  screen, because this client has no dungeon maps. The switch remembers your
  choice for the next enemy.
- **The reagent bag and the keyring are under the bag slots.** With the
  game's bag bar hidden, both were out of reach. Under the four bags, a
  reagent bag slot works like the others: drop a reagent bag on it, drag it
  off, click to open it. Under that, a click on the keyring opens it, and a
  key dropped on it goes in. Each shows where the game has one.
- **A bag you put on shows in its slot.** The slots looked in Classic's
  inventory slots, 20 to 23, and this client keeps bags in 31 to 34, so an
  equipped bag never showed. They now ask the game's own bag slots which
  inventory slot is theirs.
- **Every bag slot has a tooltip.** A bag shows the game's own tooltip for
  it, or its name. An empty slot says what it is and what to drop on it.
- **Pointing at a bag slot lights up that bag's slots** in the open bag
  windows, as the game's own bag bar does.
- **The bag slots are a row inside the backpack.** They sit across its
  bottom left, on the line with your money, instead of in a column beside
  the window.
- **Each part uses its own name inside BeebMod too.** Some were kept under
  older names, such as "gold" for Currency and "tips" for Tooltips. Your
  settings move to the new names when you log in. There is nothing to do.
  Typing `/bt` and a part's name opens its page, so `/bt currency` works
  where `/bt gold` did.

## 0.1.0-beta.12

- **One card for mobs that share a name.** The game can give two different
  mobs the same name and look: Zephras Isle's Enchanted Skyhopper is a
  Skyhopper to look at, on purpose. They made two cards called Skyhopper.
  A mob with the same name and creature type as one already in the journal
  now goes on that card, and its kills are added to it. Journals that
  already have two cards for one name are made into one when you log in,
  keeping the kills, the first kill and any mastery.
- **The reputation line has no time to the next standing.** Reputation comes
  in lumps, so the estimate ("11h 57m to Honored") said little. The line
  shows the faction and your standing, and the tooltip still says how much is
  left.
- **Your bag slots are beside the backpack.** With the game's bag bar hidden
  there was nowhere to put a bag on or swap one. Four slots now sit down the
  left of the backpack's window. Drag a bag onto one to put it on or swap it,
  drag one off to take it out, click one to open that bag, and point at one
  for its tooltip. A switch on the Bag window page turns them off.
- **The XP tooltip says what the time to level is waiting for.** Until it
  has 3 XP gains to go on, it says how many more it needs, where it used to
  show nothing.
- **The minimap is asked to redraw less often.** When the dock resizes the
  map, BeebMod steps the zoom in and out so the game draws it again. The
  map's size is now whole units, so a width a fraction off no longer counts
  as a new size, and the zoom step happens at most once a second. This is
  aimed at a minimap that turned black and stayed black, which hasn't been
  reproduced here.

## 0.1.0-beta.11

- **Skinning a corpse no longer counts as a kill.** Skinning opens the
  corpse's loot window, and the Expedition took any corpse you looted as
  yours, even one somebody else killed. The loot window right after a
  Skinning, Herb Gathering or Mining cast is not counted.
- **Timed quests show their clock in the quest tracker.** A line under the
  quest's title counts down, "4:32 left", and turns red in the last minute.
  The quest's tooltip shows it too.

## 0.1.0-beta.10

- **A tooltip's pill sits in its chip.** The Expedition's "RANK 1 / 10"
  started at the chip's left edge and ran into the title. Text in a tooltip
  no longer keeps the width it had in the tooltip shown before.
- **Time to level comes from how fast you level while you play.** It used to
  be the XP gained since login over the time since login, so time spent
  installing, setting up or standing in town counted as levelling. After a
  few kills it could say 81 hours. Now only the time between one XP gain and
  the next counts, and a gap longer than 5 minutes counts as 5. BeebMod keeps
  your last hour of play for each character, so the estimate is there as
  soon as you log in.
- **Right-click the XP line to start again.** It clears the pace and the
  session, as the Reset button on the Progress page does.
- **Pick Pocket's best find shows the item's name.** It read "item 5364".
  The name now comes the same way the price does, and an item the game
  hasn't loaded yet is loaded and named a moment later. The average item
  level's worst piece and the tooltips' item colours read items the same way.
- **A mastery toast shows the mob's whole name.** The heading says the
  mastery and the kills, "Bronze mastery · 10 kills", and the line under it
  is the mob's name alone. A name too long for the line is drawn smaller,
  and one still too long goes onto a second line instead of being cut off.

## 0.1.0-beta.9

- **Unit frames have no dark border.** The health and power bars reach the
  frame's edge. The dark background used to show round them.
- **The Warcraft Wiki is credited once, on the Expedition's settings page.**
  A mob's card no longer ends with a credit line.

## 0.1.0-beta.8

- **Debug tools are buttons on the Testing page, not commands.** BeebMod had
  64 commands, and 48 of them are gone. The Testing page shows a sample
  mastery toast. Its Show buttons print What loaded, Over-time bars and The
  book to chat, which were `/bt debug`, `/bt timers` and `/bt stats`. Record
  writes the records for Claude into the saved file, which the `/bt ...dump`
  commands and `/bt unitprobe` did. Clear takes them out again.
  CPU use times BeebMod for 10 seconds, as `/bt cpu` did. Type `/reload` after
  a record to save it.
- **Resets are Reset buttons on their own pages.** The Bag window and
  Character sheet pages put the windows back where the game puts them. The
  Progress page starts a new XP session. The Metrics page starts a new gold
  session and clears the Pick Pocket record. The Unit frames page already had
  its Reset.
- **What is left takes typed input.** Those commands are `/bt note`, `flag`,
  `tag`, `rate`, `find`, `prune`, `autopurge`, `cap`, `books`, `adopt`,
  `demo`, `setup`, `census`, `expedition` and `help`. Commands that only
  printed a number, such as `/bt gold` or `/bt speed`, are gone, since the
  dock shows the number. Commands that repeated a setting, such as `/bt tips`
  or `/bt frames test`, are gone too. Type `/bt` and a module's name, such as
  `/bt gold`, to open its settings page.

- **A card shows only the lore that is about its mob.** It used to match
  words of a mob's name. Sethir the Ancient, a satyr, showed the page for
  Ancients, and a Frostmane Troll Whelp showed three pages about Frostmane
  trolls. Now a mob's own page is the one titled with its whole name. After
  it come the page for the model the card draws, such as Harpy, Trogg or
  Deer, then its beast family and its creature type.
- **29 new descriptions for kinds of creature.** A card can now name what
  its model is for satyrs, furbolgs, night elves, goblins, banshees, ghosts,
  ghouls, imps, voidwalkers, succubi, infernals, doomguard, felhounds,
  wisps, bog beasts, lashers, oozes, zombies, skeletons, liches, gargoyles,
  dragonspawn, drakes, dragon whelps, golems and the four kinds of
  elemental. Each is one to three sentences, written from the wiki's page
  with everything after Classic left out.
- **Portraits at the edge of the Field Journal stay on screen while you
  scroll.** A portrait partly out of view is drawn whole, and the grid's edge
  cuts it off. It used to disappear until the whole card was in view.
- **Headings under a card leave off the wiki's tags.** "Timber Wolf (mob)" is
  "Timber Wolf". The credit at the bottom keeps the page's full title.
- **A critter's card says "Critter" once.** It read "Critter · Level 5 ·
  Critter".

## 0.1.0-beta.7

- **The Menagerie is now Nesingwary's Expedition.** "Menagerie" sounded like
  pets, and you hunt these mobs. The window's two tabs are **Field Journal**,
  the cards, and **Commendations**, the achievements. The ranks are named for
  hunters and take the same points as before. They are Greenhorn, Tracker,
  Trapper, Stalker, Pathfinder, Huntsman, Big-Game Hunter, Trophy Hunter,
  Master of the Hunt and Nesingwary's Equal. The commendation for 1,000 kinds
  of mob is The Green Hills of Azeroth. Type `/bt expedition` to open the
  window; `/bt menagerie` still works. Your journal carries over unchanged.
- **You can move the Expedition's line and the Ledger's row in the dock.**
  Each has its own tab under Dock in the settings, in the same place as its
  row in the dock. Drag the tab and the row moves with it. The Expedition's tab
  picks points or kills for the line. The Ledger's tab holds the switch for its
  target row. A tab hides while its module is off.
- **The Dock's tabs show a grip before you point at them.** The grip is faint
  and gets brighter under the pointer. The Dock's page says that the tabs are
  in the same order as the dock.
- **New tooltips for everything in the dock.** Each one starts with what you
  pointed at: your money and whether it went up, how many bag slots are free,
  your rank and the points to the next. Under that come one or two short
  lists, worst or nearest first, such as the gear that needs repair or the
  masteries you're closest to. The clicks are at the bottom. BeebMod
  draws the tooltips, with a coloured top edge for the feature they belong to.
- **Quests in the tracker have a tooltip.** It shows the zone, the level and
  each objective's progress.
- **All of BeebMod's text is rewritten to be plainer.** Settings, notes,
  tooltips, chat lines and the README follow one style, windowpane prose,
  written down in `docs/writing-style.md`. A few lines were out of date and now
  match what the dock shows, such as the Gold, Durability and Pick Pocket
  notes. The frame rate and latency page gives the numbers where the colours
  change.
- **The census footer says why nobody is counted.** It used to say "Nobody in
  the book yet" whenever it had no one to count. Now it says so only when the
  book is empty. When the Seen filter or a picked bar leaves nobody, the
  footer says that instead.
- **Every description in the Field Journal was read and checked.** The wiki
  describes the world as it is now, so many pages talked about Outland,
  Pandaria or the Cataclysm's changes to the old zones. Pages about things
  that were never in Classic are gone. The rest keep only what is true for
  Classic, in one to three plain sentences. The journal has about 5,800
  descriptions, down from about 8,000. The wiki's notes about itself ("...
  redirect here", "This section concerns...") and its quest levels ("[14]")
  no longer show.
- **A mob's card no longer borrows a page for a place.** A Sickly Deer
  "located in Olsen's Farthing" showed the page of a priest named Farthing.
  The card now reads only the part of a page that says what a mob is.

## 0.1.0-beta.6

- **Nine kinds of mob, scored by how hard they are and how often you meet
  one.** The Menagerie no longer goes by the client's rank alone: a mob is a
  **Critter**, **Normal**, **Elite**, **Dungeon Elite**, **Rare**, **Rare
  Elite**, **Dungeon Boss**, **Raid Boss** or **World Boss**. A kill now notes
  whether it was in a dungeon or a raid, and a boss is known by the client or
  by the boss fight won; a kind already in your journal is placed by its zone
  until its next kill. A first kill is worth 1 (critters and ordinary mobs) to
  20 (world bosses), and each metal's kills are set so it takes about as long
  whatever the mob - Platinum is 1,000 critters, 500 ordinary mobs, 250 of a
  dungeon's trash, 100 of an open-world elite, 15 rares, 25 of a dungeon boss,
  12 of a raid boss or 5 of a world boss. Grey kills count, so a level 60 can
  go back for the mobs they missed.
- **Every mob says what it is**: its category under its type on the card
  (a line taller for it), leading the line in the list, and in the popup - in
  the tooltips' gold and silver, orange for a dungeon's boss, purple for a
  raid's, red for a world boss. The popup's line had also been losing the
  level, rank and zone of any mob without a beast family.
- **Search the Menagerie.** A box at the right of the toolbar looks through
  every mob - its name, category, type, family, zone, level and lore - and
  switches the rail to All while it does. It is forgiving: capitals and
  apostrophes don't matter, a word can be the start of one, one letter can be
  wrong ("ragnoros"), and letters in order will do ("rgnrs").
- **Larger cards, four across**, far enough apart that the borders, crests
  and pendants are never cut off. A world boss's rays break through the top
  of the frame instead of hiding under it, and the platinum sheen no longer
  sweeps every card at once.
- **Scrolling glides and comes to rest on a row**, so there are always two
  whole rows of portraits in view; a row part in view is drawn, its portrait
  waiting until it is whole (`/bt menagerie edge` tries drawing it whole).
  **Scroll bars can be dragged** - here and in the settings - and a click in
  the gutter goes a page.
- **Portraits**: each is framed again once its model has settled, so late
  models no longer come up empty, and a card handed a new mob never shows the
  one before while the new one loads.
- **The mob's popup**: kills, points and mastery stand beside a narrower
  model; the mastery bar runs under all four metals with a tick at each and
  fills to the ones earned (a mob just at Gold used to show an empty bar); and
  "Bronze at 10 · 4 to go" is gone.
- **Achievements you have earned stand out** - lit, edged and ticked - and
  **Show: All, Earned or In progress** filters them, with how many are earned.
- **A toast for every new kind of mob, on by default.** A new mob gives way
  to an achievement or a rank when the toasts back up.
- **The lore is Classic's.** Opening lines that went on to Outland, Northrend
  and everything after are cut back to the part that is true in 1.12, or left
  out - Tallstriders are birds of Kalimdor and the Swamp of Sorrows, not of
  Darkmoon Island and the Dragon Isles - and pages written for Season of
  Discovery are not used.
- **The minimap stays drawn when the dock fades in a fight.** At anything
  under full the client stops drawing the terrain, and the map went black.

## 0.1.0-beta.5

- **Six features, each one switch.** Everything BeebMod does is now one of
  six features - the **Dock**, **Unit frames**, **Interface**, the
  **Census**, the **Ledger** and the **Menagerie** - and none needs another.
  Switching a feature off takes everything in it with it, and switching it
  back on brings back exactly what you had inside it. The settings rail is a
  block for each feature in its own colour, its switch on its heading and its
  tabs folded away while it is off; the heading opens the feature's own page,
  with its picture and a switch and a way in for each of its parts.
- **The first login asks which features you want**: six cards, each with a
  picture and a line on what it does, and All, None and Start. It replaces
  the three presets (full, just the dock, census and notes), and asks once
  more on an install from before it, its cards set to what you already have
  on. "Choose again" on the General page, or `/bt setup`, asks again.
- **The dock is never less than its logo and cog.** With the Dock switched
  off - or everything off - the dock is its header alone, the way back into
  the settings, and nothing switches that off. (It used to disappear once
  nothing was left in it.)
- The Menagerie watches for Pick Pocket itself, so a picked pocket's loot is
  never taken for a kill with the Dock off.
- **The census is no longer shared.** It holds only the characters you see
  yourself. The hidden channel, the hellos to other BeebMod users, the
  newer-build notice, "Share with other BeebMod users" and `/bt share` and
  `/bt comms` are gone. On the first login after this version, every
  character that was only heard from another copy - never seen by you, never
  written on - leaves the book, and so do the sharing's settings and log.
  The friends list is still asked for at login, so friends reach the book.
- **The Ledger keeps its own book.** Notes, tags and ratings are no longer
  written on the census's rows: each person you write on has a row of the
  Ledger's own, with the class, level and guild they had when you last
  wrote or saw them. The first login after this version moves everything
  you wrote across, once, from every realm and side. The Ledger no longer
  needs the census: a first note on a stranger is written from your target,
  and Find searches the people you wrote on - and, with the census on,
  everyone else it knows, as before. The census collects only while it is
  switched on, and says "Was in <guild>" on the tooltip itself.
- **Made-up data, for screenshots.** A switch on the Testing page (or `/bt
  demo`) shows a made-up world in every feature at once: fifteen hundred
  characters in the census, notes and tags on a dozen of them (and on you)
  in the ledger, a menagerie of real Classic mobs at every rank and mastery,
  and a party on the unit frames. Nothing of it is saved, and it is off again
  after a reload.
- **The Menagerie**: a journal of every kind of mob you have killed, rares
  and elites among them, as a card each, five across. A rail down the left
  files them by creature type or by the zone you first met them in - All
  first, then each with its count and points - and they sort A to Z or the
  most killed first, as cards or as a list (three slim rows across, thirty in
  view). A card lifts over its shadow under the cursor. The mob looks
  out through a stepped Art Deco arch, over the patch of the zone's map where
  you first killed it. **The arch is its rank**, in the tooltips' gold and
  silver: a plain line for an ordinary mob, silver and doubled with a diamond
  on each step for a rare, gold with brackets at its foot for an elite, rays
  over the keystone for a world boss, and a gem at the top of the arch for
  all but the ordinary. Under it: its name (smaller when it is long), what it is,
  its kills, its mastery and its points - the lore is on its page. **The card's border
  is its mastery**, and grows more ornate as the mastery climbs: a bare iron
  line, then bronze, silver, gold, and platinum with a crest, wings, a
  pendant and a sheen that sweeps across it. The lore comes from the Warcraft
  Wiki (CC BY-SA 3.0, credited): the most specific page a mob matches - its
  own, its tribe or clan, its race, its beast family - or else a quest line
  that names it, or else a line of what the journal knows. Click a card and
  the mob opens in a popup over the dimmed grid: its whole model in a plain
  box, to turn (drag), move (right-drag) and zoom (the wheel); its
  kills, points and mastery; the mastery ladder at its rank; and its lore
  in a box that scrolls - the best page first, then each page it borrows
  (its race, family, type) and any quest under a heading of its own, with an
  ornament between each and the wiki's credit once at the end. A mob whose
  name and pages never say what it is (this realm's own named mobs) borrows
  the race of another mob drawn from the same model: Witchmother Arysa
  has the harpy's body, so she has the Harpy page. The lore covers every
  mob of every Classic zone, dungeon and raid ahead of the first kill, and
  the kinds of animal they are (a Darkshore Thresher is a threshadon);
  `/bt menagerie lore` lists each mob's page and how it was found. The arrows beside
  it (or the arrow keys) step through the mobs the grid is showing, and
  Escape or a click outside closes it, leaving the window open. There is no list of the
  game's mobs behind it: a new kind is a new page the first time you kill
  it, so this realm's own creatures are in it too. **Points are the score.**
  Every kind is worth points of its own: 1, or 3 for an elite, 5 for a
  rare, 8 for a rare elite and 15 for a world boss.
  - **Masteries**: Bronze, Silver, Gold and Platinum at 10, 50, 150 and 500
    kills of one mob, worth 2, 3, 5 and 10 points, each earned on the way
    to the next. The rarer kinds take fewer: an elite 5, 25, 75 and 250; a
    rare or rare elite 2, 5, 10 and 20; a world boss 1, 2, 3 and 5. A
    card's border is its metal, and "Mastery" order puts the highest first.
  - Achievements: milestones for how many kinds and how many kills; each
    creature type, beast families, rares, elites, world bosses and zones;
    a mob five levels above you, or one whose level is a skull.
  - Masteries and achievements toast in the game's own achievement art.

  **Points make a rank**, ten of them: Novice, Scribbler, Observer,
  Chronicler, Scholar, Lorekeeper, Taxonomist, Loresage, Savant and
  Polymath. A line in the dock shows your rank - "Scholar (5/10)" - and your
  points (or your kills), and its bar fills toward the next rank; reaching one is a toast of
  its own. Click the line for the journal. The journal counts
  this character's kills or all your characters' together. It has a tab of
  its own in the Dock group - drag it to move its line in the dock - with
  switches for the toasts, their sound, and a toast for every new kind. The
  settings window is a tab taller to make room for it.
- Without the combat log, a kill is a mob you tagged and fought that dies in
  view. When the kill happens out of sight, the experience line or the loot
  window counts it instead. A mob somebody else tagged is not yours, and
  each kill is counted once however many of these see it, a `/reload`
  included. `/bt menagerie debug` says what saw each one.

## 0.1.0-beta.4

- A party frame's right-click menu no longer raises "Use of function
  'CreateTexture' is disallowed". The client keeps such a menu locked for as
  long as it is open, so nothing is made on it: the toolkit's surface goes
  on a frame of its own just behind the menu, and only what is already
  there is recoloured or put away. The lock is recognised without touching
  anything forbidden.

## 0.1.0-beta.3

- **The census is shared** with everyone who has BeebMod, over the hidden
  channel. Only news goes out - somebody new, somebody seen for the first
  time today, a new level or guild - never the book as it stands. News waits
  a random half a minute to two minutes and is dropped if another copy says
  it first, and the channel has one budget (about two messages a second)
  shared between everyone sending, so it is as busy as the realm is big,
  not as the addon is popular. What arrives is filed as "heard": never a
  sighting of yours, never over a guild you saw more recently, never passed
  on. A switch on the Census page turns it off both ways; `/bt share` says
  how it is going.
- The chat window's menu button no longer raises "Use of function
  'CreateTexture' is disallowed": a menu opened from our own code is dressed
  a frame later, once the client has built it.
- Four switches that could never be turned off now can: the Census's header
  button and "Up to date while open", the bag window's rings and the buff
  tray's time text.
- **A first-login choice: how much should it change?** A fresh install asks
  once, in a small window: **Full** (everything), **Just the dock** (the
  dock, the census and your notes; the game keeps its own frames, bars,
  bags, chat and tooltips) or **Census and notes** (the game's interface
  untouched, the census and the Ledger quietly running). Each is only a set
  of module switches, so anything can be changed one at a time later. An
  install that has already set its switches is not asked; `/bt setup` or
  "Choose again" on the General page asks again.
- **BeebMod users find each other.** After the loading screen, out of
  combat, every copy joins a hidden channel (out of every chat window, its
  notices filtered away) and says one hello on it; whoever hears it answers
  by whisper, a few seconds later and never more than a few a minute, and a
  short daily burst measures how much gets through. Nobody without BeebMod
  sees anything, and nothing is printed - except, once, that someone has a
  newer build. The ground the census will be shared on, with everyone who
  has the addon (notes will be friends-only, once this client's friends list
  works). `/bt comms friends` lists who answered, `/bt comms log` shows
  everything, and a switch on the Testing page turns it off; the commands
  for trying things by hand are still there.
- **The book's size cap drops low levels first.** Past the cap, characters
  on file at level 1-10 (bank alts, throwaways) go before anyone else, the
  longest unseen of them first; only then the rest, oldest "last seen"
  first. A character with no level on file counts as one of the rest, and
  anyone you have written on always stays.

## 0.1.0-beta.2

- **A release pipeline.** Pushing a version tag packages the addon and
  publishes it to GitHub Releases (and to CurseForge once its project and
  API key are set up), with that version's notes from this file;
  `scripts/cut-release.ps1` bumps the version, closes this section, commits
  and tags. The tests run on GitHub on every push.
- **A Testing page**, under General on the settings rail: the made-up
  people (party or raid) and made-up auras moved there from the Unit frames
  and Buffs pages, and buttons that print `/bt debug`, `/bt timers` and
  `/bt stats` to chat. The settings window is 20 taller to fit the tab.
- The target frame is wider (220, from a party cell's 160), so its level,
  a long name and your threat fit on one line; its target and the focus
  move out with it.
- **The dock has one width.** It was as wide as its widest part, so turning
  the quest tracker on made it wider and off made it so narrow the XP line
  and the Ledger's prompt were cut off. It is 230 now whatever is in it,
  with a "Dock width" setting (200-320) on the Dock page, and the quest list
  follows it.
- Party cells, yours included, show the level before the name, in the
  game's difficulty colours, as the target does. Raid cells are too narrow.
- **Heals and damage over time, as bars.** A thin bar along the top of the
  health for your HoT on a friend (party, raid, main tanks, a friendly
  target) - one per class: Rejuvenation, Renew or Riptide - and each of your
  DoTs on an enemy, up to four: on your target they stack over the
  personal resource display's bars, where your eyes are while you cast (over
  the target frame when the Resource display module is off); on the focus
  and bosses, above the frame. Thicker than the heal's and a little
  see-through (bosses sit a few pixels further apart to make room), in an
  order you set on the Resource display page so the ones you always keep up
  sit nearest the bars. A lane and a colour per spell, run down by the
  client; in its last five seconds the part that has run out flashes red
  under what is left, faster as it goes - drawn by the client, since it
  will not run addon code on its aura buttons. "Blink as it runs out" is a
  switch for heals (Unit frames page) and for damage (Resource display
  page); `/bt timers` says how far each lane got.
- **The Census on its own.** With every module off but the Census, the dock
  disappeared; it now stays as the name, the Census icon and the cog, and is
  always at least as wide as its header (it had shrunk to a 34-pixel sliver
  with the name and icons hanging off it).
- **Heals past the end of the bar.** On party, player and target frames an
  incoming heal bigger than the health missing runs past the end of the
  health bar as a ghost, up to 8% of its width, and stops there.
- **The book, packed.** A character at rest is one short string instead of a
  table of named fields: classes, races, guilds, zones and GUID servers are
  kept once each as word lists on the book, times are minutes or hours since
  2026, and a character is unpacked into a table only when something reads
  it (and packed again at logout). On the real book: 16,601 of 16,608
  characters pack, the saved book goes from 7.6 MB to under 1 MB, and memory
  from about 13 MB to 3 MB. Characters you have written on stay as they are.
- A character of the book's own realm is keyed by name alone ("Beeb Bob",
  not "Beeb Bob@ClassicBetaPvE2"); the first login moves every book across.
- The GUID index is no longer saved (it was a megabyte of the file); it is
  kept in memory for the characters met this session.
- Zones keep no time of their own at rest, so a tooltip shows a zone only
  for characters seen since the last reload.
- **The book has a size:** past 150,000 characters (`/bt cap`), the ones seen
  longest ago go at login, whole days at a time; yours always stay. `/bt
  stats` says how many are packed and what the limit is.
- **The census, narrowed.** A row of *Seen* buttons (Today, Week, Month, All)
  counts only the characters seen that recently, on every chart. Clicking a
  bar - a class, race, guild, zone or tag - narrows every other chart to it
  ("what races are the hunters", "what levels is this guild"); the bar's own
  chart stays whole with it lit, and a button over the charts puts it back.
  Two new charts: **Guild** (the ten largest, the rest summed, then those seen
  with no guild) and **Zone** (where each character was last seen). All of it
  is worked out from what the book already keeps, so the saved file is no
  larger.
- **Saved variables load the ordinary way.** Build 1.60.1.70009 fixed the
  beta bug that kept the client from reading saved variables back, so the
  `Data\Live` workaround is gone: the TOC no longer loads the last save as an
  addon file, and anyone else installing the addon no longer gets an error
  for a file only this machine had. The book is unchanged - it was already in
  the client's own saved file.
- Dropdown menus are dressed once the client has built them (a menu dressed
  during its build raised "Use of function 'CreateTexture' is disallowed").

## 0.1.0-beta.1

The first version kept in git: everything up to here, in one.

- **The dock** - the panel at the side of the screen: the minimap and other
  addons' buttons, experience and reputation, a grid of readouts (gold, bags,
  durability, item level, pick-pocket takings, speed, performance), the quest
  tracker under its zones, the micro menu, and a header with the clock and the
  census.
- **Combat** - unit frames for you and your group, the raid, main tanks,
  target, focus and bosses, with auras drawn by the client's own containers;
  a buff tray; the personal resource display with combo points; the damage
  meter restyled, with amounts a second and the fight's length.
- **Windows** - the action bars, bag window, character sheet, chat, game
  menu, dropdown menus and tooltips, in the toolkit's look; every button still
  the game's.
- **People** - the Ledger (notes and tags on the people you meet) and the
  Census (the realm's charts), from a book of every character seen.
- **Settings** - one window, its rail in four groups (Dock, Combat, Windows,
  People), a switch per module and finer settings on each page.
