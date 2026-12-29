-- Wildspark : textes en anglais
-- C'est la langue de repli : un texte absent d'une autre langue s'affiche en anglais, et un
-- client dont la langue n'a pas de fichier ici re�oit l'anglais.

local _, ns = ...

local L = {}
ns.LOCALES.enUS = L

L.LANGUAGE_NAME = "English"   -- le nom que cette langue se donne : c'est ainsi que le menu la propose
L.PREFIX = "|cffffd200Wildspark|r: "
L.YES = "yes"
L.NO = "no"
L.SETTING = "%s: %s"          -- un r�glage et sa valeur
L.FORMAT_PERCENT = "%d%%"
L.FORMAT_RANGE = "%d yd"
L.CONFIRM = "Confirm?"       -- sur un bouton qui attend un second geste

-- Mots de commande propres � cette langue -> nom anglais de la commande. Les noms anglais
-- r�pondent partout ; les accents sont facultatifs.
L.COMMANDS = {}

---------------------------------------------------------------------------
-- Cat�gories, �tats, effets
---------------------------------------------------------------------------

L.CATEGORY_ORE = "Ore"
L.CATEGORY_ORE_TIP = "Mineral veins and deposits."
L.CATEGORY_HERB = "Herbs"
L.CATEGORY_HERB_TIP = "Plants you can gather."
L.CATEGORY_QUEST = "Quests"
L.CATEGORY_QUEST_TIP = "Objects tied to one of your current quests."
L.CATEGORY_CHEST = "Chests"
L.CATEGORY_CHEST_TIP = "Chests, crates and other containers you can loot."
L.CATEGORY_BOBBER = "Fishing bobber"
L.CATEGORY_BOBBER_TIP = "The bobber of your fishing line."
L.CATEGORY_OTHER = "Other objects"
L.CATEGORY_OTHER_TIP = "Everyday objects: doors, mailboxes, levers."

-- la cat�gorie d'un objet, dans une phrase du diagnostic
L.NAME_ORE = "ore"
L.NAME_HERB = "herb"
L.NAME_QUEST = "quest"
L.NAME_CHEST = "chest"
L.NAME_BOBBER = "bobber"
L.NAME_OTHER = "other"
L.NAME_NONE = "none"

-- l'objet que l'aper�u montre pour chaque cat�gorie
L.SAMPLE_ORE = "Copper Vein"
L.SAMPLE_HERB = "Peacebloom"
L.SAMPLE_QUEST = "Supply Crate"
L.SAMPLE_CHEST = "Battered Chest"
L.SAMPLE_BOBBER = "Fishing Bobber"
L.SAMPLE_OTHER = "Mailbox"

L.STATE_FAR = "out of reach"
L.STATE_READY = "within reach"
L.STATE_LOCKED = "unavailable"

L.EFFECT_AURA = "Aura"
L.EFFECT_AURA_TIP = "A halo of light with a fine ring, comets and fireflies."
L.EFFECT_RETICLE = "Reticle"
L.EFFECT_RETICLE_TIP = "A crisp ring and its comets over a fainter glow."
L.EFFECT_SUBTLE = "Subtle"
L.EFFECT_SUBTLE_TIP = "A soft glow, with no ring or comets."
L.EFFECT_SIGIL = "Sigil"
L.EFFECT_SIGIL_TIP = "A circle of runes turns slowly around the object."
L.EFFECT_BRACKETS = "Brackets"
L.EFFECT_BRACKETS_TIP = "Four corners frame the object and lock onto it once it is within reach."
L.EFFECT_BEAM = "Beam"
L.EFFECT_BEAM_TIP = "A column of light rises from the object, sparks drifting up along it."
L.EFFECT_BEACON = "Beacon"
L.EFFECT_BEACON_TIP = "A crystal hovers above the object, tied to it by a thread of light."
L.EFFECT_ORBIT = "Orbit"
L.EFFECT_ORBIT_TIP = "Wisps circle the object, trailing light behind them."
L.EFFECT_RIPPLE = "Ripple"
L.EFFECT_RIPPLE_TIP = "Ripples spread across the ground around the object."
L.EFFECT_SPARKLE = "Sparkles"
L.EFFECT_SPARKLE_TIP = "Glints twinkle around the object, with no circle at all."

---------------------------------------------------------------------------
-- Menu
---------------------------------------------------------------------------

