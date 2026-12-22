-- WildInfo buff and debuff casters.
-- Adapted from NewBuffWhoDis v1.0.0 by DairyManilow, with permission.
-- Original MIT license and copyright notice: CasterInfo-LICENSE.txt.
local _, addonNS = ...
local core = addonNS and addonNS.WildInfoCore
local API = {}
if addonNS then addonNS.WildInfoCasterInfo = API end
_G.WildInfoCasterInfo = API

local debugMode = false
local stats = { callbacks = 0, methods = 0, tooltip = 0, matched = 0, shown = 0, captured = 0, missing = 0, ambiguous = 0, getter = 0 }
local cache = {} -- auraInstanceID -> { spellID, name, class, guid }
local lastSpell
local hookInstalled = false
local hookedMethods = {}

local function Prefix()
	return (core and core.PREFIX) or "|cffffd100WildInfo:|r "
end

local function Say(message)
	print(Prefix() .. message)
end

local function Safe(value)
	if type(issecretvalue) == "function" then
		local ok, secret = pcall(issecretvalue, value)
		if not ok or secret then return false end
	end
	return true
end

local function Field(data, key)
	if not Safe(data) then return nil end
	local ok, value = pcall(function() return data[key] end)
	if ok and Safe(value) then return value end
end

local function Debug(message)
	if debugMode then Say(message) end
end

local function DB()
	if core and core.db then return core.db end
	local db = rawget(_G, "WildInfoCharDB")
	if type(db) == "table" then return db end
end

local function Enabled()
	local db = DB()
	if type(db) ~= "table" or db.enabled == false then return false end
	if core and core.dataReleased then return false end
	return db.buffCasters ~= false
end

local function DebuffsShown()
	local db = DB()
	return db == nil or db.buffCastersDebuffs ~= false
end

local function OthersShown()
	local db = DB()
	return db ~= nil and db.buffCastersOthers == true
end

local function NameWithRealm(name, realm)
	if not Safe(name) or type(name) ~= "string" or name == "" then return nil end
	if Safe(realm) and type(realm) == "string" and realm ~= "" then return name .. "-" .. realm end
	return name
end

local function CasterFromToken(token)
	if not Safe(token) or type(token) ~= "string" or token == "" then return nil end
	if type(UnitExists) == "function" then
		local ok, exists = pcall(UnitExists, token)
		if not ok or not Safe(exists) or not exists then return nil end
	end
	local ok, name, realm = pcall(UnitName, token)
	if not ok then return nil end
	local fullName = NameWithRealm(name, realm)
	if not fullName then return nil end
	local class
	if type(UnitClass) == "function" then
		local success, _, classToken = pcall(UnitClass, token)
		if success and Safe(classToken) and type(classToken) == "string" then class = classToken end
	end
	return { name = fullName, class = class }
end

local function UnitHasGUID(token, guid)
	if type(UnitGUID) ~= "function" then return false end
	local ok, value = pcall(UnitGUID, token)
	return ok and Safe(value) and value == guid
end

