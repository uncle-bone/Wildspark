local _, addonNS = ...
local addon = addonNS.WildInfoAbilities or {}
addonNS.WildInfoAbilities = addon
local L = addon.L

-- Ragefire NPC IDs from its Forever zone page; bosses from its dungeon journal.
local roster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 11517, name = "Oggleflint"},
            {id = 11520, name = "Taragaman the Hungerer"},
            {id = 11518, name = "Jergosh the Invoker"},
            {id = 11519, name = "Bazzalan"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 11318, name = "Ragefire Trogg"},
            {id = 11319, name = "Ragefire Shaman"},
            {id = 11320, name = "Earthborer"},
            {id = 11321, name = "Molten Elemental"},
            {id = 11322, name = "Searing Blade Cultist"},
            {id = 11323, name = "Searing Blade Enforcer"},
            {id = 11324, name = "Searing Blade Warlock"},
        },
    },
}

-- NPC IDs from the Forever Deadmines zone page; bosses from its dungeon journal.
local deadminesRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 644, name = "Rhahk'Zor"},
            {id = 642, name = "Sneed's Shredder"},
            {id = 643, name = "Sneed"},
            {id = 1763, name = "Gilnid"},
            {id = 646, name = "Mr. Smite"},
            {id = 647, name = "Captain Greenskin"},
            {id = 639, name = "Edwin VanCleef"},
            {id = 645, name = "Cookie"},
            {id = 3586, name = "Miner Johnson"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 598, name = "Defias Miner"},
            {id = 622, name = "Goblin Engineer"},
            {id = 634, name = "Defias Overseer"},
            {id = 636, name = "Defias Blackguard"},
            {id = 641, name = "Goblin Woodcarver"},
            {id = 657, name = "Defias Pirate"},
            {id = 1725, name = "Defias Watchman"},
            {id = 1729, name = "Defias Evoker"},
            {id = 1731, name = "Goblin Craftsman"},
            {id = 1732, name = "Defias Squallshaper"},
            {id = 2520, name = "Remote-Controlled Golem"},
            {id = 3450, name = "Defias Companion"},
            {id = 3947, name = "Goblin Shipbuilder"},
            {id = 4416, name = "Defias Strip Miner"},
            {id = 4417, name = "Defias Taskmaster"},
            {id = 4418, name = "Defias Wizard"},
        },
    },
}

-- Bosses follow the Forever dungeon journals; NPC IDs come from the zone pages.
local hallOfThanesRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 261306, name = "Faldrim Anvilmar"},
            {id = 261316, name = "Magmatus"},
            {id = 261311, name = "Plunder"},
            {id = 261319, name = "Durgen Dirgehammer"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 263389, name = "Enraged Apparition"},
            {id = 263390, name = "Tormented Soul"},
            {id = 263396, name = "Dark Iron Looter"},
            {id = 263397, name = "Dark Iron Engineer"},
            {id = 263438, name = "Dark Iron Summoner"},
            {id = 263466, name = "Lesser Stone Golem"},
            {id = 263467, name = "Fiery Assistant"},
            {id = 263470, name = "Bloodhound Runt"},
        },
    },
}

local ruinsOfLordaeronRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 250483, name = "Witherfang"},
            {id = 250660, name = "The Baron"},
            {id = 256035, name = "Viktor the Vile"},
            {id = 250631, name = "The Abandoned"},
            {id = 256097, name = "Bjork"},
            {id = 250657, name = "Rath'mael"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 250484, name = "Spider"},
            {id = 250488, name = "Tarantula"},
            {id = 250618, name = "Skeleton"},
            {id = 250619, name = "Broodwidow"},
            {id = 250620, name = "Shrieking Banshee"},
            {id = 250622, name = "Ragged Ghoul"},
            {id = 250623, name = "Mangled Cadaver"},
            {id = 250624, name = "Skeletal Mage"},
            {id = 250625, name = "Broodling"},
            {id = 250626, name = "Skeletal Soldier"},
            {id = 250627, name = "Ghoul"},
            {id = 250629, name = "Stone Watcher"},
            {id = 250630, name = "Plague Ghoul"},
            {id = 250649, name = "Mindless Undead"},
            {id = 250650, name = "Wailing Banshee"},
            {id = 250651, name = "Vengeful Citizen"},
            {id = 250652, name = "Spiteful Phantom"},
            {id = 250654, name = "Ghostly Citizen"},
            {id = 250656, name = "Fallen Berserker"},
            {id = 250689, name = "Living Monstrosity"},
            {id = 250735, name = "Venom Lurker"},
            {id = 255109, name = "Flesh Golem"},
            {id = 255246, name = "Spectral Gryphon"},
            {id = 255699, name = "Lordaeron Captain"},
            {id = 255964, name = "Fallen Necromancer"},
            {id = 256040, name = "Deep Widow"},
            {id = 265701, name = "Captain Truman"},
        },
    },
}

local wailingCavernsRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 3653, name = "Kresh"},
            {id = 3671, name = "Lady Anacondra"},
            {id = 3669, name = "Lord Cobrahn"},
            {id = 3670, name = "Lord Pythas"},
            {id = 3674, name = "Skum"},
            {id = 3673, name = "Lord Serpentis"},
            {id = 5775, name = "Verdan the Everliving"},
            {id = 3654, name = "Mutanus the Devourer"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 3636, name = "Deviate Ravager"},
            {id = 3637, name = "Deviate Guardian"},
            {id = 3640, name = "Evolving Ectoplasm"},
            {id = 3840, name = "Druid of the Fang"},
            {id = 5048, name = "Deviate Adder"},
            {id = 5053, name = "Deviate Crocolisk"},
            {id = 5055, name = "Deviate Lasher"},
            {id = 5056, name = "Deviate Dreadfang"},
            {id = 5755, name = "Deviate Viper"},
            {id = 5756, name = "Deviate Venomwing"},
            {id = 5761, name = "Deviate Shambler"},
            {id = 5762, name = "Deviate Moccasin"},
            {id = 5763, name = "Nightmare Ectoplasm"},
            {id = 5912, name = "Deviate Faerie Dragon"},
            {id = 8886, name = "Deviate Python"},
        },
    },
}

-- NPC IDs from the Forever Shadowfang Keep zone page; bosses from its dungeon journal.
local shadowfangKeepRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 3914, name = "Rethilgore"},
            {id = 3864, name = "Fel Steed"},
            {id = 3865, name = "Shadow Charger"},
            {id = 3886, name = "Razorclaw the Butcher"},
            {id = 3887, name = "Baron Silverlaine"},
            {id = 4278, name = "Commander Springvale"},
            {id = 4279, name = "Odo the Blindwatcher"},
            {id = 4274, name = "Fenrus the Devourer"},
            {id = 3927, name = "Wolf Master Nandos"},
            {id = 4275, name = "Archmage Arugal"},
            {id = 3872, name = "Deathsworn Captain"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 10000, name = "Arugal"},
            {id = 4627, name = "Arugal's Voidwalker"},
            {id = 3861, name = "Bleak Worg"},
            {id = 3868, name = "Blood Seeker"},
            {id = 3849, name = "Deathstalker Adamant"},
            {id = 4444, name = "Deathstalker Vincent"},
            {id = 211764, name = "Gefell"},
            {id = 211765, name = "Gemela"},
            {id = 3875, name = "Haunted Servitor"},
            {id = 4958, name = "Haunting Spirit"},
            {id = 5097, name = "Lupine Delusion"},
            {id = 3863, name = "Lupine Horror"},
            {id = 14682, name = "Sever"},
            {id = 3855, name = "Shadowfang Darksoul"},
            {id = 3857, name = "Shadowfang Glutton"},
            {id = 3853, name = "Shadowfang Moonwalker"},
            {id = 3859, name = "Shadowfang Ragetooth"},
            {id = 3851, name = "Shadowfang Whitescalp"},
            {id = 3854, name = "Shadowfang Wolfguard"},
            {id = 3862, name = "Slavering Worg"},
            {id = 2529, name = "Son of Arugal"},
            {id = 3850, name = "Sorcerer Ashcrombe"},
            {id = 3873, name = "Tormented Officer"},
            {id = 3866, name = "Vile Bat"},
            {id = 3877, name = "Wailing Guardsman"},
            {id = 5058, name = "Wolfguard Worg"},
        },
    },
}

-- NPC IDs from the Forever Excavation Site Wetlands zone page; bosses from its dungeon journal.
local excavationSiteWetlandsRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 260322, name = "Saltspine"},
            {id = 260325, name = "Shadetooth"},
            {id = 260326, name = "Relic Guardian"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 275049, name = "Captive Fire Elemental"},
            {id = 275045, name = "Dragonmaw Saboteur"},
            {id = 275046, name = "Dragonmaw Thaumaturgist"},
            {id = 275044, name = "Dragonmaw Warder"},
            {id = 260797, name = "Elder Crocolisk"},
            {id = 260808, name = "Highland Horror"},
            {id = 260804, name = "Highland Lurker"},
            {id = 260810, name = "Highland Snapper"},
            {id = 260803, name = "Highland Spider"},
            {id = 260796, name = "Marsh Crocolisk"},
            {id = 274715, name = "Marsh Skulker"},
            {id = 274983, name = "Mist Howler's Packmate"},
            {id = 271749, name = "Oil Slime"},
            {id = 271750, name = "Tar Ooze"},
            {id = 260801, name = "Thicket Hunter"},
            {id = 260800, name = "Thicket Lurker"},
            {id = 260802, name = "Thicket Matriarch"},
            {id = 271732, name = "Thicket Stalker"},
            {id = 260798, name = "Young Crocolisk"},
            {id = 260799, name = "Young Riptooth"},
        },
    },
}

-- NPC IDs from the Forever Blackfathom Deeps zone page; bosses from its dungeon journal.
local blackfathomDeepsRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 4887, name = "Ghamoo-ra"},
            {id = 4831, name = "Lady Sarevess"},
            {id = 6243, name = "Gelihast"},
            {id = 4832, name = "Twilight Lord Kelris"},
            {id = 4830, name = "Old Serra'kis"},
            {id = 4829, name = "Aku'mai"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 213334, name = "Aku'mai"},
            {id = 4824, name = "Aku'mai Fisher"},
            {id = 214612, name = "Aku'mai Fisher"},
            {id = 4978, name = "Aku'mai Servant"},
            {id = 4825, name = "Aku'mai Snapjaw"},
            {id = 215108, name = "Aku'mai Snapjaw"},
            {id = 6047, name = "Aqua Guardian"},
            {id = 4787, name = "Argent Guard Thaelrid"},
            {id = 4823, name = "Barbed Crustacean"},
            {id = 12876, name = "Baron Aquanis"},
            {id = 202699, name = "Baron Aquanis"},
            {id = 204091, name = "Blackfathom Elite"},
            {id = 204645, name = "Blackfathom Elite"},
            {id = 209209, name = "Blackfathom Elite"},
            {id = 209214, name = "Blackfathom Murloc"},
            {id = 4807, name = "Blackfathom Myrmidon"},
            {id = 4805, name = "Blackfathom Sea Witch"},
            {id = 205724, name = "Blackfathom Tendril"},
            {id = 207358, name = "Blackfathom Tide Priestess"},
            {id = 207359, name = "Blackfathom Tide Priestess"},
            {id = 207367, name = "Blackfathom Tide Priestess"},
            {id = 214603, name = "Blackfathom Tide Priestess"},
            {id = 4819, name = "Blindlight Muckdweller"},
            {id = 4818, name = "Blindlight Murloc"},
            {id = 4820, name = "Blindlight Oracle"},
            {id = 213451, name = "Cleansing Elemental"},
            {id = 213994, name = "Corrosive Droplet"},
            {id = 207457, name = "Corrupted Lightning Shield Totem"},
            {id = 207576, name = "Corrupted Molten Fury Totem"},
            {id = 207397, name = "Corrupted Windfury Totem"},
            {id = 4827, name = "Deep Pool Threshfin"},
            {id = 4799, name = "Fallenroot Hellcaller"},
            {id = 4798, name = "Fallenroot Shadowstalker"},
            {id = 202838, name = "Fathom Elemental"},
            {id = 204921, name = "Gelihast"},
            {id = 201722, name = "Ghamoo-ra"},
            {id = 203218, name = "Giant Whirlpool"},
            {id = 209758, name = "Invading Nightmare"},
            {id = 204068, name = "Lady Sarevess"},
            {id = 12902, name = "Lorgus Jett"},
            {id = 207356, name = "Lorgus Jett"},
            {id = 6729, name = "Morridune"},
            {id = 4815, name = "Murkshallow Snapclaw"},
            {id = 4977, name = "Murkshallow Softshell"},
            {id = 212159, name = "Old Serra'kis"},
            {id = 212458, name = "Phantasmal Crustacean"},
            {id = 209815, name = "Phantasmal Priestess"},
            {id = 212461, name = "Phantasmal Servant"},
            {id = 212463, name = "Phantasmal Snapjaw"},
            {id = 212462, name = "Phantasmal Softshell"},
            {id = 202839, name = "Riptide Elemental"},
            {id = 4821, name = "Skittering Crustacean"},
            {id = 4822, name = "Snapping Crustacean"},
            {id = 202840, name = "Torrent Elemental"},
            {id = 4809, name = "Twilight Acolyte"},
            {id = 4811, name = "Twilight Aquamancer"},
            {id = 4814, name = "Twilight Elementalist"},
            {id = 209678, name = "Twilight Lord Kelris"},
            {id = 4812, name = "Twilight Loreseeker"},
            {id = 4810, name = "Twilight Reaver"},
            {id = 4813, name = "Twilight Shadowmage"},
        },
    },
}

-- NPC IDs from the Forever The Stockade zone page; bosses from its dungeon journal.
local stockadeRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 1696, name = "Targorr the Dread"},
            {id = 1666, name = "Kam Deepfury"},
            {id = 1717, name = "Hamhock"},
            {id = 1716, name = "Bazil Thredd"},
            {id = 1720, name = "Bruegal Ironknuckle"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 1707, name = "Defias Captive"},
            {id = 1711, name = "Defias Convict"},
            {id = 1708, name = "Defias Inmate"},
            {id = 1715, name = "Defias Insurgent"},
            {id = 1706, name = "Defias Prisoner"},
            {id = 1663, name = "Dextren Ward"},
        },
    },
}

-- NPC IDs from the Forever Scarlet Monastery zone page; bosses from its dungeon journal.
local scarletGraveyardRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 3983, name = "Interrogator Vishas"},
            {id = 4543, name = "Bloodmage Thalnos"},
            {id = 6490, name = "Azshir the Sleepless"},
            {id = 6488, name = "Fallen Champion"},
            {id = 6489, name = "Ironspine"},
        },
    },
    {
        heading = "Trash mobs (all wings)",
        npcs = {
            {id = 217996, name = "Aeonas"},
            {id = 6426, name = "Anguished Dead"},
            {id = 233315, name = "Beldruk Doombrow"},
            {id = 6427, name = "Haunting Phantasm"},
            {id = 242499, name = "Highlord Mograine"},
            {id = 6493, name = "Illusionary Phantasm"},
            {id = 4303, name = "Scarlet Abbot"},
            {id = 4296, name = "Scarlet Adept"},
            {id = 4288, name = "Scarlet Beastmaster"},
            {id = 4301, name = "Scarlet Centurion"},
            {id = 4302, name = "Scarlet Champion"},
            {id = 4299, name = "Scarlet Chaplain"},
            {id = 4297, name = "Scarlet Conjuror"},
            {id = 4298, name = "Scarlet Defender"},
            {id = 4291, name = "Scarlet Diviner"},
            {id = 4289, name = "Scarlet Evoker"},
            {id = 4287, name = "Scarlet Gallant"},
            {id = 4290, name = "Scarlet Guardsman"},
            {id = 4540, name = "Scarlet Monk"},
            {id = 4295, name = "Scarlet Myrmidon"},
            {id = 4292, name = "Scarlet Protector"},
            {id = 4293, name = "Scarlet Scryer"},
            {id = 4283, name = "Scarlet Sentry"},
            {id = 4286, name = "Scarlet Soldier"},
            {id = 4294, name = "Scarlet Sorcerer"},
            {id = 4306, name = "Scarlet Torturer"},
            {id = 4304, name = "Scarlet Tracking Hound"},
            {id = 6575, name = "Scarlet Trainee"},
            {id = 4300, name = "Scarlet Wizard"},
            {id = 14693, name = "Scorn"},
            {id = 6547, name = "Suffering Victim"},
            {id = 242867, name = "The Will of the Ashbringer"},
            {id = 4308, name = "Unfettered Spirit"},
            {id = 3981, name = "Vorrel Sengutz"},
        },
    },
}

-- NPC IDs from the Forever Scarlet Monastery zone page; bosses from its dungeon journal.
local scarletLibraryRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 3974, name = "Houndmaster Loksey"},
            {id = 6487, name = "Arcanist Doan"},
        },
    },
    {
        heading = "Trash mobs (all wings)",
        npcs = {
            {id = 217996, name = "Aeonas"},
            {id = 6426, name = "Anguished Dead"},
            {id = 233315, name = "Beldruk Doombrow"},
            {id = 6427, name = "Haunting Phantasm"},
            {id = 242499, name = "Highlord Mograine"},
            {id = 6493, name = "Illusionary Phantasm"},
            {id = 4303, name = "Scarlet Abbot"},
            {id = 4296, name = "Scarlet Adept"},
            {id = 4288, name = "Scarlet Beastmaster"},
            {id = 4301, name = "Scarlet Centurion"},
            {id = 4302, name = "Scarlet Champion"},
            {id = 4299, name = "Scarlet Chaplain"},
            {id = 4297, name = "Scarlet Conjuror"},
            {id = 4298, name = "Scarlet Defender"},
            {id = 4291, name = "Scarlet Diviner"},
            {id = 4289, name = "Scarlet Evoker"},
            {id = 4287, name = "Scarlet Gallant"},
            {id = 4290, name = "Scarlet Guardsman"},
            {id = 4540, name = "Scarlet Monk"},
            {id = 4295, name = "Scarlet Myrmidon"},
            {id = 4292, name = "Scarlet Protector"},
            {id = 4293, name = "Scarlet Scryer"},
            {id = 4283, name = "Scarlet Sentry"},
            {id = 4286, name = "Scarlet Soldier"},
            {id = 4294, name = "Scarlet Sorcerer"},
            {id = 4306, name = "Scarlet Torturer"},
            {id = 4304, name = "Scarlet Tracking Hound"},
            {id = 6575, name = "Scarlet Trainee"},
            {id = 4300, name = "Scarlet Wizard"},
            {id = 14693, name = "Scorn"},
            {id = 6547, name = "Suffering Victim"},
            {id = 242867, name = "The Will of the Ashbringer"},
            {id = 4308, name = "Unfettered Spirit"},
            {id = 3981, name = "Vorrel Sengutz"},
        },
    },
}

