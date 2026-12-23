local _, addonNS = ...
local addon = addonNS.WildInfoAbilities or {}
addonNS.WildInfoAbilities = addon
local L = {}
addon.LocaleTranslations.deDE = L

-- Tooltip (Core.lua)
L["Known abilities:"] = "Bekannte Fähigkeiten:"
L["Observed in combat"] = "Im Kampf beobachtet"
L["(%s for details)"] = "(%s für Details)"
L["Range: "] = "Reichweite: "
L["Cast time: "] = "Zauberzeit: "
L["Spell school: "] = "Zauberschule: "
L["Dispel type: "] = "Bannart: "
L["Cooldown: "] = "Abklingzeit: "
L["Cost: "] = "Kosten: "
L["Mana"] = "Mana"
L["Rage"] = "Wut"
L["Focus"] = "Fokus"
L["Energy"] = "Energie"
L[" or "] = " oder "
L["Physical"] = "Körperlich"
L["Holy"] = "Heilig"
L["Fire"] = "Feuer"
L["Nature"] = "Natur"
L["Frost"] = "Frost"
L["Shadow"] = "Schatten"
L["Arcane"] = "Arkan"
L["None"] = "Keiner"
L["Quickslot frame"] = "Aktionsleisten-Rahmen"
L["Aura frame"] = "Aura-Rahmen"
L["Aura icon frame"] = "Aura-Symbolrahmen"

-- Chat (Commands.lua)
L["loaded"] = "geladen"
L["not loaded"] = "nicht geladen"
L["not registered"] = "nicht registriert"
L["registered (tooltip data)"] = "registriert (Tooltip-Daten)"
L["registered (legacy script)"] = "registriert (Legacy-Skript)"
L["unsupported by this client"] = "von diesem Client nicht unterstützt"
L["%d NPCs loaded"] = "%d NPCs geladen"
L["NPC data not loaded"] = "NPC-Daten nicht geladen"
L["not set"] = "nicht festgelegt"
L["on"] = "an"
L["off"] = "aus"
L["enabled"] = "aktiviert"
L["disabled"] = "deaktiviert"
L["WildInfo abilities: core %s, tooltip callback %s, %s, description key %s, debug %s, %s."] =
    "WildInfo-Fähigkeiten: Kern %s, Tooltip-Callback %s, %s, Beschreibungstaste %s, Debug %s, %s."
L["WildInfo abilities enabled."] = "WildInfo-Fähigkeiten aktiviert."
L["WildInfo abilities disabled."] = "WildInfo-Fähigkeiten deaktiviert."
L["WildInfo abilities tooltip debug enabled; hover an NPC."] =
    "WildInfo-Fähigkeiten: Tooltip-Debug aktiviert; fahre mit der Maus über einen NSC."
L["WildInfo abilities tooltip debug disabled."] = "WildInfo-Fähigkeiten: Tooltip-Debug deaktiviert."
L["WildInfo abilities: use /wia status, /wia debug, /wia on, /wia off, /wia toggle, /wia dungeon, or /wia options. Set the description key in the WildInfo tab."] =
    "WildInfo-Fähigkeiten: /wia status, /wia debug, /wia on, /wia off, /wia toggle, /wia dungeon oder /wia options. Die Beschreibungstaste legst du im WildInfo-Tab fest."
L["WildInfo abilities options could not be opened."] = "Die Optionen der WildInfo-Fähigkeiten konnten nicht geöffnet werden."

-- Dungeon browser
L["Instance Abilities"] = "Instanz-Fähigkeiten"
L["LMB: Instance Abilities"] = "LMT: Instanz-Fähigkeiten"
L["RMB: open options"] = "RMT: Optionen öffnen"
L["Ragefire Chasm"] = "Der Flammenschlund"
L["Bosses"] = "Bosse"
L["Trash mobs"] = "Gegner"
L["Dungeons"] = "Dungeons"
L["Raids"] = "Schlachtzüge"
L["No NPCs available"] = "Keine NSC verfügbar"
L["No NPCs have been added for this instance yet."] = "Für diese Instanz wurden noch keine NSC hinzugefügt."
L["Select an NPC to view its abilities."] = "Wähle einen NSC, um seine Fähigkeiten anzuzeigen."
L["No abilities are available for this NPC."] = "Für diesen NSC sind keine Fähigkeiten verfügbar."
L["Right-click: show abilities"] = "Rechtsklick: Fähigkeiten anzeigen"
L["Instance window"] = "Instanzfenster"
L["Instance window layout"] = "Layout des Instanzfensters"
L["Single NPC selector"] = "Einzel-NSC-Auswahl"
L["List and ability panel"] = "Liste und Fähigkeitsbereich"
L["List"] = "Liste"
L["Show NPC portraits"] = "NSC-Porträts anzeigen"
L["Show available NPC portraits in the instance mob lists."] =
    "Zeigt verfügbare NSC-Porträts in den Gegnerlisten des Instanzfensters an."