local function CasterFromGUID(guid)
	if not Safe(guid) or type(guid) ~= "string" or guid == "" then return nil end
	if type(GetPlayerInfoByGUID) == "function" then
		local ok, _, classToken, _, _, _, name, realm = pcall(GetPlayerInfoByGUID, guid)
		if ok then
			local fullName = NameWithRealm(name, realm)
			if fullName then
				local class
				if Safe(classToken) and type(classToken) == "string" then class = classToken end
				return { name = fullName, class = class }
			end
		end
	end
	local tokens = { "player", "pet", "target", "focus", "mouseover" }
	for i = 1, 4 do tokens[#tokens + 1] = "party" .. i end
	for i = 1, 40 do tokens[#tokens + 1] = "raid" .. i end
	for _, token in ipairs(tokens) do
		if UnitHasGUID(token, guid) then
			local ok, name, realm = pcall(UnitName, token)
			if ok then
				local fullName = NameWithRealm(name, realm)
				if fullName then
					local class
					local success, _, classToken = pcall(UnitClass, token)
					if success and Safe(classToken) and type(classToken) == "string" then class = classToken end
					return { name = fullName, class = class }
				end
			end
		end
	end
end

local function CasterFromAura(aura, unit)
	if not aura then return nil end
	local person = CasterFromToken(Field(aura, "sourceUnit"))
	if person then return person end
	local instance = Field(aura, "auraInstanceID")
	local api = C_UnitAuras
	if type(instance) ~= "number" or not Safe(unit) or type(unit) ~= "string" or unit == "" then return nil end
	if not api or type(api.GetAuraCasterGUID) ~= "function" then return nil end
	local ok, guid = pcall(api.GetAuraCasterGUID, unit, instance)
	if ok and Safe(guid) and type(guid) == "string" and guid ~= "" then
		return CasterFromGUID(guid), guid
	end
end

local function Capture(aura, unit)
	local instance = Field(aura, "auraInstanceID")
	local spell = Field(aura, "spellId")
	if type(instance) ~= "number" or type(spell) ~= "number" then return nil end
	local old = cache[instance]
	local person, guid = CasterFromAura(aura, unit)
	if person then
		if not old or old.spellID ~= spell or old.name ~= person.name then
			stats.captured = stats.captured + 1
			Debug("Captured " .. person.name .. " for spell " .. spell)
		end
		cache[instance] = {
			spellID = spell,
			name = person.name,
			class = person.class,
			guid = guid or (old and old.spellID == spell and old.guid) or nil,
		}
		return cache[instance]
	end
	if old and old.spellID ~= spell then old = nil end
	if guid then
		if not old then
			old = { spellID = spell, guid = guid }
			cache[instance] = old
		elseif not old.guid then
			old.guid = guid
		end
	end
	if old then
		if not old.name and old.guid then
			local found = CasterFromGUID(old.guid)
			if found then
				old.name, old.class = found.name, found.class
				stats.captured = stats.captured + 1
				Debug("Captured " .. found.name .. " for spell " .. spell)
			end
		end
		if old.name then return old end
	end
end

local function AuraByIndex(index, filter)
	if not C_UnitAuras or type(C_UnitAuras.GetAuraDataByIndex) ~= "function" then return nil end
	local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, filter)
	if ok and Safe(aura) then return aura end
end

local function Scan()
	local active = {}
	for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
		for index = 1, 255 do
			local aura = AuraByIndex(index, filter)
			if not aura then break end
			local instance = Field(aura, "auraInstanceID")
			local spell = Field(aura, "spellId")
			if type(instance) == "number" and type(spell) == "number" then
				active[instance] = spell
				Capture(aura, "player")
			end
		end
	end
	for instance, entry in pairs(cache) do
		if active[instance] ~= entry.spellID then cache[instance] = nil end
	end
end

local function MatchingSpell(spell)
	local found
	for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
		for index = 1, 255 do
			local aura = AuraByIndex(index, filter)
			if not aura then break end
			if Field(aura, "spellId") == spell then
				if found then return nil, "ambiguous" end
				found = aura
			end
		end
	end
	return found, found and "found" or "missing"
end

local function MatchingName(name)
	if type(name) ~= "string" or name == "" then return nil end
	local found
	for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
		for index = 1, 255 do
			local aura = AuraByIndex(index, filter)
			if not aura then break end
			if Field(aura, "name") == name then
				if found then return nil, "ambiguous" end
				found = aura
			end
		end
	end
	return found, found and "found" or "missing"
end

local function FirstTooltipLine(tooltip)
	if not tooltip or type(tooltip.GetName) ~= "function" then return nil end
	local ok, name = pcall(tooltip.GetName, tooltip)
	if not ok or type(name) ~= "string" then return nil end
	local line = _G[name .. "TextLeft1"]
	if not line or type(line.GetText) ~= "function" then return nil end
	local textOK, text = pcall(line.GetText, line)
	if textOK and Safe(text) and type(text) == "string" and text ~= "" then return text end
end

local function HasTooltipLine(tooltip, wanted)
	if not tooltip or type(tooltip.GetName) ~= "function" or type(tooltip.NumLines) ~= "function" then return false end
	local ok, count = pcall(tooltip.NumLines, tooltip)
	if not ok or type(count) ~= "number" then return false end
	local nameOK, name = pcall(tooltip.GetName, tooltip)
	if not nameOK or type(name) ~= "string" then return false end
	for i = 1, count do
		for _, side in ipairs({ "TextLeft", "TextRight" }) do
			local line = _G[name .. side .. i]
			if line and type(line.GetText) == "function" then
				local textOK, text = pcall(line.GetText, line)
				if textOK and Safe(text) and text == wanted then return true end
			end
		end
	end
	return false
end

local function ShowCaster(tooltip, person)
	if not tooltip or not person or type(person.name) ~= "string" or person.name == "" then return end
	local line = "Cast by: " .. person.name
	if HasTooltipLine(tooltip, line) then return end
	local color = RAID_CLASS_COLORS and person.class and RAID_CLASS_COLORS[person.class]
	local ok = pcall(tooltip.AddLine, tooltip, line,
		color and color.r or 0.35, color and color.g or 0.95, color and color.b or 0.45)
	if not ok then return end
	stats.shown = stats.shown + 1
	if tooltip.Show then pcall(tooltip.Show, tooltip) end
end

local function CallAuraGetter(api, getterName, unit, second, third)
	if not api or type(getterName) ~= "string" then return nil end
	if not Safe(unit) or type(unit) ~= "string" or unit == "" then return nil end
	if second == nil or not Safe(second) then return nil end
	if third ~= nil and not Safe(third) then third = nil end
	local fn, byID
	if getterName == "SetUnitAura" or getterName == "GetUnitAura" then
		fn = api.GetAuraDataByIndex
	elseif getterName == "SetUnitBuff" or getterName == "GetUnitBuff" then
		fn = api.GetBuffDataByIndex or api.GetAuraDataByIndex
	elseif getterName == "SetUnitDebuff" or getterName == "GetUnitDebuff" then
		fn = api.GetDebuffDataByIndex or api.GetAuraDataByIndex
	elseif getterName == "SetUnitAuraByAuraInstanceID" or getterName == "GetUnitAuraByAuraInstanceID"
		or getterName == "SetUnitBuffByAuraInstanceID" or getterName == "GetUnitBuffByAuraInstanceID"
		or getterName == "SetUnitDebuffByAuraInstanceID" or getterName == "GetUnitDebuffByAuraInstanceID" then
		fn = api.GetAuraDataByAuraInstanceID
		byID = true
	else
		return nil
	end
	if type(fn) ~= "function" then return nil end
	local ok, aura
	if byID then
		if type(second) ~= "number" then return nil end
		ok, aura = pcall(fn, unit, second)
	else
		if type(second) ~= "number" then return nil end
		ok, aura = pcall(fn, unit, second, third)
	end
	if ok and Safe(aura) and type(aura) == "table" then return aura end
end

local function AuraFromTooltipInfo(tooltip)
	if not tooltip or type(tooltip.GetPrimaryTooltipInfo) ~= "function" then return nil end
	local ok, info = pcall(tooltip.GetPrimaryTooltipInfo, tooltip)
	if not ok or not Safe(info) or type(info) ~= "table" then return nil end
	local getterName = Field(info, "getterName")
	if type(getterName) ~= "string" then return nil end
	local args = Field(info, "getterArgs")
	if type(args) ~= "table" then return nil end
	local unit = Field(args, 1)
	local second = Field(args, 2)
	local third = Field(args, 3)
	if not Safe(unit) or type(unit) ~= "string" or unit == "" then return nil end
	local aura = CallAuraGetter(C_UnitAuras, getterName, unit, second, third)
	if aura then return aura, unit end
	return nil, unit
end

local function IsPlayerUnit(unit)
	if not Safe(unit) or type(unit) ~= "string" or unit == "" then return false end
	if unit == "player" then return true end
	if type(UnitIsUnit) == "function" then
		local ok, same = pcall(UnitIsUnit, unit, "player")
		return ok and Safe(same) and same == true
	end
	return false
end

local function HandleAura(tooltip, aura, unit)
	if not aura then return end
	if not Safe(unit) or type(unit) ~= "string" or unit == "" then unit = "player" end
	if not IsPlayerUnit(unit) and not OthersShown() then return end
	if Field(aura, "isHarmful") == true and not DebuffsShown() then return end
	local spell = Field(aura, "spellId")
	if type(spell) ~= "number" then return end
	lastSpell = spell
	stats.matched = stats.matched + 1
	local instance = Field(aura, "auraInstanceID")
	local person = Capture(aura, unit)
	if not person and type(instance) == "number" then
		local prior = cache[instance]
		if prior and prior.spellID == spell then person = prior end
	end
	if person and person.spellID == spell and type(person.name) == "string" and person.name ~= "" then
		ShowCaster(tooltip, person)
	else
		stats.missing = stats.missing + 1
		Debug("Spell " .. spell .. ": caster is not available or cached")
	end
end

local function ProcessAuraTooltip(tooltip, data)
	stats.callbacks = stats.callbacks + 1
	if not Enabled() then return end
	if tooltip ~= GameTooltip or not Safe(data) then return end
	local aura, unit = AuraFromTooltipInfo(tooltip)
	stats.tooltip = stats.tooltip + 1
	if aura then
		stats.getter = stats.getter + 1
		HandleAura(tooltip, aura, unit)
		return
	end
	local spell = Field(data, "id")
	if type(spell) ~= "number" then spell = Field(data, "spellID") end
	if type(spell) ~= "number" then spell = Field(data, "spellId") end
	local matchedAura, reason
	if type(spell) == "number" then
		lastSpell = spell
		matchedAura, reason = MatchingSpell(spell)
	end
	if not matchedAura then
		local line = FirstTooltipLine(tooltip)
		if line then matchedAura, reason = MatchingName(line) end
	end
	if not matchedAura then
		if reason == "ambiguous" then stats.ambiguous = stats.ambiguous + 1 end
		return
	end
	HandleAura(tooltip, matchedAura, "player")
end

local function InstallTooltipHook()
	if hookInstalled then return true end
	local processor = TooltipDataProcessor
	local auraType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.UnitAura
	if not processor or type(processor.AddTooltipPostCall) ~= "function" or auraType == nil then return false end
	local ok = pcall(processor.AddTooltipPostCall, auraType, ProcessAuraTooltip)
	hookInstalled = ok
	return hookInstalled
end

local function ProcessAuraMethod(method, tooltip, unit, index, filter)
	stats.methods = stats.methods + 1
	if not Enabled() then return end
	if tooltip ~= GameTooltip then return end
	local aura = CallAuraGetter(C_UnitAuras, method, unit, index, filter)
	if not aura then return end
	stats.getter = stats.getter + 1
	HandleAura(tooltip, aura, unit)
end

local function InstallAuraMethodHooks()
	if not GameTooltip or type(hooksecurefunc) ~= "function" then return end
	for _, method in ipairs({ "SetUnitAura", "SetUnitBuff", "SetUnitDebuff", "SetUnitAuraByAuraInstanceID", "SetUnitBuffByAuraInstanceID", "SetUnitDebuffByAuraInstanceID" }) do
		if not hookedMethods[method] and type(GameTooltip[method]) == "function" then
			local currentMethod = method
			local ok = pcall(hooksecurefunc, GameTooltip, method, function(tooltip, unit, index, filter)
				ProcessAuraMethod(currentMethod, tooltip, unit, index, filter)
			end)
			if ok then hookedMethods[method] = true end
		end
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("UNIT_AURA")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, unit)
	InstallTooltipHook()
	InstallAuraMethodHooks()
	if not Enabled() then return end
	if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LOGIN" then
		cache = {}
		Scan()
	elseif event == "UNIT_AURA" and Safe(unit) and unit == "player" then
		Scan()
	end
