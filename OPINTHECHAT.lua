-- OPINTHECHAT | single-file build 20261210-3
-- Self-contained: all 17 modules are inlined below, so this needs no repo,
-- no loadstring and no HTTP. Paste the whole file into your executor.
-- Hosted modules version: amanrai011/opin-the-chat (main)

if getgenv and getgenv().OPINTHECHATBundleLoaded then
    warn("[OPINTHECHAT] Already running; rerun after the previous instance stops.")
end
if getgenv then
    getgenv().OPINTHECHATBundleLoaded = true
end

local Modules = {}
local REPO = "amanrai011/opin-the-chat"
local BRANCH = "main"

-- OPINTHECHAT | Modular Client Loader
-- Rebrand: edit src/Brand.lua. It sets the window name, log tag, settings file,
-- global keys, and the hosted repo used for every module download.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Enemies = workspace:WaitForChild("Enemies")
local Net = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")

local RegisterAttack = Net:WaitForChild("RE/RegisterAttack")
local RegisterHit = Net:WaitForChild("RE/RegisterHit")
local CommF = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CommF_")


local Env = (type(getgenv) == "function" and getgenv()) or _G

-- ===== Brand.lua =====
do
    local function chunk()
        -- Brand.lua | Single source of truth for the client's identity.
        -- Change the values below to rename the whole script: window title, log tag,
        -- saved settings file, global keys, and the module download URL.

        return {
            Name = "OPINTHECHAT",            -- window title
            Short = "OP",                    -- initials shown on the logo / minimised bubble
            Tag = "[OPINTHECHAT]",           -- prefix on console warnings
            GuiName = "OPINTHECHATUI",       -- ScreenGui instance name
            SettingsFile = "OPINTHECHAT_Settings.json",
            LegacySettingsFile = "MyBloxFruitScript_Settings.json", -- migrated on first run
            EnvPrefix = "OPINTHECHAT",       -- getgenv() key prefix (keeps reloads separate)
            Repo = "amanrai011/opin-the-chat", -- raw.githubusercontent.com/<Repo>/<Branch>
            Branch = "main",
            Build = "20261210-3",
        }
    end
    Modules["Brand"] = chunk()
end

