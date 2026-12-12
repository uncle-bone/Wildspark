select(2, ...).WildAuctions 'aux.gui.history_frame'

local aux = require 'aux'
local gui = require 'aux.gui'
local listing = require 'aux.gui.listing'
local info = require 'aux.util.info'
local money = require 'aux.util.money'
local history = require 'aux.core.history'
local ledger = require 'aux.core.ledger'

-- auxForever (0.10.1, Option A mockup approved 2026-11-29):
-- Floating History pop-out window combining Accounting Ledger (FB-069) and 30-day Price History
-- graphs (FB-074, FB-030). Zero OnUpdate handlers; updates only on open, interaction, and ledger events.

local WIN_W, WIN_H = 780, 560
local TOP_H, BOT_H = 40, 32
local PAD = 14
local BODY_W = WIN_W - PAD * 2
local PLOT_W = BODY_W - 68
local PLOT_H = 148
local MAX_BARS = 30
local WHITE = [[Interface\Buttons\WHITE8X8]]

local active_tab = 'ledger'
local active_item_key = nil
local price_range = 30
local show_usual = true
local show_avg_buy = true
local show_volume = true
local ledger_view = 'tx'
local ledger_kind = 'all'
local ledger_range = 30
local ledger_query = ''
local from_ledger = false

local refresh

-- Formatting helpers

local function set_shown(f, on)
    if not f then return end
    if on then f:Show() else f:Hide() end
end

local function fmt_money(amount, signed)
    if amount == nil then
        return aux.color.label.disabled('-')
    end
    local n = floor((tonumber(amount) or 0) + .5)
    local prefix = ''
    if n < 0 then
        prefix = aux.color.negative('-')
    elseif signed and n > 0 then
        prefix = aux.color.positive('+')
    end
    return prefix .. money.to_string(abs(n), true)
end

local function fmt_short(copper)
    local a = abs(floor((tonumber(copper) or 0) + .5))
    if a >= 10000 then
        return a >= 100000 and format('%dg', floor(a / 10000 + .5)) or format('%.1fg', a / 10000)
    elseif a >= 100 then
        return a >= 1000 and format('%ds', floor(a / 100 + .5)) or format('%.1fs', a / 100)
    end
    return a .. 'c'
end

local function fmt_count(n)
    local text = tostring(floor((tonumber(n) or 0) + .5))
    while true do
        local done
        text, done = gsub(text, '^(%d+)(%d%d%d)', '%1,%2')
        if done == 0 then return text end
    end
end

local function quality_text(name, quality)
    local c = ITEM_QUALITY_COLORS[quality or 1] or ITEM_QUALITY_COLORS[1]
    if not c then return name end
    return format('|cff%02x%02x%02x%s|r', floor((c.r or 1) * 255), floor((c.g or 1) * 255), floor((c.b or 1) * 255), name or '')
end

local function fmt_tx_time(ts)
    if type(ts) ~= 'number' then return '-' end
    local now = time()
    local diff = max(0, now - ts)
    if diff < 86400 then
        local t_today = date and date('*t', now)
        local t_then = date and date('*t', ts)
        if t_today and t_then and t_today.year == t_then.year and t_today.yday == t_then.yday then
            return format('Today %02d:%02d', t_then.hour or 0, t_then.min or 0)
        end
    end
    local days = floor(diff / 86400)
    if days <= 1 then
        return 'Yesterday'
    end
    return days .. 'd ago'
end

local function fmt_day_label(age)
    if age == 0 then return 'Today' end
    if age == 1 then return 'Yesterday' end
    return age .. 'd ago'
end

local function save_window_pos(win)
    if not aux.account_data then return end
    aux.account_data.history_window = aux.account_data.history_window or {}
    local point, _, rel_point, x, y = win:GetPoint(1)
    if point then
        aux.account_data.history_window.point = point
        aux.account_data.history_window.relative_point = rel_point
        aux.account_data.history_window.x = x
        aux.account_data.history_window.y = y
    end
end

local function restore_window_pos(win)
    local w = aux.account_data and aux.account_data.history_window
    if type(w) == 'table' and w.point then
        win:ClearAllPoints()
        win:SetPoint(w.point, UIParent, w.relative_point or w.point, w.x or 0, w.y or 0)
    else
        win:ClearAllPoints()
        win:SetPoint('CENTER', UIParent, 'CENTER', 40, 20)
    end
end

local function follow_enabled()
    return not aux.account_data or aux.account_data.history_follow ~= false
end

local function create_pill(parent, text, height)
    local btn = gui.button(parent, gui.font_size.small)
    gui.set_size(btn, max(34, (btn:GetFontString():GetStringWidth() or 20) + 18), height or 24)
    btn:SetText(text)
    gui.style_choice(btn, false)
    return btn
end

-- Main Pop-Out Window Frame

local win = CreateFrame('Frame', 'aux_history_frame', UIParent, 'BackdropTemplate')
tinsert(UISpecialFrames, 'aux_history_frame')
gui.set_window_style(win)
gui.themed(function()
    local r, g, b = aux.color.window.background()
    win:SetBackdropColor(r, g, b, 1)
end)
gui.set_size(win, WIN_W, WIN_H)
win:SetPoint('CENTER', UIParent, 'CENTER', 40, 20)
win:SetFrameStrata('DIALOG')
win:SetToplevel(true)
win:SetMovable(true)
win:SetClampedToScreen(true)
win:EnableMouse(true)
win:RegisterForDrag('LeftButton')
win:SetScript('OnDragStart', win.StartMoving)
win:SetScript('OnDragStop', function(self)
    self:StopMovingOrSizing()
    save_window_pos(self)
end)
win:Hide()
M.frame = win

do
    local function make_band(point, h)
        local b = win:CreateTexture(nil, 'BACKGROUND', nil, -5)
        b:SetTexture(WHITE)
        gui.texture_color(b, aux.color.band)
        b:SetPoint(point .. 'LEFT', 1, point == 'TOP' and -1 or 1)
        b:SetPoint(point .. 'RIGHT', -1, point == 'TOP' and -1 or 1)
        b:SetHeight(h - 1)
        local edge = win:CreateTexture(nil, 'BORDER')
        gui.texture_color(edge, aux.color.band_edge)
        edge:SetHeight(1)
        edge:SetPoint(point == 'TOP' and 'TOPLEFT' or 'BOTTOMLEFT', b, point == 'TOP' and 'BOTTOMLEFT' or 'TOPLEFT')
        edge:SetPoint(point == 'TOP' and 'TOPRIGHT' or 'BOTTOMRIGHT', b, point == 'TOP' and 'BOTTOMRIGHT' or 'TOPRIGHT')
    end
    make_band('TOP', TOP_H)
    make_band('BOTTOM', BOT_H)
end

