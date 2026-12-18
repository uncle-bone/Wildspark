-- Wildspark : menu des réglages et bouton de la minimap
-- Le menu ne fait qu'afficher les réglages et demander leur changement : tout passe par les
-- fonctions que Wildspark.lua expose dans la table de l'addon, comme pour les commandes /wildspark.
-- Un contrôle ne garde pas son texte mais le nom de ce texte : "SIZE" pour son libellé, et
-- d'office "SIZE_TIP" pour son infobulle. La fenêtre change ainsi de langue sans se refaire.
--
-- La fenêtre a l'allure de celle des métiers (Skin.lua) et trois pages, que choisissent les
-- onglets de son bord droit. La première range à gauche les objets que Wildspark met en lumière,
-- chacun avec son icône, sa couleur et sa case, et à droite l'apparence de ceux que l'on y
-- choisit. La deuxième règle les icônes des filons et des plantes sur la minimap (NodeScan.lua).
-- La troisième réunit le reste : détection, réglages généraux, masquage, silhouette.

local ADDON_NAME, ns = ...
local L = ns.L
local Skin = ns.Skin
if not Skin then
	function ns.OpenModulePage() ns.Print(L.MSG_RESTART) end
	function ns.ToggleMenu() ns.Print(L.MSG_RESTART) end
	Wildspark_OnAddonCompartmentClick = ns.ToggleMenu
	return
end

local MEDIA = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\"
local ICONS = "Interface\\Icons\\"
local FALLBACK_ICON = "Interface\\Cooldown\\star4"

local WIDTH, HEIGHT = 728, 640
local EDGE = 12               -- marge entre le cadre de la fenêtre et ses panneaux
local TOP, FOOT = 62, 42      -- ce que la fenêtre garde au-dessus des panneaux (son portrait) et dessous (ses boutons)
local TAB_RAIL_WIDTH = 88     -- garde les onglets d'icônes compacts sur le bord de la fenêtre
local GAP = 6                 -- espace entre deux panneaux
local PAD = 16                -- marge intérieure d'un panneau
local LIST = 236              -- largeur du panneau des objets
local ENTRY = 48              -- hauteur d'une ligne de ce panneau
local SLOT = 40               -- côté d'un bouton d'icône : celui des boutons de sort du jeu, dont il porte le liseré
local ROW = 30                -- hauteur d'une ligne de case à cocher (la case en fait 29)
local RADIO_ROW = 22          -- hauteur d'une ligne de boutons radio
local PER_ROW = 5             -- effets par ligne
local VALUE = 46              -- place de la valeur d'un curseur, à sa droite
local CONFIRM_TIME = 4        -- secondes laissées pour confirmer la remise à zéro
local BUTTON_RADIUS = 5       -- écart entre le bord de la minimap et le centre du bouton, comme les autres addons

-- Icône de chaque catégorie dans la liste des objets : des icônes de métier et d'objet du jeu
local CATEGORY_ICONS = {
	ore = "Trade_Mining", herb = "Trade_Herbalism", quest = "INV_Misc_Note_01", chest = "INV_Box_01",
	bobber = "Trade_Fishing", other = "INV_Misc_Gear_01",
}
local SETTINGS_ICON = "Trade_Engineering"
local NODES_ICON = "INV_Misc_Map_01"
local WILDTARGET_ICON = "INV_Misc_Head_Dragon_01"
local NODES_HEIGHT = 320      -- hauteur des deux panneaux de la page de la minimap

-- Titre de chaque page sous la barre de titre ; celle des objets compose le sien (LookTitle)
local PAGE_TITLES = { nodes = "NODES_PAGE", wildmaps = "WILDMAPS_TAB", settings = "SETTINGS", buffs = "BUFFS_TAB", camping = "CAMPING_TAB", groups = "WILDGROUPS_TAB", info = "WILDINFO_TAB", target = "WILDTARGET_TAB", lootrolls = "WILDLOOTROLLS_TAB" }

-- Choix d'un réglage : { valeur, nom du texte } ; ou { valeur, nil, libellé } quand le libellé
-- ne se traduit pas
local ARC_CHOICES = { { 0, "ARC_0" }, { 1, "ARC_1" }, { 2, "ARC_2" } }

local menu                    -- fenêtre des réglages, créée à sa première ouverture
local minimapButton
local pages = {}              -- nom d'une page ("look", "nodes", "settings") -> son cadre

-- Recherche de réglage : chaque contrôle se range ici avec le texte qui le nomme, sa page et,
-- pour la page des objets, la catégorie qu'il règle. Le cadre d'une page donne son nom.
local searchEntries = {}
local pageFrames = setmetatable({}, { __mode = "k" })
local hideSearchResults  -- posé avec la boîte de recherche ; masque la liste des résultats