L.HEADER_SILHOUETTE = "Silhouette"
L.HEADER_OBJECTS = "Highlighted objects"
L.HEADER_HIDE = "Hide the effect"
L.HEADER_DETECTION = "Detection"
L.HEADER_GENERAL = "General"
L.SETTINGS = "Settings"
L.BUFFS_TAB = "WildBuffs"
L.BUFFS_CARD = "Buff nearby players"
L.BUFFS_NOTE = "Press the main button or its keybind to give the next needed buff. When at least two of your buff options are enabled, individual spell buttons appear below it. WildBuffs never changes nameplate settings; stranger detection depends on friendly nameplates already being visible. The buttons start at screen center and move with the main button."
L.WILDBUFFS_ENABLED = "Enable WildBuffs"
L.WILDBUFFS_ENABLED_TIP = "Turn all WildBuffs scanning, buttons, keybind and minimap icon work on or off. Re-enable at any time."
L.BUFFS_SHOW_BUTTON = "Show buff button"
L.BUFFS_SHOW_BUTTON_TIP = "Show or hide the movable WildBuffs button."
L.BUFFS_SHOW_MINIMAP = "Show minimap icon"
L.BUFFS_SHOW_MINIMAP_TIP = "Show or hide the WildBuffs icon around the minimap."
L.BUFFS_HIDE_INSTANCES = "Hide in dungeons and raids"
L.BUFFS_HIDE_INSTANCES_TIP = "Hide the buff button inside 5-player dungeons and raids."
L.BUFFS_HIDE_COMBAT = "Hide buff button in combat"
L.BUFFS_HIDE_COMBAT_TIP = "Hide the buff button while in combat."
L.BUFFS_GLOW = "Glow when someone needs a buff"
L.BUFFS_GLOW_TIP = "Pulse the button when a nearby player can receive a buff."
L.BUFFS_MORE_OPTIONS = "Buff settings and keybind"
L.BUFFS_MORE_OPTIONS_TIP = "Open class-specific buff choices, refresh timing, button size, stats, and keybind settings."
L.BUFFS_UNSUPPORTED = "WildBuffs has no buff list for the %s class yet. It currently supports Druids, Mages, Paladins, and Priests."
L.OPTIONS_OPEN_BUFFS = "Open WildBuffs settings"
L.OPTIONS_OPEN_BUFFS_TIP = "Open the nearby-player buff button and its class-specific settings."
L.CAMPING_TAB = "WildFire"
L.CAMPING_CARD = "WildFire"
L.CAMPING_NOTE = "WildFire is built in: use the tent for camp gear, profession tools, camp benefits, food and drink, and camp locations. Its full settings remain available below."
L.WILDFIRE_ENABLED = "Enable WildFire"
L.WILDFIRE_ENABLED_TIP = "Turn all WildFire features, timers and camp network work on or off."
L.CAMPING_SHOW_KIT = "Show WildFire tent"
L.CAMPING_SHOW_KIT_TIP = "Show or hide the WildFire tent and its reminders."
L.CAMPING_SHOW_MINIMAP = "Show WildFire minimap button"
L.CAMPING_SHOW_MINIMAP_TIP = "Show or hide WildFire's minimap button. A shared Kit Dock button can manage it instead."
L.CAMPING_OPEN_KIT = "Open or close the tent"
L.CAMPING_OPEN_KIT_TIP = "Open or close WildFire to access your camp objects and item slots."
L.CAMPING_OPEN_SETTINGS = "WildFire settings"
L.CAMPING_OPEN_SETTINGS_TIP = "Open WildFire's full settings for camp objects, timers, sharing, map pins, layout, and reminders."
L.OPTIONS_OPEN_CAMPING = "Open WildFire settings"
L.OPTIONS_OPEN_CAMPING_TIP = "Open the integrated WildFire settings."

L.SCOPE_ALL = "All"
L.SCOPE_ALL_TIP = "What you set goes to every category. A category that had its own value for that setting loses it."
L.SCOPE_ONE_TIP = "What you set goes to this category only, which keeps it whatever happens to the others."
L.EFFECT = "Effect"
L.EFFECT_TIP = "The shape of the light."
L.LOOK_OF_ALL = "Appearance of all objects"
L.LOOK_OF = "Appearance: %s"
L.OF_CATEGORY = "%s (%s)"     -- un r�glage, et la cat�gorie pour laquelle il vient de changer
L.SHARED = "Same as all objects"
L.SHARED_TIP = "Takes away this category's own effect and appearance: it goes back to those of all objects."

L.SIZE = "Size"
L.SIZE_TIP = "How large the effect is."
L.INTENSITY = "Intensity"
L.INTENSITY_TIP = "How bright the effect is."
L.OFFSET = "Vertical offset"
L.OFFSET_TIP = "Moves the effect up or down from the object's nameplate. The preview shows where it lands."
L.FADE = "Fade with the nameplate"
L.FADE_TIP = "The effect fades along with the object's nameplate, for instance when the scenery hides it."

L.SILHOUETTE = "Pass behind my character"
L.SILHOUETTE_TIP = "The effect is cut out around your character, so it seems to pass behind you instead of covering you."
L.ZONE_SIZE = "Cut-out size"
L.ZONE_SIZE_TIP = "Raise it if the effect bites into your character, lower it if the effect stays too far away. Each character keeps its own."
L.ZONE_HEIGHT = "Cut-out height"
L.ZONE_HEIGHT_TIP = "Moves the cut-out up or down. Each character keeps its own."
L.ZONE_SHOW = "Show the cut-out"
L.ZONE_SHOW_TIP = "Outlines the cut-out in red: it should hug your character. It goes away when this window closes."

