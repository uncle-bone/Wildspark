-- WildInfo buff and debuff casters.
-- Adapted from NewBuffWhoDis v1.0.38 by DairyManilow, with permission.
-- Original MIT license and copyright notice: CasterInfo-LICENSE.txt.
--
-- WoW Forever 1.60.1 can draw the caster line itself for every unit aura
-- tooltip when the CVar tooltipShowAuraCasterNames is 1. The engine line also
-- reaches forbidden AuraContainer tooltips (AuraButtonTooltip), which addon
-- code cannot change; EllesmereUI and other Aura Container UI mods use them.
-- This module turns that setting on while the caster option is on, and keeps
-- its own "Cast by:" line as the fallback for tooltips without the engine line.
local ADDON_NAME, addonNS = ...
local core = addonNS and addonNS.WildInfoCore
local API = {}
if addonNS then addonNS.WildInfoCasterInfo = API end
_G.WildInfoCasterInfo = API

local NATIVE_CVAR = "tooltipShowAuraCasterNames"
local NATIVE_LINE_TYPE = 51 -- Enum.TooltipDataLineType.AuraCaster (12.1.5+)

local function Index(t, k) return t[k] end
local AURA_FILTERS = { "HELPFUL", "HARMFUL" }
local TOOLTIP_SIDES = { "TextLeft", "TextRight" }
local CASTER_TOKENS = { "player", "pet", "target", "focus", "mouseover" }
for i = 1, 4 do CASTER_TOKENS[#CASTER_TOKENS + 1] = "party" .. i end
for i = 1, 40 do CASTER_TOKENS[#CASTER_TOKENS + 1] = "raid" .. i end
for i = 1, 8 do CASTER_TOKENS[#CASTER_TOKENS + 1] = "boss" .. i end
for i = 1, 5 do CASTER_TOKENS[#CASTER_TOKENS + 1] = "arena" .. i end

local debugMode = false
local stats = { callbacks = 0, methods = 0, tooltip = 0, matched = 0, shown = 0, captured = 0, missing = 0, ambiguous = 0, getter = 0, native = 0, nonGame = 0, addFailed = 0, unresolved = 0, deltas = 0 }
local cache = {} -- auraInstanceID -> { spellID, name, class, guid, unit }
local guidNames = {} -- guid -> { name, class }
local waiting, retryScheduled = {}, false
local displayed = setmetatable({}, { __mode = "k" }) -- tooltip -> caster key shown on it
local hookedTooltips = setmetatable({}, { __mode = "k" })
local lastSpell, lastTooltip
local hookInstalled = false
local hookedMethods = {}
local elvHooksInstalled = setmetatable({}, { __mode = "k" })
local nativeSaved -- CVar value before this module set it in this session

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
	if type(value) == "table" and type(issecrettable) == "function" then
		local ok, secret = pcall(issecrettable, value)
		if not ok or secret then return false end
	end
	return true
end

local function Field(data, key)
	if data == nil or not Safe(data) then return nil end
	local ok, value = pcall(Index, data, key)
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

local function NativeWanted()
	local db = DB()
	return db == nil or db.buffCastersNative ~= false
end

-- Aura reads are restricted in combat and while the game keeps aura data
-- secret. Do not clear the cache from a scan or retry that cannot read it.
local function Restricted()
	if type(InCombatLockdown) == "function" and InCombatLockdown() then return true end
	local secrets = rawget(_G, "C_Secrets")
	local fn = secrets and secrets.ShouldAurasBeSecret
	if type(fn) == "function" then
		local ok, value = pcall(fn)
		if not ok or not Safe(value) or value == true then return true end
	end
	return false
end

-------------------------------------------------------------------------------
-- Game CVar helpers
-------------------------------------------------------------------------------

local function GetCVarValue(name)
	local fn = (C_CVar and C_CVar.GetCVar) or GetCVar
	if type(fn) ~= "function" then return nil end
	local ok, value = pcall(fn, name)
	if ok and Safe(value) then return value end
end

local function SetCVarValue(name, value)
	if GetCVarValue(name) == nil then return false end
	local wanted = tostring(value)
	local fn = (C_CVar and C_CVar.SetCVar) or SetCVar
	if type(fn) ~= "function" then return false end
	local ok, result = pcall(fn, name, wanted)
	if not ok or result == false then return false end
	return GetCVarValue(name) == wanted
end

local function NativeActive()
	return GetCVarValue(NATIVE_CVAR) == "1"
end

-- The CVar is session-only on Forever and can be reset when the engine settles
-- its settings after login, so this runs again on every login and zone-in.
local function ApplyNative()
	local current = GetCVarValue(NATIVE_CVAR)
	if current == nil then return end -- this client has no engine caster line
	if Enabled() and NativeWanted() then
		if current ~= "1" then
			if nativeSaved == nil then nativeSaved = current end
			local ok = SetCVarValue(NATIVE_CVAR, "1")
			stats.cvar = ok and 1 or 0
			if ok then Debug("Enabled the game aura caster line (" .. NATIVE_CVAR .. "=1)") end
		end
	elseif nativeSaved ~= nil then
		if current ~= nativeSaved then SetCVarValue(NATIVE_CVAR, nativeSaved) end
		nativeSaved = nil
	end
end

-------------------------------------------------------------------------------
-- Names
-------------------------------------------------------------------------------

local function NonEmpty(value)
	if not Safe(value) or type(value) ~= "string" or value == "" then return nil end
	return value
end

local function RegionalNames()
	if type(RegionalUniqueNamesEnabled) ~= "function" then return false end
	local ok, value = pcall(RegionalUniqueNamesEnabled)
	return ok and Safe(value) and value == true
end

local function SurnameSeparator()
	local consts = rawget(_G, "Constants")
	local group = consts and consts.CharacterNameSeparatorConsts
	local separator = group and Field(group, "CHARACTERNAME_SURNAME_SEPARATOR")
	if type(separator) == "string" and separator ~= "" then return separator end
	return " "
end

local function WithoutRealm(name)
	name = NonEmpty(name)
	if not name then return nil end
	return NonEmpty((name:gsub("%-.*$", "")))
end

-- Forever names are regionally unique and have a surname: UnitName returns the
-- first name and the surname apart ("Ana", "Vel" for "Ana Vel"). Other clients
-- return the name and the realm apart; the realm is not shown in caster lines.
local function JoinedName(first, second)
	first = NonEmpty(first)
	if not first then return nil end
	if not RegionalNames() then
		return WithoutRealm(first) or first
	end
	first = WithoutRealm(first) or first
	local surname = NonEmpty(second)
	if surname then
		local separator = SurnameSeparator()
		local tail = separator .. surname
		if #first >= #tail and first:sub(-#tail) == tail then return first end
		if not first:find(separator, 1, true) then return first .. separator .. surname end
	end
	return first
end

local function TokenName(token)
	local fn = type(UnitNameUnmodified) == "function" and UnitNameUnmodified or UnitName
	if type(fn) == "function" then
		local ok, first, second = pcall(fn, token)
		if ok then
			local full = JoinedName(first, second)
			if full then return full end
		end
	end
	if fn ~= UnitName and type(UnitName) == "function" then
		local ok, first, second = pcall(UnitName, token)
		if ok then return JoinedName(first, second) end
	end
end

local function UnitClassToken(token)
	if type(UnitClass) ~= "function" then return nil end
	local ok, _, classToken = pcall(UnitClass, token)
	if ok and Safe(classToken) and type(classToken) == "string" and classToken ~= "" then
		return classToken
	end
end

local function CasterFromToken(token)
	if not Safe(token) or type(token) ~= "string" or token == "" then return nil end
	if type(UnitExists) == "function" then
		local ok, exists = pcall(UnitExists, token)
		if not ok or not Safe(exists) or not exists then return nil end
	end
	local fullName = TokenName(token)
	if not fullName then return nil end
	return { name = fullName, class = UnitClassToken(token) }
end

local function UnitHasGUID(token, guid)
	if type(UnitGUID) ~= "function" then return false end
	local ok, value = pcall(UnitGUID, token)
	return ok and Safe(value) and value == guid
end

local function CasterFromGUID(guid)
	if not Safe(guid) or type(guid) ~= "string" or guid == "" then return nil end
	local known = guidNames[guid]
	if known then return known end
	if type(GetPlayerInfoByGUID) == "function" then
		local ok, _, classToken, _, _, _, name, second = pcall(GetPlayerInfoByGUID, guid)
		if ok then
			local fullName = JoinedName(name, second)
			if fullName then
				local person = { name = fullName }
				if Safe(classToken) and type(classToken) == "string" and classToken ~= "" then
					person.class = classToken
				end
				guidNames[guid] = person
				return person
			end
		end
	end
	for _, token in ipairs(CASTER_TOKENS) do
		if UnitHasGUID(token, guid) then
			local fullName = TokenName(token)
			if fullName then
				local person = { name = fullName, class = UnitClassToken(token) }
				guidNames[guid] = person
				return person
			end
		end
	end
end

local function CasterFromAura(aura, unit)
	if not aura then return nil end
	local person = CasterFromToken(Field(aura, "sourceUnit"))
	if person then return person end
	local guid = Field(aura, "sourceGUID")
	if type(guid) ~= "string" or guid == "" then guid = nil end
	if guid then
		local found = CasterFromGUID(guid)
		if found then return found, guid end
	end
	local instance = Field(aura, "auraInstanceID")
	if type(instance) ~= "number" or not Safe(unit) or type(unit) ~= "string" or unit == "" then
		return nil, guid
	end
	local api = C_UnitAuras
	if not api or type(api.GetAuraCasterGUID) ~= "function" then return nil, guid end
	local ok, value = pcall(api.GetAuraCasterGUID, unit, instance)
	if ok and Safe(value) and type(value) == "string" and value ~= "" then
		guid = value
		return CasterFromGUID(guid), guid
	end
	return nil, guid
end

-------------------------------------------------------------------------------
-- Aura lookup and caster cache
-------------------------------------------------------------------------------

local function AuraByIndex(unit, index, filter)
	if not C_UnitAuras or type(C_UnitAuras.GetAuraDataByIndex) ~= "function" then return nil, false end
	if not Safe(unit) or type(unit) ~= "string" or unit == "" then return nil, false end
	local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, filter)
	if not ok then return nil, false end
	if aura == nil then return nil, true end
	if not Safe(aura) or type(aura) ~= "table" then return nil, false end
	return aura, true
end

local function AuraByInstance(unit, instance)
	if not C_UnitAuras or type(C_UnitAuras.GetAuraDataByAuraInstanceID) ~= "function" then return nil end
	if not Safe(unit) or type(unit) ~= "string" or unit == "" or type(instance) ~= "number" then return nil end
	local ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, instance)
	if ok and Safe(aura) and type(aura) == "table" then return aura end
end

local Capture

-- Share one timer across missing sources. Keep exhausted IDs until removal
-- so repeated tooltip calls cannot start an endless polling loop.
local function RetryWaiting()
	retryScheduled = false
	if not Enabled() or Restricted() then
		waiting = {}
		return
	end
	local api = C_UnitAuras
	if not api or type(api.GetAuraDataByAuraInstanceID) ~= "function" then
		waiting = {}
		return
	end
	local more = false
	for instance, item in pairs(waiting) do
		if item.left > 0 then
			item.left = item.left - 1
			local token = type(item.unit) == "string" and item.unit ~= "" and item.unit or "player"
			local aura = AuraByInstance(token, instance)
			if not aura and token ~= "player" then aura = AuraByInstance("player", instance) end
			if aura and Field(aura, "auraInstanceID") == instance and Field(aura, "spellId") == item.spell then
				Capture(aura, token, true)
			end
			if waiting[instance] and item.left > 0 then more = true end
		end
	end
	if more and type(C_Timer) == "table" and type(C_Timer.After) == "function" then
		retryScheduled = true
		C_Timer.After(0.75, RetryWaiting)
	elseif more then
		waiting = {}
	end
end

Capture = function(aura, unit, retry)
	local instance = Field(aura, "auraInstanceID")
	local spell = Field(aura, "spellId")
	if type(instance) ~= "number" or type(spell) ~= "number" then return nil end
	if not Safe(unit) or type(unit) ~= "string" or unit == "" then unit = "player" end
	local entry = cache[instance]
	if entry and entry.spellID ~= spell then
		cache[instance] = nil
		entry = nil
	end
	local person, guid = CasterFromAura(aura, unit)
	if person then
		waiting[instance] = nil
		local fresh = not entry or entry.name ~= person.name or entry.class ~= person.class
		entry = entry or { spellID = spell }
		entry.name, entry.class, entry.unit = person.name, person.class, unit
		if guid then entry.guid = guid end
		cache[instance] = entry
		if fresh then
			stats.captured = stats.captured + 1
			Debug("Captured " .. person.name .. " for spell " .. spell)
		end
		return entry
	end
	entry = entry or { spellID = spell, unit = unit }
	cache[instance] = entry
	if guid then entry.guid = guid end
	if not entry.name and entry.guid then
		local found = CasterFromGUID(entry.guid)
		if found then
			entry.name, entry.class = found.name, found.class
			stats.captured = stats.captured + 1
			Debug("Captured " .. found.name .. " for spell " .. spell)
		end
	end
	if entry.name then waiting[instance] = nil end
	if not entry.name and not retry and not Restricted()
		and C_UnitAuras and type(C_UnitAuras.GetAuraDataByAuraInstanceID) == "function"
		and type(C_Timer) == "table" and type(C_Timer.After) == "function" then
		local item = waiting[instance]
		if not item or item.spell ~= spell then
			waiting[instance] = { spell = spell, left = 3, unit = unit }
			if not retryScheduled then
				retryScheduled = true
				C_Timer.After(0.25, RetryWaiting)
			end
		end
	end
	if entry.name then return entry end
end

local function ScanUnit(unit)
	if Restricted() then return end
	if not C_UnitAuras or type(C_UnitAuras.GetAuraDataByIndex) ~= "function" then return end
	if not Safe(unit) or type(unit) ~= "string" or unit == "" then return end
	local active = {}
	local complete = true
	for _, filter in ipairs(AURA_FILTERS) do
		for index = 1, 255 do
			local aura, readable = AuraByIndex(unit, index, filter)
			if not readable then complete = false break end
			if not aura then break end
			if index == 255 then complete = false end
			local instance = Field(aura, "auraInstanceID")
			local spell = Field(aura, "spellId")
			if type(instance) == "number" and type(spell) == "number" then
				active[instance] = spell
				Capture(aura, unit)
			else
				complete = false
			end
		end
		if not complete then break end
	end
	if not complete then return end
	if unit == "player" then
		for instance, entry in pairs(cache) do
			if (not entry.unit or entry.unit == "player") and active[instance] ~= entry.spellID then
				cache[instance] = nil
			end
		end
	end
	for instance, item in pairs(waiting) do
		if (item.unit or "player") == unit and active[instance] ~= item.spell then
			waiting[instance] = nil
		end
	end
end

local function CaptureList(unit, updateInfo)
	local added = Field(updateInfo, "addedAuras")
	if not Safe(added) or type(added) ~= "table" then return end
	for i = 1, 64 do
		local ok, aura = pcall(Index, added, i)
		if not ok or aura == nil then break end
		if Safe(aura) and type(aura) == "table" then Capture(aura, unit) end
	end
end

-- Secret or incomplete aura updates must fall back to a full scan. Only apply
-- plain delta data that carries at least one of the delta lists.
local function ReadAuraList(info, key)
	local value = Field(info, key)
	if value ~= nil and type(value) ~= "table" then error("unreadable aura delta") end
	return value
end

local function ProcessDelta(unit, info)
	local removed = ReadAuraList(info, "removedAuraInstanceIDs")
	local added = ReadAuraList(info, "addedAuras")
	local updated = ReadAuraList(info, "updatedAuraInstanceIDs")
	if not removed and not added and not updated then error("missing aura delta") end
	for _, id in ipairs(removed or {}) do
		if not Safe(id) or type(id) ~= "number" then error("unreadable aura ID") end
		cache[id], waiting[id] = nil, nil
	end
	for _, aura in ipairs(added or {}) do
		local id, spell = Field(aura, "auraInstanceID"), Field(aura, "spellId")
		if type(id) ~= "number" or type(spell) ~= "number" then error("unreadable aura") end
		cache[id], waiting[id] = nil, nil
		Capture(aura, unit)
	end
	for _, id in ipairs(updated or {}) do
		if not Safe(id) or type(id) ~= "number" then error("unreadable aura ID") end
		if not C_UnitAuras or type(C_UnitAuras.GetAuraDataByAuraInstanceID) ~= "function" then error("missing aura API") end
		local aura = C_UnitAuras.GetAuraDataByAuraInstanceID(unit, id)
		local spell = Field(aura, "spellId")
		if Field(aura, "auraInstanceID") ~= id or type(spell) ~= "number" then error("unreadable updated aura") end
		Capture(aura, unit)
	end
end

local function ApplyDelta(unit, info)
	if not Safe(info) or type(info) ~= "table" or Field(info, "isFullUpdate") ~= false then return false end
	local ok = pcall(ProcessDelta, unit, info)
	if ok then stats.deltas = stats.deltas + 1 end
	return ok
end

local function MatchingSpell(spell)
	local found
	for _, filter in ipairs(AURA_FILTERS) do
		for index = 1, 255 do
			local aura = AuraByIndex("player", index, filter)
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
	for _, filter in ipairs(AURA_FILTERS) do
		for index = 1, 255 do
			local aura = AuraByIndex("player", index, filter)
			if not aura then break end
			if Field(aura, "name") == name then
				if found then return nil, "ambiguous" end
				found = aura
			end
		end
	end
	return found, found and "found" or "missing"
end

-------------------------------------------------------------------------------
-- Tooltip helpers
-------------------------------------------------------------------------------

-- Engine aura tooltips (AuraButtonTooltip) are forbidden objects: reading any
-- field or calling any method on them from addon code can throw. Go through
-- pcall for every tooltip lookup so one protected tooltip cannot break others.
local function TooltipMethod(tooltip, name)
	if not tooltip then return nil end
	local ok, fn = pcall(Index, tooltip, name)
	if ok and type(fn) == "function" then return fn end
end

local function TooltipLabel(tooltip)
	if tooltip == GameTooltip then return "GameTooltip" end
	local buffFrame = rawget(_G, "BuffFrameTooltip")
	if buffFrame and tooltip == buffFrame then return "BuffFrameTooltip" end
	local get = TooltipMethod(tooltip, "GetName")
	if get then
		local ok, name = pcall(get, tooltip)
		if ok and Safe(name) and type(name) == "string" and name ~= "" then return name end
	end
	return "other"
end

local function FirstTooltipLine(tooltip)
	if not tooltip then return nil end
	local get = TooltipMethod(tooltip, "GetName")
	if not get then return nil end
	local ok, name = pcall(get, tooltip)
	if not ok or not Safe(name) or type(name) ~= "string" or name == "" then return nil end
	local line = rawget(_G, name .. "TextLeft1")
	if not line or type(line.GetText) ~= "function" then return nil end
	local textOK, text = pcall(line.GetText, line)
	if textOK and Safe(text) and type(text) == "string" and text ~= "" then return text end
end

local function HasTooltipLine(tooltip, wanted)
	if not tooltip then return false end
	local countFn = TooltipMethod(tooltip, "NumLines")
	local nameFn = TooltipMethod(tooltip, "GetName")
	if not countFn or not nameFn then return false end
	local ok, count = pcall(countFn, tooltip)
	if not ok or type(count) ~= "number" then return false end
	local nameOK, name = pcall(nameFn, tooltip)
	if not nameOK or not Safe(name) or type(name) ~= "string" or name == "" then return false end
	for i = 1, count do
		for _, side in ipairs(TOOLTIP_SIDES) do
			local line = rawget(_G, name .. side .. i)
			if line and type(line.GetText) == "function" then
				local textOK, text = pcall(line.GetText, line)
				if textOK and Safe(text) and type(text) == "string" then
					if text == wanted or (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) == wanted then return true end
				end
			end
		end
	end
	return false
end

local function ShowCaster(tooltip, person)
	if not tooltip or not person or type(person.name) ~= "string" or person.name == "" then return end
	local forbidden = TooltipMethod(tooltip, "IsForbidden")
	if forbidden then
		local ok, value = pcall(forbidden, tooltip)
		if not ok or not Safe(value) or value then return end
	end
	local plain = "Cast by: " .. person.name
	local key = person.name .. "|" .. tostring(person.class or "")
	if not hookedTooltips[tooltip] then
		local hookScript = TooltipMethod(tooltip, "HookScript")
		if hookScript then
			local ok = pcall(hookScript, tooltip, "OnTooltipCleared", function() displayed[tooltip] = nil end)
			if ok then hookedTooltips[tooltip] = true end
		end
	end
	if hookedTooltips[tooltip] and displayed[tooltip] == key then return true end
	local buffFrame = rawget(_G, "BuffFrameTooltip")
	if tooltip == GameTooltip or (buffFrame and tooltip == buffFrame) then
		if HasTooltipLine(tooltip, plain) then
			displayed[tooltip] = key
			return true
		end
	end
	local color = RAID_CLASS_COLORS and person.class and RAID_CLASS_COLORS[person.class]
	local shown = "|cffffd169Cast by:|r " .. (color
		and ("|cff%02x%02x%02x%s|r"):format(math.floor(color.r * 255 + 0.5), math.floor(color.g * 255 + 0.5), math.floor(color.b * 255 + 0.5), person.name)
		or person.name)
	local ok, added = pcall(function()
		local addLine = tooltip.AddLine
		if type(addLine) ~= "function" then return false end
		addLine(tooltip, shown,
			color and color.r or 0.35, color and color.g or 0.95, color and color.b or 0.45)
		return true
	end)
	if not ok or not added then
		stats.addFailed = stats.addFailed + 1
		Debug("Could not add a caster line to " .. tostring(lastTooltip or "tooltip")
			.. " (engine caster line " .. (NativeActive() and "on" or "off") .. ")")
		return
	end
	displayed[tooltip] = key
	stats.shown = stats.shown + 1
	pcall(function()
		if tooltip.Show then tooltip:Show() end
	end)
	return true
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
	for _, methodName in ipairs({ "GetPrimaryTooltipInfo", "GetProcessingTooltipInfo" }) do
		local getInfo = TooltipMethod(tooltip, methodName)
		if getInfo then
			local ok, info = pcall(getInfo, tooltip)
			if ok and Safe(info) and type(info) == "table" then
				local getterName = Field(info, "getterName")
				local args = Field(info, "getterArgs")
				if type(getterName) == "string" and type(args) == "table" then
					local unit = Field(args, 1)
					local second = Field(args, 2)
					local third = Field(args, 3)
					if Safe(unit) and type(unit) == "string" and unit ~= "" then
						local aura = CallAuraGetter(C_UnitAuras, getterName, unit, second, third)
						if aura then return aura, unit end
					end
				end
			end
		end
	end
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
	if not Safe(unit) or type(unit) ~= "string" or unit == "" then return end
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
		if prior and prior.spellID == spell and prior.name then person = prior end
	end
	if person and type(person.name) == "string" and person.name ~= "" then
		ShowCaster(tooltip, person)
	else
		stats.missing = stats.missing + 1
		Debug("Spell " .. spell .. ": caster is not available or cached")
	end
end

-- The engine adds an AuraCaster line to the tooltip data when its CVar is on.
-- Returns found, readable: readable is false when the data lines are hidden
-- (for example under combat secrecy).
local function NativeLineState(data)
	if not Safe(data) then return false, false end
	local okLines, lines = pcall(Index, data, "lines")
	if not okLines or not Safe(lines) or type(lines) ~= "table" then return false, false end
	local wanted = (Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.AuraCaster)
		or NATIVE_LINE_TYPE
	local readable = true
	for i = 1, 64 do
		local okLine, line = pcall(Index, lines, i)
		if not okLine then
			readable = false
			break
		end
		if line == nil then break end
		if not Safe(line) or type(line) ~= "table" then
			readable = false
			break
		end
		local okType, lineType = pcall(Index, line, "type")
		if not okType or not Safe(lineType) then
			readable = false
			break
		end
		if lineType == wanted then return true, true end
	end
	return false, readable
end

local function ProcessAuraTooltip(tooltip, data)
	stats.callbacks = stats.callbacks + 1
	if not Enabled() then return end
	if not tooltip or not Safe(data) then return end
	stats.tooltip = stats.tooltip + 1
	lastTooltip = TooltipLabel(tooltip)
	if tooltip ~= GameTooltip then stats.nonGame = stats.nonGame + 1 end

	local native, readable = NativeLineState(data)
	if native then
		stats.native = stats.native + 1
		return
	end
	if NativeActive() then
		-- The game draws the caster line itself. Do not add a second one.
		local buffFrame = rawget(_G, "BuffFrameTooltip")
		local knownTooltip = tooltip == GameTooltip or (buffFrame and tooltip == buffFrame)
		if not readable or not knownTooltip then
			stats.native = stats.native + 1
			return
		end
	end

	local aura, unit = AuraFromTooltipInfo(tooltip)
	if aura then
		stats.getter = stats.getter + 1
		HandleAura(tooltip, aura, unit)
		return
	end
	-- Unknown tooltips (engine/forbidden aura tooltips) cannot take addon lines.
	-- Their casters come from the engine line above.
	local buffFrame = rawget(_G, "BuffFrameTooltip")
	if tooltip ~= GameTooltip and not (buffFrame and tooltip == buffFrame) then
		stats.unresolved = stats.unresolved + 1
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
		if reason == "ambiguous" then
			stats.ambiguous = stats.ambiguous + 1
		elseif reason == "missing" then
			stats.unresolved = stats.unresolved + 1
		end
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

-- ElvUI 16 calls its own aura tooltip methods with explicit unit/aura
-- arguments. Observe them without replacing Blizzard's or ElvUI's methods.
local function ProcessElvAura(method, tooltip, unit, index, filter)
	stats.methods = stats.methods + 1
	if not Enabled() or type(tooltip) ~= "table" then return end
	local aura = CallAuraGetter(C_UnitAuras, method, unit, index, filter)
	if not aura then return end
	stats.getter = stats.getter + 1
	HandleAura(tooltip, aura, unit)
end

local function InstallElvHooks()
	if not GameTooltip or type(hooksecurefunc) ~= "function" then return end
	local engine = type(ElvUI) == "table" and ElvUI[1]
	if type(engine) ~= "table" or type(engine.GetModule) ~= "function" then return end
	local function attach(object, method, callback)
		if type(object) ~= "table" or type(object[method]) ~= "function" then return end
		elvHooksInstalled[object] = elvHooksInstalled[object] or {}
		if elvHooksInstalled[object][method] then return end
		local ok = pcall(hooksecurefunc, object, method, callback)
		if ok then elvHooksInstalled[object][method] = true end
	end
	local function module(name)
		local ok, value = pcall(engine.GetModule, engine, name, true)
		if ok then return value end
	end
	local function indexed(tooltip, unit, index, filter)
		ProcessElvAura("SetUnitAura", tooltip, unit, index, filter)
	end
	local function instance(tooltip, unit, id, filter)
		ProcessElvAura("SetUnitAuraByAuraInstanceID", tooltip, unit, id, filter)
	end
	attach(module("Auras"), "SetTooltip", function(_, button)
		if type(button) ~= "table" then return end
		local header = Field(button, "header")
		if type(header) ~= "table" or type(Field(header, "GetAttribute")) ~= "function"
			or type(Field(button, "GetAttribute")) ~= "function" or type(Field(button, "GetID")) ~= "function" then return end
		local ok, index = pcall(button.GetAttribute, button, "index")
		if not ok or not Safe(index) or not index then return end
		local success, unit = pcall(header.GetAttribute, header, "unit")
		local got, id = pcall(button.GetID, button)
		if success and got then indexed(GameTooltip, unit, id, Field(button, "filter")) end
	end)
	attach(module("Tooltip"), "SetUnitAura", function(_, tooltip, unit, index, filter) indexed(tooltip, unit, index, filter) end)
	attach(module("Tooltip"), "SetUnitAuraByAuraInstanceID", function(_, tooltip, unit, id) instance(tooltip, unit, id) end)
	attach(engine.oUF, "SetTooltipByAuraInstanceID", function(_, tooltip, unit, id, filter) instance(tooltip, unit, id, filter) end)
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
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, arg1, arg2)
	if event == "ADDON_LOADED" then
		if type(arg1) == "string" and arg1 ~= ADDON_NAME then return end
		InstallTooltipHook()
		InstallAuraMethodHooks()
		InstallElvHooks()
		ApplyNative()
		return
	end
	if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LOGIN" then
		InstallTooltipHook()
		InstallAuraMethodHooks()
		InstallElvHooks()
		ApplyNative()
		if not Enabled() then
			waiting = {}
			return
		end
		cache = {}
		waiting = {}
		ScanUnit("player")
	elseif event == "PLAYER_REGEN_ENABLED" then
		ApplyNative()
		if not Enabled() then
			waiting = {}
			return
		end
		ScanUnit("player")
	elseif event == "UNIT_AURA" then
		if not Enabled() then return end
		local unit = arg1
		if not Safe(unit) or type(unit) ~= "string" or unit == "" then return end
		if unit ~= "player" then
			if not OthersShown() then return end
			if not (unit:match("^party%d+$") or unit:match("^raid%d+$")) then return end
		end
		if Restricted() then return end
		if unit == "player" then
			if not ApplyDelta("player", arg2) then
				CaptureList("player", arg2)
				ScanUnit("player")
			end
		else
			CaptureList(unit, arg2)
			ScanUnit(unit)
		end
	end
end)
InstallTooltipHook()
InstallAuraMethodHooks()
InstallElvHooks()

