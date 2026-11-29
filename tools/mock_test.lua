-- Offline test: runs GiveMenu/Scripts/main.lua against a fake UE4SS API.
-- python -c "import lupa,os;L=lupa.LuaRuntime();L.globals().arg_path=os.path.abspath('GiveMenu/Scripts/main.lua');L.execute(open('tools/mock_test.lua').read())"
local binds, loops = {}, {}
local function obj(t) t = t or {}; t.IsValid = function() return true end; return t end
Key = setmetatable({}, { __index = function(_, k) return k end })
ModifierKey = { SHIFT = "SHIFT" }
function RegisterKeyBind(k, a, b) if b then binds[k .. "+" .. a[1]] = b else binds[k] = a end end
function ExecuteInGameThread(f) f() end
function ExecuteInGameThreadWithDelay(_, f) f() end
function LoopInGameThreadWithDelay(_, f) loops[#loops + 1] = f; return #loops end
function CancelDelayedAction(h) loops[h] = nil end
function FText(s) return s end
function FName(s) return s end
MOUSE = { X = 0, Y = 0 }; DOWN = false
local TEXTS = {}
local function textBlock() local t = obj({ SetFont = function() end, SetColorAndOpacity = function() end,
  SetText = function(self, s) self.s = s end }); TEXTS[#TEXTS + 1] = t; return t end
local proto = obj({ Font = { Size = 0 }, RemoveFromParent = function() end })
POS = nil
local panel = obj({ WidgetTree = obj({}), FollowingNumbers = proto, AddToViewport = function() end, RemoveFromParent = function() end,
  SetPositionInViewport = function(_, p) POS = p end })
local pc = obj({ IsLocalController = function() return true end, bShowMouseCursor = false,
  IsInputKeyDown = function() return DOWN end })
GIVEN = {}
local gi = obj({ AddItem = function(_, r, k) GIVEN[#GIVEN + 1] = r .. " x" .. k end })
local wbl = obj({ Create = function() return panel end, SetInputMode_UIOnlyEx = function() end, SetInputMode_GameOnly = function() end })
local wll = obj({ GetMousePositionOnViewport = function() return MOUSE end, GetViewportSize = function() return { X = 1920, Y = 1080 } end,
  GetViewportScale = function() return 1 end })
function FindAllOf(c) if c == "PlayerController" then return { pc } end end
function FindFirstOf(c) if c == "GeneralGameInstance" then return gi end end
local BOXES = {}
function StaticFindObject(p)
  if p:find("WidgetBlueprintLibrary") then return wbl end
  if p:find("WidgetLayoutLibrary") then return wll end
  if p:find("/Script/UMG%.") then return obj({ cls = p:match("UMG%.(.*)") }) end
  if p:find("W_IRR_CurrencyText") then return obj({}) end
  if p:find("ID_Cash") then return obj({ ItemProperties = { CanStack = true, MaxStack = 100000 } }) end
  if p:find("545x39_BP") then return obj({ ItemProperties = { CanStack = true, MaxStack = 60 } }) end
  if p:find("Secure_Container_Epsilon") then return nil end
  return obj({ ItemProperties = { CanStack = false, MaxStack = 1 } })
end
function StaticConstructObject(cls)
  if cls.cls == "TextBlock" then return textBlock() end
  if cls.cls == "CanvasPanel" then return obj({ AddChildToCanvas = function(_, b)
      local s = obj({ SetPosition = function(self, p) b.pos = p end, SetSize = function(self, z) b.size = z end }); return s end }) end
  local b = obj({ SetBrushColor = function() end, SetPadding = function() end, SetHorizontalAlignment = function() end,
    SetVerticalAlignment = function() end, SetClipping = function() end, SetContent = function(self, t) self.t = t end })
  BOXES[#BOXES + 1] = b; return b
end
CONSOLE = nil
function RegisterConsoleCommandHandler(n, f) CONSOLE = f end
dofile(arg_path)
local _p = print
local function press(k) binds[k]() end
local function tick(n) for _ = 1, n or 1 do for _, f in pairs(loops) do f() end end end
local function textOf(prefix) for _, b in ipairs(BOXES) do if b.t and b.t.s and b.t.s:find(prefix, 1, true) then return b.t.s end end end
local function click(x, y) MOUSE = { X = x, Y = y }; tick(); press("LEFT_MOUSE_BUTTON"); tick() end

press("F9")
_p("open, boxes:", #BOXES, "pos", POS.X, POS.Y, "loops", #loops)
-- type "545bp"
for _, k in ipairs({ "FIVE", "FOUR", "FIVE", "B", "P" }) do press(k) end
_p(textOf("Search:"))
_p(textOf("5.45x39 BP"))
-- click amount box (panel at 80,80; amount box x=96+48+4+40+4=192, y=BOTTOM_Y+36 = 92+14*28+8+36=528)
click(80 + 200, 80 + 540)
for _, k in ipairs({ "TWO", "FIVE", "ZERO" }) do press(k) end
_p("amount:", textOf("250"))
click(80 + 800 - 12 - 60, 80 + 540)   -- GIVE
_p(table.concat(GIVEN, ", ")); GIVEN = {}
_p(textOf("Gave"))
-- +10 button, 1 stack button
press("TAB") -- back to search? (amount focus already left by give) -> amount
press("BACKSPACE")
-- drag: press on title at (300, 95), hold, move, release
DOWN = true; click(80 + 300, 80 + 15); MOUSE = { X = 600, Y = 400 }; tick(); DOWN = false; tick()
_p("after hold-drag pos", POS.X, POS.Y)
-- sticky drag (button state reads false): click title, move, click again
DOWN = false; click(POS.X + 300, POS.Y + 15); MOUSE = { X = 900, Y = 200 }; tick(3); press("LEFT_MOUSE_BUTTON"); tick()
_p("after sticky-drag pos", POS.X, POS.Y)
local f = io.open("GiveMenu/position.txt"); _p("saved:", f and f:read("*a")); if f then f:close() end
-- click a category: "Money & Cases" -> find index
press("ESCAPE"); press("ESCAPE")   -- clear search, (amount focus?) 
_p("closed?", #loops)
press("F9"); _p("reopened pos", POS.X, POS.Y)
CONSOLE("give cash 250000", { "cash", "250000" }); _p(table.concat(GIVEN, ", "))
