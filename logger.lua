-- OPINTHECHAT | Remote Inspector
-- Standalone tool: edit the two constants below to rebrand it.
-- Captures client-visible Roblox remote API calls, not raw network packets.

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local ENV = (type(getgenv) == "function" and getgenv()) or _G

local BRAND_NAME = "OPINTHECHAT"
local ENV_KEY = "__OPINTHECHATRemoteLogger"
local VERSION = 6
local Previous = ENV[ENV_KEY]
local State

local function CleanupStateUI(OldState)
    if type(OldState.uiConnections) == "table" then
        for _, Connection in ipairs(OldState.uiConnections) do
            pcall(function() Connection:Disconnect() end)
        end
    end
    if OldState.gui then
        pcall(function() OldState.gui:Destroy() end)
    end
end

if type(Previous) == "table" and Previous.version == VERSION and Previous.hookInstalled then
    State = Previous
    CleanupStateUI(State)
else
    local HasPrevious = type(Previous) == "table"
    if HasPrevious then
        Previous.active = false
        CleanupStateUI(Previous)
    end

    State = {
        version = VERSION,
        active = true,
        enabled = true,
        sendEnabled = true,
        hookInstalled = false,
        hookError = nil,
        groups = HasPrevious and type(Previous.groups) == "table" and Previous.groups or {},
        groupOrder = HasPrevious and type(Previous.groupOrder) == "table" and Previous.groupOrder or {},
        total = HasPrevious and tonumber(Previous.total) or 0,
        filterEnabled = true,
        maxGroups = 250,
        maxVariants = 12,
        dirty = true,
        uiConnections = {},
        gui = nil,
    }

    -- Preserve captured logs and compatible settings when upgrading the hook.
    if HasPrevious then
        if Previous.enabled ~= nil then State.enabled = Previous.enabled end
        if Previous.filterEnabled ~= nil then State.filterEnabled = Previous.filterEnabled end
        -- Start with forwarding ON when upgrading from the old bypass-only version.
        if type(Previous.maxGroups) == "number" then State.maxGroups = Previous.maxGroups end
        if type(Previous.maxVariants) == "number" then State.maxVariants = Previous.maxVariants end
        State.lastError = Previous.lastError
    end

    ENV[ENV_KEY] = State
end

State.active = true
if State.enabled == nil then State.enabled = true end
if State.sendEnabled == nil then State.sendEnabled = true end
if State.filterEnabled == nil then State.filterEnabled = true end
State.uiGeneration = (State.uiGeneration or 0) + 1
local UIGeneration = State.uiGeneration
State.uiConnections = {}