-- Top header bar
local realm_label, close_btn, tab_ledger_btn, tab_price_btn
do
    local title = gui.label(win, gui.font_size.medium)
    title:SetFont(gui.font_bold, gui.font_size.medium)
    title:SetPoint('LEFT', win, 'TOPLEFT', 14, -TOP_H / 2)
    gui.text_color(title, aux.color.accent.background)
    title:SetText('History')

    local sep = gui.label(win, gui.font_size.small)
    sep:SetPoint('LEFT', title, 'RIGHT', 10, 0)
    gui.text_color(sep, aux.color.label.disabled)
    sep:SetText('|')

    local function make_subtab(text, left_anchor, offset_x, tab_id)
        local b = CreateFrame('Button', nil, win)
        b:SetHeight(TOP_H - 2)
        b:SetPoint('LEFT', left_anchor, 'RIGHT', offset_x, 0)
        local lbl = b:CreateFontString(nil, 'OVERLAY')
        lbl:SetFont(gui.font, gui.font_size.small)
        lbl:SetPoint('CENTER')
        lbl:SetText(text)
        b:SetFontString(lbl)
        b:SetWidth(max(64, lbl:GetStringWidth() + 20))
        local line = b:CreateTexture(nil, 'OVERLAY')
        line:SetPoint('BOTTOMLEFT', 2, 0)
        line:SetPoint('BOTTOMRIGHT', -2, 0)
        line:SetHeight(2)
        gui.texture_color(line, aux.color.accent.background)
        b.label = lbl
        b.indicator = line
        b:SetScript('OnClick', function()
            active_tab = tab_id
            if tab_id == 'ledger' then
                from_ledger = false
            end
            refresh()
        end)
        return b
    end

    tab_ledger_btn = make_subtab('Ledger', sep, 10, 'ledger')
    tab_price_btn = make_subtab('Price History', tab_ledger_btn, 10, 'price')
    M.tab_ledger = tab_ledger_btn
    M.tab_price = tab_price_btn

    close_btn = gui.button(win, 22)
    close_btn:SetPoint('RIGHT', win, 'TOPRIGHT', -6, -TOP_H / 2)
    gui.set_size(close_btn, 26, 26)
    close_btn:SetText('\195\151')
    gui.themed(function()
        close_btn:SetBackdropColor(0, 0, 0, 0)
        close_btn:SetBackdropBorderColor(0, 0, 0, 0)
        close_btn.aux_sheen:SetShown(false)
        close_btn:GetFontString():SetTextColor(.85, .85, .85)
    end)
    close_btn:SetScript('OnClick', function() win:Hide() end)

    realm_label = gui.label(win, gui.font_size.small)
    realm_label:SetPoint('RIGHT', close_btn, 'LEFT', -8, 0)
    gui.text_color(realm_label, aux.color.label.disabled)
end

-- Footer bar
local footer_left, footer_right, clear_btn
do
    footer_left = gui.label(win, gui.font_size.small)
    footer_left:SetPoint('LEFT', win, 'BOTTOMLEFT', PAD, BOT_H / 2)
    gui.text_color(footer_left, aux.color.label.enabled)

    clear_btn = gui.button(win, gui.font_size.small)
    gui.set_size(clear_btn, 56, 22)
    clear_btn:SetPoint('RIGHT', win, 'BOTTOMRIGHT', -PAD, BOT_H / 2)
    clear_btn:SetText('Clear')
    clear_btn:SetScript('OnClick', function()
        aux.show_popup('AUX_CLEAR_LEDGER_CONFIRM')
    end)
    clear_btn:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        GameTooltip:AddLine('Clear Ledger history')
        GameTooltip:AddLine('Clears saved buys, sales, expired and cancelled counts for this realm and faction.', 1, 1, 1, true)
        GameTooltip:Show()
    end)
    clear_btn:SetScript('OnLeave', function() GameTooltip:Hide() end)
    M.clear_button = clear_btn

    footer_right = gui.label(win, gui.font_size.small)
    footer_right:SetPoint('RIGHT', clear_btn, 'LEFT', -10, 0)
    gui.text_color(footer_right, aux.color.label.disabled)
end

-- Shared body container
local body = CreateFrame('Frame', nil, win)
body:SetPoint('TOPLEFT', PAD, -(TOP_H + 10))
body:SetPoint('BOTTOMRIGHT', -PAD, BOT_H + 8)

-- Helper to create KPI cards
local function make_kpi(parent, w, h)
    local card = gui.panel(parent)
    gui.set_size(card, w, h)
    local title = gui.label(card, gui.font_size.small)
    title:SetPoint('TOPLEFT', 10, -7)
    gui.text_color(title, aux.color.label.enabled)
    local val = gui.label(card, gui.font_size.medium)
    val:SetPoint('BOTTOMLEFT', 10, 7)
    val:SetPoint('BOTTOMRIGHT', -8, 7)
    val:SetJustifyH('LEFT')
    gui.text_color(val, aux.color.text.enabled)
    card.title = title
    card.value = val
    return card
end

----------------------------------------------------------------------
-- 1. LEDGER SUB-TAB (FB-069)
----------------------------------------------------------------------

local ledger_panel = CreateFrame('Frame', nil, body)
ledger_panel:SetAllPoints()
M.ledger_panel = ledger_panel

local kpi_earned, kpi_spent, kpi_net
do
    local cw = floor((BODY_W - 16) / 3)
    kpi_earned = make_kpi(ledger_panel, cw, 50)
    kpi_earned:SetPoint('TOPLEFT', 0, 0)
    kpi_spent = make_kpi(ledger_panel, cw, 50)
    kpi_spent:SetPoint('LEFT', kpi_earned, 'RIGHT', 8, 0)
    kpi_net = make_kpi(ledger_panel, BODY_W - cw * 2 - 16, 50)
    kpi_net:SetPoint('LEFT', kpi_spent, 'RIGHT', 8, 0)
end

local ledger_filter_input = gui.editbox(ledger_panel)
ledger_filter_input:SetPoint('TOPLEFT', 0, -58)
gui.set_size(ledger_filter_input, 190, 24)
ledger_filter_input:SetFontSize(gui.font_size.small)
do
    local ph = gui.label(ledger_filter_input, gui.font_size.small)
    ph:SetPoint('LEFT', 5, 0)
    gui.text_color(ph, aux.color.label.disabled)
    ph:SetText('Filter item or character...')
    ledger_filter_input.placeholder = ph
end
ledger_filter_input.change = function(self, user_input)
    local txt = self:GetText() or ''
    set_shown(self.placeholder, txt == '')
    if user_input or txt == '' then
        ledger_query = txt
        refresh()
    end
end
ledger_filter_input.enter = function(self)
    ledger_query = self:GetText() or ''
    self:ClearFocus()
    refresh()
end
M.ledger_filter_input = ledger_filter_input

local ledger_type_buttons = {}
do
    local prev = ledger_filter_input
    for _, spec in ipairs{{'all', 'All', 38}, {'S', 'Sales', 48}, {'B', 'Buys', 46}} do
        local b = create_pill(ledger_panel, spec[2], 24)
        b:SetWidth(spec[3])
        b:SetPoint('LEFT', prev, 'RIGHT', prev == ledger_filter_input and 8 or 4, 0)
        b:SetScript('OnClick', function()
            ledger_kind = spec[1]
            refresh()
        end)
        ledger_type_buttons[spec[1]] = b
        prev = b
    end
end
M.ledger_type_buttons = ledger_type_buttons

