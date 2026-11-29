-- GiveMenu for Incursion Red River (UE4SS Lua)
-- A mouse + keyboard item menu: drag it anywhere, click a category, click an item, set the amount, click GIVE.
-- Items land in your stash.
--
-- Giving: GeneralGameInstance:AddItem(row, count), the call behind the game's "AddItem" console command.
-- "row" is a row of the shop table DT_Vendor_Old (Scripts/items.lua, made by tools/gen_items.py). That call puts
-- the whole count in ONE slot past the stack limit, so big amounts are given one stack per call.
--
-- Window: plain UMG pieces (CanvasPanel, Border, TextBlock) inside the game's W_IRR_CurrencyText widget, the
-- base MenuTrucchi (Nexus 350) uses. Every piece has a fixed place and size, so mouse hits are simple
-- rectangle checks. Mouse: UE4SS LEFT_MOUSE_BUTTON keybind + WidgetLayoutLibrary:GetMousePositionOnViewport.
-- Nothing here reads FText back from the game.

local MOD = "GiveMenu"
local function log(s) print("[" .. MOD .. "] " .. tostring(s) .. "\n") end

-- ── files ───────────────────────────────────────────────────────────────
local SCRIPTS = ((debug.getinfo(1, "S").source or ""):sub(2):gsub("\\", "/"):match("^(.*)/[^/]*$")) or "."
local MODDIR = SCRIPTS:match("^(.*)/Scripts$") or SCRIPTS

local function loadLua(name)
    local ok, v = pcall(dofile, SCRIPTS .. "/" .. name)
    if ok and type(v) == "table" then return v end
    log("could not load " .. name .. ": " .. tostring(v))
    return nil
end

local CFG = loadLua("config.lua") or {}
CFG.open_key = CFG.open_key or "F9"
if CFG.block_game_input == nil then CFG.block_game_input = true end
CFG.font_size = tonumber(CFG.font_size) or 15
CFG.x, CFG.y = tonumber(CFG.x) or 80, tonumber(CFG.y) or 80
CFG.max_amount = math.max(1, tonumber(CFG.max_amount) or 9999999)
CFG.max_calls = math.max(1, tonumber(CFG.max_calls) or 300)
CFG.recent_size = math.max(1, tonumber(CFG.recent_size) or 20)

local ITEMS = loadLua("items.lua") or {}

local function norm(s) return (tostring(s or ""):lower():gsub("[^%w]", "")) end
for _, it in ipairs(ITEMS) do it.key = norm(it.n) .. " " .. norm(it.r) .. " " .. norm(it.c) end