function API.Refresh()
	ApplyNative()
	if not Enabled() then
		cache = {}
		waiting = {}
		return
	end
	waiting = {}
	ScanUnit("player")
end

function API.Command(input)
	input = (input or ""):lower():match("^%s*(.-)%s*$")
	if input == "debug" then
		debugMode = not debugMode
		Say("Caster diagnostics " .. (debugMode and "ON" or "OFF"))
	elseif input == "status" then
		local count = 0
		for _ in pairs(cache) do count = count + 1 end
		local waitingCount = 0
		for _ in pairs(waiting) do waitingCount = waitingCount + 1 end
		local methodCount = 0
		for _ in pairs(hookedMethods) do methodCount = methodCount + 1 end
		local cvar = GetCVarValue(NATIVE_CVAR)
		local cvarText = cvar == nil and "missing" or tostring(cvar)
		Say(("Caster details | enabled=%s hook=%s methodHooks=%d methodCalls=%d callbacks=%d getters=%d tooltips=%d nonGame=%d native=%d matched=%d shown=%d addFailed=%d captured=%d cached=%d waiting=%d deltas=%d missing=%d ambiguous=%d unresolved=%d cvar=%s last=%s")
			:format(Enabled() and "on" or "off", hookInstalled and "ready" or "waiting", methodCount, stats.methods,
				stats.callbacks, stats.getter, stats.tooltip, stats.nonGame, stats.native, stats.matched,
				stats.shown, stats.addFailed, stats.captured, count, waitingCount, stats.deltas, stats.missing, stats.ambiguous,
				stats.unresolved, cvarText, tostring(lastTooltip or "-")))
	elseif input == "scan" then
		ScanUnit("player")
		Say("Scanned active buffs and debuffs.")
	elseif input == "last" then
		Say("Last tooltip spell ID: " .. tostring(lastSpell) .. ", tooltip: " .. tostring(lastTooltip or "-"))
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