local ledger_view_buttons, ledger_range_buttons = {}, {}
do
    local prev_right
    for _, spec in ipairs{{nil, 'All', 34}, {30, '30d', 36}, {14, '14d', 36}, {7, '7d', 30}} do
        local b = create_pill(ledger_panel, spec[2], 24)
        b:SetWidth(spec[3])
        if not prev_right then
            b:SetPoint('TOPRIGHT', 0, -58)
        else
            b:SetPoint('RIGHT', prev_right, 'LEFT', -4, 0)
        end
        b:SetScript('OnClick', function()
            ledger_range = spec[1]
            refresh()
        end)
        ledger_range_buttons[spec[2]] = b
        prev_right = b
    end
    local div = gui.label(ledger_panel, gui.font_size.small)
    div:SetPoint('RIGHT', prev_right, 'LEFT', -6, 0)
    gui.text_color(div, aux.color.label.disabled)
    div:SetText('|')

    local by_btn = create_pill(ledger_panel, 'By Item', 24)
    by_btn:SetWidth(60)
    by_btn:SetPoint('RIGHT', div, 'LEFT', -6, 0)
    by_btn:SetScript('OnClick', function()
        ledger_view = 'by_item'
        refresh()
    end)
    local tx_btn = create_pill(ledger_panel, 'Trades', 24)
    tx_btn:SetWidth(54)
    tx_btn:SetPoint('RIGHT', by_btn, 'LEFT', -4, 0)
    tx_btn:SetScript('OnClick', function()
        ledger_view = 'tx'
        refresh()
    end)
    ledger_view_buttons.tx = tx_btn
    ledger_view_buttons.by_item = by_btn
end
M.ledger_view_buttons = ledger_view_buttons
M.ledger_range_buttons = ledger_range_buttons

local ledger_well = CreateFrame('Frame', nil, ledger_panel, 'BackdropTemplate')
gui.set_well_style(ledger_well)
ledger_well:SetPoint('TOPLEFT', 0, -90)
ledger_well:SetPoint('BOTTOMRIGHT', 0, 0)
ledger_well:SetHeight(WIN_H - TOP_H - BOT_H - 18 - 90)
ledger_well:SetWidth(BODY_W)

local ledger_body = CreateFrame('Frame', nil, ledger_well)
ledger_body:SetPoint('TOPLEFT', 1, -1)
ledger_body:SetPoint('BOTTOMRIGHT', -1, 1)
ledger_body:SetSize(BODY_W - 2, WIN_H - TOP_H - BOT_H - 18 - 90 - 2)

local ledger_listing = listing.new(ledger_body, 22)
M.ledger_listing = ledger_listing

local ledger_empty = gui.label(ledger_body, gui.font_size.small)
ledger_empty:SetPoint('CENTER')
gui.text_color(ledger_empty, aux.color.label.enabled)
ledger_empty:SetText('No matching trades yet. Buys, mailbox sales, cancels, and expired mail record automatically.')
ledger_empty:Hide()

local TX_COLS = {
    {name = 'Time', width = .14, align = 'LEFT', headAlign = 'LEFT'},
    {name = 'Type', width = .08, align = 'LEFT', headAlign = 'LEFT'},
    {name = 'Item', width = .30, align = 'LEFT', headAlign = 'LEFT'},
    {name = 'Qty', width = .07, align = 'RIGHT', headAlign = 'RIGHT'},
    {name = 'Unit', width = .13, align = 'RIGHT', headAlign = 'RIGHT'},
    {name = 'Total', width = .14, align = 'RIGHT', headAlign = 'RIGHT'},
    {name = 'Est. Profit', width = .14, align = 'RIGHT', headAlign = 'RIGHT'},
}
ledger_listing:SetColInfo(TX_COLS)

local BY_ITEM_COLS = {
    {name = 'Item', width = .28, align = 'LEFT', headAlign = 'LEFT'},
    {name = 'Bought', width = .09, align = 'RIGHT', headAlign = 'RIGHT'},
    {name = 'Sold', width = .09, align = 'RIGHT', headAlign = 'RIGHT'},
    {name = 'Avg Buy', width = .14, align = 'RIGHT', headAlign = 'RIGHT'},
    {name = 'Avg Sell', width = .14, align = 'RIGHT', headAlign = 'RIGHT'},
    {name = 'Exp / Canc', width = .12, align = 'RIGHT', headAlign = 'RIGHT'},
    {name = 'Profit', width = .14, align = 'RIGHT', headAlign = 'RIGHT'},
}

ledger_listing:SetHandler('OnClick', function(_, rowData)
    if rowData and rowData.item_key then
        open_item(rowData.item_key, true)
    end
end)
ledger_listing:SetHandler('OnEnter', function(_, rowData, rowFrame)
    if not rowData then return end
    GameTooltip:SetOwner(rowFrame, 'ANCHOR_TOP')
    if rowData.item_id then
        GameTooltip:SetHyperlink('item:' .. rowData.item_id)
    else
        GameTooltip:AddLine(rowData.name or '?')
    end
    if rowData.char and rowData.char ~= '' then
        GameTooltip:AddLine(' ')
        GameTooltip:AddDoubleLine('Character', rowData.char, 1, 1, 1, .9, .75, .36)
        if rowData.other and rowData.other ~= '' then
            GameTooltip:AddDoubleLine(rowData.kind == 'S' and 'Buyer' or 'Seller', rowData.other, .75, .75, .75, 1, 1, 1)
        end
    end
    gui.add_click_hint(GameTooltip, 'Click: open Price History')
    GameTooltip:Show()
end)
ledger_listing:SetHandler('OnLeave', function() GameTooltip:Hide() end)