L.SHOW_NAME = "Show the name"
L.SHOW_NAME_TIP = "Writes the object's name above it, in place of the one the game writes."
L.SHOW_ICON = "Show the icon"
L.SHOW_ICON_TIP = "Shows the object's interaction icon above it, in place of the one the game draws."
L.TEXT_SIZE = "Text size"
L.TEXT_SIZE_TIP = "Size of the name written above the object, compared with the game's own text."
L.FONT = "Font"
L.FONT_TIP = "Font of the name written above the object."
L.FONT_GAME = "Game font"
L.COLOR = "Color"
L.COLOR_TIP = "The color of the effect on these objects."
L.TIP_COLOR_SET = "Left-click: choose a color"
L.TIP_COLOR_RESET = "Right-click: back to the original color"
L.IGNORED = "Ignored objects: %d"
L.IGNORED_TIP = "Objects that never get an effect, whatever their category. /wildspark ignore list names them, /wildspark ignore clear forgets them all."
L.IGNORE_TARGET = "Ignore target"
L.IGNORE_TARGET_TIP = "Ignores the object you are facing right now, or stops ignoring it."

L.HIDE_COMBAT = "In combat"
L.HIDE_COMBAT_TIP = "No effect while you are in combat."
L.HIDE_INSTANCE = "In instances"
L.HIDE_INSTANCE_TIP = "No effect in dungeons, raids and battlegrounds."
L.HIDE_LOCKED = "On objects I cannot use"
L.HIDE_LOCKED_TIP = "The effect goes out on an object the game refuses for now: skill too low, object locked. The game only says so once you are within reach."
L.HIDE_UNTRAINED = "Herbs and ore without the profession"
L.HIDE_UNTRAINED_TIP = "No WildSpark effect, minimap icon or requirement tooltip on herbs if this character does not have Herbalism, nor on ore without Mining."
L.AUTO_PUSH_SPELLS = "Notify me about new spells"
L.AUTO_PUSH_SPELLS_TIP = "New active spells are detected and queued with a reminder. Drag them from the spellbook to an empty action-bar slot; this client does not provide a verified addon API for safe placement."

L.RANGE = "Range"
L.RANGE_TIP = "How far away the game may pick an object to highlight."
L.DIRECTION = "Direction"
L.DIRECTION_TIP = "Where the game looks for an object to pick."
L.ARC_0 = "Dead ahead"
L.ARC_0_TIP = "Only what stands right in front of you."
L.ARC_1 = "In front"
L.ARC_1_TIP = "Anything in front of you."
L.ARC_2 = "Everywhere"
L.ARC_2_TIP = "In every direction, even behind your back."
L.EXCLUSIVE = "Only show highlighted targets"
L.EXCLUSIVE_TIP = "The game no longer points out interaction targets that get no effect: NPCs, mailboxes. Unchecked, it shows a name and an icon on every one of them."

L.KEY = "Interact key"
L.KEY_TIP = "The key that picks up, gathers or uses the highlighted object once it is within reach. It is the game's own interact key: it works on NPCs too, and can also be changed in the game's key bindings."
L.KEY_NONE = "Not bound"
L.KEY_LISTEN = "Press a key"
L.KEY_LISTEN_TIP = "Press the key, mouse button or mouse wheel direction to use. Escape cancels."
L.KEY_TAKEN = "%s is already used for '%s'. Press it again to give it to the interact key instead, or press another key."
L.TIP_KEY_SET = "Left-click: choose a key"
L.TIP_KEY_CLEAR = "Right-click: remove the key"

L.LANGUAGE = "Language"
L.LANGUAGE_TIP = "The language of Wildspark's texts and commands."
L.LANGUAGE_AUTO = "Automatic"
L.LANGUAGE_AUTO_TIP = "Follows the language of the game."

L.ENABLE = "Enable Wildspark"
L.ENABLE_TIP = "When disabled, Wildspark hands your original targeting settings back to the game."
L.MINIMAP = "Minimap button"
L.MINIMAP_TIP = "Shows Wildspark's button on the edge of the minimap."
L.DEBUG = "Diagnostics in chat"
L.DEBUG_TIP = "Describes in the chat window each object targeted and what Wildspark makes of it."

-- page de la minimap
L.NODES_PAGE = "Herbs and ore on the minimap"
L.HEADER_NODES = "Minimap icons"
L.HEADER_SWITCH = "Two gathering professions"
L.NODE_HERBS = "Herb icons"
L.NODE_HERBS_TIP = "Each herb your tracking puts on the minimap shows as that herb's own icon instead of a plain dot."
L.NODE_ORE = "Ore icons"
L.NODE_ORE_TIP = "Each mineral vein your tracking puts on the minimap shows as the icon of its ore instead of a plain dot."
L.NODE_SIZE = "Icon size"
L.NODE_SIZE_TIP = "How large the icons are on the minimap."
L.MINIMAP_PING = "Ping new targets"
L.MINIMAP_PING_TIP = "Shows a bright expanding ring on the minimap when Wildspark recognizes a new tracked object. It does not add a marker or send a group ping."
L.MINIMAP_PING_VISUAL_SCALE = "Ping visual strength"
L.MINIMAP_PING_VISUAL_SCALE_TIP = "Scales the center marker and expanding rings on the minimap."
L.MINIMAP_PING_SOUND = "Play ping sound"
L.MINIMAP_PING_SOUND_TIP = "Plays a short two-tone sound when a new tracked object is recognized. Set volume to 0 to mute it."
L.MINIMAP_PING_VOLUME = "Ping sound volume"
L.MINIMAP_PING_VOLUME_TIP = "Changes the addon ping sound level without changing the game's sound settings. Audio levels are available in 10% steps."
L.NODE_SWITCH = "Alternate the two trackings"
L.NODE_SWITCH_TIP = "The game shows the dots of Find Herbs or those of Find Minerals, never both. Wildspark turns the other one on each time you have moved far enough, and keeps the icons of both on the minimap. Each character has its own setting."
L.NODE_SWITCH_YARDS = "Distance between switches"
L.NODE_SWITCH_YARDS_TIP = "How far you travel before Wildspark turns the other tracking on."