local function KeepConnection(Connection)
    State.uiConnections[#State.uiConnections + 1] = Connection
    return Connection
end

local function SafePath(Object)
    local OK, Result = pcall(function()
        return Object:GetFullName()
    end)
    return OK and Result or tostring(Object)
end

local function SafeString(Value)
    local OK, Result = pcall(tostring, Value)
    return OK and Result or "<unreadable>"
end

-- Default filter profile is based on the uploaded 367-call session log.
-- Matching calls pass through without being counted or stored by this logger.
-- Unknown remotes remain visible. xisd and CommE are deliberately retained.
local FILTER_RULES = {
    ["ReplicatedStorage.Remotes.GetProfileBackgroundList"] = "UI: profile background list",
    ["ReplicatedStorage.Remotes.GetIsComingSoon"] = "UI: coming-soon status",
    ["ReplicatedStorage.Remotes.Clock.DelayedRequestFunction"] = "System: clock synchronization",
    ["ReplicatedStorage.Modules.Net.RE/OnAnalyticsActivity"] = "Telemetry: effect activity registration",
    ["ReplicatedStorage.Remotes.OnAnalyticsUpdate"] = "Telemetry: performance / client metrics",
    ["ReplicatedStorage.Modules.Net.RE/InputTelemetry"] = "Telemetry: input statistics",
    ["ReplicatedStorage.Remotes.GetUpdates"] = "UI: news / update panel",
    ["ReplicatedStorage.Remotes.GetSetting"] = "Settings: mobile control preferences",
}

local function GetFilterReason(Object)
    return FILTER_RULES[SafePath(Object)]
end

local function Serialize(Value, Depth, Seen)
    Depth = Depth or 0
    Seen = Seen or {}

    if Depth > 4 then
        return "<max depth>"
    end

    local Kind = typeof(Value)

    if Kind == "Instance" then
        return string.format("<%s: %s>", Value.ClassName, SafePath(Value))
    elseif Kind == "string" then
        local Text = Value
        if #Text > 1400 then
            Text = Text:sub(1, 1400) .. "...[truncated]"
        end
        return string.format("%q", Text)
    elseif Kind == "table" then
        if Seen[Value] then
            return "<circular reference>"
        end

        Seen[Value] = true
        local Keys = {}
        for Key in pairs(Value) do
            Keys[#Keys + 1] = Key
        end

        table.sort(Keys, function(A, B)
            return SafeString(A) < SafeString(B)
        end)

        local Items = {}
        local Limit = math.min(#Keys, 30)
        for Index = 1, Limit do
            local Key = Keys[Index]
            Items[#Items + 1] = "[" .. Serialize(Key, Depth + 1, Seen) .. "]="
                .. Serialize(Value[Key], Depth + 1, Seen)
        end

        if #Keys > Limit then
            Items[#Items + 1] = "...[+" .. tostring(#Keys - Limit) .. " entries]"
        end

        Seen[Value] = nil
        return "{" .. table.concat(Items, ", ") .. "}"
    end

    return SafeString(Value)
end

local function SerializeArgs(Args)
    local Items = {}
    for Index = 1, Args.n do
        Items[#Items + 1] = string.format("[%d] = %s", Index, Serialize(Args[Index]))
    end

    local Text = #Items > 0 and table.concat(Items, "\n") or "(no arguments)"
    if #Text > 9000 then
        Text = Text:sub(1, 9000) .. "\n...[argument text truncated]"
    end
    return Text
end

local function GetCaller()
    if type(checkcaller) == "function" then
        local OK, IsExecutor = pcall(checkcaller)
        if OK and IsExecutor then
            return "EXECUTOR"
        end
    end

    if type(getcallingscript) == "function" then
        local OK, ScriptObject = pcall(getcallingscript)
        if OK and typeof(ScriptObject) == "Instance" then
            return SafePath(ScriptObject)
        end
    end

    return "GAME"
end

local function GetRemoteGroup(Object, Method, Caller)
    local Path = SafePath(Object)
    local Class = Object.ClassName
    local Key = Path .. "\31" .. Class .. "\31" .. Method .. "\31" .. Caller

    local Group = State.groups[Key]
    if not Group then
        Group = {
            key = Key,
            path = Path,
            class = Class,
            method = Method,
            caller = Caller,
            count = 0,
            firstAt = os.date("%H:%M:%S"),
            lastAt = "",
            lastClock = os.clock(),
            variants = {},
            variantOrder = {},
        }

        State.groups[Key] = Group
        table.insert(State.groupOrder, 1, Key)

        while #State.groupOrder > State.maxGroups do
            local RemovedKey = table.remove(State.groupOrder)
            State.groups[RemovedKey] = nil
        end
    end

    return Group
end

local function RecordCall(Object, Method, Args, Caller)
    local Group = GetRemoteGroup(Object, Method, Caller)
    local ArgsText = SerializeArgs(Args)
    local VariantKey = ArgsText

    local Variant = Group.variants[VariantKey]
    if not Variant then
        if #Group.variantOrder < State.maxVariants then
            Variant = {
                key = VariantKey,
                args = ArgsText,
                count = 0,
                firstAt = os.date("%H:%M:%S"),
                lastAt = "",
                lastReturn = nil,
            }
            Group.variants[VariantKey] = Variant
            Group.variantOrder[#Group.variantOrder + 1] = VariantKey
        else
            VariantKey = "__OTHER_ARGUMENT_PATTERNS__"
            Variant = Group.variants[VariantKey]
            if not Variant then
                Variant = {
                    key = VariantKey,
                    args = "Additional argument patterns were grouped together. Latest sample:\n" .. ArgsText,
                    count = 0,
                    firstAt = os.date("%H:%M:%S"),
                    lastAt = "",
                    lastReturn = nil,
                    overflow = true,
                }
                Group.variants[VariantKey] = Variant
                Group.variantOrder[#Group.variantOrder + 1] = VariantKey
            else
                Variant.args = "Additional argument patterns were grouped together. Latest sample:\n" .. ArgsText
            end
        end
    end

    local Now = os.date("%H:%M:%S")
    Group.count = Group.count + 1
    Group.lastAt = Now
    Group.lastClock = os.clock()
    Group.lastArgs = ArgsText
    Variant.count = Variant.count + 1
    Variant.lastAt = Now

    State.total = State.total + 1
    State.dirty = true

    return Group, Variant
end

-- Install once. Re-executing this file reuses the same hook and replaces only the UI.
if not State.hookInstalled then
    if type(hookmetamethod) ~= "function"
        or type(getnamecallmethod) ~= "function"
        or type(newcclosure) ~= "function" then
        State.hookError = "Missing hookmetamethod / getnamecallmethod / newcclosure"
    else
        local OldNamecall
        local OK, ErrorMessage = pcall(function()
            OldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(Self, ...)
                if not State.active then
                    return OldNamecall(Self, ...)
                end

                local Method = getnamecallmethod()
                if Method ~= "FireServer" and Method ~= "InvokeServer" then
                    return OldNamecall(Self, ...)
                end

                if typeof(Self) ~= "Instance" then
                    return OldNamecall(Self, ...)
                end

                local Class = Self.ClassName
                if Class ~= "RemoteEvent"
                    and Class ~= "UnreliableRemoteEvent"
                    and Class ~= "RemoteFunction" then
                    return OldNamecall(Self, ...)
                end

                if Class == "RemoteFunction" and Method ~= "InvokeServer" then
                    return OldNamecall(Self, ...)
                end
                if Class ~= "RemoteFunction" and Method ~= "FireServer" then
                    return OldNamecall(Self, ...)
                end

                local Args = table.pack(...)
                local IsFiltered = State.filterEnabled and GetFilterReason(Self) ~= nil
                local Group, Variant

                -- PAUSE affects capture only. SEND controls whether the original request reaches the server.
                if State.enabled and not IsFiltered then
                    local Logged, LogError = pcall(function()
                        Group, Variant = RecordCall(Self, Method, Args, GetCaller())
                    end)

                    if not Logged then
                        State.lastError = "Logger capture error: " .. SafeString(LogError)
                    end
                end

                -- The original call is forwarded exactly once, after capture.
                if not State.sendEnabled then
                    return nil
                end

                if Method == "InvokeServer" then
                    local Results = table.pack(pcall(function()
                        return table.pack(OldNamecall(Self, table.unpack(Args, 1, Args.n)))
                    end))

                    if Results[1] then
                        local Returned = Results[2]
                        local ReturnText = SerializeArgs(Returned)
                        if Variant then Variant.lastReturn = ReturnText end
                        if Group then Group.lastReturn = ReturnText end
                        State.dirty = true
                        return table.unpack(Returned, 1, Returned.n)
                    end

                    local ErrorText = "ERROR: " .. SafeString(Results[2])
                    if Variant then Variant.lastReturn = ErrorText end
                    if Group then Group.lastReturn = ErrorText end
                    State.dirty = true
                    error(Results[2], 0)
                end

                return OldNamecall(Self, table.unpack(Args, 1, Args.n))
            end))
        end)

        if OK then
            State.hookInstalled = true
            State.hookError = nil
        else
            State.hookError = SafeString(ErrorMessage)
        end
    end
end

-- UI
local function Create(Class, Properties, Parent)
    local Object = Instance.new(Class)
    for Property, Value in pairs(Properties) do
        Object[Property] = Value
    end
    Object.Parent = Parent
    return Object
end

local function Corner(Object, Radius)
    Create("UICorner", {CornerRadius = UDim.new(0, Radius)}, Object)
end

local function Stroke(Object, Color)
    Create("UIStroke", {Color = Color, Transparency = 0.25, Thickness = 1}, Object)
end

local Colors = {
    background = Color3.fromRGB(20, 21, 24),
    panel = Color3.fromRGB(29, 30, 34),
    panel2 = Color3.fromRGB(37, 39, 44),
    border = Color3.fromRGB(55, 57, 63),
    text = Color3.fromRGB(235, 236, 239),
    muted = Color3.fromRGB(151, 154, 162),
    accent = Color3.fromRGB(191, 195, 204),
    selected = Color3.fromRGB(57, 60, 68),
}

local function GetGuiParent()
    if type(gethui) == "function" then
        local OK, Result = pcall(gethui)
        if OK and Result then return Result end
    end
    return CoreGui
end

local Gui = Create("ScreenGui", {
    Name = "BF_Remote_Inspector",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 999999,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, nil)

local ParentOK = pcall(function()
    Gui.Parent = GetGuiParent()
end)
if not ParentOK then
    Gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end
State.gui = Gui

local Camera = workspace.CurrentCamera
local Viewport = Camera and Camera.ViewportSize or Vector2.new(1280, 720)
local WindowWidth = math.max(340, math.min(840, Viewport.X - 24))
local WindowHeight = math.max(300, math.min(560, Viewport.Y - 32))

local Main = Create("Frame", {
    Name = "Main",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(WindowWidth, WindowHeight),
    BackgroundColor3 = Colors.background,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, Gui)
Corner(Main, 8)
Stroke(Main, Colors.border)

local Header = Create("Frame", {
    Size = UDim2.new(1, 0, 0, 40),
    BackgroundColor3 = Colors.background,
    BorderSizePixel = 0,
    Active = true,
}, Main)

Create("TextLabel", {
    Position = UDim2.fromOffset(13, 0),
    Size = UDim2.new(0.55, 0, 1, 0),
    BackgroundTransparency = 1,
    Text = BRAND_NAME .. "  /  REMOTE INSPECTOR",
    TextColor3 = Colors.text,
    Font = Enum.Font.GothamSemibold,
    TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Header)

local Status = Create("TextLabel", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -12, 0, 0),
    Size = UDim2.fromOffset(220, 40),
    BackgroundTransparency = 1,
    Text = "RECORDING",
    TextColor3 = Colors.accent,
    Font = Enum.Font.Gotham,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Right,
}, Header)

Create("Frame", {
    Position = UDim2.fromOffset(12, 39),
    Size = UDim2.new(1, -24, 0, 1),
    BackgroundColor3 = Colors.border,
    BorderSizePixel = 0,
}, Main)

local Toolbar = Create("Frame", {
    Position = UDim2.fromOffset(10, 46),
    Size = UDim2.new(1, -20, 0, 32),
    BackgroundTransparency = 1,
}, Main)

local CompactToolbar = WindowWidth < 560
local SearchWidth = CompactToolbar and math.floor((WindowWidth - 20) * 0.31) or math.floor((WindowWidth - 20) * 0.36) - 4

local Search = Create("TextBox", {
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.fromOffset(SearchWidth, 32),
    BackgroundColor3 = Colors.panel,
    BorderSizePixel = 0,
    Text = "",
    PlaceholderText = CompactToolbar and "Filter..." or "Filter remote / caller...",
    PlaceholderColor3 = Colors.muted,
    TextColor3 = Colors.text,
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    ClearTextOnFocus = false,
}, Toolbar)
Corner(Search, 5)
Create("UIPadding", {
    PaddingLeft = UDim.new(0, 9),
    PaddingRight = UDim.new(0, 6),
}, Search)

local function Button(Text, Width, PositionX)
    local B = Create("TextButton", {
        Position = UDim2.new(0, PositionX, 0, 0),
        Size = UDim2.fromOffset(Width, 32),
        BackgroundColor3 = Colors.panel2,
        BorderSizePixel = 0,
        Text = Text,
        TextColor3 = Colors.text,
        Font = Enum.Font.GothamMedium,
        TextSize = 10,
        AutoButtonColor = true,
    }, Toolbar)
    Corner(B, 5)
    return B
end

local PauseButton, CopyButton, ClearButton, CloseButton, FilterButton, SendButton

if CompactToolbar then
    local ControlsWidth = 267
    local X = WindowWidth - 20 - ControlsWidth
    SearchWidth = math.max(28, X - 6)
    Search.Size = UDim2.fromOffset(SearchWidth, 32)
    PauseButton = Button("PAUSE", 38, X)
    CopyButton = Button("COPY", 43, X + 42)
    ClearButton = Button("CLEAR", 38, X + 89)
    CloseButton = Button("X", 28, X + 131)
    FilterButton = Button("FILTER", 42, X + 163)
    SendButton = Button("SEND ON", 58, X + 209)
else
    local ControlsWidth = 439
    local X = WindowWidth - 20 - ControlsWidth
    SearchWidth = math.min(SearchWidth, math.max(48, X - 6))
    Search.Size = UDim2.fromOffset(SearchWidth, 32)
    PauseButton = Button("PAUSE", 62, X)
    CopyButton = Button("COPY ALL", 75, X + 68)
    ClearButton = Button("CLEAR", 58, X + 149)
    CloseButton = Button("CLOSE", 58, X + 213)
    FilterButton = Button("FILTER ON", 72, X + 277)
    SendButton = Button("SEND ON", 84, X + 355)
end

local ContentY = 88
local ContentHeight = WindowHeight - ContentY - 12
local LeftWidth = math.max(128, math.floor((WindowWidth - 30) * 0.38))
local RightX = LeftWidth + 20
local RightWidth = WindowWidth - RightX - 12

local GroupPanel = Create("Frame", {
    Position = UDim2.fromOffset(10, ContentY),
    Size = UDim2.fromOffset(LeftWidth, ContentHeight),
    BackgroundColor3 = Colors.panel,
    BorderSizePixel = 0,
}, Main)
Corner(GroupPanel, 6)

local DetailPanel = Create("Frame", {
    Position = UDim2.fromOffset(RightX, ContentY),
    Size = UDim2.fromOffset(RightWidth, ContentHeight),
    BackgroundColor3 = Colors.panel,
    BorderSizePixel = 0,
}, Main)
Corner(DetailPanel, 6)

Create("TextLabel", {
    Position = UDim2.fromOffset(10, 5),
    Size = UDim2.new(1, -20, 0, 22),
    BackgroundTransparency = 1,
    Text = "REMOTE GROUPS",
    TextColor3 = Colors.muted,
    Font = Enum.Font.GothamSemibold,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
}, GroupPanel)

local GroupList = Create("ScrollingFrame", {
    Position = UDim2.fromOffset(6, 30),
    Size = UDim2.new(1, -12, 1, -36),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 4,
    ScrollBarImageColor3 = Colors.muted,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, GroupPanel)

Create("UIListLayout", {
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, GroupList)

Create("UIPadding", {
    PaddingBottom = UDim.new(0, 5),
    PaddingRight = UDim.new(0, 3),
}, GroupList)

local DetailTitle = Create("TextLabel", {
    Position = UDim2.fromOffset(10, 5),
    Size = UDim2.new(1, -20, 0, 22),
    BackgroundTransparency = 1,
    Text = "SELECT A REMOTE",
    TextColor3 = Colors.muted,
    Font = Enum.Font.GothamSemibold,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
}, DetailPanel)

local DetailScroll = Create("ScrollingFrame", {
    Position = UDim2.fromOffset(6, 30),
    Size = UDim2.new(1, -12, 1, -36),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 4,
    ScrollBarImageColor3 = Colors.muted,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, DetailPanel)

Create("UIListLayout", {
    Padding = UDim.new(0, 7),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, DetailScroll)

Create("UIPadding", {
    PaddingBottom = UDim.new(0, 8),
    PaddingRight = UDim.new(0, 3),
}, DetailScroll)

local SelectedKey = nil

local function AddDetailText(Text, Height, Color, Font, Size, Wrapped)
    return Create("TextLabel", {
        Size = UDim2.new(1, -10, 0, Height or 22),
        AutomaticSize = (Height == nil) and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
        BackgroundTransparency = 1,
        Text = Text,
        TextColor3 = Color or Colors.text,
        Font = Font or Enum.Font.Code,
        TextSize = Size or 11,
        TextWrapped = Wrapped ~= false,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, DetailScroll)
end

local function AddVariantCard(Variant, Index)
    local Card = Create("Frame", {
        Size = UDim2.new(1, -10, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Colors.panel2,
        BorderSizePixel = 0,
    }, DetailScroll)
    Corner(Card, 5)

    Create("TextLabel", {
        Position = UDim2.fromOffset(9, 7),
        Size = UDim2.new(1, -18, 0, 19),
        BackgroundTransparency = 1,
        Text = string.format("ARGUMENT PATTERN %d  /  %d calls", Index, Variant.count),
        TextColor3 = Colors.accent,
        Font = Enum.Font.GothamSemibold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    local BodyText = "First: " .. Variant.firstAt .. "    Last: " .. Variant.lastAt
        .. "\n\nArguments:\n" .. (Variant.args or "(no arguments)")
    if Variant.lastReturn then
        BodyText = BodyText .. "\n\nLatest InvokeServer return:\n" .. Variant.lastReturn
    end

    local Body = Create("TextLabel", {
        Position = UDim2.fromOffset(9, 29),
        Size = UDim2.new(1, -18, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = BodyText,
        TextColor3 = Colors.text,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, Card)

    return Card
end

local function RenderDetails()
    for _, Child in ipairs(DetailScroll:GetChildren()) do
        if Child:IsA("GuiObject") then Child:Destroy() end
    end

    local Group = SelectedKey and State.groups[SelectedKey]
    if not Group then
        DetailTitle.Text = "SELECT A REMOTE"
        AddDetailText("Choose a group on the left to inspect its arguments and return values.", nil, Colors.muted, Enum.Font.Gotham, 11, true)
        return
    end

    DetailTitle.Text = Group.method .. "  /  " .. Group.count .. " calls"
    AddDetailText(
        Group.path .. "\nClass: " .. Group.class
            .. "\nMethod: " .. Group.method
            .. "\nCaller: " .. Group.caller
            .. "\nFirst: " .. Group.firstAt .. "    Last: " .. Group.lastAt,
        nil, Colors.text, Enum.Font.Code, 10, true
    )

    local Variants = {}
    for _, VariantKey in ipairs(Group.variantOrder) do
        local Variant = Group.variants[VariantKey]
        if Variant then Variants[#Variants + 1] = Variant end
    end
    table.sort(Variants, function(A, B)
        if A.count == B.count then return A.lastAt > B.lastAt end
        return A.count > B.count
    end)

    for Index, Variant in ipairs(Variants) do
        AddVariantCard(Variant, Index)
    end
end

local function GetAllGroups()
    local Result = {}
    for _, Key in ipairs(State.groupOrder) do
        local Group = State.groups[Key]
        if Group then Result[#Result + 1] = Group end
    end
    table.sort(Result, function(A, B)
        return A.lastClock > B.lastClock
    end)
    return Result
end

local function GetFilteredGroups()
    local Query = string.lower(Search.Text or "")
    local Result = {}

    for _, Group in ipairs(GetAllGroups()) do
        local Haystack = string.lower(Group.path .. " " .. Group.method .. " " .. Group.caller .. " " .. Group.class)
        if Query == "" or string.find(Haystack, Query, 1, true) then
            Result[#Result + 1] = Group
        end
    end

    return Result
end

local function RenderGroups()
    for _, Child in ipairs(GroupList:GetChildren()) do
        if Child:IsA("GuiObject") then Child:Destroy() end
    end

    local Groups = GetFilteredGroups()
    local Limit = math.min(#Groups, 100)

    for Index = 1, Limit do
        local Group = Groups[Index]
        local IsSelected = Group.key == SelectedKey
        local Row = Create("TextButton", {
            Size = UDim2.new(1, -4, 0, 48),
            BackgroundColor3 = IsSelected and Colors.selected or Colors.panel2,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = true,
            LayoutOrder = Index,
        }, GroupList)
        Corner(Row, 5)

        Create("TextLabel", {
            Position = UDim2.fromOffset(8, 5),
            Size = UDim2.new(1, -52, 0, 18),
            BackgroundTransparency = 1,
            Text = Group.path,
            TextColor3 = Colors.text,
            Font = Enum.Font.GothamMedium,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, Row)

        Create("TextLabel", {
            Position = UDim2.fromOffset(8, 25),
            Size = UDim2.new(1, -16, 0, 15),
            BackgroundTransparency = 1,
            Text = Group.method .. "  •  " .. Group.caller,
            TextColor3 = Colors.muted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, Row)

        local Count = Create("TextLabel", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -7, 0, 5),
            Size = UDim2.fromOffset(39, 18),
            BackgroundTransparency = 1,
            Text = "×" .. tostring(Group.count),
            TextColor3 = Colors.accent,
            Font = Enum.Font.GothamSemibold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Right,
        }, Row)

        Row.MouseButton1Click:Connect(function()
            SelectedKey = Group.key
            RenderGroups()
            RenderDetails()
        end)
    end

    if #Groups > Limit then
        Status.Text = string.format("RECORDING  •  %d calls  •  showing %d/%d groups", State.total, Limit, #Groups)
    end
end

local function ExportAll()
    local Lines = {
        "BLOX FRUITS REMOTE INSPECTOR",
        "Recorded calls (after filter): " .. tostring(State.total),
        "Groups retained: " .. tostring(#State.groupOrder),
        "Filter enabled: " .. tostring(State.filterEnabled == true),
        "Send enabled: " .. tostring(State.sendEnabled == true),
        "Note: This is client-visible Remote API logging, not a raw packet capture.",
        "When Send is ON, each original call is forwarded once after capture. When OFF, captured calls are not sent.",
        "",
        "Note: Filtered remote calls are passed through without being recorded.",
        "",
    }

    local Groups = GetAllGroups()
    for _, Group in ipairs(Groups) do
        Lines[#Lines + 1] = string.rep("=", 72)
        Lines[#Lines + 1] = string.format("[%d calls] %s", Group.count, Group.method)
        Lines[#Lines + 1] = "Remote: " .. Group.path
        Lines[#Lines + 1] = "Class: " .. Group.class
        Lines[#Lines + 1] = "Caller: " .. Group.caller
        Lines[#Lines + 1] = "First: " .. Group.firstAt .. " | Last: " .. Group.lastAt

        for Index, VariantKey in ipairs(Group.variantOrder) do
            local Variant = Group.variants[VariantKey]
            if Variant then
                Lines[#Lines + 1] = string.format("-- Argument pattern %d (%d calls) --", Index, Variant.count)
                Lines[#Lines + 1] = Variant.args or "(no arguments)"
                if Variant.lastReturn then
                    Lines[#Lines + 1] = "Latest return:"
                    Lines[#Lines + 1] = Variant.lastReturn
                end
            end
        end
        Lines[#Lines + 1] = ""
    end

    local Text = table.concat(Lines, "\n")
    if #Text > 700000 then
        Text = Text:sub(1, 700000) .. "\n...[export truncated at 700 KB]"
    end
    return Text
end

local function RefreshStatus()
    if not State.hookInstalled then
        Status.Text = "HOOK ERROR  •  " .. (State.hookError or "unavailable")
        Status.TextColor3 = Color3.fromRGB(225, 120, 120)
    elseif not State.sendEnabled then
        Status.Text = string.format("SEND OFF  •  %d calls captured", State.total)
        Status.TextColor3 = Color3.fromRGB(225, 160, 120)
    elseif State.enabled then
        Status.Text = string.format(
            "REC  •  %d calls logged",
            State.total
        )
        Status.TextColor3 = Color3.fromRGB(145, 205, 160)
    else
        Status.Text = string.format(
            "PAUSED  •  %d calls logged",
            State.total
        )
        Status.TextColor3 = Colors.muted
    end

    PauseButton.Text = State.enabled and "PAUSE" or "RESUME"
    FilterButton.Text = State.filterEnabled and (CompactToolbar and "FILTER" or "FILTER ON")
        or (CompactToolbar and "ALL" or "FILTER OFF")
    FilterButton.BackgroundColor3 = State.filterEnabled and Colors.selected or Colors.panel2
    SendButton.Text = State.sendEnabled and "SEND ON" or "SEND OFF"
    SendButton.BackgroundColor3 = State.sendEnabled and Colors.selected or Colors.panel2
end

PauseButton.MouseButton1Click:Connect(function()
    State.enabled = not State.enabled
    RefreshStatus()
end)

FilterButton.MouseButton1Click:Connect(function()
    State.filterEnabled = not State.filterEnabled
    RefreshStatus()
end)

SendButton.MouseButton1Click:Connect(function()
    State.sendEnabled = not State.sendEnabled
    RefreshStatus()
end)

CopyButton.MouseButton1Click:Connect(function()
    local Text = ExportAll()
    local Clipboard = setclipboard or toclipboard
    if type(Clipboard) == "function" then
        local OK = pcall(Clipboard, Text)
        Status.Text = OK and "COPIED TO CLIPBOARD" or "CLIPBOARD ERROR"
    else
        Status.Text = "CLIPBOARD API UNAVAILABLE"
    end
end)

ClearButton.MouseButton1Click:Connect(function()
    State.groups = {}
    State.groupOrder = {}
    State.total = 0
    State.dirty = true
    SelectedKey = nil
    RenderGroups()
    RenderDetails()
    RefreshStatus()
end)

CloseButton.MouseButton1Click:Connect(function()
    State.active = false
    State.enabled = false
    for _, Connection in ipairs(State.uiConnections) do
        pcall(function() Connection:Disconnect() end)
    end
    State.uiConnections = {}
    Gui:Destroy()
end)

Search:GetPropertyChangedSignal("Text"):Connect(function()
    RenderGroups()
end)

-- Drag window; disconnect these global listeners on reload/close.
local Dragging = false
local DragStart = nil
local StartPosition = nil

Header.InputBegan:Connect(function(Input)
    if Input.UserInputType == Enum.UserInputType.MouseButton1
        or Input.UserInputType == Enum.UserInputType.Touch then
        Dragging = true
        DragStart = Input.Position
        StartPosition = Main.Position
    end
end)

KeepConnection(UserInputService.InputChanged:Connect(function(Input)
    if Dragging and (Input.UserInputType == Enum.UserInputType.MouseMovement
        or Input.UserInputType == Enum.UserInputType.Touch) then
        local Delta = Input.Position - DragStart
        Main.Position = UDim2.new(
            StartPosition.X.Scale,
            StartPosition.X.Offset + Delta.X,
            StartPosition.Y.Scale,
            StartPosition.Y.Offset + Delta.Y
        )
    end
end))

KeepConnection(UserInputService.InputEnded:Connect(function(Input)
    if Input.UserInputType == Enum.UserInputType.MouseButton1
        or Input.UserInputType == Enum.UserInputType.Touch then
        Dragging = false
    end
end))

RefreshStatus()
RenderGroups()
RenderDetails()

task.spawn(function()
    while State.active and State.uiGeneration == UIGeneration and Gui.Parent do
        task.wait(0.35)
        if State.dirty then
            State.dirty = false
            RenderGroups()
            if SelectedKey and State.groups[SelectedKey] then
                RenderDetails()
            end
        end
        RefreshStatus()
    end
end)

warn("[" .. BRAND_NAME .. " Remote Inspector] Ready. Captures RemoteEvent / UnreliableRemoteEvent FireServer and RemoteFunction InvokeServer calls.");