-- NPC IDs from the Forever Scarlet Monastery zone page; bosses from its dungeon journal.
local scarletArmoryRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 3975, name = "Herod"},
        },
    },
    {
        heading = "Trash mobs (all wings)",
        npcs = {
            {id = 217996, name = "Aeonas"},
            {id = 6426, name = "Anguished Dead"},
            {id = 233315, name = "Beldruk Doombrow"},
            {id = 6427, name = "Haunting Phantasm"},
            {id = 242499, name = "Highlord Mograine"},
            {id = 6493, name = "Illusionary Phantasm"},
            {id = 4303, name = "Scarlet Abbot"},
            {id = 4296, name = "Scarlet Adept"},
            {id = 4288, name = "Scarlet Beastmaster"},
            {id = 4301, name = "Scarlet Centurion"},
            {id = 4302, name = "Scarlet Champion"},
            {id = 4299, name = "Scarlet Chaplain"},
            {id = 4297, name = "Scarlet Conjuror"},
            {id = 4298, name = "Scarlet Defender"},
            {id = 4291, name = "Scarlet Diviner"},
            {id = 4289, name = "Scarlet Evoker"},
            {id = 4287, name = "Scarlet Gallant"},
            {id = 4290, name = "Scarlet Guardsman"},
            {id = 4540, name = "Scarlet Monk"},
            {id = 4295, name = "Scarlet Myrmidon"},
            {id = 4292, name = "Scarlet Protector"},
            {id = 4293, name = "Scarlet Scryer"},
            {id = 4283, name = "Scarlet Sentry"},
            {id = 4286, name = "Scarlet Soldier"},
            {id = 4294, name = "Scarlet Sorcerer"},
            {id = 4306, name = "Scarlet Torturer"},
            {id = 4304, name = "Scarlet Tracking Hound"},
            {id = 6575, name = "Scarlet Trainee"},
            {id = 4300, name = "Scarlet Wizard"},
            {id = 14693, name = "Scorn"},
            {id = 6547, name = "Suffering Victim"},
            {id = 242867, name = "The Will of the Ashbringer"},
            {id = 4308, name = "Unfettered Spirit"},
            {id = 3981, name = "Vorrel Sengutz"},
        },
    },
}

-- NPC IDs from the Forever Scarlet Monastery zone page; bosses from its dungeon journal.
local scarletCathedralRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 3976, name = "Scarlet Commander Mograine"},
            {id = 3977, name = "High Inquisitor Whitemane"},
            {id = 4542, name = "High Inquisitor Fairbanks"},
        },
    },
    {
        heading = "Trash mobs (all wings)",
        npcs = {
            {id = 217996, name = "Aeonas"},
            {id = 6426, name = "Anguished Dead"},
            {id = 233315, name = "Beldruk Doombrow"},
            {id = 6427, name = "Haunting Phantasm"},
            {id = 242499, name = "Highlord Mograine"},
            {id = 6493, name = "Illusionary Phantasm"},
            {id = 4303, name = "Scarlet Abbot"},
            {id = 4296, name = "Scarlet Adept"},
            {id = 4288, name = "Scarlet Beastmaster"},
            {id = 4301, name = "Scarlet Centurion"},
            {id = 4302, name = "Scarlet Champion"},
            {id = 4299, name = "Scarlet Chaplain"},
            {id = 4297, name = "Scarlet Conjuror"},
            {id = 4298, name = "Scarlet Defender"},
            {id = 4291, name = "Scarlet Diviner"},
            {id = 4289, name = "Scarlet Evoker"},
            {id = 4287, name = "Scarlet Gallant"},
            {id = 4290, name = "Scarlet Guardsman"},
            {id = 4540, name = "Scarlet Monk"},
            {id = 4295, name = "Scarlet Myrmidon"},
            {id = 4292, name = "Scarlet Protector"},
            {id = 4293, name = "Scarlet Scryer"},
            {id = 4283, name = "Scarlet Sentry"},
            {id = 4286, name = "Scarlet Soldier"},
            {id = 4294, name = "Scarlet Sorcerer"},
            {id = 4306, name = "Scarlet Torturer"},
            {id = 4304, name = "Scarlet Tracking Hound"},
            {id = 6575, name = "Scarlet Trainee"},
            {id = 4300, name = "Scarlet Wizard"},
            {id = 14693, name = "Scorn"},
            {id = 6547, name = "Suffering Victim"},
            {id = 242867, name = "The Will of the Ashbringer"},
            {id = 4308, name = "Unfettered Spirit"},
            {id = 3981, name = "Vorrel Sengutz"},
        },
    },
}

-- NPC IDs from the Forever Razorfen Kraul zone page; bosses from its dungeon journal.
local razorfenKraulRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 6168, name = "Roogug"},
            {id = 4424, name = "Aggem Thorncurse"},
            {id = 4428, name = "Death Speaker Jargba"},
            {id = 4420, name = "Overlord Ramtusk"},
            {id = 4422, name = "Agathelos the Raging"},
            {id = 4421, name = "Charlga Razorflank"},
            {id = 4425, name = "Blind Hunter"},
            {id = 4842, name = "Earthcaller Halmgar"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 4511, name = "Agam'ar"},
            {id = 4541, name = "Blood of Agamaggan"},
            {id = 6021, name = "Boar Spirit"},
            {id = 4515, name = "Death's Head Acolyte"},
            {id = 4516, name = "Death's Head Adept"},
            {id = 4517, name = "Death's Head Priest"},
            {id = 4518, name = "Death's Head Sage"},
            {id = 4519, name = "Death's Head Seer"},
            {id = 4625, name = "Death's Head Ward Keeper"},
            {id = 4539, name = "Greater Kraul Bat"},
            {id = 2992, name = "Healing Ward V"},
            {id = 4510, name = "Heralath Fallowbrook"},
            {id = 4538, name = "Kraul Bat"},
            {id = 4623, name = "Quilguard Champion"},
            {id = 4514, name = "Raging Agam'ar"},
            {id = 4531, name = "Razorfen Beast Trainer"},
            {id = 4532, name = "Razorfen Beastmaster"},
            {id = 4442, name = "Razorfen Defender"},
            {id = 4522, name = "Razorfen Dustweaver"},
            {id = 4525, name = "Razorfen Earthbreaker"},
            {id = 4520, name = "Razorfen Geomancer"},
            {id = 4523, name = "Razorfen Groundshaker"},
            {id = 4530, name = "Razorfen Handler"},
            {id = 4436, name = "Razorfen Quilguard"},
            {id = 4438, name = "Razorfen Spearhide"},
            {id = 6035, name = "Razorfen Stalker"},
            {id = 4440, name = "Razorfen Totemic"},
            {id = 4437, name = "Razorfen Warden"},
            {id = 4435, name = "Razorfen Warrior"},
            {id = 4512, name = "Rotting Agam'ar"},
            {id = 4781, name = "Snufflenose Gopher"},
            {id = 4528, name = "Stone Rumbler"},
            {id = 4535, name = "Tamed Battleboar"},
            {id = 4534, name = "Tamed Hyena"},
            {id = 4427, name = "Ward Guardian"},
            {id = 4508, name = "Willix the Importer"},
            {id = 4526, name = "Wind Howler"},
        },
    },
}

-- NPC IDs from the Forever Gnomeregan zone page; bosses from its dungeon journal.
local gnomereganRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 7361, name = "Grubbis"},
            {id = 7079, name = "Viscous Fallout"},
            {id = 6235, name = "Electrocutioner 6000"},
            {id = 6229, name = "Crowd Pummeler 9-60"},
            {id = 7800, name = "Mekgineer Thermaplugg"},
            {id = 6228, name = "Dark Iron Ambassador"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 7897, name = "Alarm-a-bomb 2600"},
            {id = 6232, name = "Arcane Nullifier X-21"},
            {id = 7998, name = "Blastmaster Emi Shortfuse"},
            {id = 217969, name = "Blastmaster Emi Shortfuse"},
            {id = 7738, name = "Burning Servant"},
            {id = 6207, name = "Caverndeep Ambusher"},
            {id = 217582, name = "Caverndeep Ambusher"},
            {id = 6206, name = "Caverndeep Burrower"},
            {id = 217733, name = "Caverndeep Pillager"},
            {id = 6211, name = "Caverndeep Reaver"},
            {id = 6215, name = "Chomper"},
            {id = 217956, name = "Chomper"},
            {id = 6219, name = "Corrosive Lurker"},
            {id = 215728, name = "Crowd Pummeler 9-60"},
            {id = 6212, name = "Dark Iron Agent"},
            {id = 8035, name = "Dark Iron Land Mine"},
            {id = 216810, name = "Desiccated Fallout"},
            {id = 220072, name = "Electrocutioner 6000"},
            {id = 7266, name = "Ember"},
            {id = 218344, name = "Explosive Egg"},
            {id = 219111, name = "Frost Bomb"},
            {id = 217280, name = "Grubbis"},
            {id = 6392, name = "Holdout Medic"},
            {id = 6407, name = "Holdout Technician"},
            {id = 6391, name = "Holdout Warrior"},
            {id = 219110, name = "Incendiary Bomb"},
            {id = 217308, name = "Irradiated Goo"},
            {id = 6220, name = "Irradiated Horror"},
            {id = 6329, name = "Irradiated Pillager"},
            {id = 6218, name = "Irradiated Slime"},
            {id = 7850, name = "Kernobee"},
            {id = 7603, name = "Leprous Assistant"},
            {id = 6223, name = "Leprous Defender"},
            {id = 6224, name = "Leprous Machinesmith"},
            {id = 6222, name = "Leprous Technician"},
            {id = 6234, name = "Mechanized Guardian"},
            {id = 6233, name = "Mechanized Sentry"},
            {id = 6226, name = "Mechano-Flamewalker"},
            {id = 6227, name = "Mechano-Frostwalker"},
            {id = 6225, name = "Mechano-Tank"},
            {id = 218537, name = "Mekgineer Thermaplugg"},
            {id = 7849, name = "Mobile Alert System"},
            {id = 6230, name = "Peacekeeper Security Suit"},
            {id = 219112, name = "Radioactive Bomb"},
            {id = 218242, name = "STX-04/BD"},
            {id = 218243, name = "STX-13/LL"},
            {id = 218244, name = "STX-25/NB"},
            {id = 218245, name = "STX-37/CN"},
            {id = 218538, name = "STX-96/FR"},
            {id = 218970, name = "STX-97/IC"},
            {id = 218972, name = "STX-98/PO"},
            {id = 218974, name = "STX-99/XD"},
            {id = 9676, name = "Tink Sprocketwhistle"},
            {id = 220007, name = "Viscous Fallout"},
            {id = 7915, name = "Walking Bomb"},
            {id = 218349, name = "Walking Bomb"},
            {id = 217689, name = "Ziri \"The Wrench\" Littlesprocket"},
        },
    },
}

-- NPC IDs from the Forever The Drowned City zone page; bosses from rank (no journal entry; rare elites).
local drownedCityRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 258905, name = "Zul'Alai"},
            {id = 258924, name = "Var'Taka"},
            {id = 263886, name = "Primeval Elemental"},
            {id = 260042, name = "Captain Dreadrise"},
            {id = 260202, name = "Deathless Marrow"},
            {id = 260243, name = "Min'loth the Serpent"},
            {id = 260468, name = "\"Pyromancer\" Braxton"},
            {id = 264172, name = "Umbra"},
            {id = 264177, name = "Gill"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 250187, name = "Bladetooth Frenzy"},
            {id = 268321, name = "Bound Elemental"},
            {id = 258799, name = "Brinescale Explorer"},
            {id = 260096, name = "Brinescale Priestess"},
            {id = 258804, name = "Brinescale Sorceress"},
            {id = 258797, name = "Champion of the Deep"},
            {id = 258818, name = "Chasm Crawler"},
            {id = 260213, name = "Deathless Guardian"},
            {id = 268478, name = "Deathless Guardian"},
            {id = 260214, name = "Deathless Sorcerer"},
            {id = 268476, name = "Deathless Sorcerer"},
            {id = 260205, name = "Deathless Watcher"},
            {id = 268477, name = "Deathless Watcher"},
            {id = 263229, name = "Drowned Spirit"},
            {id = 258897, name = "Makrura Snapper"},
            {id = 268462, name = "Mana-Rich Frenzy"},
            {id = 268300, name = "Mindless Gorger"},
            {id = 263196, name = "Profane Necromancer"},
            {id = 258792, name = "Risen Sentry"},
            {id = 258849, name = "Saltscale Muckdweller"},
            {id = 260353, name = "Saltseer Coroner"},
            {id = 259981, name = "Saltseer Cultist"},
            {id = 259987, name = "Saltseer Manhunter"},
            {id = 259979, name = "Saltseer Murderer"},
            {id = 263899, name = "Undying Offering"},
            {id = 263742, name = "Zin'aka"},
        },
    },
}

-- NPC IDs from the Forever Razorfen Downs zone page; bosses from its dungeon journal.
local razorfenDownsRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 7355, name = "Tuten'kash"},
            {id = 7357, name = "Mordresh Fire Eye"},
            {id = 8567, name = "Glutton"},
            {id = 7358, name = "Amnennar the Coldbringer"},
            {id = 7356, name = "Plaguemaw the Rotting"},
            {id = 7354, name = "Ragglesnout"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 7334, name = "Battle Boar Horror"},
            {id = 8516, name = "Belnistrasz"},
            {id = 2110, name = "Black Rat"},
            {id = 7347, name = "Boneflayer Ghoul"},
            {id = 7335, name = "Death's Head Geomancer"},
            {id = 7337, name = "Death's Head Necromancer"},
            {id = 7353, name = "Freezing Spirit"},
            {id = 8585, name = "Frost Spectre"},
            {id = 7352, name = "Frozen Soul"},
            {id = 8696, name = "Henry Stern"},
            {id = 14686, name = "Lady Falther'ess"},
            {id = 8767, name = "Sah'rhee"},
            {id = 7341, name = "Skeletal Frostweaver"},
            {id = 8477, name = "Skeletal Servant"},
            {id = 7340, name = "Skeletal Shadowcaster"},
            {id = 7342, name = "Skeletal Summoner"},
            {id = 222522, name = "Spirit of Agamaggan"},
            {id = 7345, name = "Splinterbone Captain"},
            {id = 7346, name = "Splinterbone Centurion"},
            {id = 7343, name = "Splinterbone Skeleton"},
            {id = 7344, name = "Splinterbone Warrior"},
            {id = 7348, name = "Thorn Eater Ghoul"},
            {id = 7349, name = "Tomb Fiend"},
            {id = 7351, name = "Tomb Reaver"},
            {id = 255669, name = "Virulent Blood of Agamaggan"},
            {id = 7333, name = "Withered Battle Boar"},
            {id = 7329, name = "Withered Quilguard"},
            {id = 7328, name = "Withered Reaver"},
            {id = 7332, name = "Withered Spearhide"},
            {id = 7327, name = "Withered Warrior"},
        },
    },
}

-- NPC IDs from the Forever Kroldok Stronghold zone page; bosses from rank (no journal entry; rare elites).
local kroldokStrongholdRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 262716, name = "Kroog"},
            {id = 258966, name = "Slavecrusher Grox"},
            {id = 258972, name = "Twilight Commander Zarmok"},
            {id = 259281, name = "War Handler Ashka"},
            {id = 258964, name = "Nar'gurk"},
            {id = 264773, name = "Bossman Toof"},
            {id = 258968, name = "Overlord Mugg"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 258687, name = "Krol'dok Brute"},
            {id = 257885, name = "Krol'dok Centurion"},
            {id = 257888, name = "Krol'dok Shaman"},
            {id = 262065, name = "Riding Wolf"},
            {id = 258038, name = "Shadowhide Bully"},
            {id = 258040, name = "Shadowhide Curseweaver"},
            {id = 259283, name = "Snarlfang"},
            {id = 259285, name = "Terrorhowl"},
            {id = 259256, name = "Tunk"},
            {id = 258042, name = "Twilight Grunt"},
            {id = 258104, name = "Twilight Lieutenant"},
            {id = 258102, name = "Twilight Outrider"},
            {id = 262067, name = "Twilight Peon"},
            {id = 258100, name = "Twilight Warlock"},
            {id = 268423, name = "Zalfan Moonshadow"},
        },
    },
}

-- NPC IDs from the Forever Uldaman zone page; bosses from its dungeon journal.
local uldamanRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 6906, name = "Baelog"},
            {id = 6907, name = "Eric \"The Swift\""},
            {id = 6908, name = "Olaf"},
            {id = 6910, name = "Revelosh"},
            {id = 7228, name = "Ironaya"},
            {id = 7023, name = "Obsidian Sentinel"},
            {id = 7206, name = "Ancient Stone Keeper"},
            {id = 7291, name = "Galgann Firehammer"},
            {id = 4854, name = "Grimlok"},
            {id = 2748, name = "Archaedas"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 11073, name = "Annora"},
            {id = 7078, name = "Cleft Scorpid"},
            {id = 7405, name = "Deadly Cleft Scorpid"},
            {id = 7309, name = "Earthen Custodian"},
            {id = 7076, name = "Earthen Guardian"},
            {id = 7077, name = "Earthen Hallshaper"},
            {id = 7011, name = "Earthen Rocksmasher"},
            {id = 7012, name = "Earthen Sculptor"},
            {id = 7396, name = "Earthen Stonebreaker"},
            {id = 7397, name = "Earthen Stonecarver"},
            {id = 4863, name = "Jadespine Basilisk"},
            {id = 7172, name = "Lore Keeper of Norgannon"},
            {id = 7209, name = "Obsidian Shard"},
            {id = 6912, name = "Remains of a Paladin"},
            {id = 7226, name = "Sand Storm"},
            {id = 7091, name = "Shadowforge Ambusher"},
            {id = 4849, name = "Shadowforge Archaeologist"},
            {id = 4848, name = "Shadowforge Darkcaster"},
            {id = 7030, name = "Shadowforge Geologist"},
            {id = 4847, name = "Shadowforge Relic Hunter"},
            {id = 7290, name = "Shadowforge Sharpshooter"},
            {id = 4861, name = "Shrike Bat"},
            {id = 4857, name = "Stone Keeper"},
            {id = 4860, name = "Stone Steward"},
            {id = 7175, name = "Stonevault Ambusher"},
            {id = 4855, name = "Stonevault Brawler"},
            {id = 4850, name = "Stonevault Cave Lurker"},
            {id = 7321, name = "Stonevault Flameweaver"},
            {id = 4853, name = "Stonevault Geomancer"},
            {id = 7320, name = "Stonevault Mauler"},
            {id = 4852, name = "Stonevault Oracle"},
            {id = 4851, name = "Stonevault Rockchewer"},
            {id = 10120, name = "Vault Warder"},
            {id = 7022, name = "Venomlash Scorpid"},
        },
    },
}