-- ===== Config.lua =====
do
    local function chunk()
        return function(Env, Brand)
            local HttpService = game:GetService("HttpService")
            Brand = Brand or {
                Name = "OPINTHECHAT",
                Tag = "[OPINTHECHAT]",
                EnvPrefix = "OPINTHECHAT",
                SettingsFile = "OPINTHECHAT_Settings.json",
            }
            local SETTINGS_FILE = Brand.SettingsFile
            local LEGACY_SETTINGS_FILE = Brand.LegacySettingsFile
            local SETTINGS_VERSION = 4
            local HasFileStorage = type(readfile) == "function" and type(writefile) == "function"

            local ValidFarmWeapons = {
                Melee = true,
                Sword = true,
                Gun = true,
                ["Blox Fruit"] = true,
            }

            local function ReadSettingsFile(FileName)
                if not HasFileStorage or type(FileName) ~= "string" or FileName == "" then
                    return nil
                end

                local ReadSuccess, Raw = pcall(readfile, FileName)
                if not ReadSuccess or type(Raw) ~= "string" or Raw == "" then
                    return nil
                end

                local DecodeSuccess, Data = pcall(function()
                    return HttpService:JSONDecode(Raw)
                end)

                -- Versions 1 through 3 are migrated in memory; the next save writes version 4.
                if not DecodeSuccess or type(Data) ~= "table"
                    or (Data.Version ~= 1 and Data.Version ~= 2 and Data.Version ~= 3 and Data.Version ~= SETTINGS_VERSION) then
                    warn(Brand.Tag .. " Saved settings file " .. tostring(FileName) .. " is invalid or uses an unsupported version.")
                    return nil
                end

                return Data
            end

            -- Prefer the branded file; fall back once to the previous name so saved
            -- preferences survive the rename.
            local SavedSettings = ReadSettingsFile(SETTINGS_FILE)
            local MigratedSettings = false
            if not SavedSettings and LEGACY_SETTINGS_FILE then
                SavedSettings = ReadSettingsFile(LEGACY_SETTINGS_FILE)
                MigratedSettings = SavedSettings ~= nil
            end

            local ConfigKey = Brand.EnvPrefix .. "Config"
            local Config = Env[ConfigKey]
            if type(Config) ~= "table" then
                Config = {}
                Env[ConfigKey] = Config
            end

            if SavedSettings then
                if SavedSettings.AttackSpeed ~= nil then
                    Config.AttackSpeed = SavedSettings.AttackSpeed
                end
                if SavedSettings.AttackRange ~= nil then
                    Config.AttackRange = SavedSettings.AttackRange
                end
                if type(SavedSettings.FreezeTargets) == "boolean" then
                    Config.FreezeTargets = SavedSettings.FreezeTargets
                end
                if SavedSettings.AutoStatAmount ~= nil then
                    Config.AutoStatAmount = SavedSettings.AutoStatAmount
                end
                if type(SavedSettings.AutoStatPriority) == "table" then
                    Config.AutoStatPriority = SavedSettings.AutoStatPriority
                end
                if type(SavedSettings.FarmWeapon) == "string"
                    and ValidFarmWeapons[SavedSettings.FarmWeapon] then
                    Config.FarmWeapon = SavedSettings.FarmWeapon
                end
                if SavedSettings.FarmBringDistance ~= nil then
                    local SavedDistance = tonumber(SavedSettings.FarmBringDistance)
                    -- 300 was the old default. Move that default to 200, but preserve custom values.
                    if SavedSettings.Version < SETTINGS_VERSION and SavedDistance == 300 then
                        SavedDistance = 200
                    end
                    Config.FarmBringDistance = SavedDistance
                end
                if type(SavedSettings.AutoHakiEnabled) == "boolean" then
                    Config.AutoHakiEnabled = SavedSettings.AutoHakiEnabled
                end
                if type(SavedSettings.WalkOnWaterEnabled) == "boolean" then
                    Config.WalkOnWaterEnabled = SavedSettings.WalkOnWaterEnabled
                end
            end

            local StatOptions = {
                { Label = "Melee", Value = "Melee" },
                { Label = "Defense", Value = "Defense" },
                { Label = "Sword", Value = "Sword" },
                { Label = "Gun", Value = "Gun" },
                { Label = "Blox Fruit", Value = "Demon Fruit" },
                { Label = "None", Value = "None" },
            }

            local ValidStatValues = {}
            local StatLabels = {}
            for _, Option in ipairs(StatOptions) do
                ValidStatValues[Option.Value] = true
                StatLabels[Option.Value] = Option.Label
            end

            local DefaultPriority = { "Melee", "Defense", "Sword" }

            -- Auto Farm/attack/stat toggles are session-only; Bring and Haki preferences persist.
            Config.Enabled = false
            Config.FreezeTargets = Config.FreezeTargets == true
            Config.AutoStatEnabled = false
            Config.AutoFarmEnabled = false
            if SavedSettings and type(SavedSettings.AutoFarmBringEnabled) == "boolean" then
                Config.AutoFarmBringEnabled = SavedSettings.AutoFarmBringEnabled
            else
                Config.AutoFarmBringEnabled = true
            end
            Config.AutoHakiEnabled = Config.AutoHakiEnabled ~= false
            Config.WalkOnWaterEnabled = Config.WalkOnWaterEnabled == true
            Config.AttackSpeed = math.clamp(tonumber(Config.AttackSpeed) or 0.12, 0.12, 0.14)
            Config.AttackRange = math.clamp(tonumber(Config.AttackRange) or 60, 55, 60)
            Config.AutoStatAmount = math.clamp(math.floor(tonumber(Config.AutoStatAmount) or 1), 1, 1000)
            Config.FarmWeapon = ValidFarmWeapons[Config.FarmWeapon] and Config.FarmWeapon or "Melee"
            Config.FarmBringDistance = math.clamp(
                math.floor((tonumber(Config.FarmBringDistance) or 200) / 10 + 0.5) * 10,
                30,
                1000
            )

            if type(Config.AutoStatPriority) ~= "table" then
                Config.AutoStatPriority = {}
            end

            local UsedPriorities = {}
            for Index = 1, 3 do
                local Value = Config.AutoStatPriority[Index]
                if not ValidStatValues[Value] then
                    Value = DefaultPriority[Index]
                end

                if Value ~= "None" and UsedPriorities[Value] then
                    for _, DefaultValue in ipairs(DefaultPriority) do
                        if not UsedPriorities[DefaultValue] then
                            Value = DefaultValue
                            break
                        end
                    end
                end

                Config.AutoStatPriority[Index] = Value
                if Value ~= "None" then
                    UsedPriorities[Value] = true
                end
            end

            local StateKey = Brand.EnvPrefix .. "State"
            local State = Env[StateKey]
            if type(State) ~= "table" then
                State = {
                    Generation = 0,
                    TargetCount = 0,
                }
                Env[StateKey] = State
            end

            State.FrozenNPCs = type(State.FrozenNPCs) == "table" and State.FrozenNPCs or {}
            State.RegisterHit = nil
            State.HitId = nil
            State.HookInstalled = nil
            State.HookError = nil
            State.LastError = nil
            State.ManualFastAttackEnabled = false
            State.AutoFarmAttackEnabled = false
            State.AutoFarmTargetName = nil
            State.AutoFarmLockEnabled = false

            if type(State.UIConnections) == "table" then
                for _, Connection in ipairs(State.UIConnections) do
                    pcall(function()
                        Connection:Disconnect()
                    end)
                end
            end
            State.UIConnections = {}

            State.Generation = (State.Generation or 0) + 1
            State.Config = Config
            State.TargetCount = 0

            local Generation = State.Generation

            local function KeepUIConnection(Connection)
                State.UIConnections[#State.UIConnections + 1] = Connection
                return Connection
            end

            local SaveQueued = false

            local function SaveSettings()
                if not HasFileStorage then
                    return false
                end

                if SaveQueued then
                    return true
                end

                SaveQueued = true
                task.delay(0.7, function()
                    SaveQueued = false
                    if State.Generation ~= Generation then
                        return
                    end

                    local Data = {
                        Version = SETTINGS_VERSION,
                        AttackSpeed = Config.AttackSpeed,
                        AttackRange = Config.AttackRange,
                        FreezeTargets = Config.FreezeTargets == true,
                        AutoStatAmount = Config.AutoStatAmount,
                        AutoStatPriority = {
                            Config.AutoStatPriority[1],
                            Config.AutoStatPriority[2],
                            Config.AutoStatPriority[3],
                        },
                        FarmWeapon = Config.FarmWeapon,
                        FarmBringDistance = Config.FarmBringDistance,
                        AutoHakiEnabled = Config.AutoHakiEnabled == true,
                        WalkOnWaterEnabled = Config.WalkOnWaterEnabled == true,
                        AutoFarmBringEnabled = Config.AutoFarmBringEnabled == true,
                    }

                    local EncodeSuccess, Encoded = pcall(function()
                        return HttpService:JSONEncode(Data)
                    end)
                    if not EncodeSuccess then
                        warn(Brand.Tag .. " Could not encode settings: " .. tostring(Encoded))
                        return
                    end

                    local WriteSuccess, WriteError = pcall(writefile, SETTINGS_FILE, Encoded)
                    if not WriteSuccess then
                        warn(Brand.Tag .. " Could not save settings: " .. tostring(WriteError))
                    end
                end)

                return true
            end

            if not HasFileStorage then
                warn(Brand.Tag .. " Persistent settings unavailable: executor must support readfile and writefile.")
            end

            -- Write the migrated values under the new file name right away.
            if MigratedSettings then
                SaveSettings()
            end

            return {
                Brand = Brand,
                Config = Config,
                State = State,
                Generation = Generation,
                StatOptions = StatOptions,
                StatLabels = StatLabels,
                KeepUIConnection = KeepUIConnection,
                SaveSettings = SaveSettings,
            }
        end
    end
    Modules["Config"] = chunk()
end

-- ===== EnemyUtils.lua =====
do
    local function chunk()
        -- Shared living enemy lookup and event-driven NPC/spawn indexes.

        return function(Context)
            local Enemies = Context.Enemies
            local Workspace = Context.Workspace or workspace
            local State = Context.State or {}

            local function KeepConnection(Connection)
                if type(Context.KeepUIConnection) == "function" then
                    Context.KeepUIConnection(Connection)
                end
                return Connection
            end

            local function GetHumanoid(Model)
                return Model and Model:FindFirstChildOfClass("Humanoid") or nil
            end

            local function GetRoot(Model)
                if not Model then
                    return nil
                end

                local Root = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart
                if Root and Root:IsA("BasePart") then
                    return Root
                end

                return nil
            end

            -- Capture each NPC's first stable root position as its spawn/leash origin.
            -- Keep it for the model's lifetime; never replace it with a later roaming position.
            local SpawnOrigins = type(State.EnemySpawnOrigins) == "table"
                and State.EnemySpawnOrigins
                or setmetatable({}, { __mode = "k" })
            State.EnemySpawnOrigins = SpawnOrigins
            local ModelConnections = setmetatable({}, { __mode = "k" })

            local function CaptureSpawnOrigin(Model)
                if SpawnOrigins[Model] ~= nil then
                    return SpawnOrigins[Model]
                end

                local Root = GetRoot(Model)
                if Root and Root.Parent then
                    SpawnOrigins[Model] = Root.Position
                end

                return SpawnOrigins[Model]
            end

            local function GetSpawnOrigin(Model)
                if not Model then
                    return nil
                end

                return SpawnOrigins[Model] or CaptureSpawnOrigin(Model)
            end

            local function IsAliveEnemy(Model, Name)
                if not Model or not Model:IsA("Model") or Model.Parent ~= Enemies then
                    return false
                end

                if Name and Model.Name ~= Name then
                    return false
                end

                local Humanoid = GetHumanoid(Model)
                return Humanoid ~= nil and Humanoid.Health > 0 and GetRoot(Model) ~= nil
            end

            -- NPC names are stable during a spawn's lifetime. Keep an index by name so
            -- farm-only queries do not enumerate every child in Workspace.Enemies.
            local IndexedModels = setmetatable({}, { __mode = "k" })
            local ModelsByName = {}

            local function AddToNameIndex(Model, Name)
                local Bucket = ModelsByName[Name]
                if not Bucket then
                    Bucket = setmetatable({}, { __mode = "k" })
                    ModelsByName[Name] = Bucket
                end
                Bucket[Model] = true
            end

            local function RemoveFromNameIndex(Model, Name)
                local Bucket = Name and ModelsByName[Name]
                if not Bucket then
                    return
                end

                Bucket[Model] = nil
                if next(Bucket) == nil then
                    ModelsByName[Name] = nil
                end
            end

            local function TrackModel(Model)
                if not Model or not Model:IsA("Model") or IndexedModels[Model] then
                    return
                end

                IndexedModels[Model] = Model.Name
                AddToNameIndex(Model, Model.Name)
                CaptureSpawnOrigin(Model)

                -- Some streamed models are parented before HumanoidRootPart arrives.
                -- Capture on that first child event rather than sampling a later roaming position.
                if not SpawnOrigins[Model] and not ModelConnections[Model] then
                    ModelConnections[Model] = KeepConnection(Model.ChildAdded:Connect(function(Child)
                        if Child.Name == "HumanoidRootPart" or Child == Model.PrimaryPart then
                            CaptureSpawnOrigin(Model)
                            local Connection = ModelConnections[Model]
                            if Connection then
                                Connection:Disconnect()
                                ModelConnections[Model] = nil
                            end
                        end
                    end))
                end
            end

            local function UntrackModel(Model)
                local Name = IndexedModels[Model]
                if Name ~= nil then
                    RemoveFromNameIndex(Model, Name)
                    IndexedModels[Model] = nil
                end

                local Connection = ModelConnections[Model]
                if Connection then
                    Connection:Disconnect()
                    ModelConnections[Model] = nil
                end
            end

            for _, Model in ipairs(Enemies:GetChildren()) do
                TrackModel(Model)
            end

            KeepConnection(Enemies.ChildAdded:Connect(TrackModel))
            KeepConnection(Enemies.ChildRemoved:Connect(UntrackModel))

            local function GetCandidateSet(NameFilter)
                if type(NameFilter) == "string" then
                    return ModelsByName[NameFilter]
                end
                return IndexedModels
            end

            local function GetAlive(Name)
                local Result = {}
                local Candidates = GetCandidateSet(Name)
                if not Candidates then
                    return Result
                end

                for Model in pairs(Candidates) do
                    if IsAliveEnemy(Model, Name) then
                        Result[#Result + 1] = Model
                    end
                end

                return Result
            end

            local function FindNearest(Name, Origin)
                if typeof(Origin) ~= "Vector3" then
                    return nil
                end

                local Candidates = GetCandidateSet(Name)
                if not Candidates then
                    return nil
                end

                local BestModel
                local BestHumanoid
                local BestRoot
                local BestDistance = math.huge

                for Model in pairs(Candidates) do
                    if IsAliveEnemy(Model, Name) then
                        local Root = GetRoot(Model)
                        local Distance = (Root.Position - Origin).Magnitude

                        if Distance < BestDistance then
                            BestModel = Model
                            BestHumanoid = GetHumanoid(Model)
                            BestRoot = Root
                            BestDistance = Distance
                        end
                    end
                end

                return BestModel, BestHumanoid, BestRoot, BestDistance
            end

            local function GetTargets(Origin, Range, Limit, NameFilter)
                local Targets = {}
                local RangeSquared = Range * Range
                local Candidates = GetCandidateSet(NameFilter)
                if not Candidates then
                    return Targets
                end

                for Model in pairs(Candidates) do
                    if IsAliveEnemy(Model, NameFilter) then
                        local Humanoid = GetHumanoid(Model)
                        local RootPart = GetRoot(Model)
                        local HitPart = Model:FindFirstChild("Head") or RootPart
                        local Offset = RootPart.Position - Origin
                        local DistanceSquared = Offset:Dot(Offset)

                        if HitPart
                            and HitPart:IsA("BasePart")
                            and DistanceSquared <= RangeSquared then
                            Targets[#Targets + 1] = {
                                Model = Model,
                                Humanoid = Humanoid,
                                RootPart = RootPart,
                                HitPart = HitPart,
                                DistanceSquared = DistanceSquared,
                            }
                        end
                    end
                end

                table.sort(Targets, function(A, B)
                    return A.DistanceSquared < B.DistanceSquared
                end)

                if Limit then
                    Limit = math.max(1, math.floor(Limit))
                    for Index = #Targets, Limit + 1, -1 do
                        Targets[Index] = nil
                    end
                end

                return Targets
            end

            local function GetTargetParts(Origin, Range, NameFilter)
                local Targets = {}
                local RangeSquared = Range * Range
                local Candidates = GetCandidateSet(NameFilter)
                if not Candidates then
                    return Targets
                end

                for Model in pairs(Candidates) do
                    if IsAliveEnemy(Model, NameFilter) then
                        local Root = GetRoot(Model)
                        local Offset = Root.Position - Origin

                        if Offset:Dot(Offset) <= RangeSquared then
                            Targets[#Targets + 1] = Root
                        end
                    end
                end

                return Targets
            end

            local function NormalizeSpawnName(Name)
                return string.lower(
                    tostring(Name):gsub("%s*%b[]", ""):gsub("%s+", " "):match("^%s*(.-)%s*$")
                )
            end

            local function GetInstanceCFrame(InstanceValue)
                if not InstanceValue then
                    return nil
                end

                if InstanceValue:IsA("BasePart") then
                    return InstanceValue.CFrame
                elseif InstanceValue:IsA("Attachment") then
                    return InstanceValue.WorldCFrame
                elseif InstanceValue:IsA("Model") then
                    local Success, Result = pcall(function()
                        return InstanceValue:GetPivot()
                    end)
                    if Success then
                        return Result
                    end
                end

                local Part = InstanceValue:FindFirstChildWhichIsA("BasePart", true)
                if Part then
                    return Part.CFrame
                end

                local Attachment = InstanceValue:FindFirstChildWhichIsA("Attachment", true)
                return Attachment and Attachment.WorldCFrame or nil
            end

            -- Build the spawn index once, then maintain it as streamed/changed
            -- descendants arrive or leave. Position is still read live on lookup.
            local SpawnFolder = nil
            local SpawnIndex = {}
            local SpawnKeys = setmetatable({}, { __mode = "k" })
            local SpawnConnections = {}

            local function RemoveSpawnInstance(InstanceValue)
                local Key = SpawnKeys[InstanceValue]
                if not Key then
                    return
                end

                local Bucket = SpawnIndex[Key]
                if Bucket then
                    Bucket[InstanceValue] = nil
                    if next(Bucket) == nil then
                        SpawnIndex[Key] = nil
                    end
                end

                SpawnKeys[InstanceValue] = nil
            end

            local function TrackSpawnInstance(InstanceValue)
                if not InstanceValue then
                    return
                end

                local Key = NormalizeSpawnName(InstanceValue.Name)
                if Key == "" or SpawnKeys[InstanceValue] == Key then
                    return
                end

                RemoveSpawnInstance(InstanceValue)

                local Bucket = SpawnIndex[Key]
                if not Bucket then
                    Bucket = setmetatable({}, { __mode = "k" })
                    SpawnIndex[Key] = Bucket
                end

                Bucket[InstanceValue] = true
                SpawnKeys[InstanceValue] = Key
            end

            local function BindSpawnFolder(Folder)
                if SpawnFolder == Folder then
                    return
                end

                for _, Connection in ipairs(SpawnConnections) do
                    pcall(function()
                        Connection:Disconnect()
                    end)
                end
                table.clear(SpawnConnections)
                table.clear(SpawnIndex)
                table.clear(SpawnKeys)
                SpawnFolder = Folder

                if not Folder then
                    return
                end

                for _, InstanceValue in ipairs(Folder:GetDescendants()) do
                    TrackSpawnInstance(InstanceValue)
                end

                SpawnConnections[#SpawnConnections + 1] =
                    KeepConnection(Folder.DescendantAdded:Connect(TrackSpawnInstance))
                SpawnConnections[#SpawnConnections + 1] =
                    KeepConnection(Folder.DescendantRemoving:Connect(RemoveSpawnInstance))
            end

            local function RefreshSpawnFolder()
                local WorldOrigin = Workspace:FindFirstChild("_WorldOrigin")
                local Folder = WorldOrigin and WorldOrigin:FindFirstChild("EnemySpawns")
                BindSpawnFolder(Folder)
            end

            local function GetSpawnCFrames(Name)
                RefreshSpawnFolder()

                local WantedName = NormalizeSpawnName(Name)
                local Bucket = SpawnIndex[WantedName]
                if not Bucket then
                    return {}
                end

                local Results = {}
                local SeenPositions = {}

                for InstanceValue in pairs(Bucket) do
                    if InstanceValue.Parent then
                        local SpawnCFrame = GetInstanceCFrame(InstanceValue)
                        if SpawnCFrame then
                            local Position = SpawnCFrame.Position
                            local Key = string.format(
                                "%.1f:%.1f:%.1f",
                                Position.X,
                                Position.Y,
                                Position.Z
                            )

                            if not SeenPositions[Key] then
                                SeenPositions[Key] = true
                                Results[#Results + 1] = SpawnCFrame
                            end
                        end
                    end
                end

                return Results
            end

            local function GetSpawnCFrame(Name, Origin)
                local Spawns = GetSpawnCFrames(Name)
                local Best
                local BestDistance = math.huge

                for _, SpawnCFrame in ipairs(Spawns) do
                    local Distance = typeof(Origin) == "Vector3"
                        and (SpawnCFrame.Position - Origin).Magnitude
                        or 0

                    if not Best or Distance < BestDistance then
                        Best = SpawnCFrame
                        BestDistance = Distance
                    end
                end

                return Best
            end

            return {
                GetHumanoid = GetHumanoid,
                GetRoot = GetRoot,
                GetSpawnOrigin = GetSpawnOrigin,
                IsAliveEnemy = IsAliveEnemy,
                GetAlive = GetAlive,
                FindNearest = FindNearest,
                GetTargets = GetTargets,
                GetTargetParts = GetTargetParts,
                GetSpawnCFrames = GetSpawnCFrames,
                GetSpawnCFrame = GetSpawnCFrame,
            }
        end
    end
    Modules["EnemyUtils"] = chunk()
end

-- ===== UI.lua =====
do
    local function chunk()
        return function(Context)
            local LocalPlayer = Context.LocalPlayer
            local UserInputService = Context.UserInputService
            local KeepUIConnection = Context.KeepUIConnection
            local Brand = Context.Brand or {
                Name = "OPINTHECHAT",
                Short = "OP",
                GuiName = "OPINTHECHATUI",
                Build = "dev",
            }

            local MIN_WIDTH = 640
            local MIN_HEIGHT = 340
            local MAX_WIDTH = 1180
            local MAX_HEIGHT = 800
            local MINIMIZED_SIZE = 52
            local SIDEBAR_WIDTH = 216
            local HEADER_HEIGHT = 64
            local NAV_HEIGHT = 38

            local function Create(ClassName, Properties, Parent)
                local Object = Instance.new(ClassName)
                for Property, Value in pairs(Properties) do
                    Object[Property] = Value
                end
                Object.Parent = Parent
                return Object
            end

            local function AddCorner(Object, Radius)
                return Create("UICorner", {
                    CornerRadius = UDim.new(0, Radius),
                }, Object)
            end

            local function AddStroke(Object, Color, Transparency, Thickness)
                return Create("UIStroke", {
                    Color = Color,
                    Transparency = Transparency or 0,
                    Thickness = Thickness or 1,
                }, Object)
            end

            local function GetGuiParent()
                if type(gethui) == "function" then
                    local Success, Result = pcall(gethui)
                    if Success and Result then
                        return Result
                    end
                end

                return Context.CoreGui
            end

            local GuiParent = GetGuiParent()
            pcall(function()
                local Existing = GuiParent:FindFirstChild(Brand.GuiName)
                if Existing then
                    Existing:Destroy()
                end
            end)

            local ScreenGui = Create("ScreenGui", {
                Name = Brand.GuiName,
                ResetOnSpawn = false,
                IgnoreGuiInset = true,
                DisplayOrder = 900,
                ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
            }, nil)

            local ParentSuccess = pcall(function()
                ScreenGui.Parent = GuiParent
            end)

            if not ParentSuccess then
                ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
            end

            -- Monochrome dark palette: near-black shell, soft white text and controls.
            local Colors = {
                Background = Color3.fromRGB(10, 10, 12),
                Sidebar = Color3.fromRGB(14, 14, 17),
                Panel = Color3.fromRGB(20, 20, 24),
                PanelHover = Color3.fromRGB(30, 30, 36),
                Track = Color3.fromRGB(38, 38, 45),
                Fill = Color3.fromRGB(232, 232, 238),
                Text = Color3.fromRGB(242, 242, 246),
                Muted = Color3.fromRGB(138, 138, 148),
                Border = Color3.fromRGB(34, 34, 40),
                Accent = Color3.fromRGB(232, 232, 238),
                AccentAlt = Color3.fromRGB(150, 150, 165),
                AccentSoft = Color3.fromRGB(30, 30, 36),
                OnAccent = Color3.fromRGB(12, 12, 14),
            }

            local Main = Create("Frame", {
                Name = "Main",
                AnchorPoint = Vector2.new(0, 0),
                Position = UDim2.new(0.5, -470, 0, 70),
                Size = UDim2.fromOffset(940, 560),
                BackgroundColor3 = Colors.Background,
                BorderSizePixel = 0,
                ClipsDescendants = true,
            }, ScreenGui)
            local MainCorner = AddCorner(Main, 14)
            AddStroke(Main, Colors.Border, 0.15)

            local Sidebar = Create("Frame", {
                Name = "Sidebar",
                Size = UDim2.fromOffset(SIDEBAR_WIDTH, 0) + UDim2.fromScale(0, 1),
                BackgroundColor3 = Colors.Sidebar,
                BorderSizePixel = 0,
                ClipsDescendants = true,
            }, Main)

            local SidebarDivider = Create("Frame", {
                Name = "SidebarDivider",
                Position = UDim2.new(1, -1, 0, 0),
                Size = UDim2.new(0, 1, 1, 0),
                BackgroundColor3 = Colors.Border,
                BorderSizePixel = 0,
            }, Sidebar)

            local BrandBlock = Create("Frame", {
                Name = "BrandBlock",
                Position = UDim2.fromOffset(0, 0),
                Size = UDim2.new(1, 0, 0, 66),
                BackgroundTransparency = 1,
            }, Sidebar)

            local BrandLogo = Create("Frame", {
                Name = "BrandLogo",
                Position = UDim2.fromOffset(16, 16),
                Size = UDim2.fromOffset(34, 34),
                BackgroundColor3 = Colors.Fill,
                BorderSizePixel = 0,
            }, BrandBlock)
            AddCorner(BrandLogo, 17)

            Create("TextLabel", {
                Name = "BrandInitials",
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Text = Brand.Short,
                TextColor3 = Colors.OnAccent,
                TextSize = 13,
                Font = Enum.Font.GothamBold,
            }, BrandLogo)

            Create("TextLabel", {
                Name = "BrandName",
                Position = UDim2.fromOffset(60, 17),
                Size = UDim2.new(1, -70, 0, 16),
                BackgroundTransparency = 1,
                Text = Brand.Name,
                TextColor3 = Colors.Text,
                TextSize = 13,
                Font = Enum.Font.GothamBold,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, BrandBlock)

            Create("TextLabel", {
                Name = "BrandGame",
                Position = UDim2.fromOffset(60, 33),
                Size = UDim2.new(1, -70, 0, 14),
                BackgroundTransparency = 1,
                Text = "Blox Fruits",
                TextColor3 = Colors.Muted,
                TextSize = 10,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, BrandBlock)

            local NavList = Create("ScrollingFrame", {
                Name = "NavList",
                Position = UDim2.fromOffset(0, 66),
                Size = UDim2.new(1, 0, 1, -66 - 84),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                CanvasSize = UDim2.new(0, 0, 0, 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                ScrollingDirection = Enum.ScrollingDirection.Y,
                ScrollBarThickness = 0,
                ElasticBehavior = Enum.ElasticBehavior.Never,
            }, Sidebar)

            Create("UIPadding", {
                PaddingLeft = UDim.new(0, 10),
                PaddingRight = UDim.new(0, 10),
                PaddingTop = UDim.new(0, 2),
            }, NavList)

            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                HorizontalAlignment = Enum.HorizontalAlignment.Left,
                VerticalAlignment = Enum.VerticalAlignment.Top,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 3),
            }, NavList)

            -- Nav icons are drawn from primitives so they never depend on font glyphs.
            local function DrawIcon(Parent, Kind, Size, Color, ExactPosition)
                local Box = Create("Frame", {
                    Name = "Icon",
                    AnchorPoint = Vector2.new(0, 0.5),
                    Size = UDim2.fromOffset(Size, Size),
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                }, Parent)

                if ExactPosition then
                    Box.AnchorPoint = Vector2.new(0, 0)
                    Box.Position = ExactPosition
                else
                    Box.Position = UDim2.new(0, 12, 0.5, 0)
                end
                local Center = Size / 2

                local function Bar(Width, Height, XOffset, YOffset, Rotation)
                    return Create("Frame", {
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromOffset(Center + XOffset, Center + YOffset),
                        Size = UDim2.fromOffset(Width, Height),
                        Rotation = Rotation or 0,
                        BackgroundColor3 = Color,
                        BorderSizePixel = 0,
                    }, Box)
                end

                if Kind == "home" then
                    AddCorner(Bar(9, 8, 0, 2.5, 0), 2)
                    local Roof = Bar(9, 9, 0, -3, 45)
                    AddCorner(Roof, 1)
                elseif Kind == "info" then
                    local Ring = Bar(11, 11, 0, 0, 0)
                    AddCorner(Ring, 6)
                    AddStroke(Ring, Color, 0, 1.4)
                    Ring.BackgroundTransparency = 1
                    Bar(2, 5, 0, 1, 0)
                    Bar(2, 2, 0, -3, 0)
                elseif Kind == "farm" then
                    local Left = Bar(2, 12, 0, 0, 45)
                    local Right = Bar(2, 12, 0, 0, -45)
                    AddCorner(Left, 1)
                    AddCorner(Right, 1)
                elseif Kind == "settings" then
                    local Ring = Bar(12, 12, 0, 0, 0)
                    AddCorner(Ring, 6)
                    AddStroke(Ring, Color, 0, 1.4)
                    Ring.BackgroundTransparency = 1
                    Bar(3, 3, 0, 0, 0)
                elseif Kind == "shop" then
                    local Bag = Bar(11, 9, 0, 1, 0)
                    AddCorner(Bag, 2)
                    local Handle = Bar(6, 4, 0, -5, 0)
                    AddCorner(Handle, 2)
                    AddStroke(Handle, Color, 0, 1.4)
                    Handle.BackgroundTransparency = 1
                elseif Kind == "fruit" then
                    local Body = Bar(11, 11, 0, 1, 0)
                    AddCorner(Body, 6)
                    Bar(2, 4, 2, -6, 25)
                elseif Kind == "search" then
                    local Lens = Bar(9, 9, -1, -1, 0)
                    AddCorner(Lens, 5)
                    AddStroke(Lens, Color, 0, 1.4)
                    Lens.BackgroundTransparency = 1
                    Bar(2, 6, 5, 5, -45)
                else
                    local Dot = Bar(6, 6, 0, 0, 0)
                    AddCorner(Dot, 3)
                end

                return Box
            end

            local function CreateNavItem(Text, Order, IconKind)
                local Button = Create("TextButton", {
                    Name = Text .. "Nav",
                    LayoutOrder = Order,
                    Size = UDim2.new(1, 0, 0, NAV_HEIGHT),
                    BackgroundColor3 = Colors.PanelHover,
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    Text = "",
                    AutoButtonColor = false,
                    ClipsDescendants = true,
                }, NavList)
                AddCorner(Button, 9)

                local Highlight = Create("Frame", {
                    Name = "Highlight",
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.new(0, 3, 0.5, 0),
                    Size = UDim2.fromOffset(3, 16),
                    BackgroundColor3 = Colors.Accent,
                    BorderSizePixel = 0,
                    Visible = false,
                }, Button)
                AddCorner(Highlight, 2)

                local Icon = DrawIcon(Button, IconKind, 16, Colors.Muted)

                local Label = Create("TextLabel", {
                    Name = "Label",
                    Position = UDim2.fromOffset(36, 0),
                    Size = UDim2.new(1, -46, 1, 0),
                    BackgroundTransparency = 1,
                    Text = Text,
                    TextColor3 = Colors.Muted,
                    TextSize = 11.5,
                    Font = Enum.Font.GothamMedium,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                }, Button)

                return Button, Label, Icon, Highlight
            end

            -- Bottom profile card, mirroring the reference layout.
            local ProfileCard = Create("Frame", {
                Name = "ProfileCard",
                AnchorPoint = Vector2.new(0, 1),
                Position = UDim2.new(0, 10, 1, -12),
                Size = UDim2.new(1, -20, 0, 56),
                BackgroundColor3 = Colors.PanelHover,
                BorderSizePixel = 0,
            }, Sidebar)
            AddCorner(ProfileCard, 10)

            local Avatar = Create("Frame", {
                Name = "Avatar",
                Position = UDim2.fromOffset(10, 11),
                Size = UDim2.fromOffset(34, 34),
                BackgroundColor3 = Colors.Fill,
                BorderSizePixel = 0,
                ClipsDescendants = true,
            }, ProfileCard)
            AddCorner(Avatar, 17)

            Create("TextLabel", {
                Name = "AvatarInitials",
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Text = Brand.Short,
                TextColor3 = Colors.OnAccent,
                TextSize = 13,
                Font = Enum.Font.GothamBold,
            }, Avatar)

            local PlayerName = Create("TextLabel", {
                Name = "PlayerName",
                Position = UDim2.fromOffset(54, 12),
                Size = UDim2.new(1, -86, 0, 16),
                BackgroundTransparency = 1,
                Text = "Player",
                TextColor3 = Colors.Text,
                TextSize = 11.5,
                Font = Enum.Font.GothamBold,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, ProfileCard)

            local PlayerStatus = Create("TextLabel", {
                Name = "PlayerStatus",
                Position = UDim2.fromOffset(54, 28),
                Size = UDim2.new(1, -86, 0, 14),
                BackgroundTransparency = 1,
                Text = "Free  •  Blox Fruits",
                TextColor3 = Colors.Muted,
                TextSize = 9.5,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, ProfileCard)

            local StatusDot = Create("Frame", {
                Name = "StatusDot",
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(1, -16, 0, 29),
                Size = UDim2.fromOffset(7, 7),
                BackgroundColor3 = Color3.fromRGB(90, 200, 130),
                BorderSizePixel = 0,
            }, ProfileCard)
            AddCorner(StatusDot, 4)

            local Content = Create("Frame", {
                Name = "Content",
                Position = UDim2.fromOffset(SIDEBAR_WIDTH, 0),
                Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, 0),
                BackgroundColor3 = Colors.Background,
                BorderSizePixel = 0,
                ClipsDescendants = true,
            }, Main)

            local Header = Create("Frame", {
                Name = "Header",
                Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
                BackgroundTransparency = 1,
            }, Content)

            local PageIcon = Create("Frame", {
                Name = "PageIcon",
                Position = UDim2.fromOffset(22, 0),
                Size = UDim2.fromOffset(18, 18),
                BackgroundTransparency = 1,
            }, Header)
            PageIcon.Position = UDim2.new(0, 22, 0.5, 0)

            local PageTitle = Create("TextLabel", {
                Name = "PageTitle",
                Position = UDim2.fromOffset(52, 0),
                Size = UDim2.new(1, -344, 1, 0),
                BackgroundTransparency = 1,
                Text = "Farm",
                TextColor3 = Colors.Text,
                TextSize = 17,
                Font = Enum.Font.GothamBold,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, Header)

            local SearchBox = Create("Frame", {
                Name = "SearchBox",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -72, 0.5, 0),
                Size = UDim2.fromOffset(212, 32),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
            }, Header)
            AddCorner(SearchBox, 9)
            AddStroke(SearchBox, Colors.Border, 0.35)

            DrawIcon(SearchBox, "search", 13, Colors.Muted).Position = UDim2.new(0, 9, 0.5, 0)

            local SearchInput = Create("TextBox", {
                Name = "SearchInput",
                Position = UDim2.fromOffset(28, 0),
                Size = UDim2.new(1, -38, 1, 0),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = "",
                PlaceholderText = "Search",
                PlaceholderColor3 = Colors.Muted,
                TextColor3 = Colors.Text,
                TextSize = 11,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                ClearTextOnFocus = false,
            }, SearchBox)

            local MinimizeButton = Create("TextButton", {
                Name = "MinimizeButton",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -18, 0.5, 0),
                Size = UDim2.fromOffset(30, 30),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
                Text = "—",
                TextColor3 = Colors.Muted,
                TextSize = 14,
                Font = Enum.Font.GothamMedium,
                AutoButtonColor = false,
            }, Header)
            local MinimizeCorner = AddCorner(MinimizeButton, 9)
            AddStroke(MinimizeButton, Colors.Border, 0.4)

            local HeaderDivider = Create("Frame", {
                Name = "HeaderDivider",
                Position = UDim2.new(0, 0, 0, HEADER_HEIGHT - 1),
                Size = UDim2.new(1, 0, 0, 1),
                BackgroundColor3 = Colors.Border,
                BorderSizePixel = 0,
            }, Content)

            local Body = Create("Frame", {
                Name = "Body",
                Position = UDim2.fromOffset(0, HEADER_HEIGHT),
                Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT),
                BackgroundTransparency = 1,
                ClipsDescendants = true,
            }, Content)

            local DragArea = Create("TextButton", {
                Name = "DragArea",
                Position = UDim2.fromOffset(0, 0),
                Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = "",
                AutoButtonColor = false,
                Active = true,
                ZIndex = 0,
            }, Header)
            SearchBox.ZIndex = 3
            MinimizeButton.ZIndex = 3

            local function CreatePage(Name)
                local Page = Create("ScrollingFrame", {
                    Name = Name,
                    Size = UDim2.fromScale(1, 1),
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    Visible = false,
                    Active = true,
                    ClipsDescendants = true,
                    CanvasPosition = Vector2.zero,
                    CanvasSize = UDim2.new(0, 0, 0, 0),
                    AutomaticCanvasSize = Enum.AutomaticSize.Y,
                    ScrollingDirection = Enum.ScrollingDirection.Y,
                    ScrollBarThickness = 4,
                    ScrollBarImageColor3 = Colors.Muted,
                    ScrollBarImageTransparency = 0.5,
                    ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
                }, Body)

                -- No UIPadding here: feature modules position their cards with their own
                -- 12 px offsets and full-width sizes. Padding would double the inset.
                return Page
            end

            local AutoFarmPage = CreatePage("AutoFarmPage")
            local FastAttackPage = CreatePage("FastAttackPage")
            local MiscPage = CreatePage("MiscPage")
            local ShopPage = CreatePage("ShopPage")
            local FruitPage = CreatePage("FruitPage")
            local SettingsPage = CreatePage("SettingsPage")

            local ResizeHandle = Create("TextButton", {
                Name = "ResizeHandle",
                AnchorPoint = Vector2.new(1, 1),
                Position = UDim2.new(1, -4, 1, -4),
                Size = UDim2.fromOffset(20, 20),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = "",
                AutoButtonColor = false,
                Active = true,
                ZIndex = 10,
            }, Main)

            for Index = 1, 3 do
                Create("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.new(0.5, 2 + Index * 2, 0.5, 2 + Index * 2),
                    Size = UDim2.fromOffset(8, 1),
                    Rotation = -45,
                    BackgroundColor3 = Colors.Muted,
                    BorderSizePixel = 0,
                    ZIndex = 11,
                }, ResizeHandle)
            end

            local ActiveTab = "AutoFarm"
            local Minimized = false
            local ActiveSlider = nil
            local Dragging = false
            local Resizing = false
            local DragStart = nil
            local DragStartPosition = nil
            local ResizeStart = nil
            local ResizeStartSize = nil
            local ExpandedSize = Vector2.new(940, 560)

            local FarmNav = CreateNavItem("Farm", 1, "farm")
            local AttackNav = CreateNavItem("Attack", 2, "farm")
            local MiscNav = CreateNavItem("Misc", 3, "settings")
            local ShopNav = CreateNavItem("Shop", 4, "shop")
            local FruitNav = CreateNavItem("Fruit", 5, "fruit")
            local SettingsNav = CreateNavItem("Settings", 6, "settings")

            local TabButtons = {
                AutoFarm = FarmNav,
                FastAttack = AttackNav,
                Misc = MiscNav,
                Shop = ShopNav,
                Fruit = FruitNav,
                Settings = SettingsNav,
            }

            local Pages = {
                AutoFarm = AutoFarmPage,
                FastAttack = FastAttackPage,
                Misc = MiscPage,
                Shop = ShopPage,
                Fruit = FruitPage,
                Settings = SettingsPage,
            }

            local TabMeta = {
                AutoFarm = { Title = "Farm", Icon = "farm" },
                FastAttack = { Title = "Attack", Icon = "farm" },
                Misc = { Title = "Misc", Icon = "settings" },
                Shop = { Title = "Shop", Icon = "shop" },
                Fruit = { Title = "Fruit", Icon = "fruit" },
                Settings = { Title = "Settings", Icon = "settings" },
            }

            local function SetPageIcon(Kind)
                for _, Child in ipairs(PageIcon:GetChildren()) do
                    if Child:IsA("GuiObject") then
                        Child:Destroy()
                    end
                end

                DrawIcon(PageIcon, Kind, 18, Colors.Text, UDim2.fromOffset(0, 0))
            end

            local function RefreshTabs()
                for Name, Page in pairs(Pages) do
                    Page.Visible = ActiveTab == Name
                end

                for Name, Button in pairs(TabButtons) do
                    local IsActive = ActiveTab == Name
                    Button.BackgroundTransparency = IsActive and 0 or 1
                    Button.BackgroundColor3 = IsActive and Colors.PanelHover or Colors.Panel

                    local Label = Button:FindFirstChild("Label")
                    if Label then
                        Label.TextColor3 = IsActive and Colors.Text or Colors.Muted
                    end

                    local Highlight = Button:FindFirstChild("Highlight")
                    if Highlight then
                        Highlight.Visible = IsActive
                    end

                    local Icon = Button:FindFirstChild("Icon")
                    if Icon then
                        for _, Part in ipairs(Icon:GetDescendants()) do
                            if Part:IsA("Frame") then
                                Part.BackgroundColor3 = IsActive and Colors.Text or Colors.Muted
                            elseif Part:IsA("UIStroke") then
                                Part.Color = IsActive and Colors.Text or Colors.Muted
                            end
                        end
                    end
                end

                local Meta = TabMeta[ActiveTab]
                if Meta then
                    PageTitle.Text = Meta.Title
                    SetPageIcon(Meta.Icon)
                end
            end

            local RestoreButton = Create("TextButton", {
                Name = "RestoreButton",
                Size = UDim2.fromScale(1, 1),
                BackgroundColor3 = Colors.Sidebar,
                BorderSizePixel = 0,
                Text = Brand.Short,
                TextColor3 = Colors.Text,
                TextSize = 15,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false,
                Visible = false,
                ZIndex = 5,
            }, Main)
            AddCorner(RestoreButton, 16)

            local function GetViewportSize()
                local Viewport = ScreenGui.AbsoluteSize
                if Viewport.X <= 0 or Viewport.Y <= 0 then
                    local Camera = workspace.CurrentCamera
                    if Camera then
                        Viewport = Camera.ViewportSize
                    end
                end

                return Viewport
            end

            -- Fit the default window to small screens (phones) instead of overflowing.
            pcall(function()
                local Viewport = GetViewportSize()
                if Viewport.X > 0 and Viewport.Y > 0 then
                    local FitWidth = math.min(940, math.max(MIN_WIDTH, Viewport.X - 24))
                    local FitHeight = math.min(560, math.max(MIN_HEIGHT, Viewport.Y - 24))
                    Main.Size = UDim2.fromOffset(FitWidth, FitHeight)
                    Main.Position = UDim2.fromOffset(
                        math.max(8, (Viewport.X - FitWidth) / 2),
                        math.max(8, (Viewport.Y - FitHeight) / 2)
                    )
                    ExpandedSize = Vector2.new(FitWidth, FitHeight)
                end
            end)


            -- Search hides cards that contain no matching label text; clearing restores them.
            local HiddenBySearch = {}

            local function CardMatches(Card, Query)
                if Card:IsA("TextLabel") or Card:IsA("TextButton") or Card:IsA("TextBox") then
                    local Text = Card.Text
                    if type(Text) == "string" and string.find(string.lower(Text), Query, 1, true) then
                        return true
                    end
                end

                if Card:IsA("UIStroke") or Card:IsA("UICorner") or Card:IsA("UIPadding")
                    or Card:IsA("UIListLayout") or Card:IsA("UIGradient") then
                    return false
                end

                for _, Child in ipairs(Card:GetChildren()) do
                    if CardMatches(Child, Query) then
                        return true
                    end
                end

                return false
            end

            local function ApplySearch(RawQuery)
                local Page = Pages[ActiveTab]
                if not Page then
                    return
                end

                local Query = string.lower(RawQuery or "")
                Query = string.gsub(Query, "^%s+", "")
                Query = string.gsub(Query, "%s+$", "")

                for Card, WasVisible in pairs(HiddenBySearch) do
                    if Card.Parent then
                        Card.Visible = WasVisible
                    end
                end
                HiddenBySearch = {}

                if Query == "" then
                    return
                end

                for _, Card in ipairs(Page:GetChildren()) do
                    if Card:IsA("GuiObject") and Card.Visible and not CardMatches(Card, Query) then
                        HiddenBySearch[Card] = Card.Visible
                        Card.Visible = false
                    end
                end
            end

            SearchInput:GetPropertyChangedSignal("Text"):Connect(function()
                ApplySearch(SearchInput.Text)
            end)

            local function SetActiveTab(Name)
                ActiveTab = Name
                SearchInput.Text = ""
                ApplySearch("")
                RefreshTabs()
            end

            FarmNav.MouseButton1Click:Connect(function()
                SetActiveTab("AutoFarm")
            end)

            AttackNav.MouseButton1Click:Connect(function()
                SetActiveTab("FastAttack")
            end)

            MiscNav.MouseButton1Click:Connect(function()
                SetActiveTab("Misc")
            end)

            ShopNav.MouseButton1Click:Connect(function()
                SetActiveTab("Shop")
            end)

            FruitNav.MouseButton1Click:Connect(function()
                SetActiveTab("Fruit")
            end)

            SettingsNav.MouseButton1Click:Connect(function()
                SetActiveTab("Settings")
            end)

            local function RefreshIdentity()
                local Player = LocalPlayer
                if Player then
                    PlayerName.Text = Player.DisplayName ~= "" and Player.DisplayName or Player.Name
                    PlayerStatus.Text = "@" .. Player.Name
                end
            end

            RefreshIdentity()
            pcall(function()
                LocalPlayer:GetPropertyChangedSignal("DisplayName"):Connect(RefreshIdentity)
            end)

            local function SetMinimized(Value)
                local ShouldMinimize = Value == true
                if Minimized == ShouldMinimize then
                    return
                end

                if ShouldMinimize then
                    local CurrentSize = Main.AbsoluteSize
                    if CurrentSize.X >= MIN_WIDTH and CurrentSize.Y >= MIN_HEIGHT then
                        ExpandedSize = CurrentSize
                    end

                    Minimized = true
                    Sidebar.Visible = false
                    Content.Visible = false
                    ResizeHandle.Visible = false
                    RestoreButton.Visible = true
                    RestoreButton.Text = Brand.Short

                    Main.Size = UDim2.fromOffset(MINIMIZED_SIZE, MINIMIZED_SIZE)
                    MainCorner.CornerRadius = UDim.new(0, 16)
                else
                    Minimized = false
                    Main.Size = UDim2.fromOffset(ExpandedSize.X, ExpandedSize.Y)
                    Sidebar.Visible = true
                    Content.Visible = true
                    ResizeHandle.Visible = true
                    RestoreButton.Visible = false
                    MainCorner.CornerRadius = UDim.new(0, 14)

                    local Viewport = GetViewportSize()
                    local CurrentPosition = Main.AbsolutePosition
                    local NewX = math.clamp(
                        CurrentPosition.X,
                        8,
                        math.max(8, Viewport.X - ExpandedSize.X - 8)
                    )
                    local NewY = math.clamp(
                        CurrentPosition.Y,
                        8,
                        math.max(8, Viewport.Y - ExpandedSize.Y - 8)
                    )
                    Main.Position = UDim2.fromOffset(NewX, NewY)
                end
            end

            local function IsPrimaryInput(Input)
                return Input.UserInputType == Enum.UserInputType.MouseButton1
                    or Input.UserInputType == Enum.UserInputType.Touch
            end

            local function IsPointerMove(Input)
                return Input.UserInputType == Enum.UserInputType.MouseMovement
                    or Input.UserInputType == Enum.UserInputType.Touch
            end

            local function GetPointer(Input)
                return Vector2.new(Input.Position.X, Input.Position.Y)
            end

            -- The minimised bubble doubles as a drag handle; a small movement threshold
            -- keeps a plain click working as "restore".
            local BubblePressInput = nil
            local BubblePressStart = nil
            local BubblePressPosition = nil
            local BubbleMoved = false

            RestoreButton.InputBegan:Connect(function(Input)
                if not IsPrimaryInput(Input) or not Minimized then
                    return
                end

                BubblePressInput = Input
                BubblePressStart = GetPointer(Input)
                BubblePressPosition = Main.AbsolutePosition
                BubbleMoved = false
            end)

            MinimizeButton.MouseButton1Click:Connect(function()
                SetMinimized(true)
            end)

            DragArea.InputBegan:Connect(function(Input)
                if IsPrimaryInput(Input) and not Minimized then
                    Dragging = true
                    DragStart = GetPointer(Input)
                    DragStartPosition = Main.AbsolutePosition
                end
            end)

            ResizeHandle.InputBegan:Connect(function(Input)
                if IsPrimaryInput(Input) and not Minimized then
                    Resizing = true
                    ResizeStart = GetPointer(Input)
                    ResizeStartSize = Main.AbsoluteSize
                end
            end)

            KeepUIConnection(UserInputService.InputChanged:Connect(function(Input)
                if ActiveSlider and IsPointerMove(Input) then
                    ActiveSlider.SetFromX(Input.Position.X)
                end

                if BubblePressInput and Minimized and BubblePressStart and BubblePressPosition
                    and IsPointerMove(Input) then
                    local Delta = GetPointer(Input) - BubblePressStart
                    if Delta.Magnitude >= 6 then
                        BubbleMoved = true

                        local Viewport = GetViewportSize()
                        local NewX = math.clamp(
                            BubblePressPosition.X + Delta.X,
                            8,
                            math.max(8, Viewport.X - MINIMIZED_SIZE - 8)
                        )
                        local NewY = math.clamp(
                            BubblePressPosition.Y + Delta.Y,
                            8,
                            math.max(8, Viewport.Y - MINIMIZED_SIZE - 8)
                        )
                        Main.Position = UDim2.fromOffset(NewX, NewY)
                    end
                end

                if Dragging and DragStart and not Minimized and IsPointerMove(Input) then
                    local Delta = GetPointer(Input) - DragStart
                    local Viewport = GetViewportSize()
                    local NewX = math.clamp(
                        DragStartPosition.X + Delta.X,
                        8,
                        math.max(8, Viewport.X - Main.AbsoluteSize.X - 8)
                    )
                    local NewY = math.clamp(
                        DragStartPosition.Y + Delta.Y,
                        8,
                        math.max(8, Viewport.Y - Main.AbsoluteSize.Y - 8)
                    )
                    Main.Position = UDim2.fromOffset(NewX, NewY)
                end

                if Resizing and ResizeStart and ResizeStartSize and not Minimized and IsPointerMove(Input) then
                    local Delta = GetPointer(Input) - ResizeStart
                    local Viewport = GetViewportSize()
                    local AvailableWidth = math.max(
                        MIN_WIDTH,
                        Viewport.X - Main.AbsolutePosition.X - 8
                    )
                    local AvailableHeight = math.max(
                        MIN_HEIGHT,
                        Viewport.Y - Main.AbsolutePosition.Y - 8
                    )

                    local NewWidth = math.clamp(
                        ResizeStartSize.X + Delta.X,
                        MIN_WIDTH,
                        math.min(MAX_WIDTH, AvailableWidth)
                    )
                    local NewHeight = math.clamp(
                        ResizeStartSize.Y + Delta.Y,
                        MIN_HEIGHT,
                        math.min(MAX_HEIGHT, AvailableHeight)
                    )

                    ExpandedSize = Vector2.new(NewWidth, NewHeight)
                    Main.Size = UDim2.fromOffset(NewWidth, NewHeight)
                end
            end))

            KeepUIConnection(UserInputService.InputEnded:Connect(function(Input)
                local IsBubbleRelease = BubblePressInput ~= nil
                    and (
                        (BubblePressInput.UserInputType == Enum.UserInputType.MouseButton1
                            and Input.UserInputType == Enum.UserInputType.MouseButton1)
                        or (BubblePressInput.UserInputType == Enum.UserInputType.Touch
                            and Input.UserInputType == Enum.UserInputType.Touch)
                    )

                if IsBubbleRelease then
                    local WasDragged = BubbleMoved
                    BubblePressInput = nil
                    BubblePressStart = nil
                    BubblePressPosition = nil
                    BubbleMoved = false

                    if not WasDragged then
                        SetMinimized(false)
                    end
                end

                if IsPrimaryInput(Input) then
                    ActiveSlider = nil
                    Dragging = false
                    Resizing = false
                    DragStart = nil
                    ResizeStart = nil
                    ResizeStartSize = nil
                end
            end))

            RefreshTabs()

            return {
                ScreenGui = ScreenGui,
                Main = Main,
                Sidebar = Sidebar,
                Content = Content,
                Body = Body,
                Header = Header,
                AutoFarmPage = AutoFarmPage,
                FastAttackPage = FastAttackPage,
                MiscPage = MiscPage,
                ShopPage = ShopPage,
                FruitPage = FruitPage,
                SettingsPage = SettingsPage,
                Colors = Colors,
                Create = Create,
                AddCorner = AddCorner,
                AddStroke = AddStroke,
                KeepConnection = KeepUIConnection,
                SetActiveTab = SetActiveTab,
                SetMinimized = SetMinimized,
                SetActiveSlider = function(Slider)
                    ActiveSlider = Slider
                end,
            }
        end
    end
    Modules["UI"] = chunk()
end

-- ===== WeaponUtils.lua =====
do
    local function chunk()
        -- Blox Fruits | Shared Tool Equipment and Mouse Input
        -- Provides actual simulated left-click input for action-gated movement.

        return function(Context)
            local LocalPlayer = Context.LocalPlayer

            local function GetToolCategory(Tool)
                if not Tool or not Tool:IsA("Tool") then
                    return nil
                end

                local Tooltip = ""
                pcall(function()
                    Tooltip = Tool.ToolTip
                end)

                Tooltip = string.lower(tostring(Tooltip or ""))

                if Tooltip == "melee" or Tooltip == "sword" or Tooltip == "gun" then
                    return string.upper(string.sub(Tooltip, 1, 1)) .. string.sub(Tooltip, 2)
                end

                if Tooltip == "blox fruit" or Tooltip == "demon fruit" then
                    return "Blox Fruit"
                end

                if Tooltip == "" and string.lower(Tool.Name) == "combat" then
                    return "Melee"
                end

                return nil
            end

            local function FindTool(Category)
                local Character = LocalPlayer.Character
                local Backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
                    or LocalPlayer:FindFirstChild("Backpack")

                if not Character or not Backpack then
                    return nil
                end

                -- Prefer the already-equipped matching tool.
                for _, Tool in ipairs(Character:GetChildren()) do
                    if Tool:IsA("Tool") and GetToolCategory(Tool) == Category then
                        return Tool
                    end
                end

                for _, Tool in ipairs(Backpack:GetChildren()) do
                    if Tool:IsA("Tool") and GetToolCategory(Tool) == Category then
                        return Tool
                    end
                end

                return nil
            end

            local function Equip(Category)
                local Character = LocalPlayer.Character
                local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
                local Tool = FindTool(Category)

                if not Character or not Humanoid or not Tool then
                    return nil
                end

                if Tool.Parent ~= Character then
                    local Success = pcall(function()
                        Humanoid:EquipTool(Tool)
                    end)

                    if not Success or Tool.Parent ~= Character then
                        return nil
                    end
                end

                return Tool
            end

            local function GetExecutorFunction(Name)
                local Env = _G

                if type(getgenv) == "function" then
                    local Success, Result = pcall(getgenv)
                    if Success and type(Result) == "table" then
                        Env = Result
                    end
                end

                local Candidate = Env[Name]
                if type(Candidate) == "function" then
                    return Candidate
                end

                Candidate = _G[Name]
                if type(Candidate) == "function" then
                    return Candidate
                end

                return nil
            end

            local function ClickMouse1(Tool)
                local Character = LocalPlayer.Character
                if not Tool or not Tool:IsA("Tool") or Tool.Parent ~= Character then
                    return false, "Melee tool is not equipped"
                end

                -- Some executors expose a focus check. Do not send input to another app.
                local IsRobloxActive = GetExecutorFunction("isrbxactive")
                if IsRobloxActive then
                    local FocusSuccess, IsActive = pcall(IsRobloxActive)
                    if FocusSuccess and IsActive == false then
                        return false, "Roblox window is not focused"
                    end
                end

                -- Preferred executor API: one complete left mouse click, not Tool:Activate().
                local Mouse1Click = GetExecutorFunction("mouse1click")
                if Mouse1Click then
                    local Success, ErrorMessage = pcall(Mouse1Click)
                    if Success then
                        return true, "mouse1click"
                    end
                    warn(Context.Brand.Tag .. " mouse1click failed: " .. tostring(ErrorMessage))
                end

                -- Compatible fallback: explicitly send a press followed by a release.
                local Mouse1Press = GetExecutorFunction("mouse1press")
                local Mouse1Release = GetExecutorFunction("mouse1release")
                if Mouse1Press and Mouse1Release then
                    local PressSuccess, PressError = pcall(Mouse1Press)
                    if PressSuccess then
                        task.wait(0.08)
                        local ReleaseSuccess, ReleaseError = pcall(Mouse1Release)
                        if ReleaseSuccess then
                            return true, "mouse1press/mouse1release"
                        end
                        return false, "mouse1release failed: " .. tostring(ReleaseError)
                    end
                    -- A failed press must not be reported as a click.
                    return false, "mouse1press failed: " .. tostring(PressError)
                end

                -- Official Roblox virtual-input fallback, when available to this runtime.
                local UserInputService = game:GetService("UserInputService")
                local CreateSuccess, VirtualInput = pcall(function()
                    return UserInputService:CreateVirtualInput()
                end)

                if CreateSuccess and VirtualInput then
                    local Position = UserInputService:GetMouseLocation()
                    local PressSuccess, PressError = pcall(function()
                        VirtualInput:SendMouseButton(
                            Position,
                            Enum.UserInputType.MouseButton1,
                            true,
                            0
                        )
                    end)

                    if PressSuccess then
                        task.wait(0.08)
                        local ReleaseSuccess, ReleaseError = pcall(function()
                            VirtualInput:SendMouseButton(
                                Position,
                                Enum.UserInputType.MouseButton1,
                                false,
                                0
                            )
                        end)

                        if ReleaseSuccess then
                            return true, "VirtualInput:SendMouseButton"
                        end

                        return false, "virtual mouse release failed: " .. tostring(ReleaseError)
                    end

                    return false, "virtual mouse press failed: " .. tostring(PressError)
                end

                return false,
                    "No mouse input API available; executor must provide mouse1click or mouse1press/mouse1release"
            end

            return {
                GetToolCategory = GetToolCategory,
                FindTool = FindTool,
                Equip = Equip,
                ClickMouse1 = ClickMouse1,
            }
        end
    end
    Modules["WeaponUtils"] = chunk()
end

-- ===== Movement.lua =====
do
    local function chunk()
        -- Blox Fruits | Character Movement and Stable Hover

        return function(Context)
            local LocalPlayer = Context.LocalPlayer
            local State = Context.State
            local Generation = Context.Generation
            local CommF = Context.CommF
            local WeaponUtils = Context.WeaponUtils

            -- Entrance shortcuts are enabled only for recognized Sea places.
            -- Sea 1 includes measured Sky 1/Sky 2 portal routes, Whirlpool, and Underwater City.
            -- Sky 2 -> Sky 1 uses the physical portal trigger; it does not assume a reverse Remote.
            local SeaByPlaceId = {
                [2753915549] = 1,
                [85211729168715] = 1,
                [113741252407134] = 1,
                [114279672983750] = 1,
                [4442272183] = 2,
                [79091703265657] = 2,
                [7449423635] = 3,
                [100117331123089] = 3,
            }
            local SeaId = SeaByPlaceId[game.PlaceId]

            -- Route modes are explicit:
            -- Remote: direct requestEntrance teleport, cost is Arrival -> target.
            -- Touch: physical portal, cost is current -> Source + Arrival -> target.
            -- MeleePortal: action gate, same source-aware cost, clear with normal Melee M1.
            -- Underwater City and Whirlpool landings are measured from the user's logger.
            local EntranceRoutes = {
                [1] = {
                    {
                        Name = "Whirlpool",
                        Mode = "Remote",
                        Remote = Vector3.new(3864.6879882812, 6.7369995117188, -1926.2139892578),
                        Arrival = Vector3.new(3864.688, 8.319, -1926.212),
                        ArrivalTolerance = 500,
                    },
                    {
                        Name = "Skylands -> Upper Skylands",
                        Mode = "MeleePortal",
                        -- Measured lower Skylands portal/cloud clearing point.
                        Source = Vector3.new(-4207.001, 1092.881, -372.310),
                        SourceCFrame = CFrame.new(
                            -4207.001, 1092.881, -372.310,
                            0.747, 0, -0.665,
                            0, 1, 0,
                            0.665, 0, 0.747
                        ),
                        SourceTolerance = 25,
                        -- Measured position after the cloud barrier is cleared and the game transitions.
                        Arrival = Vector3.new(-6023.577, 5469.574, 2203.308),
                        ArrivalTolerance = 120,
                        MinimumDisplacement = 1000,
                        ActivationTimeout = 25,
                        AttackInterval = 0.18,
                    },
                    {
                        Name = "Upper Skylands -> Skylands",
                        Mode = "Touch",
                        -- Captured immediately before the game teleported the character.
                        Source = Vector3.new(-6023.423, 5469.574, 2214.820),
                        SourceCFrame = CFrame.new(
                            -6023.423, 5469.574, 2214.820,
                            -0.990, 0, 0.141,
                            0, 1, 0,
                            -0.141, 0, -0.990
                        ),
                        SourceTolerance = 20,
                        -- Captured stable position after the portal transition.
                        Arrival = Vector3.new(-4166.610, 1092.881, -347.162),
                        ArrivalTolerance = 80,
                        MinimumDisplacement = 2500,
                        ActivationTimeout = 8,
                    },
                    {
                        Name = "Underwater City",
                        Mode = "Remote",
                        Remote = Vector3.new(61163.8515625, 11.6800079, 1819.7840576),
                        Arrival = Vector3.new(61163.883, 5.372, 1819.778),
                        ArrivalTolerance = 500,
                    },
                },
                [2] = {
                    {
                        Name = "Dock",
                        Mode = "Remote",
                        Remote = Vector3.new(2284.9091796875, 15.537796020508, 905.46417236328),
                        Arrival = Vector3.new(2284.9091796875, 15.537796020508, 905.46417236328),
                        ArrivalTolerance = 1800,
                    },
                    {
                        Name = "Cafe",
                        Mode = "Remote",
                        Remote = Vector3.new(-286.98596191406, 306.13739013672, 597.89910888672),
                        Arrival = Vector3.new(-286.98596191406, 306.13739013672, 597.89910888672),
                        ArrivalTolerance = 1800,
                    },
                    {
                        Name = "Ice Castle approach",
                        Mode = "Remote",
                        Remote = Vector3.new(-6508.5581054688, 89.035003662109, -132.83999633789),
                        Arrival = Vector3.new(-6508.5581054688, 89.035003662109, -132.83999633789),
                        ArrivalTolerance = 1800,
                    },
                    {
                        Name = "Cursed Ship",
                        Mode = "Remote",
                        Remote = Vector3.new(923.21301269531, 126.9759979248, 32852.83203125),
                        Arrival = Vector3.new(923.21301269531, 126.9759979248, 32852.83203125),
                        ArrivalTolerance = 1800,
                    },
                },
                [3] = {
                    {
                        Name = "Mansion",
                        Mode = "Remote",
                        Remote = Vector3.new(-12463.602539062, 378.32705688477, -7533.0830078125),
                        Arrival = Vector3.new(-12463.602539062, 378.32705688477, -7533.0830078125),
                        ArrivalTolerance = 1800,
                    },
                    {
                        Name = "Castle on the Sea",
                        Mode = "Remote",
                        Remote = Vector3.new(-5060.4116210938, 318.50201416016, -3160.2248535156),
                        Arrival = Vector3.new(-5060.4116210938, 318.50201416016, -3160.2248535156),
                        ArrivalTolerance = 1800,
                    },
                    {
                        Name = "Hydra Island",
                        Mode = "Remote",
                        Remote = Vector3.new(5650.9477539062, 1017.2747802734, -300.3791809082),
                        Arrival = Vector3.new(5650.9477539062, 1017.2747802734, -300.3791809082),
                        ArrivalTolerance = 1800,
                    },
                },
            }

            local RunService = Context.RunService or game:GetService("RunService")
            local Workspace = Context.Workspace or workspace

            local ActiveTravel = nil
            local ActiveNoclip = nil
            local MovementToken = 0
            local HoverRoot = nil
            local HoverAttachment = nil
            local HoverAlignPosition = nil
            local HoverTarget = nil

            local TRAVEL_ACCELERATION = 900
            local TRAVEL_BRAKING = 900
            local TRAVEL_ARRIVAL_RADIUS = 2
            local TRAVEL_STOP_SPEED = 10
            local HOVER_ACCELERATION = 900

            local function GetRoot()
                local Character = LocalPlayer.Character
                return Character and Character:FindFirstChild("HumanoidRootPart") or nil
            end

            local function GetMassScaledForce(Root, Acceleration)
                local Mass = Root.AssemblyMass
                if type(Mass) ~= "number" or Mass ~= Mass or Mass == math.huge or Mass <= 0 then
                    Mass = 70
                end
                Mass = math.clamp(Mass, 1, 1000)
                return math.max(50000, Mass * (Workspace.Gravity + Acceleration) * 1.5)
            end

            local function ReleaseHover()
                if HoverAlignPosition then pcall(function() HoverAlignPosition:Destroy() end) end
                if HoverAttachment then pcall(function() HoverAttachment:Destroy() end) end
                HoverRoot, HoverAttachment, HoverAlignPosition = nil, nil, nil
            end

            local function RestoreTravelNoclip(Session)
                if not Session or Session.Released then return end
                Session.Released = true
                if Session.PreSimulationConnection then
                    Session.PreSimulationConnection:Disconnect()
                    Session.PreSimulationConnection = nil
                end
                if Session.DescendantAddedConnection then
                    Session.DescendantAddedConnection:Disconnect()
                    Session.DescendantAddedConnection = nil
                end
                for _, Connection in ipairs(Session.CollisionConnections or {}) do
                    pcall(function() Connection:Disconnect() end)
                end
                Session.CollisionConnections = nil

                local Humanoid = Session.Humanoid
                if Humanoid and Humanoid.Parent and Humanoid.Health > 0 then
                    if Session.EvaluateStateMachineApplied then
                        pcall(function()
                            Humanoid.EvaluateStateMachine = Session.OriginalEvaluateStateMachine
                        end)
                    end
                    if Session.ChangedToPhysics then
                        -- Freefall lets the restored state machine choose Running or Swimming from the current environment.
                        pcall(function()
                            Humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
                        end)
                    end
                end

                for Part, OriginalCanCollide in pairs(Session.CollisionStates or {}) do
                    if Part and Part.Parent then
                        pcall(function() Part.CanCollide = OriginalCanCollide end)
                    end
                end
                Session.CollisionStates = nil
                if ActiveNoclip == Session then ActiveNoclip = nil end
            end

            -- Keep noclip and the Humanoid-physics override active for the entire public MoveTo call, including gate waits.
            local function EnableTravelNoclip(Character)
                if not Character or not Character.Parent then return nil end
                if ActiveNoclip and not ActiveNoclip.Released then
                    RestoreTravelNoclip(ActiveNoclip)
                end
                local Humanoid = Character:FindFirstChildOfClass("Humanoid")
                local Session = {
                    Character = Character,
                    Humanoid = Humanoid,
                    CollisionStates = {},
                    CollisionConnections = {},
                    Released = false,
                }

                -- Disable the Humanoid's own movement forces/sensors so LinearVelocity remains
                -- the sole movement controller on ground and in Terrain water.
                if Humanoid and Humanoid.Health > 0 then
                    local ReadStateMachine, OriginalStateMachine = pcall(function()
                        return Humanoid.EvaluateStateMachine
                    end)

                    if ReadStateMachine and type(OriginalStateMachine) == "boolean" then
                        Session.OriginalEvaluateStateMachine = OriginalStateMachine
                        if OriginalStateMachine then
                            local Disabled = pcall(function()
                                Humanoid.EvaluateStateMachine = false
                            end)
                            Session.EvaluateStateMachineApplied = Disabled
                        else
                            -- Preserve a pre-existing disabled state without forcing another state.
                            Session.EvaluateStateMachineApplied = false
                        end
                    end

                    if OriginalStateMachine ~= false then
                        local Changed = pcall(function()
                            Humanoid:ChangeState(Enum.HumanoidStateType.Physics)
                        end)
                        Session.ChangedToPhysics = Changed
                    end
                end

                local function DisablePartCollision(Instance)
                    if not Instance:IsA("BasePart") then return end
                    if Session.CollisionStates[Instance] ~= nil then return end
                    Session.CollisionStates[Instance] = Instance.CanCollide
                    if Instance.CanCollide then Instance.CanCollide = false end
                    local Connection = Instance:GetPropertyChangedSignal("CanCollide"):Connect(function()
                        if not Session.Released and Instance.Parent and Instance.CanCollide then
                            Instance.CanCollide = false
                        end
                    end)
                    table.insert(Session.CollisionConnections, Connection)
                end
                for _, Descendant in ipairs(Character:GetDescendants()) do
                    DisablePartCollision(Descendant)
                end
                Session.DescendantAddedConnection = Character.DescendantAdded:Connect(DisablePartCollision)
                -- Reassert before every physics step in case another client script toggles collisions.
                Session.PreSimulationConnection = RunService.PreSimulation:Connect(function()
                    if Session.Released then return end
                    if not Character.Parent or LocalPlayer.Character ~= Character then
                        RestoreTravelNoclip(Session)
                        return
                    end
                    for Part in pairs(Session.CollisionStates) do
                        if Part and Part.Parent and Part.CanCollide then
                            Part.CanCollide = false
                        end
                    end

                    local Humanoid = Session.Humanoid
                    if Humanoid and Humanoid.Parent and Humanoid.Health > 0 then
                        if Session.EvaluateStateMachineApplied then
                            local ReadSuccess, IsEnabled = pcall(function()
                                return Humanoid.EvaluateStateMachine
                            end)
                            if ReadSuccess and IsEnabled then
                                pcall(function() Humanoid.EvaluateStateMachine = false end)
                            end
                        end
                        if Session.ChangedToPhysics then
                            local StateSuccess, CurrentState = pcall(function()
                                return Humanoid:GetState()
                            end)
                            if StateSuccess and CurrentState ~= Enum.HumanoidStateType.Physics then
                                pcall(function()
                                    Humanoid:ChangeState(Enum.HumanoidStateType.Physics)
                                end)
                            end
                        end
                    end
                end)
                ActiveNoclip = Session
                return Session
            end

            local function ReleaseTravel(Travel, StopVelocity)
                if not Travel or Travel.Released then return end
                Travel.Released = true
                if Travel.PreSimulationConnection then
                    Travel.PreSimulationConnection:Disconnect()
                    Travel.PreSimulationConnection = nil
                end
                if Travel.PostSimulationConnection then
                    Travel.PostSimulationConnection:Disconnect()
                    Travel.PostSimulationConnection = nil
                end
                if Travel.LinearVelocity then
                    pcall(function()
                        Travel.LinearVelocity.VectorVelocity = Vector3.zero
                        Travel.LinearVelocity:Destroy()
                    end)
                    Travel.LinearVelocity = nil
                end
                if Travel.AlignOrientation then
                    pcall(function() Travel.AlignOrientation:Destroy() end)
                    Travel.AlignOrientation = nil
                end
                if Travel.Attachment then
                    pcall(function() Travel.Attachment:Destroy() end)
                    Travel.Attachment = nil
                end
                if StopVelocity and Travel.Root and Travel.Root.Parent then
                    pcall(function() Travel.Root.AssemblyLinearVelocity = Vector3.zero end)
                end
                if ActiveTravel == Travel then ActiveTravel = nil end
            end

            local function CancelTravel()
                MovementToken = MovementToken + 1
                if ActiveTravel then ReleaseTravel(ActiveTravel, true) end
                RestoreTravelNoclip(ActiveNoclip)
            end

            local function Stop()
                CancelTravel()
                HoverTarget = nil
                ReleaseHover()
            end

            local function EnsureHover(Root, Position)
                if HoverRoot ~= Root
                    or not HoverAlignPosition
                    or not HoverAlignPosition.Parent
                    or not HoverAttachment
                    or not HoverAttachment.Parent then
                    ReleaseHover()
                    HoverAttachment = Instance.new("Attachment")
                    HoverAttachment.Name = "BFAutoFarmHoverAttachment"
                    HoverAttachment.Parent = Root

                    HoverAlignPosition = Instance.new("AlignPosition")
                    HoverAlignPosition.Name = "BFAutoFarmHover"
                    HoverAlignPosition.Mode = Enum.PositionAlignmentMode.OneAttachment
                    HoverAlignPosition.Attachment0 = HoverAttachment
                    HoverAlignPosition.ApplyAtCenterOfMass = true
                    HoverAlignPosition.RigidityEnabled = false
                    HoverAlignPosition.MaxForce = GetMassScaledForce(Root, HOVER_ACCELERATION)
                    HoverAlignPosition.MaxVelocity = 140
                    HoverAlignPosition.Responsiveness = 75
                    HoverAlignPosition.Position = Position
                    HoverAlignPosition.Parent = Root
                    HoverRoot = Root
                else
                    HoverAlignPosition.Position = Position
                end
            end

            local function HoldPosition(Target)
                local Position
                if typeof(Target) == "CFrame" then
                    Position = Target.Position
                elseif typeof(Target) == "Vector3" then
                    Position = Target
                end
                local Root = GetRoot()
                if not Position or not Root or State.Generation ~= Generation then return false end
                HoverTarget = Position
                EnsureHover(Root, Position)
                return true
            end

            local function HoldAltitude(Height)
                local Root = GetRoot()
                if not Root or type(Height) ~= "number" then return false end
                return HoldPosition(Vector3.new(Root.Position.X, Height, Root.Position.Z))
            end

            local function IsMoving()
                return ActiveTravel ~= nil
            end

            local function IsAtRouteArrival(Route, OriginPosition)
                local CurrentRoot = GetRoot()
                if not CurrentRoot or not CurrentRoot.Parent then
                    return nil
                end

                local LandingDistance = (CurrentRoot.Position - Route.Arrival).Magnitude
                local TravelledDistance = (CurrentRoot.Position - OriginPosition).Magnitude
                local MinimumDisplacement = Route.MinimumDisplacement or math.min(
                    150,
                    math.max(5, (OriginPosition - Route.Arrival).Magnitude * 0.1)
                )

                if LandingDistance <= (Route.ArrivalTolerance or 1800)
                    and TravelledDistance >= MinimumDisplacement then
                    return CurrentRoot
                end

                return nil
            end

            -- Shared cancellable physics travel primitive used for portal approach and final travel.
            -- ArrivalCheck lets a physical portal interrupt the approach travel if teleport occurs
            -- before the tween reaches its exact endpoint.
            -- Physics travel: acceleration-limited velocity with distance-based braking.
            -- This never writes HRP.CFrame. Scoped noclip disables CanCollide only while travelling; CanTouch stays intact.
            local function PhysicsMoveTo(Root, Target, Speed, Token, ArrivalCheck)
                local TargetPosition
                if typeof(Target) == "CFrame" then
                    TargetPosition = Target.Position
                elseif typeof(Target) == "Vector3" then
                    TargetPosition = Target
                end
                if typeof(TargetPosition) ~= "Vector3" or not Root or not Root.Parent then
                    return false, GetRoot() or Root, false
                end

                local InitialDistance = (Root.Position - TargetPosition).Magnitude
                if InitialDistance <= 0.05 then return true, Root, false end
                local MoveSpeed = math.clamp(tonumber(Speed) or 160, 40, 180)
                local Timeout = math.clamp(InitialDistance / MoveSpeed * 2.5 + 8, 10, 90)

                local Attachment = Instance.new("Attachment")
                Attachment.Name = "BFAutoFarmTravelAttachment"
                Attachment.Parent = Root

                local LinearVelocity = Instance.new("LinearVelocity")
                LinearVelocity.Name = "BFAutoFarmTravelVelocity"
                LinearVelocity.Attachment0 = Attachment
                LinearVelocity.RelativeTo = Enum.ActuatorRelativeTo.World
                LinearVelocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
                LinearVelocity.ForceLimitsEnabled = true
                LinearVelocity.ForceLimitMode = Enum.ForceLimitMode.Magnitude
                LinearVelocity.MaxForce = GetMassScaledForce(Root, TRAVEL_ACCELERATION)
                LinearVelocity.VectorVelocity = Root.AssemblyLinearVelocity
                LinearVelocity.Parent = Root

                local AlignOrientation
                if typeof(Target) == "CFrame" then
                    local OrientationMass = Root.AssemblyMass
                    if type(OrientationMass) ~= "number" or OrientationMass ~= OrientationMass or OrientationMass == math.huge then
                        OrientationMass = 70
                    end
                    OrientationMass = math.clamp(OrientationMass, 1, 1000)

                    AlignOrientation = Instance.new("AlignOrientation")
                    AlignOrientation.Name = "BFAutoFarmTravelOrientation"
                    AlignOrientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
                    AlignOrientation.Attachment0 = Attachment
                    AlignOrientation.RigidityEnabled = false
                    AlignOrientation.MaxTorque = math.max(20000, OrientationMass * 10000)
                    AlignOrientation.MaxAngularVelocity = math.rad(120)
                    AlignOrientation.Responsiveness = 20
                    AlignOrientation.CFrame = Target.Rotation
                    AlignOrientation.Parent = Root
                end

                local Travel = {
                    Root = Root,
                    Attachment = Attachment,
                    LinearVelocity = LinearVelocity,
                    AlignOrientation = AlignOrientation,
                    CommandVelocity = Root.AssemblyLinearVelocity,
                    Direction = Vector3.zero,
                    LastPosition = Root.Position,
                    CorrectionSamples = 0,
                    CorrectionDetected = false,
                    StartedAt = os.clock(),
                }
                ActiveTravel = Travel

                Travel.PreSimulationConnection = RunService.PreSimulation:Connect(function(DeltaTime)
                    if Token ~= MovementToken
                        or State.Generation ~= Generation
                        or ActiveTravel ~= Travel
                        or Travel.Released
                        or not Root.Parent then
                        return
                    end

                    local Offset = TargetPosition - Root.Position
                    local Distance = Offset.Magnitude
                    local DesiredVelocity = Vector3.zero
                    local Direction = Vector3.zero

                    if Distance > TRAVEL_ARRIVAL_RADIUS then
                        Direction = Offset.Unit
                        local BrakingDistance = math.max(0, Distance - TRAVEL_ARRIVAL_RADIUS)
                        local DesiredSpeed = math.min(MoveSpeed, math.sqrt(2 * TRAVEL_BRAKING * BrakingDistance))
                        DesiredVelocity = Direction * DesiredSpeed
                    end

                    local DeltaVelocity = DesiredVelocity - Travel.CommandVelocity
                    local MaxDelta = TRAVEL_ACCELERATION * math.max(DeltaTime, 1 / 240)
                    if DeltaVelocity.Magnitude > MaxDelta then
                        Travel.CommandVelocity = Travel.CommandVelocity + DeltaVelocity.Unit * MaxDelta
                    else
                        Travel.CommandVelocity = DesiredVelocity
                    end
                    Travel.Direction = Direction
                    LinearVelocity.VectorVelocity = Travel.CommandVelocity
                end)

                -- Inspect actual displacement after physics; do not keep fighting a clear correction.
                Travel.PostSimulationConnection = RunService.PostSimulation:Connect(function(DeltaTime)
                    if ActiveTravel ~= Travel or Travel.Released or not Root.Parent then return end
                    local CurrentPosition = Root.Position
                    local Displacement = CurrentPosition - Travel.LastPosition
                    local Direction = Travel.Direction
                    local CommandedForwardSpeed = Travel.CommandVelocity:Dot(Direction)

                    if Direction.Magnitude > 0.5 and CommandedForwardSpeed > 20 then
                        local BackwardThreshold = math.max(1.5, DeltaTime * 15)
                        if Displacement:Dot(Direction) < -BackwardThreshold then
                            Travel.CorrectionSamples = Travel.CorrectionSamples + 1
                        else
                            Travel.CorrectionSamples = math.max(0, Travel.CorrectionSamples - 1)
                        end
                        if Travel.CorrectionSamples >= 2 then Travel.CorrectionDetected = true end
                    else
                        Travel.CorrectionSamples = 0
                    end
                    Travel.LastPosition = CurrentPosition
                end)

                local Completed, EarlyArrival, InvalidCharacter = false, false, false
                while Token == MovementToken
                    and State.Generation == Generation
                    and ActiveTravel == Travel
                    and not Travel.Released do
                    task.wait()

                    local CurrentRoot = GetRoot() or Root
                    if not Root.Parent or CurrentRoot ~= Root then
                        InvalidCharacter = true
                        break
                    end
                    if ArrivalCheck and ArrivalCheck(CurrentRoot) then
                        EarlyArrival = true
                        break
                    end
                    if Travel.CorrectionDetected then
                        warn(Context.Brand.Tag .. " Travel stopped: backwards position correction detected.")
                        break
                    end

                    local RemainingDistance = (TargetPosition - Root.Position).Magnitude
                    local ActualSpeed = Root.AssemblyLinearVelocity.Magnitude
                    if RemainingDistance <= TRAVEL_ARRIVAL_RADIUS + 0.5 and ActualSpeed <= TRAVEL_STOP_SPEED then
                        Completed = true
                        break
                    end
                    if os.clock() - Travel.StartedAt > Timeout then
                        warn(string.format(Context.Brand.Tag .. " Travel timed out (remaining %.1f studs).", RemainingDistance))
                        break
                    end
                end

                local FinalRoot = GetRoot() or Root
                local WasCancelled = Token ~= MovementToken or State.Generation ~= Generation
                ReleaseTravel(Travel, not EarlyArrival)
                if WasCancelled or InvalidCharacter then return false, GetRoot() or FinalRoot, false end
                if EarlyArrival then return true, GetRoot() or FinalRoot, true end
                return Completed, GetRoot() or FinalRoot, false
            end

            local function SelectEntranceRoute(SourcePosition, TargetPosition)
                local DirectDistance = (SourcePosition - TargetPosition).Magnitude
                local BestCost = DirectDistance
                local BestRoute = nil

                -- Source-aware routes include the required approach to the gate.
                -- Legacy remote routes without Source retain their previous zero-approach model.
                for _, Route in ipairs(EntranceRoutes[SeaId] or {}) do
                    local ApproachDistance = Route.Source
                        and (SourcePosition - Route.Source).Magnitude
                        or 0
                    local RemainingDistance = (Route.Arrival - TargetPosition).Magnitude
                    local RouteCost = ApproachDistance + RemainingDistance

                    if RouteCost < BestCost then
                        BestCost = RouteCost
                        BestRoute = Route
                    end
                end

                return BestRoute, DirectDistance, BestCost
            end

            local function WaitForRouteArrival(Route, OriginPosition, Root, Token, Timeout)
                local Deadline = os.clock() + (Timeout or 2.5)

                repeat
                    local ArrivedRoot = IsAtRouteArrival(Route, OriginPosition)
                    if ArrivedRoot then
                        return ArrivedRoot, true, false
                    end

                    if Token ~= MovementToken or State.Generation ~= Generation then
                        return GetRoot() or Root, false, true
                    end

                    if os.clock() >= Deadline then
                        break
                    end

                    task.wait(0.1)
                until false

                return GetRoot() or Root, false, false
            end

            local function TryEntranceShortcut(Root, TargetPosition, Token, Speed)
                if not SeaId then
                    return Root, false, false
                end

                local OriginalPosition = Root.Position
                local Route, DirectDistance, RouteCost =
                    SelectEntranceRoute(OriginalPosition, TargetPosition)

                if not Route then
                    return Root, false, false
                end

                local RouteOrigin = Route.Source or OriginalPosition

                -- Always approach a measured source before invoking a position-checked remote
                -- or entering a physical portal.
                if Route.Source then
                    local SourceDistance = (Root.Position - Route.Source).Magnitude

                    if SourceDistance > 0.05 then
                        local ArrivalCheck
                        if Route.Mode == "Touch" or Route.Mode == "MeleePortal" then
                            ArrivalCheck = function()
                                return IsAtRouteArrival(Route, RouteOrigin) ~= nil
                            end
                        end

                        local ReachedSource, NewRoot, ArrivedDuringApproach =
                            PhysicsMoveTo(Root, Route.SourceCFrame or CFrame.new(Route.Source), Speed, Token, ArrivalCheck)

                        Root = NewRoot or GetRoot() or Root

                        if ArrivedDuringApproach then
                            return Root, true, false
                        end

                        if not ReachedSource then
                            return Root, false,
                                Token ~= MovementToken or State.Generation ~= Generation
                        end
                    end

                    Root = GetRoot() or Root
                    if not Root or not Root.Parent then
                        return Root, false, false
                    end

                    -- The portal can fire just after the approach travel completes.
                    -- Check for that race before requiring the root to remain at Source.
                    if Route.Mode == "Touch" or Route.Mode == "MeleePortal" then
                        local AlreadyArrived = IsAtRouteArrival(Route, RouteOrigin)
                        if AlreadyArrived then
                            return AlreadyArrived, true, false
                        end
                    end

                    local RemainingToSource = (Root.Position - Route.Source).Magnitude
                    if RemainingToSource > (Route.SourceTolerance or 20) then
                        warn(string.format(
                            Context.Brand.Tag .. " %s source approach rejected (%.1f studs); using direct travel",
                            Route.Name,
                            RemainingToSource
                        ))
                        return Root, false, false
                    end
                end

                -- Sky 1 -> Sky 2 is a cloud-clear gate: use the equipped Melee Tool's
                -- simulated left mouse input so the game receives its normal M1 input path.
                -- Do not use FastAttack's NPC-only RegisterAttack/RegisterHit batch here.
                if Route.Mode == "MeleePortal" then
                    if not WeaponUtils then
                        warn(Context.Brand.Tag .. " Melee portal unavailable: WeaponUtils not initialized")
                        return Root, false, false
                    end

                    local Tool = WeaponUtils.Equip("Melee")
                    if not Tool then
                        warn(Context.Brand.Tag .. " Melee portal unavailable: no Melee tool could be equipped")
                        return Root, false, false
                    end

                    local Deadline = os.clock() + (Route.ActivationTimeout or 25)
                    local AttackInterval = math.clamp(tonumber(Route.AttackInterval) or 0.18, 0.12, 0.5)
                    local NextAttack = 0
                    local NextEquipAttempt = 0
                    local ReportedInputBackend = false
                    local LastClickError = nil

                    warn(Context.Brand.Tag .. " Sky portal: clearing clouds with simulated left mouse clicks")

                    repeat
                        local ArrivedRoot = IsAtRouteArrival(Route, RouteOrigin)
                        if ArrivedRoot then
                            return ArrivedRoot, true, false
                        end

                        if Token ~= MovementToken or State.Generation ~= Generation then
                            return GetRoot() or Root, false, true
                        end

                        local Character = LocalPlayer.Character
                        if (not Tool or Tool.Parent ~= Character) and os.clock() >= NextEquipAttempt then
                            Tool = WeaponUtils.Equip("Melee")
                            NextEquipAttempt = os.clock() + 0.5
                        end

                        if Tool and Tool.Parent == Character and os.clock() >= NextAttack then
                            local Clicked, ClickResult = WeaponUtils.ClickMouse1(Tool)
                            if Clicked then
                                if not ReportedInputBackend then
                                    warn(Context.Brand.Tag .. " Sky M1 input backend: " .. tostring(ClickResult))
                                    ReportedInputBackend = true
                                end
                                LastClickError = nil
                                NextAttack = os.clock() + AttackInterval
                            else
                                -- Do not spam the same diagnostic every attack cycle.
                                if LastClickError ~= ClickResult then
                                    warn(Context.Brand.Tag .. " Melee portal click failed: " .. tostring(ClickResult))
                                    LastClickError = ClickResult
                                end
                                if ClickResult == "Melee tool is not equipped" then
                                    Tool = nil
                                end
                                NextAttack = os.clock() + 0.5
                            end
                        end

                        task.wait(0.04)
                    until os.clock() >= Deadline

                    local ArrivedRoot = IsAtRouteArrival(Route, RouteOrigin)
                    if ArrivedRoot then
                        return ArrivedRoot, true, false
                    end

                    warn(string.format(
                        Context.Brand.Tag .. " Sky 1 -> Sky 2 cloud gate did not teleport within %.1fs; using direct travel",
                        Route.ActivationTimeout or 25
                    ))
                    return GetRoot() or Root, false, false
                end

                -- Sky 2 -> Sky 1 is a physical portal: entering the measured trigger point
                -- lets the game perform the transition. No unverified Remote argument is sent.
                if Route.Mode == "Touch" then
                    local ArrivedRoot, Arrived, WasCancelled = WaitForRouteArrival(
                        Route,
                        RouteOrigin,
                        Root,
                        Token,
                        Route.ActivationTimeout or 8
                    )

                    if Arrived then
                        return ArrivedRoot, true, false
                    end

                    if not WasCancelled then
                        warn(string.format(
                            Context.Brand.Tag .. " %s did not activate within %.1fs; using direct travel",
                            Route.Name,
                            Route.ActivationTimeout or 8
                        ))
                    end

                    return ArrivedRoot, false, WasCancelled
                end

                -- Direct Remote shortcuts have no physical Source; their route cost is Arrival -> target.
                if Route.Mode ~= "Remote" then
                    warn(Context.Brand.Tag .. " Unsupported entrance route mode: " .. tostring(Route.Mode))
                    return Root, false, false
                end

                if not CommF or not CommF:IsA("RemoteFunction") then
                    return Root, false, false
                end

                local Success, Result = pcall(function()
                    return CommF:InvokeServer("requestEntrance", Route.Remote)
                end)

                if not Success then
                    warn(Context.Brand.Tag .. " requestEntrance " .. Route.Name .. " failed: " .. tostring(Result))
                    return GetRoot() or Root, false, false
                end

                local ArrivedRoot, Arrived, WasCancelled = WaitForRouteArrival(
                    Route,
                    RouteOrigin,
                    Root,
                    Token,
                    2.5
                )

                if not Arrived and not WasCancelled then
                    warn(string.format(
                        Context.Brand.Tag .. " requestEntrance %s failed landing validation (direct %.1f, route %.1f); using direct travel",
                        Route.Name,
                        DirectDistance,
                        RouteCost
                    ))
                end

                return ArrivedRoot, Arrived, WasCancelled
            end

            local function MoveTo(Target, Speed, HoldAfter)
                local PreserveOrientation = typeof(Target) == "CFrame"
                if typeof(Target) == "Vector3" then
                    Target = CFrame.new(Target)
                end
                if typeof(Target) ~= "CFrame" then return false, "Invalid destination" end
                if State.Generation ~= Generation then return false, "Stale generation" end
                local Root = GetRoot()
                if not Root then return false, "Character unavailable" end

                CancelTravel()
                local Token = MovementToken
                HoverTarget = nil
                ReleaseHover()

                local NoclipSession = EnableTravelNoclip(Root.Parent)
                local Success, Result, Detail = xpcall(function()
                    -- Keep one session across route approach, gate activation, and final travel.
                    local RoutedRoot, _, WasCancelled =
                        TryEntranceShortcut(Root, Target.Position, Token, Speed)
                    if WasCancelled or Token ~= MovementToken or State.Generation ~= Generation then
                        return false, "Cancelled"
                    end
                    Root = RoutedRoot or GetRoot() or Root
                    if not Root or not Root.Parent then return false, "Character unavailable" end

                    local Distance = (Root.Position - Target.Position).Magnitude
                    if Distance <= 0.05 then
                        if HoldAfter == true then HoldPosition(Target) end
                        return true
                    end

                    local TravelTarget = PreserveOrientation and Target or Target.Position
                    local Completed, FinalRoot = PhysicsMoveTo(Root, TravelTarget, Speed, Token)
                    Root = FinalRoot or GetRoot() or Root
                    if Token ~= MovementToken or State.Generation ~= Generation then
                        return false, "Cancelled"
                    end
                    if Completed and HoldAfter == true and Root and Root.Parent then
                        HoldPosition(Target)
                    end
                    return Completed
                end, function(Error)
                    if debug and type(debug.traceback) == "function" then
                        return debug.traceback(tostring(Error), 2)
                    end
                    return tostring(Error)
                end)

                if not Success and ActiveTravel then ReleaseTravel(ActiveTravel, true) end
                RestoreTravelNoclip(NoclipSession)
                if not Success then
                    warn(Context.Brand.Tag .. " MoveTo failed:\\n" .. tostring(Result))
                    return false, "Movement error"
                end
                return Result, Detail
            end

            local HoverConnection = RunService.PreSimulation:Connect(function()
                if State.Generation ~= Generation or not HoverTarget then return end
                local Root = GetRoot()
                if not Root then return end
                EnsureHover(Root, HoverTarget)
                if HoverAlignPosition then HoverAlignPosition.Position = HoverTarget end
            end)

            local CharacterConnection = LocalPlayer.CharacterAdded:Connect(Stop)
            if type(Context.KeepUIConnection) == "function" then
                Context.KeepUIConnection(CharacterConnection)
                Context.KeepUIConnection(HoverConnection)
            else
                HoverConnection:Disconnect()
            end

            State.StopMovement = Stop

            return {
                MoveTo = MoveTo,
                Stop = Stop,
                HoldPosition = HoldPosition,
                HoldAltitude = HoldAltitude,
                ReleaseHover = ReleaseHover,
                GetRoot = GetRoot,
                GetSeaId = function() return SeaByPlaceId[game.PlaceId] end,
                IsMoving = IsMoving,
            }
        end
    end
    Modules["Movement"] = chunk()
end

-- ===== QuestData.lua =====
do
    local function chunk()
        -- Blox Fruits | Runtime Quest Data
        -- Resolve quest tiers and quest givers from the live game modules.

        return function(Context)
            local ReplicatedStorage = Context.ReplicatedStorage
            local Workspace = Context.Workspace or workspace

            local Quests = nil
            local GuideModule = nil
            local DialoguesList = nil
            local Entries = {}
            local QuestGivers = {}

            local ExcludedQuests = {
                BartiloQuest = true,
                CitizenQuest = true,
            }

            local function SafeRequire(Module)
                if not Module or not Module:IsA("ModuleScript") then
                    return nil
                end

                local Success, Result = pcall(require, Module)
                return Success and type(Result) == "table" and Result or nil
            end

            local function SafeIndex(Table, Key)
                if type(Table) ~= "table" then
                    return nil
                end

                local Success, Result = pcall(function()
                    return Table[Key]
                end)
                return Success and Result or nil
            end

            local function RefreshSources()
                if not Quests then
                    Quests = SafeRequire(ReplicatedStorage:FindFirstChild("Quests"))
                end
                if not GuideModule then
                    GuideModule = SafeRequire(ReplicatedStorage:FindFirstChild("GuideModule"))
                end
                if not DialoguesList then
                    DialoguesList = SafeRequire(ReplicatedStorage:FindFirstChild("DialoguesList"))
                end
            end

            local function GetGuideNPCList()
                RefreshSources()
                local Data = GuideModule and GuideModule.Data
                local List = Data and Data.NPCList
                return type(List) == "table" and List or nil
            end

            local function GetInstancePart(Value)
                if typeof(Value) ~= "Instance" then
                    return nil
                end

                if Value:IsA("BasePart") then
                    return Value
                end

                if Value:IsA("Attachment") then
                    return Value.Parent and Value.Parent:IsA("BasePart") and Value.Parent or nil
                end

                if Value:IsA("Model") then
                    local Part = Value.PrimaryPart
                        or Value:FindFirstChild("HumanoidRootPart")
                        or Value:FindFirstChildWhichIsA("BasePart", true)
                    return Part and Part:IsA("BasePart") and Part or nil
                end

                return Value:FindFirstChildWhichIsA("BasePart", true)
            end

            local function GetPosition(Value)
                if typeof(Value) == "CFrame" then
                    return Value.Position
                elseif typeof(Value) == "Vector3" then
                    return Value
                elseif type(Value) == "table" then
                    local X = tonumber(Value.X or Value.x or Value[1])
                    local Y = tonumber(Value.Y or Value.y or Value[2])
                    local Z = tonumber(Value.Z or Value.z or Value[3])
                    if X and Y and Z then
                        return Vector3.new(X, Y, Z)
                    end
                end

                return nil
            end

            local function GetGiverCFrame(Giver)
                if type(Giver) ~= "table" then
                    return nil
                end

                local InstanceValue = Giver.Instance
                if typeof(InstanceValue) == "Instance" then
                    if InstanceValue:IsA("Attachment") then
                        return InstanceValue.WorldCFrame
                    end

                    local Part = GetInstancePart(InstanceValue)
                    if Part then
                        return Part.CFrame
                    end

                    if InstanceValue:IsA("Model") then
                        local Success, Pivot = pcall(function()
                            return InstanceValue:GetPivot()
                        end)
                        if Success then
                            return Pivot
                        end
                    end
                end

                local Position = GetPosition(Giver.Position)
                if Position then
                    return CFrame.new(Position)
                end

                local NPCsFolder = Workspace:FindFirstChild("NPCs")
                local NPC = NPCsFolder and Giver.Name and NPCsFolder:FindFirstChild(Giver.Name)
                if NPC and NPC:IsA("Model") then
                    local Success, Pivot = pcall(function()
                        return NPC:GetPivot()
                    end)
                    return Success and Pivot or nil
                end

                return nil
            end

            local function ParseTask(Task)
                if type(Task) ~= "table" then
                    return nil, nil
                end

                local MobName
                local Count
                local Found = 0

                for Name, Amount in pairs(Task) do
                    if type(Name) == "string" then
                        Found = Found + 1
                        MobName = Name
                        if type(Amount) == "table" then
                            Count = tonumber(Amount.Amount or Amount.Count)
                        else
                            Count = tonumber(Amount)
                        end
                    end
                end

                if Found ~= 1 or type(MobName) ~= "string" then
                    return nil, nil
                end

                return MobName, math.max(1, math.floor(Count or 1))
            end

            local function SafeDialogue(Key)
                local Dialogue = SafeIndex(DialoguesList, Key)
                if type(Dialogue) == "table" then
                    return Dialogue
                end

                local ShortName = tostring(Key):gsub("Quest%d*$", ""):gsub("Quest", "")
                Dialogue = SafeIndex(DialoguesList, ShortName)
                return type(Dialogue) == "table" and Dialogue or nil
            end

            local function AddQuestGiver(QuestName, Giver)
                if type(QuestName) ~= "string"
                    or type(Giver) ~= "table"
                    or type(Quests) ~= "table"
                    or not Quests[QuestName] then
                    return
                end

                QuestGivers[QuestName] = QuestGivers[QuestName] or {}
                local List = QuestGivers[QuestName]

                for _, Existing in ipairs(List) do
                    -- Instance identity is the reliable key when GuideModule supplies one.
                    -- Different quest givers can share the same NPCName (for example, both are "Mole").
                    local SameInstance = Existing.Instance ~= nil
                        and Giver.Instance ~= nil
                        and Existing.Instance == Giver.Instance

                    -- Name-based de-duplication is only safe for fallback records that have no Instance.
                    local SameFallbackName = Existing.Instance == nil
                        and Giver.Instance == nil
                        and Existing.Name ~= nil
                        and Existing.Name == Giver.Name

                    if SameInstance or SameFallbackName then
                        return
                    end
                end

                List[#List + 1] = Giver
            end

            local function BuildNPCMappings()
                table.clear(QuestGivers)

                local NPCList = GetGuideNPCList()
                if NPCList and Quests then
                    for InstanceKey, NPCData in pairs(NPCList) do
                        if type(NPCData) == "table" then
                            local InternalName = NPCData.InternalQuestName
                            if type(InternalName) == "string" and Quests[InternalName] then
                                AddQuestGiver(InternalName, {
                                    Instance = InstanceKey,
                                    Name = type(NPCData.NPCName) == "string" and NPCData.NPCName or nil,
                                    Position = NPCData.Position,
                                })
                            end
                        end
                    end
                end

                -- Compatibility fallback for game versions where GuideModule has not populated NPCList.
                if DialoguesList and Quests then
                    for QuestName in pairs(Quests) do
                        if not QuestGivers[QuestName] then
                            local Dialogue = SafeDialogue(QuestName)
                            local NPCName = Dialogue and (Dialogue.Title or Dialogue._title)
                            if type(NPCName) == "string" and NPCName ~= "" and NPCName ~= "Quest" then
                                AddQuestGiver(QuestName, { Name = NPCName })
                            end
                        end
                    end

                    for _, Dialogue in pairs(DialoguesList) do
                        if type(Dialogue) == "table" then
                            local NPCName = Dialogue.Title or Dialogue._title
                            local InternalName = Dialogue.InternalQuestName
                            if type(NPCName) == "string"
                                and type(InternalName) == "string"
                                and Quests[InternalName]
                                and not QuestGivers[InternalName] then
                                AddQuestGiver(InternalName, { Name = NPCName })
                            end
                        end
                    end
                end
            end

            local function IsBossTier(Tier, Count)
                if Tier.IsBoss == true or Tier.Boss == true then
                    return true
                end

                -- In the inspected public quest data, single-objective count-one level tiers
                -- correspond to boss quests. Keep this as a conservative fallback.
                return Count == 1
            end

            local function BuildEntries()
                table.clear(Entries)
                RefreshSources()

                if not Quests then
                    return
                end

                BuildNPCMappings()

                for QuestName, Tiers in pairs(Quests) do
                    if not ExcludedQuests[QuestName]
                        and type(Tiers) == "table"
                        and QuestGivers[QuestName] then

                        for Slot, Tier in ipairs(Tiers) do
                            if type(Tier) == "table" then
                                local Min = tonumber(Tier.LevelReq)
                                local MobName, Count = ParseTask(Tier.Task)

                                if Min and MobName then
                                    Entries[#Entries + 1] = {
                                        Min = math.floor(Min),
                                        Quest = QuestName,
                                        Slot = Slot,
                                        Mob = MobName,
                                        Count = Count,
                                        IsBoss = IsBossTier(Tier, Count),
                                        Title = tostring(Tier.Name or MobName),
                                    }
                                end
                            end
                        end
                    end
                end

                table.sort(Entries, function(A, B)
                    if A.Min == B.Min then
                        if A.Quest == B.Quest then
                            return A.Slot < B.Slot
                        end
                        return A.Quest < B.Quest
                    end
                    return A.Min < B.Min
                end)
            end

            local function SelectGiver(QuestName, Origin)
                local Givers = QuestGivers[QuestName]
                if not Givers then
                    return nil, math.huge
                end

                local BestGiver
                local BestDistance = math.huge

                for _, Giver in ipairs(Givers) do
                    local Destination = GetGiverCFrame(Giver)
                    if Destination then
                        local Distance = Origin
                            and (Destination.Position - Origin).Magnitude
                            or 0

                        if not BestGiver or Distance < BestDistance then
                            BestGiver = Giver
                            BestDistance = Distance
                        end
                    end
                end

                return BestGiver, BestDistance
            end

            local function GetQuestDestination(Target)
                if type(Target) ~= "table" then
                    return nil
                end

                local Giver = Target.QuestGiver
                local Destination = GetGiverCFrame(Giver)
                if not Destination then
                    return nil
                end

                local Part = Giver and GetInstancePart(Giver.Instance)
                if Part then
                    return CFrame.new(
                        Destination.Position + Destination.LookVector * 4 + Vector3.new(0, 2, 0)
                    )
                end

                return CFrame.new(Destination.Position + Vector3.new(0, 2, 0))
            end

            BuildEntries()

            local function GetBestQuest(Level, Origin)
                Level = tonumber(Level) or 1

                local BestEntry
                local BestMin = -math.huge
                local BestDistance = math.huge

                -- Prefer the highest eligible quest level. When different quests share
                -- that level (for example, Pirate and Marine starter quests), choose the
                -- giver nearest to the player's actual spawn/current position.
                for Index = #Entries, 1, -1 do
                    local Entry = Entries[Index]
                    if Level >= Entry.Min and not Entry.IsBoss then
                        local Giver, Distance = SelectGiver(Entry.Quest, Origin)
                        if Giver then
                            local Result = table.clone(Entry)
                            Result.QuestGiver = Giver

                            if GetQuestDestination(Result)
                                and (
                                    Entry.Min > BestMin
                                    or (Entry.Min == BestMin and Distance < BestDistance)
                                ) then
                                BestEntry = Result
                                BestMin = Entry.Min
                                BestDistance = Distance
                            end
                        end
                    end
                end

                return BestEntry
            end

            local function FindEntry(QuestName, MobName)
                for _, Entry in ipairs(Entries) do
                    if (not QuestName or Entry.Quest == QuestName)
                        and (not MobName or Entry.Mob == MobName) then
                        return Entry
                    end
                end
                return nil
            end

            return {
                Refresh = BuildEntries,
                IsReady = function()
                    return Quests ~= nil and #Entries > 0
                end,
                GetError = function()
                    if not Quests then
                        return "QUEST DATA UNAVAILABLE"
                    end
                    if #Entries == 0 then
                        return "QUEST NPC DATA UNAVAILABLE"
                    end
                    return "NO REGULAR LEVEL QUEST AVAILABLE"
                end,
                ParseTask = ParseTask,
                GetEntries = function()
                    return Entries
                end,
                FindEntry = FindEntry,
                GetBestQuest = GetBestQuest,
                GetQuestDestination = GetQuestDestination,
            }
        end
    end
    Modules["QuestData"] = chunk()
end

-- ===== Bring.lua =====
do
    local function chunk()
        -- Blox Fruits | Ground-aware Cluster Bring

        return function(Context)
            local Enemies = Context.Enemies
            local Workspace = Context.Workspace or workspace
            local LocalPlayer = Context.LocalPlayer
            local State = Context.State
            local EnemyUtils = Context.EnemyUtils

            -- One anchor plus nine gathered NPCs matches the 10-target attack batch.
            local FIRST_SEEN_DELAY = 0.40
            local BRING_INTERVAL = 0.40
            local VERIFY_DELAY = 0.65
            local BRING_RETRY_COOLDOWN = 1.0
            local MAX_MOVES_PER_PASS = 4
            local MAX_GROUND_HEIGHT_DIFFERENCE = 12
            local DESTINATION_TOLERANCE = 7
            local VERIFY_TOLERANCE = 7
            local MAX_GROUP_TARGETS = 9
            local MAX_SLOT_GROUND_PROBES = 3
            local ATTACK_RANGE_MARGIN = 2
            local SPAWN_GROUND_RETRY_INTERVAL = 3

            local GroundParams = RaycastParams.new()
            GroundParams.FilterType = Enum.RaycastFilterType.Exclude
            GroundParams.IgnoreWater = false
            pcall(function()
                GroundParams.RespectCanCollide = true
            end)

            local LastBringAt = 0

            -- Weak model keys avoid retaining NPC instances after they are removed.
            local FirstSeenAt = setmetatable({}, { __mode = "k" })
            local LastMovedAt = setmetatable({}, { __mode = "k" })
            local PendingMoves = setmetatable({}, { __mode = "k" })
            local FailedUntil = setmetatable({}, { __mode = "k" })
            local SlotsByModel = setmetatable({}, { __mode = "k" })
            local SlotOwners = {}
            local SpawnGroundCache = setmetatable({}, { __mode = "k" })
            local PendingBringTargets = setmetatable({}, { __mode = "k" })
            local RejectedBringTargets = setmetatable({}, { __mode = "k" })

            -- These maps control LOCK only. FastAttack always receives the full target list.
            State.BringPendingTargets = PendingBringTargets
            State.BringRejectedTargets = RejectedBringTargets

            local function GetHumanoid(Model)
                return Model and Model:FindFirstChildOfClass("Humanoid") or nil
            end

            local function GetRoot(Model)
                if not Model then
                    return nil
                end

                local Root = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart
                return Root and Root:IsA("BasePart") and Root or nil
            end

            -- ReceiveAge is not a reliable client-side ownership gate. A hard pre-check
            -- can reject server-simulated NPCs before PivotTo is even attempted.
            -- Only anchored assemblies are rejected here; bounded position verification
            -- below decides whether the move survives server reconciliation.
            local function IsAssemblyMovable(Root)
                if not Root or not Root.Parent then
                    return false
                end

                local Success, AssemblyRoot = pcall(function()
                    return Root.AssemblyRootPart or Root
                end)

                return Success
                    and AssemblyRoot ~= nil
                    and AssemblyRoot.Parent ~= nil
                    and not AssemblyRoot.Anchored
            end
            local function IsAlive(Model, Name)
                if not Model or not Model:IsA("Model") or Model.Name ~= Name then
                    return false
                end

                local Humanoid = GetHumanoid(Model)
                return Humanoid ~= nil and Humanoid.Health > 0 and GetRoot(Model) ~= nil
            end

            local function UpdateGroundFilter()
                local Excluded = { Enemies }
                local Character = LocalPlayer and LocalPlayer.Character
                if Character then
                    Excluded[#Excluded + 1] = Character
                end
                GroundParams.FilterDescendantsInstances = Excluded
            end

            local function GetGroundAt(Position, ReferenceY)
                local Origin = Vector3.new(
                    Position.X,
                    ReferenceY + 18,
                    Position.Z
                )
                local Result = Workspace:Raycast(
                    Origin,
                    Vector3.new(0, -80, 0),
                    GroundParams
                )

                if not Result or Result.Material == Enum.Material.Water then
                    return nil
                end

                return Result.Position
            end

            local function GetRootClearance(Model, Root, Humanoid)
                local Success, BoxCFrame, BoxSize = pcall(function()
                    return Model:GetBoundingBox()
                end)

                if Success and typeof(BoxCFrame) == "CFrame" and typeof(BoxSize) == "Vector3" then
                    local ModelBottomY = BoxCFrame.Position.Y - BoxSize.Y * 0.5
                    local Clearance = Root.Position.Y - ModelBottomY
                    if Clearance > 0 then
                        return math.clamp(Clearance, 1.5, 8)
                    end
                end

                return math.clamp(
                    (tonumber(Humanoid.HipHeight) or 0) + Root.Size.Y * 0.5 + 0.5,
                    2,
                    8
                )
            end

            local function GetCachedSpawnGround(Model, SpawnOrigin, Now)
                local Cached = SpawnGroundCache[Model]
                if Cached and Cached.Origin == SpawnOrigin then
                    if Cached.Ground then
                        return Cached.Ground
                    end

                    -- A failed raycast may mean the spawn terrain is not streamed yet.
                    if Now - Cached.CheckedAt < SPAWN_GROUND_RETRY_INTERVAL then
                        return nil
                    end
                end

                local Ground = GetGroundAt(SpawnOrigin, SpawnOrigin.Y)
                SpawnGroundCache[Model] = {
                    Origin = SpawnOrigin,
                    Ground = Ground,
                    CheckedAt = Now,
                }
                return Ground
            end

            -- Solve the horizontal cross-section of the two 3D spheres at the NPC's
            -- expected grounded root height. Radial distance is solved continuously.
            local function GetIntersectionSlot(
                AttackOrigin,
                AttackRange,
                AttackGroundY,
                SpawnOrigin,
                SpawnSphereRadius,
                RootClearance,
                SlotIndex,
                SlotCount
            )
                local TargetY = AttackGroundY + RootClearance + 0.5
                local SafeAttackRadius = math.max(0, AttackRange - ATTACK_RANGE_MARGIN)
                local AttackHeight = TargetY - AttackOrigin.Y
                local SpawnHeight = TargetY - SpawnOrigin.Y

                local AttackRadiusSquared = SafeAttackRadius * SafeAttackRadius - AttackHeight * AttackHeight
                local SpawnRadiusSquared = SpawnSphereRadius * SpawnSphereRadius - SpawnHeight * SpawnHeight
                if AttackRadiusSquared <= 0 or SpawnRadiusSquared <= 0 then
                    return nil
                end

                local AttackHorizontalRadius = math.sqrt(AttackRadiusSquared)
                local SpawnHorizontalRadius = math.sqrt(SpawnRadiusSquared)
                local MinimumRadius = math.min(
                    AttackHorizontalRadius * 0.5,
                    SpawnHorizontalRadius * 0.5
                )
                if MinimumRadius <= 1 then
                    return nil
                end

                local OffsetX = SpawnOrigin.X - AttackOrigin.X
                local OffsetZ = SpawnOrigin.Z - AttackOrigin.Z
                local CenterDistance = math.sqrt(OffsetX * OffsetX + OffsetZ * OffsetZ)
                local BaseAngle = CenterDistance > 0.001 and math.atan2(OffsetZ, OffsetX) or 0

                local FullCircle = false
                local HalfAngle = math.pi

                if CenterDistance <= 0.001
                    or CenterDistance + MinimumRadius <= SpawnHorizontalRadius then
                    FullCircle = true
                else
                    -- If the player is inside the spawn cross-section, directions
                    -- must fit the minimum-spacing ring. Otherwise, rays must enter
                    -- the spawn sphere before reaching the safe attack boundary.
                    local BoundaryRadius = CenterDistance <= SpawnHorizontalRadius
                        and MinimumRadius
                        or AttackHorizontalRadius

                    local CosLimit = (
                        CenterDistance * CenterDistance
                        + BoundaryRadius * BoundaryRadius
                        - SpawnHorizontalRadius * SpawnHorizontalRadius
                    ) / (2 * CenterDistance * BoundaryRadius)

                    if CosLimit > 1.0001 then
                        return nil
                    end

                    if CosLimit <= -1 then
                        FullCircle = true
                    else
                        HalfAngle = math.acos(math.clamp(CosLimit, -1, 1))
                    end
                end

                local RelativeAngle
                if FullCircle then
                    RelativeAngle = (SlotIndex - 1) * (2 * math.pi / SlotCount)
                else
                    local SlotFraction = SlotCount <= 1
                        and 0.5
                        or (SlotIndex - 1) / (SlotCount - 1)
                    RelativeAngle = (SlotFraction * 2 - 1) * HalfAngle
                end

                local Projection = CenterDistance * math.cos(RelativeAngle)
                local PerpendicularSquared = math.max(
                    0,
                    CenterDistance * CenterDistance - Projection * Projection
                )
                local Discriminant = SpawnHorizontalRadius * SpawnHorizontalRadius
                    - PerpendicularSquared
                if Discriminant < -0.01 then
                    return nil
                end

                local RootDiscriminant = math.sqrt(math.max(0, Discriminant))
                local EntryDistance = Projection - RootDiscriminant
                local ExitDistance = Projection + RootDiscriminant
                local Radius = math.max(MinimumRadius, EntryDistance, 0)

                if Radius > ExitDistance + 0.05
                    or Radius > AttackHorizontalRadius + 0.05 then
                    return nil
                end

                local Angle = BaseAngle + RelativeAngle
                return Vector3.new(
                    AttackOrigin.X + math.cos(Angle) * Radius,
                    TargetY,
                    AttackOrigin.Z + math.sin(Angle) * Radius
                )
            end

            local function GetSafeDestination(
                AttackOrigin,
                AttackRange,
                AttackGroundY,
                ProposedPosition,
                SpawnOrigin,
                SpawnSphereRadius,
                SourceGround,
                RootClearance
            )
                if typeof(SpawnOrigin) ~= "Vector3"
                    or typeof(ProposedPosition) ~= "Vector3"
                    or not SourceGround then
                    return nil
                end

                if SpawnOrigin.Y < SourceGround.Y + 0.5
                    or math.abs(SourceGround.Y - AttackGroundY) > MAX_GROUND_HEIGHT_DIFFERENCE then
                    return nil
                end

                local Ground = GetGroundAt(ProposedPosition, AttackOrigin.Y)
                if not Ground
                    or math.abs(Ground.Y - AttackGroundY) > MAX_GROUND_HEIGHT_DIFFERENCE then
                    return nil
                end

                local Destination = Vector3.new(
                    ProposedPosition.X,
                    Ground.Y + RootClearance + 0.5,
                    ProposedPosition.Z
                )

                -- Final 3D checks remain authoritative after snapping to real terrain.
                if (Destination - SpawnOrigin).Magnitude > SpawnSphereRadius then
                    return nil
                end

                if (Destination - AttackOrigin).Magnitude > AttackRange then
                    return nil
                end

                return Destination
            end

            local function ReleaseSlot(Model)
                local Slot = SlotsByModel[Model]
                if Slot then
                    if SlotOwners[Slot] == Model then
                        SlotOwners[Slot] = nil
                    end
                    SlotsByModel[Model] = nil
                end
            end

            local function GetSlot(
                Model,
                Root,
                Humanoid,
                SpawnOrigin,
                SourceGround,
                AttackOrigin,
                AttackRange,
                AttackGroundY,
                SpawnSphereRadius
            )
                local RootClearance = GetRootClearance(Model, Root, Humanoid)
                local GroundProbesUsed = 0

                local Existing = SlotsByModel[Model]
                if Existing and SlotOwners[Existing] == Model then
                    local ProposedPosition = GetIntersectionSlot(
                        AttackOrigin,
                        AttackRange,
                        AttackGroundY,
                        SpawnOrigin,
                        SpawnSphereRadius,
                        RootClearance,
                        Existing,
                        MAX_GROUP_TARGETS
                    )

                    local Destination = nil
                    if ProposedPosition then
                        GroundProbesUsed = GroundProbesUsed + 1
                        Destination = GetSafeDestination(
                            AttackOrigin,
                            AttackRange,
                            AttackGroundY,
                            ProposedPosition,
                            SpawnOrigin,
                            SpawnSphereRadius,
                            SourceGround,
                            RootClearance
                        )
                    end

                    if Destination then
                        return Existing, Destination
                    end

                    ReleaseSlot(Model)
                end

                local Options = {}
                for Index = 1, MAX_GROUP_TARGETS do
                    if not SlotOwners[Index] or SlotOwners[Index] == Model then
                        local ProposedPosition = GetIntersectionSlot(
                            AttackOrigin,
                            AttackRange,
                            AttackGroundY,
                            SpawnOrigin,
                            SpawnSphereRadius,
                            RootClearance,
                            Index,
                            MAX_GROUP_TARGETS
                        )

                        if ProposedPosition then
                            Options[#Options + 1] = {
                                Index = Index,
                                Position = ProposedPosition,
                                TravelDistance = (ProposedPosition - Root.Position).Magnitude,
                            }
                        end
                    end
                end

                -- Prefer the geometrically closest slot, but only raycast a small
                -- number of candidates instead of probing every formation point.
                table.sort(Options, function(A, B)
                    if A.TravelDistance ~= B.TravelDistance then
                        return A.TravelDistance < B.TravelDistance
                    end
                    return A.Index < B.Index
                end)

                local ProbeCount = math.min(MAX_SLOT_GROUND_PROBES - GroundProbesUsed, #Options)
                for OptionIndex = 1, ProbeCount do
                    local Option = Options[OptionIndex]
                    local Destination = GetSafeDestination(
                        AttackOrigin,
                        AttackRange,
                        AttackGroundY,
                        Option.Position,
                        SpawnOrigin,
                        SpawnSphereRadius,
                        SourceGround,
                        RootClearance
                    )

                    if Destination then
                        SlotsByModel[Model] = Option.Index
                        SlotOwners[Option.Index] = Model
                        return Option.Index, Destination
                    end
                end

                return nil, nil
            end

            local function VerifyPreviousMove(Model, Root, Now)
                local Pending = PendingMoves[Model]
                if not Pending then
                    return false
                end

                if Now - Pending.At < VERIFY_DELAY then
                    return true
                end

                PendingMoves[Model] = nil
                PendingBringTargets[Model] = nil

                local RemainingDistance = (Root.Position - Pending.Destination).Magnitude
                local ReachedStep = RemainingDistance <= VERIFY_TOLERANCE

                -- A failed server reconciliation blocks only another Bring attempt.
                -- FastAttack still hits this NPC; LOCK skips it briefly so a local freeze
                -- cannot hide the server-corrected position.
                if not ReachedStep then
                    FailedUntil[Model] = Now + BRING_RETRY_COOLDOWN
                    RejectedBringTargets[Model] = Now + BRING_RETRY_COOLDOWN
                    ReleaseSlot(Model)
                    return false
                end

                RejectedBringTargets[Model] = nil
                return false
            end

            local function CleanupSlots(Name)
                for Model in pairs(SlotsByModel) do
                    local Humanoid = GetHumanoid(Model)
                    local Root = GetRoot(Model)
                    local SpawnOrigin = EnemyUtils.GetSpawnOrigin(Model)

                    if Model.Parent ~= Enemies
                        or Model.Name ~= Name
                        or not Humanoid
                        or Humanoid.Health <= 0
                        or not Root
                        or not SpawnOrigin then
                        PendingMoves[Model] = nil
                        PendingBringTargets[Model] = nil
                        RejectedBringTargets[Model] = nil
                        ReleaseSlot(Model)
                    end
                end
            end

            local function Bring(Name, Anchor, ConfiguredSphereRadius, MaxTargets, ConfiguredAttackRange)
                local Now = os.clock()
                if Now - LastBringAt < BRING_INTERVAL then
                    return 0
                end

                if type(Name) ~= "string" or Name == "" then
                    return 0
                end

                local AnchorRoot = GetRoot(Anchor)
                local Character = LocalPlayer and LocalPlayer.Character
                local AttackRoot = Character and Character:FindFirstChild("HumanoidRootPart")
                if not AnchorRoot or not AnchorRoot.Parent or not IsAlive(Anchor, Name)
                    or not AttackRoot or not AttackRoot.Parent then
                    return 0
                end

                LastBringAt = Now

                local SpawnSphereRadius = math.clamp(tonumber(ConfiguredSphereRadius) or 200, 30, 1000)
                local AttackRange = math.clamp(tonumber(ConfiguredAttackRange) or 60, 55, 65)
                local TargetLimit = math.clamp(
                    math.floor(tonumber(MaxTargets) or MAX_GROUP_TARGETS),
                    1,
                    MAX_GROUP_TARGETS
                )

                -- Match FastAttack:GetTargets exactly: its range is measured from the
                -- player's current HumanoidRootPart, not from the anchor's spawn point.
                local AttackOrigin = AttackRoot.Position
                UpdateGroundFilter()

                local AttackGround = GetGroundAt(AttackOrigin, AttackOrigin.Y)
                if not AttackGround then
                    return 0
                end

                -- The anchor remains the first attack target. Other NPCs are spread
                -- around the player inside the actual attack sphere.
                -- If a recently moved candidate becomes the anchor, keep its LOCK guard
                -- until the same position verification completes; never filter its hits.
                if PendingMoves[Anchor] then
                    VerifyPreviousMove(Anchor, AnchorRoot, Now)
                else
                    PendingBringTargets[Anchor] = nil
                end
                ReleaseSlot(Anchor)
                CleanupSlots(Name)

                local Candidates = {}

                for _, Model in ipairs(EnemyUtils.GetAlive(Name)) do
                    if Model ~= Anchor then
                        local Humanoid = GetHumanoid(Model)
                        local Root = GetRoot(Model)
                        local SpawnOrigin = EnemyUtils.GetSpawnOrigin(Model)

                        if Humanoid and Root and typeof(SpawnOrigin) == "Vector3" then
                            local FirstSeen = FirstSeenAt[Model]
                            if not FirstSeen then
                                FirstSeenAt[Model] = Now
                            elseif Now - FirstSeen >= FIRST_SEEN_DELAY then
                                local WaitingForVerification = VerifyPreviousMove(Model, Root, Now)

                                if not WaitingForVerification
                                    and (FailedUntil[Model] or 0) <= Now then
                                    -- Prioritize candidates nearest the player's attack area.
                                    -- Eligibility is decided by the intersection of the NPC's
                                    -- spawn sphere and the player's attack sphere.
                                    local CurrentAttackDistance = (Root.Position - AttackOrigin).Magnitude
                                    local OriginDistance = (SpawnOrigin - AttackOrigin).Magnitude

                                    -- Already-valid attack targets need no movement. The sphere
                                    -- intersection test also avoids work for unreachable spawns:
                                    -- distance between centers cannot exceed both radii combined.
                                    if CurrentAttackDistance > AttackRange
                                        and OriginDistance <= SpawnSphereRadius + AttackRange then
                                        Candidates[#Candidates + 1] = {
                                            Model = Model,
                                            SpawnOrigin = SpawnOrigin,
                                            OriginDistance = OriginDistance,
                                            Slot = SlotsByModel[Model],
                                            LastMoved = LastMovedAt[Model] or -math.huge,
                                        }
                                    else
                                        ReleaseSlot(Model)
                                    end
                                end
                            end
                        end
                    end
                end

                -- Preserve existing slots first, then prefer candidates whose spawn origins are
                -- closest to the player attack origin. Eligibility is decided by both spheres.
                table.sort(Candidates, function(A, B)
                    if (A.Slot ~= nil) ~= (B.Slot ~= nil) then
                        return A.Slot ~= nil
                    end

                    if A.OriginDistance ~= B.OriginDistance then
                        return A.OriginDistance < B.OriginDistance
                    end

                    return A.LastMoved < B.LastMoved
                end)

                local MoveLimit = math.min(TargetLimit, MAX_MOVES_PER_PASS)
                local Moved = 0
                local Processed = 0

                for _, Candidate in ipairs(Candidates) do
                    if Processed >= MoveLimit then
                        break
                    end

                    local Model = Candidate.Model
                    local Root = GetRoot(Model)
                    local Humanoid = GetHumanoid(Model)

                    if Model.Parent == Enemies and Root and Humanoid and Humanoid.Health > 0 then
                        Processed = Processed + 1
                        local SpawnOrigin = Candidate.SpawnOrigin
                        local SourceGround = GetCachedSpawnGround(Model, SpawnOrigin, Now)

                        if not SourceGround
                            or SpawnOrigin.Y < SourceGround.Y + 0.5
                            or math.abs(SourceGround.Y - AttackGround.Y) > MAX_GROUND_HEIGHT_DIFFERENCE then
                            FailedUntil[Model] = Now + BRING_RETRY_COOLDOWN
                            ReleaseSlot(Model)
                        else
                            local Slot, Destination = GetSlot(
                                Model,
                                Root,
                                Humanoid,
                                SpawnOrigin,
                                SourceGround,
                                AttackOrigin,
                                AttackRange,
                                AttackGround.Y,
                                SpawnSphereRadius
                            )

                            if Slot and Destination then
                                -- Move directly to the final validated slot in one PivotTo.
                                -- No intermediate 55-stud / 8-stud steps.
                                local MoveDelta = Destination - Root.Position
                                local MoveDistance = MoveDelta.Magnitude
                                if MoveDistance > DESTINATION_TOLERANCE then
                                    local StartPosition = Root.Position

                                    if IsAssemblyMovable(Root) then
                                        -- Pending status excludes LOCK only, never hit submission.
                                        PendingBringTargets[Model] = true

                                        local Success = pcall(function()
                                            Model:PivotTo(Model:GetPivot() + MoveDelta)
                                        end)

                                        if not Success then
                                            Success = pcall(function()
                                                Root.CFrame = Root.CFrame + MoveDelta
                                            end)
                                        end

                                        if Success then
                                            local MovedAt = os.clock()
                                            PendingBringTargets[Model] = true
                                            PendingMoves[Model] = {
                                                At = MovedAt,
                                                SpawnOrigin = SpawnOrigin,
                                                StartTargetDistance = MoveDistance,
                                                Destination = Destination,
                                                StepDistance = MoveDistance,
                                            }
                                            LastMovedAt[Model] = MovedAt
                                            Moved = Moved + 1
                                        else
                                            PendingBringTargets[Model] = nil
                                            FailedUntil[Model] = os.clock() + BRING_RETRY_COOLDOWN
                                            ReleaseSlot(Model)
                                        end
                                    else
                                        FailedUntil[Model] = os.clock() + BRING_RETRY_COOLDOWN
                                        ReleaseSlot(Model)
                                    end
                                end
                            else
                                FailedUntil[Model] = Now + BRING_RETRY_COOLDOWN
                                ReleaseSlot(Model)
                            end
                        end
                    end
                end

                return Moved
            end

            return {
                Bring = Bring,
            }
        end
    end
    Modules["Bring"] = chunk()
end

-- ===== SeaUnlock.lua =====
do
    local function chunk()
        -- Blox Fruits | Automatic First-to-Second-Sea Unlock
        -- Runs only while Auto Farm Level is enabled and the player is Level 700+ in Sea 1.
        -- Server progress flags are authoritative; local door/NPC state is used only as a fallback.

        return function(Context)
            local Brand = Context.Brand
            local Config = Context.Config
            local State = Context.State
            local LocalPlayer = Context.LocalPlayer
            local ReplicatedStorage = Context.ReplicatedStorage
            local Workspace = Context.Workspace or workspace
            local CommF = Context.CommF
            local Movement = Context.Movement
            local WeaponUtils = Context.WeaponUtils
            local Enemies = Context.Enemies or Workspace:FindFirstChild("Enemies")
            local Env = Context.Env or _G

            local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
            local OnTalkToNPC = Remotes and Remotes:FindFirstChild("OnTalkToNPC")

            local PRISON_APPROACH = Vector3.new(4849.30, 5.65, 719.61)
            local ICE_DOOR_APPROACH = Vector3.new(1290, 24, -1357)
            local ICE_BOSS_SPAWN = Vector3.new(1266.09, 26.18, -1399.58)
            local MIDDLE_TOWN_CAPTAIN = Vector3.new(-1130.2, 9.2, 1714.9)

            local BOSS_NAMES = {
                ["Ice Admiral [Lv. 700] [Boss]"] = true,
                ["Ice Admiral"] = true,
            }

            local PROGRESS_POLL_INTERVAL = 1.5
            local TALK_RETRY_INTERVAL = 2.5
            local USE_KEY_RETRY_INTERVAL = 2.5
            local TRAVEL_RETRY_INTERVAL = 5
            local MOVE_RETRY_INTERVAL = 2.5
            local MOVE_ARRIVAL_DISTANCE = 14

            local CachedProgress = nil
            local LastProgressAt = 0
            local NextProgressQueryAt = 0
            local NextTalkAt = 0
            local NextUseKeyAt = 0
            local NextTravelAt = 0
            local NextMoveAt = 0
            local LastMoveTarget = nil
            local TalkedToDetectiveAfterBoss = false
            local TalkedToCaptain = false
            local QueuedTeleportLoader = false

            local function GetCurrentSea()
                if Movement and type(Movement.GetSeaId) == "function" then
                    local Success, Sea = pcall(Movement.GetSeaId)
                    if Success then
                        return Sea
                    end
                end
                return nil
            end

            local function GetCharacter()
                return LocalPlayer and LocalPlayer.Character or nil
            end

            local function GetRoot()
                return Movement and Movement.GetRoot and Movement.GetRoot() or nil
            end

            local function GetHumanoid()
                local Character = GetCharacter()
                return Character and Character:FindFirstChildOfClass("Humanoid") or nil
            end

            local function QueryProgress()
                local Now = os.clock()
                if Now < NextProgressQueryAt then
                    if CachedProgress and Now - LastProgressAt <= 8 then
                        return CachedProgress
                    end
                    return nil
                end

                NextProgressQueryAt = Now + PROGRESS_POLL_INTERVAL
                local Success, Result = pcall(function()
                    return CommF:InvokeServer("DressrosaQuestProgress")
                end)

                if Success
                    and type(Result) == "table"
                    and type(Result.UsedKey) == "boolean"
                    and type(Result.KilledIceBoss) == "boolean" then
                    CachedProgress = {
                        UsedKey = Result.UsedKey,
                        KilledIceBoss = Result.KilledIceBoss,
                    }
                    LastProgressAt = Now
                    return CachedProgress
                end

                if CachedProgress and Now - LastProgressAt <= 8 then
                    return CachedProgress
                end

                return nil
            end

            local function FindNPC(Name)
                local NPCs = Workspace:FindFirstChild("NPCs")
                if not NPCs then
                    return nil
                end
                return NPCs:FindFirstChild(Name)
            end

            local function GetNPCApproach(NPC, Fallback)
                if NPC then
                    local Root = NPC:FindFirstChild("HumanoidRootPart")
                        or NPC.PrimaryPart
                        or NPC:FindFirstChildWhichIsA("BasePart", true)
                    if Root and Root:IsA("BasePart") then
                        return Root.Position + Vector3.new(0, 2, 4)
                    end

                    if NPC:IsA("Model") then
                        local Success, Pivot = pcall(function()
                            return NPC:GetPivot()
                        end)
                        if Success then
                            return Pivot.Position + Vector3.new(0, 2, 4)
                        end
                    end
                end
                return Fallback
            end

            local function MoveNear(Target, ArrivalDistance)
                local Root = GetRoot()
                if not Root or typeof(Target) ~= "Vector3" then
                    return false
                end

                local Distance = (Root.Position - Target).Magnitude
                local Radius = ArrivalDistance or MOVE_ARRIVAL_DISTANCE
                if Distance <= Radius then
                    if Movement and Movement.HoldPosition then
                        Movement.HoldPosition(Target)
                    end
                    LastMoveTarget = Target
                    NextMoveAt = 0
                    return true
                end

                local Now = os.clock()
                local SameTarget = LastMoveTarget
                    and (LastMoveTarget - Target).Magnitude <= 8
                if SameTarget and Now < NextMoveAt then
                    return false
                end

                LastMoveTarget = Target
                NextMoveAt = Now + MOVE_RETRY_INTERVAL
                local Success = Movement.MoveTo(Target, 160, true)
                local UpdatedRoot = GetRoot()
                if Success and UpdatedRoot and (UpdatedRoot.Position - Target).Magnitude <= Radius + 4 then
                    NextMoveAt = 0
                    return true
                end

                return false
            end

            local function FindKey()
                local Character = GetCharacter()
                local Backpack = LocalPlayer
                    and (LocalPlayer:FindFirstChildOfClass("Backpack") or LocalPlayer:FindFirstChild("Backpack"))

                local Equipped = Character and Character:FindFirstChild("Key")
                if Equipped and Equipped:IsA("Tool") then
                    return Equipped
                end

                local Stored = Backpack and Backpack:FindFirstChild("Key")
                if Stored and Stored:IsA("Tool") then
                    return Stored
                end

                return nil
            end

            local function EquipKey()
                local Key = FindKey()
                local Character = GetCharacter()
                local Humanoid = GetHumanoid()
                if not Key or not Character or not Humanoid then
                    return false
                end

                if Key.Parent ~= Character then
                    local Success = pcall(function()
                        Humanoid:EquipTool(Key)
                    end)
                    if not Success then
                        return false
                    end
                end

                return Key.Parent == Character
            end

            local function IsIceDoorOpen()
                local Map = Workspace:FindFirstChild("Map")
                local Ice = Map and Map:FindFirstChild("Ice")
                local Door = Ice and Ice:FindFirstChild("Door")
                if not Door then
                    return false
                end

                local Part = Door:IsA("BasePart") and Door
                    or Door:FindFirstChildWhichIsA("BasePart", true)
                return Part ~= nil and Part.CanCollide == false and Part.Transparency >= 0.95
            end

            local function TalkToNPC(NPC)
                if not NPC or os.clock() < NextTalkAt then
                    return false
                end

                NextTalkAt = os.clock() + TALK_RETRY_INTERVAL
                if OnTalkToNPC and OnTalkToNPC:IsA("RemoteEvent") then
                    pcall(function()
                        OnTalkToNPC:FireServer(NPC)
                    end)
                    task.wait(0.15)
                end
                return true
            end

            local function RequestDetectiveKey(NPC)
                if not TalkToNPC(NPC) then
                    return false
                end

                pcall(function()
                    CommF:InvokeServer("DressrosaQuestProgress", "Detective")
                end)
                return true
            end

            local function FindIceBoss()
                if not Enemies then
                    return nil
                end

                for _, Model in ipairs(Enemies:GetChildren()) do
                    if BOSS_NAMES[Model.Name] then
                        local Humanoid = Model:FindFirstChildOfClass("Humanoid")
                        local Root = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart
                        if Humanoid and Humanoid.Health > 0 and Root and Root:IsA("BasePart") then
                            return Model, Humanoid, Root
                        end
                    end
                end

                return nil
            end

            local function GetBossWaitPosition()
                local Template = ReplicatedStorage:FindFirstChild("Ice Admiral [Lv. 700] [Boss]", true)
                    or ReplicatedStorage:FindFirstChild("Ice Admiral", true)
                if Template and Template:IsA("Model") then
                    local Root = Template:FindFirstChild("HumanoidRootPart") or Template.PrimaryPart
                    if Root and Root:IsA("BasePart") then
                        return Root.Position + Vector3.new(0, 22, 0)
                    end
                end
                return ICE_BOSS_SPAWN + Vector3.new(0, 22, 0)
            end

            local function QueueLoaderAfterTeleport()
                if QueuedTeleportLoader then
                    return
                end
                QueuedTeleportLoader = true

                local Queue = Env.queue_on_teleport or Env.queueonteleport
                if type(Queue) == "function" then
                    local Loader = table.concat({
                        'local E=(type(getgenv)=="function" and getgenv()) or _G; E.',
                        Brand.EnvPrefix,
                        'ResumeAutoFarmAfterSea2=true; loadstring(game:HttpGet("https://raw.githubusercontent.com/',
                        Brand.Repo,
                        '/',
                        Brand.Branch,
                        '/main.lua"))()',
                    })
                    pcall(Queue, Loader)
                end
            end

            local function StepForKey(Progress)
                local Key = FindKey()
                if not Key then
                    local Detective = FindNPC("Military Detective")
                    local Target = GetNPCApproach(Detective, PRISON_APPROACH)
                    if not MoveNear(Target, 15) then
                        return true, "SEA 2: FLYING TO MILITARY DETECTIVE", nil
                    end

                    if Detective then
                        RequestDetectiveKey(Detective)
                        return true, "SEA 2: REQUESTING KEY FROM DETECTIVE", nil
                    end

                    return true, "SEA 2: WAITING FOR MILITARY DETECTIVE", nil
                end

                if not EquipKey() then
                    return true, "SEA 2: EQUIPPING KEY", nil
                end

                if not Progress.UsedKey and not IsIceDoorOpen() then
                    if not MoveNear(ICE_DOOR_APPROACH, 12) then
                        return true, "SEA 2: CARRYING KEY TO ICE DOOR", nil
                    end

                    local Now = os.clock()
                    if Now >= NextUseKeyAt then
                        NextUseKeyAt = Now + USE_KEY_RETRY_INTERVAL
                        pcall(function()
                            CommF:InvokeServer("DressrosaQuestProgress", "UseKey")
                        end)
                    end

                    return true, "SEA 2: USING KEY AT ICE DOOR", nil
                end

                return true, "SEA 2: ICE DOOR OPENED", nil
            end

            local function StepForIceAdmiral()
                local Boss, Humanoid, BossRoot = FindIceBoss()
                if not Boss then
                    local WaitPosition = GetBossWaitPosition()
                    MoveNear(WaitPosition, MOVE_ARRIVAL_DISTANCE)
                    return true, "SEA 2: WAITING FOR ICE ADMIRAL", nil
                end

                local HoverPosition = BossRoot.Position + Vector3.new(0, 22, 0)
                if not MoveNear(HoverPosition, 16) then
                    return true, "SEA 2: MOVING ABOVE ICE ADMIRAL", nil
                end

                local Weapon = WeaponUtils and WeaponUtils.Equip(Config.FarmWeapon or "Melee")
                if not Weapon then
                    return true, "SEA 2: WAITING FOR FARM WEAPON", nil
                end

                if Humanoid.Health > 0 then
                    return true, "SEA 2: FIGHTING ICE ADMIRAL", Boss.Name
                end

                return true, "SEA 2: WAITING FOR BOSS CONFIRMATION", nil
            end

            local function StepBackToDetective()
                local Detective = FindNPC("Military Detective")
                local Target = GetNPCApproach(Detective, PRISON_APPROACH)
                if not MoveNear(Target, 15) then
                    return true, "SEA 2: RETURNING TO MILITARY DETECTIVE", nil
                end

                if not Detective then
                    return true, "SEA 2: WAITING FOR MILITARY DETECTIVE", nil
                end

                if not TalkedToDetectiveAfterBoss and TalkToNPC(Detective) then
                    pcall(function()
                        CommF:InvokeServer("DressrosaQuestProgress", "Detective")
                    end)
                    TalkedToDetectiveAfterBoss = true
                    return true, "SEA 2: REPORTING ICE ADMIRAL DEFEAT", nil
                end

                TalkedToDetectiveAfterBoss = true
                return true, "SEA 2: FINDING EXPERIENCED CAPTAIN", nil
            end

            local function StepToCaptain()
                local Captain = FindNPC("Experienced Captain")
                local Target = GetNPCApproach(Captain, MIDDLE_TOWN_CAPTAIN)
                if not MoveNear(Target, 15) then
                    return true, "SEA 2: FLYING TO EXPERIENCED CAPTAIN", nil
                end

                if not Captain then
                    return true, "SEA 2: WAITING FOR EXPERIENCED CAPTAIN", nil
                end

                if not TalkedToCaptain then
                    if TalkToNPC(Captain) then
                        TalkedToCaptain = true
                        return true, "SEA 2: SPEAKING WITH EXPERIENCED CAPTAIN", nil
                    end
                    return true, "SEA 2: WAITING TO SPEAK WITH EXPERIENCED CAPTAIN", nil
                end

                if os.clock() >= NextTravelAt then
                    NextTravelAt = os.clock() + TRAVEL_RETRY_INTERVAL
                    State.ResumeAutoFarmAfterSea2 = true
                    QueueLoaderAfterTeleport()

                    local Success, Result = pcall(function()
                        return CommF:InvokeServer("TravelDressrosa")
                    end)
                    if not Success then
                        State.ResumeAutoFarmAfterSea2 = true
                        return true, "SEA 2: RETRYING CAPTAIN TRAVEL", nil
                    end
                    return true, "SEA 2: TRAVELING TO SECOND SEA", nil
                end

                return true, "SEA 2: WAITING FOR SEA TRANSFER", nil
            end

            local function Step(Level)
                if (tonumber(Level) or 0) < 700 or GetCurrentSea() ~= 1 then
                    return false, nil, nil
                end

                local Progress = QueryProgress()
                if not Progress then
                    return true, "SEA 2: WAITING FOR QUEST STATUS (CHECK REMOTE INSPECTOR SEND)", nil
                end

                if Progress.KilledIceBoss then
                    if not TalkedToDetectiveAfterBoss then
                        return StepBackToDetective()
                    end
                    return StepToCaptain()
                end

                if Progress.UsedKey or IsIceDoorOpen() then
                    State.ResumeAutoFarmAfterSea2 = nil
                    return StepForIceAdmiral()
                end

                return StepForKey(Progress)
            end

            return {
                Step = Step,
            }
        end
    end
    Modules["SeaUnlock"] = chunk()
end

-- ===== FastAttack.lua =====
do
    local function chunk()
        return function(Context)
            local Config = Context.Config
            local State = Context.State
            local Generation = Context.Generation
            local LocalPlayer = Context.LocalPlayer
            local EnemyUtils = Context.EnemyUtils
            local RegisterAttack = Context.RegisterAttack
            local RegisterHit = Context.RegisterHit
            local UserInputService = Context.UserInputService
            local SaveSettings = Context.SaveSettings

            local UI = Context.UI
            local Create = UI.Create
            local AddCorner = UI.AddCorner
            local Colors = UI.Colors
            local Page = UI.FastAttackPage

            local MAX_TARGETS_PER_HIT = 10
            local FREEZE_FORCE_NAME = "BF_FastAttackFreeze"

            State.FrozenNPCs = type(State.FrozenNPCs) == "table" and State.FrozenNPCs or {}
            State.AutoFarmAttackEnabled = false
            State.AutoFarmTargetName = nil
            State.AutoFarmLockEnabled = false

            State.SetAutoFarmTargetName = function(MobName)
                State.AutoFarmTargetName = type(MobName) == "string" and MobName ~= "" and MobName or nil
            end
            State.ManualFastAttackEnabled = false
            Config.FreezeTargets = Config.FreezeTargets == true
            Config.Enabled = false

            local function RestoreFrozenTarget(Model)
                local Saved = State.FrozenNPCs[Model]
                if not Saved then
                    return
                end

                local Humanoid = Saved.Humanoid
                if Humanoid and Humanoid.Parent then
                    pcall(function()
                        Humanoid.WalkSpeed = Saved.WalkSpeed
                        Humanoid.JumpPower = Saved.JumpPower
                        Humanoid.JumpHeight = Saved.JumpHeight
                        Humanoid.AutoRotate = Saved.AutoRotate
                    end)
                end

                local RootPart = Saved.RootPart
                if RootPart and RootPart.Parent then
                    local Force = RootPart:FindFirstChild(FREEZE_FORCE_NAME)
                    if Force then
                        pcall(function()
                            Force:Destroy()
                        end)
                    end
                end

                State.FrozenNPCs[Model] = nil
            end

            local function RestoreAllFrozen()
                for Model in pairs(State.FrozenNPCs) do
                    RestoreFrozenTarget(Model)
                end
            end

            local function FreezeTarget(Target)
                local Model = Target.Model
                local Humanoid = Target.Humanoid
                local RootPart = Target.RootPart

                if not (Model and Humanoid and RootPart) then
                    return
                end

                local Saved = State.FrozenNPCs[Model]
                if not Saved then
                    Saved = {
                        Humanoid = Humanoid,
                        RootPart = RootPart,
                        WalkSpeed = Humanoid.WalkSpeed,
                        JumpPower = Humanoid.JumpPower,
                        JumpHeight = Humanoid.JumpHeight,
                        AutoRotate = Humanoid.AutoRotate,
                    }
                    State.FrozenNPCs[Model] = Saved
                end

                pcall(function()
                    if Humanoid.WalkSpeed > 0 then
                        Saved.WalkSpeed = Humanoid.WalkSpeed
                    end
                    if Humanoid.JumpPower > 0 then
                        Saved.JumpPower = Humanoid.JumpPower
                    end
                    if Humanoid.JumpHeight > 0 then
                        Saved.JumpHeight = Humanoid.JumpHeight
                    end

                    Humanoid.WalkSpeed = 0
                    Humanoid.JumpPower = 0
                    Humanoid.JumpHeight = 0
                    Humanoid.AutoRotate = false

                    -- LOCK is a soft Humanoid setting only. Do not zero assembly
                    -- velocity or attach a BodyVelocity: a client-side force can hold
                    -- a stale local pose while the server owns/simulates the NPC.
                    local LegacyForce = RootPart:FindFirstChild(FREEZE_FORCE_NAME)
                    if LegacyForce then
                        LegacyForce:Destroy()
                    end
                end)
            end

            local function ApplyFreeze(Targets)
                local ActiveTargets = {}

                for _, Target in ipairs(Targets) do
                    if Target.Model and Target.Humanoid and Target.RootPart then
                        ActiveTargets[Target.Model] = true
                        FreezeTarget(Target)
                    end
                end

                for Model in pairs(State.FrozenNPCs) do
                    if not ActiveTargets[Model] then
                        RestoreFrozenTarget(Model)
                    end
                end
            end

            RestoreAllFrozen()

            local ToggleCard = Create("Frame", {
                Position = UDim2.fromOffset(12, 12),
                Size = UDim2.new(1, -24, 0, 58),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
            }, Page)
            AddCorner(ToggleCard, 6)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 18),
                Size = UDim2.new(1, -154, 0, 22),
                BackgroundTransparency = 1,
                Text = "Fast Attack",
                TextColor3 = Colors.Text,
                TextSize = 13,
                Font = Enum.Font.GothamSemibold,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, ToggleCard)

            local ToggleButton = Create("TextButton", {
                Position = UDim2.new(1, -72, 0.5, -14),
                Size = UDim2.fromOffset(60, 28),
                BackgroundColor3 = Colors.PanelHover,
                BorderSizePixel = 0,
                Text = "OFF",
                TextColor3 = Colors.Muted,
                TextSize = 11,
                Font = Enum.Font.GothamSemibold,
                AutoButtonColor = true,
            }, ToggleCard)
            AddCorner(ToggleButton, 5)

            local FreezeButton = Create("TextButton", {
                Position = UDim2.new(1, -140, 0.5, -14),
                Size = UDim2.fromOffset(60, 28),
                BackgroundColor3 = Colors.PanelHover,
                BorderSizePixel = 0,
                Text = "LOCK OFF",
                TextColor3 = Colors.Muted,
                TextSize = 8,
                Font = Enum.Font.GothamSemibold,
                AutoButtonColor = true,
            }, ToggleCard)
            AddCorner(FreezeButton, 5)

            local function RefreshToggle()
                if State.AutoFarmAttackEnabled and not State.ManualFastAttackEnabled then
                    ToggleButton.Text = "AUTO"
                    ToggleButton.TextColor3 = Colors.Text
                    ToggleButton.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
                elseif Config.Enabled then
                    ToggleButton.Text = "ON"
                    ToggleButton.TextColor3 = Colors.Text
                    ToggleButton.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
                else
                    ToggleButton.Text = "OFF"
                    ToggleButton.TextColor3 = Colors.Muted
                    ToggleButton.BackgroundColor3 = Colors.PanelHover
                end
            end

            local function RefreshFreezeToggle()
                local IsManualLock = Config.FreezeTargets == true
                local IsFarmLock = State.AutoFarmLockEnabled == true

                if IsManualLock then
                    FreezeButton.Text = "LOCK ON"
                    FreezeButton.TextColor3 = Colors.Text
                    FreezeButton.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
                elseif IsFarmLock then
                    FreezeButton.Text = "AUTO LOCK"
                    FreezeButton.TextColor3 = Colors.Text
                    FreezeButton.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
                else
                    FreezeButton.Text = "LOCK OFF"
                    FreezeButton.TextColor3 = Colors.Muted
                    FreezeButton.BackgroundColor3 = Colors.PanelHover
                end
            end

            local function ApplyFastAttackState()
                Config.Enabled = State.ManualFastAttackEnabled == true
                    or State.AutoFarmAttackEnabled == true

                RefreshToggle()
                RefreshFreezeToggle()
            end

            State.SetFastAttackEnabled = function(Enabled)
                State.ManualFastAttackEnabled = Enabled == true
                ApplyFastAttackState()
            end

            State.SetAutoFarmAttack = function(Enabled, MobName)
                State.AutoFarmAttackEnabled = Enabled == true
                if type(MobName) == "string" and MobName ~= "" then
                    State.SetAutoFarmTargetName(MobName)
                end
                -- Auto Farm must never force local NPC freezing while validating hits.
                State.AutoFarmLockEnabled = false
                ApplyFastAttackState()
            end

            ToggleButton.MouseButton1Click:Connect(function()
                State.SetFastAttackEnabled(not State.ManualFastAttackEnabled)
            end)

            FreezeButton.MouseButton1Click:Connect(function()
                Config.FreezeTargets = not Config.FreezeTargets

                if not Config.FreezeTargets and not State.AutoFarmLockEnabled then
                    RestoreAllFrozen()
                end

                if type(SaveSettings) == "function" then
                    SaveSettings()
                end

                RefreshFreezeToggle()
            end)

            local function MakeSlider(Y, Title, ConfigKey, Minimum, Maximum, Step, Formatter)
                local Card = Create("Frame", {
                    Position = UDim2.fromOffset(12, Y),
                    Size = UDim2.new(1, -24, 0, 68),
                    BackgroundColor3 = Colors.Panel,
                    BorderSizePixel = 0,
                }, Page)
                AddCorner(Card, 6)

                Create("TextLabel", {
                    Position = UDim2.fromOffset(12, 7),
                    Size = UDim2.new(1, -100, 0, 20),
                    BackgroundTransparency = 1,
                    Text = Title,
                    TextColor3 = Colors.Text,
                    TextSize = 11,
                    Font = Enum.Font.GothamMedium,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, Card)

                local ValueLabel = Create("TextLabel", {
                    Position = UDim2.new(1, -102, 0, 7),
                    Size = UDim2.fromOffset(90, 20),
                    BackgroundTransparency = 1,
                    TextColor3 = Colors.Muted,
                    TextSize = 11,
                    Font = Enum.Font.Gotham,
                    TextXAlignment = Enum.TextXAlignment.Right,
                }, Card)

                local InputArea = Create("TextButton", {
                    Position = UDim2.fromOffset(12, 34),
                    Size = UDim2.new(1, -24, 0, 22),
                    BackgroundTransparency = 1,
                    Text = "",
                    AutoButtonColor = false,
                }, Card)

                local Track = Create("Frame", {
                    Position = UDim2.new(0, 0, 0.5, -2),
                    Size = UDim2.new(1, 0, 0, 4),
                    BackgroundColor3 = Colors.Track,
                    BorderSizePixel = 0,
                }, InputArea)
                AddCorner(Track, 2)

                local Fill = Create("Frame", {
                    Size = UDim2.new(0, 0, 1, 0),
                    BackgroundColor3 = Colors.Fill,
                    BorderSizePixel = 0,
                }, Track)
                AddCorner(Fill, 2)

                local Knob = Create("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.new(0, 0, 0.5, 0),
                    Size = UDim2.fromOffset(12, 12),
                    BackgroundColor3 = Colors.Text,
                    BorderSizePixel = 0,
                }, Track)
                AddCorner(Knob, 6)

                local Slider = {}

                local function Refresh()
                    local Current = Config[ConfigKey]
                    local Percent = math.clamp((Current - Minimum) / (Maximum - Minimum), 0, 1)
                    Fill.Size = UDim2.new(Percent, 0, 1, 0)
                    Knob.Position = UDim2.new(Percent, 0, 0.5, 0)
                    ValueLabel.Text = Formatter(Current)
                end

                function Slider.SetFromX(ScreenX)
                    local Width = InputArea.AbsoluteSize.X
                    if Width <= 0 then
                        return
                    end

                    local Percent = math.clamp(
                        (ScreenX - InputArea.AbsolutePosition.X) / Width,
                        0,
                        1
                    )
                    local RawValue = Minimum + Percent * (Maximum - Minimum)
                    local Rounded = Minimum + math.floor((RawValue - Minimum) / Step + 0.5) * Step

                    if Step < 1 then
                        Rounded = tonumber(string.format("%.2f", Rounded))
                    end

                    local PreviousValue = Config[ConfigKey]
                    Config[ConfigKey] = math.clamp(Rounded, Minimum, Maximum)
                    Refresh()

                    if Config[ConfigKey] ~= PreviousValue and type(SaveSettings) == "function" then
                        SaveSettings()
                    end
                end

                InputArea.InputBegan:Connect(function(Input)
                    if Input.UserInputType == Enum.UserInputType.MouseButton1
                        or Input.UserInputType == Enum.UserInputType.Touch then
                        UI.SetActiveSlider(Slider)
                        Slider.SetFromX(Input.Position.X)
                    end
                end)

                Refresh()
            end

            MakeSlider(82, "Attack interval", "AttackSpeed", 0.12, 0.14, 0.01, function(Value)
                return string.format("%.2f s", Value)
            end)

            MakeSlider(158, "Attack range", "AttackRange", 55, 60, 1, function(Value)
                return string.format("%d studs", Value)
            end)

            RefreshToggle()
            RefreshFreezeToggle()

            local function GetTargets()
                local Character = LocalPlayer.Character
                local Root = Character and Character:FindFirstChild("HumanoidRootPart")
                if not Root then
                    return {}
                end

                -- Keep the Auto Farm quest mob filter active while Auto Farm is enabled,
                -- even during travel / quest waits when the attack toggle is temporarily off.
                local NameFilter = State.AutoFarmTargetName

                -- Bring state never filters hit submission. Ghost/local-predicted, moving,
                -- pending, and server-rejected NPCs are all attempted normally; the server
                -- decides which registered hits it accepts.
                local Targets = EnemyUtils.GetTargets(
                    Root.Position,
                    Config.AttackRange,
                    nil,
                    NameFilter
                )

                for Index = #Targets, MAX_TARGETS_PER_HIT + 1, -1 do
                    table.remove(Targets, Index)
                end

                return Targets
            end

            local function IsFreezeEnabled()
                return Config.FreezeTargets == true
            end

            local function GetLockTargets(Targets)
                local LockTargets = {}
                local PendingTargets = State.BringPendingTargets
                local RejectedTargets = State.BringRejectedTargets
                local Now = os.clock()

                for _, Target in ipairs(Targets) do
                    local Model = Target.Model
                    local IsPending = PendingTargets and PendingTargets[Model] ~= nil
                    local RejectedUntil = RejectedTargets and RejectedTargets[Model]
                    local IsRecentlyRejected = type(RejectedUntil) == "number" and RejectedUntil > Now

                    if RejectedUntil ~= nil and not IsRecentlyRejected and RejectedTargets then
                        RejectedTargets[Model] = nil
                    end

                    if IsPending or IsRecentlyRejected then
                        -- Do not lock a target while Bring is reconciling it or just after
                        -- the server has corrected its position. It remains hittable.
                        RestoreFrozenTarget(Model)
                    else
                        LockTargets[#LockTargets + 1] = Target
                    end
                end

                return LockTargets
            end

            local function RunAttackCycle()
                local Targets = GetTargets()

                if IsFreezeEnabled() then
                    ApplyFreeze(GetLockTargets(Targets))
                else
                    RestoreAllFrozen()
                end

                if not Config.Enabled then
                    State.TargetCount = 0
                    return
                end

                local HitTargets = {}
                for _, Target in ipairs(Targets) do
                    if Target.Model.Parent
                        and Target.Humanoid.Parent
                        and Target.Humanoid.Health > 0
                        and Target.HitPart.Parent then
                        HitTargets[#HitTargets + 1] = { Target.Model, Target.HitPart }
                    end
                end

                State.TargetCount = #HitTargets
                if #HitTargets == 0 then
                    return
                end

                RegisterAttack:FireServer(0.1)
                RegisterHit:FireServer(HitTargets[1][2], HitTargets)
            end

            task.spawn(function()
                while State.Generation == Generation do
                    local AttackEnabled = Config.Enabled == true
                    local FreezeEnabled = IsFreezeEnabled()

                    if not AttackEnabled and not FreezeEnabled then
                        State.TargetCount = 0
                        RestoreAllFrozen()
                        task.wait(0.15)
                        continue
                    end

                    local CycleDelay = AttackEnabled and Config.AttackSpeed or 0.10
                    task.wait(math.max(CycleDelay, 0.08))

                    if State.Generation ~= Generation then
                        break
                    end

                    if not Config.Enabled and not IsFreezeEnabled() then
                        State.TargetCount = 0
                        RestoreAllFrozen()
                        continue
                    end

                    local Success, ErrorMessage = pcall(RunAttackCycle)
                    if Success then
                        State.LastError = nil
                    else
                        State.LastError = tostring(ErrorMessage)
                    end
                end

                RestoreAllFrozen()
            end)
        end
    end
    Modules["FastAttack"] = chunk()
end

-- ===== AutoStat.lua =====
do
    local function chunk()
        return function(Context)
            local Config = Context.Config
            local State = Context.State
            local Generation = Context.Generation
            local LocalPlayer = Context.LocalPlayer
            local CommF = Context.CommF
            local StatOptions = Context.StatOptions
            local StatLabels = Context.StatLabels
            local SaveSettings = Context.SaveSettings

            local UI = Context.UI
            local Create = UI.Create
            local AddCorner = UI.AddCorner
            local AddStroke = UI.AddStroke
            local Colors = UI.Colors
            local Page = UI.MiscPage

            local AutoStatCard = Create("Frame", {
                Position = UDim2.fromOffset(12, 12),
                Size = UDim2.new(1, -24, 0, 58),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
            }, Page)
            AddCorner(AutoStatCard, 6)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 7),
                Size = UDim2.new(1, -100, 0, 22),
                BackgroundTransparency = 1,
                Text = "Auto Stat",
                TextColor3 = Colors.Text,
                TextSize = 13,
                Font = Enum.Font.GothamSemibold,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, AutoStatCard)

            local AutoStatInfoLabel = Create("TextLabel", {
                Position = UDim2.fromOffset(12, 29),
                Size = UDim2.new(1, -100, 0, 18),
                BackgroundTransparency = 1,
                Text = "WAITING...",
                TextColor3 = Colors.Muted,
                TextSize = 10,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, AutoStatCard)

            local AutoStatToggleButton = Create("TextButton", {
                Position = UDim2.new(1, -72, 0.5, -14),
                Size = UDim2.fromOffset(60, 28),
                BackgroundColor3 = Colors.PanelHover,
                BorderSizePixel = 0,
                Text = "OFF",
                TextColor3 = Colors.Muted,
                TextSize = 11,
                Font = Enum.Font.GothamSemibold,
                AutoButtonColor = true,
            }, AutoStatCard)
            AddCorner(AutoStatToggleButton, 5)

            local AmountCard = Create("Frame", {
                Position = UDim2.fromOffset(12, 82),
                Size = UDim2.new(1, -24, 0, 58),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
            }, Page)
            AddCorner(AmountCard, 6)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 0),
                Size = UDim2.new(1, -100, 1, 0),
                BackgroundTransparency = 1,
                Text = "POINTS / BATCH",
                TextColor3 = Colors.Text,
                TextSize = 11,
                Font = Enum.Font.GothamMedium,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, AmountCard)

            local AmountInput = Create("TextBox", {
                Position = UDim2.new(1, -78, 0.5, -16),
                Size = UDim2.fromOffset(64, 32),
                BackgroundColor3 = Colors.Background,
                BorderSizePixel = 0,
                Text = tostring(Config.AutoStatAmount),
                PlaceholderText = "1",
                ClearTextOnFocus = false,
                TextColor3 = Colors.Text,
                PlaceholderColor3 = Colors.Muted,
                TextSize = 12,
                Font = Enum.Font.GothamSemibold,
            }, AmountCard)
            AddCorner(AmountInput, 5)
            AddStroke(AmountInput, Colors.Border, 0.2)

            AmountInput.FocusLost:Connect(function()
                local Value = tonumber(AmountInput.Text)
                if not Value then
                    AmountInput.Text = tostring(Config.AutoStatAmount)
                    return
                end

                local PreviousValue = Config.AutoStatAmount
                Config.AutoStatAmount = math.clamp(math.floor(Value), 1, 1000)
                AmountInput.Text = tostring(Config.AutoStatAmount)

                if Config.AutoStatAmount ~= PreviousValue and type(SaveSettings) == "function" then
                    SaveSettings()
                end
            end)

            local PriorityButtons = {}
            local DropdownPopup = nil
            local OpenMenuIndex = nil
            local OpenPriorityMenu

            local function RefreshPriorityLabels()
                for Index, Button in ipairs(PriorityButtons) do
                    local Value = Config.AutoStatPriority[Index]
                    Button.Text = Value == "None" and "None" or StatLabels[Value] or "None"
                end
            end

            local function IsPriorityUsedElsewhere(Value, CurrentIndex)
                if Value == "None" then
                    return false
                end

                for Index = 1, 3 do
                    if Index ~= CurrentIndex and Config.AutoStatPriority[Index] == Value then
                        return true
                    end
                end

                return false
            end

            for Index = 1, 3 do
                local Row = Create("Frame", {
                    Position = UDim2.fromOffset(12, 152 + (Index - 1) * 50),
                    Size = UDim2.new(1, -24, 0, 42),
                    BackgroundColor3 = Colors.Panel,
                    BorderSizePixel = 0,
                }, Page)
                AddCorner(Row, 6)

                Create("TextLabel", {
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(1, -170, 1, 0),
                    BackgroundTransparency = 1,
                    Text = "PRIORITY " .. tostring(Index),
                    TextColor3 = Colors.Text,
                    TextSize = 11,
                    Font = Enum.Font.GothamMedium,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, Row)

                local PriorityButton = Create("TextButton", {
                    Position = UDim2.new(1, -174, 0.5, -14),
                    Size = UDim2.fromOffset(162, 28),
                    BackgroundColor3 = Colors.PanelHover,
                    BorderSizePixel = 0,
                    Text = "",
                    TextColor3 = Colors.Text,
                    TextSize = 11,
                    Font = Enum.Font.GothamSemibold,
                    AutoButtonColor = true,
                }, Row)
                AddCorner(PriorityButton, 5)

                PriorityButtons[Index] = PriorityButton
                PriorityButton.MouseButton1Click:Connect(function()
                    if OpenPriorityMenu then
                        OpenPriorityMenu(Index)
                    end
                end)
            end

            RefreshPriorityLabels()

            OpenPriorityMenu = function(Index)
                if DropdownPopup then
                    DropdownPopup:Destroy()
                    DropdownPopup = nil
                    if OpenMenuIndex == Index then
                        OpenMenuIndex = nil
                        return
                    end
                end

                OpenMenuIndex = Index

                local RowY = 152 + (Index - 1) * 50
                local PopupY = RowY + 46
                local PopupHeight = 100
                if PopupY + PopupHeight > 312 then
                    PopupY = math.max(4, RowY - PopupHeight - 4)
                end

                DropdownPopup = Create("Frame", {
                    Position = UDim2.fromOffset(120, PopupY),
                    Size = UDim2.fromOffset(196, PopupHeight),
                    BackgroundColor3 = Colors.Background,
                    BorderSizePixel = 0,
                    ZIndex = 20,
                }, Page)
                AddCorner(DropdownPopup, 6)
                AddStroke(DropdownPopup, Colors.Border, 0)

                for OptionIndex, Option in ipairs(StatOptions) do
                    local OptionValue = Option.Value
                    local Column = (OptionIndex - 1) % 2
                    local RowIndex = math.floor((OptionIndex - 1) / 2)
                    local IsUsed = IsPriorityUsedElsewhere(OptionValue, Index)

                    local OptionButton = Create("TextButton", {
                        Position = UDim2.fromOffset(5 + Column * 96, 5 + RowIndex * 30),
                        Size = UDim2.fromOffset(91, 26),
                        BackgroundColor3 = IsUsed and Colors.Panel or Colors.PanelHover,
                        BorderSizePixel = 0,
                        Text = Option.Label,
                        TextColor3 = IsUsed and Colors.Muted or Colors.Text,
                        TextSize = 10,
                        Font = Enum.Font.GothamMedium,
                        AutoButtonColor = not IsUsed,
                        Active = not IsUsed,
                        Selectable = not IsUsed,
                        ZIndex = 21,
                    }, DropdownPopup)
                    AddCorner(OptionButton, 4)

                    OptionButton.MouseButton1Click:Connect(function()
                        if IsUsed then
                            return
                        end

                        Config.AutoStatPriority[Index] = OptionValue
                        RefreshPriorityLabels()

                        if type(SaveSettings) == "function" then
                            SaveSettings()
                        end

                        if DropdownPopup then
                            DropdownPopup:Destroy()
                            DropdownPopup = nil
                        end
                        OpenMenuIndex = nil
                    end)
                end
            end

            local function RefreshAutoStatToggle()
                if Config.AutoStatEnabled then
                    AutoStatToggleButton.Text = "ON"
                    AutoStatToggleButton.TextColor3 = Colors.Text
                    AutoStatToggleButton.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
                else
                    AutoStatToggleButton.Text = "OFF"
                    AutoStatToggleButton.TextColor3 = Colors.Muted
                    AutoStatToggleButton.BackgroundColor3 = Colors.PanelHover
                end
            end

            AutoStatToggleButton.MouseButton1Click:Connect(function()
                Config.AutoStatEnabled = not Config.AutoStatEnabled
                RefreshAutoStatToggle()
                AutoStatInfoLabel.Text = Config.AutoStatEnabled and "WAITING..." or "OFF"
            end)

            RefreshAutoStatToggle()

            local function GetAvailableStatPoints()
                local Data = LocalPlayer:FindFirstChild("Data")
                local Points = Data and Data:FindFirstChild("Points")
                if not Points or not (Points:IsA("IntValue") or Points:IsA("NumberValue")) then
                    return nil
                end

                local Value = tonumber(Points.Value)
                if not Value then
                    return nil
                end

                return math.max(0, math.floor(Value))
            end

            local function TryAddStat(Stat, BatchAmount)
                local function SendAmount(Amount)
                    local Before = GetAvailableStatPoints()
                    if Before == nil or Before <= 0 then
                        return false, nil, 0
                    end

                    local RequestAmount = math.min(Amount, Before)
                    local Success, ErrorMessage = pcall(function()
                        Context.CommF:InvokeServer("AddPoint", Stat, RequestAmount)
                    end)

                    if not Success then
                        return false, ErrorMessage, 0
                    end

                    task.wait(0.35)

                    local After = GetAvailableStatPoints()
                    if After ~= nil and After < Before then
                        return true, nil, Before - After
                    end

                    return false, nil, 0
                end

                local Available = GetAvailableStatPoints()
                if Available == nil or Available <= 0 then
                    return false, nil, 0
                end

                local Progress, ErrorMessage, Added = SendAmount(math.min(BatchAmount, Available))
                if Progress or ErrorMessage or BatchAmount <= 1 then
                    return Progress, ErrorMessage, Added
                end

                local Remaining = GetAvailableStatPoints()
                if Remaining == nil or Remaining <= 0 then
                    return false, nil, 0
                end

                return SendAmount(1)
            end

            task.spawn(function()
                while State.Generation == Generation and UI.ScreenGui.Parent do
                    if not Config.AutoStatEnabled then
                        local Available = GetAvailableStatPoints()
                        AutoStatInfoLabel.Text = Available == nil
                            and "WAITING..."
                            or string.format("%d POINTS", Available)
                        task.wait(0.5)
                        continue
                    end

                    local Available = GetAvailableStatPoints()
                    if Available == nil then
                        AutoStatInfoLabel.Text = "WAITING..."
                        task.wait(0.5)
                        continue
                    end

                    if Available <= 0 then
                        AutoStatInfoLabel.Text = "NO POINTS"
                        task.wait(1)
                        continue
                    end

                    local MadeProgress = false
                    local HadError = nil
                    local BatchAmount = math.clamp(math.floor(tonumber(Config.AutoStatAmount) or 1), 1, 1000)

                    for Index = 1, 3 do
                        if not Config.AutoStatEnabled then
                            break
                        end

                        local Stat = Config.AutoStatPriority[Index]
                        if Stat and Stat ~= "None" then
                            local Progress, ErrorMessage, Added = TryAddStat(Stat, BatchAmount)
                            if ErrorMessage then
                                HadError = ErrorMessage
                                break
                            end

                            if Progress then
                                MadeProgress = true
                                AutoStatInfoLabel.Text = string.format(
                                    "%s +%d",
                                    StatLabels[Stat] or Stat,
                                    Added
                                )
                                break
                            end
                        end

                        local Remaining = GetAvailableStatPoints()
                        if Remaining == nil or Remaining <= 0 then
                            break
                        end
                    end

                    if HadError then
                        AutoStatInfoLabel.Text = "FAILED"
                        warn(Context.Brand.Tag .. " AddPoint failed: " .. tostring(HadError))
                        task.wait(1)
                    elseif not MadeProgress then
                        local Remaining = GetAvailableStatPoints()
                        AutoStatInfoLabel.Text = Remaining == nil and "WAITING..." or "NO CHANGE"
                        task.wait(1)
                    else
                        task.wait(0.05)
                    end
                end
            end)
        end
    end
    Modules["AutoStat"] = chunk()
end

-- ===== Misc.lua =====
do
    local function chunk()
        -- Blox Fruits | Miscellaneous features

        return function(Context)
            local Players = game:GetService("Players")
            local RunService = game:GetService("RunService")

            local LocalPlayer = Context.LocalPlayer or Players.LocalPlayer
            local Workspace = Context.Workspace or workspace
            local Config = Context.Config
            local State = Context.State
            local Generation = Context.Generation
            local SaveSettings = Context.SaveSettings
            local UI = Context.UI

            local Create = UI.Create
            local AddCorner = UI.AddCorner
            local Colors = UI.Colors
            local Page = UI.MiscPage

            local function CreateToggleCard(Y, Title, Description, InitialValue)
                local Card = Create("Frame", {
                    Position = UDim2.fromOffset(12, Y),
                    Size = UDim2.new(1, -24, 0, 62),
                    BackgroundColor3 = Colors.Panel,
                    BorderSizePixel = 0,
                }, Page)
                AddCorner(Card, 6)

                Create("TextLabel", {
                    Position = UDim2.fromOffset(12, 7),
                    Size = UDim2.new(1, -100, 0, 20),
                    BackgroundTransparency = 1,
                    Text = Title,
                    TextColor3 = Colors.Text,
                    TextSize = 12,
                    Font = Enum.Font.GothamSemibold,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, Card)

                Create("TextLabel", {
                    Position = UDim2.fromOffset(12, 31),
                    Size = UDim2.new(1, -100, 0, 17),
                    BackgroundTransparency = 1,
                    Text = Description,
                    TextColor3 = Colors.Muted,
                    TextSize = 9,
                    Font = Enum.Font.Gotham,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                }, Card)

                local ToggleButton = Create("TextButton", {
                    Position = UDim2.new(1, -72, 0.5, -14),
                    Size = UDim2.fromOffset(60, 28),
                    BackgroundColor3 = Colors.PanelHover,
                    BorderSizePixel = 0,
                    Text = InitialValue and "ON" or "OFF",
                    TextColor3 = InitialValue and Colors.Text or Colors.Muted,
                    TextSize = 11,
                    Font = Enum.Font.GothamSemibold,
                    AutoButtonColor = true,
                }, Card)
                AddCorner(ToggleButton, 5)

                return ToggleButton
            end

            local function RefreshToggle(Button, Enabled)
                Button.Text = Enabled and "ON" or "OFF"
                Button.TextColor3 = Enabled and Colors.Text or Colors.Muted
                Button.BackgroundColor3 = Enabled
                    and Color3.fromRGB(70, 73, 80)
                    or Colors.PanelHover
            end

            local HakiButton = CreateToggleCard(
                312,
                "Auto Armament Haki",
                "Keep Buso active automatically",
                Config.AutoHakiEnabled == true
            )

            local WaterButton = CreateToggleCard(
                384,
                "Walk on Water",
                "Invisible platform follows you over water",
                Config.WalkOnWaterEnabled == true
            )

            local PLATFORM_NAME = "BF_WaterWalkPlatform"
            local Platform = nil
            local PlatformY = nil
            local PlatformCharacter = nil
            local LastUpdate = 0

            local ExistingPlatform = Workspace:FindFirstChild(PLATFORM_NAME)
            if ExistingPlatform then
                pcall(function()
                    ExistingPlatform:Destroy()
                end)
            end

            local function DestroyPlatform()
                if Platform then
                    pcall(function()
                        Platform:Destroy()
                    end)
                end
                Platform = nil
                PlatformY = nil
                PlatformCharacter = nil
            end

            local function GetSurfaceBelow(Character, Root)
                local Params = RaycastParams.new()
                Params.FilterType = Enum.RaycastFilterType.Exclude
                Params.IgnoreWater = false

                local Exclusions = { Character }
                if Platform then
                    Exclusions[#Exclusions + 1] = Platform
                end
                Params.FilterDescendantsInstances = Exclusions

                local Success, Result = pcall(function()
                    return Workspace:Raycast(
                        Root.Position + Vector3.new(0, 6, 0),
                        Vector3.new(0, -48, 0),
                        Params
                    )
                end)

                return Success and Result or nil
            end

            local function CreatePlatform(Character, Root, Surface)
                local BaseY = Surface and Surface.Material == Enum.Material.Water
                    and Surface.Position.Y
                    or Root.Position.Y - 3
                PlatformY = BaseY - 1.5

                Platform = Instance.new("Part")
                Platform.Name = PLATFORM_NAME
                Platform.Size = Vector3.new(30, 1, 30)
                Platform.Anchored = true
                Platform.CanCollide = true
                Platform.CanTouch = false
                Platform.CanQuery = false
                Platform.CastShadow = false
                Platform.Transparency = 1
                Platform.Material = Enum.Material.SmoothPlastic
                Platform.Position = Vector3.new(Root.Position.X, PlatformY, Root.Position.Z)
                Platform.Parent = Workspace
                PlatformCharacter = Character

                if Root.Position.Y < PlatformY + 2.3 then
                    Root.CFrame = Root.CFrame + Vector3.new(0, PlatformY + 3 - Root.Position.Y, 0)
                    local Velocity = Root.AssemblyLinearVelocity
                    Root.AssemblyLinearVelocity = Vector3.new(Velocity.X, math.max(Velocity.Y, 0), Velocity.Z)
                end
            end

            local function HoldAbovePlatform(Root)
                if Root.Position.Y < PlatformY + 2.3 then
                    Root.CFrame = Root.CFrame + Vector3.new(0, PlatformY + 3 - Root.Position.Y, 0)
                    local Velocity = Root.AssemblyLinearVelocity
                    Root.AssemblyLinearVelocity = Vector3.new(Velocity.X, math.max(Velocity.Y, 0), Velocity.Z)
                end
            end

            local WaterConnection
            WaterConnection = RunService.Heartbeat:Connect(function(DeltaTime)
                if State.Generation ~= Generation or not UI.ScreenGui.Parent then
                    DestroyPlatform()
                    if WaterConnection then
                        WaterConnection:Disconnect()
                    end
                    return
                end

                LastUpdate = LastUpdate + DeltaTime
                if LastUpdate < 0.15 then
                    return
                end
                LastUpdate = 0

                if not Config.WalkOnWaterEnabled or Config.AutoFarmEnabled then
                    DestroyPlatform()
                    return
                end

                local Character = LocalPlayer.Character
                local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
                local Root = Character and Character:FindFirstChild("HumanoidRootPart")

                if not Character or not Humanoid or not Root then
                    DestroyPlatform()
                    return
                end

                if PlatformCharacter ~= Character then
                    DestroyPlatform()
                end

                local IsSwimming = Humanoid:GetState() == Enum.HumanoidStateType.Swimming
                local Surface = GetSurfaceBelow(Character, Root)

                if not Platform and IsSwimming then
                    CreatePlatform(Character, Root, Surface)
                end

                if Platform then
                    local IsWaterBelow = Surface and Surface.Material == Enum.Material.Water
                    if IsSwimming or IsWaterBelow or Surface == nil then
                        Platform.Position = Vector3.new(Root.Position.X, PlatformY, Root.Position.Z)
                        HoldAbovePlatform(Root)
                    else
                        DestroyPlatform()
                    end
                end
            end)

            local function ToggleAutoHaki()
                Config.AutoHakiEnabled = not Config.AutoHakiEnabled
                RefreshToggle(HakiButton, Config.AutoHakiEnabled)
                if type(SaveSettings) == "function" then
                    SaveSettings()
                end
            end

            local function ToggleWalkOnWater()
                Config.WalkOnWaterEnabled = not Config.WalkOnWaterEnabled
                RefreshToggle(WaterButton, Config.WalkOnWaterEnabled)
                if not Config.WalkOnWaterEnabled then
                    DestroyPlatform()
                end
                if type(SaveSettings) == "function" then
                    SaveSettings()
                end
            end

            local HakiConnection = HakiButton.MouseButton1Click:Connect(ToggleAutoHaki)
            local WaterToggleConnection = WaterButton.MouseButton1Click:Connect(ToggleWalkOnWater)

            if type(Context.KeepUIConnection) == "function" then
                Context.KeepUIConnection(WaterConnection)
                Context.KeepUIConnection(HakiConnection)
                Context.KeepUIConnection(WaterToggleConnection)
            end
        end
    end
    Modules["Misc"] = chunk()
end

-- ===== Settings.lua =====
do
    local function chunk()
        -- Blox Fruits | Farm Settings

        return function(Context)
            local Config = Context.Config
            local SaveSettings = Context.SaveSettings

            local UI = Context.UI
            local Create = UI.Create
            local AddCorner = UI.AddCorner
            local AddStroke = UI.AddStroke
            local Colors = UI.Colors
            local Page = UI.SettingsPage

            local WeaponOptions = {
                { Label = "Melee", Value = "Melee" },
                { Label = "Sword", Value = "Sword" },
                { Label = "Gun", Value = "Gun" },
                { Label = "Blox Fruit", Value = "Blox Fruit" },
            }

            local WeaponCard = Create("Frame", {
                Position = UDim2.fromOffset(12, 12),
                Size = UDim2.new(1, -24, 0, 62),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
            }, Page)
            AddCorner(WeaponCard, 6)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 7),
                Size = UDim2.new(1, -174, 0, 20),
                BackgroundTransparency = 1,
                Text = "Farm weapon",
                TextColor3 = Colors.Text,
                TextSize = 12,
                Font = Enum.Font.GothamSemibold,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, WeaponCard)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 31),
                Size = UDim2.new(1, -174, 0, 17),
                BackgroundTransparency = 1,
                Text = "Tool category to equip",
                TextColor3 = Colors.Muted,
                TextSize = 9,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, WeaponCard)

            local WeaponButton = Create("TextButton", {
                Position = UDim2.new(1, -154, 0.5, -15),
                Size = UDim2.fromOffset(142, 30),
                BackgroundColor3 = Colors.PanelHover,
                BorderSizePixel = 0,
                Text = Config.FarmWeapon or "Melee",
                TextColor3 = Colors.Text,
                TextSize = 10,
                Font = Enum.Font.GothamSemibold,
                AutoButtonColor = true,
            }, WeaponCard)
            AddCorner(WeaponButton, 5)
            AddStroke(WeaponButton, Colors.Border, 0.2)

            local DropdownPopup = nil

            local function CloseDropdown()
                if DropdownPopup then
                    DropdownPopup:Destroy()
                    DropdownPopup = nil
                end
            end

            local function OpenDropdown()
                if DropdownPopup then
                    CloseDropdown()
                    return
                end

                DropdownPopup = Create("Frame", {
                    Position = UDim2.new(1, -154, 0, 66),
                    Size = UDim2.fromOffset(142, #WeaponOptions * 30 + 8),
                    BackgroundColor3 = Colors.Background,
                    BorderSizePixel = 0,
                    ZIndex = 20,
                }, Page)
                AddCorner(DropdownPopup, 6)
                AddStroke(DropdownPopup, Colors.Border, 0)

                for Index, Option in ipairs(WeaponOptions) do
                    local IsSelected = Config.FarmWeapon == Option.Value
                    local OptionButton = Create("TextButton", {
                        Position = UDim2.fromOffset(4, 4 + (Index - 1) * 30),
                        Size = UDim2.new(1, -8, 0, 26),
                        BackgroundColor3 = IsSelected and Colors.PanelHover or Colors.Panel,
                        BorderSizePixel = 0,
                        Text = Option.Label,
                        TextColor3 = Colors.Text,
                        TextSize = 10,
                        Font = Enum.Font.GothamMedium,
                        AutoButtonColor = true,
                        ZIndex = 21,
                    }, DropdownPopup)
                    AddCorner(OptionButton, 4)

                    OptionButton.MouseButton1Click:Connect(function()
                        Config.FarmWeapon = Option.Value
                        WeaponButton.Text = Option.Label

                        if type(SaveSettings) == "function" then
                            SaveSettings()
                        end

                        CloseDropdown()
                    end)
                end
            end

            WeaponButton.MouseButton1Click:Connect(OpenDropdown)

            local DistanceCard = Create("Frame", {
                Position = UDim2.fromOffset(12, 84),
                Size = UDim2.new(1, -24, 0, 62),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
            }, Page)
            AddCorner(DistanceCard, 6)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 7),
                Size = UDim2.new(1, -100, 0, 20),
                BackgroundTransparency = 1,
                Text = "Bring distance",
                TextColor3 = Colors.Text,
                TextSize = 12,
                Font = Enum.Font.GothamSemibold,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, DistanceCard)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 31),
                Size = UDim2.new(1, -100, 0, 17),
                BackgroundTransparency = 1,
                Text = "Each NPC's spawn sphere radius",
                TextColor3 = Colors.Muted,
                TextSize = 9,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, DistanceCard)

            local DistanceInput = Create("TextBox", {
                Position = UDim2.new(1, -78, 0.5, -15),
                Size = UDim2.fromOffset(64, 30),
                BackgroundColor3 = Colors.Background,
                BorderSizePixel = 0,
                Text = tostring(Config.FarmBringDistance or 200),
                PlaceholderText = "200",
                ClearTextOnFocus = false,
                TextColor3 = Colors.Text,
                PlaceholderColor3 = Colors.Muted,
                TextSize = 11,
                Font = Enum.Font.GothamSemibold,
            }, DistanceCard)
            AddCorner(DistanceInput, 5)
            AddStroke(DistanceInput, Colors.Border, 0.2)

            DistanceInput.FocusLost:Connect(function()
                local Value = tonumber(DistanceInput.Text)
                if not Value then
                    DistanceInput.Text = tostring(Config.FarmBringDistance or 200)
                    return
                end

                Value = math.clamp(math.floor(Value / 10 + 0.5) * 10, 30, 1000)
                Config.FarmBringDistance = Value
                DistanceInput.Text = tostring(Value)

                if type(SaveSettings) == "function" then
                    SaveSettings()
                end
            end)

        end
    end
    Modules["Settings"] = chunk()