L.PREVIEW = "Preview"
L.PREVIEW_STOP = "Close preview"
L.PREVIEW_TIP = "Opens a window that shows the effect on a 3D object, in each of its states. Settings changed here apply to it at once."
L.PREVIEW_NO_MODEL = "3D model unavailable on this client"
L.PREVIEW_HINT = "Drag: turn  �  right-drag: move  �  wheel: zoom"
L.DEFAULTS = "Defaults"
L.DEFAULTS_TIP = "Puts the effect and detection settings back to their original values. A second click confirms."
L.FOOTER = "Wildspark %s  �  /wildspark help: all commands"

L.OPTIONS_NOTE = "Makes ore veins, herbs, quest objects and chests glow as you approach them."
L.OPTIONS_OPEN = "Open Wildspark's settings"

L.TIP_ENABLED = "Enabled"
L.TIP_DISABLED = "Disabled"
L.TIP_LEFT_CLICK = "Left-click: open the settings"
L.TIP_RIGHT_CLICK = "Right-click: enable or disable"
L.TIP_DRAG = "Drag: move this button"

---------------------------------------------------------------------------
-- Messages des commandes
---------------------------------------------------------------------------

L.MSG_ENABLED = "enabled."
L.MSG_DISABLED = "disabled, your original settings are restored."
L.MSG_RESTART = "restart the game completely to finish updating Wildspark."
L.MSG_EXCLUSIVE_ON = "the game no longer points out targets that get no effect."
L.MSG_EXCLUSIVE_OFF = "the game shows the name and icon of every interaction target (NPCs, world objects.)."
L.MSG_SILHOUETTE_ON = "the effect passes behind your character."
L.MSG_SILHOUETTE_OFF = "the effect covers your character."
L.MSG_CUTOUT_UNAVAILABLE = "cut-out unavailable: %s."
L.MSG_ZONE_SHOWN = "cut-out outlined in red: it should hug your character."
L.MSG_ZONE_HIDDEN = "cut-out outline hidden."
L.MSG_SILHOUETTE_VALUES = "silhouette: size %d%%, height %d%%"
L.MSG_SILHOUETTE_USAGE = "usage: /wildspark silhouette | show | <size {bodyScale}> [height {bodyShift}]"
L.MSG_EFFECTS = "available effects: %s (current: %s)"
L.MSG_FONTS = "available fonts: %s (current: %s)"
L.MSG_COLOR = "%s: color %s"
L.MSG_NO_PICKER = "this client has no color picker: type /wildspark color <category> <rrggbb>."
L.MSG_SHARED = "%s: back to the effect and appearance of all objects."
L.MSG_HIDE_COMBAT = "effect hidden in combat: %s"
L.MSG_HIDE_INSTANCE = "effect hidden in instances: %s"
L.MSG_HIDE_LOCKED = "effect hidden on objects you cannot use: %s"
L.MSG_HIDE_UNTRAINED = "effect hidden on herbs and ore without the profession: %s"
L.MSG_IGNORED = "%s will no longer get an effect."
L.MSG_UNIGNORED = "%s is no longer ignored."
L.MSG_IGNORE_NO_TARGET = "no object in front of you to ignore."
L.MSG_IGNORE_LIST = "ignored objects: %s"
L.MSG_IGNORE_EMPTY = "no object is ignored."
L.MSG_RANGE = "range: %d yd"
L.MSG_RANGE_COMBAT = "range: %d yd, applied once you leave combat."
L.MSG_RANGE_CLIENT = "range: %d yd requested, the client kept %s."
L.MSG_KEY_COMBAT = "key bindings cannot be changed in combat."
L.MSG_KEY_REFUSED = "the game refused the key '%s'."
L.MSG_KEY_REPLACED = "%s no longer triggers '%s'."
L.MSG_NODES_UNAVAILABLE = "minimap icons unavailable: %s."

L.FAIL_NO_MASK = "this client does not support masks"
L.FAIL_MASK_TEXTURE = "mask texture not found (fully restart the game)"
L.FAIL_MASK_REFUSED = "the client refused the mask"
L.FAIL_NO_SCAN = "this client does not let an addon read the dots of the minimap"
L.FAIL_SCAN_ERROR = "the game refused the minimap scan (/wildspark scan says why)"
L.FAIL_SCAN_SIMULATED_CURSOR = "this Forever build no longer reports nodes at simulated cursor positions; the game dots still work, but custom herb/ore icons cannot be placed"