-- NPC IDs from the Forever Zulfarrak zone page; bosses from its dungeon journal.
local zulFarrakRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 8127, name = "Antu'sul"},
            {id = 7272, name = "Theka the Martyr"},
            {id = 7271, name = "Witch Doctor Zum'rah"},
            {id = 7796, name = "Nekrum Gutchewer"},
            {id = 7275, name = "Shadowpriest Sezz'ziz"},
            {id = 7604, name = "Sergeant Bly"},
            {id = 7795, name = "Hydromancer Velratha"},
            {id = 7267, name = "Chief Ukorz Sandscalp"},
            {id = 7797, name = "Ruuzlu"},
            {id = 7273, name = "Gahz'rilla"},
            {id = 10082, name = "Zerillis"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 222573, name = "Delirious Ancient"},
            {id = 10081, name = "Dustwraith"},
            {id = 15578, name = "Elder Wildmane"},
            {id = 7527, name = "Goblin Land Mine"},
            {id = 8179, name = "Greater Healing Ward"},
            {id = 7608, name = "Murta Grimgut"},
            {id = 7606, name = "Oro Eyegouge"},
            {id = 7605, name = "Raven"},
            {id = 10080, name = "Sandarr Dunereaver"},
            {id = 8876, name = "Sandfury Acolyte"},
            {id = 5649, name = "Sandfury Blood Drinker"},
            {id = 7789, name = "Sandfury Cretin"},
            {id = 7788, name = "Sandfury Drudge"},
            {id = 7274, name = "Sandfury Executioner"},
            {id = 7268, name = "Sandfury Guardian"},
            {id = 5648, name = "Sandfury Shadowcaster"},
            {id = 7246, name = "Sandfury Shadowhunter"},
            {id = 7787, name = "Sandfury Slave"},
            {id = 7247, name = "Sandfury Soul Eater"},
            {id = 5650, name = "Sandfury Witch Doctor"},
            {id = 8877, name = "Sandfury Zealot"},
            {id = 7269, name = "Scarab"},
            {id = 8156, name = "Servant of Antu'sul"},
            {id = 7786, name = "Skeleton of Zum'rah"},
            {id = 8120, name = "Sul'lithuz Abomination"},
            {id = 8138, name = "Sul'lithuz Broodling"},
            {id = 8130, name = "Sul'lithuz Hatchling"},
            {id = 8095, name = "Sul'lithuz Sandcrawler"},
            {id = 7785, name = "Ward of Zum'rah"},
            {id = 7607, name = "Weegli Blastfuse"},
            {id = 220076, name = "Witch Doctor Zum'rah"},
            {id = 7276, name = "Zul'Farrak Dead Hero"},
            {id = 7286, name = "Zul'Farrak Zombie"},
        },
    },
}

-- NPC IDs from the Forever Maraudon zone page; bosses from its dungeon journal.
local maraudonRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 12236, name = "Lord Vyletongue"},
            {id = 13282, name = "Noxxion"},
            {id = 12258, name = "Razorlash"},
            {id = 12225, name = "Celebras the Cursed"},
            {id = 12203, name = "Landslide"},
            {id = 12201, name = "Princess Theradras"},
            {id = 13596, name = "Rotgrip"},
            {id = 13601, name = "Tinkerer Gizlock"},
            {id = 12237, name = "Meshlok the Harvester"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 12219, name = "Barbed Lasher"},
            {id = 12223, name = "Cavern Lurker"},
            {id = 12224, name = "Cavern Shambler"},
            {id = 13716, name = "Celebras the Redeemed"},
            {id = 11793, name = "Celebrian Dryad"},
            {id = 12220, name = "Constrictor Vine"},
            {id = 13743, name = "Corrupt Force of Nature"},
            {id = 12217, name = "Corruptor"},
            {id = 12222, name = "Creeping Sludge"},
            {id = 11789, name = "Deep Borer"},
            {id = 13141, name = "Deeprot Stomper"},
            {id = 13142, name = "Deeprot Tangler"},
            {id = 223264, name = "Delirious Ancient"},
            {id = 15556, name = "Elder Splitrock"},
            {id = 13321, name = "Frog"},
            {id = 12221, name = "Noxious Slime"},
            {id = 13456, name = "Noxxion's Spawn"},
            {id = 13696, name = "Noxxious Scion"},
            {id = 12216, name = "Poison Sprite"},
            {id = 12206, name = "Primordial Behemoth"},
            {id = 11790, name = "Putridus Satyr"},
            {id = 11792, name = "Putridus Shadowstalker"},
            {id = 11791, name = "Putridus Trickster"},
            {id = 11794, name = "Sister of Celebrian"},
            {id = 13533, name = "Spewed Larva"},
            {id = 12242, name = "Spirit of Maraudos"},
            {id = 12243, name = "Spirit of Veng"},
            {id = 13599, name = "Stolid Snapjaw"},
            {id = 13323, name = "Subterranean Diemetradon"},
            {id = 11784, name = "Theradrim Guardian"},
            {id = 11783, name = "Theradrim Shardling"},
            {id = 12207, name = "Thessala Hydra"},
            {id = 12218, name = "Vile Larva"},
            {id = 12238, name = "Zaetar's Spirit"},
        },
    },
}

-- NPC IDs from the Forever Alcaz Prison zone page; bosses from rank (no journal entry; rare elites).
local alcazPrisonRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 255391, name = "Overseer Wrex"},
            {id = 256236, name = "The Questioner"},
            {id = 255997, name = "Tidemistress Ca'zass"},
            {id = 257016, name = "Katerina the Cleaner"},
            {id = 255702, name = "Blazeroar"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 255262, name = "Alcaz Chaplain"},
            {id = 255377, name = "Alcaz Jailer"},
            {id = 271784, name = "Alcaz Jailer"},
            {id = 255369, name = "Arcane Servitor"},
            {id = 260386, name = "Commander Folkar"},
            {id = 255309, name = "Defias Bounty Hunter"},
            {id = 255276, name = "Defias Mercenary"},
            {id = 271780, name = "Defias Mercenary"},
            {id = 255271, name = "Defias Truthfinder"},
            {id = 255367, name = "Frozen Servitor"},
            {id = 255366, name = "Molten Servitor"},
            {id = 255364, name = "Renegade Conjurer"},
            {id = 255267, name = "Slavering Hound"},
            {id = 255373, name = "Strashaz Enchantress"},
            {id = 255995, name = "Strashaz Soldier"},
        },
    },
}

-- NPC IDs from the Forever The Temple Of Atalhakkar zone page; bosses from its dungeon journal.
local templeOfAtalHakkarRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 8580, name = "Atal'alarion"},
            {id = 5714, name = "Loro"},
            {id = 5713, name = "Gasher"},
            {id = 5717, name = "Mijan"},
            {id = 5712, name = "Zolo"},
            {id = 5716, name = "Zul'Lor"},
            {id = 5715, name = "Hukku"},
            {id = 5710, name = "Jammal'an the Prophet"},
            {id = 5711, name = "Ogom the Wretched"},
            {id = 5720, name = "Weaver"},
            {id = 5721, name = "Dreamscythe"},
            {id = 5722, name = "Hazzas"},
            {id = 5719, name = "Morphaz"},
            {id = 5709, name = "Shade of Eranikus"},
            {id = 8443, name = "Avatar of Hakkar"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 222566, name = "Animated Flame"},
            {id = 222545, name = "Atal'ai Candle"},
            {id = 5270, name = "Atal'ai Corpse Eater"},
            {id = 224260, name = "Atal'ai Corpse Eater"},
            {id = 5271, name = "Atal'ai Deathwalker"},
            {id = 224259, name = "Atal'ai Deathwalker"},
            {id = 8317, name = "Atal'ai Deathwalker's Spirit"},
            {id = 222542, name = "Atal'ai Drum"},
            {id = 5273, name = "Atal'ai High Priest"},
            {id = 224258, name = "Atal'ai High Priest"},
            {id = 222544, name = "Atal'ai Mask"},
            {id = 221426, name = "Atal'ai Ritualist"},
            {id = 8324, name = "Atal'ai Skeleton"},
            {id = 222543, name = "Atal'ai Slab"},
            {id = 8318, name = "Atal'ai Slave"},
            {id = 224257, name = "Atal'ai Slave"},
            {id = 5256, name = "Atal'ai Warrior"},
            {id = 224250, name = "Atal'ai Warrior"},
            {id = 5259, name = "Atal'ai Witch Doctor"},
            {id = 224263, name = "Atal'ai Witch Doctor"},
            {id = 218624, name = "Atal'alarion"},
            {id = 221394, name = "Avatar of Hakkar"},
            {id = 8384, name = "Deep Lurker"},
            {id = 224243, name = "Deep Lurker"},
            {id = 220833, name = "Dreamscythe"},
            {id = 15593, name = "Elder Starsong"},
            {id = 218819, name = "Festering Rotslime"},
            {id = 221637, name = "Gasher"},
            {id = 221759, name = "Gasher"},
            {id = 8438, name = "Hakkari Bloodkeeper"},
            {id = 221396, name = "Hakkari Bloodkeeper"},
            {id = 5291, name = "Hakkari Frostwing"},
            {id = 8437, name = "Hakkari Minion"},
            {id = 8336, name = "Hakkari Sapper"},
            {id = 221943, name = "Hazzas"},
            {id = 218922, name = "Hukku"},
            {id = 221833, name = "Hukku"},
            {id = 8658, name = "Hukku's Imp"},
            {id = 8657, name = "Hukku's Succubus"},
            {id = 8656, name = "Hukku's Voidwalker"},
            {id = 218721, name = "Jammal'an the Prophet"},
            {id = 221638, name = "Loro"},
            {id = 221834, name = "Loro"},
            {id = 218606, name = "Lumbering Dreamwalker"},
            {id = 15362, name = "Malfurion Stormrage"},
            {id = 218868, name = "Mijan"},
            {id = 221835, name = "Mijan"},
            {id = 221942, name = "Morphaz"},
            {id = 5226, name = "Murk Worm"},
            {id = 5277, name = "Nightmare Scalebane"},
            {id = 222089, name = "Nightmare Scalebane"},
            {id = 224255, name = "Nightmare Scalebane"},
            {id = 8497, name = "Nightmare Suppressor"},
            {id = 222192, name = "Nightmare Vine"},
            {id = 5283, name = "Nightmare Wanderer"},
            {id = 224253, name = "Nightmare Wanderer"},
            {id = 8319, name = "Nightmare Whelp"},
            {id = 224256, name = "Nightmare Whelp"},
            {id = 222088, name = "Nightmare Whelpling"},
            {id = 5280, name = "Nightmare Wyrmkin"},
            {id = 224254, name = "Nightmare Wyrmkin"},
            {id = 218718, name = "Ogom the Wretched"},
            {id = 8257, name = "Oozeling"},
            {id = 224245, name = "Oozeling"},
            {id = 5228, name = "Saturated Ooze"},
            {id = 224242, name = "Saturated Ooze"},
            {id = 218571, name = "Shade of Eranikus"},
            {id = 8440, name = "Shade of Hakkar"},
            {id = 8311, name = "Slime Maggot"},
            {id = 224244, name = "Slime Maggot"},
            {id = 5708, name = "Spawn of Hakkar"},
            {id = 5267, name = "Unliving Atal'ai"},
            {id = 224262, name = "Unliving Atal'ai"},
            {id = 220864, name = "Weaver"},
            {id = 224328, name = "Zalgo the Explorer"},
            {id = 221639, name = "Zolo"},
            {id = 221836, name = "Zolo"},
            {id = 221640, name = "Zul'Lor"},
            {id = 221837, name = "Zul'Lor"},
        },
    },
}

-- NPC IDs from the Forever Blackrock Depths zone page; bosses from its dungeon journal.
local blackrockDepthsRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 9018, name = "High Interrogator Gerstahn"},
            {id = 9025, name = "Lord Roccor"},
            {id = 9319, name = "Houndmaster Grebmar"},
            {id = 9027, name = "Gorosh the Dervish"},
            {id = 9028, name = "Grizzle"},
            {id = 9029, name = "Eviscerator"},
            {id = 9030, name = "Ok'thor the Breaker"},
            {id = 9031, name = "Anub'shiah"},
            {id = 9032, name = "Hedrum the Creeper"},
            {id = 9056, name = "Fineous Darkvire"},
            {id = 9024, name = "Pyromancer Loregrain"},
            {id = 9016, name = "Bael'Gar"},
            {id = 9017, name = "Lord Incendius"},
            {id = 9033, name = "General Angerforge"},
            {id = 8983, name = "Golem Lord Argelmach"},
            {id = 9502, name = "Phalanx"},
            {id = 9537, name = "Hurley Blackbreath"},
            {id = 9156, name = "Ambassador Flamelash"},
            {id = 9034, name = "Hate'rel"},
            {id = 9035, name = "Anger'rel"},
            {id = 9036, name = "Vile'rel"},
            {id = 9037, name = "Gloom'rel"},
            {id = 9038, name = "Seeth'rel"},
            {id = 9039, name = "Doom'rel"},
            {id = 9040, name = "Dope'rel"},
            {id = 9938, name = "Magmus"},
            {id = 9019, name = "Emperor Dagran Thaurissan"},
            {id = 8929, name = "Princess Moira Bronzebeard"},
            {id = 9041, name = "Warder Stilgiss"},
            {id = 9042, name = "Verek"},
            {id = 8923, name = "Panzor the Invincible"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 8903, name = "Anvilrage Captain"},
            {id = 8892, name = "Anvilrage Footman"},
            {id = 8891, name = "Anvilrage Guardsman"},
            {id = 8898, name = "Anvilrage Marshal"},
            {id = 8894, name = "Anvilrage Medic"},
            {id = 8895, name = "Anvilrage Officer"},
            {id = 8889, name = "Anvilrage Overseer"},
            {id = 222525, name = "Anvilrage Patrol"},
            {id = 8901, name = "Anvilrage Reservist"},
            {id = 8893, name = "Anvilrage Soldier"},
            {id = 8890, name = "Anvilrage Warden"},
            {id = 12473, name = "Arcanite Dragonling"},
            {id = 8916, name = "Arena Spectator"},
            {id = 9541, name = "Blackbreath Crony"},
            {id = 8910, name = "Blazing Fireguard"},
            {id = 8921, name = "Bloodhound"},
            {id = 8922, name = "Bloodhound Mastiff"},
            {id = 8932, name = "Borer Beetle"},
            {id = 9178, name = "Burning Spirit"},
            {id = 8928, name = "Burrowing Thundersnout"},
            {id = 8933, name = "Cave Creeper"},
            {id = 9020, name = "Commander Gor'shak"},
            {id = 9680, name = "Crest Killer"},
            {id = 9445, name = "Dark Guard"},
            {id = 9438, name = "Dark Keeper Bethek"},
            {id = 9442, name = "Dark Keeper Ofgut"},
            {id = 9443, name = "Dark Keeper Pelver"},
            {id = 9439, name = "Dark Keeper Uggel"},
            {id = 9437, name = "Dark Keeper Vorfalk"},
            {id = 9441, name = "Dark Keeper Zimrel"},
            {id = 8927, name = "Dark Screecher"},
            {id = 8926, name = "Deep Stinger"},
            {id = 223265, name = "Delirious Ancient"},
            {id = 8900, name = "Doomforge Arcanasmith"},
            {id = 8897, name = "Doomforge Craftsman"},
            {id = 8899, name = "Doomforge Dragoon"},
            {id = 8925, name = "Dredge Worm"},
            {id = 9022, name = "Dughal Stormwing"},
            {id = 15549, name = "Elder Morndeep"},
            {id = 8909, name = "Fireguard"},
            {id = 8911, name = "Fireguard Destroyer"},
            {id = 224386, name = "Fireguard Destroyer"},
            {id = 16095, name = "Gnashjaw"},
            {id = 9545, name = "Grim Patron"},
            {id = 9547, name = "Guzzling Patron"},
            {id = 9554, name = "Hammered Patron"},
            {id = 10096, name = "High Justice Grimstone"},
            {id = 8982, name = "Ironhand Guardian"},
            {id = 9681, name = "Jaz"},
            {id = 9021, name = "Kharan Mighthammer"},
            {id = 16053, name = "Korv"},
            {id = 16049, name = "Lefty"},
            {id = 12944, name = "Lokhtos Darkbargainer"},
            {id = 16052, name = "Malgen Longspear"},
            {id = 9023, name = "Marshal Windsor"},
            {id = 9500, name = "Mistress Nagmara"},
            {id = 8908, name = "Molten War Golem"},
            {id = 9677, name = "Ograbisi"},
            {id = 9499, name = "Plugger Spazzring"},
            {id = 9503, name = "Private Rocknot"},
            {id = 8906, name = "Ragereaver Golem"},
            {id = 222531, name = "Ragged Traveler"},
            {id = 16054, name = "Rezznik"},
            {id = 9543, name = "Ribbly Screwspigot"},
            {id = 10043, name = "Ribbly's Crony"},
            {id = 16050, name = "Rotfang"},
            {id = 222530, name = "Rugged Traveler"},
            {id = 8902, name = "Shadowforge Citizen"},
            {id = 9956, name = "Shadowforge Flame Keeper"},
            {id = 8896, name = "Shadowforge Peasant"},
            {id = 8904, name = "Shadowforge Senator"},
            {id = 9678, name = "Shill Dinger"},
            {id = 268677, name = "Skeleton"},
            {id = 10116, name = "Slave"},
            {id = 16051, name = "Snokh Blackspine"},
            {id = 9436, name = "Spawn of Bael'Gar"},
            {id = 16059, name = "Theldren"},
            {id = 9679, name = "Tobias Seecher"},
            {id = 10117, name = "Tortured Slave"},
            {id = 8914, name = "Twilight Bodyguard"},
            {id = 8913, name = "Twilight Emissary"},
            {id = 8915, name = "Twilight's Hammer Ambassador"},
            {id = 9398, name = "Twilight's Hammer Executioner"},
            {id = 8912, name = "Twilight's Hammer Torturer"},
            {id = 16055, name = "Va'jashni"},
            {id = 16058, name = "Volida"},
            {id = 8905, name = "Warbringer Construct"},
            {id = 278644, name = "Warbringer Construct"},
            {id = 9476, name = "Watchman Doomgrip"},
            {id = 8920, name = "Weapon Technician"},
            {id = 8907, name = "Wrath Hammer Construct"},
        },
    },
}