L["Show NPC levels"] = "NSC-Stufen anzeigen"
L["Show available levels and boss or elite icons in the instance mob lists."] =
    "Zeigt verfügbare Stufen und Boss- oder Elite-Symbole in den Gegnerlisten des Instanzfensters an."
L["Instance window preview"] = "Vorschau des Instanzfensters"
L["Show NPC names in tooltip"] = "NSC-Namen im Tooltip anzeigen"
L["Show NPC names in tooltip above abilities in the instance window."] =
    "Zeigt den NSC-Namen über den Fähigkeiten im Instanzfenster an."
L["Show the heading above cataloged abilities in the instance window."] =
    "Zeigt die Überschrift über bekannten Fähigkeiten im Instanzfenster an."
L["Show abilities tooltip frame"] = "Tooltip-Rahmen für Fähigkeiten anzeigen"
L["Hide the ability tooltip border and background in the Single NPC selector and List and ability panel layouts."] =
    "Blendet Rahmen und Hintergrund des Fähigkeiten-Tooltips in den Layouts Einzel-NSC-Auswahl und Liste mit Fähigkeitsbereich aus."
L["Choose how mobs and their abilities are displayed in the instance window."] =
    "Wähle, wie Gegner und ihre Fähigkeiten im Instanzfenster angezeigt werden."
L["Instance window frame opacity"] = "Deckkraft des Instanzfensters"
L["Set the opacity of the background, border, close button, and scrollbar. Zero hides them."] =
    "Legt die Deckkraft von Hintergrund, Rahmen, Schließen-Schaltfläche und Bildlaufleiste fest. Null blendet sie aus."

-- Options (Options.lua)
L["Tooltip preview"] = "Tooltip-Vorschau"
L["Example NPC"] = "Beispiel-NPC"
L["Preview ability"] = "Vorschaufähigkeit"
L["Choose the type of ability shown in the tooltip preview."] =
    "Wähle die Art der Fähigkeit, die in der Tooltip-Vorschau angezeigt wird."
L["Normal"] = "Normal"
L["Bleed"] = "Blutung"
L["Disease"] = "Krankheit"
L["Curse"] = "Fluch"
L["Poison"] = "Gift"
L["Magic"] = "Magie"
L["Preview with description key active"] = "Vorschau mit aktiver Beschreibungstaste"
L["Show the preview as if the description key were active."] =
    "Zeigt die Vorschau, als wäre die Beschreibungstaste aktiv."
L["Language"] = "Sprache"
L["Automatic"] = "Automatisch"
L["English"] = "Englisch"
L["German"] = "Deutsch"
L["Choose the addon language. Automatic uses the game client's language. Changes take effect after reloading the UI."] =
    "Wähle die Sprache des Addons. Automatisch verwendet die Sprache des Spielclients. Änderungen werden nach dem Neuladen der Benutzeroberfläche übernommen."
L["The language change will take effect after reloading the UI. Reload now?"] =
    "Die Sprachänderung wird nach dem Neuladen der Benutzeroberfläche übernommen. Jetzt neu laden?"
L["Not set"] = "Nicht festgelegt"
L["Description key: "] = "Beschreibungstaste: "
L["WildInfo abilities: could not assign that key."] = "WildInfo-Fähigkeiten: Diese Taste konnte nicht zugewiesen werden."
L["Always show ability descriptions"] = "Fähigkeitsbeschreibungen immer anzeigen"
L["Show available ability descriptions without holding the description key."] =
    "Zeigt vorhandene Fähigkeitsbeschreibungen, ohne dass die Beschreibungstaste gedrückt werden muss."