L.STATUS_CLIENT = "client %s (%s), language %s; Wildspark's texts: %s. Values in effect:"
L.STATUS_CVAR_UNKNOWN = "unknown to this client"
L.STATUS_CVAR_DEFAULT = " (default %s)"
L.STATUS_EXPECTED = "expected by Wildspark: range %d, arc %d"
L.STATUS_GATE = "only highlighted targets pointed out: %s | native display right now: %s"
L.GATE_OPEN = "open"
L.GATE_CLOSED = "closed"
L.STATUS_SILHOUETTE = "effect behind the character: %s"
L.STATUS_UNAVAILABLE = "unavailable, %s"
L.STATUS_DIRECT = "target read straight from 'softinteract': %s"
L.STATUS_NOT_YET = "not seen yet"
L.STATUS_RANGE_API = "interaction range readable: %s"
L.STATUS_LINE = "fishing line out: %s | channel in progress: %s"
L.STATUS_NODES = "minimap icons: %s"
L.STATUS_NODES_SHOWN = "herbs %s, ore %s, trackings alternated %s"
L.STATUS_HIDE = "hidden in combat: %s | in instances: %s | on unavailable objects: %s | paused right now: %s"
L.STATUS_TRAINED = "no effect on herbs and ore without the profession: %s | herbalism: %s, mining: %s"
L.STATUS_OBJECTS = "categories shown on this character: %s | ignored objects: %d"
L.STATUS_OWN = "categories with settings of their own: %s"
L.STATUS_EFFECT = "effect: %s | textures: %s"
L.STATUS_KEY = "interact key: %s"
L.TEXTURES_PENDING = "not loaded yet"
L.TEXTURES_MISSING = "missing, fallback effect shown (fully restart the game)"
L.TEXTURES_LOADED = "loaded"

L.OBJECTIVES_HEADER = "%d quest objective(s) in progress:"
L.OBJECTIVES_NOT_ITEM = "  (not an object: only compared to the whole name)"
L.OBJECTIVES_LEARNED = "learned from a tooltip: %s (%s)"

-- /wildspark scan
L.SCAN_HEADER = "minimap scan: %s"
L.SCAN_READY = "available"
L.SCAN_TRACKING = "gathering trackings: %s"
L.SCAN_SKILL = "skill read: herbalism %s, mining %s"
L.SCAN_VIEW = "minimap radius: %s yd | turns with you: %s | position on the map known: %s | a dot answers within %s units"
L.SCAN_TWICE = "a name written twice where two dots overlap: %s"
L.SCAN_PLACED = "icons: %d placed exactly, %d in a cluster, %d roughly, %d kept from the tracking that is off, %d not found again | last scan: %d points in %.2f s, %d cluster(s) looked at closely"
L.SCAN_NODE = "%s: %s, answers within %s units, at (%+.0f, %+.0f) from the middle of the minimap"
L.SCAN_HOW_EXACT = "placed exactly"
L.SCAN_HOW_CLUSTER = "in a cluster"
L.SCAN_HOW_ROUGH = "roughly"
L.SCAN_HOW_HELD = "kept from the tracking that is off"
L.SCAN_HOW_MISSED = "not found again"
L.SCAN_FOUND = "%d name(s) read at the last scan, %d icon(s):"
L.SCAN_NOT_NODE = "neither a herb nor a vein Wildspark knows"
L.SCAN_NEEDS = ", requires %d"
L.SCAN_CAVE = ", in a cave"
L.SCAN_VIGNETTES = "vignettes the game lists: %s"
L.SCAN_DATA = "data of the dot under the pointer, besides its text: %s"
L.SCAN_POINTER = "under the pointer: %s"
L.SCAN_ZONE = "where the game names %s around the pointer, tried %s: %d points, %d by %d units, middle at (%+.1f, %+.1f) from the pointer, name written twice at %d points"
L.SCAN_ZONE_COLUMNS = "column by column"
L.SCAN_ZONE_ROWS = "row by row"
L.SCAN_ZONE_LINES = "its rows from top to bottom (height: left..right): %s"
L.SCAN_NOTHING = "nothing (put the pointer on a dot of the minimap and type the command again)"

---------------------------------------------------------------------------
-- Diagnostic (/wildspark debug)
---------------------------------------------------------------------------

L.DEBUG_NO_TARGET = "no interaction target any more"
L.DEBUG_PAUSED = "paused (combat or instance)"
L.DEBUG_LINE_OUT = "fishing line out: %d yd requested, the client kept %s"
L.DEBUG_LINE_IN = "fishing line reeled in: %d yd requested, the client kept %s"
L.DEBUG_IGNORED = "%s ignored (not a world object)"
L.DEBUG_SKIPPED = "%s ignored (on your list of ignored objects)"
L.DEBUG_HIDDEN = "%s -> %s, no effect (category hidden or unknown)"
L.DEBUG_UNTRAINED = "%s -> %s, no effect (this character does not have the profession)"
L.DEBUG_NO_PLATE = "%s -> %s, detected but without a nameplate: no effect possible"
L.DEBUG_SHOWN = "%s -> %s, %s"
L.DEBUG_CURSOR = "cursor: %s"
L.DEBUG_VIA = "target: %s"
L.VIA_DIRECT = "direct"
L.VIA_SWEEP = "sweep"
L.DEBUG_RANGE = "in interaction range: %s"
L.DEBUG_OBJECT = "object ID: %s"
L.DEBUG_FISHING = "fishing: %s"
L.DEBUG_QUEST = "quest-related: %s"
L.DEBUG_MATCH = "tied to an objective by: %s (%d objectives in progress)"
L.MATCH_NONE = "nothing"
L.MATCH_CURSOR = "nothing, its cursor says what it is"
L.MATCH_TOOLTIP = "its tooltip"
L.MATCH_NAME = "its name"
L.MATCH_WORD = "the word '%s'"
L.MATCH_LOOT = "its loot, taken before"
L.DEBUG_CHEST = "known as a container by: %s"
L.DEBUG_SECRET = "secret identity: %s"
L.DEBUG_BEHIND = "behind the camera: %s"