-- NPC IDs from the Forever Blackrock Spire zone page; bosses from its dungeon journal.
local lowerBlackrockSpireRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 9196, name = "Highlord Omokk"},
            {id = 9236, name = "Shadow Hunter Vosh'gajin"},
            {id = 9237, name = "War Master Voone"},
            {id = 16080, name = "Mor Grayhoof"},
            {id = 10596, name = "Mother Smolderweb"},
            {id = 10584, name = "Urok Doomhowl"},
            {id = 9736, name = "Quartermaster Zigris"},
            {id = 10220, name = "Halycon"},
            {id = 10268, name = "Gizrul the Slavener"},
            {id = 9568, name = "Overlord Wyrmthalak"},
            {id = 9219, name = "Spirestone Butcher"},
            {id = 9218, name = "Spirestone Battle Lord"},
            {id = 9596, name = "Bannok Grimaxe"},
            {id = 10376, name = "Crystal Fang"},
        },
    },
    {
        heading = "Trash mobs (all wings)",
        npcs = {
            {id = 10740, name = "Awbee"},
            {id = 10257, name = "Bijou"},
            {id = 2110, name = "Black Rat"},
            {id = 10318, name = "Blackhand Assassin"},
            {id = 10742, name = "Blackhand Dragon Handler"},
            {id = 9817, name = "Blackhand Dreadweaver"},
            {id = 10317, name = "Blackhand Elite"},
            {id = 10316, name = "Blackhand Incarcerator"},
            {id = 10319, name = "Blackhand Iron Guard"},
            {id = 9818, name = "Blackhand Summoner"},
            {id = 10762, name = "Blackhand Thug"},
            {id = 9819, name = "Blackhand Veteran"},
            {id = 9693, name = "Bloodaxe Evoker"},
            {id = 9692, name = "Bloodaxe Raider"},
            {id = 9717, name = "Bloodaxe Summoner"},
            {id = 9583, name = "Bloodaxe Veteran"},
            {id = 9716, name = "Bloodaxe Warmonger"},
            {id = 9696, name = "Bloodaxe Worg"},
            {id = 10221, name = "Bloodaxe Worg Pup"},
            {id = 10263, name = "Burning Felguard"},
            {id = 10261, name = "Burning Felhound"},
            {id = 9708, name = "Burning Imp"},
            {id = 10447, name = "Chromatic Dragonspawn"},
            {id = 10814, name = "Chromatic Elite Guard"},
            {id = 10442, name = "Chromatic Whelp"},
            {id = 15560, name = "Elder Stonefort"},
            {id = 9261, name = "Firebrand Darkweaver"},
            {id = 9263, name = "Firebrand Dreadweaver"},
            {id = 9259, name = "Firebrand Grunt"},
            {id = 9262, name = "Firebrand Invoker"},
            {id = 9260, name = "Firebrand Legionnaire"},
            {id = 9264, name = "Firebrand Pyromancer"},
            {id = 9718, name = "Ghok Bashguud"},
            {id = 16042, name = "Lord Valthalak"},
            {id = 10162, name = "Lord Victor Nefarius"},
            {id = 10776, name = "Pip Quickwit"},
            {id = 10371, name = "Rage Talon Captain"},
            {id = 10366, name = "Rage Talon Dragon Guard"},
            {id = 9096, name = "Rage Talon Dragonspawn"},
            {id = 10372, name = "Rage Talon Fire Tongue"},
            {id = 10083, name = "Rage Talon Flamescale"},
            {id = 230775, name = "Rage Talon Quartermaster"},
            {id = 4076, name = "Roach"},
            {id = 10258, name = "Rookery Guardian"},
            {id = 10683, name = "Rookery Hatcher"},
            {id = 10161, name = "Rookery Whelp"},
            {id = 9045, name = "Scarshield Acolyte"},
            {id = 10299, name = "Scarshield Infiltrator"},
            {id = 9097, name = "Scarshield Legionnaire"},
            {id = 9258, name = "Scarshield Raider"},
            {id = 9098, name = "Scarshield Spellbinder"},
            {id = 9257, name = "Scarshield Warlock"},
            {id = 9416, name = "Scarshield Worg"},
            {id = 9267, name = "Smolderthorn Axe Thrower"},
            {id = 9268, name = "Smolderthorn Berserker"},
            {id = 9241, name = "Smolderthorn Headhunter"},
            {id = 9239, name = "Smolderthorn Mystic"},
            {id = 9269, name = "Smolderthorn Seer"},
            {id = 9265, name = "Smolderthorn Shadow Hunter"},
            {id = 9240, name = "Smolderthorn Shadow Priest"},
            {id = 9266, name = "Smolderthorn Witch Doctor"},
            {id = 16066, name = "Spectral Assassin"},
            {id = 10177, name = "Spire Scarab"},
            {id = 9701, name = "Spire Scorpid"},
            {id = 10374, name = "Spire Spider"},
            {id = 10375, name = "Spire Spiderling"},
            {id = 9197, name = "Spirestone Battle Mage"},
            {id = 9199, name = "Spirestone Enforcer"},
            {id = 9217, name = "Spirestone Lord Magus"},
            {id = 9198, name = "Spirestone Mystic"},
            {id = 9201, name = "Spirestone Ogre Magus"},
            {id = 9200, name = "Spirestone Reaver"},
            {id = 9216, name = "Spirestone Warlord"},
            {id = 16073, name = "Spirit of Lord Valthalak"},
            {id = 10680, name = "Summoned Blackhand Dreadweaver"},
            {id = 10681, name = "Summoned Blackhand Veteran"},
            {id = 10218, name = "Superior Healing Ward"},
            {id = 231050, name = "Syndicate Infiltrator"},
            {id = 10601, name = "Urok Enforcer"},
            {id = 10602, name = "Urok Ogre Magus"},
            {id = 10340, name = "Vaelastrasz the Red"},
            {id = 10799, name = "Warosh"},
        },
    },
}

-- NPC IDs from the Forever Blackrock Spire zone page; bosses from its dungeon journal.
local upperBlackrockSpireRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 9816, name = "Pyroguard Emberseer"},
            {id = 10264, name = "Solakar Flamewreath"},
            {id = 10899, name = "Goraluk Anvilcrack"},
            {id = 10339, name = "Gyth"},
            {id = 10429, name = "Warchief Rend Blackhand"},
            {id = 10430, name = "The Beast"},
            {id = 10363, name = "General Drakkisath"},
            {id = 10509, name = "Jed Runewatcher"},
        },
    },
    {
        heading = "Trash mobs (all wings)",
        npcs = {
            {id = 10740, name = "Awbee"},
            {id = 10257, name = "Bijou"},
            {id = 2110, name = "Black Rat"},
            {id = 10318, name = "Blackhand Assassin"},
            {id = 10742, name = "Blackhand Dragon Handler"},
            {id = 9817, name = "Blackhand Dreadweaver"},
            {id = 10317, name = "Blackhand Elite"},
            {id = 10316, name = "Blackhand Incarcerator"},
            {id = 10319, name = "Blackhand Iron Guard"},
            {id = 9818, name = "Blackhand Summoner"},
            {id = 10762, name = "Blackhand Thug"},
            {id = 9819, name = "Blackhand Veteran"},
            {id = 9693, name = "Bloodaxe Evoker"},
            {id = 9692, name = "Bloodaxe Raider"},
            {id = 9717, name = "Bloodaxe Summoner"},
            {id = 9583, name = "Bloodaxe Veteran"},
            {id = 9716, name = "Bloodaxe Warmonger"},
            {id = 9696, name = "Bloodaxe Worg"},
            {id = 10221, name = "Bloodaxe Worg Pup"},
            {id = 10263, name = "Burning Felguard"},
            {id = 10261, name = "Burning Felhound"},
            {id = 9708, name = "Burning Imp"},
            {id = 10447, name = "Chromatic Dragonspawn"},
            {id = 10814, name = "Chromatic Elite Guard"},
            {id = 10442, name = "Chromatic Whelp"},
            {id = 15560, name = "Elder Stonefort"},
            {id = 9261, name = "Firebrand Darkweaver"},
            {id = 9263, name = "Firebrand Dreadweaver"},
            {id = 9259, name = "Firebrand Grunt"},
            {id = 9262, name = "Firebrand Invoker"},
            {id = 9260, name = "Firebrand Legionnaire"},
            {id = 9264, name = "Firebrand Pyromancer"},
            {id = 9718, name = "Ghok Bashguud"},
            {id = 16042, name = "Lord Valthalak"},
            {id = 10162, name = "Lord Victor Nefarius"},
            {id = 10776, name = "Pip Quickwit"},
            {id = 10371, name = "Rage Talon Captain"},
            {id = 10366, name = "Rage Talon Dragon Guard"},
            {id = 9096, name = "Rage Talon Dragonspawn"},
            {id = 10372, name = "Rage Talon Fire Tongue"},
            {id = 10083, name = "Rage Talon Flamescale"},
            {id = 230775, name = "Rage Talon Quartermaster"},
            {id = 4076, name = "Roach"},
            {id = 10258, name = "Rookery Guardian"},
            {id = 10683, name = "Rookery Hatcher"},
            {id = 10161, name = "Rookery Whelp"},
            {id = 9045, name = "Scarshield Acolyte"},
            {id = 10299, name = "Scarshield Infiltrator"},
            {id = 9097, name = "Scarshield Legionnaire"},
            {id = 9258, name = "Scarshield Raider"},
            {id = 9098, name = "Scarshield Spellbinder"},
            {id = 9257, name = "Scarshield Warlock"},
            {id = 9416, name = "Scarshield Worg"},
            {id = 9267, name = "Smolderthorn Axe Thrower"},
            {id = 9268, name = "Smolderthorn Berserker"},
            {id = 9241, name = "Smolderthorn Headhunter"},
            {id = 9239, name = "Smolderthorn Mystic"},
            {id = 9269, name = "Smolderthorn Seer"},
            {id = 9265, name = "Smolderthorn Shadow Hunter"},
            {id = 9240, name = "Smolderthorn Shadow Priest"},
            {id = 9266, name = "Smolderthorn Witch Doctor"},
            {id = 16066, name = "Spectral Assassin"},
            {id = 10177, name = "Spire Scarab"},
            {id = 9701, name = "Spire Scorpid"},
            {id = 10374, name = "Spire Spider"},
            {id = 10375, name = "Spire Spiderling"},
            {id = 9197, name = "Spirestone Battle Mage"},
            {id = 9199, name = "Spirestone Enforcer"},
            {id = 9217, name = "Spirestone Lord Magus"},
            {id = 9198, name = "Spirestone Mystic"},
            {id = 9201, name = "Spirestone Ogre Magus"},
            {id = 9200, name = "Spirestone Reaver"},
            {id = 9216, name = "Spirestone Warlord"},
            {id = 16073, name = "Spirit of Lord Valthalak"},
            {id = 10680, name = "Summoned Blackhand Dreadweaver"},
            {id = 10681, name = "Summoned Blackhand Veteran"},
            {id = 10218, name = "Superior Healing Ward"},
            {id = 231050, name = "Syndicate Infiltrator"},
            {id = 10601, name = "Urok Enforcer"},
            {id = 10602, name = "Urok Ogre Magus"},
            {id = 10340, name = "Vaelastrasz the Red"},
            {id = 10799, name = "Warosh"},
        },
    },
}

-- NPC IDs from the Forever Blackmaw Hold zone page; bosses from rank (no journal entry; rare elites).
local blackmawHoldRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 247412, name = "Mopes"},
            {id = 250034, name = "Tunnelweb Matriarch"},
            {id = 269104, name = "Moontouched Wanderer"},
            {id = 269111, name = "Gortek the Apprentice"},
            {id = 269151, name = "Sabella No-Eyes"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 247237, name = "Blackmaw Berserker"},
            {id = 255394, name = "Blackmaw Champion"},
            {id = 277474, name = "Blackmaw Devotee"},
            {id = 258516, name = "Blackmaw Druid"},
            {id = 250027, name = "Blackmaw Headhunter"},
            {id = 258508, name = "Blackmaw Shaman"},
            {id = 258152, name = "Blackmaw Spearfisher"},
            {id = 250023, name = "Blackmaw Thrall"},
            {id = 258329, name = "Bloated Grizzly"},
            {id = 268834, name = "Bloodstarved Frenzy"},
            {id = 247198, name = "Bonesnout the Unbroken"},
            {id = 247996, name = "Clawbert"},
            {id = 258264, name = "Depraved Owlbeast"},
            {id = 248765, name = "Elder Bramblesnap"},
            {id = 247209, name = "Elder Shaman Bloodmane"},
            {id = 249065, name = "Ethereal Bear"},
            {id = 247249, name = "Felfire Imp"},
            {id = 248216, name = "Feral Spirit"},
            {id = 268865, name = "Festering Swarmer"},
            {id = 268878, name = "Flesh Maggot"},
            {id = 247206, name = "Impaan the Imprisoner"},
            {id = 268864, name = "Legashi Plaguebringer"},
            {id = 258668, name = "Legashi Ritualist"},
            {id = 255347, name = "Legashi Slayer"},
            {id = 247235, name = "Legashi Subjugator"},
            {id = 247248, name = "Legashi Summoner"},
            {id = 247231, name = "Unbound Spirit"},
            {id = 247234, name = "Varrox Bleakhoof"},
            {id = 247195, name = "Withermaw"},
        },
    },
}

-- NPC IDs from the Forever Dire Maul zone page; bosses from its dungeon journal.
local direMaulEastRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 14354, name = "Pusillin"},
            {id = 14327, name = "Lethtendris"},
            {id = 13280, name = "Hydrospawn"},
            {id = 11490, name = "Zevrim Thornhoof"},
            {id = 11492, name = "Alzzin the Wildshaper"},
            {id = 16097, name = "Isalien"},
        },
    },
    {
        heading = "Trash mobs (all wings)",
        npcs = {
            {id = 11460, name = "Alzzin's Minion"},
            {id = 14566, name = "Ancient Equine Spirit"},
            {id = 11480, name = "Arcane Aberration"},
            {id = 14400, name = "Arcane Feedback"},
            {id = 14399, name = "Arcane Torrent"},
            {id = 265155, name = "Barkskin Ancestor"},
            {id = 14370, name = "Cadaverous Worm"},
            {id = 13160, name = "Carrion Swarmer"},
            {id = 13285, name = "Death Lash"},
            {id = 14385, name = "Doomguard Minion"},
            {id = 14483, name = "Dread Guard"},
            {id = 14504, name = "Dreadsteed Spirit"},
            {id = 11471, name = "Eldreth Apparition"},
            {id = 14398, name = "Eldreth Darter"},
            {id = 11475, name = "Eldreth Phantasm"},
            {id = 11469, name = "Eldreth Seether"},
            {id = 11470, name = "Eldreth Sorcerer"},
            {id = 11473, name = "Eldreth Spectre"},
            {id = 11472, name = "Eldreth Spirit"},
            {id = 16098, name = "Empyrean"},
            {id = 14396, name = "Eye of Immol'thar"},
            {id = 16032, name = "Falrin Treeshaper"},
            {id = 13197, name = "Fel Lash"},
            {id = 14308, name = "Ferra"},
            {id = 13321, name = "Frog"},
            {id = 11441, name = "Gordok Brute"},
            {id = 14351, name = "Gordok Bushwacker"},
            {id = 11445, name = "Gordok Captain"},
            {id = 11444, name = "Gordok Mage-Lord"},
            {id = 13036, name = "Gordok Mastiff"},
            {id = 11450, name = "Gordok Reaver"},
            {id = 11446, name = "Gordok Spirit"},
            {id = 11448, name = "Gordok Warlock"},
            {id = 11466, name = "Highborne Summoner"},
            {id = 14350, name = "Hydroling"},
            {id = 11459, name = "Ironbark Protector"},
            {id = 14500, name = "J'eevee"},
            {id = 14338, name = "Knot Thimblejack"},
            {id = 14381, name = "Lorekeeper Javon"},
            {id = 14383, name = "Lorekeeper Kildrath"},
            {id = 14368, name = "Lorekeeper Lydros"},
            {id = 14382, name = "Lorekeeper Mykos"},
            {id = 14397, name = "Mana Burst"},
            {id = 11483, name = "Mana Remnant"},
            {id = 14122, name = "Massive Geyser"},
            {id = 14353, name = "Mizzle the Crafty"},
            {id = 14389, name = "Netherwalker"},
            {id = 11491, name = "Old Ironbark"},
            {id = 14303, name = "Petrified Guardian"},
            {id = 11458, name = "Petrified Treant"},
            {id = 13196, name = "Phase Lasher"},
            {id = 14349, name = "Pimgib"},
            {id = 11484, name = "Residual Monstrosity"},
            {id = 14690, name = "Revanchion"},
            {id = 11477, name = "Rotting Highborne"},
            {id = 14358, name = "Shen'dralar Ancient"},
            {id = 14371, name = "Shen'dralar Provisioner"},
            {id = 14364, name = "Shen'dralar Spirit"},
            {id = 14361, name = "Shen'dralar Wisp"},
            {id = 14369, name = "Shen'dralar Zealot"},
            {id = 11476, name = "Skeletal Highborne"},
            {id = 16093, name = "Spectral Stalker"},
            {id = 14386, name = "Wandering Eye of Kilrogg"},
            {id = 13021, name = "Warpwood Crusher"},
            {id = 11461, name = "Warpwood Guardian"},
            {id = 11465, name = "Warpwood Stomper"},
            {id = 11464, name = "Warpwood Tangler"},
            {id = 11462, name = "Warpwood Treant"},
            {id = 13022, name = "Whip Lasher"},
            {id = 11454, name = "Wildspawn Betrayer"},
            {id = 11455, name = "Wildspawn Felsworn"},
            {id = 11457, name = "Wildspawn Hellcaller"},
            {id = 13276, name = "Wildspawn Imp"},
            {id = 11452, name = "Wildspawn Rogue"},
            {id = 11451, name = "Wildspawn Satyr"},
            {id = 11456, name = "Wildspawn Shadowstalker"},
            {id = 11453, name = "Wildspawn Trickster"},
            {id = 14502, name = "Xorothian Dreadsteed"},
            {id = 14482, name = "Xorothian Imp"},
        },
    },
}