local function Index(control, name, scope)
	local frame = control
	for _ = 1, 5 do
		frame = frame and frame.GetParent and frame:GetParent()
		if not frame then return end
		local page = pageFrames[frame]
		if page then
			searchEntries[#searchEntries + 1] = { control = control, name = name, page = page, scope = scope }
			return
		end
	end
end
local refreshers = {}         -- une fonction par contrôle, qui le remet en accord avec les réglages
local captions = {}           -- une fonction par texte fixe de la fenêtre, qui le pose dans la langue courante
local refreshing = false      -- pendant ce temps, un curseur qui bouge ne doit rien régler
local previewStarted = false  -- la fenêtre d'aperçu a été ouverte depuis le menu
local blockClick = 0          -- frames pendant lesquelles les clics sur le bouton de touche sont ignorés
local keybindButton           -- référence au bouton de key binding
local openPage = "look"       -- page montrée : "look" (les objets et leur apparence), "nodes" (la minimap) ou "settings"
local effectScope = "all"     -- catégorie dont la page règle l'effet et l'apparence, ou "all" pour tous les objets

-- La catégorie que le menu personnalise ; nil : tous les objets
local function ScopeCategory()
	return effectScope ~= "all" and effectScope or nil
end

-- Couleur des dessins d'effet : celle de la catégorie que la page règle, l'or des titres du
-- jeu quand elle règle tous les objets
local function LookColor()
	local category = ScopeCategory()
	if category then return ns.GetColor(category) end
	return 1, 0.82, 0
end

---------------------------------------------------------------------------
-- Contrôles
---------------------------------------------------------------------------

-- Donne à une région le texte de ce nom, maintenant et à chaque changement de langue.
-- `after` est appelée ensuite, pour ce qui dépend de la place que prend le texte.
local function Caption(region, name, after)
	local function Apply()
		region:SetText(L[name])
		if after then after() end
	end
	captions[#captions + 1] = Apply
	Apply()
end

-- Infobulle d'un contrôle : le texte de ce nom et, dessous, son explication, relus à chaque
-- survol. Un titre donné tel quel, parce qu'il ne se traduit pas, vient sans explication.
local function SetTooltip(frame, name, title)
	frame:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip_SetTitle(GameTooltip, title or L[name])
		if not title then GameTooltip_AddNormalLine(GameTooltip, L[name .. "_TIP"]) end
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function()
		GameTooltip:Hide()
	end)
end

local function Dim(fontString, available, r, g, b)
	if available then fontString:SetTextColor(r, g, b) else fontString:SetTextColor(0.5, 0.5, 0.5) end
end

-- Lecture et écriture d'un réglage de Wildspark, pour un contrôle
local function Getter(key)
	return function() return ns.GetOption(key) end
end

local function Setter(key)
	return function(value) ns.SetOption(key, value) end
end

-- Les mêmes pour un réglage de personnalisation : il se lit et se change pour les objets que
-- désigne le menu, tous ou une catégorie
local function ScopedGetter(key)
	return function() return ns.GetOption(key, ScopeCategory()) end
end

local function ScopedSetter(key)
	return function(value) ns.SetOption(key, value, ScopeCategory()) end
end

-- Pose un panneau sur une page. Renvoie la colonne où se rangent ses contrôles : chacun se
-- pose en `y`, puis l'abaisse. `name` nomme le titre du panneau, s'il en a un.
local function NewCard(page, x, y, width, height, name)
	local card = Skin.Card(page, width, height)
	card:SetPoint("TOPLEFT", x, y)
	local column = { parent = card, x = PAD, width = width - 2 * PAD, y = -14 }
	if name then
		local title = card:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		title:SetPoint("TOPLEFT", column.x, column.y)
		Caption(title, name)
		column.y = column.y - 26
	end
	return column
end

-- Case à cocher, suivie de son nom, qui se clique aussi
local function AddCheckbox(column, name, get, set, raw)
	local check = CreateFrame("CheckButton", nil, column.parent, "MinimalCheckboxTemplate")
	check:SetPoint("TOPLEFT", column.x - 3, column.y + 1)
	column.y = column.y - ROW
	local label = check:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	label:SetPoint("LEFT", check, "RIGHT", 1, 0)
	if raw then
		label:SetText(name)
		check:SetHitRectInsets(0, -(label:GetStringWidth() + 3), 0, 0)
	else
		Caption(label, name, function()
			check:SetHitRectInsets(0, -(label:GetStringWidth() + 3), 0, 0)
		end)
	end
	check:SetScript("OnClick", function(self)
		local checked = self:GetChecked()
		PlaySound(checked and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		set(checked)
	end)
	if raw then SetTooltip(check, name, name) else SetTooltip(check, name) end
	local available = true
	function check:SetAvailable(value)
		if value == available then return end
		available = value
		self:SetEnabled(value)
		Dim(label, available, 1, 1, 1)
	end
	refreshers[#refreshers + 1] = function() check:SetChecked(get()) end
	Index(check, name)
	return check
end

-- Case à cocher d'un réglage oui/non de Wildspark ; `scoped` : un réglage de personnalisation
local function AddOption(column, name, key, scoped)
	return AddCheckbox(column, name, (scoped and ScopedGetter or Getter)(key), (scoped and ScopedSetter or Setter)(key))
end

-- Curseur d'un réglage numérique : son nom et sa valeur sur une ligne, le curseur dessous ;
-- avec `inline`, largeur donnée au curseur, tout tient sur une ligne, le curseur entre le nom
-- et la valeur, et ces lignes se touchent dans un panneau `tight`. `pattern` nomme le format
-- de la valeur, qui dépend de la langue ; sans lui, le nombre seul. `scoped` : un réglage de
-- personnalisation.
local function AddSlider(column, name, key, pattern, scoped, inline)
	local limits = ns.LIMITS[key]
	local get, set = (scoped and ScopedGetter or Getter)(key), (scoped and ScopedSetter or Setter)(key)
	local function Format(number)
		return (pattern and L[pattern] or "%d"):format(number)
	end
	local row = CreateFrame("Frame", nil, column.parent)
	row:SetSize(column.width, inline and 28 or 40)
	row:SetPoint("TOPLEFT", column.x, column.y)
	row:EnableMouse(true)
	column.y = column.y - (inline and (column.tight and 28 or 32) or 44)
	local label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	local value = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	local slider = CreateFrame("Frame", nil, row, "MinimalSliderWithSteppersTemplate")
	if inline then
		label:SetPoint("LEFT", 0, 0)
		value:SetPoint("RIGHT", 0, 0)
		slider:SetSize(inline, 20)
		slider:SetPoint("RIGHT", -VALUE, 0)
	else
		label:SetPoint("TOPLEFT", 0, -3)
		value:SetPoint("TOPRIGHT", 0, -3)
		slider:SetSize(column.width, 20)
		slider:SetPoint("BOTTOMLEFT", 0, 0)
	end
	Caption(label, name)
	slider:Init(get(), limits[1], limits[2], limits[2] - limits[1])
	Index(row, name)
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, number)
		number = math.floor(number + 0.5)
		value:SetText(Format(number))
		if not refreshing and number ~= get() then set(number) end
	end, row)
	SetTooltip(row, name)
	SetTooltip(slider.Slider, name)
	row.slider = slider
	local wasAvailable
	function row:SetAvailable(available)
		if available == wasAvailable then return end -- ne pas toucher à un curseur en cours de glissement
		wasAvailable = available
		slider:SetEnabled(available)
		Dim(label, available, 1, 1, 1)
		Dim(value, available, 1, 0.82, 0)
	end
	refreshers[#refreshers + 1] = function()
		slider:SetValue(get())
		value:SetText(Format(get()))
	end
	return row
end

-- Police du nom des objets, une à la fois, entre les flèches d'un curseur du jeu dont la barre
-- est cachée : son nom s'y écrit dans la police même. Sur la ligne, comme un curseur `inline`.
local function AddFont(column, name, width)
	local get, set = ScopedGetter("textFont"), ScopedSetter("textFont")
	local row = CreateFrame("Frame", nil, column.parent)
	row:SetSize(column.width, 28)
	row:SetPoint("TOPLEFT", column.x, column.y)
	row:EnableMouse(true)
	column.y = column.y - (column.tight and 28 or 32)
	local label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	label:SetPoint("LEFT", 0, 0)
	Caption(label, name)
	local stepper = CreateFrame("Frame", nil, row, "MinimalSliderWithSteppersTemplate")
	stepper:SetSize(width, 20)
	stepper:SetPoint("RIGHT", -VALUE, 0)
	stepper.Slider:Hide()
	local text = stepper:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	text:SetPoint("CENTER", stepper.Slider, "CENTER", 0, 0)
	local font, height, flags = text:GetFont()
	local list = ns.FontChoices()
	local function Show(key)
		text:SetText(ns.FontName(key) or L.FONT_GAME)
		local file, ok, done = ns.FontFile(key)
		if file then ok, done = pcall(text.SetFont, text, file, height, flags) end
		if not (ok and done ~= false) and font then text:SetFont(font, height, flags) end
	end
	-- un client qui n'a que la police du jeu garde deux crans, et la ligne grisée
	stepper:Init(1, 1, math.max(#list, 2), math.max(#list, 2) - 1)
	Index(row, name)
	stepper:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, number)
		local key = list[math.floor(number + 0.5)]
		if not key then return end
		Show(key)
		if not refreshing and key ~= get() then set(key) end
	end, row)
	SetTooltip(row, name)
	row.slider = stepper
	local wasAvailable
	function row:SetAvailable(available)
		if available == wasAvailable then return end
		wasAvailable = available
		stepper:SetEnabled(available)
		Dim(label, available, 1, 1, 1)
		Dim(text, available, 1, 0.82, 0)
	end
	refreshers[#refreshers + 1] = function()
		local key = get()
		for index, choice in ipairs(list) do
			if choice == key then stepper:SetValue(index) end
		end
		Show(key)
		row:SetAvailable(#list > 1 and ns.GetOption("showName", ScopeCategory()))
	end
	return row
end

-- Choix entre quelques valeurs, par des boutons radio rangés `perRow` par ligne sous le nom
-- du choix ; `get` donne la valeur en place, `set` reçoit celle qui est choisie
local function AddChoice(column, name, choices, get, set, perRow)
	local top = 22
	local height = top + math.ceil(#choices / perRow) * RADIO_ROW
	local row = CreateFrame("Frame", nil, column.parent)
	row:SetSize(column.width, height - 4)
	Index(row, name)
	row:SetPoint("TOPLEFT", column.x, column.y)
	row:EnableMouse(true)
	column.y = column.y - height
	local label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	label:SetPoint("TOPLEFT", 0, -3)
	Caption(label, name)
	SetTooltip(row, name)
	local radios = {}
	for index, choice in ipairs(choices) do
		local radio = CreateFrame("CheckButton", nil, row, "UIRadioButtonTemplate")
		radio:SetPoint("TOPLEFT", (index - 1) % perRow * column.width / perRow + 2, -top - math.floor((index - 1) / perRow) * RADIO_ROW)
		radio.text:SetFontObject(GameFontHighlight)
		local function Fit()
			radio:SetHitRectInsets(0, -(radio.text:GetStringWidth() + 5), 0, 0) -- le texte se clique aussi
		end
		if choice[2] then
			Caption(radio.text, choice[2], Fit)
			SetTooltip(radio, choice[2])
		else
			radio.text:SetText(choice[3])
			Fit()
			SetTooltip(radio, nil, choice[3])
		end
		radio:SetScript("OnClick", function()
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			set(choice[1]) -- le rafraîchissement qui suit coche le bon bouton
		end)
		radios[index] = radio
	end
	refreshers[#refreshers + 1] = function()
		local current = get()
		for index, choice in ipairs(choices) do radios[index]:SetChecked(current == choice[1]) end
	end
	return row
end

-- Choix de l'effet : un bouton d'icône par effet, qui en porte le dessin (`icon`, dans
-- Effects.lua) dans la couleur des objets que la page règle, et son nom dessous
local function AddEffects(column)
	local cell = column.width / PER_ROW
	local lines = math.ceil(#ns.EFFECT_ORDER / PER_ROW)
	local top, pitch = 24, SLOT + 18
	local row = CreateFrame("Frame", nil, column.parent)
	row:SetSize(column.width, top + lines * pitch - 4)
	row:SetPoint("TOPLEFT", column.x, column.y)
	row:EnableMouse(true)
	column.y = column.y - top - lines * pitch
	local label = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	label:SetPoint("TOPLEFT", 0, -2)
	Caption(label, "EFFECT")
	Index(row, "EFFECT")
	SetTooltip(row, "EFFECT")
	local get, set = ScopedGetter("effect"), ScopedSetter("effect")
	local buttons, layers = {}, {}
	for index, key in ipairs(ns.EFFECT_ORDER) do
		local name = "EFFECT_" .. key:upper()
		local button = Skin.IconButton(row, SLOT)
		button:SetPoint("TOP", row, "TOPLEFT", ((index - 1) % PER_ROW + 0.5) * cell, -top - math.floor((index - 1) / PER_ROW) * pitch)
		button.effect = key
		local side = SLOT - 8 -- le dessin tient dans l'emplacement, à l'écart de son liseré
		for depth, layer in ipairs(ns.EFFECTS[key].icon or {}) do
			local texture = button:CreateTexture(nil, "ARTWORK", nil, depth)
			if texture:SetTexture(MEDIA .. layer[1] .. ".tga") == false then texture:Hide() end
			texture:SetBlendMode("ADD")
			texture:SetSize(layer[2] * side, layer[3] * side)
			texture:SetPoint("CENTER", layer[4] * side, layer[5] * side)
			layers[#layers + 1] = { texture = texture, alpha = layer[6], hot = layer[7] }
		end
		local title = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		title:SetPoint("TOP", button, "BOTTOM", 0, 0)
		Caption(title, name)
		button:SetScript("OnClick", function()
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			set(key) -- le rafraîchissement qui suit coche le bon bouton
		end)
		SetTooltip(button, name)
		buttons[key] = button
	end
	refreshers[#refreshers + 1] = function()
		local current = get()
		for key, button in pairs(buttons) do button:SetChecked(key == current) end
		local r, g, b = LookColor()
		for _, layer in ipairs(layers) do
			if layer.hot then
				layer.texture:SetVertexColor(0.5 + 0.5 * r, 0.5 + 0.5 * g, 0.5 + 0.5 * b, layer.alpha)
			else
				layer.texture:SetVertexColor(r, g, b, layer.alpha)
			end
		end
	end
end

local function AddButton(parent, name, onClick, width)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width or 130, 22)
	Caption(button, name)
	button:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
		onClick()
	end)
	SetTooltip(button, name)
	return button
end


-- Change le texte d'un bouton, sans y toucher quand il est déjà le bon
local function SetLabel(button, text)
	if button:GetText() ~= text then button:SetText(text) end
end

-- Ouvre le sélecteur de couleur du jeu sur la couleur d'une catégorie : elle suit le sélecteur
-- en direct, et lui revient s'il est annulé
local function PickColor(key)
	if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then
		ns.Print(L.MSG_NO_PICKER)
		return
	end
	local r, g, b = ns.GetColor(key)
	ColorPickerFrame:SetupColorPickerAndShow({
		r = r, g = g, b = b, hasOpacity = false,
		swatchFunc = function() ns.SetColor(key, ColorPickerFrame:GetColorRGB()) end,
		cancelFunc = function(previous) ns.SetColor(key, previous.r, previous.g, previous.b) end,
	})
end

-- Pastille de la couleur d'une catégorie. Un clic gauche ouvre le sélecteur de couleur, un clic
-- droit rend la couleur d'origine. `swatch.fill` est son aplat.
local function AddSwatch(parent, key)
	local swatch = CreateFrame("Button", nil, parent)
	swatch:SetSize(16, 16)
	swatch:RegisterForClicks("AnyUp")
	local border = swatch:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints()
	border:SetColorTexture(0, 0, 0, 1)
	local fill = swatch:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("TOPLEFT", 1, -1)
	fill:SetSize(14, 14)
	swatch.fill = fill
	swatch:SetScript("OnClick", function(_, mouseButton)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
		if mouseButton == "RightButton" then ns.SetColor(key) else PickColor(key) end
	end)
	swatch:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip_SetTitle(GameTooltip, L.COLOR)
		GameTooltip_AddNormalLine(GameTooltip, L.COLOR_TIP)
		GameTooltip_AddInstructionLine(GameTooltip, L.TIP_COLOR_SET)
		GameTooltip_AddInstructionLine(GameTooltip, L.TIP_COLOR_RESET)
		GameTooltip:Show()
	end)
	swatch:SetScript("OnLeave", function() GameTooltip:Hide() end)
	refreshers[#refreshers + 1] = function() fill:SetColorTexture(ns.GetColor(key)) end
	return swatch
end

-- Objets écartés par leur nom : leur nombre à gauche et, à son survol, leurs noms ; à droite, le
-- bouton qui écarte l'objet visé en ce moment, ou cesse de l'écarter
local function AddIgnore(column)
	local row = CreateFrame("Frame", nil, column.parent)
	row:SetSize(column.width, 26)
	row:SetPoint("TOPLEFT", column.x, column.y)
	row:EnableMouse(true)
	column.y = column.y - ROW
	local label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	label:SetPoint("LEFT", 0, 0)
	row:SetScript("OnEnter", function(self)
		local names = ns.IgnoredNames()
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip_SetTitle(GameTooltip, L.IGNORED:format(#names))
		GameTooltip_AddNormalLine(GameTooltip, L.IGNORED_TIP)
		for index = 1, math.min(#names, 12) do GameTooltip_AddInstructionLine(GameTooltip, names[index]) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local button = AddButton(row, "IGNORE_TARGET", ns.IgnoreTarget)
	button:SetPoint("RIGHT", 0, 0)
	refreshers[#refreshers + 1] = function() label:SetText(L.IGNORED:format(#ns.IgnoredNames())) end
end

-- Touches qui ne font pas un raccourci à elles seules
local MODIFIER_KEYS = {
	LALT = true, RALT = true, ALT = true, LCTRL = true, RCTRL = true, CTRL = true, LSHIFT = true, RSHIFT = true, SHIFT = true,
	LMETA = true, RMETA = true, META = true, UNKNOWN = true,
}

-- Renvoie la touche précédée des touches de modification tenues ("SHIFT-E"), dans l'ordre
-- qu'attend le jeu ; nil pour une touche de modification seule
local function KeyChord(key)
	if MODIFIER_KEYS[key] then return nil end
	local chord = ""
	if IsAltKeyDown() then chord = chord .. "ALT-" end
	if IsControlKeyDown() then chord = chord .. "CTRL-" end
	if IsShiftKeyDown() then chord = chord .. "SHIFT-" end
	if IsMetaKeyDown and IsMetaKeyDown() then chord = chord .. "META-" end
	return chord .. key
end

-- Renvoie le nom que porte dans un raccourci un bouton de souris reçu par OnClick, hors
-- boutons gauche et droit, qui ne s'assignent pas
local function MouseKey(mouseButton)
	if mouseButton == "MiddleButton" then return "BUTTON3" end
	local number = mouseButton:match("^Button(%d+)$")
	return number and "BUTTON" .. number
end

-- Touche d'interaction : son nom à gauche, à droite un bouton qui l'affiche. Un clic gauche
-- sur le bouton attend la prochaine touche (ou bouton de souris, ou cran de molette), Échap
-- annule ; un clic droit retire la touche. Une touche qui sert déjà à un autre raccourci du
-- jeu doit être pressée une seconde fois pour lui être prise. Renvoie de quoi interrompre
-- l'attente d'une touche.
local function AddKeybind(column, name)
	local row = CreateFrame("Frame", nil, column.parent)
	row:SetSize(column.width, 26)
	row:SetPoint("TOPLEFT", column.x, column.y)
	row:EnableMouse(true)
	column.y = column.y - ROW
	local label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	label:SetPoint("LEFT", 0, 0)
	Caption(label, name)
	SetTooltip(row, name)

	local button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	button:SetSize(150, 22)
	button:SetPoint("RIGHT", 0, 0)
	button:RegisterForClicks("AnyUp")
	button:EnableKeyboard(false) -- ne pas capter de touches tant qu'on n'écoute pas
	keybindButton = button
	Index(row, name)
	local listening = false  -- le bouton attend une touche
	local contested          -- touche qui sert déjà ailleurs, en attente d'une seconde pression

	local function ShowTooltip()
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip_SetTitle(GameTooltip, L[name])
		if contested then
			GameTooltip_AddNormalLine(GameTooltip, L.KEY_TAKEN:format(ns.KeyText(contested), ns.KeyOwner(contested) or "?"))
		elseif listening then
			GameTooltip_AddNormalLine(GameTooltip, L.KEY_LISTEN_TIP)
		else
			GameTooltip_AddNormalLine(GameTooltip, L[name .. "_TIP"])
			GameTooltip_AddInstructionLine(GameTooltip, L.TIP_KEY_SET)
			GameTooltip_AddInstructionLine(GameTooltip, L.TIP_KEY_CLEAR)
		end
		GameTooltip:Show()
	end

	local function Update()
		local key = ns.GetInteractKey()
		SetLabel(button, contested and L.CONFIRM or listening and L.KEY_LISTEN or key and ns.KeyText(key) or L.KEY_NONE)
		if button:IsMouseOver() then ShowTooltip() end
	end

	-- Tant qu'il attend une touche, le bouton garde pour lui le clavier et la molette
	local function Listen(on)
		listening, contested = on, nil
		button:EnableKeyboard(on)
		button:EnableMouseWheel(on)
		Update()
	end

	local function Assign(key)
		local owner = key and ns.KeyOwner(key)
		local changed, reason = ns.SetInteractKey(key)
		if not changed then
			ns.Print(reason)
		elseif owner then
			ns.Print(L.MSG_KEY_REPLACED:format(ns.KeyText(key), owner))
		end
	end

	local function Press(key)
		if key == "ESCAPE" then Listen(false) return end
		local chord = KeyChord(key)
		if not chord then return end
		if chord ~= contested and ns.KeyOwner(chord) then
			contested = chord
			ns.Print(L.KEY_TAKEN:format(ns.KeyText(chord), ns.KeyOwner(chord)))
			Update()
			return
		end
		Listen(false)
		Assign(chord)
	end

	button:SetScript("OnKeyDown", function(_, key) Press(key) end)
	button:SetScript("OnMouseWheel", function(_, delta) Press(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
	button:SetScript("OnClick", function(self, mouseButton)
		if blockClick > 0 or not self:IsMouseOver() then return end
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
		local mouseKey = MouseKey(mouseButton)
		if listening then
			if mouseKey then Press(mouseKey) else Listen(false) end
		elseif mouseButton == "RightButton" then
			Assign(nil)
		elseif mouseButton == "LeftButton" then
			if InCombatLockdown() then ns.Print(L.MSG_KEY_COMBAT) else Listen(true) end
		end
	end)
	button:SetScript("OnEnter", ShowTooltip)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button:SetScript("OnEvent", Update) -- raccourcis changés ailleurs, dans les options du jeu par exemple
	button:RegisterEvent("UPDATE_BINDINGS")
	refreshers[#refreshers + 1] = Update
	-- pour la fermeture de la fenêtre : rend le clavier si le bouton attendait une touche
	return function()
		if listening then Listen(false) end
	end
end

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------

local function RefreshMenu()
	refreshing = true
	for _, refresh in ipairs(refreshers) do refresh() end
	refreshing = false
end

-- Montre une page : "settings", ou "look", avec les objets dont elle règle l'apparence s'ils
-- sont donnés ("all", ou une catégorie, que la fenêtre d'aperçu montre alors si elle est ouverte)
local function Open(name, scope)
	if hideSearchResults then hideSearchResults() end
	openPage, effectScope = name, scope or effectScope
	for key, page in pairs(pages) do page:SetShown(key == name) end
	RefreshMenu()
	if scope and scope ~= "all" and ns.ShowPreviewCategory then ns.ShowPreviewCategory(scope) end
end

-- Titre de la page des objets : il dit pour lesquels elle règle l'apparence
local function LookTitle()
	local category = ScopeCategory()
	return category and L.LOOK_OF:format(L["CATEGORY_" .. category:upper()]) or L.LOOK_OF_ALL
end

-- Nom de l'effet que portent ces objets : tous (nil), ou une catégorie
local function EffectName(category)
	return L["EFFECT_" .. ns.GetOption("effect", category):upper()]
end

-- Ligne de la liste des objets, à la manière d'un métier dans sa fenêtre : une icône, un nom
-- et, dessous, l'effet que portent ces objets. La cliquer règle la page sur eux. Pour une
-- catégorie (`key`), elle porte aussi sa couleur et la case qui la met ou non en lumière.
local function AddEntry(column, name, icon, key)
	local scope = key or "all"
	local row = CreateFrame("CheckButton", nil, column.parent)
	row:SetSize(column.width + 2 * (PAD - 6), ENTRY - 2)
	row:SetPoint("TOPLEFT", 6, column.y)
	column.y = column.y - ENTRY
	row.scope = scope
	Index(row, name, scope)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	local chosen = row:CreateTexture(nil, "BACKGROUND")
	chosen:SetAllPoints()
	chosen:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
	chosen:SetBlendMode("ADD")
	chosen:SetVertexColor(1, 0.82, 0, 0.45)
	local image, slot = Skin.Slot(row, SLOT, "LEFT", 4, 0)
	Skin.SetIcon(image, icon)
	local ring = row:CreateTexture(nil, "OVERLAY", nil, 1)
	ring:SetTexture("Interface\\Buttons\\CheckButtonHilight")
	ring:SetBlendMode("ADD")
	ring:SetSize(SLOT, SLOT)
	ring:SetPoint("CENTER", slot, "CENTER", 0, 0)
	local title = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title:SetPoint("LEFT", slot, "RIGHT", 9, 7)
	Caption(title, name)
	local sub = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
	row:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		Open("look", scope)
	end)

	if key then
		local toggle = CreateFrame("CheckButton", nil, row, "MinimalCheckboxTemplate")
		toggle:SetPoint("RIGHT", -4, 0)
		toggle:SetScript("OnClick", function(self)
			local checked = self:GetChecked()
			PlaySound(checked and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
			ns.SetCategory(key, checked)
		end)
		SetTooltip(toggle, name)
		local swatch = AddSwatch(row, key)
		swatch:SetPoint("RIGHT", toggle, "LEFT", -4, 0)
		row.toggle, row.swatch = toggle, swatch
	end
	refreshers[#refreshers + 1] = function()
		local selected = effectScope == scope
		local shown = not key or ns.IsCategoryShown(key) and true or false
		row:SetChecked(selected)
		chosen:SetShown(selected)
		ring:SetShown(selected)
		image:SetDesaturated(not shown)
		Dim(title, shown, 1, 0.82, 0)
		sub:SetText(shown and EffectName(key) or L.TIP_DISABLED)
		sub:SetTextColor(0.6, 0.6, 0.6)
		if key then row.toggle:SetChecked(shown) end
	end
	return row
end

local function CreateMenu()
	local frame = Skin.Window("WildsparkMenu", WIDTH, HEIGHT)
	menu = frame
	frame.title:SetText("WildSpark")
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relativePoint, x, y = self:GetPoint(1)
		-- "+ 0" : pas de -0 dans les réglages sauvegardés, Lua 5.1 y relirait tous les zéros en -0
		ns.db.menuPoint = { point, relativePoint, x + 0, y + 0 }
	end)
	local saved = ns.db.menuPoint
	frame:ClearAllPoints()
	if saved then
		frame:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
	else
		frame:SetPoint("LEFT", UIParent, "LEFT", 30, 20) -- à gauche : le personnage reste visible
	end

	-- Sous la barre de titre, à droite du portrait : le nom de la page
	local heading = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	heading:SetPoint("TOPLEFT", 68, -33)
	refreshers[#refreshers + 1] = function()
		heading:SetText(openPage == "look" and LookTitle() or L[PAGE_TITLES[openPage]])
	end

	-- Les onglets du bord droit : un par page. Celle de la minimap n'existe qu'avec NodeScan.lua,
	-- qu'une mise à jour faite pendant que le jeu tourne n'a pas encore chargé. WildMaps stays
	-- visible even if one of its files failed to initialize, so that failure is discoverable.
	local list = { { "look", Skin.PORTRAIT, "HEADER_OBJECTS" } }
	if ns.UpdateNodes then list[#list + 1] = { "nodes", ICONS .. NODES_ICON, "NODES_PAGE" } end
	list[#list + 1] = { "settings", ICONS .. SETTINGS_ICON, "SETTINGS" }
	if _G.WildBuffs then list[#list + 1] = { "buffs", ICONS .. "Spell_Holy_GreaterHeal", "BUFFS_TAB" } end
	if ns.kit then list[#list + 1] = { "camping", MEDIA .. "WildFireIcon", "CAMPING_TAB" } end
	if ns.WildGroups then list[#list + 1] = { "groups", ICONS .. "INV_SideTab_GroupFinder_c60", "WILDGROUPS_TAB" } end
	if ns.WildInfo then list[#list + 1] = { "info", MEDIA .. "icon.tga", "WILDINFO_TAB" } end
	if ns.WildTarget then list[#list + 1] = { "target", ICONS .. WILDTARGET_ICON, "WILDTARGET_TAB" } end
	if ns.WildLootRolls then list[#list + 1] = { "lootrolls", ICONS .. "INV_Misc_Dice_02", "WILDLOOTROLLS_TAB" } end
	frame.tabs = {}
	local tab_top, tab_bottom = 58, 12
	local tab_size, tab_gap = 40, 3
	local tab_pitch = tab_size + tab_gap
	for tabIndex, tab in ipairs(list) do
		local name, text = tab[1], tab[3]
		-- Bounded icon buttons avoid overlap from the oversized artwork on
		-- Blizzard's side-tab template while keeping full-size icons.
		local button = CreateFrame("CheckButton", nil, frame)
		button:SetSize(tab_size, tab_size)
		button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -tab_top - (tabIndex - 1) * tab_pitch)
		local back = button:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0, 0, 0, 0.9)
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", 3, -3)
		icon:SetPoint("BOTTOMRIGHT", -3, 3)
		icon:SetTexture(tab[2])
		button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		button:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
		button:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB); Open(name) end)
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip_SetTitle(GameTooltip, self.tooltipText)
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		button.tooltipText = L[text]
		captions[#captions + 1] = function() button.tooltipText = L[text] end
		refreshers[#refreshers + 1] = function() button:SetChecked(openPage == name) end
		frame.tabs[name] = button
	end

	local height = HEIGHT - TOP - FOOT
	for _, tab in ipairs(list) do
		local page = CreateFrame("Frame", nil, frame)
		page:SetSize(WIDTH - 2 * EDGE - TAB_RAIL_WIDTH, height)
		page:SetPoint("TOPLEFT", EDGE, -TOP)
		pages[tab[1]] = page
		pageFrames[page] = tab[1]
	end

	local page, column
	-- WildMaps: Quantum Dungeon Tools' Minimap Lens integrated as a WildSpark module.
	page = pages.wildmaps
	if page and ns.WildMaps and ns.WildMapsUI and ns.WildMapsTriggers then
		column = NewCard(page, 0, 0, page:GetWidth(), 500, "WILDMAPS_TAB")
		local note = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		note:SetPoint("TOPLEFT", column.x, column.y)
		note:SetWidth(column.width)
		note:SetJustifyH("LEFT")
		note:SetWordWrap(true)
		Caption(note, "WILDMAPS_NOTE")
		column.y = column.y - note:GetStringHeight() - 12

		local function lensDB() return ns.db.wildMaps end
		local toggleLens
		local function refreshModuleButton()
			if not toggleLens then return end
			SetLabel(toggleLens, ns.WildMapsUI:IsOn() and L.WILDMAPS_CLOSE or L.WILDMAPS_OPEN)
			toggleLens:SetEnabled(ns.WildMaps.isOn(lensDB()))
		end
		AddCheckbox(column, "WILDMAPS_ENABLED", function() return ns.WildMaps.isOn(lensDB()) end, function(on)
			ns.WildMapsUI:SetModuleOn(on)
			ns.WildMapsTriggers:Refresh()
			refreshModuleButton()
		end)
		toggleLens = AddButton(column.parent, "WILDMAPS_OPEN", function()
			ns.WildMapsTriggers:Toggle("tab")
			refreshModuleButton()
		end, 200)
		toggleLens:SetPoint("TOPLEFT", column.x, column.y)
		column.y = column.y - 34

		refreshers[#refreshers + 1] = refreshModuleButton
		ns.WildMapsUI:OnChange(refreshModuleButton)

		local function LensSlider(key, label, spec)
			local row = CreateFrame("Frame", nil, column.parent)
			row:SetSize(column.width, 40)
			row:SetPoint("TOPLEFT", column.x, column.y)
			column.y = column.y - 46
			local title = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			title:SetPoint("TOPLEFT", 0, -3)
			Caption(title, label)
			local value = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
			value:SetPoint("TOPRIGHT", 0, -3)
			local slider = CreateFrame("Frame", nil, row, "MinimalSliderWithSteppersTemplate")
			slider:SetSize(column.width, 20)
			slider:SetPoint("BOTTOMLEFT", 0, 0)
			local function read() return math.floor(ns.WildMaps.get(lensDB(), key) * 100 + 0.5) end
			local function formatValue(n) return label == "WILDMAPS_SIZE" and (n .. "%") or (n .. "%") end
			slider:Init(read(), math.floor(spec.min * 100 + 0.5), math.floor(spec.max * 100 + 0.5), math.floor(spec.step * 100 + 0.5))
			slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, n)
				n = math.floor(n + 0.5)
				value:SetText(formatValue(n))
				if refreshing or n == read() then return end
				if key == "size" then ns.WildMapsUI:SetSize(n / 100) else ns.WildMapsUI:SetOpacity(n / 100) end
			end, row)
			SetTooltip(row, label)
			refreshers[#refreshers + 1] = function()
				local n = read()
				slider:SetValue(n)
				value:SetText(formatValue(n))
			end
		end
		LensSlider("size", "WILDMAPS_SIZE", ns.WildMaps.SIZE)
		LensSlider("opacity", "WILDMAPS_OPACITY", ns.WildMaps.OPACITY)

		AddCheckbox(column, "WILDMAPS_LOCKED", function() return ns.WildMaps.get(lensDB(), "locked") end, function(on)
			lensDB().locked = on
			ns.WildMapsUI:RefreshDrag()
		end)
		AddCheckbox(column, "WILDMAPS_HOVER_ONLY", function() return ns.WildMaps.get(lensDB(), "hoverOnly") end, function(on)
			lensDB().hoverOnly = on
			ns.WildMapsTriggers:Refresh()
		end)
		AddCheckbox(column, "WILDMAPS_HIDE_GATHERING", function() return ns.WildMaps.get(lensDB(), "hideGathering") end, function(on)
			lensDB().hideGathering = on
			ns.WildMapsUI:RefreshGathering()
		end)
		AddCheckbox(column, "WILDMAPS_TRACK_TARGET", function() return ns.WildMapsTracking and ns.WildMapsTracking:IsEnabled("Target") end, function(on)
			if ns.WildMapsTracking then ns.WildMapsTracking:SetEnabled("Target", on) end
		end)
		AddCheckbox(column, "WILDMAPS_TRACK_FOCUS", function() return ns.WildMapsTracking and ns.WildMapsTracking:IsEnabled("Focus") end, function(on)
			if ns.WildMapsTracking then ns.WildMapsTracking:SetEnabled("Focus", on) end
		end)
		local resetLens = AddButton(column.parent, "WILDMAPS_RESET_POSITIONS", function()
			ns.WildMapsUI:SetPosition(nil)
			lensDB().buttonPos = nil
			ns.WildMapsTriggers:Replace()
		end, 200)
		resetLens:SetPoint("BOTTOMLEFT", column.x, 12)
	elseif page then
		-- Only when the WildMaps page exists: the lens is retired and its tab removed.
		column = NewCard(page, 0, 0, page:GetWidth(), 130, "WILDMAPS_TAB")
		local unavailable = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		unavailable:SetPoint("TOPLEFT", column.x, column.y)
		unavailable:SetWidth(column.width)
		unavailable:SetJustifyH("LEFT")
		unavailable:SetWordWrap(true)
		unavailable:SetText("WildMaps did not initialize. Check for addon errors and make sure the WildSpark package is fully updated.")
	end


	-- Page des objets. À gauche leur liste : tous, puis chaque catégorie.
	page = pages.look
	column = NewCard(page, 0, 0, LIST, height, "HEADER_OBJECTS")
	AddEntry(column, "SCOPE_ALL", Skin.PORTRAIT)
	for _, key in ipairs(ns.CATEGORY_ORDER) do
		AddEntry(column, "CATEGORY_" .. key:upper(), ICONS .. (CATEGORY_ICONS[key] or "INV_Misc_QuestionMark"), key)
	end

	-- À droite, leur apparence : ce qu'elle règle au juste, puis l'effet et ses réglages. Tout
	-- s'applique aussitôt à la wildspark en cours.
	column = NewCard(page, LIST + GAP, 0, page:GetWidth() - LIST - GAP, height)
	column.tight = true
	local note = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", column.x, column.y)
	note:SetWidth(column.width)
	note:SetJustifyH("LEFT")
	note:SetTextColor(0.75, 0.75, 0.75)
	note:SetWordWrap(true)
	note:SetText(L.SCOPE_ALL_TIP)
	local noteHeight = note:GetStringHeight()
	note:SetText(L.SCOPE_ONE_TIP)
	noteHeight = math.max(noteHeight, note:GetStringHeight())
	note:SetText(L.SCOPE_ALL_TIP)
	column.y = column.y - noteHeight - 12
	local shared = AddButton(frame, "SHARED", function() ns.ClearOwnSettings(ScopeCategory()) end, 190)
	shared:SetPoint("TOPRIGHT", -EDGE - 2, -30)
	refreshers[#refreshers + 1] = function()
		local category = ScopeCategory()
		note:SetText(category and L.SCOPE_ONE_TIP or L.SCOPE_ALL_TIP)
		-- le bouton n'a de sens que pour une catégorie qui a des réglages à elle
		local own = openPage == "look" and category ~= nil and ns.HasOwnSettings(category)
		shared:SetEnabled(own)
		shared:SetShown(own)
	end
	AddEffects(column)
	AddSlider(column, "SIZE", "size", nil, true, 200)
	AddSlider(column, "INTENSITY", "intensity", "FORMAT_PERCENT", true, 200)
	AddSlider(column, "OFFSET", "offsetY", nil, true, 200)
	column.y = column.y - 4
	-- les cases vont deux par ligne : la wildspark, puis le nom et l'icône, dont la taille du texte suit
	local left = column.x
	local function Beside()
		column.x, column.y = left + column.width / 2, column.y + ROW
	end
	AddCheckbox(column, "SILHOUETTE", ScopedGetter("silhouette"), function(checked)
		ns.SetOption("silhouette", checked, ScopeCategory())
		local failure = ns.SilhouetteFailure()
		if checked and failure then ns.Print(L.MSG_CUTOUT_UNAVAILABLE:format(failure)) end
	end)
	Beside()
	AddOption(column, "FADE", "followAlpha", true)
	column.x = left
	AddOption(column, "SHOW_NAME", "showName", true)
	Beside()
	AddOption(column, "SHOW_ICON", "showIcon", true)
	column.x = left
	local textSize = AddSlider(column, "TEXT_SIZE", "textSize", "FORMAT_PERCENT", true, 200)
	refreshers[#refreshers + 1] = function() textSize:SetAvailable(ns.GetOption("showName", ScopeCategory())) end
	AddFont(column, "FONT", 200)

	-- WildBuffs lives on its own Wildspark page. The compact controls are here;
	-- its full class-specific setup and key binding remain available from the button.
	page = pages.buffs
	if page and _G.WildBuffs then
		local buffs = _G.WildBuffs
		column = NewCard(page, 0, 0, page:GetWidth(), height, "BUFFS_CARD")
		local note = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		note:SetPoint("TOPLEFT", column.x, column.y)
		note:SetWidth(column.width)
		note:SetJustifyH("LEFT")
		note:SetWordWrap(true)
		note:SetText(L.BUFFS_NOTE)
		column.y = column.y - note:GetStringHeight() - 12
		if buffs.supported then
			AddCheckbox(column, "BUFFS_SHOW_BUTTON", function() return buffs.GetOption("hidden") ~= true end, function(value)
				buffs.SetOption("hidden", not value)
			end)
			AddCheckbox(column, "BUFFS_SHOW_MINIMAP", function() return buffs.GetOption("mmHidden") ~= true end, function(value)
				buffs.SetOption("mmHidden", not value)
			end)
			AddCheckbox(column, "BUFFS_HIDE_INSTANCES", function() return buffs.GetOption("instanceOff") ~= false end, function(value)
				buffs.SetOption("instanceOff", value)
			end)
			AddCheckbox(column, "BUFFS_HIDE_COMBAT", function() return buffs.GetOption("hideInCombat") == true end, function(value)
				buffs.SetOption("hideInCombat", value)
			end)
			AddCheckbox(column, "BUFFS_GLOW", function() return buffs.GetOption("flash") ~= false end, function(value)
				buffs.SetOption("flash", value)
			end)
			local options = AddButton(column.parent, "BUFFS_MORE_OPTIONS", function() buffs.OpenOptions() end, 210)
			options:SetPoint("TOPLEFT", column.x, column.y - 4)
		else
			local unsupported = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			unsupported:SetPoint("TOPLEFT", column.x, column.y)
			unsupported:SetWidth(column.width)
			unsupported:SetJustifyH("LEFT")
			unsupported:SetText(L.BUFFS_UNSUPPORTED:format(buffs.class or "?"))
		end
	end

	-- WildFire is embedded as its own module and keeps its full native settings.
	page = pages.camping
	if page and ns.kit then
		local kit = ns.kit
		column = NewCard(page, 0, 0, page:GetWidth(), height, "CAMPING_CARD")
		local note = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		note:SetPoint("TOPLEFT", column.x, column.y)
		note:SetWidth(column.width)
		note:SetJustifyH("LEFT")
		note:SetWordWrap(true)
		note:SetText(L.CAMPING_NOTE)
		column.y = column.y - note:GetStringHeight() - 12
		AddCheckbox(column, "CAMPING_SHOW_KIT", function() return kit.db and kit.db.shown ~= false end, function(value)
			if kit.SetShownKit then kit:SetShownKit(value) end
		end)
		AddCheckbox(column, "CAMPING_SHOW_MINIMAP", function() return kit.db and kit.db.minimapButton ~= false end, function(value)
			if not kit.db then return end
			kit.db.minimapButton = value
			if kit.ApplyMinimap then kit:ApplyMinimap() end
			if kit.SettingsChanged then kit:SettingsChanged() end
		end)
		local openKit = AddButton(column.parent, "CAMPING_OPEN_KIT", function()
			if kit.Toggle then kit:Toggle() end
		end, 190)
		openKit:SetPoint("TOPLEFT", column.x, column.y - 4)
		local options = AddButton(column.parent, "CAMPING_OPEN_SETTINGS", function()
			if kit.OpenSettings then kit:OpenSettings() end
		end, 220)
		options:SetPoint("LEFT", openKit, "RIGHT", 8, 0)
	end


	page = pages.groups
	if page and ns.WildGroups then
		local groups = ns.WildGroups
		column = NewCard(page, 0, 0, page:GetWidth(), height, "WILDGROUPS_TAB")
		local note = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		note:SetPoint("TOPLEFT", column.x, column.y)
		note:SetWidth(column.width)
		note:SetJustifyH("LEFT")
		note:SetWordWrap(true)
		note:SetText(L.WILDGROUPS_NOTE)
		column.y = column.y - note:GetStringHeight() - 12
		AddCheckbox(column, "WILDGROUPS_ENABLED", function() return groups.IsEnabled() end, function(value) groups.SetEnabled(value) end)
		local open = AddButton(column.parent, "WILDGROUPS_OPEN", function() groups.Open() end, 190)
		open:SetPoint("TOPLEFT", column.x, column.y - 4)
	end


	page = pages.info
	if page and ns.WildInfo then
		local info = ns.WildInfo
		local scroll = CreateFrame("ScrollFrame", "WildSparkInfoScroll", page, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 0, 0)
		scroll:SetPoint("BOTTOMRIGHT", -24, 0)
		local content = CreateFrame("Frame", nil, scroll)
		local contentWidth = page:GetWidth() - 24
		content:SetSize(contentWidth, height)
		scroll:SetScrollChild(content)
		pageFrames[content] = "info"
		local half = (contentWidth - GAP) / 2
		column = NewCard(content, 0, 0, half, height, "WILDINFO_TAB")
		local note = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		note:SetPoint("TOPLEFT", column.x, column.y)
		note:SetWidth(column.width)
		note:SetJustifyH("LEFT")
		note:SetWordWrap(true)
		note:SetText(L.WILDINFO_NOTE)
		column.y = column.y - note:GetStringHeight() - 12
		AddCheckbox(column, "WILDINFO_ENABLED", info.IsEnabled, info.SetEnabled)
		AddCheckbox(column, "WILDINFO_TOOLTIP", info.IsTooltipEnabled, info.SetTooltipEnabled)
		AddCheckbox(column, "WILDINFO_QUEST_DROPS", info.GetQuestDropsEnabled, info.SetQuestDropsEnabled)
		AddCheckbox(column, "WILDINFO_NORMAL_DROPS", info.GetNormalDropsEnabled, info.SetNormalDropsEnabled)
		AddCheckbox(column, "WILDINFO_RARE", info.GetShowRare, info.SetShowRare)
		AddCheckbox(column, "WILDINFO_RESPAWN", info.GetRespawnEnabled, info.SetRespawnEnabled)
		local leftHeight = -column.y + 12
		column.parent:SetHeight(leftHeight)

		column = NewCard(content, half + GAP, 0, half, height, "WILDINFO_RANKINGS_TAB")
		local rankNote = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		rankNote:SetPoint("TOPLEFT", column.x, column.y)
		rankNote:SetWidth(column.width)
		rankNote:SetJustifyH("LEFT")
		rankNote:SetWordWrap(true)
		local function SetRankNote()
			rankNote:SetText(L.WILDINFO_RANKINGS_NOTE:format(info.GetRankingsDataDate(), info.GetWclDataDate()))
		end
		captions[#captions + 1] = SetRankNote
		SetRankNote()
		column.y = column.y - rankNote:GetStringHeight() - 12
		AddCheckbox(column, "WILDINFO_RANKINGS_ENABLED", info.GetRankingsEnabled, info.SetRankingsEnabled)
		AddCheckbox(column, "WILDINFO_RANKINGS_AOTC", info.GetAotcEnabled, info.SetAotcEnabled)
		AddCheckbox(column, "WILDINFO_AOTC_HK", function() return info.GetAotcLineShown("hk") end,
			function(value) info.SetAotcLineShown("hk", value) end)
		AddCheckbox(column, "WILDINFO_AOTC_KD", function() return info.GetAotcLineShown("kd") end,
			function(value) info.SetAotcLineShown("kd", value) end)
		AddCheckbox(column, "WILDINFO_AOTC_FT", function() return info.GetAotcLineShown("ft") end,
			function(value) info.SetAotcLineShown("ft", value) end)
		local raidLabels = {
			["Onyxia's Lair"] = "WILDINFO_AOTC_RAID_ONYXIA",
			["Barrow Deeps"] = "WILDINFO_AOTC_RAID_BARROW",
			["Hyjal Summit"] = "WILDINFO_AOTC_RAID_HYJAL",
		}
		for _, name in ipairs(info.GetAotcRaidNames()) do
			local key = "raid:" .. name
			local label = raidLabels[name]
			if label then
				AddCheckbox(column, label, function() return info.GetAotcLineShown(key) end,
					function(value) info.SetAotcLineShown(key, value) end)
			else
				AddCheckbox(column, name, function() return info.GetAotcLineShown(key) end,
					function(value) info.SetAotcLineShown(key, value) end, true)
			end
		end
		AddCheckbox(column, "WILDINFO_RANKINGS_WCL", info.GetWclEnabled, info.SetWclEnabled)
		AddCheckbox(column, "WILDINFO_WCL_BESTAVG", function() return info.GetWclLineShown("bestavg") end,
			function(value) info.SetWclLineShown("bestavg", value) end)
		AddCheckbox(column, "WILDINFO_WCL_SPECS", function() return info.GetWclLineShown("specs") end,
			function(value) info.SetWclLineShown("specs", value) end)
		AddCheckbox(column, "WILDINFO_WCL_BOSSES", function() return info.GetWclLineShown("bosses") end,
			function(value) info.SetWclLineShown("bosses", value) end)
		local rightHeight = -column.y + 12
		column.parent:SetHeight(rightHeight)

		local topHeight = math.max(leftHeight, rightHeight)
		local gearCard = NewCard(content, 0, -topHeight - GAP, contentWidth, 120, "WILDINFO_GEARSCORE_TAB")
		local gs = ns.WildInfoGearScore
		if gs and gs.BuildOptionsPanel then
			local gearTop = -gearCard.y
			local function ResizeGear(h)
				h = tonumber(h) or 1
				local cardHeight = gearTop + h + 14
				gearCard.parent:SetHeight(cardHeight)
				content:SetHeight(math.max(height, topHeight + GAP + cardHeight + 4))
				scroll:UpdateScrollChildRect()
			end
			local panel = gs.BuildOptionsPanel(gearCard.parent, gearCard.width, ResizeGear)
			panel:SetPoint("TOPLEFT", gearCard.x, gearCard.y)
			ResizeGear(panel:GetHeight())
		else
			gearCard.parent:SetHeight(60)
			content:SetHeight(math.max(height, topHeight + GAP + 64))
			scroll:UpdateScrollChildRect()
		end
	end

	page = pages.lootrolls
	if page and ns.WildLootRolls then
		local rolls = ns.WildLootRolls
		column = NewCard(page, 0, 0, page:GetWidth(), height, "WILDLOOTROLLS_TAB")
		local note = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		note:SetPoint("TOPLEFT", column.x, column.y)
		note:SetWidth(column.width)
		note:SetJustifyH("LEFT")
		note:SetWordWrap(true)
		note:SetText(L.WILDLOOTROLLS_NOTE)
		column.y = column.y - note:GetStringHeight() - 12
		AddCheckbox(column, "WILDLOOTROLLS_ENABLED", rolls.IsEnabled, rolls.SetEnabled)
		AddCheckbox(column, "WILDLOOTROLLS_COUNTS", rolls.GetVoteCounts, rolls.SetVoteCounts)
		AddCheckbox(column, "WILDLOOTROLLS_EDIT_PREVIEWS", rolls.GetEditPreviews, rolls.SetEditPreviews)
		AddCheckbox(column, "WILDLOOTROLLS_RECEIVED_PREVIEW", rolls.GetReceivedPreview, rolls.SetReceivedPreview)
		AddCheckbox(column, "WILDLOOTROLLS_STACK", rolls.GetStackUpwards, rolls.SetStackUpwards)

		local place = AddButton(column.parent, "WILDLOOTROLLS_PLACE", rolls.TogglePlacement, 210)
		place:SetPoint("TOPLEFT", column.x, column.y - 4)
		column.y = column.y - 34

		local function AddButtonRow(leftName, leftAction, rightName, rightAction)
			local left = AddButton(column.parent, leftName, leftAction, 100)
			left:SetPoint("TOPLEFT", column.x, column.y - 4)
			local right = AddButton(column.parent, rightName, rightAction, 100)
			right:SetPoint("LEFT", left, "RIGHT", 8, 0)
			column.y = column.y - 30
		end
		AddButtonRow("WILDLOOTROLLS_SMALLER", function() rolls.AdjustScale(-0.1) end,
			"WILDLOOTROLLS_LARGER", function() rolls.AdjustScale(0.1) end)
		AddButtonRow("WILDLOOTROLLS_SPACING_LESS", function() rolls.AdjustSpacing(-5) end,
			"WILDLOOTROLLS_SPACING_MORE", function() rolls.AdjustSpacing(5) end)
		AddButtonRow("WILDLOOTROLLS_PREVIEW_LESS", function() rolls.AdjustPreviewCount(-1) end,
			"WILDLOOTROLLS_PREVIEW_MORE", function() rolls.AdjustPreviewCount(1) end)
	end

	page = pages.target
	if page and ns.WildTarget then
		local target = ns.WildTarget
		column = NewCard(page, 0, 0, page:GetWidth(), height, "WILDTARGET_TAB")
		local note = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		note:SetPoint("TOPLEFT", column.x, column.y)
		note:SetWidth(column.width)
		note:SetJustifyH("LEFT")
		note:SetWordWrap(true)
		note:SetText(L.WILDTARGET_NOTE)
		column.y = column.y - note:GetStringHeight() - 12
		AddCheckbox(column, "WILDTARGET_LOCKED", function() return target.DB().locked end, function(on)
			target.DB().locked = on and true or false
		end)
		local reset = AddButton(column.parent, "WILDTARGET_RESET", function()
			target.DB().pos = nil
			if target.UI then target.UI.ResetPosition() end
		end, 200)
		reset:SetPoint("TOPLEFT", column.x, column.y - 4)
		column.y = column.y - 34
		local test = AddButton(column.parent, "WILDTARGET_TEST", function()
			target.StartTest()
		end, 130)
		test:SetPoint("TOPLEFT", column.x, column.y - 4)
		local dead = AddButton(column.parent, "WILDTARGET_TEST_DEAD", function()
			target.TestToggleDead()
		end, 160)
		dead:SetPoint("LEFT", test, "RIGHT", 8, 0)
		local stop = AddButton(column.parent, "WILDTARGET_TEST_OFF", function()
			target.StopTest()
		end, 110)
		stop:SetPoint("LEFT", dead, "RIGHT", 8, 0)
		column.y = column.y - 34
		local commands = column.parent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		commands:SetPoint("TOPLEFT", column.x, column.y)
		commands:SetWidth(column.width)
		commands:SetJustifyH("LEFT")
		commands:SetWordWrap(true)
		Caption(commands, "WILDTARGET_COMMANDS")
	end

	-- Page de la minimap : à gauche les icônes des filons et des plantes ; à droite l'alternance des
	-- deux pistages, pour qui a les deux métiers. Rien n'y explique les couleurs des anneaux : une
	-- légende y était, que le joueur a fait retirer.
	local half = (page:GetWidth() - GAP) / 2
	page = pages.nodes
	if page then
		column = NewCard(page, 0, 0, half, NODES_HEIGHT, "HEADER_NODES")
		local controls = {
			AddOption(column, "NODE_HERBS", "nodeHerbs"),
			AddOption(column, "NODE_ORE", "nodeOre"),
			AddSlider(column, "NODE_SIZE", "nodeSize"),
		}
		-- Works independently of the custom pin scan: this is a short pulse when
		-- the soft-target tracker recognizes a new world object.
		AddOption(column, "MINIMAP_PING", "minimapPing")
		AddSlider(column, "MINIMAP_PING_VISUAL_SCALE", "minimapPingVisualScale", "FORMAT_PERCENT")
		AddOption(column, "MINIMAP_PING_SOUND", "minimapPingSound")
		AddSlider(column, "MINIMAP_PING_VOLUME", "minimapPingVolume", "FORMAT_PERCENT")
		-- sur un client qui ne sait pas lire les points de la minimap : pourquoi tout est grisé
		local reason = column.parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		reason:SetPoint("TOPLEFT", column.x, column.y - 4)
		reason:SetWidth(column.width)
		reason:SetJustifyH("LEFT")
		reason:SetTextColor(1, 0.5, 0.25)

		column = NewCard(page, half + GAP, 0, half, NODES_HEIGHT, "HEADER_SWITCH")
		controls[#controls + 1] = AddOption(column, "NODE_SWITCH", "nodeSwitch")
		controls[#controls + 1] = AddSlider(column, "NODE_SWITCH_YARDS", "nodeSwitchYards", "FORMAT_RANGE")
		refreshers[#refreshers + 1] = function()
			local failure = ns.NodesFailure()
			for _, control in ipairs(controls) do control:SetAvailable(not failure) end
			reason:SetText(failure and L.MSG_NODES_UNAVAILABLE:format(failure) or "")
		end
	end

	-- Page des réglages : quatre panneaux, qui valent pour tous les objets
	page = pages.settings
	local upper = 214
	column = NewCard(page, 0, 0, half, upper, "HEADER_DETECTION")
	AddSlider(column, "RANGE", "range", "FORMAT_RANGE", false, 170)
	AddChoice(column, "DIRECTION", ARC_CHOICES, Getter("arc"), Setter("arc"), 3)
	AddOption(column, "EXCLUSIVE", "exclusive")
	local stopListening = AddKeybind(column, "KEY")
	AddIgnore(column)

	column = NewCard(page, half + GAP, 0, half, upper, "HEADER_GENERAL")
	AddOption(column, "ENABLE", "enabled")
	AddCheckbox(column, "MINIMAP", function() return not ns.db.minimap.hide end, ns.ShowMinimapButton)
	AddOption(column, "DEBUG", "debug")
		AddOption(column, "AUTO_PUSH_SPELLS", "autoPushSpells")
	-- chaque langue se présente sous le nom qu'elle se donne, pour rester reconnaissable depuis
	-- n'importe quelle autre
	local languages, codes = { { "auto", "LANGUAGE_AUTO" } }, {}
	for code in pairs(ns.LOCALES) do codes[#codes + 1] = code end
	table.sort(codes)
	for _, code in ipairs(codes) do languages[#languages + 1] = { code, nil, ns.LOCALES[code].LANGUAGE_NAME } end
	AddChoice(column, "LANGUAGE", languages, Getter("language"), Setter("language"), 3)

	column = NewCard(page, 0, -upper - GAP, half, 190, "HEADER_HIDE")
	AddOption(column, "HIDE_COMBAT", "hideInCombat")
	AddOption(column, "HIDE_INSTANCE", "hideInInstance")
	AddOption(column, "HIDE_LOCKED", "hideLocked")
		AddOption(column, "HIDE_UNTRAINED", "hideUntrained")

	-- The WildMaps lens is retired, but TargetTracking.lua still loads and owns these two
	-- Blizzard minimap tracking filters, so the options stay here on the Settings page.
	if ns.WildMapsTracking then
		column = NewCard(page, 0, -upper - GAP - 190 - GAP, half, height - upper - GAP - 190 - GAP, "HEADER_MINIMAP_TRACKING")
		AddCheckbox(column, "WILDMAPS_TRACK_TARGET", function() return ns.WildMapsTracking:IsEnabled("Target") end, function(on)
			ns.WildMapsTracking:SetEnabled("Target", on)
		end)
		AddCheckbox(column, "WILDMAPS_TRACK_FOCUS", function() return ns.WildMapsTracking:IsEnabled("Focus") end, function(on)
			ns.WildMapsTracking:SetEnabled("Focus", on)
		end)
	end

	column = NewCard(page, half + GAP, -upper - GAP, half, height - upper - GAP, "HEADER_SILHOUETTE")
	local zoneScale = AddSlider(column, "ZONE_SIZE", "bodyScale", "FORMAT_PERCENT")
	local zoneShift = AddSlider(column, "ZONE_HEIGHT", "bodyShift", "FORMAT_PERCENT")
	local zoneShown = AddCheckbox(column, "ZONE_SHOW", ns.IsZoneShown, ns.ShowZone)
	refreshers[#refreshers + 1] = function()
		-- sur un client qui ne sait pas découper, il n'y a rien à régler
		local available = not ns.SilhouetteFailure()
		zoneScale:SetAvailable(available)
		zoneShift:SetAvailable(available)
		zoneShown:SetAvailable(available)
	end

	for name, shown in pairs(pages) do shown:SetShown(name == openPage) end

	-- Au pied de la fenêtre : l'aperçu, la remise à zéro, et entre eux la version
	local preview = AddButton(frame, "PREVIEW", function()
		if not ns.TogglePreview then return end
		previewStarted = ns.TogglePreview()
		-- l'aperçu s'ouvre sur la catégorie dont la page est en train de régler l'apparence
		local category = ScopeCategory()
		if previewStarted and category and ns.ShowPreviewCategory then ns.ShowPreviewCategory(category) end
	end)
	preview:SetPoint("BOTTOMLEFT", EDGE, 12)

	local confirmLeft -- secondes qui restent pour confirmer la remise à zéro, nil hors confirmation
	local reset = AddButton(frame, "DEFAULTS", function()
		if confirmLeft then
			confirmLeft = nil
			ns.ResetOptions()
		else
			confirmLeft = CONFIRM_TIME
		end
	end)
	reset:SetPoint("BOTTOMRIGHT", -EDGE, 12)

	local version = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	version:SetPoint("BOTTOM", 0, 17)
	local function Sign()
		version:SetText(L.FOOTER:format(C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or ""))
	end
	captions[#captions + 1] = Sign
	Sign()

	-- Recherche de réglage : une boîte au pied de la fenêtre, à gauche de la version, et la liste
	-- de ses résultats au-dessus d'elle. Un résultat ouvre sa page et montre le réglage 2 secondes.
	local boxBack = Skin.Card(frame, 158, 22)
	-- en haut de la fenetre, a droite du titre : au pied, la boite couvrait le bouton d'apercu
	boxBack:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -(EDGE + TAB_RAIL_WIDTH), -34)
	boxBack:SetFrameLevel(frame:GetFrameLevel() + 2)
	local box = CreateFrame("EditBox", nil, boxBack)
	box:SetSize(146, 18)
	box:SetPoint("LEFT", 6, 0)
	box:SetAutoFocus(false)
	box:SetFontObject(ChatFontNormal)
	box:SetTextInsets(0, 0, 0, 0)
	box:SetMaxLetters(40)
	box:SetTextColor(1, 1, 1)
	local hint = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	hint:SetPoint("LEFT", 0, 0)
	local function HintText() hint:SetText(L.SEARCH) end
	captions[#captions + 1] = HintText
	HintText()
	SetTooltip(boxBack, "SEARCH")

	local found = Skin.Card(frame, 320, 8 * 18 + 12)
	found:SetPoint("TOPRIGHT", boxBack, "BOTTOMRIGHT", 0, -6)
	found:SetFrameStrata("DIALOG")
	found:Hide()

	local function HideResults()
		found:Hide()
	end
	hideSearchResults = HideResults

	local flash, flashUntil
	local resultRows, matches = {}, {}

	-- Ouvre la page du réglage trouvé et le montre 2 secondes
	local function Jump(entry)
		HideResults()
		box:SetText("")
		Open(entry.page, entry.scope)
		if flash then flash:Hide() end
		flash = frame:CreateTexture(nil, "OVERLAY")
		flash:SetTexture("Interface\\Buttons\\CheckButtonHilight")
		flash:SetBlendMode("ADD")
		flash:SetVertexColor(1, 0.82, 0)
		flash:SetAllPoints(entry.control)
		flash:Show()
		flashUntil = GetTime() + 2
	end

	for index = 1, 8 do
		local row = CreateFrame("Button", nil, found)
		row:SetPoint("TOPLEFT", 6, -6 - (index - 1) * 18)
		row:SetSize(308, 18)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		local label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		label:SetPoint("LEFT", 0, 0)
		label:SetPoint("RIGHT", 0, 0)
		label:SetJustifyH("LEFT")
		label:SetWordWrap(false)
		row.label = label
		row:SetScript("OnClick", function(self)
			if not self.entry then return end
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
			Jump(self.entry)
		end)
		resultRows[index] = row
	end

	local function UpdateHint()
		local focused = box.HasFocus and box:HasFocus()
		if (box:GetText() or "") == "" and not focused then hint:Show() else hint:Hide() end
	end
	UpdateHint()

	-- Cherche le texte tapé dans le nom et l'infobulle de chaque contrôle indexé
	local function Search()
		local text = strlower((box:GetText() or ""):match("^%s*(.-)%s*$"))
		wipe(matches)
		if text == "" then
			UpdateHint()
			return HideResults()
		end
		for _, entry in ipairs(searchEntries) do
			local tipKey = entry.name .. "_TIP"
			local tip = L[tipKey]
			if tip == tipKey then tip = "" end
			if strfind(strlower(tostring(L[entry.name]) .. " " .. tostring(tip)), text, 1, true) then
				matches[#matches + 1] = entry
			end
		end
		local shown = math.min(#matches, #resultRows)
		for index, row in ipairs(resultRows) do
			if index <= shown then
				row.entry = matches[index]
				row.label:SetText(L[matches[index].name])
				row:SetShown(true)
			elseif #matches == 0 and index == 1 then
				row.entry = nil
				row.label:SetText("|cff808080" .. L.SEARCH_NONE .. "|r")
				row:SetShown(true)
				shown = 1
			else
				row.entry = nil
				row:SetShown(false)
			end
		end
		found:SetHeight(math.max(shown, 1) * 18 + 12)
		found:Show()
	end

	box:SetScript("OnTextChanged", function()
		UpdateHint()
		Search()
	end)
	box:SetScript("OnEditFocusGained", UpdateHint)
	box:SetScript("OnEditFocusLost", UpdateHint)
	box:SetScript("OnEscapePressed", function(self)
		self:SetText("")
		self:ClearFocus()
		HideResults()
	end)
	box:SetScript("OnEnterPressed", function(self)
		if #matches == 1 then Jump(matches[1]) else Search() end
		self:ClearFocus()
	end)
	box:SetScript("OnUpdate", function()
		if flashUntil and GetTime() > flashUntil then
			flashUntil = nil
			if flash then flash:Hide() end
		end
	end)

	frame:SetScript("OnShow", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPEN)
		RefreshMenu()
	end)
	frame:SetScript("OnHide", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_CLOSE)
		if hideSearchResults then hideSearchResults() end
		confirmLeft = nil
		if previewStarted and ns.ClosePreview then ns.ClosePreview() end
		previewStarted = false
		if ns.IsZoneShown() then ns.ShowZone(false) end
		stopListening()
	end)
	frame:SetScript("OnUpdate", function(_, elapsed)
		if blockClick > 0 then blockClick = blockClick - 1 end
		SetLabel(preview, ns.IsPreviewing() and L.PREVIEW_STOP or L.PREVIEW)
		if confirmLeft then
			confirmLeft = confirmLeft - elapsed
			if confirmLeft <= 0 then confirmLeft = nil end
		end
		SetLabel(reset, confirmLeft and L.CONFIRM or L.DEFAULTS)
	end)
	return frame
end

function ns.OpenModulePage(name)
	local frame = menu or CreateMenu()
	Open(name)
	if not frame:IsShown() then ns.ToggleMenu() end
	return frame:IsShown()
end

function ns.ToggleMenu()
	local frame = menu or CreateMenu()
	local screen_width, screen_height = UIParent:GetWidth(), UIParent:GetHeight()
	if screen_width and screen_height and screen_width > 0 and screen_height > 0 then
		local fit_scale = math.max(0.65, math.min(1, (screen_width - 24) / WIDTH, (screen_height - 24) / HEIGHT))
		frame:SetScale(fit_scale)
		if fit_scale < 1 then
			frame:ClearAllPoints()
			frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		end
	end
	frame:SetClampedToScreen(true)
	if not frame:IsShown() then
		blockClick = 4
		if keybindButton then keybindButton:EnableKeyboard(false) end
	end
	frame:SetShown(not frame:IsShown())
end

---------------------------------------------------------------------------
-- Bouton de la minimap
---------------------------------------------------------------------------

local function PlaceMinimapButton()
	local angle = math.rad(ns.db.minimap.angle)
	local radius = Minimap:GetWidth() / 2 + BUTTON_RADIUS
	minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

-- Pendant qu'on le fait glisser, le bouton suit le curseur autour de la minimap
local function DragMinimapButton()
	local centerX, centerY = Minimap:GetCenter()
	local cursorX, cursorY = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	ns.db.minimap.angle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)) % 360
	PlaceMinimapButton()
end

local function ShowMinimapTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip_SetTitle(GameTooltip, "WildSpark")
	GameTooltip_AddNormalLine(GameTooltip, ns.db.enabled and L.TIP_ENABLED or L.TIP_DISABLED)
	GameTooltip_AddInstructionLine(GameTooltip, L.TIP_LEFT_CLICK)
	GameTooltip_AddInstructionLine(GameTooltip, L.TIP_RIGHT_CLICK)
	GameTooltip_AddInstructionLine(GameTooltip, L.TIP_DRAG)
	GameTooltip:Show()
end

-- Mêmes textures et mêmes cotes que les boutons des autres addons, pour s'aligner sur eux
local function CreateMinimapButton()
	local button = CreateFrame("Button", "WildsparkMinimapButton", Minimap)
	minimapButton = button
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFixedFrameStrata(true)
	button:SetFrameLevel(8)
	button:SetFixedFrameLevel(true)
	button:RegisterForClicks("AnyUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local background = button:CreateTexture(nil, "BACKGROUND")
	background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	background:SetSize(20, 20)
	background:SetPoint("TOPLEFT", 7, -5)
	local icon = button:CreateTexture(nil, "ARTWORK")
	if icon:SetTexture(MEDIA .. "icon.tga") == false then icon:SetTexture(FALLBACK_ICON) end
	icon:SetSize(17, 17)
	icon:SetPoint("TOPLEFT", 7, -6)
	button.icon = icon
	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")

	button:SetScript("OnClick", function(self, mouseButton)
		if mouseButton == "RightButton" then
			ns.Toggle(not ns.db.enabled)
			if self:IsMouseOver() then ShowMinimapTooltip(self) end
		else
			ns.ToggleMenu()
		end
	end)
	button:SetScript("OnEnter", ShowMinimapTooltip)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button:SetScript("OnDragStart", function(self)
		GameTooltip:Hide()
		self:LockHighlight()
		self:SetScript("OnUpdate", DragMinimapButton)
	end)
	button:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
		self:UnlockHighlight()
	end)
	PlaceMinimapButton()
end

---------------------------------------------------------------------------
-- Entrée dans les options du jeu
---------------------------------------------------------------------------

-- Les joueurs cherchent les réglages d'un addon dans Options > AddOns : Wildspark y pose une page
-- qui mène à sa fenêtre. Le jeu la reparente quand il l'affiche.
local function RegisterOptionsPage()
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local page = CreateFrame("Frame", nil, UIParent)
	page:Hide()
	local title = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("WildSpark")
	local note = page:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	note:SetPoint("TOPLEFT", 16, -44)
	Caption(note, "OPTIONS_NOTE")
	local open = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
	open:SetSize(240, 22)
	open:SetPoint("TOPLEFT", 16, -72)
	Caption(open, "OPTIONS_OPEN")
	open:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
		-- la fenêtre d'options du jeu recouvrirait celle de Wildspark
		if SettingsPanel and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
		if not (menu and menu:IsShown()) then ns.ToggleMenu() end
	end)
	local openBuffs = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
	openBuffs:SetSize(240, 22)
	openBuffs:SetPoint("TOPLEFT", 16, -104)
	Caption(openBuffs, "OPTIONS_OPEN_BUFFS")
	openBuffs:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
		if SettingsPanel and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
		if _G.WildBuffs and _G.WildBuffs.OpenOptions then _G.WildBuffs.OpenOptions() end
	end)
	local openCamping = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
	openCamping:SetSize(240, 22)
	openCamping:SetPoint("TOPLEFT", 16, -136)
	Caption(openCamping, "OPTIONS_OPEN_CAMPING")
	openCamping:SetShown(ns.kit ~= nil)
	openCamping:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
		if SettingsPanel and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
		if ns.kit and ns.kit.OpenSettings then ns.kit:OpenSettings() end
	end)
	local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, page, "WildSpark")
	if ok and category then pcall(Settings.RegisterAddOnCategory, category) end
end

---------------------------------------------------------------------------
-- Liens avec Wildspark.lua et avec le jeu
---------------------------------------------------------------------------

-- Appelée par Wildspark.lua à chaque changement de réglage, d'où qu'il vienne
function ns.Refresh()
	if minimapButton then
		minimapButton:SetShown(not ns.db.minimap.hide)
		minimapButton.icon:SetDesaturated(not ns.db.enabled) -- gris quand Wildspark est désactivé
	end
	if menu and menu:IsShown() then RefreshMenu() end
end

-- Appelée par Wildspark.lua quand la langue change : repose les textes fixes de la fenêtre. Les
-- valeurs suivent avec le rafraîchissement qui accompagne tout changement de réglage.
function ns.Retext()
	for _, apply in ipairs(captions) do apply() end
end

-- Appelée par Preview.lua quand ses flèches changent de catégorie : si le menu en
-- personnalisait une, c'est désormais celle que montre l'aperçu
function ns.FollowPreview(category)
	if effectScope ~= "all" and effectScope ~= category then
		effectScope = category
		if menu and menu:IsShown() then RefreshMenu() end
	end
end

-- Affiche ou masque le bouton de la minimap (case du menu, /wildspark minimap)
function ns.ShowMinimapButton(shown)
	ns.db.minimap.hide = not shown
	ns.Refresh()
end

-- Appelée par Wildspark.lua une fois les réglages chargés
function ns.SetupInterface()
	CreateMinimapButton()
	RegisterOptionsPage()
	ns.Refresh()
end

-- Entrée de Wildspark dans le menu des addons de la minimap (déclarée dans le .toc)
function Wildspark_OnAddonCompartmentClick()
	ns.ToggleMenu()
end