---------------------------------------------------------------------------
-- Aide (/wildspark help). {r�glage} : ses bornes ; {r�glage=} : sa valeur par d�faut
---------------------------------------------------------------------------

L.HELP_HEADER = "commands:"
L.HELP = {
	"/wildspark - opens or closes the settings window (like a click on the minimap button)",
	"/wildspark minimap - shows or hides the minimap button",
	"/wildspark on | off - enables or disables Wildspark (off restores your settings)",
	"/wildspark preview - opens or closes the preview window, which shows the effect on a 3D object",
	"/wildspark effect [category] <name> - gives this effect to every category, or to one of them (ore, herb, quest, chest, bobber, other); without a name, lists them",
	"/wildspark color <category> <rrggbb> | default - color of a category's effect; without a color, shows it",
	"/wildspark shared <category> - gives a category back the effect and appearance of all objects",
	"/wildspark size [category] <{size}> - size of the effect (default {size=})",
	"/wildspark intensity [category] <{intensity}> - brightness of the effect, in % (default {intensity=})",
	"/wildspark offset [category] <{offsetY}> - vertical offset of the effect (default {offsetY=})",
	"/wildspark fade [category] - whether the effect fades with the nameplate (object hidden by the scenery)",
	"/wildspark name | icon [category] - whether the object's name, or its icon, shows above it; text [category] <{textSize}> sets the size of the name, in % (default {textSize=})",
	"/wildspark font [category] <name> | default - font of the object's name; without a name, lists them",
	"/wildspark silhouette [category] - whether the effect passes behind your character instead of covering it",
	"/wildspark silhouette show | <size %> [height %] - shows and adjusts the cut-out",
	"/wildspark range <{range}> - how far the game picks objects, in yards (default {range=})",
	"/wildspark arc <{arc}> - 0 dead ahead, 1 in front, 2 every direction (default {arc=})",
	"/wildspark exclusive - whether the game only points out the targets that get an effect",
	"/wildspark combat | instance | unavailable | profession - whether the effect hides in combat, in instances, on objects you cannot use, on herbs and ore without the profession",
	"/wildspark key <KEY> | none - binds the key that picks up the highlighted object (F, SHIFT-E, BUTTON4.); without a key, shows it",
	"/wildspark ore | herb | quest | chest | bobber | other - shows or hides a category, for this character",
	"/wildspark nodes [ore | herb] - shows or hides the icons of herbs and veins on the minimap; nodes size <{nodeSize}> sets their size (default {nodeSize=})",
	"/wildspark switch [<{nodeSwitchYards}>] - with both gathering professions: alternates Find Herbs and Find Minerals as you move; a number sets how far apart, in yards (default {nodeSwitchYards=})",
	"/wildspark scan - shows what the last scan of the minimap read, and what Wildspark made of it",
	"/wildspark ignore - ignores the object you are facing, or stops ignoring it; ignore list, ignore clear, ignore <name>",
	"/wildspark language <auto | de | en | es | fr | ru> - language of Wildspark's texts and commands",
	"/wildspark debug - describes each object targeted and what Wildspark makes of it",
	"/wildspark objectives - lists the quest objectives that object names are compared to",
	"/wildspark status - shows the values the client actually applies",
	"/wildspark diag - opens the self-check page: module versions, hooks, data sizes, live numbers and a report you can copy",
	"/wildspark help - shows this list",
}


L.WILDGROUPS_TAB = "WildGroups"
L.WILDGROUPS_NOTE = "Opens the full LFG Forever group browser, filters, and whisper tools. When enabled, WildGroups also adds its own launcher tab to Blizzard's Looking For Group pane."
L.WILDGROUPS_ENABLED = "Enable WildGroups"
L.WILDGROUPS_OPEN = "Open WildGroups"