L["Show minimap button"] = "Minikartenschaltfläche anzeigen"
L["Show the addon button on the minimap."] = "Zeigt die Addon-Schaltfläche auf der Minikarte an."
L["Show ability icons"] = "Fähigkeitssymbole anzeigen"
L["Show spell icons beside abilities in NPC tooltips."] =
    "Zeigt die Fähigkeitssymbole neben Fähigkeiten in NSC-Tooltips an."
L["Show abilities for"] = "Fähigkeiten anzeigen für"
L["Enemy units"] = "Feindliche Einheiten"
L["Show known abilities for hostile NPCs."] = "Zeigt bekannte Fähigkeiten feindlicher NPCs."
L["Friendly units"] = "Freundliche Einheiten"
L["Show known abilities for friendly NPCs."] = "Zeigt bekannte Fähigkeiten freundlicher NPCs."
L["Neutral units"] = "Neutrale Einheiten"
L["Show known abilities for neutral NPCs."] = "Zeigt bekannte Fähigkeiten neutraler NPCs."
L["Hotkey mode"] = "Tastenmodus"
L["Hold mode shows descriptions only while the key is held. Toggle mode switches descriptions on or off each time the key is pressed."] =
    "Halten zeigt die Beschreibungen nur, solange die Taste gedrückt ist. Umschalten blendet sie bei jedem Tastendruck ein oder aus."
L["Toggle"] = "Umschalten"
L["Hold"] = "Halten"
L["Description key"] = "Beschreibungstaste"
L["Choose the key used to show descriptions, or right-click to clear the binding."] =
    "Wähle die Taste, mit der die Beschreibungen angezeigt werden. Rechtsklick entfernt die Belegung."
L["Press a key (Esc to cancel)"] = "Taste drücken (Esc bricht ab)"
L["WildInfo abilities description key set to %s."] = "WildInfo-Fähigkeiten: Beschreibungstaste auf %s gesetzt."
L["Click to assign a key, key combination, or modifier by itself. Right-click to clear it."] =
    "Klicke, um eine Taste, eine Tastenkombination oder eine einzelne Zusatztaste (Strg, Alt, Umschalt) zuzuweisen. Rechtsklick entfernt sie."
L["Ability order"] = "Reihenfolge der Fähigkeiten"
L["Default"] = "Standard"
L["Alphabetical"] = "Alphabetisch"
L["ID"] = "ID"
L["Sort known and observed abilities separately by their default order, name, or spell ID."] =
    "Sortiert bekannte und beobachtete Fähigkeiten jeweils nach Standardreihenfolge, Namen oder Zauber-ID."
L["Ability details"] = "Fähigkeitsdetails"
L["Ability detail display"] = "Anzeige der Fähigkeitsdetails"
L["Choose whether enabled ability details are always shown or shown while the description key is active. Uncheck all details to hide them."] =
    "Lege fest, ob die aktivierten Details immer oder nur bei aktiver Beschreibungstaste angezeigt werden. Um sie auszublenden, deaktiviere alle Details."
L["Always"] = "Immer"
L["While key is active"] = "Bei aktiver Taste"
L["Ability detail layout"] = "Anordnung der Fähigkeitsdetails"
L["Choose whether range, cast time, and spell school appear on the ability name line or underneath it."] =
    "Lege fest, ob Reichweite, Zauberzeit und Zauberschule in der Zeile des Fähigkeitsnamens oder darunter stehen."
L["Inline"] = "In der Zeile"
L["Under name"] = "Unter dem Namen"
L["Show Range"] = "Reichweite anzeigen"
L["Show Cast time"] = "Zauberzeit anzeigen"
L["Show Spell school"] = "Zauberschule anzeigen"
L["Show Dispel type"] = "Bannart anzeigen"
L["Show Cooldown"] = "Abklingzeit anzeigen"
L["Show Resource cost"] = "Ressourcenkosten anzeigen"
L["Include the ability's Wago cooldown when available."] =
    "Zeigt die Wago-Abklingzeit der Fähigkeit, wenn verfügbar."
L["Include the ability's Wago resource cost when available."] =
    "Zeigt die Wago-Ressourcenkosten der Fähigkeit, wenn verfügbar."
L["Include the ability's range in its tooltip when range details are enabled."] =
    "Zeigt die Reichweite der Fähigkeit im Tooltip, wenn Reichweitendetails aktiviert sind."