-- NPC IDs from the Forever Dire Maul zone page; bosses from its dungeon journal.
local direMaulWestRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 11489, name = "Tendris Warpwood"},
            {id = 11487, name = "Magister Kalendris"},
            {id = 11488, name = "Illyanna Ravenoak"},
            {id = 11496, name = "Immol'thar"},
            {id = 11486, name = "Prince Tortheldrin"},
            {id = 11467, name = "Tsu'zee"},
            {id = 14506, name = "Lord Hel'nurath"},
        },
    },
    {
        heading = "Trash mobs (all wings)",
        npcs = {
            {id = 11460, name = "Alzzin's Minion"},
            {id = 14566, name = "Ancient Equine Spirit"},
            {id = 11480, name = "Arcane Aberration"},
            {id = 14400, name = "Arcane Feedback"},
            {id = 14399, name = "Arcane Torrent"},
            {id = 265155, name = "Barkskin Ancestor"},
            {id = 14370, name = "Cadaverous Worm"},
            {id = 13160, name = "Carrion Swarmer"},
            {id = 13285, name = "Death Lash"},
            {id = 14385, name = "Doomguard Minion"},
            {id = 14483, name = "Dread Guard"},
            {id = 14504, name = "Dreadsteed Spirit"},
            {id = 11471, name = "Eldreth Apparition"},
            {id = 14398, name = "Eldreth Darter"},
            {id = 11475, name = "Eldreth Phantasm"},
            {id = 11469, name = "Eldreth Seether"},
            {id = 11470, name = "Eldreth Sorcerer"},
            {id = 11473, name = "Eldreth Spectre"},
            {id = 11472, name = "Eldreth Spirit"},
            {id = 16098, name = "Empyrean"},
            {id = 14396, name = "Eye of Immol'thar"},
            {id = 16032, name = "Falrin Treeshaper"},
            {id = 13197, name = "Fel Lash"},
            {id = 14308, name = "Ferra"},
            {id = 13321, name = "Frog"},
            {id = 11441, name = "Gordok Brute"},
            {id = 14351, name = "Gordok Bushwacker"},
            {id = 11445, name = "Gordok Captain"},
            {id = 11444, name = "Gordok Mage-Lord"},
            {id = 13036, name = "Gordok Mastiff"},
            {id = 11450, name = "Gordok Reaver"},
            {id = 11446, name = "Gordok Spirit"},
            {id = 11448, name = "Gordok Warlock"},
            {id = 11466, name = "Highborne Summoner"},
            {id = 14350, name = "Hydroling"},
            {id = 11459, name = "Ironbark Protector"},
            {id = 14500, name = "J'eevee"},
            {id = 14338, name = "Knot Thimblejack"},
            {id = 14381, name = "Lorekeeper Javon"},
            {id = 14383, name = "Lorekeeper Kildrath"},
            {id = 14368, name = "Lorekeeper Lydros"},
            {id = 14382, name = "Lorekeeper Mykos"},
            {id = 14397, name = "Mana Burst"},
            {id = 11483, name = "Mana Remnant"},
            {id = 14122, name = "Massive Geyser"},
            {id = 14353, name = "Mizzle the Crafty"},
            {id = 14389, name = "Netherwalker"},
            {id = 11491, name = "Old Ironbark"},
            {id = 14303, name = "Petrified Guardian"},
            {id = 11458, name = "Petrified Treant"},
            {id = 13196, name = "Phase Lasher"},
            {id = 14349, name = "Pimgib"},
            {id = 11484, name = "Residual Monstrosity"},
            {id = 14690, name = "Revanchion"},
            {id = 11477, name = "Rotting Highborne"},
            {id = 14358, name = "Shen'dralar Ancient"},
            {id = 14371, name = "Shen'dralar Provisioner"},
            {id = 14364, name = "Shen'dralar Spirit"},
            {id = 14361, name = "Shen'dralar Wisp"},
            {id = 14369, name = "Shen'dralar Zealot"},
            {id = 11476, name = "Skeletal Highborne"},
            {id = 16093, name = "Spectral Stalker"},
            {id = 14386, name = "Wandering Eye of Kilrogg"},
            {id = 13021, name = "Warpwood Crusher"},
            {id = 11461, name = "Warpwood Guardian"},
            {id = 11465, name = "Warpwood Stomper"},
            {id = 11464, name = "Warpwood Tangler"},
            {id = 11462, name = "Warpwood Treant"},
            {id = 13022, name = "Whip Lasher"},
            {id = 11454, name = "Wildspawn Betrayer"},
            {id = 11455, name = "Wildspawn Felsworn"},
            {id = 11457, name = "Wildspawn Hellcaller"},
            {id = 13276, name = "Wildspawn Imp"},
            {id = 11452, name = "Wildspawn Rogue"},
            {id = 11451, name = "Wildspawn Satyr"},
            {id = 11456, name = "Wildspawn Shadowstalker"},
            {id = 11453, name = "Wildspawn Trickster"},
            {id = 14502, name = "Xorothian Dreadsteed"},
            {id = 14482, name = "Xorothian Imp"},
        },
    },
}

-- NPC IDs from the Forever Dire Maul zone page; bosses from its dungeon journal.
local direMaulNorthRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 14326, name = "Guard Mol'dar"},
            {id = 14322, name = "Stomper Kreeg"},
            {id = 14321, name = "Guard Fengus"},
            {id = 14323, name = "Guard Slip'kik"},
            {id = 14325, name = "Captain Kromcrush"},
            {id = 11501, name = "King Gordok"},
            {id = 14324, name = "Cho'Rush the Observer"},
        },
    },
    {
        heading = "Trash mobs (all wings)",
        npcs = {
            {id = 11460, name = "Alzzin's Minion"},
            {id = 14566, name = "Ancient Equine Spirit"},
            {id = 11480, name = "Arcane Aberration"},
            {id = 14400, name = "Arcane Feedback"},
            {id = 14399, name = "Arcane Torrent"},
            {id = 265155, name = "Barkskin Ancestor"},
            {id = 14370, name = "Cadaverous Worm"},
            {id = 13160, name = "Carrion Swarmer"},
            {id = 13285, name = "Death Lash"},
            {id = 14385, name = "Doomguard Minion"},
            {id = 14483, name = "Dread Guard"},
            {id = 14504, name = "Dreadsteed Spirit"},
            {id = 11471, name = "Eldreth Apparition"},
            {id = 14398, name = "Eldreth Darter"},
            {id = 11475, name = "Eldreth Phantasm"},
            {id = 11469, name = "Eldreth Seether"},
            {id = 11470, name = "Eldreth Sorcerer"},
            {id = 11473, name = "Eldreth Spectre"},
            {id = 11472, name = "Eldreth Spirit"},
            {id = 16098, name = "Empyrean"},
            {id = 14396, name = "Eye of Immol'thar"},
            {id = 16032, name = "Falrin Treeshaper"},
            {id = 13197, name = "Fel Lash"},
            {id = 14308, name = "Ferra"},
            {id = 13321, name = "Frog"},
            {id = 11441, name = "Gordok Brute"},
            {id = 14351, name = "Gordok Bushwacker"},
            {id = 11445, name = "Gordok Captain"},
            {id = 11444, name = "Gordok Mage-Lord"},
            {id = 13036, name = "Gordok Mastiff"},
            {id = 11450, name = "Gordok Reaver"},
            {id = 11446, name = "Gordok Spirit"},
            {id = 11448, name = "Gordok Warlock"},
            {id = 11466, name = "Highborne Summoner"},
            {id = 14350, name = "Hydroling"},
            {id = 11459, name = "Ironbark Protector"},
            {id = 14500, name = "J'eevee"},
            {id = 14338, name = "Knot Thimblejack"},
            {id = 14381, name = "Lorekeeper Javon"},
            {id = 14383, name = "Lorekeeper Kildrath"},
            {id = 14368, name = "Lorekeeper Lydros"},
            {id = 14382, name = "Lorekeeper Mykos"},
            {id = 14397, name = "Mana Burst"},
            {id = 11483, name = "Mana Remnant"},
            {id = 14122, name = "Massive Geyser"},
            {id = 14353, name = "Mizzle the Crafty"},
            {id = 14389, name = "Netherwalker"},
            {id = 11491, name = "Old Ironbark"},
            {id = 14303, name = "Petrified Guardian"},
            {id = 11458, name = "Petrified Treant"},
            {id = 13196, name = "Phase Lasher"},
            {id = 14349, name = "Pimgib"},
            {id = 11484, name = "Residual Monstrosity"},
            {id = 14690, name = "Revanchion"},
            {id = 11477, name = "Rotting Highborne"},
            {id = 14358, name = "Shen'dralar Ancient"},
            {id = 14371, name = "Shen'dralar Provisioner"},
            {id = 14364, name = "Shen'dralar Spirit"},
            {id = 14361, name = "Shen'dralar Wisp"},
            {id = 14369, name = "Shen'dralar Zealot"},
            {id = 11476, name = "Skeletal Highborne"},
            {id = 16093, name = "Spectral Stalker"},
            {id = 14386, name = "Wandering Eye of Kilrogg"},
            {id = 13021, name = "Warpwood Crusher"},
            {id = 11461, name = "Warpwood Guardian"},
            {id = 11465, name = "Warpwood Stomper"},
            {id = 11464, name = "Warpwood Tangler"},
            {id = 11462, name = "Warpwood Treant"},
            {id = 13022, name = "Whip Lasher"},
            {id = 11454, name = "Wildspawn Betrayer"},
            {id = 11455, name = "Wildspawn Felsworn"},
            {id = 11457, name = "Wildspawn Hellcaller"},
            {id = 13276, name = "Wildspawn Imp"},
            {id = 11452, name = "Wildspawn Rogue"},
            {id = 11451, name = "Wildspawn Satyr"},
            {id = 11456, name = "Wildspawn Shadowstalker"},
            {id = 11453, name = "Wildspawn Trickster"},
            {id = 14502, name = "Xorothian Dreadsteed"},
            {id = 14482, name = "Xorothian Imp"},
        },
    },
}

-- NPC IDs from the Forever The Shapers Terrace zone page; bosses from rank (no journal entry; rare elites).
local shapersTerraceRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 253201, name = "Titanosaur"},
            {id = 261813, name = "Venomridge"},
            {id = 261812, name = "Thunderhoof"},
            {id = 262127, name = "Direhorn Matriarch"},
            {id = 261974, name = "Cinder"},
            {id = 262081, name = "Bolt"},
            {id = 262297, name = "Snowtalon"},
            {id = 253218, name = "Izha'Rel"},
            {id = 261811, name = "Tor'Rel"},
            {id = 261809, name = "Nanaya"},
            {id = 272561, name = "Vitrix"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 261774, name = "Azurepetal Flayer"},
            {id = 261968, name = "Azurepetal Sporecaller"},
            {id = 261770, name = "Azurepetal Trapper"},
            {id = 262081, name = "Bolt"},
            {id = 261974, name = "Cinder"},
            {id = 262682, name = "Creeping Sludge"},
            {id = 261749, name = "Devilsaur"},
            {id = 261752, name = "Devilsaur"},
            {id = 261771, name = "Diemetradon"},
            {id = 262127, name = "Direhorn Matriarch"},
            {id = 262300, name = "Eastgrotto Dweller"},
            {id = 262299, name = "Eastgrotto Gorilla"},
            {id = 262301, name = "Eastgrotto Silverback"},
            {id = 262188, name = "Emberleaf Flayer"},
            {id = 262190, name = "Emberleaf Germinator"},
            {id = 262191, name = "Emberleaf Scorcher"},
            {id = 262164, name = "Emerald Flayer"},
            {id = 262168, name = "Emerald Harvester"},
            {id = 262166, name = "Emerald Overgrowth"},
            {id = 261786, name = "Ironhide Ravasaur"},
            {id = 272318, name = "Living Blaze"},
            {id = 272321, name = "Noxious Flayer"},
            {id = 261785, name = "Plated Stegodon"},
            {id = 272320, name = "Purified Horror"},
            {id = 262197, name = "Quickpetal Flayer"},
            {id = 261780, name = "Quickpetal Lasher"},
            {id = 262115, name = "Ravasaur Assassin"},
            {id = 262687, name = "Ravasaur Assassin"},
            {id = 253214, name = "Ravasaur Hunter"},
            {id = 253215, name = "Ravasaur Matriarch"},
            {id = 261934, name = "Ravasaur Stalker"},
            {id = 262114, name = "Ravasaur Trapper"},
            {id = 262685, name = "Ravasaur Trapper"},
            {id = 262697, name = "Ravasaur Trapper"},
            {id = 272319, name = "Scorching Elemental"},
            {id = 262684, name = "Seeping Slime"},
            {id = 262297, name = "Snowtalon"},
            {id = 261784, name = "Spiked Stegodon"},
            {id = 262117, name = "Stegodon Young"},
            {id = 272317, name = "Stone Guardian"},
            {id = 261781, name = "Tar Crawler"},
            {id = 261782, name = "Tar Hunter"},
            {id = 261773, name = "Tar Lurker"},
            {id = 261779, name = "Tar Walker"},
            {id = 261783, name = "Thunderstomp Stegodon"},
            {id = 261750, name = "Tyranosaur"},
        },
    },
}

-- NPC IDs from the Forever Scholomance zone page; bosses from its dungeon journal.
local scholomanceRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 14861, name = "Blood Steward of Kirtonos"},
            {id = 10506, name = "Kirtonos the Herald"},
            {id = 10503, name = "Jandice Barov"},
            {id = 11622, name = "Rattlegore"},
            {id = 10433, name = "Marduk Blackpool"},
            {id = 10432, name = "Vectus"},
            {id = 10508, name = "Ras Frostwhisper"},
            {id = 16118, name = "Kormok"},
            {id = 10505, name = "Instructor Malicia"},
            {id = 11261, name = "Doctor Theolen Krastinov"},
            {id = 10901, name = "Lorekeeper Polkelt"},
            {id = 10507, name = "The Ravenian"},
            {id = 10504, name = "Lord Alexei Barov"},
            {id = 10502, name = "Lady Illucia Barov"},
            {id = 1853, name = "Darkmaster Gandling"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 14518, name = "Aspect of Banality"},
            {id = 14519, name = "Aspect of Corruption"},
            {id = 14520, name = "Aspect of Malice"},
            {id = 14521, name = "Aspect of Shadow"},
            {id = 14514, name = "Banal Spirit"},
            {id = 16120, name = "Bone Mage"},
            {id = 16119, name = "Bone Minion"},
            {id = 14512, name = "Corrupted Spirit"},
            {id = 14568, name = "Darkreaver's Fallen Charger"},
            {id = 14516, name = "Death Knight Darkreaver"},
            {id = 10495, name = "Diseased Ghoul"},
            {id = 11258, name = "Frail Skeleton"},
            {id = 11439, name = "Illusion of Jandice Barov"},
            {id = 14500, name = "J'eevee"},
            {id = 14695, name = "Lord Blackwood"},
            {id = 14513, name = "Malicious Spirit"},
            {id = 11551, name = "Necrofiend"},
            {id = 10678, name = "Plagued Hatchling"},
            {id = 10481, name = "Reanimated Corpse"},
            {id = 10485, name = "Risen Aberration"},
            {id = 10491, name = "Risen Bonewarder"},
            {id = 10488, name = "Risen Construct"},
            {id = 10489, name = "Risen Guard"},
            {id = 11598, name = "Risen Guardian"},
            {id = 10482, name = "Risen Lackey"},
            {id = 10487, name = "Risen Protector"},
            {id = 10486, name = "Risen Warrior"},
            {id = 10471, name = "Scholomance Acolyte"},
            {id = 10469, name = "Scholomance Adept"},
            {id = 11582, name = "Scholomance Dark Summoner"},
            {id = 11257, name = "Scholomance Handler"},
            {id = 10476, name = "Scholomance Necrolyte"},
            {id = 10477, name = "Scholomance Necromancer"},
            {id = 10470, name = "Scholomance Neophyte"},
            {id = 10472, name = "Scholomance Occultist"},
            {id = 10475, name = "Scholomance Student"},
            {id = 14511, name = "Shadowed Spirit"},
            {id = 11263, name = "Spectral Projection"},
            {id = 10499, name = "Spectral Researcher"},
            {id = 10500, name = "Spectral Teacher"},
            {id = 10498, name = "Spectral Tutor"},
            {id = 10478, name = "Splintered Skeleton"},
            {id = 10480, name = "Unstable Corpse"},
        },
    },
}