L.WILDINFO_TAB = "WildInfo"
L.WILDINFO_NOTE = "Shows NPC abilities and creature details on tooltips, gathering sources on item tooltips, and buff casters on tooltips."
L.WILDINFO_ENABLED = "Enable WildInfo"
L.WILDINFO_ENABLED_TIP = "Turn WildInfo tooltip information on or off."
L.WILDINFO_TOOLTIP = "Show WildInfo on creature tooltips"
L.WILDINFO_TOOLTIP_TIP = "Add WildInfo NPC abilities and creature details to creature tooltips."
L.WILDINFO_GATHER_SOURCES = "Show gathering sources on item tooltips"
L.WILDINFO_GATHER_SOURCES_TIP = "Add where-to-gather lines from the embedded WhereToGather Forever data to crafting material tooltips."
L.WILDINFO_HIDE_CITY_NAMEPLATES = "Hide friendly nameplates in cities"
L.WILDINFO_HIDE_CITY_NAMEPLATES_TIP = "Hide nameplates for friendly players, pets and NPCs while you are in a city or sanctuary. Enemy nameplates stay visible, and the game's nameplate settings are not changed."
L.WILDINFO_BUFF_CASTERS = "Show buff casters in tooltips"
L.WILDINFO_BUFF_CASTERS_TIP = "Show who cast your buffs and debuffs on aura tooltips. WildInfo uses the game caster line when the client has it, and adds its own line on older clients."
L.WILDINFO_BUFF_CASTER_DEBUFFS = "Show debuff casters too"
L.WILDINFO_BUFF_CASTER_DEBUFFS_TIP = "When WildInfo adds its own caster line, also add it to your active debuffs. The game caster line always covers debuffs."
L.WILDINFO_BUFF_CASTER_OTHERS = "Show casters on other units"
L.WILDINFO_BUFF_CASTER_OTHERS_TIP = "When WildInfo adds its own caster line, also add it to party, raid and other unit auras. The game caster line always covers all unit auras."
L.WILDINFO_BUFF_CASTERS_NATIVE = "Use the game caster line"
L.WILDINFO_BUFF_CASTERS_NATIVE_TIP = "Turn on the game's caster names for aura tooltips. This also works with custom aura bars and unit frames such as EllesmereUI. WildInfo restores the old setting when turned off."
L.WILDINFO_RANKINGS_TAB = "WildInfo Rankings"
L.WILDINFO_WILDGS_TAB = "WildGS"
L.WILDINFO_RANKINGS_NOTE = "Adds player rankings from the embedded Warcraft Logs (US PvE) data to player tooltips: Best Avg %% and boss parses. Hold Shift for detailed figures. Snapshot: Warcraft Logs %s. Rankings refresh weekly. WildGS settings are below."
L.WILDINFO_RANKINGS_ENABLED = "Show player rankings in tooltips"
L.WILDINFO_RANKINGS_ENABLED_TIP = "Turn the WildInfo player ranking block on or off in player tooltips."
L.WILDINFO_RANKINGS_WCL = "Show Warcraft Logs rankings"
L.WILDINFO_RANKINGS_WCL_TIP = "Include Warcraft Logs US PvE Forever rankings: Best Avg %, per-spec Best Avg and boss parses."
L.WILDINFO_WCL_BESTAVG = "Show Best Avg %"
L.WILDINFO_WCL_BESTAVG_TIP = "Show the average of the character's best boss parses for each raid."
L.WILDINFO_WCL_SPECS = "Show per-spec Best Avg %"
L.WILDINFO_WCL_SPECS_TIP = "Show Best Avg % for every spec the character played."
L.WILDINFO_WCL_BOSSES = "Show boss details on Shift"
L.WILDINFO_WCL_BOSSES_TIP = "Hold Shift on a player tooltip to show each boss parse, world rank, class rank and spec rank."
L.WILDINFO_ABILITIES_TAB = "NPC Abilities"
L.WILDINFO_ABILITIES_NOTE = "Shows cataloged NPC abilities in unit tooltips and in the instance browser, with descriptions, cast conditions, schools, ranges, cast times, cooldowns and costs where available. Sources: ForeverNPCAbilities 1.10.1, ForeverDB.net build 1.60.1.71542 (%s), Wowhead Forever and validated NpcAbilities links."
L.WILDINFO_ABILITIES_OPEN = "Open Instance Abilities"

L.WILDLOOTROLLS_TAB = "WildRolls"
L.WILDLOOTROLLS_NOTE = "Move Blizzard's group loot rolls and loot-received alerts in Edit Mode. Vote counts and controller support are included; Need, Greed, and Pass remain Blizzard's."
L.WILDLOOTROLLS_ENABLED = "Enable WildRolls"
L.WILDLOOTROLLS_PLACE = "Open Edit Mode"
L.WILDLOOTROLLS_SMALLER = "Smaller"
L.WILDLOOTROLLS_LARGER = "Larger"
L.WILDLOOTROLLS_SPACING_LESS = "Tighter"
L.WILDLOOTROLLS_SPACING_MORE = "Wider"
L.WILDLOOTROLLS_COUNTS = "Show Need/Greed vote counts"
L.WILDLOOTROLLS_EDIT_PREVIEWS = "Show roll previews in Edit Mode"
L.WILDLOOTROLLS_RECEIVED_PREVIEW = "Show loot-received preview"
L.WILDLOOTROLLS_STACK = "Stack rolls upward"
L.WILDLOOTROLLS_ONTOP = "Always on top"
L.WILDLOOTROLLS_OPACITY_LESS = "More transparent"
L.WILDLOOTROLLS_OPACITY_MORE = "More opaque"
L.WILDLOOTROLLS_STACK_UP = "Stacking rolls upward"
L.WILDLOOTROLLS_STACK_DOWN = "Stacking rolls downward"
L.WILDLOOTROLLS_PREVIEW_COUNT = "Edit Mode preview count"
L.WILDLOOTROLLS_PREVIEW_LESS = "Fewer previews"
L.WILDLOOTROLLS_PREVIEW_MORE = "More previews"
L.WILDLOOTROLLS_EDIT_TITLE = "WildRolls"
L.WILDLOOTROLLS_PREVIEW = "Example loot item"
L.WILDLOOTROLLS_INSTRUCTION = "Use Edit Mode to move the loot-roll previews and loot-received alert."