local CATS = { "All", "Recent" }
do
    local seen = {}
    for _, it in ipairs(ITEMS) do
        if not seen[it.c] then seen[it.c] = true; CATS[#CATS + 1] = it.c end
    end
end
local BY_ROW = {}
for _, it in ipairs(ITEMS) do BY_ROW[it.r] = it end

-- ── small saved files ───────────────────────────────────────────────────
local RECENT_FILE, POS_FILE = MODDIR .. "/recent.txt", MODDIR .. "/position.txt"
local RECENT = {}
do
    local f = io.open(RECENT_FILE, "r")
    if f then
        for line in f:lines() do
            if BY_ROW[line] and #RECENT < CFG.recent_size then RECENT[#RECENT + 1] = line end
        end
        f:close()
    end
end
local function pushRecent(row)
    for i = #RECENT, 1, -1 do if RECENT[i] == row then table.remove(RECENT, i) end end
    table.insert(RECENT, 1, row)
    while #RECENT > CFG.recent_size do table.remove(RECENT) end
    local f = io.open(RECENT_FILE, "w")
    if f then f:write(table.concat(RECENT, "\n")); f:close() end
end
local function loadPos()
    local f = io.open(POS_FILE, "r")
    if not f then return CFG.x, CFG.y end
    local s = f:read("*a") or ""; f:close()
    local x, y = s:match("(-?%d+)%s+(-?%d+)")
    return tonumber(x) or CFG.x, tonumber(y) or CFG.y
end
local function savePos(x, y)
    local f = io.open(POS_FILE, "w")
    if f then f:write(string.format("%d %d", math.floor(x), math.floor(y))); f:close() end
end

-- ── helpers ─────────────────────────────────────────────────────────────
local function valid(o)
    local ok, v = pcall(function() return o ~= nil and o:IsValid() end)
    return ok and v == true
end
local function inGame(f)
    ExecuteInGameThread(function()
        local ok, e = pcall(f)
        if not ok then log("error: " .. tostring(e)) end
    end)
end
local function later(ms, f)
    ExecuteInGameThreadWithDelay(ms, function()
        local ok, e = pcall(f)
        if not ok then log("error: " .. tostring(e)) end
    end)
end
local function playerController()
    for _, pc in ipairs(FindAllOf("PlayerController") or {}) do
        local isLocal = false
        pcall(function() isLocal = pc:IsLocalController() end)
        if valid(pc) and isLocal then return pc end
    end
    return nil
end
local function fmt(n)
    local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (s:gsub("^,", ""))
end
local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end

-- ── layout (panel-local units) ──────────────────────────────────────────
local W, H = 800, 640
local ROWS = 14                     -- list rows and category rows
local ROW_H, ROW_Y = 28, 92         -- row height / first row
local SIDE_W = 176                  -- category column
local LIST_X = 12 + SIDE_W + 10
local SCROLL_W = 34
local LIST_W = W - LIST_X - 12 - SCROLL_W - 6
local BOTTOM_Y = ROW_Y + ROWS * ROW_H + 8

local C = {
    bg = { 0.030, 0.035, 0.030, 0.95 },
    title = { 0.10, 0.12, 0.09, 1 }, titleHot = { 0.15, 0.18, 0.12, 1 },
    field = { 0.07, 0.08, 0.07, 1 }, fieldFocus = { 0.15, 0.19, 0.12, 1 },
    btn = { 0.15, 0.17, 0.14, 1 }, btnHot = { 0.25, 0.29, 0.21, 1 },
    give = { 0.20, 0.38, 0.15, 1 }, giveHot = { 0.29, 0.52, 0.21, 1 },
    close = { 0.38, 0.11, 0.09, 1 }, closeHot = { 0.58, 0.16, 0.12, 1 },
    row = { 0, 0, 0, 0 }, rowHot = { 1, 1, 1, 0.07 }, rowSel = { 0.30, 0.37, 0.19, 0.95 },
    text = { 0.92, 0.94, 0.88, 1 }, dim = { 0.60, 0.64, 0.56, 1 }, accent = { 0.86, 0.92, 0.55, 1 },
    good = { 0.62, 0.92, 0.50, 1 }, bad = { 0.96, 0.55, 0.45, 1 },
}

-- ── state ───────────────────────────────────────────────────────────────
local S = {
    panel = nil, pc = nil, wbl = nil, wll = nil, canvas = nil,
    E = {}, order = {},                 -- elements by name, hit-test order
    px = 0, py = 0,                     -- panel position (viewport units)
    query = "", cat = 1, sel = 1, top = 1, list = {},
    focus = "search",                   -- "search" | "amount"
    amountStr = "1", amountFresh = true,
    msg = "Type to search, click an item, set the amount, click GIVE.", msgColor = "dim",
    hover = nil, drag = nil, loop = nil, tick = 0,
    lastClickRow = nil, lastClickTick = -100,
    stackCache = {},
    inputBlocked = false, cursorWas = nil,
}

local function amount()
    return clamp(math.floor(tonumber(S.amountStr) or 1), 1, CFG.max_amount)
end
local function setAmount(n)
    S.amountStr = tostring(clamp(math.floor(n), 1, CFG.max_amount))
    S.amountFresh = false
end

local function rebuild()
    local cat = CATS[S.cat]
    local words = {}
    for w in S.query:gmatch("%S+") do
        local n = norm(w)
        if n ~= "" then words[#words + 1] = n end
    end
    local src = ITEMS
    if cat == "Recent" then
        src = {}
        for _, row in ipairs(RECENT) do src[#src + 1] = BY_ROW[row] end
    end
    local function collect(match)
        local out = {}
        for _, it in ipairs(src) do
            if cat == "All" or cat == "Recent" or it.c == cat then
                local hit = true
                for _, w in ipairs(words) do
                    if not match(it, w) then hit = false; break end
                end
                if hit then out[#out + 1] = it end
            end
        end
        return out
    end
    local out = collect(function(it, w) return it.key:find(w, 1, true) ~= nil end)
    if #out == 0 and #words > 0 then
        -- nothing found: letters in order with gaps ("545bp" -> "5.45x39 BP")
        out = collect(function(it, w) return it.key:find(w:gsub(".", "%0.-"), 1) ~= nil end)
    end
    S.list = out
    S.sel = clamp(S.sel, 1, math.max(1, #out))
    S.top = clamp(S.top, 1, math.max(1, #out - ROWS + 1))
end

local function ensureVisible()
    if S.sel < S.top then S.top = S.sel end
    if S.sel > S.top + ROWS - 1 then S.top = S.sel - ROWS + 1 end
    S.top = clamp(S.top, 1, math.max(1, #S.list - ROWS + 1))
end

-- ── item stack size (read once per item from its definition) ────────────
local KNOWN_STACK = { Cash = 100000, MarkedCoin = 500 }
local function findDef(it)
    local d = StaticFindObject(it.d)
    return valid(d) and d or nil
end
local function stackSize(it, def)
    if S.stackCache[it.r] then return S.stackCache[it.r] end
    def = def or findDef(it)
    if not def then return nil end
    local can, max
    pcall(function() can = def.ItemProperties.CanStack end)
    pcall(function() max = def.ItemProperties.MaxStack end)
    local n
    if can == false then n = 1
    elseif type(max) == "number" and max >= 1 then n = math.floor(max)
    else n = KNOWN_STACK[it.r] or 1 end
    S.stackCache[it.r] = n
    return n
end

-- ── giving ──────────────────────────────────────────────────────────────
local function give(it, count)
    local gi = FindFirstOf("GeneralGameInstance")
    if not valid(gi) then return false, "Game not ready yet." end
    local def = findDef(it)   -- an item from a mod you don't have is refused (no broken items)
    if not def then return false, it.n .. " is not in your game (item from a mod you don't have?)" end
    local per = math.max(1, stackSize(it, def) or 1)
    local left, calls, given = count, 0, 0
    while left > 0 and calls < CFG.max_calls do
        local k = math.min(left, per)
        local ok = pcall(function() gi:AddItem(FName(it.r), k) end)
        if not ok then break end
        given, left, calls = given + k, left - k, calls + 1
    end
    if given == 0 then return false, "The game refused " .. it.n .. "." end
    pushRecent(it.r)
    log(string.format("gave %s (%s) x%d in %d call(s)", it.n, it.r, given, calls))
    if given < count then
        return true, string.format("Gave %s x%s (stopped at %d stacks, see max_calls).", it.n, fmt(given), CFG.max_calls)
    end
    return true, string.format("Gave %s x%s  ->  in your stash.", it.n, fmt(given))
end

local function isOpen() return valid(S.panel) and valid(S.canvas) end
local refresh   -- forward

local function giveSelected()
    local it = S.list[S.sel]
    if not it then S.msg, S.msgColor = "Pick an item first.", "bad"; refresh(); return end
    local ok, m = give(it, amount())
    S.msg, S.msgColor = m, ok and "good" or "bad"
    if CATS[S.cat] == "Recent" then rebuild() end
    refresh()
end

-- ── building the window ─────────────────────────────────────────────────
local function construct(clsName, outer)
    local cls = StaticFindObject("/Script/UMG." .. clsName)
    if not valid(cls) then return nil end
    local o
    pcall(function() o = StaticConstructObject(cls, outer) end)
    return valid(o) and o or nil
end

local BASE = "/Game/Blueprints/UICore/Widgets/SocialTab/W_IRR_CurrencyText"
local function baseClass()
    local name = BASE:match("([^/]+)$")
    local path = BASE .. "." .. name .. "_C"
    local c = StaticFindObject(path)
    if valid(c) then return c end
    local arh = StaticFindObject("/Script/AssetRegistry.Default__AssetRegistryHelpers")   -- LoadAsset can freeze here
    if valid(arh) then
        pcall(function() c = arh:GetAsset({ PackageName = FName(BASE), AssetName = FName(name .. "_C") }) end)
        if valid(c) then return c end
    end
    return nil
end

local function styleText(t, size, color)
    pcall(function()
        local f = S.font
        f.Size = size
        t:SetFont(f)
    end)
    pcall(function() t:SetColorAndOpacity({ SpecifiedColor = { R = color[1], G = color[2], B = color[3], A = color[4] }, ColorUseRule = 0 }) end)
end

-- one rectangle: a Border (background) with a TextBlock in it
-- opts: color, hot (hover color), size, halign (1 left, 2 center), click(lx, ly), textColor
local function addBox(name, x, y, w, h, opts)
    local tree = S.panel.WidgetTree
    local b = construct("Border", tree)
    if not b then error("could not create Border") end
    local t = construct("TextBlock", tree)
    if not t then error("could not create TextBlock") end
    pcall(function() b:SetPadding({ Left = 8, Top = 2, Right = 8, Bottom = 2 }) end)
    pcall(function() b:SetHorizontalAlignment(opts.halign or 1) end)
    pcall(function() b:SetVerticalAlignment(2) end)
    pcall(function() b:SetClipping(1) end)
    b:SetContent(t)
    local slot = S.canvas:AddChildToCanvas(b)
    slot:SetPosition({ X = x, Y = y })
    slot:SetSize({ X = w, Y = h })
    styleText(t, opts.size or CFG.font_size, opts.textColor or C.text)
    local e = { name = name, x = x, y = y, w = w, h = h, b = b, t = t, base = opts.color or C.row, hot = opts.hot,
                click = opts.click, txt = nil, col = nil, tcol = nil }
    S.E[name] = e
    table.insert(S.order, 1, e)     -- later boxes sit on top: hit-tested first
    return e
end

local function setText(e, s)
    if e and e.txt ~= s then
        e.txt = s
        pcall(function() e.t:SetText(FText(s)) end)
    end
end
local function setColor(e, c)
    if e and e.col ~= c then
        e.col = c
        pcall(function() e.b:SetBrushColor({ R = c[1], G = c[2], B = c[3], A = c[4] }) end)
    end
end
local function setTextColor(e, c)
    if e and e.tcol ~= c then
        e.tcol = c
        pcall(function() e.t:SetColorAndOpacity({ SpecifiedColor = { R = c[1], G = c[2], B = c[3], A = c[4] }, ColorUseRule = 0 }) end)
    end
end

-- ── input mode / cursor while open ──────────────────────────────────────
local function blockInput(on)
    local pc, wbl = S.pc, S.wbl
    if not (valid(pc) and valid(wbl)) then return end
    if on then
        pcall(function() S.cursorWas = pc.bShowMouseCursor end)
        pcall(function() pc.bShowMouseCursor = true end)
        if CFG.block_game_input then
            local ok = pcall(function() wbl:SetInputMode_UIOnlyEx(pc, S.panel, 0, true) end)
            if not ok then
                pcall(function() pc:SetIgnoreMoveInput(true) end)
                pcall(function() pc:SetIgnoreLookInput(true) end)
            end
        else
            pcall(function() wbl:SetInputMode_GameAndUIEx(pc, S.panel, 0, false, false) end)
        end
        S.inputBlocked = true
    elseif S.inputBlocked then
        local cursor = S.cursorWas == true
        pcall(function() pc.bShowMouseCursor = cursor end)
        if cursor then
            pcall(function() wbl:SetInputMode_GameAndUIEx(pc, nil, 0, false, true) end)
        else
            pcall(function() wbl:SetInputMode_GameOnly(pc, true) end)
        end
        pcall(function() pc:ResetIgnoreMoveInput() end)
        pcall(function() pc:ResetIgnoreLookInput() end)
        S.inputBlocked = false
    end
end

-- ── mouse ───────────────────────────────────────────────────────────────
local function mouse()      -- viewport units, same space as SetPositionInViewport(..., false)
    local x, y
    pcall(function()
        local m = S.wll:GetMousePositionOnViewport(S.pc)
        x, y = m.X, m.Y
    end)
    return x, y
end
local function viewportSize()
    local w, h
    pcall(function()
        local vs = S.wll:GetViewportSize(S.pc)
        local sc = S.wll:GetViewportScale(S.pc)
        if sc and sc > 0 then w, h = vs.X / sc, vs.Y / sc end
    end)
    return w or 1920, h or 1080
end
local function mouseDown()  -- nil when the game can't tell us (then dragging is click-to-pick, click-to-drop)
    local down
    pcall(function() down = S.pc:IsInputKeyDown({ KeyName = FName("LeftMouseButton") }) end)
    if type(down) ~= "boolean" then return nil end
    return down
end
local function hitTest(lx, ly)
    for _, e in ipairs(S.order) do
        if e.click and lx >= e.x and lx < e.x + e.w and ly >= e.y and ly < e.y + e.h then return e end
    end
    return nil
end
local function movePanel(x, y)
    local vw, vh = viewportSize()
    S.px = clamp(x, -W + 120, vw - 120)      -- keep at least part of the title bar on screen
    S.py = clamp(y, 0, vh - 40)
    pcall(function() S.panel:SetPositionInViewport({ X = S.px, Y = S.py }, false) end)
end

-- ── drawing ─────────────────────────────────────────────────────────────
refresh = function()
    if not isOpen() then return end
    local E = S.E
    local hov = S.hover and S.hover.name or nil
    local function hot(e) return e and (hov == e.name or (S.drag and e.name == "title")) end

    -- buttons / fields
    for _, e in ipairs(S.order) do
        if e.hot then setColor(e, hot(e) and e.hot or e.base) end
    end

    -- search + amount fields
    local caret = (S.tick % 30 < 18) and "|" or " "
    setText(E.search, "Search:  " .. S.query .. (S.focus == "search" and caret or ""))
    setColor(E.search, S.focus == "search" and C.fieldFocus or (hov == "search" and C.btn or C.field))
    setText(E.amount, fmt(amount()) .. (S.focus == "amount" and caret or ""))
    setColor(E.amount, S.focus == "amount" and C.fieldFocus or (hov == "amount" and C.btn or C.field))

    -- categories
    for i = 1, ROWS do
        local e = E["cat" .. i]
        local name = CATS[i]
        setText(e, name or "")
        if i == S.cat then setColor(e, C.rowSel); setTextColor(e, C.accent)
        else setColor(e, (hov == e.name and name) and C.rowHot or C.row); setTextColor(e, C.text) end
    end

    -- list
    ensureVisible()
    local all = CATS[S.cat] == "All" or CATS[S.cat] == "Recent"
    for i = 1, ROWS do
        local e = E["row" .. i]
        local idx = S.top + i - 1
        local it = S.list[idx]
        if it then
            setText(e, it.n .. (all and ("      " .. it.c) or ""))
            if idx == S.sel then setColor(e, C.rowSel) else setColor(e, hov == e.name and C.rowHot or C.row) end
        else
            setText(e, (i == 1) and ((CATS[S.cat] == "Recent" and S.query == "") and "Nothing given yet." or "No items match.") or "")
            setColor(e, C.row)
        end
        setTextColor(e, it and C.text or C.dim)
    end
    local n = #S.list
    setText(E.count, n == 0 and "0 items" or string.format("%d-%d of %d", S.top, math.min(n, S.top + ROWS - 1), n))

    -- selected item
    local it = S.list[S.sel]
    if it then
        local st = stackSize(it)
        setText(E.selected, it.n .. "   ·   " .. it.c .. (st and ("   ·   stack " .. fmt(st)) or "   ·   not in your game"))
        setTextColor(E.selected, st and C.accent or C.bad)
    else
        setText(E.selected, "No item selected")
        setTextColor(E.selected, C.dim)
    end
    setText(E.status, S.msg)
    setTextColor(E.status, C[S.msgColor] or C.dim)
end

-- ── actions used by clicks and keys ─────────────────────────────────────
local function closePanel()
    if S.loop then pcall(CancelDelayedAction, S.loop); S.loop = nil end
    blockInput(false)
    if valid(S.panel) then pcall(function() S.panel:RemoveFromParent() end) end
    S.panel, S.canvas, S.E, S.order, S.hover, S.drag = nil, nil, {}, {}, nil, nil
end
local function selectIndex(i)
    if #S.list == 0 then return end
    S.sel = clamp(i, 1, #S.list)
    ensureVisible()
    refresh()
end
local function scroll(d)
    S.top = clamp(S.top + d, 1, math.max(1, #S.list - ROWS + 1))
    if S.sel < S.top or S.sel > S.top + ROWS - 1 then S.sel = clamp(S.sel, S.top, math.min(#S.list, S.top + ROWS - 1)) end
    refresh()
end
local function setCat(i)
    S.cat = ((i - 1) % #CATS) + 1
    S.sel, S.top = 1, 1
    rebuild(); refresh()
end
local function focus(f)
    S.focus = f
    if f == "amount" then S.amountFresh = true end
    refresh()
end
local function addAmount(d)
    setAmount(amount() + d)
    refresh()
end

-- ── open ────────────────────────────────────────────────────────────────
local function build()
    local function btn(name, x, y, w, h, label, onClick, color, hotColor)
        local e = addBox(name, x, y, w, h, { color = color or C.btn, hot = hotColor or C.btnHot, halign = 2, click = onClick })
        setText(e, label)
        return e
    end
    -- background (catches clicks so they do nothing)
    addBox("bg", 0, 0, W, H, { color = C.bg, click = function() end })
    -- title bar: drag to move
    local t = addBox("title", 0, 0, W, 38, { color = C.title, hot = C.titleHot, size = CFG.font_size + 2, textColor = C.accent,
        click = function(lx, ly)
            local mx, my = mouse()
            if mx then S.drag = { dx = mx - S.px, dy = my - S.py, ticks = 0, sticky = false } end
        end })
    setText(t, "ITEM MENU      drag here to move")
    btn("close", W - 44, 5, 38, 28, "X", function() closePanel() end, C.close, C.closeHot)

    -- search
    addBox("search", 12, 48, W - 24 - 96, 34, { color = C.field, click = function() focus("search") end })
    btn("clear", W - 12 - 90, 48, 90, 34, "Clear", function()
        S.query = ""; S.sel, S.top = 1, 1; focus("search"); rebuild(); refresh()
    end)

    -- categories
    for i = 1, ROWS do
        local idx = i
        addBox("cat" .. i, 12, ROW_Y + (i - 1) * ROW_H, SIDE_W, ROW_H - 2, {
            color = C.row, click = function() if CATS[idx] then setCat(idx) end end })
    end

    -- list rows (click = select, click the selected row again quickly = give)
    for i = 1, ROWS do
        local r = i
        addBox("row" .. i, LIST_X, ROW_Y + (i - 1) * ROW_H, LIST_W, ROW_H - 2, { color = C.row, click = function()
            local idx = S.top + r - 1
            if not S.list[idx] then return end
            local double = (S.lastClickRow == idx and S.tick - S.lastClickTick <= 12)
            S.lastClickRow, S.lastClickTick = idx, S.tick
            selectIndex(idx)
            if double then giveSelected() end
        end })
    end
    -- scroll buttons + count
    local half = math.floor(ROWS * ROW_H / 2)
    btn("up", W - 12 - SCROLL_W, ROW_Y, SCROLL_W, half - 3, "^", function() scroll(-ROWS) end)
    btn("down", W - 12 - SCROLL_W, ROW_Y + half + 1, SCROLL_W, half - 3, "v", function() scroll(ROWS) end)

    -- selected item + count
    addBox("selected", 12, BOTTOM_Y, W - 24 - 150, 30, { color = C.row, size = CFG.font_size + 1, textColor = C.accent })
    addBox("count", W - 12 - 150, BOTTOM_Y, 150, 30, { color = C.row, halign = 3, textColor = C.dim })

    -- amount row
    local ay, ah = BOTTOM_Y + 36, 38
    local lbl = addBox("amountLabel", 12, ay, 82, ah, { color = C.row, textColor = C.dim })
    setText(lbl, "Amount")
    local x = 96
    local function abtn(name, w, label, f) btn(name, x, ay, w, ah, label, f); x = x + w + 4 end
    abtn("m10", 48, "-10", function() addAmount(-10) end)
    abtn("m1", 40, "-1", function() addAmount(-1) end)
    addBox("amount", x, ay, 130, ah, { color = C.field, halign = 2, size = CFG.font_size + 2, click = function() focus("amount") end })
    x = x + 134
    abtn("p1", 40, "+1", function() addAmount(1) end)
    abtn("p10", 48, "+10", function() addAmount(10) end)
    abtn("stack", 84, "1 stack", function()
        local it = S.list[S.sel]
        local st = it and stackSize(it)
        if st then setAmount(st); refresh() end
    end)
    abtn("x100", 56, "100", function() setAmount(100); refresh() end)
    btn("give", W - 12 - 150, ay, 150, ah, "GIVE", giveSelected, C.give, C.giveHot)

    -- status + hints
    addBox("status", 12, ay + ah + 8, W - 24, 26, { color = C.row, textColor = C.dim })
    local hint = addBox("hint", 12, ay + ah + 36, W - 24, 24, { color = C.row, size = CFG.font_size - 2, textColor = C.dim })
    setText(hint, "Type: search   Up/Down: pick   Enter / double-click: give   Tab: search <-> amount   +/-: amount   Esc: close")
end

local function tick()
    if not isOpen() then
        if S.loop then pcall(CancelDelayedAction, S.loop); S.loop = nil end
        blockInput(false)
        return
    end
    S.tick = S.tick + 1
    local mx, my = mouse()
    if S.drag and mx then
        local d = S.drag
        d.ticks = d.ticks + 1
        movePanel(mx - d.dx, my - d.dy)
        local down = mouseDown()
        if d.ticks == 1 and down ~= true then d.sticky = true end    -- quick click, or no button state: follow until next click
        if not d.sticky and down == false then S.drag = nil; savePos(S.px, S.py) end
    end
    local h = mx and hitTest(mx - S.px, my - S.py) or nil
    local caretFlip = (S.tick % 30 == 0) or (S.tick % 30 == 18)
    if h ~= S.hover or caretFlip or S.drag then
        S.hover = h
        refresh()
    end
end

local function openPanel()
    local pc = playerController()
    if not pc then log("no player yet: load into the hideout or a raid first"); return end
    local cls = baseClass()
    local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    local wll = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
    if not (cls and valid(wbl) and valid(wll)) then log("menu parts not found"); return end

    local panel = wbl:Create(pc, cls, pc)
    if not valid(panel) then log("could not create the menu"); return end
    local tree, proto = panel.WidgetTree, panel.FollowingNumbers
    if not (valid(tree) and valid(proto)) then log("menu base widget not as expected"); return end
    local canvas = construct("CanvasPanel", tree)
    if not canvas then log("could not create the menu canvas"); return end
    proto:RemoveFromParent()
    tree.RootWidget = canvas

    S.panel, S.canvas, S.pc, S.wbl, S.wll = panel, canvas, pc, wbl, wll
    S.font = proto.Font
    S.E, S.order, S.hover, S.drag = {}, {}, nil, nil

    local ok, err = pcall(build)
    if not ok then
        log("could not build the menu: " .. tostring(err))
        closePanel()
        return
    end

    panel:AddToViewport(10000)
    pcall(function() panel:SetAnchorsInViewport({ Minimum = { X = 0, Y = 0 }, Maximum = { X = 0, Y = 0 } }) end)
    pcall(function() panel:SetAlignmentInViewport({ X = 0, Y = 0 }) end)
    pcall(function() panel:SetDesiredSizeInViewport({ X = W, Y = H }) end)
    local x, y = loadPos()
    movePanel(x, y)

    rebuild()
    refresh()
    blockInput(true)
    later(150, function() if isOpen() then for _, e in pairs(S.E) do e.col = nil; e.tcol = nil end; refresh() end end)
    local okL, h = pcall(LoopInGameThreadWithDelay, 30, tick)
    if okL then S.loop = h else log("mouse loop unavailable (UE4SS 4.0 needed): keyboard only") end
end

-- ── keys ────────────────────────────────────────────────────────────────
local function whenOpen(f)
    return function()
        inGame(function() if isOpen() then f() end end)
    end
end
local function bind(keyName, mods, f)
    local k = Key[keyName]
    if k == nil then log("unknown key " .. keyName); return end
    if mods then RegisterKeyBind(k, mods, f) else RegisterKeyBind(k, f) end
end

local function typeChar(c)
    if S.focus == "amount" and c:match("%d") then
        local base = S.amountFresh and "" or S.amountStr
        S.amountFresh = false
        local s = (base .. c):gsub("^0+", "")
        if s == "" then s = "0" end
        if (tonumber(s) or 0) <= CFG.max_amount then S.amountStr = s end
        refresh()
        return
    end
    if S.focus == "amount" then S.focus = "search" end     -- a letter goes back to the search
    if #S.query >= 40 then return end
    S.query = S.query .. c
    S.sel, S.top = 1, 1
    rebuild(); refresh()
end
local function backspace()
    if S.focus == "amount" then
        S.amountStr = S.amountStr:sub(1, -2)
        if S.amountStr == "" then S.amountStr = "1"; S.amountFresh = true else S.amountFresh = false end
        refresh()
    elseif S.query ~= "" then
        S.query = S.query:sub(1, -2); S.sel, S.top = 1, 1; rebuild(); refresh()
    end
end

bind(CFG.open_key, nil, function()
    inGame(function() if isOpen() then closePanel() else closePanel(); openPanel() end end)
end)
bind("LEFT_MOUSE_BUTTON", nil, whenOpen(function()
    if S.drag then                                    -- click-to-drop
        if S.drag.sticky then S.drag = nil; savePos(S.px, S.py); refresh() end
        return
    end
    local mx, my = mouse()
    if not mx then return end
    local e = hitTest(mx - S.px, my - S.py)
    if e and e.click then e.click(mx - S.px, my - S.py) end
end))
bind("ESCAPE", nil, whenOpen(function()
    if S.focus == "amount" then focus("search")
    elseif S.query ~= "" then S.query = ""; S.sel, S.top = 1, 1; rebuild(); refresh()
    else closePanel() end
end))
bind("UP_ARROW", nil, whenOpen(function() selectIndex(S.sel - 1) end))
bind("DOWN_ARROW", nil, whenOpen(function() selectIndex(S.sel + 1) end))
bind("PAGE_UP", nil, whenOpen(function() selectIndex(S.sel - ROWS) end))
bind("PAGE_DOWN", nil, whenOpen(function() selectIndex(S.sel + ROWS) end))
bind("LEFT_ARROW", nil, whenOpen(function() setCat(S.cat - 1) end))
bind("RIGHT_ARROW", nil, whenOpen(function() setCat(S.cat + 1) end))
bind("TAB", nil, whenOpen(function() focus(S.focus == "search" and "amount" or "search") end))
bind("RETURN", nil, whenOpen(function() if S.focus == "amount" then S.focus = "search" end; giveSelected() end))
bind("BACKSPACE", nil, whenOpen(backspace))
bind("SPACE", nil, whenOpen(function() typeChar(" ") end))
for _, k in ipairs({ "OEM_PLUS", "ADD" }) do
    bind(k, nil, whenOpen(function() addAmount(1) end))
    bind(k, { ModifierKey.SHIFT }, whenOpen(function() addAmount(10) end))
end
for _, k in ipairs({ "OEM_MINUS", "SUBTRACT" }) do
    bind(k, nil, whenOpen(function() addAmount(-1) end))
    bind(k, { ModifierKey.SHIFT }, whenOpen(function() addAmount(-10) end))
end
for c = string.byte("A"), string.byte("Z") do
    local ch = string.char(c)
    bind(ch, nil, whenOpen(function() typeChar(ch:lower()) end))
end
local DIGITS = { "ZERO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE" }
for d, name in ipairs(DIGITS) do
    local ch = tostring(d - 1)
    bind(name, nil, whenOpen(function() typeChar(ch) end))
    bind("NUM_" .. name, nil, whenOpen(function() typeChar(ch) end))
end

-- ── console command: give <name words> [amount] ─────────────────────────
pcall(function()
    RegisterConsoleCommandHandler("give", function(_, params)
        local words = {}
        for i = 1, #params do words[#words + 1] = params[i] end
        local count = 1
        if #words > 1 and tonumber(words[#words]) then count = math.floor(tonumber(words[#words])); table.remove(words) end
        if #words == 0 then log("usage: give <name> [amount]"); return true end
        local q = {}
        for _, w in ipairs(words) do q[#q + 1] = norm(w) end
        local best
        for pass = 1, 2 do          -- pass 1: plain text, pass 2: letters in order with gaps
            for _, it in ipairs(ITEMS) do
                local hit = true
                for _, w in ipairs(q) do
                    local found
                    if pass == 1 then found = it.key:find(w, 1, true) else found = it.key:find(w:gsub(".", "%0.-"), 1) end
                    if not found then hit = false; break end
                end
                if hit and (not best or #it.n < #best.n) then best = it end   -- shortest name = closest match
            end
            if best then break end
        end
        if not best then log("no item matches '" .. table.concat(words, " ") .. "'"); return true end
        local _, m = give(best, clamp(count, 1, CFG.max_amount))
        log(m)
        return true
    end)
end)

rebuild()
log(string.format("loaded %d items in %d categories. %s opens the menu.", #ITEMS, #CATS - 2, CFG.open_key))