local function refresh_ledger()
    local opts = {
        days = ledger_range,
        kind = ledger_kind ~= 'all' and ledger_kind or nil,
        query = ledger_query,
    }
    local rows_src, summary
    if ledger_view == 'tx' then
        rows_src, summary = ledger.transactions(opts)
    else
        rows_src, summary = ledger.by_item(opts)
    end

    kpi_earned.title:SetText(format('Earned (%d %s)', summary.sales_count, summary.sales_count == 1 and 'sale' or 'sales'))
    kpi_earned.value:SetText(fmt_money(summary.earned))
    gui.text_color(kpi_earned.value, aux.color.positive)

    kpi_spent.title:SetText(format('Spent (%d %s)', summary.buys_count, summary.buys_count == 1 and 'buy' or 'buys'))
    kpi_spent.value:SetText(fmt_money(summary.spent))
    gui.text_color(kpi_spent.value, aux.color.negative)

    kpi_net.title:SetText('Net Cash Flow')
    kpi_net.value:SetText(fmt_money(summary.net, true))
    gui.text_color(kpi_net.value, summary.net >= 0 and aux.color.positive or aux.color.negative)

    for k, b in pairs(ledger_type_buttons) do
        gui.style_choice(b, ledger_kind == k)
    end
    for k, b in pairs(ledger_view_buttons) do
        gui.style_choice(b, ledger_view == k)
    end
    for _, spec in ipairs{{nil, 'All'}, {30, '30d'}, {14, '14d'}, {7, '7d'}} do
        gui.style_choice(ledger_range_buttons[spec[2]], ledger_range == spec[1])
    end

    local table_rows = {}
    if ledger_view == 'tx' then
        ledger_listing:SetColInfo(TX_COLS)
        for _, tx in ipairs(rows_src) do
            local type_str = tx.kind == 'S' and aux.color.positive('Sale') or aux.color.negative('Buy')
            tinsert(table_rows, {
                item_key = tx.item_key,
                item_id = tx.item_id,
                name = tx.name,
                kind = tx.kind,
                char = tx.char,
                other = tx.other,
                cols = {
                    {value = aux.color.label.enabled(fmt_tx_time(tx.ts))},
                    {value = type_str},
                    {value = quality_text(tx.name, tx.quality)},
                    {value = fmt_count(tx.qty)},
                    {value = fmt_money(tx.unit)},
                    {value = fmt_money(tx.total)},
                    {value = tx.profit and fmt_money(tx.profit, true) or aux.color.label.disabled('-')},
                },
            })
        end
    else
        ledger_listing:SetColInfo(BY_ITEM_COLS)
        for _, it in ipairs(rows_src) do
            tinsert(table_rows, {
                item_key = it.item_key,
                item_id = it.item_id,
                name = it.name,
                cols = {
                    {value = quality_text(it.name, it.quality)},
                    {value = fmt_count(it.bought_qty)},
                    {value = fmt_count(it.sold_qty)},
                    {value = it.avg_buy and fmt_money(it.avg_buy) or aux.color.label.disabled('-')},
                    {value = it.avg_sell and fmt_money(it.avg_sell) or aux.color.label.disabled('-')},
                    {value = aux.color.label.enabled(format('%d / %d', it.expired, it.cancelled))},
                    {value = it.profit and fmt_money(it.profit, true) or aux.color.label.disabled('-')},
                },
            })
        end
    end

    ledger_listing:SetData(table_rows)
    set_shown(ledger_empty, #table_rows == 0)
end

----------------------------------------------------------------------
-- 2. PRICE HISTORY SUB-TAB (FB-074, FB-030)
----------------------------------------------------------------------

local price_panel = CreateFrame('Frame', nil, body)
price_panel:SetAllPoints()
price_panel:Hide()
M.price_panel = price_panel

local back_btn = gui.button(price_panel, gui.font_size.small)
gui.set_size(back_btn, 108, 24)
back_btn:SetPoint('TOPLEFT', 0, 0)
back_btn:SetText('< Back to Ledger')
back_btn:SetScript('OnClick', function()
    active_tab = 'ledger'
    from_ledger = false
    refresh()
end)
back_btn:Hide()
M.back_button = back_btn

local search_input = gui.editbox(price_panel)
search_input:SetPoint('TOPLEFT', 0, 0)
gui.set_size(search_input, 178, 24)
search_input:SetFontSize(gui.font_size.small)
do
    local ph = gui.label(search_input, gui.font_size.small)
    ph:SetPoint('LEFT', 5, 0)
    gui.text_color(ph, aux.color.label.disabled)
    ph:SetText('Search item or link...')
    search_input.placeholder = ph
end
M.search_input = search_input

local search_dropdown = gui.panel(price_panel)
search_dropdown:SetFrameStrata('FULLSCREEN_DIALOG')
search_dropdown:SetWidth(240)
search_dropdown:SetPoint('TOPLEFT', search_input, 'BOTTOMLEFT', 0, -2)
search_dropdown:Hide()
pcall(search_dropdown.RegisterEvent, search_dropdown, 'GLOBAL_MOUSE_DOWN')
search_dropdown:SetScript('OnEvent', function(self)
    if self:IsShown() and not self:IsMouseOver() and not search_input:IsMouseOver() then
        self:Hide()
    end
end)
M.search_dropdown = search_dropdown

local dropdown_rows = {}
local function hide_search_dropdown()
    search_dropdown:Hide()
end

local function update_search_dropdown(matches)
    if not matches or #matches == 0 then
        search_dropdown:Hide()
        return
    end
    for i = 1, max(#matches, #dropdown_rows) do
        local b = dropdown_rows[i]
        if not b then
            b = gui.button(search_dropdown, gui.font_size.small)
            gui.apply_look(b, 'menu')
            b.label:SetJustifyH('LEFT')
            b:SetWidth(232)
            b:SetHeight(22)
            b:SetPoint('TOPLEFT', 4, -4 - (i - 1) * 23)
            dropdown_rows[i] = b
        end
        local m = matches[i]
        if m then
            b:SetText(' ' .. quality_text(m.name, m.quality))
            b:SetScript('OnClick', function()
                search_input:SetText('')
                search_input:ClearFocus()
                hide_search_dropdown()
                active_item_key = m.item_key
                refresh()
            end)
            b:Show()
        else
            b:Hide()
        end
    end
    search_dropdown:SetHeight(8 + #matches * 23)
    search_dropdown:Show()
end

search_input.change = function(self, user_input)
    local txt = self:GetText() or ''
    set_shown(self.placeholder, txt == '')
    if strfind(txt, 'item:', 1, true) then
        local key = info.link_price_key(txt)
        if key then
            self:SetText('')
            self:ClearFocus()
            hide_search_dropdown()
            active_item_key = key
            refresh()
            return
        end
    end
    if not user_input or aux.trim(txt) == '' then
        hide_search_dropdown()
        return
    end
    update_search_dropdown(history.search_keys(txt, 8))
end
search_input.enter = function(self)
    local txt = aux.trim(self:GetText() or '')
    if txt ~= '' then
        if strfind(txt, 'item:', 1, true) then
            local key = info.link_price_key(txt)
            if key then
                active_item_key = key
            end
        else
            local matches = history.search_keys(txt, 1)
            if matches[1] then
                active_item_key = matches[1].item_key
            end
        end
    end
    self:SetText('')
    hide_search_dropdown()
    self:ClearFocus()
    refresh()
end
search_input.escape = function()
    hide_search_dropdown()
end

-- Up to 3 quick recent chips
local recent_chips = {}
for i = 1, 3 do
    local b = create_pill(price_panel, '', 24)
    b:Hide()
    recent_chips[i] = b
end
M.recent_chips = recent_chips

-- Top-right Follow & 14d / 30d controls
local range_30 = create_pill(price_panel, '30d', 24)
range_30:SetWidth(36)
range_30:SetPoint('TOPRIGHT', 0, 0)
range_30:SetScript('OnClick', function() price_range = 30; refresh() end)

local range_14 = create_pill(price_panel, '14d', 24)
range_14:SetWidth(36)
range_14:SetPoint('RIGHT', range_30, 'LEFT', -4, 0)
range_14:SetScript('OnClick', function() price_range = 14; refresh() end)
M.range_buttons = {[14] = range_14, [30] = range_30}

local follow_btn = create_pill(price_panel, 'Following AH selection', 24)
follow_btn:SetWidth(148)
follow_btn:SetPoint('RIGHT', range_14, 'LEFT', -6, 0)
follow_btn:SetScript('OnClick', function()
    if aux.account_data then
        aux.account_data.history_follow = not follow_enabled()
    end
    refresh()
end)
follow_btn:SetScript('OnEnter', function(self)
    GameTooltip:SetOwner(self, 'ANCHOR_TOP')
    GameTooltip:AddLine('Follow AH selection')
    GameTooltip:AddLine('Automatically update this chart when clicking rows in Search, Post, Auctions, Bids, or Sniper. Click to lock an item while comparing.', 1, 1, 1, true)
    GameTooltip:Show()
end)
follow_btn:SetScript('OnLeave', function() GameTooltip:Hide() end)
M.follow_button = follow_btn

-- Row 2: Item Header + Overlay toggles
local item_icon_btn = CreateFrame('Button', nil, price_panel, 'BackdropTemplate')
gui.set_size(item_icon_btn, 34, 34)
item_icon_btn:SetPoint('TOPLEFT', 0, -34)
gui.set_well_style(item_icon_btn)
local item_icon_tex = item_icon_btn:CreateTexture(nil, 'ARTWORK')
item_icon_tex:SetPoint('TOPLEFT', 2, -2)
item_icon_tex:SetPoint('BOTTOMRIGHT', -2, 2)
item_icon_tex:SetTexCoord(.06, .94, .06, .94)
item_icon_btn:SetScript('OnEnter', function(self)
    local id = active_item_key and tonumber(strmatch(active_item_key, '^(%d+):'))
    if id then
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        GameTooltip:SetHyperlink('item:' .. id)
        GameTooltip:Show()
    end
end)
item_icon_btn:SetScript('OnLeave', function() GameTooltip:Hide() end)

local item_title = gui.label(price_panel, gui.font_size.medium)
item_title:SetPoint('TOPLEFT', item_icon_btn, 'TOPRIGHT', 10, -1)
gui.text_color(item_title, aux.color.text.enabled)

local item_sub = gui.label(price_panel, gui.font_size.small)
item_sub:SetPoint('BOTTOMLEFT', item_icon_btn, 'BOTTOMRIGHT', 10, 1)
gui.text_color(item_sub, aux.color.label.enabled)

local ov_vol = create_pill(price_panel, 'Supply bars', 24)
ov_vol:SetWidth(84)
ov_vol:SetPoint('TOPRIGHT', 0, -39)
ov_vol:SetScript('OnClick', function() show_volume = not show_volume; refresh() end)

local ov_avg = create_pill(price_panel, 'Avg Buy', 24)
ov_avg:SetWidth(68)
ov_avg:SetPoint('RIGHT', ov_vol, 'LEFT', -4, 0)
ov_avg:SetScript('OnClick', function() show_avg_buy = not show_avg_buy; refresh() end)

local ov_usual = create_pill(price_panel, 'Usual', 24)
ov_usual:SetWidth(56)
ov_usual:SetPoint('RIGHT', ov_avg, 'LEFT', -4, 0)
ov_usual:SetScript('OnClick', function() show_usual = not show_usual; refresh() end)
M.overlay_buttons = {usual = ov_usual, avg_buy = ov_avg, volume = ov_vol}

-- Row 3: 4 KPI cards
local pkpi_market, pkpi_usual, pkpi_minmax, pkpi_avgbuy
do
    local cw = floor((BODY_W - 24) / 4)
    pkpi_market = make_kpi(price_panel, cw, 48)
    pkpi_market:SetPoint('TOPLEFT', 0, -76)
    pkpi_usual = make_kpi(price_panel, cw, 48)
    pkpi_usual:SetPoint('LEFT', pkpi_market, 'RIGHT', 8, 0)
    pkpi_minmax = make_kpi(price_panel, cw, 48)
    pkpi_minmax:SetPoint('LEFT', pkpi_usual, 'RIGHT', 8, 0)
    pkpi_avgbuy = make_kpi(price_panel, BODY_W - cw * 3 - 24, 48)
    pkpi_avgbuy:SetPoint('LEFT', pkpi_minmax, 'RIGHT', 8, 0)
end
M.kpi_cards = {
    earned = kpi_earned, spent = kpi_spent, net = kpi_net,
    market = pkpi_market, usual = pkpi_usual, minmax = pkpi_minmax, avg_buy = pkpi_avgbuy,
}

-- Row 4: Native Sunken Chart Container (184px)
local chart_box = CreateFrame('Frame', nil, price_panel, 'BackdropTemplate')
gui.set_well_style(chart_box)
chart_box:SetPoint('TOPLEFT', 0, -132)
chart_box:SetSize(BODY_W, 184)

local plot = CreateFrame('Frame', nil, chart_box)
plot:SetPoint('TOPLEFT', 54, -14)
plot:SetPoint('BOTTOMRIGHT', -14, 22)
plot:SetSize(PLOT_W, PLOT_H)

local grid_lines, y_labels = {}, {}
for i = 1, 3 do
    local g = plot:CreateTexture(nil, 'BACKGROUND', nil, 1)
    g:SetTexture(WHITE)
    g:SetVertexColor(1, 1, 1, .08)
    g:SetHeight(1)
    local yl = chart_box:CreateFontString(nil, 'OVERLAY')
    yl:SetFont(gui.font, gui.font_size.small)
    yl:SetJustifyH('RIGHT')
    yl:SetWidth(46)
    gui.text_color(yl, aux.color.label.enabled)
    grid_lines[i] = g
    y_labels[i] = yl
end

local x_labels = {}
for i = 1, 3 do
    local xl = chart_box:CreateFontString(nil, 'OVERLAY')
    xl:SetFont(gui.font, gui.font_size.small)
    xl:SetJustifyH(i == 1 and 'LEFT' or (i == 3 and 'RIGHT' or 'CENTER'))
    gui.text_color(xl, aux.color.label.enabled)
    x_labels[i] = xl
end

local chart_bars, chart_lines, chart_dots, chart_slices = {}, {}, {}, {}
for i = 1, MAX_BARS do
    local bar = plot:CreateTexture(nil, 'BORDER')
    bar:SetTexture(WHITE)
    bar:SetVertexColor(.35, .66, 1, .26)
    bar:Hide()
    chart_bars[i] = bar

    local dot = plot:CreateTexture(nil, 'ARTWORK', nil, 2)
    dot:SetTexture(WHITE)
    dot:SetSize(4, 4)
    gui.vertex_color(dot, aux.color.accent.background)
    dot:Hide()
    chart_dots[i] = dot

    local slice = CreateFrame('Frame', nil, plot)
    slice:EnableMouse(true)
    slice:Hide()
    chart_slices[i] = slice
end
for i = 1, MAX_BARS - 1 do
    local seg
    if plot.CreateLine then
        seg = plot:CreateLine(nil, 'ARTWORK')
        seg:SetThickness(2)
        if seg.SetColorTexture then
            gui.themed(function() seg:SetColorTexture(aux.color.accent.background()) end)
        else
            gui.vertex_color(seg, aux.color.accent.background)
        end
    else
        seg = plot:CreateTexture(nil, 'ARTWORK')
        seg:SetTexture(WHITE)
        gui.vertex_color(seg, aux.color.accent.background)
    end
    seg:Hide()
    chart_lines[i] = seg
end

local usual_ref = plot:CreateTexture(nil, 'ARTWORK', nil, 1)
usual_ref:SetTexture(WHITE)
usual_ref:SetHeight(1.5)
gui.vertex_color(usual_ref, aux.color.blue)
usual_ref:Hide()

local avg_ref = plot:CreateTexture(nil, 'ARTWORK', nil, 1)
avg_ref:SetTexture(WHITE)
avg_ref:SetHeight(1.5)
gui.vertex_color(avg_ref, aux.color.green)
avg_ref:Hide()

local crosshair = plot:CreateTexture(nil, 'OVERLAY', nil, 1)
crosshair:SetTexture(WHITE)
crosshair:SetVertexColor(1, 1, 1, .35)
crosshair:SetWidth(1)
crosshair:Hide()

local active_dot = plot:CreateTexture(nil, 'OVERLAY', nil, 2)
active_dot:SetTexture(WHITE)
active_dot:SetSize(7, 7)
gui.vertex_color(active_dot, aux.color.accent.background)
active_dot:Hide()

local chart_tip = CreateFrame('Frame', nil, chart_box, 'BackdropTemplate')
gui.set_frame_style(chart_tip, aux.color.input.background, aux.color.accent.background)
chart_tip:SetFrameLevel(chart_box:GetFrameLevel() + 10)
chart_tip:SetPoint('TOPLEFT', 62, -10)
gui.set_size(chart_tip, 320, 44)
chart_tip.title = gui.label(chart_tip, gui.font_size.small)
chart_tip.title:SetPoint('TOPLEFT', 8, -6)
gui.text_color(chart_tip.title, aux.color.accent.background)
chart_tip.detail = gui.label(chart_tip, gui.font_size.small)
chart_tip.detail:SetPoint('BOTTOMLEFT', 8, 6)
gui.text_color(chart_tip.detail, aux.color.text.enabled)
chart_tip:Hide()

local chart_empty = gui.label(plot, gui.font_size.small)
chart_empty:SetPoint('CENTER')
gui.text_color(chart_empty, aux.color.label.enabled)
chart_empty:SetText('No daily price points yet for this item. Run a Full scan or inspect it on Search.')
chart_empty:Hide()

M.chart_bars = chart_bars
M.chart_lines = chart_lines
M.chart_dots = chart_dots
M.chart_usual_line = usual_ref
M.chart_avg_line = avg_ref
M.chart_hover_slices = chart_slices
M.chart_tip = chart_tip
M.chart_crosshair = crosshair
M.chart_active_dot = active_dot

local current_series_pts = {}

local function hide_chart_tip()
    crosshair:Hide()
    active_dot:Hide()
    chart_tip:Hide()
end

function M.show_tip_for_index(idx)
    local pt = current_series_pts[idx]
    if not pt then
        hide_chart_tip()
        return
    end
    local pw = max(200, plot:GetWidth() or PLOT_W)
    if pw < 50 then pw = PLOT_W end
    local ph = max(80, plot:GetHeight() or PLOT_H)
    if ph < 50 then ph = PLOT_H end
    crosshair:ClearAllPoints()
    crosshair:SetPoint('BOTTOMLEFT', plot, 'BOTTOMLEFT', pt.px, 0)
    crosshair:SetHeight(ph)
    crosshair:Show()

    active_dot:ClearAllPoints()
    active_dot:SetPoint('CENTER', plot, 'BOTTOMLEFT', pt.px, pt.py)
    active_dot:Show()

    chart_tip.title:SetText(fmt_day_label(pt.age))
    chart_tip.detail:SetText(
        'Market: ' .. fmt_money(pt.market)
        .. '   Low: ' .. fmt_money(pt.low)
        .. '   ' .. aux.color.blue('Listed: ' .. fmt_count(pt.units or 0))
    )
    chart_tip:SetWidth(max(240, (chart_tip.detail:GetStringWidth() or 220) + 18))
    chart_tip:Show()
end

for i = 1, MAX_BARS do
    chart_slices[i]:SetScript('OnEnter', function()
        show_tip_for_index(i)
    end)
    chart_slices[i]:SetScript('OnLeave', hide_chart_tip)
end

-- Row 5: Recent trades panel for active item
local recent_box = gui.panel(price_panel)
recent_box:SetPoint('TOPLEFT', 0, -324)
recent_box:SetPoint('BOTTOMRIGHT', 0, 0)
recent_box:SetSize(BODY_W, WIN_H - TOP_H - BOT_H - 18 - 324)

local recent_head = CreateFrame('Frame', nil, recent_box)
recent_head:SetPoint('TOPLEFT', 1, -1)
recent_head:SetPoint('TOPRIGHT', -1, -1)
recent_head:SetHeight(24)
do
    local bg = recent_head:CreateTexture(nil, 'BACKGROUND')
    bg:SetAllPoints()
    gui.texture_color(bg, aux.color.header.background)
    local btm = recent_head:CreateTexture(nil, 'BORDER')
    btm:SetHeight(1)
    btm:SetPoint('BOTTOMLEFT')
    btm:SetPoint('BOTTOMRIGHT')
    gui.texture_color(btm, aux.color.window.border)
end

local recent_title = gui.label(recent_head, gui.font_size.small)
recent_title:SetPoint('LEFT', 10, 0)
gui.text_color(recent_title, aux.color.header.text)

local open_ledger_link = CreateFrame('Button', nil, recent_head)
open_ledger_link:SetPoint('RIGHT', -10, 0)
gui.set_size(open_ledger_link, 120, 20)
local oll_txt = open_ledger_link:CreateFontString(nil, 'OVERLAY')
oll_txt:SetFont(gui.font, gui.font_size.small)
oll_txt:SetPoint('RIGHT')
oll_txt:SetText('Open full Ledger >')
gui.text_color(oll_txt, aux.color.accent.background)
open_ledger_link:SetFontString(oll_txt)
open_ledger_link:SetScript('OnClick', function()
    active_tab = 'ledger'
    from_ledger = false
    refresh()
end)

local recent_body = CreateFrame('Frame', nil, recent_box)
recent_body:SetPoint('TOPLEFT', 1, -26)
recent_body:SetPoint('BOTTOMRIGHT', -1, 1)
recent_body:SetSize(BODY_W - 2, max(80, (WIN_H - TOP_H - BOT_H - 18 - 324) - 27))

local recent_listing = listing.new(recent_body, 20)
recent_listing:SetColInfo{
    {name = 'Time', width = .20, align = 'LEFT', headAlign = 'LEFT'},
    {name = 'Type', width = .12, align = 'LEFT', headAlign = 'LEFT'},
    {name = 'Qty', width = .12, align = 'RIGHT', headAlign = 'RIGHT'},
    {name = 'Unit', width = .18, align = 'RIGHT', headAlign = 'RIGHT'},
    {name = 'Total', width = .19, align = 'RIGHT', headAlign = 'RIGHT'},
    {name = 'Est. Profit', width = .19, align = 'RIGHT', headAlign = 'RIGHT'},
}
M.recent_listing = recent_listing

local recent_empty = gui.label(recent_body, gui.font_size.small)
recent_empty:SetPoint('CENTER')
gui.text_color(recent_empty, aux.color.label.disabled)
recent_empty:SetText('No Ledger trades recorded for this item yet.')
recent_empty:Hide()

local function default_item_key()
    local recent = ledger.recent_items(1)
    if recent[1] then
        return recent[1].item_key
    end
    local items = aux.faction_data and aux.faction_data.history
    if items then
        for k in pairs(items) do
            return k
        end
    end
    return nil
end

local function refresh_price()
    if not active_item_key then
        active_item_key = default_item_key()
    end

    -- Top row positioning
    set_shown(back_btn, from_ledger)
    search_input:ClearAllPoints()
    if from_ledger then
        search_input:SetPoint('LEFT', back_btn, 'RIGHT', 6, 0)
    else
        search_input:SetPoint('TOPLEFT', 0, 0)
    end

    local recent = ledger.recent_items(3)
    local prev = search_input
    local used_w = (from_ledger and 114 or 0) + 178
    local limit_w = BODY_W - 235
    for i = 1, 3 do
        local b = recent_chips[i]
        local rec = recent[i]
        if rec then
            b:SetText(rec.name)
            local w = min(110, max(54, (b:GetFontString():GetStringWidth() or 40) + 16))
            if used_w + w + 4 <= limit_w then
                b:SetWidth(w)
                b:ClearAllPoints()
                b:SetPoint('LEFT', prev, 'RIGHT', 4, 0)
                gui.style_choice(b, rec.item_key == active_item_key)
                b:SetScript('OnClick', function()
                    active_item_key = rec.item_key
                    refresh()
                end)
                b:Show()
                prev = b
                used_w = used_w + w + 4
            else
                b:Hide()
            end
        else
            b:Hide()
        end
    end

    local fol = follow_enabled()
    follow_btn:SetText(fol and 'Following AH selection' or 'Pinned (locked)')
    gui.style_choice(follow_btn, fol)
    gui.style_choice(range_14, price_range == 14)
    gui.style_choice(range_30, price_range == 30)
    gui.style_choice(ov_usual, show_usual)
    gui.style_choice(ov_avg, show_avg_buy)
    gui.style_choice(ov_vol, show_volume)

    hide_chart_tip()
    aux.wipe(current_series_pts)

    if not active_item_key then
        item_icon_tex:SetTexture(nil)
        item_title:SetText('Select or search an item')
        item_sub:SetText('Run a Full scan, click a Search/Post row, or type an item name above.')
        pkpi_market.title:SetText("Today's Market")
        pkpi_market.value:SetText('-')
        pkpi_usual.title:SetText(format('Usual (%dd)', price_range))
        pkpi_usual.value:SetText('-')
        pkpi_minmax.title:SetText(format('%dd Low / High', price_range))
        pkpi_minmax.value:SetText('-')
        pkpi_avgbuy.title:SetText('Your Avg Buy')
        pkpi_avgbuy.value:SetText('-')
        for i = 1, MAX_BARS do
            chart_bars[i]:Hide()
            chart_dots[i]:Hide()
            chart_slices[i]:Hide()
        end
        for i = 1, MAX_BARS - 1 do chart_lines[i]:Hide() end
        usual_ref:Hide()
        avg_ref:Hide()
        chart_empty:Show()
        recent_title:SetText('Your recent trades')
        recent_listing:SetData{}
        recent_empty:Show()
        return
    end

    local disp_name, disp_q, disp_tex, disp_cat = ledger.resolve_display(active_item_key)
    local exp_n, canc_n = ledger.item_counts(active_item_key)
    item_icon_tex:SetTexture(disp_tex or [[Interface\Icons\INV_Misc_QuestionMark]])
    item_title:SetText(quality_text(disp_name, disp_q))
    item_sub:SetText(format('%s  |  Expired: %d  |  Cancelled: %d', disp_cat ~= '' and disp_cat or 'Auctionable item', exp_n, canc_n))

    local series = history.daily_series(active_item_key, price_range)
    local avg_buy, owned_qty = ledger.smart_avg_buy(active_item_key)
    local usual_val = history.value(active_item_key)
    local latest_val = history.latest(active_item_key)

    local low_all, high_all, max_units = nil, nil, 1
    for _, pt in ipairs(series) do
        low_all = (not low_all or pt.low < low_all) and pt.low or low_all
        high_all = (not high_all or pt.market > high_all) and pt.market or high_all
        if (pt.units or 0) > max_units then
            max_units = pt.units
        end
    end

    local today_mkt = latest_val or (#series > 0 and series[#series].market or nil)
    pkpi_market.title:SetText("Today's Market")
    if today_mkt and usual_val and usual_val > 0 then
        local pct = aux.round(today_mkt / usual_val * 100)
        pkpi_market.value:SetText(fmt_money(today_mkt) .. ' (' .. gui.percentage_historical(pct) .. ')')
    elseif today_mkt then
        pkpi_market.value:SetText(fmt_money(today_mkt))
    else
        pkpi_market.value:SetText(aux.color.label.disabled('-'))
    end

    pkpi_usual.title:SetText(format('Usual (%dd)', price_range))
    pkpi_usual.value:SetText(usual_val and fmt_money(usual_val) or aux.color.label.disabled('-'))

    pkpi_minmax.title:SetText(format('%dd Low / High', price_range))
    if low_all and high_all then
        pkpi_minmax.value:SetText(fmt_money(low_all) .. ' / ' .. fmt_money(high_all))
    else
        pkpi_minmax.value:SetText(aux.color.label.disabled('-'))
    end

    pkpi_avgbuy.title:SetText('Your Avg Buy')
    if avg_buy then
        pkpi_avgbuy.value:SetText(fmt_money(avg_buy) .. aux.color.label.enabled(format(' (own %s)', fmt_count(owned_qty))))
    else
        pkpi_avgbuy.value:SetText(aux.color.label.disabled(format('- (own %s)', fmt_count(owned_qty))))
    end

    -- Draw chart
    local n = min(MAX_BARS, #series)
    for i = 1, MAX_BARS do
        chart_bars[i]:Hide()
        chart_dots[i]:Hide()
        chart_slices[i]:Hide()
    end
    for i = 1, MAX_BARS - 1 do
        chart_lines[i]:Hide()
    end
    usual_ref:Hide()
    avg_ref:Hide()

    if n == 0 then
        for i = 1, 3 do
            grid_lines[i]:Hide()
            y_labels[i]:SetText('')
            x_labels[i]:SetText('')
        end
        chart_empty:Show()
    else
        chart_empty:Hide()
        local pw = plot:GetWidth() or PLOT_W
        if pw < 50 then pw = PLOT_W end
        local ph = plot:GetHeight() or PLOT_H
        if ph < 50 then ph = PLOT_H end

        local min_p = low_all or series[1].market
        local max_p = high_all or series[1].market
        if show_usual and usual_val then
            min_p = min(min_p, usual_val)
            max_p = max(max_p, usual_val)
        end
        if show_avg_buy and avg_buy then
            min_p = min(min_p, avg_buy)
            max_p = max(max_p, avg_buy)
        end
        local pad_p = max(1, floor((max_p - min_p) * .14 + .5))
        min_p = max(0, min_p - pad_p)
        max_p = max_p + pad_p
        if max_p <= min_p then
            max_p = min_p + 1
        end

        local bar_w = min(22, max(4, floor((pw / max(n, 1)) * .5)))
        local x_pad = min(14, bar_w * .5 + 2)
        local function y_of(v)
            return ((v - min_p) / (max_p - min_p)) * ph
        end
        local function x_of(idx)
            if n == 1 then
                return pw * .5
            end
            return x_pad + ((idx - 1) / (n - 1)) * (pw - x_pad * 2)
        end

        local ticks = {min_p, floor((min_p + max_p) * .5 + .5), max_p}
        for i = 1, 3 do
            local gy = y_of(ticks[i])
            grid_lines[i]:ClearAllPoints()
            grid_lines[i]:SetPoint('BOTTOMLEFT', plot, 'BOTTOMLEFT', 0, gy)
            grid_lines[i]:SetWidth(pw)
            grid_lines[i]:Show()
            y_labels[i]:ClearAllPoints()
            y_labels[i]:SetPoint('RIGHT', plot, 'BOTTOMLEFT', -6, gy)
            y_labels[i]:SetText(fmt_short(ticks[i]))
        end

        if show_usual and usual_val then
            local uy = y_of(usual_val)
            usual_ref:ClearAllPoints()
            usual_ref:SetPoint('BOTTOMLEFT', plot, 'BOTTOMLEFT', 0, uy)
            usual_ref:SetWidth(pw)
            usual_ref:Show()
        end
        if show_avg_buy and avg_buy then
            local ay = y_of(avg_buy)
            avg_ref:ClearAllPoints()
            avg_ref:SetPoint('BOTTOMLEFT', plot, 'BOTTOMLEFT', 0, ay)
            avg_ref:SetWidth(pw)
            avg_ref:Show()
        end

        local start_idx = #series - n + 1
        local slice_w = pw / max(n, 1)

        for i = 1, n do
            local src = series[start_idx + i - 1]
            local px, py = x_of(i), y_of(src.market)
            current_series_pts[i] = {
                px = px,
                py = py,
                age = src.age,
                market = src.market,
                low = src.low,
                units = src.units or 0,
            }
            if show_volume and (src.units or 0) > 0 then
                local bh = max(2, (src.units / max_units) * (ph * .28))
                local bar = chart_bars[i]
                bar:ClearAllPoints()
                bar:SetPoint('BOTTOMLEFT', plot, 'BOTTOMLEFT', px - bar_w * .5, 0)
                bar:SetSize(bar_w, bh)
                bar:Show()
            end
            local dot = chart_dots[i]
            dot:ClearAllPoints()
            dot:SetPoint('CENTER', plot, 'BOTTOMLEFT', px, py)
            dot:Show()

            local sl = chart_slices[i]
            sl:ClearAllPoints()
            sl:SetPoint('BOTTOMLEFT', plot, 'BOTTOMLEFT', max(0, px - slice_w * .5), 0)
            sl:SetSize(slice_w, ph)
            sl:Show()

            if i > 1 then
                local prev_pt = current_series_pts[i - 1]
                local seg = chart_lines[i - 1]
                if seg.SetStartPoint then
                    seg:SetStartPoint('BOTTOMLEFT', plot, prev_pt.px, prev_pt.py)
                    seg:SetEndPoint('BOTTOMLEFT', plot, px, py)
                    seg:Show()
                else
                    seg:ClearAllPoints()
                    seg:SetPoint('BOTTOMLEFT', plot, 'BOTTOMLEFT', min(prev_pt.px, px), (prev_pt.py + py) * .5)
                    seg:SetSize(max(1, abs(px - prev_pt.px)), 2)
                    seg:Show()
                end
            end
        end

        local x_idxs = {1, max(1, floor((n + 1) / 2)), n}
        for i = 1, 3 do
            local idx = x_idxs[i]
            local pt = current_series_pts[idx]
            x_labels[i]:ClearAllPoints()
            if i == 1 then
                x_labels[i]:SetPoint('TOPLEFT', plot, 'BOTTOMLEFT', 0, -5)
            elseif i == 3 then
                x_labels[i]:SetPoint('TOPRIGHT', plot, 'BOTTOMRIGHT', 0, -5)
            else
                x_labels[i]:SetPoint('TOP', plot, 'BOTTOMLEFT', pt.px, -5)
            end
            if (i == 2 and n < 3) or (i == 3 and n < 2) then
                x_labels[i]:SetText('')
            else
                x_labels[i]:SetText(fmt_day_label(pt.age))
            end
        end
    end

    -- Recent trades for active item
    recent_title:SetText('Your recent trades for ' .. disp_name)
    local tx_rows = ledger.transactions{item_key = active_item_key}
    local recent_out = {}
    for i = 1, min(20, #tx_rows) do
        local tx = tx_rows[i]
        tinsert(recent_out, {
            cols = {
                {value = aux.color.label.enabled(fmt_tx_time(tx.ts))},
                {value = tx.kind == 'S' and aux.color.positive('Sale') or aux.color.negative('Buy')},
                {value = fmt_count(tx.qty)},
                {value = fmt_money(tx.unit)},
                {value = fmt_money(tx.total)},
                {value = tx.profit and fmt_money(tx.profit, true) or aux.color.label.disabled('-')},
            },
        })
    end
    recent_listing:SetData(recent_out)
    set_shown(recent_empty, #recent_out == 0)
end

-- Shared refresh and public API

function refresh()
    if realm_label then
        local rk = aux.realm_key and aux.realm_key() or ''
        local fac = UnitFactionGroup and UnitFactionGroup('player') or ''
        realm_label:SetText(rk ~= '' and (rk .. (fac ~= '' and (' | ' .. fac) or '')) or fac)
    end

    local on_ledger = active_tab == 'ledger'
    set_shown(ledger_panel, on_ledger)
    set_shown(price_panel, not on_ledger)

    if on_ledger then
        tab_ledger_btn.label:SetTextColor(aux.color.accent.background())
        tab_ledger_btn.indicator:Show()
        tab_price_btn.label:SetTextColor(aux.color.label.enabled())
        tab_price_btn.indicator:Hide()
    else
        tab_price_btn.label:SetTextColor(aux.color.accent.background())
        tab_price_btn.indicator:Show()
        tab_ledger_btn.label:SetTextColor(aux.color.label.enabled())
        tab_ledger_btn.indicator:Hide()
    end

    set_shown(clear_btn, on_ledger)
    footer_right:ClearAllPoints()
    if on_ledger then
        set_shown(back_btn, false)
        footer_left:SetText("Click any row to open that item's Price History chart.")
        footer_right:SetPoint('RIGHT', clear_btn, 'LEFT', -10, 0)
        footer_right:SetText('Auto-trims after 180 days')
        refresh_ledger()
    else
        footer_left:SetText('Hover the chart for daily Market, Low, and Supply. Toggle Follow selection to lock.')
        footer_right:SetPoint('RIGHT', win, 'BOTTOMRIGHT', -PAD, BOT_H / 2)
        footer_right:SetText("Tooltip 'Your Avg Buy': off by default in Settings")
        refresh_price()
    end
end
M.refresh = refresh

win:SetScript('OnShow', function()
    restore_window_pos(win)
    if aux.update_history_button then
        aux.update_history_button(true)
    end
    refresh()
end)

win:SetScript('OnHide', function()
    hide_search_dropdown()
    hide_chart_tip()
    if aux.update_history_button then
        aux.update_history_button(false)
    end
end)

function M.open(tab_name)
    if not win:IsShown() then
        -- Opening History from closed always starts on Ledger unless caller passes another tab.
        active_tab = tab_name == 'price' and 'price' or 'ledger'
        from_ledger = false
        win:Show()
    else
        if tab_name == 'price' or tab_name == 'ledger' then
            active_tab = tab_name
            if active_tab == 'ledger' then
                from_ledger = false
            end
        end
        refresh()
    end
end

function M.open_item(item_key, came_from_ledger)
    if type(item_key) == 'string' and item_key ~= '' then
        active_item_key = item_key
    end
    active_tab = 'price'
    from_ledger = came_from_ledger and true or false
    if not win:IsShown() then
        win:Show()
    else
        refresh()
    end
end

function M.close()
    win:Hide()
end

function M.is_shown()
    return win:IsShown() and true or false
end

function M.toggle()
    if win:IsShown() then
        win:Hide()
    else
        open('ledger')
    end
end

function M.on_ah_selection(item_key)
    if type(item_key) ~= 'string' or item_key == '' then
        return
    end
    if win:IsShown() and active_tab == 'price' and follow_enabled() and active_item_key ~= item_key then
        active_item_key = item_key
        refresh()
    end
end

function aux.event.AUX_LOADED()
    ledger.on_change(function()
        if win:IsShown() then
            refresh()
        end
    end)
end
