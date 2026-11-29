-- Offline test: runs GiveMenu/Scripts/main.lua against a fake UE4SS API.
-- python -c "import lupa,os;L=lupa.LuaRuntime();L.globals().arg_path=os.path.abspath('GiveMenu/Scripts/main.lua');L.execute(open('tools/mock_test.lua').read())"
local binds = {}
local function obj(t) t = t or {}; t.IsValid = function() return true end; return t end
Key = setmetatable({}, { __index = function(_, k) return k end })
ModifierKey = { SHIFT = "SHIFT" }
function RegisterKeyBind(k, a, b) if b then binds[k .. "+" .. a[1]] = b else binds[k] = a end end
function ExecuteInGameThread(f) f() end
function ExecuteInGameThreadWithDelay(_, f) f() end
function FText(s) return s end
function FName(s) return s end
LAST = ""
local text = obj({ Font = { Size = 0 }, SetFont = function() end, SetColorAndOpacity = function() end, SetJustification = function() end,
  SetText = function(_, s) LAST = s end, RemoveFromParent = function() end })
local panel = obj({ WidgetTree = obj({}), FollowingNumbers = text, AddToViewport = function() end, RemoveFromParent = function() end })
local pc = obj({ IsLocalController = function() return true end, bShowMouseCursor = false })
GIVEN = {}
local gi = obj({ AddItem = function(_, r, k) GIVEN[#GIVEN + 1] = r .. " x" .. k end })
INPUT = {}
local wbl = obj({ Create = function() return panel end,
  SetInputMode_UIOnlyEx = function() INPUT[#INPUT + 1] = "uionly" end,
  SetInputMode_GameOnly = function() INPUT[#INPUT + 1] = "gameonly" end })
function FindAllOf(c) if c == "PlayerController" then return { pc } end end
function FindFirstOf(c) if c == "GeneralGameInstance" then return gi end end
function StaticFindObject(p)
  if p:find("WidgetBlueprintLibrary") then return wbl end
  if p:find("UMG.Border") then return obj({}) end
  if p:find("W_IRR_CurrencyText") then return obj({}) end
  if p:find("ID_Cash") then return obj({ ItemProperties = { CanStack = true, MaxStack = 100000 } }) end
  if p:find("545x39_BP") then return obj({ ItemProperties = { CanStack = true, MaxStack = 60 } }) end
  if p:find("Secure_Container_Epsilon") then return nil end
  return obj({ ItemProperties = { CanStack = false, MaxStack = 1 } })
end
function StaticConstructObject() return obj({ SetBrushColor = function() end, SetPadding = function() end, SetContent = function() end }) end
CONSOLE = nil
function RegisterConsoleCommandHandler(n, f) CONSOLE = f end
local _print = print
dofile(arg_path)
local function press(k) binds[k]() end
press("F9"); for c in ("545bp"):gmatch(".") do press(c:upper():match("%d") and ({["0"]="ZERO",["1"]="ONE",["2"]="TWO",["3"]="THREE",["4"]="FOUR",["5"]="FIVE"})[c] or c:upper()) end
for _ = 1, 8 do press("RIGHT_ARROW") end   -- amount index 9 = 60? check
press("RIGHT_ARROW"); press("RIGHT_ARROW") -- -> 200
press("RETURN")
_print(LAST); _print(table.concat(GIVEN, ", "))
GIVEN = {}
press("ESCAPE"); press("TAB"); press("TAB+SHIFT"); press("TAB"); press("TAB")  -- Recent? All->Recent->All->Recent->Ammo...
_print((LAST:match("[^\n]*\n([^\n]*)")))
CONSOLE("give cash 250000", { "cash", "250000" }); _print(table.concat(GIVEN, ", "))
GIVEN = {}
CONSOLE("give ak74m", { "ak74m" }); _print(table.concat(GIVEN, ", "))
CONSOLE("give epsilon", { "secure", "epsilon" })
press("ESCAPE"); press("F9")
_print(table.concat(INPUT, ","))