end

-- ===== Shop.lua =====
do
    local function chunk()
        -- Blox Fruits | Shop
        -- Add future shop categories by appending another group to ShopGroups.

        return function(Context)
            local CommF = Context.CommF

            local UI = Context.UI
            local Create = UI.Create
            local AddCorner = UI.AddCorner
            local AddStroke = UI.AddStroke
            local Colors = UI.Colors
            local Page = UI.ShopPage

            local ShopGroups = {
                {
                    Name = "Haki",
                    Subtitle = "Purchase combat abilities",
                    Items = {
                        {
                            Name = "Geppo",
                            Request = function()
                                return CommF:InvokeServer("BuyHaki", "Geppo")
                            end,
                        },
                        {
                            Name = "Buso",
                            Request = function()
                                return CommF:InvokeServer("BuyHaki", "Buso")
                            end,
                        },
                        {
                            Name = "Soru",
                            Request = function()
                                return CommF:InvokeServer("BuyHaki", "Soru")
                            end,
                        },
                    },
                },
            }

            local Scroll = Create("ScrollingFrame", {
                Name = "ShopScroll",
                Position = UDim2.fromOffset(12, 12),
                Size = UDim2.new(1, -24, 1, -24),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                CanvasSize = UDim2.new(0, 0, 0, 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                ScrollingDirection = Enum.ScrollingDirection.Y,
                ScrollBarThickness = 3,
                ScrollBarImageColor3 = Colors.Muted,
                Active = true,
            }, Page)

            Create("UIPadding", {
                PaddingRight = UDim.new(0, 6),
                PaddingBottom = UDim.new(0, 6),
            }, Scroll)

            Create("UIListLayout", {
                Padding = UDim.new(0, 8),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }, Scroll)

            local HEADER_HEIGHT = 44
            local ROW_HEIGHT = 34
            local ROW_BUTTON_HEIGHT = 30

            local function CreateShopGroup(GroupData, GroupIndex)
                local Items = GroupData.Items or {}
                local ItemsHeight = 8 + (#Items * ROW_HEIGHT)

                local Card = Create("Frame", {
                    Name = GroupData.Name .. "Group",
                    Size = UDim2.new(1, -6, 0, HEADER_HEIGHT),
                    BackgroundColor3 = Colors.Panel,
                    BorderSizePixel = 0,
                    ClipsDescendants = true,
                    LayoutOrder = GroupIndex,
                }, Scroll)
                AddCorner(Card, 6)
                AddStroke(Card, Colors.Border, 0.35)

                local Header = Create("TextButton", {
                    Name = "Header",
                    Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    Text = "",
                    AutoButtonColor = false,
                }, Card)

                Create("TextLabel", {
                    Position = UDim2.fromOffset(12, 5),
                    Size = UDim2.new(1, -58, 0, 18),
                    BackgroundTransparency = 1,
                    Text = GroupData.Name,
                    TextColor3 = Colors.Text,
                    TextSize = 12,
                    Font = Enum.Font.GothamSemibold,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, Header)

                Create("TextLabel", {
                    Position = UDim2.fromOffset(12, 23),
                    Size = UDim2.new(1, -58, 0, 14),
                    BackgroundTransparency = 1,
                    Text = GroupData.Subtitle or (tostring(#Items) .. " items"),
                    TextColor3 = Colors.Muted,
                    TextSize = 9,
                    Font = Enum.Font.Gotham,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, Header)

                local Indicator = Create("TextLabel", {
                    Position = UDim2.new(1, -38, 0, 0),
                    Size = UDim2.fromOffset(26, HEADER_HEIGHT),
                    BackgroundTransparency = 1,
                    Text = "+",
                    TextColor3 = Colors.Muted,
                    TextSize = 16,
                    Font = Enum.Font.GothamMedium,
                }, Header)

                local ItemsFrame = Create("Frame", {
                    Name = "Items",
                    Position = UDim2.fromOffset(0, HEADER_HEIGHT),
                    Size = UDim2.new(1, 0, 0, ItemsHeight),
                    BackgroundTransparency = 1,
                    Visible = false,
                }, Card)

                local Expanded = false
                local function SetExpanded(Value)
                    Expanded = Value == true
                    ItemsFrame.Visible = Expanded
                    Indicator.Text = Expanded and "−" or "+"
                    Card.Size = UDim2.new(
                        1,
                        -6,
                        0,
                        HEADER_HEIGHT + (Expanded and ItemsHeight or 0)
                    )
                end

                Header.MouseButton1Click:Connect(function()
                    SetExpanded(not Expanded)
                end)

                for ItemIndex, Item in ipairs(Items) do
                    local DefaultText = "Buy " .. Item.Name
                    local OptionButton = Create("TextButton", {
                        Name = "Buy" .. Item.Name,
                        Position = UDim2.fromOffset(8, 4 + ((ItemIndex - 1) * ROW_HEIGHT)),
                        Size = UDim2.new(1, -16, 0, ROW_BUTTON_HEIGHT),
                        BackgroundColor3 = Colors.PanelHover,
                        BorderSizePixel = 0,
                        Text = DefaultText,
                        TextColor3 = Colors.Text,
                        TextSize = 10,
                        Font = Enum.Font.GothamSemibold,
                        AutoButtonColor = true,
                    }, ItemsFrame)
                    AddCorner(OptionButton, 5)
                    AddStroke(OptionButton, Colors.Border, 0.4)

                    local Requesting = false
                    OptionButton.MouseButton1Click:Connect(function()
                        if Requesting then
                            return
                        end

                        Requesting = true
                        OptionButton.Text = "Sending..."
                        OptionButton.AutoButtonColor = false

                        task.spawn(function()
                            local Success, RequestError = pcall(Item.Request)
                            if Success then
                                -- This confirms the remote call returned without a local error,
                                -- not that the game server accepted or completed the purchase.
                                OptionButton.Text = "Sent"
                            else
                                OptionButton.Text = "Failed - retry"
                                warn(
                                    Context.Brand.Tag .. " Shop request failed for "
                                        .. Item.Name
                                        .. ": "
                                        .. tostring(RequestError)
                                )
                            end

                            task.wait(1.2)
                            if OptionButton.Parent then
                                OptionButton.Text = DefaultText
                                OptionButton.AutoButtonColor = true
                            end
                            Requesting = false
                        end)
                    end)
                end
            end

            for Index, GroupData in ipairs(ShopGroups) do
                CreateShopGroup(GroupData, Index)
            end
        end
    end
    Modules["Shop"] = chunk()
end

-- ===== Fruit.lua =====
do
    local function chunk()
        -- Blox Fruits | Zioles Random Fruit Gacha
        -- Uses the observed RF/GachaNetworkRF payloads and respects the normal 2-hour roll interval.

        return function(Context)
            local LocalPlayer = Context.LocalPlayer
            local ReplicatedStorage = Context.ReplicatedStorage or game:GetService("ReplicatedStorage")
            local State = Context.State
            local Generation = Context.Generation

            local UI = Context.UI
            local Create = UI.Create
            local AddCorner = UI.AddCorner
            local AddStroke = UI.AddStroke
            local Colors = UI.Colors
            local Page = UI.FruitPage

            local GACHA_COOLDOWN = 2 * 60 * 60
            local RETRY_COOLDOWN = 60
            local AutoRandomEnabled = false
            local WorkerToken = 0
            local NextRollAt = 0
            local IsRequesting = false

            local Card = Create("Frame", {
                Name = "ZiolesGachaCard",
                Position = UDim2.fromOffset(12, 12),
                Size = UDim2.new(1, -24, 0, 164),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
            }, Page)
            AddCorner(Card, 6)
            AddStroke(Card, Colors.Border, 0.35)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 9),
                Size = UDim2.new(1, -24, 0, 20),
                BackgroundTransparency = 1,
                Text = "Zioles Random Fruit",
                TextColor3 = Colors.Text,
                TextSize = 12,
                Font = Enum.Font.GothamSemibold,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, Card)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 31),
                Size = UDim2.new(1, -24, 0, 18),
                BackgroundTransparency = 1,
                Text = "Level 50+  |  Costs Beli  |  2-hour server cooldown",
                TextColor3 = Colors.Muted,
                TextSize = 9,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, Card)

            local RollButton = Create("TextButton", {
                Name = "RollOnce",
                Position = UDim2.fromOffset(12, 61),
                Size = UDim2.fromOffset(132, 32),
                BackgroundColor3 = Colors.PanelHover,
                BorderSizePixel = 0,
                Text = "Random once",
                TextColor3 = Colors.Text,
                TextSize = 10,
                Font = Enum.Font.GothamSemibold,
                AutoButtonColor = true,
            }, Card)
            AddCorner(RollButton, 5)
            AddStroke(RollButton, Colors.Border, 0.3)

            local AutoButton = Create("TextButton", {
                Name = "AutoRandomFruit",
                Position = UDim2.new(1, -142, 0, 61),
                Size = UDim2.fromOffset(130, 32),
                BackgroundColor3 = Colors.PanelHover,
                BorderSizePixel = 0,
                Text = "Auto: OFF",
                TextColor3 = Colors.Muted,
                TextSize = 10,
                Font = Enum.Font.GothamSemibold,
                AutoButtonColor = true,
            }, Card)
            AddCorner(AutoButton, 5)
            AddStroke(AutoButton, Colors.Border, 0.3)

            local StatusLabel = Create("TextLabel", {
                Name = "GachaStatus",
                Position = UDim2.fromOffset(12, 104),
                Size = UDim2.new(1, -24, 0, 48),
                BackgroundTransparency = 1,
                Text = "Ready. Auto Random is OFF.",
                TextColor3 = Colors.Muted,
                TextSize = 9,
                Font = Enum.Font.Gotham,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top,
            }, Card)

            local function SetStatus(Message)
                if StatusLabel and StatusLabel.Parent then
                    StatusLabel.Text = tostring(Message)
                end
            end

            local function RefreshAutoButton()
                local Enabled = AutoRandomEnabled
                AutoButton.Text = Enabled and "Auto: ON" or "Auto: OFF"
                AutoButton.TextColor3 = Enabled and Colors.Text or Colors.Muted
                AutoButton.BackgroundColor3 = Enabled
                    and Color3.fromRGB(70, 73, 80)
                    or Colors.PanelHover
            end

            local function FormatRemaining(Seconds)
                Seconds = math.max(0, math.floor(Seconds))
                local Hours = math.floor(Seconds / 3600)
                local Minutes = math.floor((Seconds % 3600) / 60)
                local Remainder = Seconds % 60
                return string.format("%02d:%02d:%02d", Hours, Minutes, Remainder)
            end

            local function SummarizeResult(Value)
                if Value == nil then return "nil" end
                if type(Value) == "string" or type(Value) == "number" or type(Value) == "boolean" then
                    return tostring(Value)
                end
                if type(Value) == "table" then
                    local Parts = {}
                    for Key, Item in pairs(Value) do
                        if type(Item) ~= "table" then
                            table.insert(Parts, tostring(Key) .. "=" .. tostring(Item))
                        end
                    end
                    table.sort(Parts)
                    if #Parts > 0 then return table.concat(Parts, ", ") end
                    return "table response"
                end
                return typeof(Value)
            end

            local function GetGachaRemote()
                local Modules = ReplicatedStorage:FindFirstChild("Modules")
                local Net = Modules and Modules:FindFirstChild("Net")
                local Remote = Net and Net:FindFirstChild("RF/GachaNetworkRF")
                if Remote and Remote:IsA("RemoteFunction") then return Remote end
                return nil
            end

            local function GetPlayerLevel()
                local Data = LocalPlayer:FindFirstChild("Data")
                local Level = Data and Data:FindFirstChild("Level")
                return Level and tonumber(Level.Value) or nil
            end

            local function InvokeGacha()
                local Level = GetPlayerLevel()
                if Level and Level < 50 then
                    return false, "Zioles Gacha requires level 50."
                end

                local Remote = GetGachaRemote()
                if not Remote then return false, "GachaNetworkRF is unavailable." end

                local CheckSuccess, CheckResult = pcall(function()
                    return Remote:InvokeServer({
                        BoxName = "ZiolesGacha",
                        Context = "Check",
                        SpokeNPC = "Blox Fruit Gacha",
                    })
                end)
                if not CheckSuccess then
                    return false, "Gacha check failed: " .. tostring(CheckResult)
                end

                local PurchaseSuccess, PurchaseResult = pcall(function()
                    return Remote:InvokeServer({
                        BoxName = "ZiolesGacha",
                        Context = "Purchase",
                    })
                end)
                if not PurchaseSuccess then
                    return false, "Gacha purchase request failed: " .. tostring(PurchaseResult)
                end
                return true, PurchaseResult, CheckResult
            end

            local function RequestRoll()
                if IsRequesting then
                    SetStatus("A gacha request is already running.")
                    return false
                end

                local Remaining = NextRollAt - os.time()
                if Remaining > 0 then
                    SetStatus("Next local attempt in " .. FormatRemaining(Remaining) .. ".")
                    return false
                end

                IsRequesting = true
                RollButton.Text = "Checking..."
                RollButton.AutoButtonColor = false
                SetStatus("Checking Zioles Gacha...")

                local Success, Result, CheckResult = InvokeGacha()
                IsRequesting = false
                RollButton.Text = "Random once"
                RollButton.AutoButtonColor = true

                if Success then
                    NextRollAt = os.time() + GACHA_COOLDOWN
                    local ResponseText = SummarizeResult(Result)
                    SetStatus("Purchase request returned: " .. ResponseText
                        .. ". Next local attempt in " .. FormatRemaining(GACHA_COOLDOWN)
                        .. ". Server decides whether the roll is accepted.")
                    warn(Context.Brand.Tag .. " Zioles Gacha response: " .. ResponseText
                        .. " | Check: " .. SummarizeResult(CheckResult))
                    return true
                end

                NextRollAt = os.time() + RETRY_COOLDOWN
                SetStatus(tostring(Result) .. " Retry in " .. FormatRemaining(RETRY_COOLDOWN) .. ".")
                warn(Context.Brand.Tag .. " " .. tostring(Result))
                return false
            end

            local function SetAutoRandom(Enabled)
                AutoRandomEnabled = Enabled == true
                WorkerToken = WorkerToken + 1
                local Token = WorkerToken
                RefreshAutoButton()

                if not AutoRandomEnabled then
                    SetStatus("Auto Random Fruit is OFF.")
                    return
                end

                SetStatus("Auto Random Fruit is ON. Waiting for an available roll.")
                task.spawn(function()
                    while AutoRandomEnabled
                        and WorkerToken == Token
                        and State.Generation == Generation
                        and UI.ScreenGui.Parent do
                        local Remaining = NextRollAt - os.time()
                        if Remaining <= 0 then
                            RequestRoll()
                            task.wait(1)
                        else
                            SetStatus("Auto Random Fruit ON — next attempt in " .. FormatRemaining(Remaining) .. ".")
                            task.wait(1)
                        end
                    end
                end)
            end

            local RollConnection = RollButton.MouseButton1Click:Connect(function()
                task.spawn(RequestRoll)
            end)
            local AutoConnection = AutoButton.MouseButton1Click:Connect(function()
                SetAutoRandom(not AutoRandomEnabled)
            end)

            if type(Context.KeepUIConnection) == "function" then
                Context.KeepUIConnection(RollConnection)
                Context.KeepUIConnection(AutoConnection)
            end
            RefreshAutoButton()
        end
    end
    Modules["Fruit"] = chunk()
end

-- ===== AutoFarm.lua =====
do
    local function chunk()
        -- Blox Fruits | Auto Farm Level
        -- Quest-driven farm controller. Boss tiers are intentionally skipped.

        return function(Context)
            local Config = Context.Config
            local State = Context.State
            local Generation = Context.Generation
            local LocalPlayer = Context.LocalPlayer
            local ReplicatedStorage = Context.ReplicatedStorage
            local CommF = Context.CommF

            local UI = Context.UI
            local Create = UI.Create
            local AddCorner = UI.AddCorner
            local Colors = UI.Colors
            local Page = UI.AutoFarmPage

            local Movement = Context.Movement
            local WeaponUtils = Context.WeaponUtils
            local EnemyUtils = Context.EnemyUtils
            local Bring = Context.Bring
            local QuestData = Context.QuestData
            local SeaUnlock = Context.SeaUnlock
            local SaveSettings = Context.SaveSettings
            local FARM_MOVE_SPEED = 160
            local FARM_ANCHOR_CLUSTER_RADIUS = 200

            local function GetWorldPosition(Value)
                local ValueType = typeof(Value)

                if ValueType == "Vector3" then
                    return Value
                elseif ValueType == "CFrame" then
                    return Value.Position
                elseif ValueType == "Instance" then
                    if Value:IsA("BasePart") then
                        return Value.Position
                    elseif Value:IsA("Attachment") then
                        return Value.WorldPosition
                    elseif Value:IsA("Model") then
                        local Success, Pivot = pcall(function()
                            return Value:GetPivot()
                        end)
                        return Success and Pivot.Position or nil
                    end
                end

                return nil
            end

            local ResumeAfterSea2 = State.ResumeAutoFarmAfterSea2 == true
                and Movement.GetSeaId
                and Movement.GetSeaId() == 2
            Config.AutoFarmEnabled = ResumeAfterSea2 == true
            if ResumeAfterSea2 then
                State.ResumeAutoFarmAfterSea2 = nil
            end
            State.AutoFarmAttackEnabled = false
            State.AutoFarmTargetName = nil
            State.AutoFarmLockEnabled = false

            local FarmCard = Create("Frame", {
                Position = UDim2.fromOffset(12, 12),
                Size = UDim2.new(1, -24, 0, 58),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
            }, Page)
            AddCorner(FarmCard, 6)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 7),
                Size = UDim2.new(1, -100, 0, 22),
                BackgroundTransparency = 1,
                Text = "Auto Farm Level",
                TextColor3 = Colors.Text,
                TextSize = 13,
                Font = Enum.Font.GothamSemibold,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, FarmCard)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 30),
                Size = UDim2.new(1, -100, 0, 17),
                BackgroundTransparency = 1,
                Text = "Highest available regular quest",
                TextColor3 = Colors.Muted,
                TextSize = 9,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, FarmCard)

            local FarmToggleButton = Create("TextButton", {
                Position = UDim2.new(1, -72, 0.5, -14),
                Size = UDim2.fromOffset(60, 28),
                BackgroundColor3 = Colors.PanelHover,
                BorderSizePixel = 0,
                Text = "OFF",
                TextColor3 = Colors.Muted,
                TextSize = 11,
                Font = Enum.Font.GothamSemibold,
                AutoButtonColor = true,
            }, FarmCard)
            AddCorner(FarmToggleButton, 5)

            local BringCard = Create("Frame", {
                Position = UDim2.fromOffset(12, 82),
                Size = UDim2.new(1, -24, 0, 58),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
            }, Page)
            AddCorner(BringCard, 6)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 7),
                Size = UDim2.new(1, -100, 0, 22),
                BackgroundTransparency = 1,
                Text = "Bring matching mobs",
                TextColor3 = Colors.Text,
                TextSize = 12,
                Font = Enum.Font.GothamSemibold,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, BringCard)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 30),
                Size = UDim2.new(1, -100, 0, 17),
                BackgroundTransparency = 1,
                Text = "Group matching mobs near the target",
                TextColor3 = Colors.Muted,
                TextSize = 9,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, BringCard)

            local BringToggleButton = Create("TextButton", {
                Position = UDim2.new(1, -72, 0.5, -14),
                Size = UDim2.fromOffset(60, 28),
                BackgroundColor3 = Colors.PanelHover,
                BorderSizePixel = 0,
                Text = "OFF",
                TextColor3 = Colors.Muted,
                TextSize = 11,
                Font = Enum.Font.GothamSemibold,
                AutoButtonColor = true,
            }, BringCard)
            AddCorner(BringToggleButton, 5)

            local StatusCard = Create("Frame", {
                Position = UDim2.fromOffset(12, 152),
                Size = UDim2.new(1, -24, 0, 118),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
            }, Page)
            AddCorner(StatusCard, 6)

            Create("TextLabel", {
                Position = UDim2.fromOffset(12, 8),
                Size = UDim2.new(1, -24, 0, 18),
                BackgroundTransparency = 1,
                Text = "FARM STATUS",
                TextColor3 = Colors.Muted,
                TextSize = 10,
                Font = Enum.Font.GothamSemibold,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, StatusCard)

            local StatusLabel = Create("TextLabel", {
                Position = UDim2.fromOffset(12, 30),
                Size = UDim2.new(1, -24, 0, 21),
                BackgroundTransparency = 1,
                Text = "OFF",
                TextColor3 = Colors.Text,
                TextSize = 11,
                Font = Enum.Font.GothamMedium,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, StatusCard)

            local QuestLabel = Create("TextLabel", {
                Position = UDim2.fromOffset(12, 55),
                Size = UDim2.new(1, -24, 0, 52),
                BackgroundTransparency = 1,
                Text = "Quest: -",
                TextColor3 = Colors.Muted,
                TextSize = 10,
                Font = Enum.Font.Gotham,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top,
            }, StatusCard)

            local function SetStatus(Text, IsError)
                StatusLabel.Text = tostring(Text)
                StatusLabel.TextColor3 = IsError
                    and Color3.fromRGB(225, 135, 135)
                    or Colors.Text
            end

            local function SetQuestLabel(Target)
                if not Target then
                    QuestLabel.Text = "Quest: -"
                    return
                end

                QuestLabel.Text = string.format(
                    "Lv. %d+  •  %s\n%s  /  %d",
                    Target.Min,
                    Target.Title,
                    Target.Mob,
                    Target.Count
                )
            end

            local function RefreshFarmToggle()
                FarmToggleButton.Text = Config.AutoFarmEnabled and "ON" or "OFF"
                FarmToggleButton.TextColor3 = Config.AutoFarmEnabled and Colors.Text or Colors.Muted
                FarmToggleButton.BackgroundColor3 = Config.AutoFarmEnabled
                    and Color3.fromRGB(70, 73, 80)
                    or Colors.PanelHover
            end

            local function RefreshBringToggle()
                BringToggleButton.Text = Config.AutoFarmBringEnabled and "ON" or "OFF"
                BringToggleButton.TextColor3 = Config.AutoFarmBringEnabled and Colors.Text or Colors.Muted
                BringToggleButton.BackgroundColor3 = Config.AutoFarmBringEnabled
                    and Color3.fromRGB(70, 73, 80)
                    or Colors.PanelHover
            end

            local ActiveAnchor = nil
            local ActiveHoverY = nil
            local ActiveFarmQuestKey = nil
            local PendingQuestKey = nil
            local PendingQuestAt = 0
            local NextQuestAttemptAt = 0
            local LastQuestRefreshAt = 0
            local ActiveQuestSnapshot = nil
            local SeaUnlockWasActive = false

            local function HoldCurrentHover()
                local Root = Movement.GetRoot()
                if not Root then
                    return false
                end

                ActiveHoverY = ActiveHoverY or Root.Position.Y
                return Movement.HoldPosition(Vector3.new(
                    Root.Position.X,
                    ActiveHoverY,
                    Root.Position.Z
                ))
            end

            local function SetFarmTargetName(MobName)
                if type(State.SetAutoFarmTargetName) == "function" then
                    State.SetAutoFarmTargetName(MobName)
                else
                    State.AutoFarmTargetName = type(MobName) == "string" and MobName ~= "" and MobName or nil
                end
            end

            local function SetFarmAttack(Enabled, MobName)
                if type(State.SetAutoFarmAttack) == "function" then
                    State.SetAutoFarmAttack(Enabled == true, MobName)
                else
                    State.AutoFarmAttackEnabled = Enabled == true
                    if type(MobName) == "string" and MobName ~= "" then
                        State.AutoFarmTargetName = MobName
                    end
                    State.AutoFarmLockEnabled = false
                end
            end

            local function StopFarmMotion()
                Movement.Stop()
                ActiveAnchor = nil
                ActiveHoverY = nil
                SetFarmAttack(false)
                SetFarmTargetName(nil)
            end

            FarmToggleButton.MouseButton1Click:Connect(function()
                Config.AutoFarmEnabled = not Config.AutoFarmEnabled
                RefreshFarmToggle()

                if not Config.AutoFarmEnabled then
                    StopFarmMotion()
                    PendingQuestKey = nil
                    SetStatus("OFF")
                    SetQuestLabel(nil)
                else
                    SetFarmAttack(false)
                    SetStatus("STARTING")
                end
            end)

            BringToggleButton.MouseButton1Click:Connect(function()
                Config.AutoFarmBringEnabled = not Config.AutoFarmBringEnabled
                RefreshBringToggle()

                if type(SaveSettings) == "function" then
                    SaveSettings()
                end
            end)

            RefreshFarmToggle()
            RefreshBringToggle()

            local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
            local QuestUpdate = Remotes and Remotes:FindFirstChild("QuestUpdate")
            if QuestUpdate and QuestUpdate:IsA("RemoteEvent") then
                local Connection = QuestUpdate.OnClientEvent:Connect(function(Data, Metadata)
                    ActiveQuestSnapshot = type(Data) == "table" and Data or nil

                    if type(Metadata) == "table" and Metadata.Context == "Complete" then
                        ActiveQuestSnapshot = nil
                        PendingQuestKey = nil
                        SetFarmAttack(false)
                        SetFarmTargetName(nil)
                        if Config.AutoFarmEnabled then
                            HoldCurrentHover()
                        end
                    end
                end)

                if type(Context.KeepUIConnection) == "function" then
                    Context.KeepUIConnection(Connection)
                end
            end

            local function GetLevel()
                local Data = LocalPlayer:FindFirstChild("Data")
                local Level = Data and Data:FindFirstChild("Level")
                return Level and tonumber(Level.Value) or nil
            end

            local function GetQuestFrame()
                local PlayerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
                local MainGui = PlayerGui and PlayerGui:FindFirstChild("Main")
                return MainGui and MainGui:FindFirstChild("Quest") or nil
            end

            local function ReadActiveQuest()
                local QuestFrame = GetQuestFrame()
                if QuestFrame and not QuestFrame.Visible then
                    return nil, false
                end

                local Snapshot = ActiveQuestSnapshot
                if type(Snapshot) == "table" and type(Snapshot.Info) == "table" then
                    local MobName, Count = QuestData.ParseTask(Snapshot.Info.Task)
                    if MobName then
                        local Progress = nil
                        if type(Snapshot.Progress) == "table" then
                            local Value = Snapshot.Progress[MobName]
                            Progress = Value == true and Count or tonumber(Value)
                        end

                        if Progress == nil and QuestFrame then
                            for _, Descendant in ipairs(QuestFrame:GetDescendants()) do
                                if Descendant:IsA("TextLabel")
                                    and string.find(string.lower(Descendant.Text), string.lower(MobName), 1, true) then
                                    local Current = Descendant.Text:match("%((%d+)%s*/%s*%d+%)")
                                    if Current then
                                        Progress = tonumber(Current)
                                        break
                                    end
                                end
                            end
                        end

                        local Entry = QuestData.FindEntry(Snapshot.InternalQuestName, MobName)
                        return {
                            Quest = Snapshot.InternalQuestName,
                            Mob = MobName,
                            Count = Count,
                            Progress = Progress,
                            Required = Count,
                            IsBoss = Count == 1 or (Entry and Entry.IsBoss == true) or false,
                        }, true
                    end
                end

                if QuestFrame and QuestFrame.Visible then
                    for _, Descendant in ipairs(QuestFrame:GetDescendants()) do
                        if Descendant:IsA("TextLabel") and Descendant.Text ~= "" then
                            local Text = string.lower(Descendant.Text)
                            for _, Entry in ipairs(QuestData.GetEntries()) do
                                if string.find(Text, string.lower(Entry.Mob), 1, true) then
                                    local Current, Required = Descendant.Text:match("%((%d+)%s*/%s*(%d+)%)")
                                    return {
                                        Quest = Entry.Quest,
                                        Mob = Entry.Mob,
                                        Count = Entry.Count,
                                        Progress = tonumber(Current),
                                        Required = tonumber(Required) or Entry.Count,
                                        IsBoss = Entry.IsBoss == true,
                                    }, true
                                end
                            end
                        end
                    end

                    return { Unknown = true }, true
                end

                return nil, false
            end

            local function AcceptQuest(Target)
                SetFarmAttack(false)

                local Destination = QuestData.GetQuestDestination(Target)
                local DestinationPosition = GetWorldPosition(Destination)
                if not DestinationPosition then
                    SetStatus("WAITING FOR QUEST GIVER DATA")
                    return false
                end

                local Root = Movement.GetRoot()
                if not Root then
                    SetStatus("WAITING FOR CHARACTER")
                    return false
                end

                if (Root.Position - DestinationPosition).Magnitude > 12 then
                    SetStatus("MOVING TO QUEST GIVER")
                    local Moved = Movement.MoveTo(DestinationPosition, FARM_MOVE_SPEED)
                    if not Moved and Config.AutoFarmEnabled then
                        SetStatus("QUEST GIVER MOVEMENT FAILED", true)
                        return false
                    end
                end

                if not Config.AutoFarmEnabled or State.Generation ~= Generation then
                    return false
                end

                Root = Movement.GetRoot()
                if not Root or (Root.Position - DestinationPosition).Magnitude > 24 then
                    SetStatus("QUEST GIVER OUT OF REACH", true)
                    return false
                end

                if os.clock() < NextQuestAttemptAt then
                    return false
                end
                NextQuestAttemptAt = os.clock() + 1.5

                local Success, Result = pcall(function()
                    return CommF:InvokeServer("StartQuest", Target.Quest, Target.Slot)
                end)

                if not Success then
                    SetStatus("QUEST REQUEST FAILED", true)
                    warn(Context.Brand.Tag .. " StartQuest failed: " .. tostring(Result))
                    return false
                end

                if Result == 0 or Result == true or Result == nil then
                    PendingQuestKey = Target.Quest .. ":" .. tostring(Target.Slot)
                    PendingQuestAt = os.clock()
                    SetStatus(Result == nil and "WAITING FOR QUEST UPDATE" or "QUEST ACCEPTED")
                    return true
                end

                SetStatus("QUEST REJECTED", true)
                NextQuestAttemptAt = os.clock() + 3
                return false
            end

            local function AbandonCurrentQuest()
                StopFarmMotion()
                PendingQuestKey = nil

                pcall(function()
                    CommF:InvokeServer("AbandonQuest")
                end)

                task.wait(0.3)
            end

            local function FindBestAnchor(MobName, Origin)
                -- Bring retry cooldowns are private to Bring; they never remove an NPC
                -- from the hover/anchor candidate pool.
                local Candidates = EnemyUtils.GetAlive(MobName)
                if #Candidates == 0 then
                    return nil
                end

                local Radius = FARM_ANCHOR_CLUSTER_RADIUS
                local RadiusSquared = Radius * Radius
                local Records = {}

                -- Resolve each NPC root/position once instead of repeating instance lookups in O(n²).
                for _, Model in ipairs(Candidates) do
                    local Root = EnemyUtils.GetRoot(Model)
                    if Root then
                        Records[#Records + 1] = {
                            Model = Model,
                            Position = Root.Position,
                        }
                    end
                end

                local BestModel
                local BestScore = -math.huge

                for _, Candidate in ipairs(Records) do
                    local NearbyCount = 0

                    for _, Other in ipairs(Records) do
                        local Offset = Other.Position - Candidate.Position
                        if Offset:Dot(Offset) <= RadiusSquared then
                            NearbyCount = NearbyCount + 1
                            if NearbyCount >= 10 then
                                break
                            end
                        end
                    end

                    local Distance = Origin and (Candidate.Position - Origin).Magnitude or 0
                    local Score = (NearbyCount * NearbyCount) / (Distance + 100)

                    if not BestModel or Score > BestScore then
                        BestModel = Candidate.Model
                        BestScore = Score
                    end
                end

                return BestModel
            end

            local function GetNearestSpawn(MobName, Origin)
                local SpawnCFrames = EnemyUtils.GetSpawnCFrames(MobName)
                local Best
                local BestDistance = math.huge

                for _, SpawnValue in ipairs(SpawnCFrames) do
                    local SpawnPosition = GetWorldPosition(SpawnValue)
                    if SpawnPosition then
                        local Distance = Origin
                            and (SpawnPosition - Origin).Magnitude
                            or 0

                        if not Best or Distance < BestDistance then
                            Best = SpawnPosition
                            BestDistance = Distance
                        end
                    end
                end

                return Best
            end

            local function EquipSelectedWeapon()
                return WeaponUtils
                    and WeaponUtils.Equip(Config.FarmWeapon or "Melee") ~= nil
            end

            local function RunFarmStep()
                local Level = GetLevel()
                if not Level then
                    StopFarmMotion()
                    SetStatus("WAITING FOR LEVEL DATA")
                    SetQuestLabel(nil)
                    return
                end

                -- At Level 700 in Sea 1, hand control to the dedicated unlock state machine.
                -- It pauses normal quest farming, but reuses FastAttack for the Ice Admiral.
                local CurrentSea = Movement.GetSeaId and Movement.GetSeaId()
                if Level >= 700 and CurrentSea == 1 and SeaUnlock then
                    if not SeaUnlockWasActive then
                        Movement.Stop()
                        ActiveAnchor = nil
                        ActiveHoverY = nil
                        SeaUnlockWasActive = true
                    end

                    local Handled, SeaStatus, SeaAttackTarget = SeaUnlock.Step(Level)
                    if Handled then
                        SetFarmTargetName(SeaAttackTarget)
                        SetFarmAttack(SeaAttackTarget ~= nil, SeaAttackTarget)
                        SetStatus(SeaStatus or "UNLOCKING SECOND SEA")
                        SetQuestLabel(nil)
                        return
                    end
                elseif SeaUnlockWasActive then
                    Movement.Stop()
                    ActiveAnchor = nil
                    ActiveHoverY = nil
                    SeaUnlockWasActive = false
                    SetFarmAttack(false)
                    SetFarmTargetName(nil)
                end

                if os.clock() - LastQuestRefreshAt >= 5 then
                    LastQuestRefreshAt = os.clock()
                    QuestData.Refresh()
                end

                local PlayerRoot = Movement.GetRoot()
                local Target = QuestData.GetBestQuest(
                    Level,
                    PlayerRoot and PlayerRoot.Position
                )

                if not Target then
                    StopFarmMotion()
                    SetStatus(QuestData.GetError() or "NO REGULAR QUEST", true)
                    SetQuestLabel(nil)
                    return
                end

                SetFarmTargetName(Target.Mob)
                SetQuestLabel(Target)

                local TargetQuestKey = Target.Quest .. ":" .. tostring(Target.Slot)
                if ActiveFarmQuestKey ~= TargetQuestKey then
                    ActiveFarmQuestKey = TargetQuestKey
                    ActiveAnchor = nil
                    ActiveHoverY = nil
                end

                local ActiveQuest, HasActiveQuest = ReadActiveQuest()
                if HasActiveQuest then
                    PendingQuestKey = nil

                    local MatchesTarget = not ActiveQuest.Unknown
                        and not ActiveQuest.IsBoss
                        and ActiveQuest.Mob == Target.Mob
                        and (not ActiveQuest.Quest or ActiveQuest.Quest == Target.Quest)

                    if not MatchesTarget then
                        SetStatus("SWITCHING TO REGULAR LEVEL QUEST")
                        AbandonCurrentQuest()
                        return
                    end
                else
                    local TargetKey = Target.Quest .. ":" .. tostring(Target.Slot)
                    if PendingQuestKey == TargetKey and os.clock() - PendingQuestAt < 4 then
                        SetFarmAttack(false)
                        SetStatus("WAITING FOR QUEST UPDATE")
                        return
                    end

                    PendingQuestKey = nil
                    AcceptQuest(Target)
                    return
                end

                if ActiveQuest.Progress and ActiveQuest.Required
                    and ActiveQuest.Progress >= ActiveQuest.Required then
                    SetFarmAttack(false)
                    SetFarmTargetName(nil)

                    HoldCurrentHover()

                    ActiveAnchor = nil
                    SetStatus("QUEST COMPLETED")
                    return
                end

                local Root = Movement.GetRoot()
                if not Root then
                    StopFarmMotion()
                    SetStatus("WAITING FOR CHARACTER")
                    return
                end

                local AnchorHumanoid = ActiveAnchor and EnemyUtils.GetHumanoid(ActiveAnchor)
                local AnchorRoot = ActiveAnchor and EnemyUtils.GetRoot(ActiveAnchor)

                if not ActiveAnchor
                    or not ActiveAnchor.Parent
                    or not AnchorHumanoid
                    or AnchorHumanoid.Health <= 0
                    or not AnchorRoot
                    or ActiveAnchor.Name ~= Target.Mob then
                    local PreviousAnchor = ActiveAnchor
                    ActiveAnchor = FindBestAnchor(Target.Mob, Root.Position)

                    if ActiveAnchor and ActiveAnchor ~= PreviousAnchor then
                        local NewAnchorRoot = EnemyUtils.GetRoot(ActiveAnchor)
                        if NewAnchorRoot then
                            -- Rebase the hover target to the new anchor's actual height.
                            ActiveHoverY = NewAnchorRoot.Position.Y + 22
                        end
                    end
                end

                local Mob = ActiveAnchor
                local MobRoot = Mob and EnemyUtils.GetRoot(Mob)

                if not Mob or not MobRoot then
                    SetFarmAttack(false)
                    ActiveAnchor = nil

                    local SpawnPosition = GetNearestSpawn(Target.Mob, Root.Position)
                    if SpawnPosition then
                        ActiveHoverY = ActiveHoverY or (SpawnPosition.Y + 22)

                        local SpawnTarget = Vector3.new(
                            SpawnPosition.X,
                            ActiveHoverY,
                            SpawnPosition.Z
                        )
                        local HorizontalOffset = Vector3.new(
                            Root.Position.X - SpawnTarget.X,
                            0,
                            Root.Position.Z - SpawnTarget.Z
                        )

                        if HorizontalOffset.Magnitude > 14 then
                            SetStatus("MOVING TO MOB SPAWN")
                            Movement.MoveTo(SpawnTarget, FARM_MOVE_SPEED, true)
                        else
                            SetStatus("WAITING FOR MOB SPAWN")
                            Movement.HoldPosition(SpawnTarget)
                        end
                    else
                        ActiveHoverY = ActiveHoverY or (Root.Position.Y + 22)
                        Movement.HoldAltitude(ActiveHoverY)
                        SetStatus("WAITING FOR MOB SPAWN")
                    end
                    return
                end

                local MinimumHoverY = MobRoot.Position.Y + 22
                if ActiveHoverY == nil or MinimumHoverY > ActiveHoverY then
                    ActiveHoverY = MinimumHoverY
                end

                local HoverPosition = Vector3.new(
                    MobRoot.Position.X,
                    ActiveHoverY,
                    MobRoot.Position.Z
                )
                local HorizontalOffset = Vector3.new(
                    Root.Position.X - HoverPosition.X,
                    0,
                    Root.Position.Z - HoverPosition.Z
                )

                if HorizontalOffset.Magnitude > 14 then
                    SetFarmAttack(false)
                    SetStatus("MOVING ABOVE " .. string.upper(Target.Mob))
                    Movement.MoveTo(HoverPosition, FARM_MOVE_SPEED, true)
                    return
                end

                Movement.HoldPosition(HoverPosition)

                if not EquipSelectedWeapon() then
                    SetFarmAttack(false)
                    SetStatus("WAITING FOR " .. string.upper(Config.FarmWeapon or "MELEE") .. " WEAPON")
                    return
                end

                SetFarmAttack(true, Target.Mob)

                if Config.AutoFarmBringEnabled then
                    Bring.Bring(
                        Target.Mob,
                        Mob,
                        Config.FarmBringDistance or 200,
                        9,
                        Config.AttackRange or 60
                    )
                end

                SetStatus("FARMING " .. string.upper(Target.Mob))
            end

            task.spawn(function()
                while State.Generation == Generation and UI.ScreenGui.Parent do
                    if not Config.AutoFarmEnabled then
                        SetFarmAttack(false)
                        task.wait(0.2)
                        continue
                    end

                    local Success, ErrorMessage = xpcall(RunFarmStep, function(Error)
                        if debug and type(debug.traceback) == "function" then
                            return debug.traceback(tostring(Error), 2)
                        end
                        return tostring(Error)
                    end)

                    if not Success then
                        -- A recoverable farm-step error must not destroy the active hover.
                        -- Disable attacks, then pin the player at the current farm altitude.
                        SetFarmAttack(false)
                        pcall(HoldCurrentHover)
                        SetStatus("FARM ERROR", true)
                        warn(Context.Brand.Tag .. " Auto Farm error:\n" .. tostring(ErrorMessage))
                        task.wait(0.75)
                    else
                        task.wait(0.2)
                    end
                end

                StopFarmMotion()
            end)
        end
    end
    Modules["AutoFarm"] = chunk()
end

-- ===== AutoHaki.lua =====
do
    local function chunk()
        -- Blox Fruits | Automatic Armament Haki (Buso)

        return function(Context)
            local LocalPlayer = Context.LocalPlayer
            local CommF = Context.CommF
            local State = Context.State
            local Config = Context.Config
            local Generation = Context.Generation

            local RETRY_DELAY = 5
            local CHECK_INTERVAL = 0.5
            local NextAttemptAt = 0

            local function HasBuso(Character)
                if not Character or not Character.Parent then
                    return false
                end

                -- This is the character marker commonly used by Blox Fruits scripts
                -- to detect whether Armament Haki is already active.
                return Character:FindFirstChild("HasBuso") ~= nil
            end

            local function TryEnableBuso()
                local Character = LocalPlayer.Character
                if not Character or not Character:FindFirstChildOfClass("Humanoid") then
                    return
                end

                if HasBuso(Character) or os.clock() < NextAttemptAt then
                    return
                end

                -- Buso is requested only while its active marker is absent.
                -- Rate-limit retries in case the player has not unlocked Haki or
                -- the server does not accept the request at this moment.
                NextAttemptAt = os.clock() + RETRY_DELAY

                local Success, Result = pcall(function()
                    return CommF:InvokeServer("Buso")
                end)

                if not Success then
                    State.AutoHakiLastError = tostring(Result)
                    warn(Context.Brand.Tag .. " Auto Haki request failed: " .. tostring(Result))
                    return
                end

                State.AutoHakiLastError = nil
            end

            task.spawn(function()
                while State.Generation == Generation do
                    if Config.AutoHakiEnabled then
                        local Success, ErrorMessage = pcall(TryEnableBuso)
                        if not Success then
                            State.AutoHakiLastError = tostring(ErrorMessage)
                        end
                    end

                    task.wait(CHECK_INTERVAL)
                end
            end)
        end
    end
    Modules["AutoHaki"] = chunk()
end

local Brand = assert(Modules["Brand"], "Brand module missing")
Brand.Repo = REPO
Brand.Branch = BRANCH
local MODULE_BUILD = Brand.Build or "dev"

local ConfigFactory = Modules["Config"]
local EnemyUtilsFactory = Modules["EnemyUtils"]
local UIFactory = Modules["UI"]
local WeaponUtilsFactory = Modules["WeaponUtils"]
local MovementFactory = Modules["Movement"]
local QuestDataFactory = Modules["QuestData"]
local BringFactory = Modules["Bring"]
local SeaUnlockFactory = Modules["SeaUnlock"]
local FastAttackFactory = Modules["FastAttack"]
local AutoStatFactory = Modules["AutoStat"]
local MiscFactory = Modules["Misc"]
local SettingsFactory = Modules["Settings"]
local ShopFactory = Modules["Shop"]
local FruitFactory = Modules["Fruit"]
local AutoFarmFactory = Modules["AutoFarm"]
local AutoHakiFactory = Modules["AutoHaki"]

local Shared = ConfigFactory(Env, Brand)
local ResumeKey = Brand.EnvPrefix .. "ResumeAutoFarmAfterSea2"
if Env[ResumeKey] == true then
    Shared.State.ResumeAutoFarmAfterSea2 = true
    Env[ResumeKey] = nil
end

local Context = {
    Brand = Brand,
    Config = Shared.Config,
    State = Shared.State,
    Env = Env,
    Generation = Shared.Generation,
    StatOptions = Shared.StatOptions,
    StatLabels = Shared.StatLabels,
    KeepUIConnection = Shared.KeepUIConnection,
    SaveSettings = Shared.SaveSettings,

    LocalPlayer = LocalPlayer,
    CoreGui = CoreGui,
    UserInputService = UserInputService,
    ReplicatedStorage = ReplicatedStorage,
    Workspace = workspace,
    Enemies = Enemies,
    RegisterAttack = RegisterAttack,
    RegisterHit = RegisterHit,
    CommF = CommF,
}

Context.EnemyUtils = EnemyUtilsFactory(Context)
Context.UI = UIFactory(Context)
Context.WeaponUtils = WeaponUtilsFactory(Context)
Context.Movement = MovementFactory(Context)
Context.QuestData = QuestDataFactory(Context)
Context.Bring = BringFactory(Context)
Context.SeaUnlock = SeaUnlockFactory(Context)

FastAttackFactory(Context)
AutoStatFactory(Context)
MiscFactory(Context)
SettingsFactory(Context)
ShopFactory(Context)
FruitFactory(Context)
AutoFarmFactory(Context)
AutoHakiFactory(Context)

warn(Brand.Tag .. " Loaded build " .. MODULE_BUILD .. ". Farm, Attack, Misc, Shop, Fruit, and Settings are ready.")