-- NPC IDs from the Forever Stratholme zone page; bosses from its dungeon journal.
local stratholmeLivingRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 11058, name = "Ezra Grimm"},
            {id = 10516, name = "The Unforgiven"},
            {id = 11143, name = "Postmaster Malown"},
            {id = 10808, name = "Timmy the Cruel"},
            {id = 11032, name = "Malor the Zealous"},
            {id = 10997, name = "Cannon Master Willey"},
            {id = 10811, name = "Archivist Galford"},
            {id = 10813, name = "Balnazzar"},
            {id = 10812, name = "Grand Crusader Dathrohan"},
            {id = 10393, name = "Skul"},
            {id = 10558, name = "Hearthsinger Forresten"},
        },
    },
    {
        heading = "Trash mobs (all wings)",
        npcs = {
            {id = 10415, name = "Ash'ari Crystal"},
            {id = 16387, name = "Atiesh"},
            {id = 10917, name = "Aurius"},
            {id = 14684, name = "Balzaphon"},
            {id = 10697, name = "Bile Slime"},
            {id = 10416, name = "Bile Spewer"},
            {id = 10394, name = "Black Guard Sentry"},
            {id = 11121, name = "Black Guard Swordsmith"},
            {id = 10383, name = "Broken Cadaver"},
            {id = 10425, name = "Crimson Battle Mage"},
            {id = 10419, name = "Crimson Conjuror"},
            {id = 10421, name = "Crimson Defender"},
            {id = 10424, name = "Crimson Gallant"},
            {id = 10418, name = "Crimson Guardsman"},
            {id = 11120, name = "Crimson Hammersmith"},
            {id = 10420, name = "Crimson Initiate"},
            {id = 10426, name = "Crimson Inquisitor"},
            {id = 11043, name = "Crimson Monk"},
            {id = 10423, name = "Crimson Priest"},
            {id = 11054, name = "Crimson Rifleman"},
            {id = 10422, name = "Crimson Sorcerer"},
            {id = 10413, name = "Crypt Beast"},
            {id = 10412, name = "Crypt Crawler"},
            {id = 10577, name = "Crypt Scarab"},
            {id = 15607, name = "Elder Farwhisper"},
            {id = 10411, name = "Eye of Naxxramas"},
            {id = 10407, name = "Fleshflayer Ghoul"},
            {id = 10385, name = "Ghostly Citizen"},
            {id = 10406, name = "Ghoul Ravener"},
            {id = 16101, name = "Jarien"},
            {id = 243056, name = "Knight Farris"},
            {id = 243057, name = "Knight Stearn"},
            {id = 243250, name = "Knight-Captain Caldoran"},
            {id = 243252, name = "Leonid Barthalomew"},
            {id = 243393, name = "Leonid Barthalomew the Revered"},
            {id = 243331, name = "Liliana Barthalomew"},
            {id = 10382, name = "Mangled Cadaver"},
            {id = 12426, name = "Masterwork Target Dummy"},
            {id = 11197, name = "Mindless Skeleton"},
            {id = 11030, name = "Mindless Undead"},
            {id = 10414, name = "Patchwork Horror"},
            {id = 227511, name = "Pedestal"},
            {id = 243332, name = "Percival Barthalomew"},
            {id = 10405, name = "Plague Ghoul"},
            {id = 10461, name = "Plagued Insect"},
            {id = 10536, name = "Plagued Maggot"},
            {id = 10441, name = "Plagued Rat"},
            {id = 10381, name = "Ravaged Cadaver"},
            {id = 11122, name = "Restless Soul"},
            {id = 10408, name = "Rockwing Gargoyle"},
            {id = 10409, name = "Rockwing Screecher"},
            {id = 10463, name = "Shrieking Banshee"},
            {id = 10391, name = "Skeletal Berserker"},
            {id = 10390, name = "Skeletal Guardian"},
            {id = 8477, name = "Skeletal Servant"},
            {id = 16102, name = "Sothos"},
            {id = 10384, name = "Spectral Citizen"},
            {id = 16103, name = "Spirit of Jarien"},
            {id = 16104, name = "Spirit of Sothos"},
            {id = 10388, name = "Spiteful Phantom"},
            {id = 11082, name = "Stratholme Courier"},
            {id = 10955, name = "Summoned Water Elemental"},
            {id = 10399, name = "Thuzadin Acolyte"},
            {id = 10400, name = "Thuzadin Necromancer"},
            {id = 10398, name = "Thuzadin Shadowcaster"},
            {id = 11142, name = "Undead Postman"},
            {id = 10876, name = "Undead Scarab"},
            {id = 10387, name = "Vengeful Phantom"},
            {id = 10417, name = "Venom Belcher"},
            {id = 10464, name = "Wailing Banshee"},
            {id = 10389, name = "Wrath Phantom"},
            {id = 16031, name = "Ysida Harmon"},
        },
    },
}

-- NPC IDs from the Forever Stratholme zone page; bosses from its dungeon journal.
local stratholmeUndeadRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 10435, name = "Magistrate Barthilas"},
            {id = 10437, name = "Nerub'enkan"},
            {id = 10436, name = "Baroness Anastari"},
            {id = 10438, name = "Maleki the Pallid"},
            {id = 10439, name = "Ramstein the Gorger"},
            {id = 10440, name = "Baron Rivendare"},
            {id = 10809, name = "Stonespine"},
        },
    },
    {
        heading = "Trash mobs (all wings)",
        npcs = {
            {id = 10415, name = "Ash'ari Crystal"},
            {id = 16387, name = "Atiesh"},
            {id = 10917, name = "Aurius"},
            {id = 14684, name = "Balzaphon"},
            {id = 10697, name = "Bile Slime"},
            {id = 10416, name = "Bile Spewer"},
            {id = 10394, name = "Black Guard Sentry"},
            {id = 11121, name = "Black Guard Swordsmith"},
            {id = 10383, name = "Broken Cadaver"},
            {id = 10425, name = "Crimson Battle Mage"},
            {id = 10419, name = "Crimson Conjuror"},
            {id = 10421, name = "Crimson Defender"},
            {id = 10424, name = "Crimson Gallant"},
            {id = 10418, name = "Crimson Guardsman"},
            {id = 11120, name = "Crimson Hammersmith"},
            {id = 10420, name = "Crimson Initiate"},
            {id = 10426, name = "Crimson Inquisitor"},
            {id = 11043, name = "Crimson Monk"},
            {id = 10423, name = "Crimson Priest"},
            {id = 11054, name = "Crimson Rifleman"},
            {id = 10422, name = "Crimson Sorcerer"},
            {id = 10413, name = "Crypt Beast"},
            {id = 10412, name = "Crypt Crawler"},
            {id = 10577, name = "Crypt Scarab"},
            {id = 15607, name = "Elder Farwhisper"},
            {id = 10411, name = "Eye of Naxxramas"},
            {id = 10407, name = "Fleshflayer Ghoul"},
            {id = 10385, name = "Ghostly Citizen"},
            {id = 10406, name = "Ghoul Ravener"},
            {id = 16101, name = "Jarien"},
            {id = 243056, name = "Knight Farris"},
            {id = 243057, name = "Knight Stearn"},
            {id = 243250, name = "Knight-Captain Caldoran"},
            {id = 243252, name = "Leonid Barthalomew"},
            {id = 243393, name = "Leonid Barthalomew the Revered"},
            {id = 243331, name = "Liliana Barthalomew"},
            {id = 10382, name = "Mangled Cadaver"},
            {id = 12426, name = "Masterwork Target Dummy"},
            {id = 11197, name = "Mindless Skeleton"},
            {id = 11030, name = "Mindless Undead"},
            {id = 10414, name = "Patchwork Horror"},
            {id = 227511, name = "Pedestal"},
            {id = 243332, name = "Percival Barthalomew"},
            {id = 10405, name = "Plague Ghoul"},
            {id = 10461, name = "Plagued Insect"},
            {id = 10536, name = "Plagued Maggot"},
            {id = 10441, name = "Plagued Rat"},
            {id = 10381, name = "Ravaged Cadaver"},
            {id = 11122, name = "Restless Soul"},
            {id = 10408, name = "Rockwing Gargoyle"},
            {id = 10409, name = "Rockwing Screecher"},
            {id = 10463, name = "Shrieking Banshee"},
            {id = 10391, name = "Skeletal Berserker"},
            {id = 10390, name = "Skeletal Guardian"},
            {id = 8477, name = "Skeletal Servant"},
            {id = 16102, name = "Sothos"},
            {id = 10384, name = "Spectral Citizen"},
            {id = 16103, name = "Spirit of Jarien"},
            {id = 16104, name = "Spirit of Sothos"},
            {id = 10388, name = "Spiteful Phantom"},
            {id = 11082, name = "Stratholme Courier"},
            {id = 10955, name = "Summoned Water Elemental"},
            {id = 10399, name = "Thuzadin Acolyte"},
            {id = 10400, name = "Thuzadin Necromancer"},
            {id = 10398, name = "Thuzadin Shadowcaster"},
            {id = 11142, name = "Undead Postman"},
            {id = 10876, name = "Undead Scarab"},
            {id = 10387, name = "Vengeful Phantom"},
            {id = 10417, name = "Venom Belcher"},
            {id = 10464, name = "Wailing Banshee"},
            {id = 10389, name = "Wrath Phantom"},
            {id = 16031, name = "Ysida Harmon"},
        },
    },
}

-- Bosses from the City of Dalaran dungeon journal; no trash data has been saved yet.
local cityOfDalaranRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 247126, name = "Atrexis the Grave Knight"},
            {id = 245999, name = "Arcane Anomaly"},
            {id = 246016, name = "Arcanic Enigma"},
            {id = 246017, name = "Unstable Sentinel"},
            {id = 246008, name = "Mana Devourer"},
            {id = 246003, name = "Fel Ancient"},
            {id = 247032, name = "Lyn the Ignored"},
            {id = 246020, name = "Shade of the Archmage"},
        },
    },
}

local onyxiasLairRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 10184, name = "Onyxia"},
        },
    },
}

local hyjalSummitRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 249787, name = "Anara Chillwind"},
            {id = 249790, name = "Bandalar, Summit Guardian"},
            {id = 263564, name = "Time-Lost Battalion"},
            {id = 250070, name = "Old Gloomlurker"},
            {id = 250074, name = "Tracker Stillwind"},
            {id = 250076, name = "Ancient of Decay"},
            {id = 250077, name = "Kathris the Haunted"},
            {id = 250078, name = "Nythus the Dreambound"},
            {id = 250079, name = "The Wild King"},
            {id = 250082, name = "Council of Thorns"},
            {id = 250075, name = "Gharalis the Abyssal"},
            {id = 253861, name = "Elder Minderel"},
            {id = 257638, name = "Sylvestris Dusksong"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 8776, name = "Emerald Dragon Whelp"},
            {id = 8836, name = "Battle Chicken"},
            {id = 10718, name = "Shahram"},
            {id = 11200, name = "Summoned Skeleton"},
            {id = 11859, name = "Doomguard"},
            {id = 12257, name = "Mechanical Yeti"},
            {id = 12426, name = "Masterwork Target Dummy"},
            {id = 15214, name = "Invisible Stalker"},
            {id = 249823, name = "Treant"},
            {id = 250073, name = "Ala'ro"},
            {id = 250079, name = "Valdrus Blackthorne"},
            {id = 250080, name = "Basaltus"},
            {id = 250081, name = "Vaelorian"},
            {id = 250083, name = "Lady Starsong"},
            {id = 250084, name = "Baelin Ashleaf"},
            {id = 250085, name = "Mave Whisperwind"},
            {id = 253745, name = "Steelbark Ancient"},
            {id = 254160, name = "Huntress Aelandra"},
            {id = 254161, name = "Huntress Sylandris"},
            {id = 254472, name = "Kathris"},
            {id = 256461, name = "Hydra"},
            {id = 256470, name = "Ancient Protector"},
            {id = 256477, name = "Druid of the Talon"},
            {id = 256478, name = "Druid of the Claw"},
            {id = 256479, name = "Snow Giant"},
            {id = 256480, name = "Mountain Giant"},
            {id = 256481, name = "Blackthorne Sentinel"},
            {id = 256490, name = "Blackthorne Huntress"},
            {id = 256500, name = "Elder Shardtooth"},
            {id = 256502, name = "Frostsaber"},
            {id = 256503, name = "Elder Nightsaber"},
            {id = 256506, name = "Blackthorne Ranger"},
            {id = 256654, name = "Wild Spirit"},
            {id = 256819, name = "Fragmented Soul"},
            {id = 257210, name = "Crushing Bramble"},
            {id = 257495, name = "Mist-Forgotten Horror"},
            {id = 260779, name = "Ancient Protector"},
            {id = 260786, name = "Stone Giant"},
            {id = 260787, name = "Elder Frostsaber"},
            {id = 261790, name = "Astraea"},
            {id = 262443, name = "Underdusk Frenzy"},
            {id = 262445, name = "Ancient Crocolisk"},
            {id = 263294, name = "Priestess of the Moon"},
            {id = 263298, name = "Dryad"},
            {id = 263338, name = "Rotting Keeper"},
            {id = 263407, name = "Spectral Mauler"},
            {id = 263450, name = "Mistborn Ravager"},
            {id = 264006, name = "Arcane Bloom Stalker"},
            {id = 264133, name = "Huntress"},
            {id = 264134, name = "Dryad"},
            {id = 264135, name = "Druid of the Claw"},
            {id = 264137, name = "Archer"},
            {id = 264138, name = "Treant Sapling"},
            {id = 264192, name = "Ghoul"},
            {id = 264193, name = "Banshee"},
            {id = 264850, name = "Hawk"},
            {id = 265016, name = "Seeping Wretch"},
            {id = 265018, name = "Sunless Atrocity"},
            {id = 265113, name = "Foglurker"},
            {id = 265236, name = "Freezing Trap"},
            {id = 265265, name = "Howling Matriarch"},
            {id = 265271, name = "Blackthorne Sentinel"},
            {id = 265272, name = "Blackthorne Ranger"},
            {id = 265462, name = "Umbral Void"},
            {id = 265464, name = "Anara Chillwind"},
            {id = 266025, name = "Rat Familiar"},
            {id = 268677, name = "Skeleton"},
            {id = 268744, name = "Frog Familiar"},
            {id = 269795, name = "Deception"},
            {id = 269862, name = "Onyxia Whelpling"},
            {id = 270731, name = "Blackthorne Sentinel"},
            {id = 270764, name = "Druid of the Talon"},
            {id = 270765, name = "Druid of the Claw"},
            {id = 272012, name = "Cat Familiar"},
            {id = 274411, name = "Fungus"},
            {id = 275929, name = "Treant"},
            {id = 276773, name = "Crypt Fiend"},
            {id = 276774, name = "Crypt Scarab"},
            {id = 276781, name = "Abomination"},
            {id = 276806, name = "Giant Infernal"},
            {id = 277865, name = "Wind"},
            {id = 278025, name = "Jereman"},
        },
    },
}

local theBarrowDeepsRoster = {
    {
        heading = "Bosses",
        npcs = {
            {id = 259867, name = "Chillhowl"},
            {id = 259902, name = "Khalith the Dreadspinner"},
            {id = 259907, name = "Amethrax"},
            {id = 259905, name = "Ravus"},
            {id = 259906, name = "Darlissa"},
            {id = 259904, name = "Elder Tangleclaw"},
            {id = 259866, name = "Well of Sorrow"},
            {id = 259911, name = "Del'lynar Songwood"},
            {id = 259912, name = "Sonya Darkhallow"},
        },
    },
    {
        heading = "Trash mobs",
        npcs = {
            {id = 8776, name = "Emerald Dragon Whelp"},
            {id = 8836, name = "Battle Chicken"},
            {id = 11200, name = "Summoned Skeleton"},
            {id = 12257, name = "Mechanical Yeti"},
            {id = 260151, name = "Hoarfrost Revenant"},
            {id = 260152, name = "Frost Elemental"},
            {id = 260154, name = "Frost Giant"},
            {id = 260433, name = "Fungal Abomination"},
            {id = 260451, name = "Forlorn Sentinel"},
            {id = 260452, name = "Phantom Druid"},
            {id = 260455, name = "Doomed Naturalist"},
            {id = 260456, name = "Spectral Wildkin"},
            {id = 260574, name = "Deathvenom Spiderling"},
            {id = 260575, name = "Deathvenom Spider"},
            {id = 261108, name = "Avatar of Vengeance"},
            {id = 264530, name = "Spirit of Vengeance"},
            {id = 264850, name = "Hawk"},
            {id = 264891, name = "Corrupted Tear"},
            {id = 265648, name = "Blistering Carbuncle"},
            {id = 265694, name = "Deathvenom Crawler"},
            {id = 265713, name = "Fungal Brute"},
            {id = 265728, name = "Arcane Image"},
            {id = 266586, name = "Deepfrost Weaver"},
            {id = 266590, name = "Deepscar Yeti"},
            {id = 266592, name = "Deepscar Wendigo"},
            {id = 266595, name = "Deepscar Seer"},
            {id = 266598, name = "Deepscar Brute"},
            {id = 266605, name = "Deepfrost Matriarch"},
            {id = 266607, name = "Deepfrost Spiderling"},
            {id = 266749, name = "Ice Elemental"},
            {id = 267527, name = "Blackmaw Totemic"},
            {id = 267528, name = "Blackmaw Avenger"},
            {id = 267530, name = "Blackmaw Augur"},
            {id = 267531, name = "Blackmaw Defender"},
            {id = 267532, name = "Blackmaw Shaman"},
            {id = 267533, name = "Blackmaw Warrior"},
            {id = 267535, name = "Blackmaw Ursa"},
            {id = 267629, name = "Raging Rumbler"},
            {id = 267799, name = "Blackmaw Hunter"},
            {id = 267834, name = "Crystal Revenant"},
            {id = 267967, name = "Vor'danaar Huntress"},
            {id = 267968, name = "Vor'danaar Sentinel"},
            {id = 267969, name = "Vor'danaar Priestess"},
            {id = 267979, name = "Vor'danaar Sentry"},
            {id = 268017, name = "Vor'danaar Wildkin"},
            {id = 268252, name = "Nightsaber"},
            {id = 268677, name = "Skeleton"},
            {id = 269090, name = "Hungering Felhound"},
            {id = 269795, name = "Deception"},
            {id = 271308, name = "Broodweaver Arrax"},
            {id = 271356, name = "Stone Giant"},
            {id = 271381, name = "Rime Elemental"},
            {id = 271405, name = "Legashi Spiritcaller"},
            {id = 271408, name = "Fel Pollutant"},
            {id = 271411, name = "Legashi Warlock"},
            {id = 271412, name = "Legashi Slayer"},
            {id = 271413, name = "Enslaved Felhunter"},
            {id = 271418, name = "Fel Imp"},
            {id = 271419, name = "Blackmaw Screecher"},
            {id = 271484, name = "Guardian Effigy"},
            {id = 271494, name = "Vor'danaar Jailer"},
            {id = 272552, name = "Guardian Effigy"},
            {id = 272553, name = "Guardian Effigy"},
            {id = 273463, name = "Amethyst Wall"},
            {id = 277690, name = "Ze'flaera"},
            {id = 277691, name = "Oghma"},
        },
    },
}