L["Include the ability's cast time in its tooltip when cast-time details are enabled."] =
    "Zeigt die Zauberzeit der Fähigkeit im Tooltip, wenn Zauberzeitdetails aktiviert sind."
L["Include the ability's spell school in its tooltip when spell-school details are enabled."] =
    "Zeigt die Zauberschule der Fähigkeit im Tooltip, wenn Zauberschuldetails aktiviert sind."
L["Include the ability's dispel type, such as Magic, Poison, Curse, or Disease."] =
    "Zeigt die Bannart der Fähigkeit, z. B. Magie, Gift, Fluch oder Krankheit."
L["Show the \"Known abilities\" line"] = "Zeile „Bekannte Fähigkeiten“ anzeigen"
L["Show the heading above cataloged abilities in unit tooltips."] =
    "Zeigt die Überschrift über den bekannten Fähigkeiten im Einheiten-Tooltip an."
L["Color ability names by dispel type"] = "Fähigkeitsnamen nach Bannart einfärben"
L["Use the poison, curse, disease, magic, and bleed colors for ability names."] =
    "Färbt Fähigkeitsnamen in den Farben für Gift, Fluch, Krankheit, Magie und Blutung."
L["Ability icon border texture"] = "Rahmen der Fähigkeitssymbole"
L["Choose the game texture used for ability icon borders, or select None to hide them."] =
    "Wähle die Spieltextur für den Rahmen der Fähigkeitssymbole oder „Keiner“, um ihn auszublenden."
L["Preview (click to select)"] = "Vorschau (zum Auswählen anklicken)"
L["Click to hide ability icon borders."] = "Klicken, um die Symbolrahmen auszublenden."
L["Click to use this border texture."] = "Klicken, um diesen Rahmen zu verwenden."
L[" In NPC tooltips, it uses the matching dispel frame, or the regular aura frame when no dispel type is known."] =
    " Im NPC-Tooltip wird der passende Bannart-Rahmen verwendet, oder der normale Aura-Rahmen, wenn keine Bannart bekannt ist."
L["Tooltip colors"] = "Tooltip-Farben"
L["Ability name"] = "Fähigkeitsname"
L["Ability description"] = "Fähigkeitsbeschreibung"
L["Poison names"] = "Giftnamen"
L["Curse names"] = "Fluchnamen"
L["Disease names"] = "Krankheitsnamen"
L["Magic names"] = "Magienamen"
L["Bleed names"] = "Blutungsnamen"
L["WildInfo abilities: this client does not provide a supported color picker."] =
    "WildInfo-Fähigkeiten: Dieser Client bietet keine unterstützte Farbauswahl."
L["Ability options"] = "Fähigkeitsoptionen"
L["Show Cast condition"] = "Zauberbedingung anzeigen"
L["Include ForeverDB cast conditions and repeat timers when available."] =
    "Zeigt ForeverDB-Zauberbedingungen und Wiederholungszeiten an, wenn verfügbar."
L["Cast: "] = "Bedingung: "
L["In combat"] = "Im Kampf"
L["On pull"] = "Beim Anziehen"
L["At low health"] = "Bei niedriger Gesundheit"
L["When target casts"] = "Wenn das Ziel zaubert"
L["On friendly target"] = "Auf freundliches Ziel"
L["Out of combat"] = "Außerhalb des Kampfes"
L["On death"] = "Beim Tod"
L["Scripted"] = "Skriptgesteuert"
L[" every %ds"] = " alle %ds"
L[" every %d-%ds"] = " alle %d-%ds"
L["Choose the color used for %s text in NPC tooltips."] = "Wähle die Farbe für „%s“ im NPC-Tooltip."
L["Reset colors to default"] = "Farben zurücksetzen"
L["Restore the default tooltip text colors."] = "Stellt die Standardfarben der Tooltip-Texte wieder her."
L["Spell icon size"] = "Größe der Zaubersymbole"
L["Choose the size of spell icons shown beside abilities in NPC tooltips."] =
    "Wähle die Größe der Zaubersymbole neben den Fähigkeiten im NPC-Tooltip."
L["Reset icon size to default"] = "Symbolgröße zurücksetzen"
L["Reset spell icon size"] = "Symbolgröße zurücksetzen"
L["Restore the default spell icon size of 16 pixels."] = "Stellt die Standardgröße von 16 Pixeln wieder her."