L.WILDTARGET_TAB = "WildTarget"
L.WILDTARGET_ENABLED = "Enable WildTarget"
L.WILDTARGET_ENABLED_TIP = "Turn the dungeon boss box, targeting buttons and tracking on or off."
L.WILDTARGET_NOTE = "Shows every boss of the dungeon or raid you are in. Left-click a boss to target it. Normal bosses also open the raid mark bar; rare and optional bosses get a skull. Kills are saved per character and stay after a reload or when you leave and re-enter the same dungeon. Kills older than the weekly raid reset are dropped. Click Reset in the box to clear every boss mark of the dungeon or raid you are in. Shift-click a boss to clear its death mark."
L.WILDTARGET_LOCKED = "Lock box position"
L.WILDTARGET_LOCKED_TIP = "Stop dragging the WildTarget box. Unlock it here or with /ws target unlock."
L.WILDTARGET_RESET = "Reset position"
L.WILDTARGET_RESET_TIP = "Move the WildTarget box back to its default place."
L.WILDTARGET_TEST = "Test box"
L.WILDTARGET_TEST_TIP = "Show the box outside a dungeon with a sample dungeon."
L.WILDTARGET_TEST_DEAD = "Toggle dead bosses"
L.WILDTARGET_TEST_DEAD_TIP = "Switch every boss of the test dungeon between dead and alive."
L.WILDTARGET_TEST_OFF = "Stop test"
L.WILDTARGET_TEST_OFF_TIP = "Stop showing the test dungeon."
L.WILDTARGET_COMMANDS = "Commands: /ws target (show or hide), /ws target lock, unlock, reset, clear, help, test, test <dungeon>, test dead, test off. In the box: Reset clears this dungeon or raid, Shift-click a boss clears its death mark."
L.WILDTARGET_MINIMAP_TRACKING = "Minimap tracking"
L.WILDTARGET_TRACK_TARGET = "Track current target on the minimap"
L.WILDTARGET_TRACK_TARGET_TIP = "Enable Blizzard's Target tracking filter so your current target appears on the minimap."
L.WILDTARGET_TRACK_FOCUS = "Track focus on the minimap"
L.WILDTARGET_TRACK_FOCUS_TIP = "Enable Blizzard's Focus tracking filter so your focus appears on the minimap."

L.WILDLAYERS_TAB = "WildLayers"
L.WILDLAYERS_NOTE = "Swap layers through the layer networks on WoW Forever and host for players who ask. LayerSwap, VoidNet, AutoLayer and Layer Hop are included. Left-click the minimap button or type /wl to show or hide the box."
L.WILDLAYERS_ENABLED = "Enable WildLayers"
L.WILDLAYERS_ENABLED_TIP = "Turn layer swapping, hosting and the WildLayers box on or off."
L.WILDLAYERS_HOST = "Host for others"
L.WILDLAYERS_HOST_TIP = "Invite players who ask to swap to your layer through the layer networks."
L.WILDLAYERS_AUTO = "Accept invites automatically"
L.WILDLAYERS_AUTO_TIP = "During a swap, accept the host's invite for you."
L.WILDLAYERS_AUTOLEAVE = "Leave the host's group automatically"
L.WILDLAYERS_AUTOLEAVE_TIP = "Leave the host's group a few seconds after you are moved."
L.WILDLAYERS_SAFE = "Safe mode"
L.WILDLAYERS_SAFE_TIP = "While you are dead, swap through the other networks only."
L.WILDLAYERS_SOUND = "Sound when moved"
L.WILDLAYERS_SOUND_TIP = "Play the ready-check sound when you move to another layer."
L.WILDLAYERS_MINIMAP = "Minimap button"
L.WILDLAYERS_MINIMAP_TIP = "Show a minimap button that shows or hides the WildLayers box."
L.WILDLAYERS_OPTIONS = "Open options"
L.WILDLAYERS_OPTIONS_TIP = "Open the WildLayers box and its full options."
L.WILDLAYERS_OPEN_LIST = "Layers here"
L.WILDLAYERS_OPEN_LIST_TIP = "Open the WildLayers box and its list of layers in this zone."
L.WILDLAYERS_SWAP = "Swap layer"
L.WILDLAYERS_SWAP_TIP = "Ask the layer networks for another layer now."

-- Recherche dans le menu (Menu.lua)
L.SEARCH = "Search settings"
L.SEARCH_TIP = "Type part of a setting name. Click a result to open its page."
L.SEARCH_NONE = "No setting found."