-- Instance order and level ranges follow the in-game instance list.
local instances = {
    {heading = "Dungeons", entries = {
        {name = "Ragefire Chasm", levels = "13 - 18", roster = roster},
        {name = "The Hall of Thanes", levels = "13 - 18", roster = hallOfThanesRoster},
        {name = "Ruins of Lordaeron", levels = "15 - 20", roster = ruinsOfLordaeronRoster},
        {name = "Wailing Caverns", levels = "17 - 24", roster = wailingCavernsRoster},
        {name = "The Deadmines", levels = "17 - 26", roster = deadminesRoster},
        {name = "Shadowfang Keep", levels = "22 - 30", roster = shadowfangKeepRoster},
        {name = "Excavation Site: Wetlands", levels = "26 - 31", roster = excavationSiteWetlandsRoster},
        {name = "Blackfathom Deeps", levels = "24 - 32", roster = blackfathomDeepsRoster},
        {name = "The Stockade", levels = "24 - 32", roster = stockadeRoster},
        {name = "Scarlet Monastery - Graveyard", levels = "26 - 36", roster = scarletGraveyardRoster},
        {name = "City of Dalaran", levels = "28 - 33", roster = cityOfDalaranRoster},
        {name = "Razorfen Kraul", levels = "29 - 38", roster = razorfenKraulRoster},
        {name = "Gnomeregan", levels = "29 - 38", roster = gnomereganRoster},
        {name = "Scarlet Monastery - Library", levels = "29 - 39", roster = scarletLibraryRoster},
        {name = "Scarlet Monastery - Armory", levels = "32 - 42", roster = scarletArmoryRoster},
        {name = "The Drowned City", levels = "35 - 40", roster = drownedCityRoster},
        {name = "Scarlet Monastery - Cathedral", levels = "35 - 45", roster = scarletCathedralRoster},
        {name = "Razorfen Downs", levels = "37 - 46", roster = razorfenDownsRoster},
        {name = "Krol'dok Stronghold", levels = "40 - 45", roster = kroldokStrongholdRoster},
        {name = "Uldaman", levels = "41 - 51", roster = uldamanRoster},
        {name = "Zul'Farrak", levels = "44 - 54", roster = zulFarrakRoster},
        {name = "Maraudon", levels = "46 - 55", roster = maraudonRoster},
        {name = "Alcaz Prison", levels = "48 - 53", roster = alcazPrisonRoster},
        {name = "The Temple of Atal'Hakkar", levels = "50 - 60", roster = templeOfAtalHakkarRoster},
        {name = "Blackrock Depths", levels = "52 - 60", roster = blackrockDepthsRoster},
        {name = "Lower Blackrock Spire", levels = "55 - 60", roster = lowerBlackrockSpireRoster},
        {name = "Blackmaw Hold", levels = "55 - 60", roster = blackmawHoldRoster},
        {name = "Dire Maul East", levels = "55 - 60", roster = direMaulEastRoster},
        {name = "Upper Blackrock Spire", levels = "55 - 60", roster = upperBlackrockSpireRoster},
        {name = "Shaper's Terrace", levels = "58 - 60", roster = shapersTerraceRoster},
        {name = "Dire Maul West", levels = "58 - 60", roster = direMaulWestRoster},
        {name = "Dire Maul North", levels = "58 - 60", roster = direMaulNorthRoster},
        {name = "Scholomance", levels = "58 - 60", roster = scholomanceRoster},
        {name = "Stratholme - Living", levels = "58 - 60", roster = stratholmeLivingRoster},
        {name = "Stratholme - Undead", levels = "58 - 60", roster = stratholmeUndeadRoster},
    }},
    {heading = "Raids", entries = {
        {name = "Hyjal Summit", levels = "60", roster = hyjalSummitRoster},
        {name = "Barrow Deeps", levels = "60", roster = theBarrowDeepsRoster},
        {name = "Onyxia's Lair", levels = "60", roster = onyxiasLairRoster},
    }},
}

local window
local selectedInstance = instances[1].entries[1]
local selectedIndex = 1
local abilityTooltip
local abilityScroll
local mobScroll
local mobTooltip
local hoveredIndex
local mobRows = {}
local mobHeadings = {}
local renderQueued = false
local queueMobListLayout
local npcs = {}

addon.RefreshDungeonWindowNpcList = function()
    if addon._refreshDungeonWindowNpcList then
        addon._refreshDungeonWindowNpcList()
    else
        addon._refreshDungeonWindowNpcListPending = true
    end
end

local function shouldShowNpc(npc)
    local database = type(addon.DB()) == "table" and addon.DB()
    if not database or database.dungeonShowNpcsWithNoAbilities ~= false then
        return true
    end
    if addon.NpcHasAbilities then
        return addon.NpcHasAbilities(npc.id)
    end

    local excludedSpellIDs = {
        [1604] = true,
        [26683] = true,
        [43958] = true,
        [1229451] = true,
        [1229741] = true,
        [1326064] = true,
        [1327082] = true,
    }
    local function isExcludedAbility(name, spellID)
        return excludedSpellIDs[tonumber(spellID)]
            or (type(name) == "string" and string.lower(name) == "dazed")
    end
    local npcData = WildInfoAbilitiesNpcData and WildInfoAbilitiesNpcData[npc.id]
    if not (npcData and npcData.only_listed_spells)
        and type(addon.Abilities) == "table"
        and type(addon.Abilities[npc.id]) == "table"
    then
        for _, ability in ipairs(addon.Abilities[npc.id]) do
            local name = type(ability) == "table" and ability.name or ability
            local spellID = type(ability) == "table" and ability.spellID or nil
            if type(name) == "string" and name ~= "" and not isExcludedAbility(name, spellID) then
                return true
            end
        end
    end
    if type(npcData) == "table" then
        if type(npcData.classic_spell_ids) == "table" then
            for _, spellID in ipairs(npcData.classic_spell_ids) do
                if not isExcludedAbility(nil, spellID) then return true end
            end
        end
        if type(npcData.sod_spell_ids) == "table" then
            for _, spellID in ipairs(npcData.sod_spell_ids) do
                if not isExcludedAbility(nil, spellID) then return true end
            end
        end
    end
    local learned = type(database) == "table"
        and type(database.learned) == "table"
        and database.learned[npc.id]
    if not (npcData and npcData.only_listed_spells) and type(learned) == "table" then
        for spellID, spellName in pairs(learned) do
            if type(spellName) == "string" and spellName ~= ""
                and not isExcludedAbility(spellName, spellID)
            then
                return true
            end
        end
    end
    return false
end

local function currentLayout()
    local layout = type(addon.DB()) == "table" and addon.DB().dungeonLayout
    if layout == "LIST_TOOLTIP" or layout == "LIST_SELECT" then
        return "LIST_COMBINED"
    end
    if layout == "CLASSIC" or layout == "LIST_PANEL" or layout == "LIST_COMBINED" then
        return layout
    end
    return "LIST_COMBINED"
end