end)
InstallTooltipHook()
InstallAuraMethodHooks()

function API.Refresh()
	if not Enabled() then
		cache = {}
		return
	end
	Scan()
end

function API.Command(input)
	input = (input or ""):lower():match("^%s*(.-)%s*$")
	if input == "debug" then
		debugMode = not debugMode
		Say("Caster diagnostics " .. (debugMode and "ON" or "OFF"))
	elseif input == "status" then
		local count = 0
		for _ in pairs(cache) do count = count + 1 end
		local methodCount = 0
		for _ in pairs(hookedMethods) do methodCount = methodCount + 1 end
		Say(("Caster details | enabled=%s hook=%s methodHooks=%d methodCalls=%d callbacks=%d getters=%d tooltips=%d matched=%d shown=%d captured=%d cached=%d missing=%d ambiguous=%d")
			:format(Enabled() and "on" or "off", hookInstalled and "ready" or "waiting", methodCount, stats.methods,
				stats.callbacks, stats.getter, stats.tooltip, stats.matched, stats.shown, stats.captured,
				count, stats.missing, stats.ambiguous))
	elseif input == "scan" then
		Scan()
		Say("Scanned active buffs and debuffs.")
	elseif input == "last" then
		Say("Last tooltip spell ID: " .. tostring(lastSpell))
	else
		Say("Commands: /wildinfo caster status | debug | scan | last")
	end
end

SLASH_WILDINFO1 = "/wildinfo"
SlashCmdList["WILDINFO"] = function(message)
	local command, argument = tostring(message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
	if command == "caster" or command == "casters" then
		API.Command(argument)
	else
		Say("Commands: /wildinfo caster status | debug | scan | last")
	end
end