local function loadNpcs()
    npcs = {}
    for _, group in ipairs(selectedInstance.roster or {}) do
        for _, npc in ipairs(group.npcs) do
            if shouldShowNpc(npc) then
                npcs[#npcs + 1] = npc
            end
        end
    end
end
loadNpcs()

local defaultWidth, defaultHeight = 400, 480
local minWidth, minHeight = 200, 200

local function difficultyColor(level)
    local color = GetQuestDifficultyColor(tonumber(level))
    return string.format("%02x%02x%02x",
        math.floor(color.r * 255 + 0.5),
        math.floor(color.g * 255 + 0.5),
        math.floor(color.b * 255 + 0.5))
end

function addon.UpdateDungeonWindowAppearance()
    if not window then
        return
    end
    local opacity = type(addon.DB()) == "table" and addon.DB().dungeonBackgroundOpacity
    if type(opacity) ~= "number" or opacity ~= opacity then
        opacity = 100
    end
    opacity = math.max(0, math.min(100, opacity)) / 100
    window.Bg:SetAlpha(opacity)
    window.NineSlice:SetAlpha(opacity)
    window.ClosePanelButton:SetAlpha(opacity)
    abilityScroll.ScrollBar:SetAlpha(opacity)
    local showAbilitiesTooltipFrame = true
    if type(addon.DB()) == "table" then
        if type(addon.DB().dungeonShowAbilitiesTooltipFrame) == "boolean" then
            showAbilitiesTooltipFrame = addon.DB().dungeonShowAbilitiesTooltipFrame
        elseif type(addon.DB().dungeonFramelessAbilities) == "boolean" then
            showAbilitiesTooltipFrame = not addon.DB().dungeonFramelessAbilities
        end
    end
    local abilityFrameAlpha = showAbilitiesTooltipFrame and 1 or 0
    if abilityTooltip and abilityTooltip.NineSlice then
        abilityTooltip.NineSlice:SetAlpha(abilityFrameAlpha)
    end
    if mobTooltip and mobTooltip.NineSlice then
        mobTooltip.NineSlice:SetAlpha(abilityFrameAlpha)
    end
    for _, row in ipairs(mobRows) do
        if row.abilityTooltip and row.abilityTooltip.NineSlice then
            row.abilityTooltip.NineSlice:SetAlpha(abilityFrameAlpha)
        end
    end
    if mobScroll then
        if currentLayout() == "LIST_COMBINED" and not addon._dungeonWindowHovered then
            mobScroll.ScrollBar:SetAlpha(0)
        elseif currentLayout() == "LIST_COMBINED" then
            mobScroll.ScrollBar:SetAlpha(opacity)
        else
            mobScroll.ScrollBar:SetAlpha(opacity)
        end
    end
    if window.ForeverResizeControls then
        for _, resizeControl in ipairs(window.ForeverResizeControls) do
            if resizeControl.SetAlpha then
                if currentLayout() == "LIST_COMBINED" then
                    resizeControl:SetAlpha(addon._dungeonWindowHovered and 1 or 0)
                else
                    resizeControl:SetAlpha(1)
                end
            end
        end
    end
end

local function saveSize()
    if type(addon.DB()) == "table" then
        addon.DB().dungeonWindowSize = {width = window:GetWidth(), height = window:GetHeight()}
    end
end

local function saveVisibility(visible)
    if type(addon.DB()) == "table" then
        addon.DB().dungeonWindowOpen = visible
    end
end

local function savedSize()
    local size = type(addon.DB()) == "table" and addon.DB().dungeonWindowSize
    if type(size) == "table" and type(size.width) == "number" and type(size.height) == "number" then
        return math.max(minWidth, size.width), math.max(minHeight, size.height)
    end
    return defaultWidth, defaultHeight
end

local function savePosition()
    if type(addon.DB()) ~= "table" then
        return
    end
    local x, y = window:GetCenter()
    local parentX, parentY = UIParent:GetCenter()
    if x and y and parentX and parentY then
        addon.DB().dungeonWindowPosition = {x = x - parentX, y = y - parentY}
    end
end

local function restorePosition()
    local position = type(addon.DB()) == "table" and addon.DB().dungeonWindowPosition
    if type(position) == "table"
        and type(position.x) == "number" and math.abs(position.x) < math.huge
        and type(position.y) == "number" and math.abs(position.y) < math.huge
    then
        window:SetPoint("CENTER", UIParent, "CENTER", position.x, position.y)
    else
        window:SetPoint("CENTER")
    end
end

local function normalizeInstanceTooltipTitleFont(tooltip)
    local tooltipName = tooltip and tooltip:GetName()
    local title = tooltipName and _G[tooltipName .. "TextLeft1"]
    if title and title.SetFontObject and _G.GameTooltipHeaderText then
        title:SetFontObject(_G.GameTooltipHeaderText)
    elseif title and title.SetFont and _G.GameTooltipHeaderText and _G.GameTooltipHeaderText.GetFont then
        local font, size, flags = _G.GameTooltipHeaderText:GetFont()
        if font then title:SetFont(font, size, flags) end
    end
end

function addon.RenderInstanceNpc(tooltip, npc)
    tooltip:ClearLines()
    if not npc then
        tooltip:SetText(L["No NPCs have been added for this instance yet."], 1, 1, 1)
    else
        local database = type(addon.DB()) == "table" and addon.DB()
        if not (database and database.dungeonHideNpcName) then
            tooltip:SetText(npc.name, 1, 0.82, 0)
            normalizeInstanceTooltipTitleFont(tooltip)
        end
        if not addon.RenderNpcAbilities(tooltip, npc.id, database and database.dungeonHideKnownAbilitiesLine) then
            tooltip:AddLine(L["No abilities are available for this NPC."], 1, 1, 1, true)
        end
    end
    tooltip:Show()
end

local function renderSelectedNpc()
    if not window or not window:IsShown() or renderQueued then
        return
    end
    if queueMobListLayout and currentLayout() == "LIST_COMBINED" then
        queueMobListLayout()
    end
    if currentLayout() == "LIST_COMBINED" then
        if hoveredIndex and mobRows[hoveredIndex] then
            if not mobRows[hoveredIndex].expanded then
                mobTooltip:SetOwner(mobRows[hoveredIndex], "ANCHOR_RIGHT")
                addon.RenderInstanceNpc(mobTooltip, npcs[hoveredIndex])
            else
                mobTooltip:Hide()
            end
        end
        return
    end
    local width = abilityScroll:GetWidth()
    if not width or width <= 0 then
        return
    end
    abilityTooltip:SetOwner(window, "ANCHOR_NONE")
    abilityTooltip:SetFrameStrata(abilityScroll:GetFrameStrata())
    abilityTooltip:SetFrameLevel(abilityScroll:GetFrameLevel() + 1)
    abilityTooltip:ClearAllPoints()
    abilityTooltip:SetPoint("TOPLEFT", abilityScroll, "TOPLEFT")
    local index = currentLayout() == "LIST_PANEL" and (hoveredIndex or selectedIndex) or selectedIndex
    addon.RenderInstanceNpc(abilityTooltip, npcs[index])
    addon.UpdateDungeonWindowAppearance()
end

local function queueRenderSelectedNpc()
    if renderQueued then
        return
    end
    renderQueued = true
    C_Timer.After(0, function()
        renderQueued = false
        local width = abilityScroll:GetWidth()
        if width and width > 0 and abilityTooltip:GetWidth() ~= width then
            abilityTooltip:SetWidth(width)
        end
        renderSelectedNpc()
    end)
end

function addon.RefreshDungeonWindow()
    renderSelectedNpc()
end

local function createWindow()
    local savedInstance = type(addon.DB()) == "table" and addon.DB().dungeonSelectedInstance
    for _, category in ipairs(instances) do
        for _, instance in ipairs(category.entries) do
            if instance.name == savedInstance then
                selectedInstance = instance
                break
            end
        end
    end
    loadNpcs()
    window = CreateFrame("Frame", "WildInfoAbilitiesDungeonWindow", UIParent, "SettingsFrameTemplate")
    window:SetSize(savedSize())
    restorePosition()
    window:SetMovable(true)
    window:SetResizable(true)
    window:SetClampedToScreen(true)
    window:SetResizeBounds(minWidth, minHeight, UIParent:GetWidth(), UIParent:GetHeight())
    window:EnableMouse(true)
    local resizeControls = {}
    local seenResizeControls = {}
    local function addResizeControl(control)
        if control and control.SetAlpha and not seenResizeControls[control] then
            seenResizeControls[control] = true
            resizeControls[#resizeControls + 1] = control
        end
    end
    for _, key in ipairs({
        "ResizeButton", "ResizeButtonFrame", "ResizeGrip", "ResizeHandle",
    }) do
        addResizeControl(window[key])
        if window.NineSlice then
            addResizeControl(window.NineSlice[key])
        end
    end
    local function collectResizeControls(container, depth)
        if not container or depth > 4 then return end
        if container.GetRegions then
            local regions = {container:GetRegions()}
            for _, region in ipairs(regions) do
                local name = type(region.GetName) == "function" and region:GetName()
                local lowerName = type(name) == "string" and string.lower(name) or ""
                if lowerName:find("resize") or lowerName:find("grabber") or lowerName:find("resizegrip") then
                    if not lowerName:find("bottomrightcorner") then
                        addResizeControl(region)
                    end
                end
            end
        end
        if container.GetChildren then
            local children = {container:GetChildren()}
            for _, child in ipairs(children) do
                local name = type(child.GetName) == "function" and child:GetName()
                local lowerName = type(name) == "string" and string.lower(name) or ""
                if lowerName:find("resize") or lowerName:find("grabber") or lowerName:find("resizegrip") then
                    if not lowerName:find("bottomrightcorner") then
                        addResizeControl(child)
                    end
                end
                collectResizeControls(child, depth + 1)
            end
        end
    end
    collectResizeControls(window, 0)
    window.ForeverResizeControls = resizeControls
    if window.NineSlice and window.NineSlice.BottomRightCorner
        and window.NineSlice.BottomRightCorner.SetAlpha
    then
        window.NineSlice.BottomRightCorner:SetAlpha(1)
    end
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition()
    end)
    window.NineSlice.Text:Hide()
    window.TitleText = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    window.TitleText:SetPoint("TOP", 0, -5)
    window.TitleText:SetText(L["Instance Abilities"])
    window.ClosePanelButton:SetScript("OnClick", function()
        window:Hide()
        saveVisibility(false)
    end)
    window:Hide()

    local instanceDropdown = CreateFrame("DropdownButton", "WildInfoAbilitiesInstanceDropdown", window, "WowStyle2DropdownTemplate")
    instanceDropdown:SetPoint("TOPLEFT", 20, -35)
    instanceDropdown:SetSize(240, 25)

    local selector = CreateFrame("Frame", "WildInfoAbilitiesDungeonSelector", window, "SettingsDropdownWithButtonsTemplate")
    selector:SetPoint("TOPLEFT", 20, -69)
    selector:SetSize(240, 25)
    selector.Dropdown:SetWidth(179)
    local function resizeSelectors(_, width)
        local controlWidth = math.min(240, math.max(1, width - 40))
        instanceDropdown:SetWidth(controlWidth)
        selector:SetWidth(controlWidth)
        selector.Dropdown:SetWidth(math.max(1, controlWidth - 61))
    end
    window:SetScript("OnSizeChanged", resizeSelectors)
    resizeSelectors(window, window:GetWidth())
    selector.Dropdown:SetDefaultText(L["No NPCs available"])
    function selector:SetSteppersEnabled()
        if #npcs > 0 then
            self.DecrementButton:Enable()
            self.IncrementButton:Enable()
            self.Dropdown:Enable()
        else
            self.DecrementButton:Disable()
            self.IncrementButton:Disable()
            self.Dropdown:Disable()
        end
    end

    abilityScroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    abilityScroll:SetPoint("TOPLEFT", 20, -104)
    abilityScroll:SetPoint("BOTTOMRIGHT", -30, 8)
    abilityScroll.ScrollBar:ClearAllPoints()
    abilityScroll.ScrollBar:SetPoint("TOPLEFT", abilityScroll, "TOPRIGHT", 6, -16)
    abilityScroll.ScrollBar:SetPoint("BOTTOMLEFT", abilityScroll, "BOTTOMRIGHT", 6, 36)
    abilityTooltip = CreateFrame("GameTooltip", "WildInfoAbilitiesDungeonTooltip", abilityScroll, "GameTooltipTemplate")
    abilityScroll:SetScrollChild(abilityTooltip)
    addon.UpdateDungeonWindowAppearance()
    abilityScroll:SetScript("OnSizeChanged", function()
        queueRenderSelectedNpc()
    end)
    abilityTooltip:SetWidth(abilityScroll:GetWidth())

    mobScroll = CreateFrame("ScrollFrame", "WildInfoAbilitiesMobList", window, "UIPanelScrollFrameTemplate")
    mobScroll:SetPoint("TOPLEFT", 20, -69)
    mobScroll:SetPoint("BOTTOMRIGHT", -30, 8)
    mobScroll.ScrollBar:ClearAllPoints()
    mobScroll.ScrollBar:SetPoint("TOPLEFT", mobScroll, "TOPRIGHT", 6, -16)
    mobScroll.ScrollBar:SetPoint("BOTTOMLEFT", mobScroll, "BOTTOMRIGHT", 6, 36)
    mobScroll:EnableMouseWheel(true)
    mobScroll:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 32)))
    end)
    local mobListHint = window:CreateFontString(
        "WildInfoAbilitiesMobListHint",
        "ARTWORK",
        "GameFontDisableSmall"
    )
    mobListHint:SetPoint("BOTTOMLEFT", 20, 8)
    mobListHint:SetPoint("BOTTOMRIGHT", -30, 8)
    mobListHint:SetJustifyH("CENTER")
    mobListHint:SetText(L["Right-click: show abilities"])
    mobListHint:Hide()
    local mobListHintDismissed = false
    local windowHovered = false
    local mobListHintTimerGeneration = 0
    local mobContent
    local function setHoverAffordancesVisible(visible)
        if window.ForeverResizeControls then
            for _, resizeControl in ipairs(window.ForeverResizeControls) do
                if resizeControl.SetAlpha then
                    resizeControl:SetAlpha(visible and 1 or 0)
                end
            end
        end
        if mobScroll and mobScroll.ScrollBar and mobScroll.ScrollBar.SetAlpha then
            mobScroll.ScrollBar:SetAlpha(visible and (type(addon.DB()) == "table" and addon.DB().dungeonBackgroundOpacity or 100) / 100 or 0)
        end
    end
    local function reclaimMobListHintSpace()
        mobListHint:Hide()
        mobListHint:SetAlpha(1)
        mobScroll:ClearAllPoints()
        mobScroll:SetPoint("TOPLEFT", 20, -69)
        mobScroll:SetPoint("BOTTOMRIGHT", -30, 8)
    end
    local dismissMobListHint
    local fadeMobListHint
    local function showMobListHint()
        if mobListHintDismissed or currentLayout() ~= "LIST_COMBINED" then
            return
        end
        mobListHint:SetAlpha(1)
        mobListHint:Show()
        mobScroll:ClearAllPoints()
        mobScroll:SetPoint("TOPLEFT", 20, -69)
        mobScroll:SetPoint("BOTTOMRIGHT", -30, 28)
        mobListHintTimerGeneration = mobListHintTimerGeneration + 1
        local generation = mobListHintTimerGeneration
        C_Timer.After(5, function()
            if generation == mobListHintTimerGeneration and currentLayout() == "LIST_COMBINED" then
                fadeMobListHint(generation)
            end
        end)
    end
    dismissMobListHint = function()
        mobListHintDismissed = true
        reclaimMobListHintSpace()
    end
    fadeMobListHint = function(generation)
        if generation ~= mobListHintTimerGeneration or currentLayout() ~= "LIST_COMBINED" then
            return
        end
        local alpha = mobListHint:GetAlpha() or 1
        alpha = math.max(0, alpha - 0.1)
        mobListHint:SetAlpha(alpha)
        if alpha > 0 then
            C_Timer.After(0.05, function()
                fadeMobListHint(generation)
            end)
        else
            dismissMobListHint()
        end
    end
    window:SetScript("OnEnter", function()
        addon._dungeonWindowHovered = true
        windowHovered = true
        if currentLayout() == "LIST_COMBINED" then
            showMobListHint()
            setHoverAffordancesVisible(true)
        end
    end)
    window:SetScript("OnLeave", function()
        C_Timer.After(0, function()
            if not window:IsMouseOver() then
                addon._dungeonWindowHovered = false
                windowHovered = false
                setHoverAffordancesVisible(false)
            end
        end)
    end)
    mobScroll.ScrollBar:SetScript("OnEnter", function()
        addon._dungeonWindowHovered = true
        windowHovered = true
        setHoverAffordancesVisible(true)
    end)
    mobScroll.ScrollBar:SetScript("OnLeave", function()
        addon._dungeonWindowHovered = false
        windowHovered = false
        C_Timer.After(0, function()
            if window:IsMouseOver() then
                addon._dungeonWindowHovered = true
                windowHovered = true
                setHoverAffordancesVisible(true)
            else
                setHoverAffordancesVisible(false)
            end
        end)
    end)
    setHoverAffordancesVisible(false)
    mobContent = CreateFrame("Frame", nil, mobScroll)
    mobScroll:SetScrollChild(mobContent)
    mobScroll:SetScript("OnSizeChanged", function(_, width)
        mobContent:SetWidth(width)
        if queueMobListLayout and currentLayout() == "LIST_COMBINED" then
            queueMobListLayout()
        end
    end)
    mobContent:SetWidth(mobScroll:GetWidth())
    local emptyList = mobContent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    emptyList:SetPoint("TOPLEFT", 0, 0)
    emptyList:SetPoint("TOPRIGHT", 0, 0)
    emptyList:SetJustifyH("LEFT")
    emptyList:SetText(L["No NPCs have been added for this instance yet."])
    mobTooltip = CreateFrame("GameTooltip", "WildInfoAbilitiesMobTooltip", window, "GameTooltipTemplate")
    mobTooltip:Hide()

    local mobListLayoutQueued = false
    queueMobListLayout = function()
        if mobListLayoutQueued then return end
        mobListLayoutQueued = true
        C_Timer.After(0, function()
            mobListLayoutQueued = false
            if not window:IsShown() or currentLayout() ~= "LIST_COMBINED" then return end
            local width = mobScroll:GetWidth()
            if not width or width <= 0 then return end
            local index, headingIndex, offset = 0, 0, 0
            for _, group in ipairs(selectedInstance.roster or {}) do
                local visibleNpcs = {}
                for _, npc in ipairs(group.npcs) do
                    if shouldShowNpc(npc) then
                        visibleNpcs[#visibleNpcs + 1] = npc
                    end
                end
                if #visibleNpcs > 0 then
                    headingIndex = headingIndex + 1
                    local heading = mobHeadings[headingIndex]
                    if headingIndex > 1 then offset = offset + 12 end
                    heading:ClearAllPoints()
                    heading:SetPoint("TOPLEFT", 0, -offset)
                    offset = offset + 22
                    for _, npc in ipairs(visibleNpcs) do
                        index = index + 1
                        local row = mobRows[index]
                        row:ClearAllPoints()
                        row:SetPoint("TOPLEFT", mobContent, "TOPLEFT", 0, -offset)
                        row:SetPoint("TOPRIGHT", mobContent, "TOPRIGHT", 0, -offset)
                        offset = offset + 22
                        if row.expanded then
                            local tooltip = row.abilityTooltip
                            tooltip:SetOwner(mobContent, "ANCHOR_NONE")
                            tooltip:SetFrameStrata(mobScroll:GetFrameStrata())
                            tooltip:SetFrameLevel(mobScroll:GetFrameLevel() + 1)
                            tooltip:ClearAllPoints()
                            tooltip:SetPoint("TOPLEFT", mobContent, "TOPLEFT", 4, -offset)
                            tooltip:SetWidth(math.max(1, width - 8))
                            addon.RenderInstanceNpc(tooltip, npc)
                            offset = offset + tooltip:GetHeight() + 4
                        end
                    end
                end
            end
            mobContent:SetHeight(math.max(44, offset))
            mobScroll:SetVerticalScroll(math.min(mobScroll:GetVerticalScroll(), mobScroll:GetVerticalScrollRange()))
        end)
    end

    local function updateHighlights()
        for index, row in ipairs(mobRows) do
            if currentLayout() == "LIST_PANEL" and index == selectedIndex then
                row:LockHighlight()
            else
                row:UnlockHighlight()
            end
        end
    end

    local function populateMobList()
        hoveredIndex = nil
        mobTooltip:Hide()
        for _, row in ipairs(mobRows) do
            row:Hide()
            row.expanded = false
            if row.abilityTooltip then row.abilityTooltip:Hide() end
        end
        for _, heading in ipairs(mobHeadings) do heading:Hide() end
        local index, headingIndex, offset = 0, 0, 0
        for _, group in ipairs(selectedInstance.roster or {}) do
            local visibleNpcs = {}
            for _, npc in ipairs(group.npcs) do
                if shouldShowNpc(npc) then
                    visibleNpcs[#visibleNpcs + 1] = npc
                end
            end
            if #visibleNpcs == 0 then
                -- Do not show an empty heading for a filtered NPC group.
            else
            headingIndex = headingIndex + 1
            local heading = mobHeadings[headingIndex]
            if headingIndex > 1 then offset = offset + 12 end
            if not heading then
                heading = mobContent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
                mobHeadings[headingIndex] = heading
            end
            heading:ClearAllPoints()
            heading:SetPoint("TOPLEFT", 0, -offset)
            heading:SetText(L[group.heading])
            heading:Show()
            offset = offset + 22
            for _, npc in ipairs(visibleNpcs) do
                index = index + 1
                local row = mobRows[index]
                if not row then
                    row = addon.CreateInstanceNpcRow(mobContent)
                    row:SetScript("OnEnter", function(self)
                        if currentLayout() == "LIST_COMBINED" then
                            hoveredIndex = self.npcIndex
                            if self.expanded then
                                mobTooltip:Hide()
                                return
                            end
                            renderSelectedNpc()
                            return
                        end
                        hoveredIndex = self.npcIndex
                        if currentLayout() == "LIST_PANEL" then
                            abilityScroll:SetVerticalScroll(0)
                        end
                        renderSelectedNpc()
                    end)
                    row:SetScript("OnLeave", function()
                        if currentLayout() == "LIST_COMBINED" then
                            hoveredIndex = nil
                            mobTooltip:Hide()
                            return
                        end
                        hoveredIndex = nil
                        mobTooltip:Hide()
                        if currentLayout() == "LIST_PANEL" then
                            abilityScroll:SetVerticalScroll(0)
                        end
                        renderSelectedNpc()
                    end)
                    row:SetScript("OnClick", function(self, button)
                        if currentLayout() == "LIST_COMBINED" then
                            if button ~= "RightButton" then
                                return
                            end
                            self.expanded = not self.expanded
                            if self.expanded and not self.abilityTooltip then
                                self.abilityTooltip = CreateFrame(
                                    "GameTooltip", "WildInfoAbilitiesDungeonListTooltip" .. self.npcIndex,
                                    mobContent, "GameTooltipTemplate")
                                self.abilityTooltip:EnableMouse(false)
                                self.abilityTooltip:SetClampedToScreen(false)
                                self.abilityTooltip:Hide()
                            elseif not self.expanded then
                                self.abilityTooltip:Hide()
                            end
                            if self.expanded then
                                mobTooltip:Hide()
                            elseif hoveredIndex == self.npcIndex then
                                renderSelectedNpc()
                            end
                            queueMobListLayout()
                            return
                        end
                        selectedIndex = self.npcIndex
                        selector.Dropdown:GenerateMenu()
                        updateHighlights()
                        abilityScroll:SetVerticalScroll(0)
                        renderSelectedNpc()
                    end)
                    mobRows[index] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", mobContent, "TOPLEFT", 0, -offset)
                row:SetPoint("TOPRIGHT", mobContent, "TOPRIGHT", 0, -offset)
                row.npcIndex = index
                row.isBoss = group.heading == "Bosses"
                addon.UpdateInstanceNpcRow(row, npc, row.isBoss, addon.DB() or {})
                row:Show()
                offset = offset + 22
            end
            end
        end
        if index == 0 then emptyList:Show() else emptyList:Hide() end
        mobContent:SetHeight(math.max(44, offset))
        mobScroll:SetVerticalScroll(0)
        updateHighlights()
    end

    function addon.UpdateDungeonWindowNpcRows()
        for _, row in ipairs(mobRows) do
            if row:IsShown() then
                addon.UpdateInstanceNpcRow(row, npcs[row.npcIndex], row.isBoss, addon.DB() or {})
            end
        end
    end

    addon._refreshDungeonWindowNpcList = function()
        loadNpcs()
        populateMobList()
        if selectedIndex > #npcs then
            selectedIndex = math.max(1, #npcs)
        end
        selector.Dropdown:GenerateMenu()
        addon.UpdateDungeonWindowLayout()
    end
    function addon.UpdateDungeonWindowLayout()
        queueRenderSelectedNpc()
        local layout = currentLayout()
        hoveredIndex = nil
        mobTooltip:Hide()
        abilityScroll:ClearAllPoints()
        mobScroll:ClearAllPoints()
        if layout == "CLASSIC" then
            selector:Show()
            mobScroll:Hide()
            abilityScroll:SetPoint("TOPLEFT", 20, -104)
            abilityScroll:SetPoint("BOTTOMRIGHT", -30, 8)
            abilityScroll:Show()
        else
            selector:Hide()
            mobScroll:SetPoint("TOPLEFT", 20, -69)
            if layout == "LIST_PANEL" then
                mobListHint:Hide()
                mobScroll:SetPoint("BOTTOMRIGHT", window, "BOTTOM", -12, 8)
                abilityScroll:SetPoint("TOPLEFT", mobScroll, "TOPRIGHT", 30, 0)
                abilityScroll:SetPoint("BOTTOMRIGHT", -30, 8)
                abilityScroll:Show()
            else
                if layout == "LIST_COMBINED" then
                    mobListHintDismissed = false
                    if windowHovered then
                        showMobListHint()
                        setHoverAffordancesVisible(true)
                    else
                        reclaimMobListHintSpace()
                    end
                else
                    mobScroll:SetPoint("BOTTOMRIGHT", -30, 8)
                    mobListHint:Hide()
                    mobListHintDismissed = true
                end
                abilityScroll:Hide()
            end
            mobScroll:Show()
            populateMobList()
        end
        addon.UpdateDungeonWindowAppearance()
    end

    local function selectNpc(index)
        selectedIndex = index
        hoveredIndex = nil
        updateHighlights()
        selector.Dropdown:GenerateMenu()
        renderSelectedNpc()
        abilityScroll:SetVerticalScroll(0)
    end

    selector.Dropdown:SetupMenu(function(_, menu)
        menu:SetScrollMode(360)
        local index = 0
        for _, group in ipairs(selectedInstance.roster or {}) do
            local visibleHeading = false
            for _, npc in ipairs(group.npcs) do
                if shouldShowNpc(npc) then
                    if not visibleHeading then
                        menu:CreateTitle(L[group.heading])
                        visibleHeading = true
                    end
                    index = index + 1
                    menu:CreateRadio(npc.name, function(value)
                        return selectedIndex == value
                    end, selectNpc, index)
                end
            end
        end
    end)
    selector.DecrementButton:SetScript("OnClick", function()
        if #npcs > 0 then
            selectNpc((selectedIndex - 2) % #npcs + 1)
        end
    end)
    selector.IncrementButton:SetScript("OnClick", function()
        if #npcs > 0 then
            selectNpc(selectedIndex % #npcs + 1)
        end
    end)
    selector.Dropdown:GenerateMenu()
    selector:SetSteppersEnabled()

    instanceDropdown:SetupMenu(function(_, menu)
        menu:SetScrollMode(360)
        for _, category in ipairs(instances) do
            menu:CreateTitle(L[category.heading])
            for _, instance in ipairs(category.entries) do
                local label = "|cffffffff" .. L[instance.name] .. "|r"
                if instance.levels then
                    local minLevel, maxLevel = instance.levels:match("^(%d+)%s*%-%s*(%d+)$")
                    if minLevel and maxLevel then
                        label = string.format("|cffffffff%s (|r|cff%s%s|r|cffffffff-|r|cff%s%s|r|cffffffff)|r",
                            L[instance.name], difficultyColor(minLevel), minLevel, difficultyColor(maxLevel), maxLevel)
                    else
                        local level = instance.levels:match("^(%d+)$")
                        if level then
                            label = string.format("|cffffffff%s (|r|cff%s%s|r|cffffffff)|r",
                                L[instance.name], difficultyColor(level), level)
                        end
                    end
                end
                menu:CreateRadio(label, function(value)
                    return selectedInstance == value
                end, function(value)
                    selectedInstance = value
                    if type(addon.DB()) == "table" then
                        addon.DB().dungeonSelectedInstance = value.name
                    end
                    selectedIndex = 1
                    loadNpcs()
                    populateMobList()
                    instanceDropdown:GenerateMenu()
                    selector.Dropdown:GenerateMenu()
                    selector:SetSteppersEnabled()
                    abilityScroll:SetVerticalScroll(0)
                    renderSelectedNpc()
                end, instance)
            end
        end
    end)
    instanceDropdown:GenerateMenu()
    addon.UpdateDungeonWindowLayout()
    if addon._refreshDungeonWindowNpcListPending then
        addon._refreshDungeonWindowNpcListPending = nil
        addon._refreshDungeonWindowNpcList()
    end
    window:RegisterUnitEvent("UNIT_LEVEL", "player")
    window:SetScript("OnEvent", function()
        instanceDropdown:GenerateMenu()
    end)
    window:SetScript("OnShow", function()
        instanceDropdown:GenerateMenu()
    end)
    window:SetScript("OnHide", function()
        hoveredIndex = nil
        mobTooltip:Hide()
    end)

    local grip = CreateFrame("Button", nil, window)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -4, 4)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function()
        window:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", function()
        window:StopMovingOrSizing()
        saveSize()
        savePosition()
    end)

end

local function isActive()
    local core = addonNS.WildInfoCore
    return core == nil or core.IsActive()
end

function addon.ShowDungeonWindow()
    if not isActive() then
        return
    end
    if not window then
        createWindow()
    end
    if not window:IsShown() then
        window:Show()
        saveVisibility(true)
        renderSelectedNpc()
    end
end

function addon.HideDungeonWindow()
    if window and window:IsShown() then
        window:Hide()
        saveVisibility(false)
    end
end

function addon.ToggleDungeonWindow()
    if not isActive() then
        return
    end
    if not window then
        createWindow()
    end
    if window:IsShown() then
        window:Hide()
        saveVisibility(false)
    else
        window:Show()
        saveVisibility(true)
        renderSelectedNpc()
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    if isActive() and type(addon.DB()) == "table" and addon.DB().dungeonWindowOpen == true
        and not (window and window:IsShown())
    then
        addon.ShowDungeonWindow()
    end
end)
