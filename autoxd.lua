-- =========================================================================
-- AUTO-GK V95.5 Fix5 (SALTO POTENCIADO + DIVE RASO + LANZAMIENTO 0MS + AG DIVE)
-- =========================================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local okVim, VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end)
if not okVim then VirtualInputManager = nil end

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local function getSafeUiParent()
    if typeof(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then return hui end
    end
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok and cg and pcall(function() return cg:FindFirstChild("__BLR_Check__") end) then
        return cg
    end
    return playerGui
end

local uiParent = getSafeUiParent()

-- Limpieza total de versiones previas
local env = (getgenv and getgenv()) or _G
if type(env.BLR_AutoGK_Connections) == "table" then
    for _, conn in ipairs(env.BLR_AutoGK_Connections) do
        pcall(function() conn:Disconnect() end)
    end
end
env.BLR_AutoGK_Connections = {}
if type(env.BLR_AutoGK_ReleaseControls)=="function" then
    pcall(env.BLR_AutoGK_ReleaseControls)
    env.BLR_AutoGK_ReleaseControls=nil
end

for _, key in ipairs({
    "BLR_AutoGK_Loop", "BLR_AutoGK_PreSim", "BLR_AutoGK_PostLoop", "BLR_AutoGK_RenderLoop",
    "BLR_AutoGK_Input", "BLR_AutoGK_InputEnd", "BLR_AutoGK_InputChanged", "BLR_AutoGK_Char",
    "BLR_AutoGK_Jump", "BLR_AutoGK_VfxAdd", "BLR_AutoGK_VfxRem", "BLR_AutoGK_RenderSteer"
}) do
    if env[key] then
        pcall(function() env[key]:Disconnect() end)
        env[key] = nil
    end
end

local function trackConn(conn)
    if conn then table.insert(env.BLR_AutoGK_Connections, conn) end
    return conn
end

-- Registrar solo pulsaciones propias. Nunca soltar una tecla manual al pausar.
local scriptKeys = {}
local inputEpoch = 0
local function sendKey(kc, down)
    if not VirtualInputManager or not kc then return false end
    if down then
        if scriptKeys[kc] then return true end
        if UserInputService:IsKeyDown(kc) then return false end
    elseif not scriptKeys[kc] then
        return false
    end
    local ok = pcall(function() VirtualInputManager:SendKeyEvent(down, kc, false, game) end)
    if ok then scriptKeys[kc] = down or nil end
    return ok
end

local function releaseAllScriptKeys()
    inputEpoch = inputEpoch + 1
    for kc in pairs(scriptKeys) do sendKey(kc, false) end
end

-- Si se pausa, se reaparece o se recarga, caducan las tareas de la acción anterior.
local function delayInput(seconds, callback)
    local token = inputEpoch
    task.delay(seconds, function()
        if token == inputEpoch then callback() end
    end)
end

local MOVE_KEY_SET = {
    [Enum.KeyCode.W] = true, [Enum.KeyCode.A] = true, [Enum.KeyCode.S] = true, [Enum.KeyCode.D] = true,
    [Enum.KeyCode.Up] = true, [Enum.KeyCode.Down] = true, [Enum.KeyCode.Left] = true, [Enum.KeyCode.Right] = true,
}

-- =========================================================================
-- BASE DE CONOCIMIENTO: ESTILOS, FLUJOS Y AWAKENING (CON ALIAS)
-- =========================================================================
local BAROU_PROF     = { traj = "RECTO_DURO", curveMult = 0.92, magnusDecay = 1.25, powerMult = 1.28, gravScale = 0.62, earlyLead = 0.055 }
local DESTROYER_PROF = { traj = "CURVO",      curveMult = 1.18, powerMult = 1.22, earlyLead = 0.042 }
local PUPPET_PROF    = { traj = "CURVO",      curveMult = 1.16, powerMult = 1.14, earlyLead = 0.038 }
local SNAKE_PROF     = { traj = "AEREO",      curveMult = 1.04, powerMult = 1.14, earlyLead = 0.040 }
local GODSPEED_PROF  = { traj = "RECTO_DURO", curveMult = 0.96, powerMult = 1.16, earlyLead = 0.044 }
local PREDATOR_PROF  = { traj = "RECTO_DURO", curveMult = 0.95, powerMult = 1.20, earlyLead = 0.048 }
local DEMON_PROF     = { traj = "AEREO",      curveMult = 0.96, powerMult = 1.22, earlyLead = 0.050 }

local STYLE_PROFILES = {
    ["rin"]         = { traj = "CURVO",      curveMult = 1.20, magnusDecay = 0.20, powerMult = 1.16, gravScale = 0.76, earlyLead = 0.042 },
    ["nel rin"]     = { traj = "CURVO",      curveMult = 1.26, magnusDecay = 0.18, powerMult = 1.25, gravScale = 0.70, earlyLead = 0.050 },
    ["sae"]         = { traj = "CURVO",      curveMult = 1.24, magnusDecay = 0.18, powerMult = 1.18, gravScale = 0.74, earlyLead = 0.046 },
    ["yukimiya"]    = { traj = "CURVO",      curveMult = 1.26, magnusDecay = 0.20, powerMult = 1.14, gravScale = 0.80, earlyLead = 0.042 },
    ["bachira"]     = { traj = "CURVO",      curveMult = 1.16, magnusDecay = 0.24, powerMult = 1.08, gravScale = 0.84, earlyLead = 0.038 },
    ["nel bachira"] = { traj = "CURVO",      curveMult = 1.22, magnusDecay = 0.20, powerMult = 1.15, gravScale = 0.78, earlyLead = 0.044 },
    ["hiori"]       = { traj = "CURVO",      curveMult = 1.18, magnusDecay = 0.22, powerMult = 1.08, gravScale = 0.80, earlyLead = 0.040 },
    ["charles"]     = { traj = "CURVO",      curveMult = 1.20, magnusDecay = 0.20, powerMult = 1.12, gravScale = 0.78, earlyLead = 0.042 },
    ["kurona"]      = { traj = "CURVO",      curveMult = 1.12, magnusDecay = 0.26, powerMult = 1.04, gravScale = 0.86, earlyLead = 0.036 },
    ["kiyora"]      = { traj = "CURVO",      curveMult = 1.16, magnusDecay = 0.22, powerMult = 1.08, gravScale = 0.82, earlyLead = 0.040 },
    ["reo"]         = { traj = "CURVO",      curveMult = 1.15, magnusDecay = 0.22, powerMult = 1.10, gravScale = 0.82, earlyLead = 0.040 },
    ["nel reo"]     = { traj = "CURVO",      curveMult = 1.18, magnusDecay = 0.20, powerMult = 1.16, gravScale = 0.76, earlyLead = 0.044 },
    ["ness"]        = { traj = "CURVO",      curveMult = 1.14, magnusDecay = 0.22, powerMult = 1.10, gravScale = 0.82, earlyLead = 0.040 },

    ["kaiser"]      = { traj = "RECTO_DURO", curveMult = 0.88, magnusDecay = 1.35, powerMult = 1.36, gravScale = 0.52, earlyLead = 0.068 },
    ["kunigami"]    = { traj = "RECTO_DURO", curveMult = 0.86, magnusDecay = 1.35, powerMult = 1.32, gravScale = 0.58, earlyLead = 0.064 },
    ["barou"]       = BAROU_PROF,
    ["king"]        = BAROU_PROF,
    ["nel king"]    = { traj = "RECTO_DURO", curveMult = 0.94, magnusDecay = 1.20, powerMult = 1.34, gravScale = 0.56, earlyLead = 0.065 },
    ["isagi"]       = { traj = "RECTO_DURO", curveMult = 0.92, magnusDecay = 1.25, powerMult = 1.15, gravScale = 0.76, earlyLead = 0.048 },
    ["nel isagi"]   = { traj = "RECTO_DURO", curveMult = 0.90, magnusDecay = 1.25, powerMult = 1.28, gravScale = 0.58, earlyLead = 0.062 },
    ["loki"]        = { traj = "RECTO_DURO", curveMult = 0.90, magnusDecay = 1.30, powerMult = 1.35, gravScale = 0.54, earlyLead = 0.066 },
    ["lavinho"]     = { traj = "RECTO_DURO", curveMult = 1.04, magnusDecay = 1.10, powerMult = 1.26, gravScale = 0.62, earlyLead = 0.054 },
    ["chigiri"]     = { traj = "RECTO_DURO", curveMult = 0.94, magnusDecay = 1.20, powerMult = 1.14, gravScale = 0.78, earlyLead = 0.046 },
    ["nel chigiri"] = { traj = "RECTO_DURO", curveMult = 0.96, magnusDecay = 1.18, powerMult = 1.24, gravScale = 0.66, earlyLead = 0.054 },
    ["bunny"]       = { traj = "RECTO_DURO", curveMult = 0.96, magnusDecay = 1.15, powerMult = 1.22, gravScale = 0.68, earlyLead = 0.052 },
    ["sendou"]      = { traj = "RECTO_DURO", curveMult = 0.96, magnusDecay = 1.20, powerMult = 1.10, gravScale = 0.86, earlyLead = 0.042 },

    ["nagi"]        = { traj = "AEREO",      curveMult = 0.96, magnusDecay = 1.15, powerMult = 1.18, gravScale = 1.12, earlyLead = 0.050 },
    ["nel nagi"]    = { traj = "AEREO",      curveMult = 0.98, magnusDecay = 1.10, powerMult = 1.26, gravScale = 1.05, earlyLead = 0.056 },
    ["shidou"]      = { traj = "AEREO",      curveMult = 0.95, magnusDecay = 1.15, powerMult = 1.28, gravScale = 1.08, earlyLead = 0.058 },
    ["nel shidou"]  = { traj = "AEREO",      curveMult = 0.96, magnusDecay = 1.10, powerMult = 1.34, gravScale = 1.02, earlyLead = 0.062 },
    ["aiku"]        = { traj = "AEREO",      curveMult = 0.94, magnusDecay = 1.15, powerMult = 1.16, gravScale = 1.06, earlyLead = 0.048 },
    ["nel aiku"]    = { traj = "AEREO",      curveMult = 0.95, magnusDecay = 1.12, powerMult = 1.22, gravScale = 1.00, earlyLead = 0.052 },
    ["don lorenzo"] = { traj = "AEREO",      curveMult = 1.04, magnusDecay = 1.08, powerMult = 1.16, gravScale = 0.95, earlyLead = 0.046 },
    ["snuffy"]      = { traj = "AEREO",      curveMult = 1.04, magnusDecay = 1.08, powerMult = 1.20, gravScale = 0.92, earlyLead = 0.048 },
    ["karasu"]      = { traj = "AEREO",      curveMult = 1.02, magnusDecay = 1.10, powerMult = 1.12, gravScale = 0.95, earlyLead = 0.042 },
    ["otoya"]       = { traj = "AEREO",      curveMult = 0.96, magnusDecay = 1.12, powerMult = 1.12, gravScale = 0.96, earlyLead = 0.042 },
    ["igaguri"]     = { traj = "AEREO",      curveMult = 1.00, magnusDecay = 1.15, powerMult = 1.04, gravScale = 1.00, earlyLead = 0.036 },
}

local FLOW_PROFILES = {
    ["emperor"]         = { traj = "RECTO_DURO", curveMult = 0.94, powerMult = 1.22, earlyLead = 0.050 },
    ["wild card"]       = { traj = "RECTO_DURO", curveMult = 0.92, powerMult = 1.22, earlyLead = 0.048 },
    ["predator"]        = PREDATOR_PROF,
    ["predator eye"]    = PREDATOR_PROF,
    ["godspeed"]        = GODSPEED_PROF,
    ["lightning"]       = GODSPEED_PROF,
    ["beast"]           = { traj = "RECTO_DURO", curveMult = 0.96, powerMult = 1.18, earlyLead = 0.046 },
    ["destroyer"]       = DESTROYER_PROF,
    ["destruction"]     = DESTROYER_PROF,
    ["awakened genius"] = { traj = "RECTO_DURO", curveMult = 1.06, powerMult = 1.20, earlyLead = 0.048 },
    ["prodigy"]         = { traj = "RECTO_DURO", curveMult = 1.04, powerMult = 1.16, earlyLead = 0.044 },

    ["genius"]          = { traj = "CURVO",      curveMult = 1.14, powerMult = 1.12, earlyLead = 0.036 },
    ["monster"]         = { traj = "CURVO",      curveMult = 1.14, powerMult = 1.10, earlyLead = 0.036 },
    ["ice"]             = { traj = "CURVO",      curveMult = 1.12, powerMult = 1.10, earlyLead = 0.036 },
    ["chameleon"]       = { traj = "CURVO",      curveMult = 1.12, powerMult = 1.12, earlyLead = 0.036 },
    ["crow"]            = { traj = "CURVO",      curveMult = 1.12, powerMult = 1.10, earlyLead = 0.036 },
    ["puppet"]          = PUPPET_PROF,
    ["puppeteer"]       = PUPPET_PROF,
    ["metavision"]      = { traj = "CURVO",      curveMult = 1.10, powerMult = 1.14, earlyLead = 0.038 },
    ["trance"]          = { traj = "CURVO",      curveMult = 1.12, powerMult = 1.10, earlyLead = 0.036 },

    ["demon wings"]     = DEMON_PROF,
    ["demonic"]         = DEMON_PROF,
    ["trap"]            = { traj = "AEREO",      curveMult = 0.98, powerMult = 1.16, earlyLead = 0.044 },
    ["snake"]           = SNAKE_PROF,
    ["viper"]           = SNAKE_PROF,
}

-- Estado centralizado
local S = {
    heldMoveKeys = {},
    scriptHeldDirKey = nil,
    lastUserMoveClock = 0,
    manualJumpUntil = 0,
    scriptInitiatingJump = false,
    scriptJumpProtectUntil = 0,
    thumbstickActive = false,
    scriptDrivingMove = false,
    origJumpPower = nil,

    diagRing = {},
    lastDiagPushClock = 0,
    lastDiagSig = "",
    lastPostMortemSummary = "Ningún gol analizado aún.",
    lastGoalReplay = nil,
    replayToken = 0,

    myGoalPos = Vector3.zero,
    goalLockedOnce = false,
    goalNormal = Vector3.new(1, 0, 0),
    goalRight = Vector3.new(0, 0, 1),
    goalLineOffset = 1.45,
    cachedPitchFloorY = 8.17,
    hasExactPitchFloor = false,
    lastRootPos = nil,
    wasOnPitch = false,
    nextGoalRelockCheck = 0,
    lastSelfKickClock = 0,

    lastAntiGhostBallPos = nil,
    lastAntiGhostBallTick = 0,
    lastAntiGhostContactClock = 0,
    lastTouchBurstClock = 0,
    lastEmergencyDiveClock = 0,
    origCharHitboxSize = nil,
    cachedBallParts = {},
    cachedBallRef = nil,
    nextBallScanClock = 0,
    cachedPing = 0.075,
    nextPingCheck = 0,

    prevAttackerHorizDir = nil,
    prevAttackerTick = 0,
    prevAttackerModel = nil,
    lastShooterSnapshot = nil,
    lastShooterProfile = nil,
    playerProfileCache = {},
    activeAwkAlert = nil,
    nextGlobalAwkScan = 0,
    lastVfxChargeScan = 0,
    lastVfxChargeModel = nil,
    cachedChargingSpecial = false,
    lastAimTurnRate = 0,
    lastGroundedClock = 0,
    lastBallVfxScan = 0,
    cachedBallHasVfx = false,
    smoothedAimLat = nil,
    lastFeintSnapClock = 0,
    prevCarrierLatVel = 0,
    prevCarrierLatVelModel = nil,
    prevCarrierLatVelTick = 0,


    flightSamples = {},
    measuredCurveOmega = 0,
    measuredCurveLateralAccel = Vector3.zero,
    curvePersistenceFactor = 1.0,
    measuredGravY = nil,
    shotFlightFrames = 0,
    shotReleaseClock = 0,
    shotOriginPos = nil,
    shotOriginDist = 0,
    lastHighBounceClock = 0,
    lastGrassBounceResetClock = 0,
    lastAdvanceTick = -1,
    currentShotId = 0,
    actedShotId = -1,
    diveCommittedShotId = -1,
    reDiveCountForShot = 0,
    diveLockedUntil = 0,
    lastDiveLat = 0,
    lastDiveSpeed = 0,
    lastDiveTargetHeight = nil,
    lastDiveWasLow = false,
    upgradedLowToAirThisDive = false,
    pendingBounceReset = false,
    wasInShotFlight = false,
    prevGoalDistForShot = math.huge,
    minGoalDistReachedInShot = math.huge,
    goalScoredPauseUntil = 0,

    ballStationarySince = 0,
    ballStationaryAnchor = nil,
    wasPenaltySetPiece = false,
    shotRealTrail = {},
    lastPredictedTrail = {},
    lastPredTargetPos = nil,
    lastAnalyzedShotId = -1,
    lastStateTag = "IDLE",

    lastKickOriginTime = nil,
    activeKickOriginPos = nil,
    lastShotNumber = nil,
    lastKickClock = 0,
    prevOnPlayer = false,
    prevWasCarried = false,
    prevCarrierDist = nil,
    prevHorizCarrierDist = nil,
    prevCarrierTick = 0,
    prevCarrierModel = nil,
    carrierClearFrames = 0,
    feintConfirmFrames = 0,
    lastDribbleFeintClock = 0,
    lastSepRate = 0,

    isDiving = false,
    isPointBlankDiving = false,
    isAerialDiving = false,
    isPureJumping = false,
    isPreparingAirDive = false,
    jumpTakeoffClock = 0,
    diveSequenceId = 0,
    lastDiveClock = 0,
    lastActionClock = 0,
    postDiveLockUntil = 0,
    diveForwardGuardUntil = 0,
    lastDiveSide = 0,
    lastJumpClock = 0,
    lastSkillVClock = 0,
    lastSkillBClock = 0,
    activeDiveTargetPos = nil,
    activeDiveGrassY = 8.95,
    activeDiveEta = 0.35,
    apexLaunchCallback = nil,
    apexDiveFired = false,

    airLiftActive = false,
    airLiftUntil = 0,
    airLiftStartClock = 0,
    airLiftTargetVy = 0,
    airLiftTargetY = nil,
    airLiftLatSpeed = 0,

    launchImpulseActive = false,
    launchImpulseUntil = 0,
    launchImpulseVel = Vector3.zero,

    activeSteerUntil = 0,
    activeSteerVector = Vector3.zero,

    wasHoldingBall = false,
    lastPreSimClock = 0,
    lastPostSimClock = 0,
}

local function isUserManuallyMoving(hum, now)
    if UserInputService:GetFocusedTextBox() then return false end
    -- Durante un dive activo del script, ignorar teclas previas para evitar conflicto de dirección
    if S.isDiving or S.isAerialDiving or S.isPreparingAirDive then return false end
    local t = now or os.clock()
    for kc in pairs(MOVE_KEY_SET) do
        if S.heldMoveKeys[kc] or (kc ~= S.scriptHeldDirKey and UserInputService:IsKeyDown(kc)) then
            S.lastUserMoveClock = t
            return true
        end
    end
    if S.thumbstickActive then
        S.lastUserMoveClock = t
        return true
    end
    if not S.scriptDrivingMove and hum and hum.Parent and hum.MoveDirection.Magnitude > 0.08 then
        S.lastUserMoveClock = t
        return true
    end
    return false
end

local function isUserManuallyJumping(now)
    if UserInputService:GetFocusedTextBox() then return false end
    local t = now or os.clock()
    if S.scriptInitiatingJump or t < S.scriptJumpProtectUntil then return false end
    if t < S.manualJumpUntil then return true end
    if not S.isPureJumping and not S.isAerialDiving and not S.isPreparingAirDive and UserInputService:IsKeyDown(Enum.KeyCode.Space) then
        S.manualJumpUntil = t + 0.70
        return true
    end
    return false
end

local Config = {
    Enabled = true,
    StealthHitbox = true,            -- 100% invisible ante ShowHitboxes del dueño del server
    AutoRegulateReaction = true,
    AntiEarlyDiveGate = true,
    PointBlankReaction = 0.88,       -- Respuesta inmediata a quemarropa (< 56 st)
    LongRangeReaction = 0.65,        -- Espera a que el tiro lejano se acerque antes de tirarse
    PointBlankMaxDist = 56.0,
    LongRangeStartDist = 88.0,
    UltraFastReflex = true,
    ManualMovePriority = true,
    StyleFlowAwkAI = true,
    AutoAlignBody = false,
    ActiveZoneRadius = 68.0,
    MaxBallDiveDist = 84.0,
    AntiFeintFilter = true,
    FeintConfirmFrames = 1,
    PointBlankReflex = true,
    PenaltySetPieceMode = true,
    CurveLockAssist = true,
    CurveReadFrames = 2,
    SingleDefinitiveDive = true,
    AutoGKSkillBackup = true,
    AutoSuperDefenseB = false,
    NaturalLaunchAssist = true,
    BounceJumpAssist = true,
    AutoDive = true,
    AutoJump = true,
    AntiGhostEnabled = true,
    AntiGhostRadius = 62.0,          -- Envoltura virtual 3D + seguimiento de pose horizontal en dive
    AntiGhostBarrier = true,
    AntiGhostReachExtender = true,
    AntiGhostAutoQSync = true,
    NativeHitboxBoost = false,
    NativeHitboxSize = 22.0,
    ShowVisuals = false,
    ShowAttackerAim = false,
    UseAttackerAimAI = true,
    MaxDiveRange = 82.0,
    MinShotSpeed = 12,
    GoalHalfWidth = 25.2,
    CurvedGoalHalfWidth = 38.0,
    SideDiveThreshold = 0.22,
    PureVerticalJumpMaxLat = 1.55,
    AirDiveApexDelay = 0.028,        -- Lanzamiento casi instantáneo (Space -> Q en 28ms) sin frenar el impulso
    JumpHeightBoost = 1.42,          -- Salto alto potenciado para alcanzar escuadras y balones altos
    HighShotMinAboveGrass = 4.55,    -- < 4.55 st = Dive Raso con A/D + Q; >= 4.55 st = Salto Potenciado + Q
    MaxJumpCrossbarY = 20.4,
    TimingOffset = 0.07,
}

local CONFIG_FILE = "BLR_AutoGK_V95_5_Config.json"
local LEGACY_CONFIG_FILES = {
    "BLR_AutoGK_V95_4_Config.json", "BLR_AutoGK_V95_3_Config.json", "BLR_AutoGK_V95_2_Config.json",
    "BLR_AutoGK_V95_1_Config.json", "BLR_AutoGK_V95_0_Config.json", "BLR_AutoGK_V94_4_Config.json"
}

local function saveUserConfig()
    if typeof(writefile) ~= "function" then return end
    pcall(function() writefile(CONFIG_FILE, HttpService:JSONEncode(Config)) end)
end

local function loadUserConfig()
    if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then return end
    pcall(function()
        local targetFile = isfile(CONFIG_FILE) and CONFIG_FILE or nil
        if not targetFile then
            for _, leg in ipairs(LEGACY_CONFIG_FILES) do
                if isfile(leg) then targetFile = leg; break end
            end
        end
        if targetFile then
            local decoded = HttpService:JSONDecode(readfile(targetFile))
            if type(decoded) == "table" then
                for k, v in pairs(decoded) do
                    if Config[k] ~= nil and type(Config[k]) == type(v) then
                        Config[k] = v
                    end
                end
            end
            if targetFile ~= CONFIG_FILE then
                Config.StealthHitbox = true
                Config.NativeHitboxBoost = false
                Config.ShowVisuals = false
                Config.ShowAttackerAim = false
                Config.AntiEarlyDiveGate = true
                Config.HighShotMinAboveGrass = 4.55
                Config.PointBlankMaxDist = 56.0
                Config.LongRangeStartDist = 88.0
                Config.MaxBallDiveDist = 84.0
                Config.MaxDiveRange = 82.0
                Config.AirDiveApexDelay = 0.028
                Config.JumpHeightBoost = 1.42
                Config.CurveReadFrames = 2
                Config.FeintConfirmFrames = 1
                Config.PointBlankReaction = 0.88
                Config.LongRangeReaction = 0.65
                Config.TimingOffset = 0.07
                Config.AntiGhostRadius = 62.0
                Config.AntiGhostAutoQSync = true
            end
        end
    end)
    Config.CurveReadFrames = math.clamp(math.floor(Config.CurveReadFrames + 0.5), 1, 6)
    Config.HighShotMinAboveGrass = math.clamp(Config.HighShotMinAboveGrass, 4.00, 8.50)
    Config.JumpHeightBoost = math.clamp(Config.JumpHeightBoost, 1.00, 1.85)
    Config.AntiGhostRadius = math.clamp(Config.AntiGhostRadius, 24.0, 74.0)
    Config.MaxBallDiveDist = math.clamp(Config.MaxBallDiveDist, 55.0, 110.0)
    Config.MaxDiveRange = math.clamp(Config.MaxDiveRange, 55.0, 110.0)
end

loadUserConfig()

local function restoreNativeCharHitbox(char)
    if not char or not S.origCharHitboxSize then return end
    local nativeHb = char:FindFirstChild("Hitbox")
    if nativeHb and nativeHb:IsA("BasePart") then
        nativeHb.Size = S.origCharHitboxSize
    end
end

local ANTI_GHOST_PARTS = {"BLR_GK_SubtleHitbox", "BLR_GK_AntiGhostHitbox", "BLR_GK_AntiGhostBarrier", "BLR_GK_DiveReachExtender"}
local function clearAntiGhostParts(char, restoreNative)
    if not char then return end
    for _, hbName in ipairs(ANTI_GHOST_PARTS) do
        local oldHb = char:FindFirstChild(hbName)
        if oldHb then oldHb:Destroy() end
    end
    if restoreNative then restoreNativeCharHitbox(char) end
end

for _, name in ipairs({
    "BLR_AutoGK_UI", "BLR_PredMarker", "BLR_PredLine",
    "BLR_AttackerAimLine", "BLR_AttackerAimMarker",
    "BLR_AimAxisX", "BLR_AimAxisY", "BLR_AimAxisZ",
    "BLR_PostMortemReplayFolder"
}) do
    for _, container in ipairs({uiParent, playerGui, workspace}) do
        pcall(function()
            local old = container:FindFirstChild(name)
            if old then old:Destroy() end
        end)
    end
end

clearAntiGhostParts(player.Character, false)

-- Helper para mapear dirección lateral del arco (goalRight * sideSign) a tecla física A o D según la cámara
local function getCameraLateralKey(lateralDir)
    local cam = workspace.CurrentCamera
    if not cam or lateralDir.Magnitude < 0.05 then return nil end
    local camRight = cam.CFrame.RightVector
    local flatCamRight = Vector3.new(camRight.X, 0, camRight.Z)
    if flatCamRight.Magnitude < 0.05 then return nil end
    local dot = flatCamRight.Unit:Dot(lateralDir.Unit)
    if math.abs(dot) < 0.22 then return nil end
    return (dot >= 0) and Enum.KeyCode.D or Enum.KeyCode.A
end

local function releaseScriptDirKey()
    if S.scriptHeldDirKey then
        sendKey(S.scriptHeldDirKey, false)
        S.scriptHeldDirKey = nil
    end
end

local function pressScriptDirKey(lateralDir)
    local desiredKey = getCameraLateralKey(lateralDir)
    if S.scriptHeldDirKey and S.scriptHeldDirKey ~= desiredKey then
        sendKey(S.scriptHeldDirKey, false)
        S.scriptHeldDirKey = nil
    end
    if desiredKey then
        S.scriptHeldDirKey = desiredKey
        if not sendKey(desiredKey, true) then S.scriptHeldDirKey = nil end
    end
end

-- =========================================================================
-- DETECTOR DE ESTILO, FLUJO Y AWAKENING (AWK) EN TIEMPO REAL
-- =========================================================================
local function normalizeToken(str)
    if type(str) ~= "string" then return "" end
    return (string.gsub(string.lower(str), "^%s*(.-)%s*$", "%1"))
end

local function lookupProfile(tbl, raw)
    local key = normalizeToken(raw)
    if key == "" or key == "none" or key == "default" then return nil end
    if tbl[key] then return tbl[key] end
    for k, prof in pairs(tbl) do
        if string.find(key, k, 1, true) then return prof end
    end
    return nil
end

local function inspectPlayerStyleFlowAwk(plr, char, now)
    local cacheKey = plr and plr.UserId or (char and char.Name) or "unknown"
    local cached = S.playerProfileCache[cacheKey]
    if cached and (now - cached.updatedAt) < 0.14 then
        return cached
    end

    local styleName, flowName, awkReason = "", "", ""
    local isAwakened, isFlowActive = false, false

    local function readContainerAttrs(inst)
        if not inst then return end
        local ok, attrs = pcall(function() return inst:GetAttributes() end)
        if not (ok and type(attrs) == "table") then return end
        for k, v in pairs(attrs) do
            local lk = string.lower(tostring(k))
            if (lk == "style" or lk == "equippedstyle" or lk == "currentstyle") and type(v) == "string" and v ~= "" then
                styleName = v
            elseif (lk == "flow" or lk == "equippedflow" or lk == "currentflow") and type(v) == "string" and v ~= "" then
                flowName = v
            elseif string.find(lk, "awak", 1, true) or lk == "awk" or lk == "isawakened" or lk == "awakened" then
                local isMeterAttr = string.find(lk, "meter", 1, true) or string.find(lk, "bar", 1, true)
                    or string.find(lk, "charge", 1, true) or string.find(lk, "progress", 1, true)
                    or string.find(lk, "percent", 1, true) or string.find(lk, "cool", 1, true)
                    or string.find(lk, "gauge", 1, true) or string.find(lk, "max", 1, true)
                    or string.find(lk, "ratio", 1, true) or string.find(lk, "points", 1, true)
                local lvStr = (type(v) == "string") and string.lower(v) or ""
                if (not isMeterAttr) and (v == true or (type(v) == "number" and v > 0) or (type(v) == "string" and v ~= "" and lvStr ~= "false" and lvStr ~= "none" and lvStr ~= "0")) then
                    isAwakened = true
                    awkReason = "Attr:" .. tostring(k)
                end
            elseif (lk == "inflow" or lk == "flowactive" or lk == "isflow") and (v == true or (type(v) == "number" and v > 0)) then
                isFlowActive = true
            end
        end
    end

    local function readStatsFolder(rootInst)
        if not rootInst then return end
        for _, folderName in ipairs({"PlayerStats", "Data", "Stats", "Values", "Status", "MatchStats"}) do
            local folder = rootInst:FindFirstChild(folderName)
            if folder then
                for _, child in ipairs(folder:GetChildren()) do
                    local cn = string.lower(child.Name)
                    if child:IsA("StringValue") and child.Value ~= "" then
                        if string.find(cn, "style", 1, true) then
                            styleName = child.Value
                        elseif string.find(cn, "flow", 1, true) then
                            flowName = child.Value
                        elseif string.find(cn, "awak", 1, true) or cn == "awk" then
                            local lv = string.lower(child.Value)
                            if lv ~= "false" and lv ~= "none" and lv ~= "0" then
                                isAwakened = true
                                awkReason = "Val:" .. child.Name
                            end
                        end
                    elseif child:IsA("BoolValue") and child.Value == true then
                        if string.find(cn, "awak", 1, true) or cn == "awk" then
                            isAwakened = true
                            awkReason = "Bool:" .. child.Name
                        elseif string.find(cn, "flow", 1, true) then
                            isFlowActive = true
                        end
                    elseif (child:IsA("NumberValue") or child:IsA("IntValue")) and (cn == "awakening" or cn == "awakened" or cn == "awk") and child.Value >= 1 then
                        isAwakened = true
                        awkReason = "Num:" .. child.Name
                    end
                end
            end
        end
    end

    readContainerAttrs(plr)
    readContainerAttrs(char)
    readStatsFolder(plr)
    readStatsFolder(char)

    if char and not isAwakened then
        for _, desc in ipairs(char:GetDescendants()) do
            local dn = string.lower(desc.Name)
            if string.find(dn, "awak", 1, true) or string.find(dn, "awk", 1, true) or string.find(dn, "flowaura", 1, true) then
                if ((desc:IsA("Highlight") or desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Beam")) and desc.Enabled)
                    or desc:IsA("Model") or desc:IsA("Folder") or desc:IsA("Accessory") then
                    isAwakened = true
                    awkReason = (desc:IsA("Model") or desc:IsA("Folder") or desc:IsA("Accessory")) and ("Obj:" .. desc.Name) or ("VFX:" .. desc.Name)
                    break
                end
            end
        end
    end

    local sProf = lookupProfile(STYLE_PROFILES, styleName)
    local fProf = lookupProfile(FLOW_PROFILES, flowName)

    local trajMode, curveMult, magnusDecay, powerMult, gravScale, earlyLead = "MIXTO", 1.0, 0.85, 1.0, 1.0, 0.0
    if sProf then
        trajMode, curveMult, magnusDecay, powerMult, gravScale, earlyLead =
            sProf.traj, sProf.curveMult, sProf.magnusDecay or 0.85, sProf.powerMult, sProf.gravScale, sProf.earlyLead
    end

    if fProf then
        local flowWeight = isFlowActive and 1.0 or 0.65
        curveMult = curveMult * (1 + (fProf.curveMult - 1) * flowWeight)
        powerMult = math.max(powerMult, 1 + (fProf.powerMult - 1) * flowWeight)
        earlyLead += fProf.earlyLead * flowWeight
        if not sProf or isFlowActive then
            if fProf.traj == "RECTO_DURO" and trajMode ~= "CURVO" then
                trajMode = "RECTO_DURO"
            elseif (fProf.traj == "CURVO" or fProf.traj == "AEREO") and trajMode == "MIXTO" then
                trajMode = fProf.traj
            end
        end
    end

    if isAwakened then
        trajMode = "TIRO_AWK"
        powerMult = math.max(powerMult, 1.38)
        gravScale = math.min(gravScale, 0.42)
        earlyLead += 0.065
    end

    local result = {
        playerName = plr and plr.Name or (char and char.Name) or "Rival",
        style = (styleName ~= "") and styleName or "?",
        flow = (flowName ~= "") and flowName or "?",
        isAwakened = isAwakened,
        isFlowActive = isFlowActive,
        awkReason = awkReason,
        trajMode = trajMode,
        curveMult = curveMult,
        magnusDecay = magnusDecay,
        powerMult = powerMult,
        gravScale = gravScale,
        earlyLead = earlyLead,
        updatedAt = now,
    }
    S.playerProfileCache[cacheKey] = result
    return result
end

local function scanGlobalActiveAwakenings(myChar, now)
    if (now - S.nextGlobalAwkScan) < 0.30 then return S.activeAwkAlert end
    S.nextGlobalAwkScan = now
    local foundList = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player and plr.Character and plr.Character ~= myChar then
            local prof = inspectPlayerStyleFlowAwk(plr, plr.Character, now)
            if prof.isAwakened then
                table.insert(foundList, string.format("%s(%s)", plr.Name, prof.style))
            end
        end
    end
    S.activeAwkAlert = (#foundList > 0) and table.concat(foundList, ", ") or nil
    return S.activeAwkAlert
end

-- =========================================================================
-- DIAGNÓSTICO POST-MORTEM [F8], REPLAY 3D [F7] E INSPECTOR VFX [F6]
-- =========================================================================
local function pushDiagFrame(now, sig, entry, forcePush)
    if not forcePush and sig == S.lastDiagSig and (now - S.lastDiagPushClock) < 0.045 then return end
    S.lastDiagSig = sig
    S.lastDiagPushClock = now
    table.insert(S.diagRing, entry)
    if #S.diagRing > 120 then table.remove(S.diagRing, 1) end
end

local function exportDiagLogToClipboard()
    local profTxt = S.lastShooterProfile
        and string.format("Style=%s | Flow=%s | AWK=%s | Perfil=%s", S.lastShooterProfile.style, S.lastShooterProfile.flow, tostring(S.lastShooterProfile.isAwakened), S.lastShooterProfile.trajMode)
        or "Style=? | Flow=? | AWK=false"
    local lines = {
        string.format("=== BLR AUTO-GK V95.5 Fix5 LOG (Ping=%.0fms | Sigilo=%s | Salto=%.2fx | AG=%.1fst | AltRaso<%.2fst) ===",
            player:GetNetworkPing() * 1000, tostring(Config.StealthHitbox), Config.JumpHeightBoost, Config.AntiGhostRadius, Config.HighShotMinAboveGrass),
        "ÚLTIMO TIRADOR: " .. profTxt,
        "ÚLTIMO POST-MORTEM: " .. S.lastPostMortemSummary,
        "---------------------------------------------------------------------"
    }
    for i = math.max(1, #S.diagRing - 55), #S.diagRing do
        table.insert(lines, S.diagRing[i])
    end
    local report = table.concat(lines, "\n")
    if typeof(setclipboard) == "function" then
        pcall(function() setclipboard(report) end)
        return true
    end
    print(report)
    return false
end

local function dumpSkillAndVfxToClipboard(ball, attackerModel)
    local out = {"=== BLR V95.5 INSPECTOR ESTILO / FLUJO / AWK / VFX ==="}
    if S.lastShooterProfile then
        table.insert(out, string.format("[PERFIL TIRADOR] %s | Style=%s | Flow=%s | AWK=%s (%s) | Traj=%s",
            S.lastShooterProfile.playerName, S.lastShooterProfile.style, S.lastShooterProfile.flow,
            tostring(S.lastShooterProfile.isAwakened), S.lastShooterProfile.awkReason, S.lastShooterProfile.trajMode))
    end
    local function inspectInstance(inst, label)
        if not inst then table.insert(out, label .. ": nil"); return end
        table.insert(out, string.format("[%s] %s (%s)", label, inst.Name, inst.ClassName))
        local okAttr, attrs = pcall(function() return inst:GetAttributes() end)
        if okAttr and type(attrs) == "table" then
            for k, v in pairs(attrs) do table.insert(out, string.format("  Attr.%s = %s", tostring(k), tostring(v))) end
        end
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("VectorForce") or d:IsA("LinearVelocity") or d:IsA("BodyVelocity")
                or d:IsA("AngularVelocity") or d:IsA("BodyForce") or d:IsA("LineForce")
                or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Highlight")
                or (d:IsA("Sound") and d.IsPlaying) then
                table.insert(out, string.format("  - %s [%s]", d.Name, d.ClassName))
            end
        end
    end
    inspectInstance(ball, "BALL")
    inspectInstance(attackerModel, "ATTACKER")
    local txt = table.concat(out, "\n")
    if typeof(setclipboard) == "function" then
        pcall(function() setclipboard(txt) end)
        return true
    end
    print(txt)
    return false
end

local function renderPostMortem3DReplay()
    if not S.lastGoalReplay then return false end
    S.replayToken += 1
    local myToken = S.replayToken
    local oldFolder = workspace:FindFirstChild("BLR_PostMortemReplayFolder")
    if oldFolder then oldFolder:Destroy() end

    local folder = Instance.new("Folder")
    folder.Name = "BLR_PostMortemReplayFolder"
    folder.Parent = workspace

    local function drawPart(pos, cf, size, color, trans, shape)
        local part = Instance.new("Part")
        if shape then part.Shape = shape end
        part.Anchored = true; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false; part.CastShadow = false
        part.Material = Enum.Material.Neon; part.Color = color; part.Transparency = trans; part.Size = size
        if cf then part.CFrame = cf else part.Position = pos end
        part.Parent = folder
    end

    local function drawTrail(pts, color, thick, nodeRadius)
        for i = 2, #pts do
            local diff = pts[i] - pts[i - 1]
            if diff.Magnitude >= 0.15 then
                drawPart(nil, CFrame.lookAt((pts[i - 1] + pts[i]) * 0.5, pts[i]), Vector3.new(thick, thick, diff.Magnitude), color, 0.18)
            end
        end
        if #pts >= 1 then drawPart(pts[#pts], nil, Vector3.new(nodeRadius, nodeRadius, nodeRadius), color, 0.12, Enum.PartType.Ball) end
    end

    drawTrail(S.lastGoalReplay.realTrail or {}, Color3.fromRGB(0, 195, 255), 0.24, 2.1)
    drawTrail(S.lastGoalReplay.predTrail or {}, Color3.fromRGB(255, 65, 55), 0.18, 2.3)
    if S.lastGoalReplay.keeperPos then
        drawPart(S.lastGoalReplay.keeperPos, nil, Vector3.new(2.8, 2.8, 2.8), Color3.fromRGB(60, 255, 110), 0.12, Enum.PartType.Ball)
    end

    task.delay(6.5, function()
        if myToken == S.replayToken and folder and folder.Parent then folder:Destroy() end
    end)
    return true
end

local function detectExactFieldTopY()
    local fieldFolder = workspace:FindFirstChild("Field")
    local mainField = fieldFolder and fieldFolder:FindFirstChild("Field")
    if mainField and mainField:IsA("BasePart") then
        return mainField.Position.Y + (mainField.Size.Y * 0.5)
    end
    return nil
end

local function collectGoalParts()
    local goalLines, fallbackGoals = {}, {}
    local function scanContainer(container)
        if not container then return end
        for _, obj in ipairs(container:GetDescendants()) do
            if obj:IsA("BasePart") then
                local n = string.lower(obj.Name)
                local isIgnored = string.find(n, "area") or string.find(n, "box") or string.find(n, "penalty")
                    or string.find(n, "zone") or string.find(n, "cam") or string.find(n, "effect") or (string.find(n, "line") and n ~= "goalline")
                if not isIgnored then
                    if n == "goalline" then
                        table.insert(goalLines, obj)
                    elseif (n == "goal" or n == "goalhitbox" or n == "net" or string.find(n, "goalnet"))
                        and obj.Size.Magnitude > 14 and obj.Size.Magnitude < 120 then
                        table.insert(fallbackGoals, obj)
                    end
                end
            end
        end
    end

    local fieldFolder = workspace:FindFirstChild("Field")
    if fieldFolder then scanContainer(fieldFolder) end
    if #goalLines == 0 and #fallbackGoals == 0 then scanContainer(workspace) end
    return (#goalLines >= 1) and goalLines or fallbackGoals
end

local function detectNearestGoal(root, forceLock)
    if not root then return end
    local exactTop = detectExactFieldTopY()
    if exactTop then
        S.cachedPitchFloorY = exactTop
        S.hasExactPitchFloor = true
    else
        S.hasExactPitchFloor = false
    end

    local pool = collectGoalParts()
    local bestGoal, bestDist = nil, math.huge
    for _, g in ipairs(pool) do
        local d = (g.Position - root.Position).Magnitude
        if d < bestDist then bestDist, bestGoal = d, g end
    end

    if bestGoal and not forceLock and bestDist > 115 then return end

    if bestGoal then
        local gRight = Vector3.new(bestGoal.CFrame.RightVector.X, 0, bestGoal.CFrame.RightVector.Z)
        local gLook = Vector3.new(bestGoal.CFrame.LookVector.X, 0, bestGoal.CFrame.LookVector.Z)
        gRight = (gRight.Magnitude > 0.05) and gRight.Unit or Vector3.new(1, 0, 0)
        gLook = (gLook.Magnitude > 0.05) and gLook.Unit or Vector3.new(0, 0, 1)
        local perpAxis = (bestGoal.Size.X >= bestGoal.Size.Z) and gLook or gRight

        local oppositeGoal, bestOppScore = nil, -math.huge
        for _, g in ipairs(pool) do
            if g ~= bestGoal then
                local diff = Vector3.new(g.Position.X - bestGoal.Position.X, 0, g.Position.Z - bestGoal.Position.Z)
                local d = diff.Magnitude
                if d >= 140 and d <= 390 then
                    local align = math.abs(diff.Unit:Dot(perpAxis))
                    if align > 0.85 then
                        local score = align * 100 - math.abs(d - 280) * 0.1
                        if score > bestOppScore then bestOppScore, oppositeGoal = score, g end
                    end
                end
            end
        end

        local toField
        if oppositeGoal then
            toField = Vector3.new(oppositeGoal.Position.X - bestGoal.Position.X, 0, oppositeGoal.Position.Z - bestGoal.Position.Z).Unit
        else
            local fieldFolder = workspace:FindFirstChild("Field")
            local mainField = fieldFolder and fieldFolder:FindFirstChild("Field")
            local fieldCenter = (mainField and mainField:IsA("BasePart")) and mainField.Position or Vector3.new(0, bestGoal.Position.Y, 0)
            local toCenter = Vector3.new(fieldCenter.X - bestGoal.Position.X, 0, fieldCenter.Z - bestGoal.Position.Z)
            local toKeeper = Vector3.new(root.Position.X - bestGoal.Position.X, 0, root.Position.Z - bestGoal.Position.Z)
            if toCenter.Magnitude > 5 then
                toField = (perpAxis:Dot(toCenter) >= 0) and perpAxis or -perpAxis
            elseif toKeeper.Magnitude > 2.5 then
                toField = (perpAxis:Dot(toKeeper) >= 0) and perpAxis or -perpAxis
            else
                local cam = workspace.CurrentCamera
                local camFlat = cam and Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z) or perpAxis
                toField = (perpAxis:Dot(camFlat) >= 0) and perpAxis or -perpAxis
            end
        end

        S.myGoalPos = bestGoal.Position
        S.goalLockedOnce = true
        S.goalNormal = toField
        S.goalRight = S.goalNormal:Cross(Vector3.new(0, 1, 0)).Unit

        if string.lower(bestGoal.Name) == "goalline" then
            S.goalLineOffset = 1.45
            if not exactTop then S.cachedPitchFloorY = bestGoal.Position.Y end
        else
            local depthProj = math.abs(bestGoal.CFrame.LookVector:Dot(toField)) * bestGoal.Size.Z
                + math.abs(bestGoal.CFrame.RightVector:Dot(toField)) * bestGoal.Size.X
            S.goalLineOffset = math.clamp(depthProj * 0.45, 1.5, 4.2)
        end

        local widthProj = math.abs(bestGoal.CFrame.RightVector:Dot(S.goalRight)) * bestGoal.Size.X
            + math.abs(bestGoal.CFrame.LookVector:Dot(S.goalRight)) * bestGoal.Size.Z
        local realHalfWidth = math.max(24.8, (widthProj * 0.5) + 2.5)
        Config.GoalHalfWidth = realHalfWidth
        Config.CurvedGoalHalfWidth = realHalfWidth + 12.8
        return
    end

    local forward = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
    S.myGoalPos = root.Position
    S.goalNormal = (forward.Magnitude > 0.05) and forward.Unit or Vector3.new(1, 0, 0)
    S.goalRight = S.goalNormal:Cross(Vector3.new(0, 1, 0)).Unit
    S.goalLineOffset = 0.6
    Config.GoalHalfWidth = 25.2
    Config.CurvedGoalHalfWidth = 38.0
end

if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
    detectNearestGoal(player.Character.HumanoidRootPart, true)
end

-- =========================================================================
-- SISTEMA ANTI-GHOSTING (POSE HORIZONTAL EN DIVE + 4 HORIZONTES + TRIPLE PULSO)
-- =========================================================================
local function getCachedPing(now)
    if now >= S.nextPingCheck then
        S.nextPingCheck = now + 0.25
        pcall(function() S.cachedPing = math.clamp(player:GetNetworkPing(), 0.02, 0.35) end)
    end
    return S.cachedPing
end

local function segmentToSegmentDist(p1, q1, p2, q2)
    local d1, d2, r = q1 - p1, q2 - p2, p1 - p2
    local a, e, f = d1:Dot(d1), d2:Dot(d2), d2:Dot(r)
    local s, t
    if a <= 0.0001 and e <= 0.0001 then return r.Magnitude end
    if a <= 0.0001 then
        s, t = 0, math.clamp(f / e, 0, 1)
    else
        local c = d1:Dot(r)
        if e <= 0.0001 then
            t, s = 0, math.clamp(-c / a, 0, 1)
        else
            local b = d1:Dot(d2)
            local denom = a * e - b * b
            s = (denom ~= 0) and math.clamp((b * f - c * e) / denom, 0, 1) or 0
            t = (b * s + f) / e
            if t < 0 then t, s = 0, math.clamp(-c / a, 0, 1)
            elseif t > 1 then t, s = 1, math.clamp((b - c) / a, 0, 1) end
        end
    end
    return ((p1 + d1 * s) - (p2 + d2 * t)).Magnitude
end

local function getAllBallTouchParts(ball, now)
    if not ball then
        S.cachedBallParts, S.cachedBallRef = {}, nil
        return S.cachedBallParts
    end
    if ball ~= S.cachedBallRef or now >= S.nextBallScanClock then
        S.cachedBallRef = ball
        S.nextBallScanClock = now + 0.16
        local parts, seen = {}, {}
        local function addPart(p)
            if p and p:IsA("BasePart") and not seen[p] then
                seen[p] = true
                table.insert(parts, p)
            end
        end
        addPart(ball)
        for _, desc in ipairs(ball:GetDescendants()) do
            if desc:IsA("BasePart") then addPart(desc)
            elseif desc:IsA("TouchTransmitter") and desc.Parent and desc.Parent:IsA("BasePart") then addPart(desc.Parent) end
        end
        S.cachedBallParts = parts
    end
    return S.cachedBallParts
end

local function ensureAntiGhostPart(char, root, partName, useDynamicWeld)
    local p = char:FindFirstChild(partName)
    if not p then
        p = Instance.new("Part")
        p.Name = partName; p.Transparency = 1; p.CanCollide = false; p.CanQuery = false; p.CanTouch = true
        p.Massless = true; p.CastShadow = false; p.CFrame = root.CFrame; p.Parent = char
        local weld = Instance.new(useDynamicWeld and "Weld" or "WeldConstraint")
        if useDynamicWeld then weld.Name = "BLR_DynamicWeld" end
        weld.Part0 = root; weld.Part1 = p; weld.Parent = p
    end
    p.Transparency = 1; p.CanTouch = true
    return p
end

local function fireTouchBatchBidirectional(partsList, ballParts, pulseCount)
    if typeof(firetouchinterest) ~= "function" or #ballParts == 0 then return end
    local pulses = pulseCount or 2
    pcall(function()
        for _, tp in ipairs(partsList) do
            if tp and tp.Parent and tp:IsA("BasePart") then
                tp.CanTouch = true
                for _, bt in ipairs(ballParts) do
                    if bt and bt.Parent then
                        bt.CanTouch = true
                        for _ = 1, pulses do
                            firetouchinterest(tp, bt, 0)
                            firetouchinterest(tp, bt, 1)
                        end
                    end
                end
            end
        end
    end)
end

local function checkVirtualBarrierCrossing(pA, pB, rootPos, predictedTargetPos, isActionActive, isAerialAction, isAwkThreat)
    local targetYShift = predictedTargetPos and math.clamp(predictedTargetPos.Y - rootPos.Y, 1.0, 16.0) or (isAerialAction and 7.5 or 2.0)
    local barrierCenter = rootPos + (S.goalNormal * (isActionActive and 4.2 or 2.2)) + Vector3.new(0, targetYShift * 0.55, 0)
    local dA = (pA - barrierCenter):Dot(S.goalNormal)
    local dB = (pB - barrierCenter):Dot(S.goalNormal)
    local halfDepth = isActionActive and (isAwkThreat and 23.0 or 20.5) or 13.0
    if (dA >= -halfDepth and dB <= halfDepth) or (dB >= -halfDepth and dA <= halfDepth) then
        local denom = math.abs(dA - dB)
        local alpha = (denom > 0.001) and math.clamp(math.abs(dA) / denom, 0, 1) or 0.5
        local hitPt = pA:Lerp(pB, alpha)
        local latOff = math.abs((hitPt - barrierCenter):Dot(S.goalRight))
        local vertOff = math.abs(hitPt.Y - barrierCenter.Y)
        local maxLat = isActionActive and (isAwkThreat and 37.0 or 34.5) or 22.0
        local maxVert = isActionActive and (isAerialAction and 35.0 or 29.0) or 21.0
        return (latOff <= maxLat) and (vertOff <= maxVert)
    end
    return false
end

-- Una sola acción por remate, aunque la predicción cambie de identificador.
local Shot = {}

function Shot.resetFlight(now)
    S.flightSamples, S.measuredGravY = {}, nil
    S.measuredCurveOmega, S.measuredCurveLateralAccel, S.curvePersistenceFactor = 0, Vector3.zero, 1
    S.lastHighBounceClock, S.lastGrassBounceResetClock = 0, 0
    S.sideStart, S.shotFlightFrames, Shot.lastTurn = now, 0, nil
end

function Shot.bind(ball, now)
    Shot.resetFlight(now)
    Shot.heldAt, Shot.near, Shot.motion, Shot.readVelocity=nil,nil,nil,nil
    S.trackedFootball, S.wasInShotFlight, S.activeKickOriginPos = ball, false, nil
    S.prevCarrierModel, S.prevCarrierTick, S.prevWasCarried, S.prevOnPlayer = nil, 0, false, false
    S.prevCarrierDist, S.prevHorizCarrierDist, S.lastSepRate, S.feintConfirmFrames = nil, nil, 0, 0
    S.ballStationarySince, S.ballStationaryAnchor, S.wasPenaltySetPiece = 0, nil, false
    S.lastKickClock, S.lastBallVfxScan, S.cachedBallHasVfx = -math.huge, -math.huge, false
    S.lastKickOriginTime, S.lastShotNumber = nil, nil
    S.lastAntiGhostBallPos, S.lastAntiGhostBallTick = nil, 0
    S.lastPredTargetPos = nil
    Shot.fresh, Shot.kickAt, Shot.control, Shot.pause, Shot.wasHeld = true, nil, nil, nil, false
end

local function reserveDive(now, kind)
    S.spentAt, S.spentBall = now, S.trackedFootball
    S.actedShotId, S.diveCommittedShotId = S.currentShotId, S.currentShotId
    Shot.control, Shot.pause, Shot.ready, Shot.kickAt, Shot.heldAt = nil, nil, nil, nil, nil
    Shot.minDepth = (S.spentBall.Position-S.myGoalPos):Dot(S.goalNormal)-S.goalLineOffset
    Shot.lastBlock,Shot.finishBy=nil,nil
    Shot.action = {start=now, id=S.currentShotId, seq=S.diveSequenceId, kind=kind}
    pushDiagFrame(now,"ACTION",string.format("[ACCIÓN #%d] %s | %s",S.currentShotId,kind,S.lastStateTag),true)
end

function Shot.pressQ()
    local a=Shot.action
    if not a or a.seq~=S.diveSequenceId or a.qAt or a.id~=S.currentShotId or not S.spentAt then return false end
    a.qAt=os.clock()
    a.sent=sendKey(Enum.KeyCode.Q,true)
    pushDiagFrame(a.qAt,"KEY",string.format("[Q #%d] %s | +%.0f ms desde la acción",
        a.id,a.sent and "enviada localmente" or "falló el envío",(a.qAt-a.start)*1000),true)
    return a.sent
end

local function rearmDive()
    S.spentAt, S.spentBall, Shot.action = nil, nil, nil
    S.actedShotId, S.diveCommittedShotId = -1, -1
    Shot.control, Shot.pause, Shot.ready, Shot.kickAt, Shot.heldAt = nil, nil, nil, nil, nil
end

-- Distinguir la recuperación de la pelota de un cambio de curva o un rebote.
-- La evidencia se reúne ANTES de la siguiente salida, sin espera fija al rematar.
local function checkNextShot(ball, now, tag, carrier, newKick, released)
    if not S.spentAt then return end
    local age=now-S.spentAt
    local pos=ball.Position
    local depth=(pos-S.myGoalPos):Dot(S.goalNormal)-S.goalLineOffset
    local vel=ball.AssemblyLinearVelocity
    local near=carrier and (pos-carrier.Position).Magnitude<=7.5
    local attached=tag=="CARRIED" and (S.prevOnPlayer or ball:FindFirstChildWhichIsA("WeldConstraint")
        or ball:FindFirstChildWhichIsA("Motor6D"))
    if tag=="SELF_PLAY" then
        rearmDive()
        return
    end
    Shot.minDepth=math.min(Shot.minDepth or depth,depth)
    if newKick and age>0.28 and (near or depth>Shot.minDepth+5 or S.lastAnalyzedShotId==S.actedShotId) then
        Shot.kickAt=now
    end
    if not released then
        local control=near and (tag=="CHARGING" or tag=="CARRIED" or tag=="CARRIER_HOLD"
            or string.sub(tag,1,5)=="FEINT")
        if attached then
            Shot.heldAt=Shot.heldAt or now
            if now-Shot.heldAt>=0.04 then Shot.ready="posesión" end
        else
            Shot.heldAt=nil
        end
        if control and (vel-carrier.AssemblyLinearVelocity).Magnitude<24 then
            local prev=Shot.control
            if not prev or prev.carrier~=carrier or now-prev.t>0.09 then
                prev={carrier=carrier,start=now,t=now}
                Shot.control=prev
            end
            prev.t=now
            if now-prev.start>=0.065 then Shot.ready="control del rival" end
        else
            Shot.control=nil
        end
        -- Una réplica congelada durante el vuelo no es una posesión nueva.
        if vel.Magnitude<3 and depth>5 then
            local p=Shot.pause
            if not p or now-p.t>0.10 or (pos-p.pos).Magnitude>0.65 then
                p={pos=pos,start=now,t=now}
                Shot.pause=p
            end
            p.t=now
            if now-p.start>0.18 and (near or depth>Shot.minDepth+6) then Shot.ready="balón parado" end
        else
            Shot.pause=nil
        end
        if vel:Dot(S.goalNormal)>12 and depth>=Shot.minDepth+10 and depth>=15 then
            Shot.ready="despeje"
        end
        return
    end
    Shot.control, Shot.pause, Shot.heldAt=nil,nil,nil
    local reason=Shot.ready
    if tag=="PENALTY_0MS" then reason="balón parado"
    elseif Shot.kickAt and now-Shot.kickAt<=0.20 then reason="nuevo golpeo"
    elseif ball~=S.spentBall and (age>0.60 or near or depth>Shot.minDepth+8) then reason="cambio de balón"
    elseif age>0.45 and depth>=Shot.minDepth+12 and (near or depth>=24) then reason="nuevo origen"
    elseif age>0.50 and S.lastAnalyzedShotId==S.actedShotId and depth>8 then reason="tras cruce" end
    if not reason or depth<=0 then return end
    pushDiagFrame(now,"NEW",string.format("[NUEVA JUGADA] %s | %.0f ms desde la anterior",reason,age*1000),true)
    rearmDive()
    S.wasInShotFlight, S.goalScoredPauseUntil=false,0
    S.activeKickOriginPos=pos
    Shot.resetFlight(now)
end

local function syncAntiGhostHitboxAndTouch(char, root, ball, predictedTargetPos, isActionActive, isPointBlankAction, isAerialAction, isAwkThreat, diveSideSign, inOwnZone, now, allowEmergency)
    if not char or not root then return end
    if not Config.AntiGhostEnabled or not Config.Enabled or not inOwnZone then
        clearAntiGhostParts(char, true)
        S.lastAntiGhostBallPos, S.lastAntiGhostBallTick = nil, 0
        return
    end

    local nativeHb = char:FindFirstChild("Hitbox")
    if nativeHb and nativeHb:IsA("BasePart") then
        if not S.origCharHitboxSize then S.origCharHitboxSize = nativeHb.Size end
        nativeHb.CanTouch = true
        if Config.StealthHitbox or not Config.NativeHitboxBoost then
            restoreNativeCharHitbox(char)
        else
            local baseW = isActionActive
                and math.clamp(Config.NativeHitboxSize + (isAwkThreat and 5.0 or 4.0), 14.0, 28.0)
                or math.clamp(Config.NativeHitboxSize * 0.90, 10.0, 19.0)
            local baseH = isActionActive
                and math.clamp(baseW + (isAerialAction and 7.5 or 4.5), 16.0, 30.0)
                or math.clamp(baseW + 2.5, 11.5, 21.0)
            nativeHb.Size = Vector3.new(baseW, baseH, baseW)
        end
    end

    local coreHb, barrierHb, reachHb = nil, nil, nil
    if Config.StealthHitbox then
        clearAntiGhostParts(char, false)
    else
        coreHb = ensureAntiGhostPart(char, root, "BLR_GK_AntiGhostHitbox", false)
        local baseDim = math.clamp(Config.AntiGhostRadius * 0.96, 18.0, 36.0)
        local actionDim = math.clamp(Config.AntiGhostRadius + 7.0, 28.0, 50.0)
        local bonusDim = ((isPointBlankAction or isAerialAction) and 9.0 or 0) + (isAwkThreat and 6.0 or 0)
        local cubeSize = isActionActive and (actionDim + bonusDim) or baseDim
        coreHb.Size = Vector3.new(cubeSize, cubeSize + 7.0, cubeSize)

        if Config.AntiGhostBarrier then
            barrierHb = ensureAntiGhostPart(char, root, "BLR_GK_AntiGhostBarrier", true)
            barrierHb.Size = Vector3.new(
                isActionActive and (cubeSize * 1.95) or (baseDim * 1.50),
                isActionActive and (cubeSize * 2.15) or (baseDim * 1.55),
                isActionActive and (isAwkThreat and 30.0 or 26.0) or 17.0
            )
            local dynWeld = barrierHb:FindFirstChild("BLR_DynamicWeld")
            if dynWeld and dynWeld:IsA("Weld") then
                local upShift = isAerialAction and Vector3.new(0, 6.0, 0) or Vector3.new(0, 1.8, 0)
                local forwardOffset = (S.goalNormal * (isActionActive and 3.0 or 1.6)) + upShift
                local barrierCF = CFrame.lookAt(root.Position + forwardOffset, root.Position + forwardOffset + S.goalNormal)
                dynWeld.C0 = root.CFrame:ToObjectSpace(barrierCF)
                dynWeld.C1 = CFrame.new()
            end
        else
            local oldB = char:FindFirstChild("BLR_GK_AntiGhostBarrier")
            if oldB then oldB:Destroy() end
        end

        if Config.AntiGhostReachExtender and isActionActive then
            reachHb = ensureAntiGhostPart(char, root, "BLR_GK_DiveReachExtender", true)
            local reachTarget = predictedTargetPos or S.activeDiveTargetPos or (root.Position + S.goalRight * ((diveSideSign or 0) * 13.5) + Vector3.new(0, isAerialAction and 9.5 or 1.5, 0))
            local toReach = reachTarget - root.Position
            local reachDist = math.clamp(toReach.Magnitude, 0, 28.0)
            local reachCenter = (reachDist > 0.4) and (root.Position + toReach.Unit * math.min(reachDist * 0.78, 15.0)) or (root.Position + S.goalRight * ((diveSideSign or 0) * 7.5))
            reachHb.Size = Vector3.new(24.0, isAerialAction and 28.5 or 20.5, 25.0)
            local rWeld = reachHb:FindFirstChild("BLR_DynamicWeld")
            if rWeld and rWeld:IsA("Weld") then
                local reachCF = CFrame.lookAt(reachCenter, reachCenter + S.goalNormal)
                rWeld.C0 = root.CFrame:ToObjectSpace(reachCF)
                rWeld.C1 = CFrame.new()
            end
        else
            local oldR = char:FindFirstChild("BLR_GK_DiveReachExtender")
            if oldR then oldR:Destroy() end
        end
    end

    if not ball or not ball:IsA("BasePart") then
        S.lastAntiGhostBallPos, S.lastAntiGhostBallTick = nil, 0
        return
    end

    local currBallPos = ball.Position
    local prevPos = S.lastAntiGhostBallPos
    local agDt = (S.lastAntiGhostBallTick > 0) and (now - S.lastAntiGhostBallTick) or 0
    if not prevPos or (currBallPos - prevPos).Magnitude > 240 or agDt > 0.14 then prevPos = currBallPos end
    local frameDisp = currBallPos - prevPos
    local ping = getCachedPing(now)
    local ballVel = ball.AssemblyLinearVelocity
    local effectiveAGVel = (agDt >= 0.004 and agDt <= 0.10 and frameDisp.Magnitude > 2.0 and ballVel.Magnitude < 25)
        and (frameDisp / agDt) or ballVel
    if S.lastAntiGhostBallTick == 0 or agDt >= 0.004 then
        S.lastAntiGhostBallPos, S.lastAntiGhostBallTick = currBallPos, now
    end

    -- 4 horizontes de compensación de ping para evitar ghosting en tiros rasos y altos
    local h1Pos = currBallPos + effectiveAGVel * math.clamp(ping * 0.65 + 0.035, 0.045, 0.22)
    local h2Pos = currBallPos + effectiveAGVel * math.clamp(ping * 1.40 + 0.085, 0.095, 0.38)
    local h3Pos = currBallPos + effectiveAGVel * math.clamp(ping * 2.35 + 0.175, 0.180, 0.56)

    local feetBasePos = root.Position - Vector3.new(0, 2.2, 0)
    local headTopPos = root.Position + Vector3.new(0, isAerialAction and 6.2 or 2.8, 0)
    -- Extensión lateral real de brazos y cuerpo durante el dive horizontal
    local diveExtPos = root.Position
        + S.goalRight * ((diveSideSign or 0) * (isActionActive and 11.5 or 3.5))
        + S.goalNormal * (isActionActive and 3.5 or 1.5)
        + Vector3.new(0, isAerialAction and 4.2 or 0.6, 0)
    local aimReach = predictedTargetPos or S.activeDiveTargetPos
    local handsReachPos = aimReach
        or (root.Position + S.goalRight * ((diveSideSign or 0) * (isActionActive and 18.5 or 4.5))
            + S.goalNormal * (isActionActive and 4.4 or 1.8)
            + Vector3.new(0, isAerialAction and 11.5 or 1.8, 0))
    local topHandsPos = handsReachPos + Vector3.new(0, (isAerialAction or (aimReach and aimReach.Y > root.Position.Y + 3.5)) and 4.2 or 2.0, 0)

    local minDist = math.min(
        segmentToSegmentDist(prevPos, currBallPos, feetBasePos, headTopPos),
        segmentToSegmentDist(prevPos, currBallPos, root.Position, diveExtPos),
        segmentToSegmentDist(prevPos, currBallPos, feetBasePos, topHandsPos),
        segmentToSegmentDist(currBallPos, h1Pos, root.Position, diveExtPos),
        segmentToSegmentDist(currBallPos, h1Pos, feetBasePos, topHandsPos),
        segmentToSegmentDist(h1Pos, h2Pos, feetBasePos, topHandsPos),
        segmentToSegmentDist(h2Pos, h3Pos, feetBasePos, topHandsPos),
        (currBallPos - root.Position).Magnitude,
        (currBallPos - diveExtPos).Magnitude,
        (currBallPos - handsReachPos).Magnitude,
        (h1Pos - handsReachPos).Magnitude,
        (h2Pos - handsReachPos).Magnitude
    )

    local virtualBarrierHit = Config.AntiGhostBarrier and (
        checkVirtualBarrierCrossing(prevPos, currBallPos, root.Position, aimReach, isActionActive, isAerialAction, isAwkThreat)
        or checkVirtualBarrierCrossing(currBallPos, h1Pos, root.Position, aimReach, isActionActive, isAerialAction, isAwkThreat)
        or checkVirtualBarrierCrossing(h1Pos, h2Pos, root.Position, aimReach, isActionActive, isAerialAction, isAwkThreat)
        or checkVirtualBarrierCrossing(h2Pos, h3Pos, root.Position, aimReach, isActionActive, isAerialAction, isAwkThreat)
    )

    local hasActiveThreat = isActionActive or (aimReach ~= nil)
    local captureRadius = hasActiveThreat
        and (Config.AntiGhostRadius + (isPointBlankAction and 16.0 or 14.0) + (isAerialAction and 6.5 or 0) + (isAwkThreat and 9.0 or 0))
        or (Config.AntiGhostRadius * 1.25)

    if minDist <= captureRadius or virtualBarrierHit then
        -- Sincronización de emergencia con Q si un tiro amenazante cruza a <= 26 studs y aún no se ha activado el dive
        if allowEmergency and not S.spentAt and Config.AntiGhostAutoQSync and Config.AutoDive and aimReach ~= nil
            and not isActionActive and effectiveAGVel:Dot(-S.goalNormal) > 16.0
            and (currBallPos - root.Position).Magnitude <= 26.0
            and (now - S.lastEmergencyDiveClock) >= 0.45 then
            S.diveSequenceId += 1
            reserveDive(now,"Q de emergencia")
            local emergencySeq=S.diveSequenceId
            S.lastActionClock=now
            S.diveLockedUntil, S.postDiveLockUntil=now+0.28, now+0.28
            S.lastEmergencyDiveClock = now
            local emLat = (aimReach - root.Position):Dot(S.goalRight)
            local emSide = (emLat >= 0) and 1 or -1
            if math.abs(emLat) > 0.25 then
                pressScriptDirKey(S.goalRight * emSide)
            end
            Shot.pressQ()
            task.delay(0.28, function()
                if emergencySeq==S.diveSequenceId and not S.isDiving then
                    sendKey(Enum.KeyCode.Q, false)
                    releaseScriptDirKey()
                end
            end)
        end

        local isFirstContact = (now - S.lastAntiGhostContactClock) > 0.14
        local minBurstInterval = (hasActiveThreat or effectiveAGVel.Magnitude >= 36) and 0.002 or 0.009
        if isFirstContact or (now - S.lastTouchBurstClock) >= minBurstInterval then
            S.lastAntiGhostContactClock = now
            S.lastTouchBurstClock = now

            if typeof(firetouchinterest) == "function" then
                local pulseCount = hasActiveThreat and 3 or 2
                fireTouchBatchBidirectional({
                    nativeHb,
                    char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"),
                    char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm"),
                    char:FindFirstChild("RightLowerArm"),
                    char:FindFirstChild("LeftLowerArm"),
                    char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"),
                    char:FindFirstChild("LowerTorso"),
                    char:FindFirstChild("Head"),
                    root,
                    coreHb,
                    barrierHb,
                    reachHb,
                }, getAllBallTouchParts(ball, now), pulseCount)
            end
        end
    end
end

local function makeVisualPart(name, shape, size, color)
    local p = Instance.new("Part")
    p.Name = name
    if shape then p.Shape = shape end
    p.Size = size; p.Material = Enum.Material.Neon; p.Color = color
    p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
    p.Transparency = 1; p.Parent = workspace
    return p
end

local V = {
    predMarker = makeVisualPart("BLR_PredMarker", Enum.PartType.Ball, Vector3.new(2.5, 2.5, 2.5), Color3.fromRGB(255, 45, 65)),
    predLine   = makeVisualPart("BLR_PredLine", nil, Vector3.new(0.22, 0.22, 1), Color3.fromRGB(255, 45, 65)),
    aimLine    = makeVisualPart("BLR_AttackerAimLine", nil, Vector3.new(0.14, 0.14, 1), Color3.fromRGB(255, 130, 35)),
    aimMarker  = makeVisualPart("BLR_AttackerAimMarker", Enum.PartType.Ball, Vector3.new(1.55, 1.55, 1.55), Color3.fromRGB(255, 130, 35)),
    aimAxisX   = makeVisualPart("BLR_AimAxisX", nil, Vector3.new(3.4, 0.12, 0.12), Color3.fromRGB(255, 75, 75)),
    aimAxisY   = makeVisualPart("BLR_AimAxisY", nil, Vector3.new(0.12, 3.4, 0.12), Color3.fromRGB(80, 255, 115)),
    aimAxisZ   = makeVisualPart("BLR_AimAxisZ", nil, Vector3.new(0.12, 0.12, 3.4), Color3.fromRGB(75, 175, 255)),
}

V.aimBillboard = Instance.new("BillboardGui")
V.aimBillboard.Name = "BLR_AimXYZTag"
V.aimBillboard.Size = UDim2.new(0, 210, 0, 44)
V.aimBillboard.StudsOffset = Vector3.new(0, 2.5, 0)
V.aimBillboard.AlwaysOnTop = true
V.aimBillboard.Enabled = false
V.aimBillboard.Parent = V.aimMarker

V.aimTagLabel = Instance.new("TextLabel")
V.aimTagLabel.Size = UDim2.new(1, 0, 1, 0)
V.aimTagLabel.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
V.aimTagLabel.BackgroundTransparency = 0.22
V.aimTagLabel.TextColor3 = Color3.fromRGB(255, 210, 120)
V.aimTagLabel.Font = Enum.Font.Code
V.aimTagLabel.TextSize = 11
V.aimTagLabel.Text = "MIRA XYZ: 0, 0, 0"
V.aimTagLabel.Parent = V.aimBillboard
Instance.new("UICorner", V.aimTagLabel).CornerRadius = UDim.new(0, 5)

local function hideVisuals()
    V.predMarker.Transparency = 1
    V.predLine.Transparency = 1
end

local function hideAttackerAimVisuals()
    V.aimLine.Transparency = 1
    V.aimMarker.Transparency = 1
    V.aimAxisX.Transparency = 1
    V.aimAxisY.Transparency = 1
    V.aimAxisZ.Transparency = 1
    V.aimBillboard.Enabled = false
end

local function updateVisualIndicators(fromPos, targetPos, color)
    if not Config.ShowVisuals or not Config.Enabled then hideVisuals(); return end
    V.predMarker.Position = targetPos; V.predMarker.Color = color; V.predMarker.Transparency = 0.14
    local diff = targetPos - fromPos
    if diff.Magnitude > 1.2 then
        V.predLine.Size = Vector3.new(0.22, 0.22, diff.Magnitude)
        V.predLine.CFrame = CFrame.lookAt((fromPos + targetPos) * 0.5, targetPos)
        V.predLine.Color = color; V.predLine.Transparency = 0.42
    else
        V.predLine.Transparency = 1
    end
end

local function updateAttackerAimVisuals(originPos, endPos, targetXYZ, onGoalFrame, lookingAtGoalSide, attackerName, profileInfo)
    if not Config.ShowAttackerAim or not Config.Enabled then hideAttackerAimVisuals(); return end
    local isAwk = profileInfo and profileInfo.isAwakened
    local color = isAwk and Color3.fromRGB(255, 45, 200)
        or (onGoalFrame and Color3.fromRGB(255, 115, 30)
        or (lookingAtGoalSide and Color3.fromRGB(0, 215, 255) or Color3.fromRGB(150, 165, 190)))

    local diff = endPos - originPos
    if diff.Magnitude > 1.0 then
        V.aimLine.Size = Vector3.new(0.14, 0.14, diff.Magnitude)
        V.aimLine.CFrame = CFrame.lookAt((originPos + endPos) * 0.5, endPos)
        V.aimLine.Color = color; V.aimLine.Transparency = (onGoalFrame or isAwk) and 0.22 or 0.48
    else
        V.aimLine.Transparency = 1
    end

    local pt = targetXYZ or endPos
    local trans = (onGoalFrame or isAwk) and 0.12 or 0.45
    V.aimMarker.Position = pt; V.aimMarker.Color = color; V.aimMarker.Transparency = (onGoalFrame or isAwk) and 0.14 or 0.42
    V.aimAxisX.Position = pt; V.aimAxisY.Position = pt; V.aimAxisZ.Position = pt
    V.aimAxisX.Transparency = trans; V.aimAxisY.Transparency = trans; V.aimAxisZ.Transparency = trans

    V.aimBillboard.Enabled = true
    V.aimTagLabel.TextColor3 = color
    V.aimTagLabel.Text = string.format("%s%s\nEst:%s | Flw:%s [%s]",
        attackerName or "ATACANTE", isAwk and " [AWK!]" or "",
        profileInfo and profileInfo.style or "?", profileInfo and profileInfo.flow or "?", profileInfo and profileInfo.trajMode or "")
end

local function doesBallHaveActiveSkillVfx(ball, now)
    if not ball then return false end
    if (now - S.lastBallVfxScan) < 0.045 then return S.cachedBallHasVfx end
    S.lastBallVfxScan = now
    for _, desc in ipairs(ball:GetDescendants()) do
        if (desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Beam")) and desc.Enabled then
            S.cachedBallHasVfx = true
            return true
        end
    end
    S.cachedBallHasVfx = false
    return false
end

local function resolveTrackedAttacker(ball, carrierModel, myChar)
    if carrierModel and carrierModel:IsA("Model") and carrierModel ~= myChar then
        local cRoot = carrierModel:FindFirstChild("HumanoidRootPart")
        local cHum = carrierModel:FindFirstChildOfClass("Humanoid")
        if cRoot and (not cHum or cHum.Health > 0) and (not ball or (cRoot.Position - ball.Position).Magnitude <= 35.0) then
            return carrierModel, cRoot
        end
    end
    if not ball then return nil, nil end

    local kickOwnerId = ball:GetAttribute("KickOwner")
    if typeof(kickOwnerId) == "number" and kickOwnerId > 0 and kickOwnerId ~= player.UserId then
        local ownerPlr = Players:GetPlayerByUserId(kickOwnerId)
        local r = ownerPlr and ownerPlr.Character and ownerPlr.Character ~= myChar and ownerPlr.Character:FindFirstChild("HumanoidRootPart")
        if r then return ownerPlr.Character, r end
    end

    local bestModel, bestRoot, bestDist = nil, nil, 36.0
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player and plr.Character and plr.Character ~= myChar then
            local r = plr.Character:FindFirstChild("HumanoidRootPart")
            local h = plr.Character:FindFirstChildOfClass("Humanoid")
            if r and (not h or h.Health > 0) then
                local d = (r.Position - ball.Position).Magnitude
                if d < bestDist then bestDist, bestModel, bestRoot = d, plr.Character, r end
            end
        end
    end
    return bestModel, bestRoot
end

local PASSIVE_VFX_KEYWORDS = {"flow", "aura", "awak", "awk", "glow", "outline", "highlight", "eye", "hair", "crown", "wing", "cosmetic", "dash", "sprint", "speed", "sweat", "step", "smoke", "foot", "ribbon", "cape", "halo", "idle", "passive"}
local CHARGE_VFX_KEYWORDS  = {"charge", "windup", "shoot", "kick", "volley", "impact", "laser", "cannon", "snipe", "strike", "finisher", "beam", "shot"}

local function hasActiveChargeAttribute(inst)
    if not inst then return false end
    local ok, attrs = pcall(function() return inst:GetAttributes() end)
    if not (ok and type(attrs) == "table") then return false end
    for k, v in pairs(attrs) do
        local lk = string.lower(tostring(k))
        if lk == "charging" or lk == "ischarging" or lk == "kickcharge" or lk == "windup"
            or lk == "shooting" or lk == "isshooting" or lk == "ultshot" or lk == "skillcast" then
            if v == true or (type(v) == "number" and v > 0) or (type(v) == "string" and v ~= "" and string.lower(v) ~= "false" and string.lower(v) ~= "none") then
                return true
            end
        end
    end
    return false
end

local function nameHasAnyKeyword(lowStr, list)
    for _, kw in ipairs(list) do
        if string.find(lowStr, kw, 1, true) then return true end
    end
    return false
end

local function isAttackerChargingSpecial(attackerModel, attackerRoot, ball, distToGoal, now)
    if not attackerModel or not attackerRoot or distToGoal > 185 then return false end
    if attackerRoot.Anchored or (ball and (ball.Anchored or ball.Transparency >= 0.80)) then return true end
    if hasActiveChargeAttribute(attackerModel) or hasActiveChargeAttribute(ball) then return true end

    local rootSpd = attackerRoot.AssemblyLinearVelocity.Magnitude
    if rootSpd > 26.0 then
        S.cachedChargingSpecial = false
        S.lastVfxChargeModel = attackerModel
        return false
    end

    if S.lastVfxChargeModel == attackerModel and (now - S.lastVfxChargeScan) < 0.065 then
        return S.cachedChargingSpecial
    end
    S.lastVfxChargeModel = attackerModel
    S.lastVfxChargeScan = now

    local activeChargeVfx = false
    for _, desc in ipairs(attackerModel:GetDescendants()) do
        if (desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Beam") or desc:IsA("Highlight")) and desc.Enabled then
            local dn = string.lower(desc.Name)
            local pn = desc.Parent and string.lower(desc.Parent.Name) or ""
            if not (nameHasAnyKeyword(dn, PASSIVE_VFX_KEYWORDS) or nameHasAnyKeyword(pn, PASSIVE_VFX_KEYWORDS))
                and (nameHasAnyKeyword(dn, CHARGE_VFX_KEYWORDS) or nameHasAnyKeyword(pn, CHARGE_VFX_KEYWORDS)) then
                activeChargeVfx = true; break
            end
        end
    end

    if not activeChargeVfx and ball and rootSpd < 12.0 then
        for _, desc in ipairs(ball:GetDescendants()) do
            if (desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Beam")) and desc.Enabled then
                local dn = string.lower(desc.Name)
                if not nameHasAnyKeyword(dn, PASSIVE_VFX_KEYWORDS) and nameHasAnyKeyword(dn, CHARGE_VFX_KEYWORDS) then
                    activeChargeVfx = true; break
                end
            end
        end
    end

    S.cachedChargingSpecial = activeChargeVfx
    return activeChargeVfx
end

local function computeAttacker3DAim(attackerModel, attackerRoot, goalCenterLine, grassContactY, now)
    if not attackerModel or not attackerRoot then
        S.prevAttackerHorizDir, S.prevAttackerModel, S.prevAttackerTick, S.smoothedAimLat, S.lastAimTurnRate = nil, nil, 0, nil, 0
        return nil
    end
    if attackerModel ~= S.prevAttackerModel then
        S.prevAttackerModel, S.prevAttackerHorizDir, S.prevAttackerTick, S.smoothedAimLat, S.lastAimTurnRate = attackerModel, nil, 0, nil, 0
    end

    local profileInfo = inspectPlayerStyleFlowAwk(Players:GetPlayerFromCharacter(attackerModel), attackerModel, now)
    local head = attackerModel:FindFirstChild("Head")
    local hrpLook = attackerRoot.CFrame.LookVector
    local headLook = (head and head:IsA("BasePart")) and head.CFrame.LookVector or hrpLook

    local flatHrp = Vector3.new(hrpLook.X, 0, hrpLook.Z)
    local flatHead = Vector3.new(headLook.X, 0, headLook.Z)
    local horizDir = (flatHrp.Magnitude > 0.01) and flatHrp.Unit or Vector3.new(0, 0, 1)
    if flatHead.Magnitude > 0.01 then horizDir = (horizDir * 0.50 + flatHead.Unit * 0.50).Unit end

    local turnRate = S.lastAimTurnRate or 0
    if S.prevAttackerHorizDir and S.prevAttackerTick > 0 then
        local dt = now - S.prevAttackerTick
        if dt >= 0.008 and dt <= 0.14 then
            local sinA = (S.prevAttackerHorizDir.X * horizDir.Z) - (S.prevAttackerHorizDir.Z * horizDir.X)
            local cosA = math.clamp(S.prevAttackerHorizDir:Dot(horizDir), -1, 1)
            turnRate = math.clamp(math.atan2(sinA, cosA) / dt, -9.0, 9.0)
            if math.abs(turnRate) > 2.8 then S.lastFeintSnapClock = now end
            S.prevAttackerHorizDir, S.prevAttackerTick = horizDir, now
        elseif dt > 0.14 then
            turnRate = 0
            S.prevAttackerHorizDir, S.prevAttackerTick = horizDir, now
        end
    else
        turnRate = 0
        S.prevAttackerHorizDir, S.prevAttackerTick = horizDir, now
    end
    S.lastAimTurnRate = turnRate

    local rawPitchY = math.clamp(headLook.Y, -0.42, 0.65)
    local pitchY = (math.abs(rawPitchY) > 0.03) and rawPitchY or 0.06
    local horizScale = math.sqrt(math.max(0.05, 1 - (pitchY * pitchY)))
    local lookDir3D = Vector3.new(horizDir.X * horizScale, pitchY, horizDir.Z * horizScale).Unit

    local originPos = (head and head:IsA("BasePart")) and head.Position or (attackerRoot.Position + Vector3.new(0, 1.5, 0))
    local denom = lookDir3D:Dot(S.goalNormal)
    local lookingAtGoalSide = (denom < -0.14)

    local aimPoint3D, aimLat, onGoalFrame = nil, nil, false
    local rayEndPos = originPos + lookDir3D * 125

    if lookingAtGoalSide then
        local distAlongRay = -((originPos - goalCenterLine):Dot(S.goalNormal)) / denom
        if distAlongRay >= 0 and distAlongRay <= 240 then
            aimPoint3D = originPos + lookDir3D * distAlongRay
            rayEndPos = aimPoint3D
            aimLat = (aimPoint3D - goalCenterLine):Dot(S.goalRight)
            onGoalFrame = (math.abs(aimLat) <= Config.CurvedGoalHalfWidth)
                and (aimPoint3D.Y >= grassContactY - 1.5)
                and (aimPoint3D.Y <= grassContactY + 21.0)
            S.smoothedAimLat = (S.smoothedAimLat == nil) and aimLat or (S.smoothedAimLat + (aimLat - S.smoothedAimLat) * 0.36)
        end
    end

    return {
        model = attackerModel, root = attackerRoot, name = attackerModel.Name, profile = profileInfo,
        originPos = originPos, lookDir3D = lookDir3D, horizDir = horizDir, turnRate = turnRate,
        lookingAtGoalSide = lookingAtGoalSide, aimPoint3D = aimPoint3D, aimLat = aimLat,
        smoothedAimLat = S.smoothedAimLat or aimLat, onGoalFrame = onGoalFrame, rayEndPos = rayEndPos, time = now,
    }
end

-- =========================================================================
-- IA AUTO-REGULADA (ANTI-DIVE PREMATURO CUANDO EL BALÓN AÚN ESTÁ LEJOS)
-- =========================================================================
local function computeSelfRegulatedReactionWindow(currentBallDist, isPenaltySetPiece, isHighShot, absLat, shotSpeed, isPowerOrAwk)
    local pbMaxDist = math.clamp(Config.PointBlankMaxDist, 32.0, 70.0)
    local longStartDist = math.max(pbMaxDist + 14.0, math.clamp(Config.LongRangeStartDist, 64.0, 115.0))
    local pbReaction = math.clamp(Config.PointBlankReaction, 0.35, 2.50)
    local baseLongReaction = math.clamp(Config.LongRangeReaction, 0.35, 1.50)

    local dynamicBonus = (isHighShot and 0.14 or 0.0)
        + ((absLat and absLat > 8.5) and math.clamp((absLat - 8.5) * 0.011, 0.0, 0.14) or 0.0)
        + ((isPowerOrAwk or (shotSpeed and shotSpeed >= 95)) and 0.11 or 0.0)
    local smartLongReaction = math.clamp(baseLongReaction + dynamicBonus, 0.35, 1.30)

    if not Config.AutoRegulateReaction then
        return math.clamp(smartLongReaction + Config.TimingOffset, 0.30, math.max(pbReaction, smartLongReaction)), "MANUAL", (currentBallDist <= pbMaxDist)
    end
    if isPenaltySetPiece or currentBallDist <= pbMaxDist then return pbReaction, "QUEMARROPA", true end
    if currentBallDist >= longStartDist then return smartLongReaction, "LEJOS", false end

    local ratio = math.clamp((currentBallDist - pbMaxDist) / (longStartDist - pbMaxDist), 0.0, 1.0)
    return pbReaction + (smartLongReaction - pbReaction) * math.pow(ratio, 0.70), "MEDIA", false
end

local function evaluateSmartDiveDecision(eta, absLat, targetHeightAboveGrass, isHighShot, shotSpeed, isSoftHighLob, isSpecialSkillShot, isGrassBounceShot, isPointBlank, isPenaltySetPiece, currentBallDist, activeProfile, hasRealCurve, usedOmega, flightFrames, now)
    local isPowerOrAwk = isSpecialSkillShot or (activeProfile and (activeProfile.isAwakened or activeProfile.trajMode == "RECTO_DURO" or activeProfile.trajMode == "TIRO_AWK"))
    local isCurveStyle = activeProfile and (activeProfile.trajMode == "CURVO")
    local autoReactionWindow, zoneBadge, isPbZone = computeSelfRegulatedReactionWindow(
        currentBallDist, isPenaltySetPiece, isHighShot, absLat, shotSpeed, isPowerOrAwk
    )
    local effectivePointBlank = isPointBlank or isPbZone

    local effectiveGap = math.max(0, absLat - 1.8)
    local tTravel = effectiveGap / (isHighShot and 56.0 or 72.0)
    local tAirLift = isHighShot and (0.14 + math.clamp(math.max(0, targetHeightAboveGrass - 4.5) * 0.011, 0.0, 0.14)) or 0.0
    local tNetwork = math.clamp(getCachedPing(now) * 1.25 + 0.045, 0.060, 0.20)
    local userFineTune = math.clamp(Config.TimingOffset, -0.15, 0.25)

    local tCommit = math.max(autoReactionWindow + userFineTune, effectivePointBlank and 0.50 or 0.44)
    local stage1Active = (eta <= tCommit)

    local isFastHighThreat = isPowerOrAwk or (shotSpeed >= 95)
    local baseActionLead = (isHighShot and 0.24 or 0.21) + (isFastHighThreat and 0.09 or ((shotSpeed >= 70) and 0.05 or 0.0))

    local maxPhysCap
    if isSoftHighLob and not isGrassBounceShot then
        maxPhysCap = 0.62
    elseif isHighShot then
        maxPhysCap = isFastHighThreat and 0.80 or 0.70
    else
        maxPhysCap = isFastHighThreat and 0.68 or 0.60
    end

    local farCurveTrim = ((not effectivePointBlank) and (not isFastHighThreat) and (isCurveStyle or hasRealCurve) and currentBallDist >= 60.0) and -0.04 or 0.0
    local rawPhysWindow = math.clamp(tTravel + tAirLift + tNetwork + baseActionLead + userFineTune + farCurveTrim, isHighShot and 0.46 or 0.38, maxPhysCap)

    local effectiveGateEta = Config.AntiEarlyDiveGate and math.min(tCommit, rawPhysWindow) or tCommit

    local curveUncertaintyHold = false
    if not effectivePointBlank and not isFastHighThreat and shotSpeed < 95 and currentBallDist > 56.0 then
        local targetRead = math.clamp(math.floor(Config.CurveReadFrames + 0.5), 1, 6)
        local minFramesToRead = (hasRealCurve or isCurveStyle) and math.max(targetRead, 2) or math.min(targetRead, 2)
        if flightFrames < minFramesToRead and eta > (effectiveGateEta * 0.85) then
            curveUncertaintyHold = true
        end
    end

    local urgencyRatio = effectiveGateEta / math.max(0.04, eta)
    local shouldCommit = stage1Active and (not curveUncertaintyHold) and (eta <= effectiveGateEta or urgencyRatio >= 1.0)
    if effectivePointBlank and eta <= effectiveGateEta then
        shouldCommit = true
    end

    return shouldCommit, tCommit, urgencyRatio, curveUncertaintyHold, zoneBadge, stage1Active, effectiveGateEta
end

-- El balón conserva su propia serie de muestras. Los efectos asociados a él
-- identifican habilidades, pero nunca aportan posiciones ni velocidades.
local function advanceShotSession(originPos, shooterProfile)
    local now = os.clock()
    S.lastAdvanceTick = now
    S.currentShotId += 1
    S.reDiveCountForShot = 0
    S.shotReleaseClock = now
    S.shotFlightFrames = 0
    S.lastHighBounceClock = 0
    S.lastGrassBounceResetClock = 0
    if not S.isDiving then S.upgradedLowToAirThisDive = false end
    S.shotRealTrail, S.lastPredictedTrail, S.lastPredTargetPos = {}, {}, nil
    S.prevGoalDistForShot, S.minGoalDistReachedInShot = math.huge, math.huge
    if shooterProfile then S.lastShooterProfile = shooterProfile end
    if originPos then
        S.shotOriginPos = originPos
        S.shotOriginDist = (originPos - (S.myGoalPos + S.goalNormal * S.goalLineOffset)).Magnitude
    end
end

local function getBallPhysicalCurveAccel(ball)
    local okMass, rawMass = pcall(function() return ball:GetMass() end)
    local mass = math.max((okMass and rawMass) or 1.0, 0.5)
    local totalForce, hasForce = Vector3.zero, false
    local containers = {ball}
    for _, subName in ipairs({"Hitbox", "BALL"}) do
        local sub = ball:FindFirstChild(subName)
        if sub then table.insert(containers, sub) end
    end
    for _, container in ipairs(containers) do
        for _, child in ipairs(container:GetChildren()) do
            if child:IsA("VectorForce") and child.Enabled then
                local f = child.Force
                if child.RelativeTo == Enum.ActuatorRelativeTo.Attachment0 and child.Attachment0 then
                    f = child.Attachment0.WorldCFrame:VectorToWorldSpace(f)
                elseif child.RelativeTo ~= Enum.ActuatorRelativeTo.World then
                    f = ball.CFrame:VectorToWorldSpace(f)
                end
                totalForce += f; hasForce = true
            elseif child:IsA("BodyForce") or child:IsA("BodyThrust") then
                totalForce += child.Force; hasForce = true
            elseif child:IsA("LineForce") and child.Enabled and child.Attachment0 and child.Attachment1 then
                local diff = child.Attachment1.WorldPosition - child.Attachment0.WorldPosition
                if diff.Magnitude > 0.05 then totalForce += diff.Unit * child.Magnitude; hasForce = true end
            end
        end
    end
    return (hasForce and totalForce.Magnitude > 1) and (totalForce / mass) or Vector3.zero
end

local function getBallAngularSpinOmega(ball)
    local spinY = 0
    local av = ball:FindFirstChildWhichIsA("AngularVelocity", true)
    if av and av.Enabled then spinY = av.AngularVelocity.Y
    else
        local bav = ball:FindFirstChildWhichIsA("BodyAngularVelocity", true)
        if bav then spinY = bav.AngularVelocity.Y end
    end
    return (math.abs(spinY) > 1.0) and math.clamp(-spinY * 0.14, -4.5, 4.5) or 0
end

-- =========================================================================
-- DETECCIÓN DE POSESIÓN + LIBERACIÓN 0MS EN TIROS RASOS Y DE ÁREA
-- =========================================================================
local function getWorldLinearVelocity(ball)
    local physVel, hasForceObj = ball.AssemblyLinearVelocity, false
    local bv = ball:FindFirstChildWhichIsA("BodyVelocity", true)
    if bv and bv.Velocity.Magnitude > physVel.Magnitude then
        physVel, hasForceObj = bv.Velocity, true
    end
    local lv = ball:FindFirstChildWhichIsA("LinearVelocity", true)
    if lv and lv.Enabled then
        local lvVec = lv.VectorVelocity
        if lv.RelativeTo == Enum.ActuatorRelativeTo.Attachment0 and lv.Attachment0 then
            lvVec = lv.Attachment0.WorldCFrame:VectorToWorldSpace(lvVec)
        elseif lv.RelativeTo == Enum.ActuatorRelativeTo.Attachment1 and lv.Attachment1 then
            lvVec = lv.Attachment1.WorldCFrame:VectorToWorldSpace(lvVec)
        elseif lv.RelativeTo ~= Enum.ActuatorRelativeTo.World then
            lvVec = ball.CFrame:VectorToWorldSpace(lvVec)
        end
        if lvVec.Magnitude > physVel.Magnitude then
            physVel, hasForceObj = lvVec, true
        end
    end
    return physVel, hasForceObj
end

-- Una sola lectura por paso, compartida por el detector y el predictor.
-- Si hay velocidad física de disparo se conserva incluso en la primera réplica.
-- Sin ella, medir tramos entre posiciones distintas, nunca entre dos callbacks.
function Shot.sampleMotion(ball, now, phys, locked, strike)
    local pos, prev = ball.Position, Shot.motion
    local dt = prev and now-prev.t or 0
    if locked or not prev or dt<0 or dt>0.14 then
        if locked then Shot.motion=nil else Shot.motion={pos=pos,t=now} end
        return phys
    end
    local step = pos-prev.pos
    local normal = S.goalNormal
    if dt>=0.003 and step.Magnitude>=0.035 then
        local velocity = step/dt
        local speed = velocity.Magnitude
        local sample = {pos=pos,t=now}
        Shot.motion = sample
        if speed>=Config.MinShotSpeed and speed<=360 and step.Magnitude<=26
            and -velocity:Dot(normal)>7.5 then
            sample.vel=velocity
            local prior=prev.vel
            local consistent=prior and prior:Dot(velocity)>0.88*prior.Magnitude*speed
                and speed>=prior.Magnitude*0.40 and speed<=prior.Magnitude*2.50
            local depth=(pos-S.myGoalPos):Dot(normal)-S.goalLineOffset
            local urgent=depth>0 and depth<=10 and -velocity:Dot(normal)>=45 and step.Magnitude<5
            if consistent or (strike and step.Magnitude<8) or urgent then
                sample.confirmed, sample.twoSteps=velocity,consistent
            end
        end
    end
    -- Un cambio brusco de posición no debe adelantar la llegada ni invertir el lado.
    local m=Shot.motion
    if m and m.confirmed and now-m.t<=0.045 and -phys:Dot(normal)>-4 then
        -- Se admite una velocidad residual de carrera cuando dos tramos
        -- consecutivos prueban que el balón ya salió mucho más rápido.
        if phys.Magnitude<16 or (phys.Magnitude<=32 and m.twoSteps
            and -m.confirmed:Dot(normal)>math.max(65,phys.Magnitude*2.5)) then
            return m.confirmed
        end
    end
    return phys
end

-- Al pie del rival puede haber un pico lateral o un cambio brusco de altura.
-- Solo las señales ambiguas necesitan otra posición. Conservar una muestra
-- independiente de la réplica anterior y de la velocidad estimada por el juego.
function Shot.nearRelease(ball, carrier, now, phys, best, sepRate, close, explicit)
    local prev=Shot.near
    local delta=ball.Position-carrier.Position
    local rel=phys-carrier.AssemblyLinearVelocity
    local forward=-phys:Dot(S.goalNormal)
    local outward=-rel:Dot(S.goalNormal)
    local burst=forward>=40 and outward>=22 and phys.Magnitude>=54
    local clear=forward>=22 and outward>=13.5
    local verified=false
    if prev and prev.root==carrier and now-prev.at<=0.095 then
        local travel=ball.Position-prev.pos
        local gain=-(delta-prev.delta):Dot(S.goalNormal)
        local dt=now-prev.at
        verified=dt>=0.003 and -travel:Dot(S.goalNormal)>math.max(0.06,dt*10)
            and gain>math.max(0.045,dt*8) and (delta.Magnitude>prev.delta.Magnitude+0.02 or sepRate>=10)
    end
    if not prev or prev.root~=carrier or now-prev.at>0.095 or
        (now-prev.at>=0.003 and (ball.Position-prev.pos).Magnitude>=0.035) then
        Shot.near={at=now,pos=ball.Position,root=carrier,delta=delta}
    end
    -- La carrera y un toque vertical pueden producir una velocidad total grande
    -- sin que el balón se aleje hacia el arco. Medir la ventaja sobre el rival.
    local depth=(ball.Position-S.myGoalPos):Dot(S.goalNormal)-S.goalLineOffset
    local approach=-best:Dot(S.goalNormal)
    local gainSpeed=approach+carrier.AssemblyLinearVelocity:Dot(S.goalNormal)
    local urgent=depth>0 and (depth<=7 or (approach>0 and depth/approach<=0.155))
    local flat=Vector3.new(delta.X,0,delta.Z)
    local running=Vector3.new(carrier.AssemblyLinearVelocity.X,0,carrier.AssemblyLinearVelocity.Z)
    local chase=flat.Magnitude>0.4 and running.Magnitude>=12 and running:Dot(flat.Unit)>running.Magnitude*0.60
    local fast=approach>=65 and gainSpeed>=32
    local flick=best.Y>math.max(25,approach*0.92) and approach<56 and flat.Magnitude<7
        and not (explicit and gainSpeed>=28 and approach>=36)
    local caughtUp=chase and approach<63 and gainSpeed<19 and flat.Magnitude<13
    if best~=phys and Shot.motion and Shot.motion.confirmed and gainSpeed>=14 then
        verified=true
    end
    local softTouch=close and best.Magnitude<65 and approach<48 and gainSpeed<24 and not verified and not explicit
    if not urgent and (caughtUp or flick or softTouch) then
        return false,true
    end
    if not close then return clear,false end
    if approach>=18 and gainSpeed>=12 and (urgent or fast or (verified and best~=phys)) then
        return true,false
    end
    local horizontal=Vector3.new(rel.X,0,rel.Z)
    local together=horizontal.Magnitude<11 and not verified
    local uncertain=best.Magnitude>1.7*math.max(10,phys.Magnitude) and forward<18
    local physical=clear and (burst or explicit or verified or
        (outward>=19 and forward>=30 and delta:Dot(horizontal)>6*delta.Magnitude))
    if physical then return true,false end
    local doubt=together or flick or uncertain or (outward<14 and sepRate<10)
        or (not explicit and not burst and not physical)
    return false,doubt and not verified
end

local function getBallCarrierState(ball, now, grassContactY, myChar, physCurveAccel, spinOmega)
    Shot.readVelocity, Shot.hasForce=nil,false
    local kickTriggeredNow = false
    local kickOwnerId = ball:GetAttribute("KickOwner")
    local kickOriginAttr = ball:GetAttribute("KickOriginTime")
    local kickOriginVec = ball:GetAttribute("KickOrigin")

    local function markKick()
        if Shot.fresh then return end
        S.lastKickClock = now
        kickTriggeredNow = true
        if kickOwnerId == player.UserId then S.lastSelfKickClock = now end
        if typeof(kickOriginVec) == "Vector3" then S.activeKickOriginPos = kickOriginVec end
    end

    if typeof(kickOriginAttr) == "number" then
        if kickOriginAttr ~= S.lastKickOriginTime then
            S.lastKickOriginTime = kickOriginAttr; markKick()
        end
    else
        S.lastKickOriginTime = nil
    end

    local lastShotObj = ball:FindFirstChild("LastShot")
    if lastShotObj and (lastShotObj:IsA("NumberValue") or lastShotObj:IsA("IntValue")) and lastShotObj.Value ~= S.lastShotNumber then
        S.lastShotNumber = lastShotObj.Value; markKick()
    end

    local carrierObj = ball:FindFirstChild("Char")
    local carrierModel = carrierObj and carrierObj:IsA("ObjectValue") and carrierObj.Value
    local carrierRoot = carrierModel and carrierModel:FindFirstChild("HumanoidRootPart")

    local onPlayerObj = ball:FindFirstChild("OnPlayer")
    local isOnPlayerFlag = onPlayerObj and onPlayerObj:IsA("BoolValue") and onPlayerObj.Value or false
    if S.prevOnPlayer and not isOnPlayerFlag then
        S.lastKickClock = now; kickTriggeredNow = true
        if carrierModel == myChar or kickOwnerId == player.UserId then S.lastSelfKickClock = now end
        if typeof(kickOriginVec) == "Vector3" then S.activeKickOriginPos = kickOriginVec end
    end
    S.prevOnPlayer = isOnPlayerFlag
    Shot.fresh=false

    local isOwnCarrier = carrierModel ~= nil and (carrierModel == myChar)
    if isOwnCarrier or ((not carrierModel) and (not isOnPlayerFlag) and (kickOwnerId == player.UserId) and ((now - S.lastSelfKickClock) < 1.45)) then
        Shot.motion, Shot.near = nil, nil
        if isOwnCarrier then S.lastSelfKickClock = now end
        S.prevWasCarried, S.carrierClearFrames, S.feintConfirmFrames, S.activeKickOriginPos = isOwnCarrier, 0, 0, nil
        return true, nil, nil, false, false, "SELF_PLAY"
    end

    local hasWeld = (ball:FindFirstChildWhichIsA("WeldConstraint") ~= nil) or (ball:FindFirstChildWhichIsA("Motor6D") ~= nil)
    local physVelNow, hasForce = getWorldLinearVelocity(ball)
    local bestVel = Shot.sampleMotion(ball,now,physVelNow,isOnPlayerFlag or ball.Anchored or hasWeld,kickTriggeredNow)
    Shot.readVelocity, Shot.hasForce = bestVel, hasForce
    local ballSpeedNow = bestVel.Magnitude
    local intoGoalSpeed = bestVel:Dot(-S.goalNormal)
    local ballHasSkillVfx = doesBallHaveActiveSkillVfx(ball, now)
    local hasCurveOrForce = (physCurveAccel.Magnitude > 1.5) or (math.abs(spinOmega) > 0.30)
    local minGoalRatio = (ballHasSkillVfx or hasCurveOrForce) and 0.04 or (Config.AntiFeintFilter and 0.09 or 0.07)
    local movingIntoGoal = (intoGoalSpeed > 7.5) and ((intoGoalSpeed / math.max(1, ballSpeedNow)) >= minGoalRatio)

    local goalCenterLine = S.myGoalPos + S.goalNormal * S.goalLineOffset
    local ballDistToGoal = (ball.Position - goalCenterLine).Magnitude

    if Config.PenaltySetPieceMode and not isOnPlayerFlag and not hasWeld and ballSpeedNow < 1.4 and ballDistToGoal <= 76.0 then
        if S.ballStationarySince == 0 or (S.ballStationaryAnchor and (ball.Position - S.ballStationaryAnchor).Magnitude > 1.2) then
            S.ballStationarySince, S.ballStationaryAnchor = now, ball.Position
        elseif (now - S.ballStationarySince) >= 0.85 then
            S.wasPenaltySetPiece = true
        end
    elseif ballSpeedNow >= 12.0 or isOnPlayerFlag then
        S.ballStationarySince = 0
    end

    if not isOnPlayerFlag and not hasWeld and not ball.Anchored and S.wasPenaltySetPiece and movingIntoGoal and ballSpeedNow >= 12.0 and (not S.ballStationaryAnchor or (ball.Position - S.ballStationaryAnchor).Magnitude >= 0.25) then
        S.wasPenaltySetPiece, S.ballStationarySince, S.lastKickClock, S.activeKickOriginPos = false, 0, now, ball.Position
        S.prevWasCarried, S.carrierClearFrames, S.feintConfirmFrames = false, 0, 0
        return false, carrierModel, carrierRoot, true, true, "PENALTY_0MS"
    end

    if isOnPlayerFlag or ball.Anchored or hasWeld then
        S.wasPenaltySetPiece, Shot.near = false, nil
        S.prevWasCarried = true
        S.prevCarrierModel, S.prevCarrierTick = carrierModel, now
        S.prevCarrierDist = carrierRoot and (ball.Position - carrierRoot.Position).Magnitude or 0
        S.prevHorizCarrierDist = carrierRoot and Vector3.new(ball.Position.X - carrierRoot.Position.X, 0, ball.Position.Z - carrierRoot.Position.Z).Magnitude or 0
        S.carrierClearFrames, S.feintConfirmFrames, S.lastSepRate, S.activeKickOriginPos = 0, 0, 0, nil
        return true, carrierModel, carrierRoot, false, kickTriggeredNow, "CARRIED"
    end

    local effectiveCarrierModel, effectiveCarrierRoot = carrierModel, carrierRoot
    if not effectiveCarrierRoot or (effectiveCarrierRoot.Position-ball.Position).Magnitude>14 then
        effectiveCarrierModel, effectiveCarrierRoot = nil, nil
        local nearestDist = 14.0
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player and plr.Character and plr.Character ~= myChar then
                local r = plr.Character:FindFirstChild("HumanoidRootPart")
                local h = plr.Character:FindFirstChildOfClass("Humanoid")
                if r and (not h or h.Health > 0) then
                    local d = (r.Position - ball.Position).Magnitude
                    if d < nearestDist then nearestDist, effectiveCarrierModel, effectiveCarrierRoot = d, plr.Character, r end
                end
            end
        end
    end

    local recentKickEvent = kickTriggeredNow or ((now - S.lastKickClock) < 0.24)
    local ballAboveGrass = grassContactY and (ball.Position.Y - grassContactY) or 0
    local isGroundRoll = (ballAboveGrass <= 2.20) and (math.abs(bestVel.Y) <= 5.5)

    local activeCarrierDist = effectiveCarrierRoot and (ball.Position - effectiveCarrierRoot.Position).Magnitude or math.huge
    if effectiveCarrierRoot and activeCarrierDist <= 14.0 then
        local toBall = ball.Position - effectiveCarrierRoot.Position
        local toBallHoriz = Vector3.new(toBall.X, 0, toBall.Z)
        local horizCarrierDist = toBallHoriz.Magnitude
        local heightAboveCarrier = ball.Position.Y - effectiveCarrierRoot.Position.Y
        local isCloseBoxThreat = ((effectiveCarrierRoot.Position - goalCenterLine).Magnitude <= Config.PointBlankMaxDist + 8.0)

        local carrierVel = effectiveCarrierRoot.AssemblyLinearVelocity
        local carrierHorizVel = Vector3.new(carrierVel.X, 0, carrierVel.Z)
        local carrierSpeed = carrierVel.Magnitude

        local dtCarrier = (S.prevCarrierTick > 0) and (now - S.prevCarrierTick) or 0
        local sepRate = S.lastSepRate or 0
        if effectiveCarrierModel ~= S.prevCarrierModel or S.prevCarrierTick == 0 or dtCarrier > 0.14 then
            sepRate = 0
            S.prevCarrierModel, S.prevCarrierTick, S.prevCarrierDist, S.prevHorizCarrierDist = effectiveCarrierModel, now, activeCarrierDist, horizCarrierDist
        elseif dtCarrier >= 0.004 then
            sepRate = (S.prevHorizCarrierDist and S.prevHorizCarrierDist <= 15.0)
                and ((horizCarrierDist - S.prevHorizCarrierDist) / dtCarrier) or 0
            S.prevCarrierTick, S.prevCarrierDist, S.prevHorizCarrierDist = now, activeCarrierDist, horizCarrierDist
        end
        S.lastSepRate = sepRate

        local relAwayVec = Vector3.new(bestVel.X, 0, bestVel.Z) - carrierHorizVel
        local relativeAwaySpeed = (horizCarrierDist > 0.25) and relAwayVec:Dot(toBallHoriz.Unit) or relAwayVec.Magnitude

        local carrierChasingBall = (horizCarrierDist > 0.25 and carrierHorizVel.Magnitude > 11)
            and (toBallHoriz.Unit:Dot(carrierHorizVel.Unit) > 0.62) and (relativeAwaySpeed < 13.5)

        local leaving = -physVelNow:Dot(S.goalNormal)>=42 and -(physVelNow-carrierVel):Dot(S.goalNormal)>=26
            and (kickTriggeredNow or sepRate>=14)
        if not leaving and (effectiveCarrierRoot.Anchored or ball.Transparency >= 0.85) and activeCarrierDist <= 7.5 and ballSpeedNow < 76 then
            S.prevWasCarried, S.carrierClearFrames, S.feintConfirmFrames, S.activeKickOriginPos = true, 0, 0, nil
            return true, effectiveCarrierModel, effectiveCarrierRoot, false, kickTriggeredNow, "CHARGING"
        end

        if Config.AntiFeintFilter then
            local maxRelFeint = isCloseBoxThreat and 12.0 or 14.5
            local maxSepFeint = isCloseBoxThreat and 9.5 or 11.5

            local isSelfFlickOrJuggle = (horizCarrierDist <= 4.2) and (heightAboveCarrier <= 8.0)
                and (ballSpeedNow < 68) and (relativeAwaySpeed < maxRelFeint) and (sepRate < maxSepFeint)

            local isDribbleDashSkill = (horizCarrierDist <= 6.8) and (ballSpeedNow < 68) and (relativeAwaySpeed < maxRelFeint)
                and (carrierChasingBall
                    or (isGroundRoll and not ballHasSkillVfx and relativeAwaySpeed < 10.5 and sepRate < maxSepFeint)
                    or (carrierSpeed >= 24 and math.abs(ballSpeedNow - carrierSpeed) < 12 and sepRate < maxSepFeint))

            local closeControl=horizCarrierDist<=6.8 and activeCarrierDist<=9
            local physicalShot,uncertain=Shot.nearRelease(ball,effectiveCarrierRoot,now,
                physVelNow,bestVel,sepRate,closeControl,kickTriggeredNow)
            local isFeintMotion = uncertain or (not physicalShot and (isSelfFlickOrJuggle or isDribbleDashSkill))
            local isClearInstantShot = movingIntoGoal and not isFeintMotion and (
                (physicalShot and (ballSpeedNow>=55 and intoGoalSpeed>=40
                    or (intoGoalSpeed>=18 and (ball.Position-goalCenterLine):Dot(S.goalNormal)<=7)))
                or (ballSpeedNow >= 62 and intoGoalSpeed >= 40 and horizCarrierDist >= 0.70)
                or (isCloseBoxThreat and ballSpeedNow >= 36 and intoGoalSpeed >= 22 and horizCarrierDist >= 0.95 and (relativeAwaySpeed >= 12.0 or not carrierChasingBall))
                or (isGroundRoll and ballSpeedNow >= 38 and intoGoalSpeed >= 24 and relativeAwaySpeed >= 12.5 and not carrierChasingBall)
                or (ballSpeedNow >= 48 and horizCarrierDist >= 1.8 and relativeAwaySpeed >= 15.0 and not carrierChasingBall)
                or (recentKickEvent and ballSpeedNow >= 35 and horizCarrierDist >= 1.0 and relativeAwaySpeed >= 13.5)
                or (ballHasSkillVfx and ballSpeedNow >= 38 and horizCarrierDist >= 0.9 and relativeAwaySpeed >= 14.0)
                or (hasCurveOrForce and ballSpeedNow >= 34 and horizCarrierDist >= 1.1 and relativeAwaySpeed >= 13.5)
                or (horizCarrierDist > 7.2 and ballSpeedNow >= 28 and not carrierChasingBall and (sepRate >= 5.0 or relativeAwaySpeed >= 10.5))
            )

            if isClearInstantShot then
                if S.prevWasCarried or kickTriggeredNow or S.feintConfirmFrames > 0 then
                    S.lastKickClock, S.activeKickOriginPos = now, ball.Position
                end
                S.prevWasCarried, S.carrierClearFrames, S.feintConfirmFrames = false, 0, 0
                S.lastDribbleFeintClock, S.lastFeintSnapClock = 0, 0
                return false, effectiveCarrierModel, effectiveCarrierRoot, true, kickTriggeredNow,
                    isGroundRoll and "RASO_SHOT_0MS" or (isCloseBoxThreat and "PB_SHOT_0MS" or (ballHasSkillVfx and "SKILL_SHOT_0MS" or "SHOT_REAL_0MS"))
            end

            if movingIntoGoal and not isFeintMotion and ballSpeedNow >= 30 and relativeAwaySpeed >= 13.5 and sepRate >= 9.0 and not carrierChasingBall then
                S.feintConfirmFrames += 1
                local reqFrames = isCloseBoxThreat and 1 or math.clamp(math.floor(Config.FeintConfirmFrames + 0.5), 1, 2)
                if S.feintConfirmFrames >= reqFrames then
                    S.lastKickClock, S.activeKickOriginPos = now, ball.Position
                    S.prevWasCarried, S.carrierClearFrames, S.feintConfirmFrames = false, 0, 0
                    S.lastDribbleFeintClock, S.lastFeintSnapClock = 0, 0
                    return false, effectiveCarrierModel, effectiveCarrierRoot, true, kickTriggeredNow, "SHOT_FROM_DRIBBLE"
                end
                S.prevWasCarried = true
                return true, effectiveCarrierModel, effectiveCarrierRoot, false, false, "VERIFY_FEINT"
            end
            S.feintConfirmFrames = 0

            if isFeintMotion or (horizCarrierDist < (isCloseBoxThreat and 3.8 or 5.8) and ballSpeedNow < 52 and relativeAwaySpeed < maxRelFeint) then
                if ballSpeedNow > 15 or carrierSpeed > 18 then S.lastDribbleFeintClock = now end
                S.prevWasCarried, S.carrierClearFrames, S.activeKickOriginPos = true, 0, nil
                return true, effectiveCarrierModel, effectiveCarrierRoot, false, false,
                    isSelfFlickOrJuggle and "FEINT_FLICK" or (isDribbleDashSkill and "FEINT_Q" or "FEINT_HOLD")
            end
            S.prevWasCarried = true
            return true, effectiveCarrierModel, effectiveCarrierRoot, false, false, "FEINT_GUARD"
        end

        if movingIntoGoal and ballSpeedNow >= 18 then
            if S.prevWasCarried or kickTriggeredNow then
                S.lastKickClock, S.activeKickOriginPos = now, ball.Position
            end
            S.prevWasCarried = false
            return false, effectiveCarrierModel, effectiveCarrierRoot, true, kickTriggeredNow, "SHOT_NOFILTER"
        end
        S.prevWasCarried = true
        return true, effectiveCarrierModel, effectiveCarrierRoot, false, kickTriggeredNow, "CARRIER_HOLD"
    else
        S.prevCarrierDist, S.prevHorizCarrierDist, S.prevCarrierTick, S.prevCarrierModel, S.carrierClearFrames, S.feintConfirmFrames, S.lastSepRate = nil, nil, 0, nil, 0, 0, 0
    end

    Shot.near=nil
    if Config.AntiFeintFilter and movingIntoGoal and ballSpeedNow < 58 and not hasCurveOrForce then
        local chaserModel, chaserRoot, chaserDist = nil, nil, 34.0
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player and plr.Character and plr.Character ~= myChar then
                local r = plr.Character:FindFirstChild("HumanoidRootPart")
                local h = plr.Character:FindFirstChildOfClass("Humanoid")
                if r and (not h or h.Health > 0) then
                    local d = (r.Position - ball.Position).Magnitude
                    if d < chaserDist then chaserDist, chaserModel, chaserRoot = d, plr.Character, r end
                end
            end
        end
        if chaserRoot then
            local cToBallFlat = Vector3.new(ball.Position.X - chaserRoot.Position.X, 0, ball.Position.Z - chaserRoot.Position.Z)
            local cHorizVel = Vector3.new(chaserRoot.AssemblyLinearVelocity.X, 0, chaserRoot.AssemblyLinearVelocity.Z)
            if cToBallFlat.Magnitude > 0.4 and cHorizVel.Magnitude >= 13.0 then
                local cDir = cToBallFlat.Unit
                local chaseAlign = cDir:Dot(cHorizVel.Unit)
                local relAwayChaser = (Vector3.new(bestVel.X, 0, bestVel.Z) - cHorizVel):Dot(cDir)
                local isLowSelfPass = (ballAboveGrass <= 4.0) and (ballSpeedNow < 56) and (chaseAlign >= 0.62) and (relAwayChaser < 22.0)
                local depth=(ball.Position-goalCenterLine):Dot(S.goalNormal)
                local stillInReach=cToBallFlat.Magnitude<=18 and relAwayChaser<=3
                    and depth>math.max(10,intoGoalSpeed*0.24)
                if isLowSelfPass and (ballDistToGoal > 38.0 or stillInReach) then
                    S.lastDribbleFeintClock, S.prevWasCarried, S.activeKickOriginPos = now, true, nil
                    return true, chaserModel, chaserRoot, false, false, "SELF_PASS_CHASE"
                end
            end
        end
    end

    if movingIntoGoal and (ballSpeedNow >= 18 or (recentKickEvent and ballSpeedNow >= 16)) then
        if S.prevWasCarried or kickTriggeredNow then
            S.lastKickClock = now
            if not S.activeKickOriginPos then S.activeKickOriginPos = ball.Position end
        end
        S.prevWasCarried = false
        return false, nil, nil, true, kickTriggeredNow,
            (ballSpeedNow >= 18) and (ballHasSkillVfx and "FREE_SKILL_SHOT" or "FREE_SHOT") or "KICK_EVENT"
    end

    S.prevWasCarried = false
    return false, nil, nil, false, kickTriggeredNow, S.wasPenaltySetPiece and "PENALTY_WAIT" or "FREE_BALL"
end

-- =========================================================================
-- LECTURA DE CURVA REAL Y PREDICCIÓN DE TRAYECTORIA
-- =========================================================================
local function computeHorizontalTurnRate(v1, v2, dt)
    if dt < 0.008 or dt > 0.35 then return nil end
    local f1, f2 = Vector3.new(v1.X, 0, v1.Z), Vector3.new(v2.X, 0, v2.Z)
    if f1.Magnitude < 15 or f2.Magnitude < 15 then return nil end
    local u1, u2 = f1.Unit, f2.Unit
    return math.clamp(math.atan2((u1.X * u2.Z) - (u1.Z * u2.X), math.clamp(u1:Dot(u2), -1, 1)) / dt, -8.5, 8.5)
end

local function computeChordCurveOmega(pos, vel)
    if not S.activeKickOriginPos then return nil end
    local chord = Vector3.new(pos.X - S.activeKickOriginPos.X, 0, pos.Z - S.activeKickOriginPos.Z)
    local flatVel = Vector3.new(vel.X, 0, vel.Z)
    if chord.Magnitude < 5.0 or chord.Magnitude > 260.0 or flatVel.Magnitude < 18.0 then return nil end
    local uChord, uVel = chord.Unit, flatVel.Unit
    local deflectionAngle = math.atan2((uChord.X * uVel.Z) - (uChord.Z * uVel.X), math.clamp(uChord:Dot(uVel), -1, 1))
    if math.abs(deflectionAngle) < 0.016 then return nil end
    return math.clamp((2.0 * deflectionAngle) / math.max(0.035, chord.Magnitude / flatVel.Magnitude), -7.5, 7.5)
end

local function fitLateralCurveFromPositions(samples, currentVel)
    local count = #samples
    if count < 3 then return Vector3.zero, nil end
    local s0, sLast = samples[1], samples[count]
    local totalDt = sLast.t - s0.t
    if totalDt < 0.018 or totalDt > 0.45 then return Vector3.zero, nil end

    local flatV0, flatVel = Vector3.new(s0.vel.X, 0, s0.vel.Z), Vector3.new(currentVel.X, 0, currentVel.Z)
    if flatVel.Magnitude < 16.0 then return Vector3.zero, nil end

    local initForward = (flatV0.Magnitude >= 16.0) and flatV0.Unit or flatVel.Unit
    local initRightPerp = Vector3.new(-initForward.Z, 0, initForward.X)
    local v0Perp = flatV0:Dot(initRightPerp)

    local latEstimates = {}
    for i = 2, count do
        local si = samples[i]
        local dt = si.t - s0.t
        if dt >= 0.014 then
            local dispPerp = Vector3.new(si.pos.X - s0.pos.X, 0, si.pos.Z - s0.pos.Z):Dot(initRightPerp)
            local aPerp = (2.0 * (dispPerp - v0Perp * dt)) / (dt * dt)
            if math.abs(aPerp) <= 320.0 then table.insert(latEstimates, aPerp) end
        end
    end
    if #latEstimates == 0 then return Vector3.zero, nil end
    table.sort(latEstimates)
    local medianAPerp = latEstimates[math.ceil(#latEstimates * 0.5)]
    if math.abs(medianAPerp) < 3.5 then return Vector3.zero, 0 end

    local currForward = flatVel.Unit
    local refSpd = math.max(16.0, (math.max(flatV0.Magnitude, 16.0) + flatVel.Magnitude) * 0.5)
    return Vector3.new(-currForward.Z, 0, currForward.X) * medianAPerp, math.clamp(medianAPerp / refSpd, -7.5, 7.5)
end

local function estimateGravityFromPositionWindow(samples)
    local count = #samples
    if count < 3 then return nil end
    local s0 = samples[1]
    local totalDt = samples[count].t - s0.t
    if totalDt < 0.022 or totalDt > 0.38 then return nil end
    local estimates = {}
    for i = 2, count do
        local si = samples[i]
        local dt = si.t - s0.t
        if dt >= 0.018 then
            local gEst = (2 * (s0.pos.Y + s0.vel.Y * dt - si.pos.Y)) / (dt * dt)
            if gEst >= -8 and gEst <= workspace.Gravity * 1.45 then table.insert(estimates, math.max(0, gEst)) end
        end
    end
    if #estimates == 0 then return nil end
    table.sort(estimates)
    return estimates[math.ceil(#estimates * 0.5)]
end

local function updateLiveCurveMeasurement(ball, pos, vel, now, isHeld, grassContactY, spinOmega)
    local speed = vel.Magnitude
    if isHeld or speed < Config.MinShotSpeed then
        Shot.lastTurn=nil
        S.flightSamples, S.measuredCurveOmega, S.measuredCurveLateralAccel = {}, 0, Vector3.zero
        S.curvePersistenceFactor, S.measuredGravY, S.shotFlightFrames = 1.0, nil, 0
        return 0, Vector3.zero, false, false
    end

    local grassSound = ball:FindFirstChild("GrassLand")
    local isGrassSound = grassSound and grassSound:IsA("Sound") and grassSound.IsPlaying or false
    local directionFlipped, isHighBounce = false, false
    local prevSample = S.flightSamples[#S.flightSamples]

    if prevSample then
        -- Mantener la misma curva entre réplicas. Una posición congelada
        -- tampoco es una muestra de aceleración ni un segundo bote.
        if (pos-prevSample.pos).Magnitude<0.05 and (vel-prevSample.vel).Magnitude<5
            and not (prevSample.vel.Y < -3.5 and vel.Y > 0.3) then
            return Shot.lastTurn or S.measuredCurveOmega, S.measuredCurveLateralAccel, false, false
        end
        local prevVel = prevSample.vel
        local flatPrev, flatCurr = Vector3.new(prevVel.X, 0, prevVel.Z), Vector3.new(vel.X, 0, vel.Z)
        local flatDot = (flatPrev.Magnitude > 6 and flatCurr.Magnitude > 6) and flatPrev.Unit:Dot(flatCurr.Unit) or 1

        local isVelBounceFlip = (prevVel.Y < -3.5 and vel.Y > 0.3)
        local isFreshGrassSound = isGrassSound and ((now - S.lastGrassBounceResetClock) >= 0.22)
        if (isVelBounceFlip or isFreshGrassSound) and pos.Y <= (grassContactY + 6.5) and flatDot > 0.50 then
            S.lastGrassBounceResetClock = now
            if vel.Y >= 16.0 then
                isHighBounce = true
                S.lastHighBounceClock = now
            end
            S.activeKickOriginPos = nil
            S.flightSamples = {{pos = pos, vel = vel, t = now}}
            S.measuredGravY = nil
            S.shotFlightFrames = math.max(S.shotFlightFrames + 1, 2)
            S.measuredCurveOmega, S.measuredCurveLateralAccel, S.curvePersistenceFactor = 0, Vector3.zero, 1
            Shot.lastTurn=spinOmega*0.65
            return Shot.lastTurn, Vector3.zero, false, isHighBounce
        end

        -- Un recorte brusco no es una curva sostenida. Reiniciar la proyección
        -- sin rearmar Q ni cambiar el identificador del tiro.
        local cut = flatDot<0.82 and math.min(flatPrev.Magnitude,flatCurr.Magnitude)>18
            and now-prevSample.t<0.070
        if cut or now-prevSample.t>0.14 or ((speed > 1 and prevVel.Magnitude > 1) and vel.Unit:Dot(prevVel.Unit) or 1) < 0.20 then
            directionFlipped = true
            Shot.lastTurn=0
            S.activeKickOriginPos = nil
            S.flightSamples = {{pos = pos, vel = vel, t = now}}
            S.measuredCurveOmega, S.measuredCurveLateralAccel, S.curvePersistenceFactor, S.measuredGravY, S.shotFlightFrames = 0, Vector3.zero, 1.0, nil, 1
            -- Mantener el bloqueo incluso si la curva o el rebote invierten el vector.
            if vel:Dot(-S.goalNormal)>10 then S.lastDribbleFeintClock, S.lastFeintSnapClock=0,0 end
            return 0, Vector3.zero, directionFlipped, false
        end
    end

    table.insert(S.flightSamples, {pos = pos, vel = vel, t = now})
    if #S.flightSamples > 16 then table.remove(S.flightSamples, 1) end
    S.shotFlightFrames += 1

    local count = #S.flightSamples
    if count >= 2 then
        local regGrav = estimateGravityFromPositionWindow(S.flightSamples)
        if regGrav then S.measuredGravY = S.measuredGravY and (S.measuredGravY * 0.25 + regGrav * 0.75) or regGrav end

        local spatialLatAccel, spatialOmega = fitLateralCurveFromPositions(S.flightSamples, vel)
        if spatialLatAccel ~= Vector3.zero then
            S.measuredCurveLateralAccel = (S.measuredCurveLateralAccel == Vector3.zero)
                and spatialLatAccel or (S.measuredCurveLateralAccel * 0.18 + spatialLatAccel * 0.82)
        else
            S.measuredCurveLateralAccel *= 0.88
        end

        local sPrev, sFirst = S.flightSamples[count - 1], S.flightSamples[1]
        local omegaFull = ((now - sFirst.t) >= 0.014) and computeHorizontalTurnRate(sFirst.vel, vel, now - sFirst.t) or nil
        local omegaInst = computeHorizontalTurnRate(sPrev.vel, vel, now - sPrev.t)

        local velOmega = omegaFull or omegaInst
        if omegaFull and omegaInst then
            if (omegaFull * omegaInst) > 0 then
                velOmega = (omegaFull * 0.45) + (omegaInst * 0.55)
                S.curvePersistenceFactor = (math.abs(omegaInst) >= math.abs(omegaFull) * 0.85) and 1.06 or 0.96
            else
                velOmega = (omegaInst * 0.65) + (omegaFull * 0.35)
                S.curvePersistenceFactor = 0.90
            end
        end

        local combinedOmega = (spatialOmega and math.abs(spatialOmega) > 0.025)
            and (velOmega and ((spatialOmega * 0.62) + (velOmega * 0.38)) or spatialOmega) or velOmega

        if combinedOmega then
            if math.abs(combinedOmega) > 0.02 then
                S.measuredCurveOmega = (S.shotFlightFrames <= 6 or (S.measuredCurveOmega ~= 0 and (combinedOmega * S.measuredCurveOmega) < 0) or S.measuredCurveOmega == 0)
                    and combinedOmega or (S.measuredCurveOmega * 0.14 + combinedOmega * 0.86)
            else
                S.measuredCurveOmega *= 0.90
            end
        end
    end

    local finalOmega = S.measuredCurveOmega
    local chordOmega = computeChordCurveOmega(pos, vel)
    if chordOmega and (#S.flightSamples<3 or (chordOmega*finalOmega>=0 and math.abs(finalOmega)>0.025)) then
        finalOmega = (math.abs(finalOmega) < 0.05 or (chordOmega * finalOmega) <= 0)
            and chordOmega or ((finalOmega * 0.50) + (chordOmega * 0.50))
    end
    if math.abs(spinOmega)>math.abs(finalOmega) and (#S.flightSamples<3 or math.abs(finalOmega)<0.025 or spinOmega*finalOmega>0) then
        finalOmega = (finalOmega * 0.35) + (spinOmega * 0.65)
    end
    Shot.lastTurn=finalOmega
    return finalOmega, S.measuredCurveLateralAccel, directionFlipped, isHighBounce
end

local function resolveGroundBounce(p, v, grassContactY, signedGoalDist, grav, allowStrongSpike)
    if p.Y <= grassContactY and v.Y <= 0 then
        if v.Y > -3.0 then
            return Vector3.new(p.X, grassContactY, p.Z), Vector3.new(v.X * 0.996, 0, v.Z * 0.996), false, false, false
        end
        local horizSpd = Vector3.new(v.X, 0, v.Z).Magnitude
        local isDownwardSpike = allowStrongSpike and ((v.Y < -24.0) or (v.Y < -18.0 and horizSpd > 30 and signedGoalDist <= 55))
        local bounceRestit = isDownwardSpike and 0.44 or 0.30
        local bounceHorizRet = isDownwardSpike and 0.86 or 0.78
        local reboundVy = -v.Y * bounceRestit
        local safeGrav = math.max(grav or 38.0, 52.0)
        local reboundApex = (reboundVy * reboundVy) / (2.0 * safeGrav)
        local isRealHighBounce = (reboundVy >= 15.0) and (reboundApex >= 3.2)
        return Vector3.new(p.X, grassContactY, p.Z), Vector3.new(v.X * bounceHorizRet, reboundVy, v.Z * bounceHorizRet), isRealHighBounce, isDownwardSpike, true
    end
    return p, v, false, false, false
end

-- Segunda lectura horizontal. Usar distancias recorridas para que dos
-- fotogramas de la misma réplica no cuenten como dos cambios de dirección.
local function recentSideCrossing(pos, vel, plane, now)
    local samples, normal, right = S.flightSamples, S.goalNormal, S.goalRight
    local depth, inbound = (pos-plane):Dot(normal), -vel:Dot(normal)
    if depth<=0 or inbound<15 or depth>85 then return nil end
    local span=math.clamp(inbound*0.026,1.5,5)
    local mid, far, d1, d2
    for i=#samples,1,-1 do
        local s=samples[i]
        if now-s.t>0.135 or s.t<(S.sideStart or 0) then break end
        local d=(s.pos-pos):Dot(normal)
        if d < -0.25 then break end
        if not mid and d>=span then
            mid,d1=s,d
        elseif mid and d>=d1+span then
            far,d2=s,d
            break
        end
    end
    if not far or d2>span*5 or now-far.t<0.014 then return nil end
    local recent=(pos-mid.pos):Dot(right)/d1
    local prior=(mid.pos-far.pos):Dot(right)/(d2-d1)
    local bend=(recent-prior)/d2
    local slope=vel:Dot(right)/inbound
    local tangent=recent+bend*d1
    if math.abs(slope-tangent)>0.15 or math.abs(bend)>0.045 then return nil end
    -- Comprobar la curva contra el cambio de dirección de la velocidad.
    local oldIn=-far.vel:Dot(normal)
    if oldIn<15 then return nil end
    local turn=(slope-far.vel:Dot(right)/oldIn)/(2*d2)
    if math.abs(turn-bend)*d2>0.065 then return nil end
    if turn*bend<0 and math.abs(turn-bend)*d2>0.012 then return nil end
    local k=0.55*bend+0.45*turn
    local shift=k*depth*depth
    if math.abs(shift)>20 then return nil end
    return (pos-plane):Dot(right)+(0.75*slope+0.25*tangent)*depth+shift,shift
end

local function readKeeperSide(target, rootPos, plane, ball, vel, curved, now)
    local right=S.goalRight
    local x=(target-plane):Dot(right)
    local keeper=(rootPos-plane):Dot(right)
    local estimate,shift=recentSideCrossing(ball.Position,vel,plane,now)
    local aim=x
    if estimate and Config.CurveLockAssist and (curved or math.abs(shift)>0.35) then
        -- Una misma curva puede aparecer como fuerza y como giro. Contrastar
        -- el resultado con las posiciones antes de corregir la dirección.
        local delta=math.clamp(estimate-x,-8,8)
        aim=x+delta*(math.abs(shift)>0.35 and 0.72 or 0.50)
        -- Con giro residual, resolver el centro con una segunda proyección
        -- independiente. Exigir coincidencia de la tangente y los tramos.
        local depth=(ball.Position-plane):Dot(S.goalNormal)
        local straight=(ball.Position-plane):Dot(right)+depth*vel:Dot(right)/(-vel:Dot(S.goalNormal))
        if math.abs(shift)<0.45 and math.abs(straight-estimate)<0.65 then
            if math.abs(estimate-keeper)<=0.88 and math.abs(straight-keeper)<=1.05 then
                aim=keeper
            elseif math.abs(estimate-keeper)>1.55 and (aim-keeper)*(estimate-keeper)<=0 then
                aim=estimate
            end
        end
    end
    -- Referencia relativa al portero, incluso si está fuera del centro del arco.
    local offset=aim-keeper
    local radius=curved and 0.52 or 0.88
    if estimate and math.abs(estimate-keeper)<1.05 then radius=1.05 end
    if math.abs(offset)<=radius and (not estimate or math.abs(estimate-keeper)<1.5) then
        aim=keeper
    end
    return target+right*(aim-x)
end

function Shot.residualTurn(vel, force, omega)
    local speed2=vel.X*vel.X+vel.Z*vel.Z
    if speed2<225 then return omega end
    local fromForce=(vel.X*force.Z-vel.Z*force.X)/speed2
    if fromForce*omega<=0 then return omega end
    if math.abs(fromForce)>=math.abs(omega) then return 0 end
    return omega-fromForce
end

local function predictBallIntercept(ball, vel, root, grassContactY, liveOmega, physCurveAccel, liveCurveAccel, justKicked, overridePos, isSkillVfxShot, activeProfile, recordTrail)
    if not ball or not ball:IsA("BasePart") then return nil end
    local pos, speed = overridePos or ball.Position, vel.Magnitude
    if speed < Config.MinShotSpeed then return nil end
    if not overridePos and ball.Transparency >= 0.94 and not justKicked and speed < 32 then return nil end

    local goalPlaneOrigin = S.myGoalPos + S.goalNormal * S.goalLineOffset
    local frontCorridorOrigin = goalPlaneOrigin + S.goalNormal * 2.2
    local signedGoalDist = (pos - goalPlaneOrigin):Dot(S.goalNormal)
    local intoGoalSpeed = vel:Dot(-S.goalNormal)
    if intoGoalSpeed <= 4.0 or (intoGoalSpeed / speed) < 0.08 or signedGoalDist < -7.5 then return nil end

    if signedGoalDist <= 0 then return nil end

    local hasPhysCurve = physCurveAccel.Magnitude > 0.5
    local turn=hasPhysCurve and Shot.residualTurn(vel,physCurveAccel,liveOmega) or liveOmega
    local hasOmega = math.abs(turn)>0.025
    local hasLiveLatAccel = (not hasPhysCurve) and (liveCurveAccel.Magnitude > 7.5)
    local hasRealCurveInFlight = (math.abs(liveOmega) > 0.045) or (liveCurveAccel.Magnitude > 9.0) or hasPhysCurve

    local defaultGrav = (isSkillVfxShot or speed >= 88) and 14.0 or 32.0
    local styleCurveBoost, magnusDecayRate = 1.0, hasRealCurveInFlight and 0.20 or 0.85
    if Config.StyleFlowAwkAI and activeProfile then
        defaultGrav *= activeProfile.gravScale
        local earlyRatio = math.clamp(1.0 - (S.shotFlightFrames / 7.0), 0.20, 1.0)
        local rawBoost = 1.0 + (activeProfile.curveMult - 1.0) * earlyRatio
        styleCurveBoost = hasRealCurveInFlight and math.max(1.0, rawBoost) or rawBoost
        magnusDecayRate = hasRealCurveInFlight and math.min(activeProfile.magnusDecay or magnusDecayRate, 0.22) or (activeProfile.magnusDecay or magnusDecayRate)
        if activeProfile.isAwakened or activeProfile.trajMode == "TIRO_AWK" then defaultGrav = math.min(defaultGrav, 9.0) end
    end

    local baseGrav = S.measuredGravY and math.clamp(S.measuredGravY, 0.0, workspace.Gravity * 1.35) or defaultGrav
    local simGrav, linGrav = baseGrav, baseGrav
    local dt, t = 0.010, 0
    local simPos, simVel, linPos, linVel = pos, vel, pos, vel
    local straightHitPos, frontCorridorHit, frontCorridorTime, highBounceBeforeGoal = nil, nil, nil, false
    local horizDragStep = math.exp(-((isSkillVfxShot or baseGrav <= 22.0) and 0.14 or 0.34) * dt)
    local trailSample = recordTrail and {pos} or nil
    local simBounceSpikeUsed, linBounceSpikeUsed = false, false

    while t < 3.2 do
        t += dt
        local prevSimPos, prevLinPos = simPos, linPos
        simVel = Vector3.new(simVel.X * horizDragStep, simVel.Y - simGrav * dt, simVel.Z * horizDragStep)
        linVel = Vector3.new(linVel.X * horizDragStep, linVel.Y - linGrav * dt, linVel.Z * horizDragStep)

        if hasPhysCurve then simVel += physCurveAccel * math.exp(-0.25 * t) * dt end
        if hasOmega then
            local curveRate = turn * (S.curvePersistenceFactor * styleCurveBoost) * math.exp(-magnusDecayRate * t) * dt
            local cosA, sinA = math.cos(curveRate), math.sin(curveRate)
            simVel = Vector3.new(simVel.X * cosA - simVel.Z * sinA, simVel.Y, simVel.X * sinA + simVel.Z * cosA)
        elseif hasLiveLatAccel then
            simVel += liveCurveAccel * (0.95 * styleCurveBoost) * math.exp(-(magnusDecayRate * 0.90) * t) * dt
        end

        local currGoalPlaneDist = (prevSimPos - goalPlaneOrigin):Dot(S.goalNormal)
        local nextPos, nextSimVel, bounced, usedSpike, didBounce = resolveGroundBounce(prevSimPos + simVel * dt, simVel, grassContactY, currGoalPlaneDist, simGrav, not simBounceSpikeUsed)
        if didBounce then
            simGrav = math.max(simGrav, 54.0)
        end
        if usedSpike then simBounceSpikeUsed = true end
        if bounced then highBounceBeforeGoal = true end

        local nextLinPos, nextLinVel, _, linUsedSpike, linDidBounce = resolveGroundBounce(prevLinPos + linVel * dt, linVel, grassContactY, (prevLinPos - goalPlaneOrigin):Dot(S.goalNormal), linGrav, not linBounceSpikeUsed)
        if linDidBounce then linGrav = math.max(linGrav, 54.0) end
        if linUsedSpike then linBounceSpikeUsed = true end
        simPos, simVel = nextPos, nextSimVel
        linPos, linVel = nextLinPos, nextLinVel

        if trailSample and #trailSample < 16 and (nextPos - trailSample[#trailSample]).Magnitude >= 5.0 then
            table.insert(trailSample, nextPos)
        end

        if not frontCorridorHit then
            local prevFront = (prevSimPos - frontCorridorOrigin):Dot(S.goalNormal)
            local currFront = (nextPos - frontCorridorOrigin):Dot(S.goalNormal)
            if prevFront >= 0 and currFront <= 0 then
                local alphaF = prevFront / math.max(0.0001, prevFront - currFront)
                frontCorridorHit = prevSimPos:Lerp(nextPos, alphaF)
                frontCorridorTime = (t - dt) + alphaF * dt
            end
        end

        if not straightHitPos then
            local prevLinDist = (prevLinPos - goalPlaneOrigin):Dot(S.goalNormal)
            local currLinDist = (nextLinPos - goalPlaneOrigin):Dot(S.goalNormal)
            if prevLinDist >= 0 and currLinDist <= 0 then
                straightHitPos = prevLinPos:Lerp(nextLinPos, prevLinDist / math.max(0.0001, prevLinDist - currLinDist))
            end
        end

        local prevDist = (prevSimPos - goalPlaneOrigin):Dot(S.goalNormal)
        local currDist = (nextPos - goalPlaneOrigin):Dot(S.goalNormal)
        if prevDist >= 0 and currDist <= 0 then
            local alpha = prevDist / math.max(0.0001, prevDist - currDist)
            local hitPos = prevSimPos:Lerp(nextPos, alpha)
            local hitTime = (t - dt) + alpha * dt
            if trailSample then table.insert(trailSample, hitPos); S.lastPredictedTrail = trailSample end

            local chosenPos, chosenTime = hitPos, hitTime
            if speed < 55 and simVel.Y < -8.0 and not hasOmega and not hasPhysCurve and frontCorridorHit and frontCorridorTime and frontCorridorTime >= 0.08 then
                if (math.abs((frontCorridorHit - root.Position):Dot(S.goalRight)) + 1.2 < math.abs((hitPos - root.Position):Dot(S.goalRight)))
                    and frontCorridorHit.Y <= grassContactY + 18.5 then
                    chosenPos, chosenTime = frontCorridorHit, frontCorridorTime
                end
            end
            return chosenPos, chosenTime, speed, math.max(0.5, signedGoalDist), liveOmega, straightHitPos or hitPos, highBounceBeforeGoal
        end
    end
    return nil
end

local function isActionDrivingMovement(now)
    local t = now or os.clock()
    return S.isDiving or S.isPureJumping or S.isPreparingAirDive or S.airLiftActive or (t < S.launchImpulseUntil) or (t < S.activeSteerUntil)
end

local function releaseScriptMoveControl(hum, userMoving)
    if isActionDrivingMovement(os.clock()) then return end
    releaseScriptDirKey()
    if S.scriptDrivingMove then
        S.scriptDrivingMove = false
        if not userMoving and hum and hum.Parent then hum:Move(Vector3.zero, false) end
    end
end

local function resetDiveState(root, hum, releaseKeys, now)
    local t = now or os.clock()
    S.launchImpulseActive, S.launchImpulseUntil, S.launchImpulseVel = false, 0, Vector3.zero
    S.airLiftActive, S.airLiftUntil, S.airLiftStartClock, S.airLiftTargetVy, S.airLiftTargetY, S.airLiftLatSpeed = false, 0, 0, 0, nil, 0
    S.activeDiveTargetPos, S.activeSteerUntil, S.apexLaunchCallback, S.apexDiveFired = nil, 0, nil, false
    S.upgradedLowToAirThisDive = false
    if releaseKeys then
        Shot.action, Shot.finishBy=nil,nil
        S.diveSequenceId += 1
        S.isDiving, S.isPointBlankDiving, S.isAerialDiving, S.isPureJumping, S.isPreparingAirDive = false, false, false, false, false
        S.scriptInitiatingJump, S.scriptJumpProtectUntil = false, 0
        if Config.Enabled and hum and hum.Parent and scriptKeys[Enum.KeyCode.Space] then hum.Jump = false end
        releaseAllScriptKeys()
        S.scriptHeldDirKey = nil
        S.heldMoveKeys = {}
    end
    if not Config.Enabled then
        -- El controlador normal vuelve a decidir la dirección, incluso con WASD ya pulsado.
        S.scriptDrivingMove, S.activeSteerVector, S.diveForwardGuardUntil = false, Vector3.zero, 0
    elseif not isActionDrivingMovement(t) then
        releaseScriptMoveControl(hum, isUserManuallyMoving(hum, t))
    end
end

env.BLR_AutoGK_Char = trackConn(player.CharacterAdded:Connect(function(char)
    S.lastRootPos, S.wasOnPitch, S.origJumpPower, S.origCharHitboxSize = nil, false, nil, nil
    rearmDive()
    Shot.bind(nil,os.clock())
    S.actedShotId, S.diveCommittedShotId, S.reDiveCountForShot, S.diveLockedUntil = -1, -1, 0, 0
    S.wasInShotFlight, S.prevGoalDistForShot, S.minGoalDistReachedInShot = false, math.huge, math.huge
    S.postDiveLockUntil, S.diveForwardGuardUntil, S.manualJumpUntil, S.goalScoredPauseUntil = 0, 0, 0, 0
    S.lastShooterSnapshot, S.lastShooterProfile = nil, nil
    S.prevAttackerModel, S.prevAttackerHorizDir, S.prevAttackerTick, S.smoothedAimLat = nil, nil, 0, nil
    S.prevCarrierDist, S.prevHorizCarrierDist, S.prevCarrierTick, S.prevCarrierModel, S.carrierClearFrames, S.feintConfirmFrames = nil, nil, 0, nil, 0, 0
    S.prevCarrierLatVel, S.prevCarrierLatVelModel, S.prevCarrierLatVelTick = 0, nil, 0
    S.lastAntiGhostBallPos, S.lastAntiGhostBallTick, S.activeKickOriginPos, S.shotOriginPos, S.shotOriginDist = nil, 0, nil, nil, 0
    S.lastGrassBounceResetClock, S.lastAdvanceTick = 0, -1
    S.lastHighBounceClock, S.lastKickOriginTime, S.lastShotNumber, S.hasExactPitchFloor = 0, nil, nil, false
    S.heldMoveKeys, S.thumbstickActive = {}, false
    resetDiveState(nil, nil, true, os.clock())
    local root = char:WaitForChild("HumanoidRootPart", 5)
    if root then task.wait(0.25); detectNearestGoal(root, false) end
end))

local function alignRootToField(root, alpha)
    if not root or not root.Parent then return end
    local targetLook = Vector3.new(S.goalNormal.X, 0, S.goalNormal.Z)
    if targetLook.Magnitude > 0.05 then
        root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, root.Position + targetLook.Unit), alpha or 0.55)
    end
end

-- =========================================================================
-- SALTO POTENCIADO + DIVE RASO CON LANZAMIENTO INSTANTÁNEO (0MS)
-- =========================================================================
local function isEffectivelyGrounded(root, hum, now, allowEmergency)
    if not root or not hum then return false end
    if hum.FloorMaterial ~= Enum.Material.Air then return true end
    local rootHeightAboveFloor = root.Position.Y - (S.cachedPitchFloorY or 8.17)
    if (now - (S.lastGroundedClock or 0)) <= 0.16 and rootHeightAboveFloor <= 4.35 then
        return true
    end
    if allowEmergency and rootHeightAboveFloor <= 4.65 and math.abs(root.AssemblyLinearVelocity.Y) <= 14.0
        and not S.isPureJumping and not S.isDiving and not S.isPreparingAirDive then
        return true
    end
    return false
end

local function executeNaturalParabolicJump(root, hum, now, verticalBoost, initialLatSpeed, liftDuration)
    if not Config.AutoJump or not Config.Enabled or not root or not root.Parent or not hum or not hum.Parent then return false end
    if (now - S.lastJumpClock) < 0.32 then return false end
    if not isEffectivelyGrounded(root, hum, now, true) then return false end

    S.lastJumpClock, S.jumpTakeoffClock, S.lastActionClock = now, now, now
    S.scriptInitiatingJump, S.scriptJumpProtectUntil = true, now + 0.38
    sendKey(Enum.KeyCode.Q, false)
    if not S.origJumpPower and hum.JumpPower > 0 then S.origJumpPower = hum.JumpPower end
    sendKey(Enum.KeyCode.Space, true)
    hum.Jump = true
    pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)

    local cur = root.AssemblyLinearVelocity
    local boostVy = math.clamp(verticalBoost or 68, 44, 112)
    local hasLat = (initialLatSpeed ~= nil) and (math.abs(initialLatSpeed) > 0.1)
    root.AssemblyLinearVelocity = Vector3.new(
        hasLat and (S.goalRight.X * initialLatSpeed) or cur.X,
        math.max(cur.Y, boostVy),
        hasLat and (S.goalRight.Z * initialLatSpeed) or cur.Z
    )

    S.launchImpulseActive = false
    S.airLiftActive, S.airLiftStartClock = true, now
    S.airLiftUntil = now + math.clamp(liftDuration or 0.12, 0.07, 0.18)
    S.airLiftTargetVy, S.airLiftTargetY, S.airLiftLatSpeed = boostVy, nil, hasLat and initialLatSpeed or 0

    delayInput(0.06, function() sendKey(Enum.KeyCode.Space, false) end)
    delayInput(0.09, function() if hum and hum.Parent then hum.Jump = false end end)
    delayInput(0.20, function() S.scriptInitiatingJump = false end)
    return true
end

local function applyAirLiftAssist(root, hum, now)
    if not S.airLiftActive or (S.isDiving and not S.isAerialDiving) or not Config.Enabled or now >= S.airLiftUntil then
        S.airLiftActive = false; return
    end
    if S.airLiftTargetY and root.Position.Y >= S.airLiftTargetY then
        S.airLiftActive = false; return
    end
    local cur = root.AssemblyLinearVelocity
    local elapsed = math.max(0, now - ((S.airLiftStartClock > 0) and S.airLiftStartClock or S.jumpTakeoffClock))
    local gravComp = math.max(workspace.Gravity, 120) * 0.88
    local newVy = math.max(cur.Y, S.airLiftTargetVy - (gravComp * elapsed))
    if math.abs(S.airLiftLatSpeed) > 0.1 then
        root.AssemblyLinearVelocity = Vector3.new(
            cur.X + (S.goalRight.X * S.airLiftLatSpeed - cur.X) * 0.85,
            newVy,
            cur.Z + (S.goalRight.Z * S.airLiftLatSpeed - cur.Z) * 0.85
        )
    else
        root.AssemblyLinearVelocity = Vector3.new(cur.X, newVy, cur.Z)
    end
end

local function triggerGKReactionSkill(now, allowSuperDefenseB)
    if not Config.Enabled then return end
    if Config.AutoGKSkillBackup and (now - S.lastSkillVClock) >= 1.9 then
        S.lastSkillVClock = now
        sendKey(Enum.KeyCode.V, true)
        delayInput(0.07, function() sendKey(Enum.KeyCode.V, false) end)
    elseif allowSuperDefenseB and Config.AutoSuperDefenseB and (now - S.lastSkillBClock) >= 2.2 then
        S.lastSkillBClock = now
        sendKey(Enum.KeyCode.B, true)
        delayInput(0.07, function() sendKey(Enum.KeyCode.B, false) end)
    end
end

local function applyGroundLaunchImpulse(root, hum, now, userMoving)
    if S.isAerialDiving or S.isPureJumping or S.isPreparingAirDive or S.airLiftActive then S.launchImpulseActive = false; return end
    if not S.launchImpulseActive or not Config.NaturalLaunchAssist or not Config.Enabled then return end
    if (Config.ManualMovePriority and userMoving and not S.isDiving) or now >= S.launchImpulseUntil then S.launchImpulseActive = false; return end
    local cur = root.AssemblyLinearVelocity
    local blend = ((now - S.lastDiveClock) <= 0.14) and 0.96 or 0.80
    -- Mantener el dive raso pegado al césped sin elevarse
    local lowVy = math.min(cur.Y, 0.6)
    root.AssemblyLinearVelocity = Vector3.new(
        cur.X + (S.launchImpulseVel.X - cur.X) * blend,
        lowVy,
        cur.Z + (S.launchImpulseVel.Z - cur.Z) * blend
    )
end

-- Guía activa durante el vuelo/deslizamiento del dive
local function applyActiveDiveGuidance(root, hum, grassContactY, now)
    if not Config.Enabled or not root or not root.Parent then return end
    local liveTarget = S.activeDiveTargetPos
    if not liveTarget then return end

    if (S.isPureJumping or S.isPreparingAirDive) and not S.apexDiveFired and S.apexLaunchCallback then
        local elapsedJump = now - S.jumpTakeoffClock
        local remLat = math.abs((liveTarget - root.Position):Dot(S.goalRight))
        if elapsedJump >= 0.022 and remLat > Config.PureVerticalJumpMaxLat then
            S.apexLaunchCallback()
            return
        end
    end

    if not S.isDiving and not S.isAerialDiving then return end
    local elapsed = now - S.lastDiveClock
    if elapsed < 0 or elapsed > 0.46 then return end

    local liveAboveGrass = liveTarget.Y - grassContactY

    -- Upgrade Raso -> Aéreo SOLO si el tiro realmente va alto (>= HighShotMinAboveGrass + 0.65)
    if not S.isAerialDiving and not S.upgradedLowToAirThisDive and Config.AutoJump
        and elapsed <= 0.14 and liveAboveGrass >= (Config.HighShotMinAboveGrass + 0.65) and liveAboveGrass <= Config.MaxJumpCrossbarY then
        S.upgradedLowToAirThisDive = true
        S.isAerialDiving = true
        S.lastDiveWasLow = false
        S.launchImpulseActive = false
        if hum and hum.Parent then
            hum.Jump = true
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
            delayInput(0.08, function() if hum and hum.Parent then hum.Jump = false end end)
        end
    end

    local latOffset = (liveTarget - root.Position):Dot(S.goalRight)
    local absRem = math.abs(latOffset)
    local side = (latOffset >= 0) and 1 or -1
    local curV = root.AssemblyLinearVelocity
    local remTime = math.max(0.055, (S.activeDiveEta or 0.28) - elapsed)
    local grav = math.max(workspace.Gravity, 120)

    if S.isAerialDiving then
        local leadAbs = (absRem > 0.30) and (absRem + 1.2) or 0
        local desiredLat = (absRem > 0.30) and (side * math.clamp((leadAbs / remTime) * 1.22, 18, 82)) or (curV:Dot(S.goalRight) * 0.88)
        -- Compensar 1.45 studs extra para que el torso/brazos horizontales alcancen la escuadra
        local targetHandY = math.clamp(liveTarget.Y + 1.45, grassContactY + 4.8, grassContactY + 20.4)
        local heightDiff = targetHandY - root.Position.Y
        local desiredVy = curV.Y
        if elapsed <= 0.22 and heightDiff > 0.45 then
            local climbVy = math.clamp(math.sqrt(2 * grav * math.min(heightDiff + 0.55, 14.5)) * 1.12, 26.0, 84.0)
            desiredVy = math.max(curV.Y, climbVy)
        end
        local newVx = curV.X + ((S.goalRight.X * desiredLat) - curV.X) * 0.72
        local newVz = curV.Z + ((S.goalRight.Z * desiredLat) - curV.Z) * 0.72
        root.AssemblyLinearVelocity = Vector3.new(newVx, desiredVy, newVz)
    else
        -- Dive Raso: estirada lateral explosiva y pegada al césped
        local leadAbs = (absRem > 0.20) and (absRem + 1.55) or 0
        local desiredLat = (absRem > 0.20) and (side * math.clamp((leadAbs / remTime) * 1.36, 36, 124)) or (curV:Dot(S.goalRight) * 0.92)
        local lowVy = math.min(curV.Y, 0.6)
        local newVx = curV.X + ((S.goalRight.X * desiredLat) - curV.X) * 0.86
        local newVz = curV.Z + ((S.goalRight.Z * desiredLat) - curV.Z) * 0.86
        root.AssemblyLinearVelocity = Vector3.new(newVx, lowVy, newVz)
    end
end

local function triggerDefinitiveDiveOrJump(root, hum, targetPos, grassContactY, forceJumpForHighBounce, eta, shotSpeed, isPointBlankShot, isHighThreatShot, currentBallDist, maxDiveDistAllowed, userMovingNow)
    local now = os.clock()
    if currentBallDist and currentBallDist > (maxDiveDistAllowed or Config.MaxBallDiveDist) then return end

    local goalCenterLine = S.myGoalPos + S.goalNormal * S.goalLineOffset
    local keeperDistFromGoal = (root.Position - goalCenterLine).Magnitude
    local targetLat = (targetPos - goalCenterLine):Dot(S.goalRight)
    local lateral = (targetPos - root.Position):Dot(S.goalRight)
    local absLat, sideSign = math.abs(lateral), (lateral >= 0) and 1 or -1
    local ballHeightAboveGrass = targetPos.Y - grassContactY

    local isActionIdle = (not S.isDiving and not S.isPureJumping and not S.isPreparingAirDive)
    if S.spentAt then return "Tiro atendido" end
    if not isActionIdle then return "Acción anterior" end
    if S.actedShotId==S.currentShotId or S.diveCommittedShotId==S.currentShotId then return "Tiro atendido" end
    local lockUntil=Config.SingleDefinitiveDive and S.diveLockedUntil or S.postDiveLockUntil
    if now<lockUntil then return "Recuperación" end
    if (now-S.lastActionClock)<(((shotSpeed or 0)>=75 or isPointBlankShot) and 0.06 or 0.12) then return "Acción reciente" end
    if not isEffectivelyGrounded(root, hum, now, isPointBlankShot or isHighThreatShot or ((eta or 9) <= 0.50)) then return "En el aire" end

    local minJumpHeight = forceJumpForHighBounce and math.max(4.45, Config.HighShotMinAboveGrass - 0.10) or Config.HighShotMinAboveGrass
    local isHighBall = Config.AutoJump and (ballHeightAboveGrass <= Config.MaxJumpCrossbarY) and (ballHeightAboveGrass >= minJumpHeight)

    -- =====================================================================
    -- MODO 1: DIVE ALTO / ESCUADRA POTENCIADO (SPACE -> LANZAMIENTO 0MS Q)
    -- =====================================================================
    if isHighBall then
        local grav = math.max(workspace.Gravity, 120)
        local aimHandY = targetPos.Y + 1.45
        local currentKeeperAboveGrass = math.max(2.5, root.Position.Y - grassContactY)
        local neededRise = math.clamp(aimHandY - currentKeeperAboveGrass, 2.0, 18.5)
        local neededVy = math.clamp(math.sqrt(2 * grav * neededRise) * math.clamp(Config.JumpHeightBoost, 1.0, 1.85), 48, 108)
        local totalEta = math.clamp(eta or 0.40, 0.11, 0.88)
        local parabolicLatSpd = (absLat > 0.25) and (sideSign * math.clamp(((absLat + 1.2) / totalEta) * 1.22, math.clamp(absLat * 5.6, 18, 44), 82)) or 0
        local lateralDir = S.goalRight * sideSign

        local safeApexDelay = (totalEta <= 0.45 or (shotSpeed or 0) >= 82 or isPointBlankShot)
            and 0.018 or math.clamp(Config.AirDiveApexDelay, 0.018, 0.045)
        local totalDuration = safeApexDelay + math.clamp(0.36 + math.max(0, absLat - 7.0) * 0.010, 0.36, 0.48)

        if executeNaturalParabolicJump(root, hum, now, neededVy, parabolicLatSpd, math.clamp(safeApexDelay + 0.09, 0.08, 0.18)) then
            S.diveSequenceId += 1
            local mySeq = S.diveSequenceId
            if absLat > 0.25 then
                S.scriptDrivingMove, S.activeSteerVector, S.activeSteerUntil = true, lateralDir, now + totalDuration
                hum:Move(lateralDir, false)
                pressScriptDirKey(lateralDir)
            end
            alignRootToField(root, 0.94)
            S.airLiftTargetY = aimHandY + 0.8

            reserveDive(now,"Salto")
            Shot.finishBy=now+totalDuration
            S.diveLockedUntil, S.lastDiveLat, S.lastDiveTargetHeight, S.lastDiveWasLow, S.lastDiveSpeed = now + totalDuration + 0.05, targetLat, ballHeightAboveGrass, false, shotSpeed or 0
            S.activeDiveTargetPos, S.activeDiveGrassY, S.activeDiveEta = targetPos, grassContactY, totalEta
            S.postDiveLockUntil, S.diveForwardGuardUntil = now + math.min(totalDuration, 0.42), now + totalDuration + 0.05
            S.isPreparingAirDive, S.isPureJumping, S.isAerialDiving = true, true, true
            S.apexDiveFired = false
            S.lastDiveClock, S.lastDiveSide = now, sideSign

            -- No intercalar otra habilidad entre el despegue y Q.
            local backup=isPointBlankShot or isHighThreatShot or absLat>=2 or totalEta<=0.80

            local function launchApexDiveQ()
                if not S.isPreparingAirDive or (Shot.finishBy and os.clock()>=Shot.finishBy) or S.apexDiveFired or mySeq ~= S.diveSequenceId or not root or not root.Parent or not hum or not hum.Parent then return end
                S.apexDiveFired = true
                if not S.spentAt or not Shot.action or Shot.action.id~=S.currentShotId then return end
                sendKey(Enum.KeyCode.Space, false)
                hum.Jump = false

                local liveTarget = (typeof(S.activeDiveTargetPos) == "Vector3") and S.activeDiveTargetPos or targetPos
                local liveAboveGrass = liveTarget.Y - grassContactY
                local remLat = (liveTarget - root.Position):Dot(S.goalRight)
                local remAbsLat = math.abs(remLat)
                local diveSide = (remAbsLat > 0.22) and ((remLat >= 0) and 1 or -1) or sideSign

                local isSoftCenterLob = ((shotSpeed or 0) < 52) and (remAbsLat <= 1.20) and (absLat <= 1.20) and (not isPointBlankShot) and (not isHighThreatShot)
                local canDiveQ = Config.AutoDive and (keeperDistFromGoal <= 44.0) and (not isSoftCenterLob)
                S.isPreparingAirDive, S.isPureJumping, S.isDiving, S.isAerialDiving = false, not canDiveQ, canDiveQ, true
                S.isPointBlankDiving = (canDiveQ and isPointBlankShot and Config.PointBlankReflex)
                S.lastDiveClock = os.clock()
                alignRootToField(root, 0.96)

                if remAbsLat > 0.25 then
                    local dirVec = S.goalRight * diveSide
                    S.scriptDrivingMove, S.activeSteerVector, S.activeSteerUntil = true, dirVec, os.clock() + math.max(0.24, totalDuration - safeApexDelay)
                    hum:Move(dirVec, false)
                    pressScriptDirKey(dirVec)
                else
                    S.activeSteerUntil = 0
                    releaseScriptMoveControl(hum, isUserManuallyMoving(hum, os.clock()))
                end

                local sent=canDiveQ and Shot.pressQ()
                if backup and not sent then triggerGKReactionSkill(os.clock(),isHighThreatShot or isPointBlankShot) end
                S.lastDiveSide, S.lastDiveLat, S.lastDiveTargetHeight = diveSide, (liveTarget - goalCenterLine):Dot(S.goalRight), liveAboveGrass

                local remTime = math.max(0.08, totalEta - safeApexDelay)
                local curAirV = root.AssemblyLinearVelocity
                local desiredLatSpd = (remAbsLat > 0.25) and (diveSide * math.clamp(((remAbsLat + 1.2) / remTime) * 1.22, math.clamp(remAbsLat * 5.8, 18, 44), 82)) or 0
                local blendedLatSpd = curAirV:Dot(S.goalRight) * 0.10 + desiredLatSpd * 0.90

                local heightRem = (liveTarget.Y + 1.45) - root.Position.Y
                local holdApexVy = curAirV.Y
                if heightRem > 0.30 then
                    holdApexVy = math.max(curAirV.Y, math.clamp(math.sqrt(2 * grav * math.clamp(heightRem + 0.65, 0.8, 15.0)) * 1.12, 32.0, 88.0))
                end
                S.airLiftActive = false
                local airLaunchVec = Vector3.new(S.goalRight.X * blendedLatSpd, holdApexVy, S.goalRight.Z * blendedLatSpd)
                root.AssemblyLinearVelocity = airLaunchVec

                -- Reforzar 1 frame después por si la animación Q de BL:R amortigua la velocidad vertical
                task.defer(function()
                    if mySeq == S.diveSequenceId and root and root.Parent and S.isAerialDiving then
                        local vNow = root.AssemblyLinearVelocity
                        root.AssemblyLinearVelocity = Vector3.new(
                            vNow.X + (airLaunchVec.X - vNow.X) * 0.75,
                            math.max(vNow.Y, holdApexVy * 0.95),
                            vNow.Z + (airLaunchVec.Z - vNow.Z) * 0.75
                        )
                    end
                end)
            end

            S.apexLaunchCallback = launchApexDiveQ
            task.delay(safeApexDelay, launchApexDiveQ)
            task.delay(totalDuration, function()
                if mySeq == S.diveSequenceId then
                    sendKey(Enum.KeyCode.Q, false)
                    releaseScriptDirKey()
                    if hum and hum.Parent then hum.Jump = false end
                    S.airLiftActive, S.isDiving, S.isPointBlankDiving, S.isAerialDiving, S.isPureJumping, S.isPreparingAirDive, S.activeSteerUntil, S.activeDiveTargetPos, S.apexLaunchCallback = false, false, false, false, false, false, 0, nil, nil
                    releaseScriptMoveControl(hum, isUserManuallyMoving(hum, os.clock()))
                end
            end)
            return
        end
    end

    -- =====================================================================
    -- MODO 2: DIVE RASO DIRECTO CON A/D + Q AL INSTANTE (SIN SALTAR)
    -- =====================================================================
    if not Config.AutoDive then sendKey(Enum.KeyCode.Q, false); return "Dive apagado" end

    S.diveSequenceId += 1
    local mySeq = S.diveSequenceId
    local diveDuration = math.clamp(0.38 + math.max(0, absLat - 7.0) * 0.011, 0.38, 0.54)
    local hasSideOffset = (absLat > Config.SideDiveThreshold)

    reserveDive(now,"Raso")
    Shot.finishBy=now+diveDuration
    S.diveLockedUntil, S.lastDiveLat, S.lastDiveTargetHeight, S.lastDiveWasLow, S.lastDiveSpeed = now + 0.44, targetLat, ballHeightAboveGrass, true, shotSpeed or 0
    S.activeDiveTargetPos, S.activeDiveGrassY, S.activeDiveEta = targetPos, grassContactY, math.clamp(eta or 0.28, 0.10, 0.56)
    S.postDiveLockUntil, S.diveForwardGuardUntil = now + 0.34, now + math.max(0.38, diveDuration + 0.04)
    S.airLiftActive, S.apexLaunchCallback, S.apexDiveFired, S.upgradedLowToAirThisDive = false, nil, false, false
    S.isDiving, S.isPointBlankDiving, S.isAerialDiving, S.isPureJumping, S.isPreparingAirDive = true, (isPointBlankShot and Config.PointBlankReflex), false, false, false
    S.lastDiveClock, S.jumpTakeoffClock, S.lastActionClock, S.lastDiveSide = now, now, now, hasSideOffset and sideSign or 0

    -- Neutralizar teclas previas del jugador y garantizar Space apagado para mantener el dive 100% raso
    sendKey(Enum.KeyCode.Space, false)
    if hum and hum.Parent then hum.Jump = false end
    alignRootToField(root, 0.98)

    if hasSideOffset then
        local lateralDir = S.goalRight * sideSign
        S.scriptDrivingMove, S.activeSteerVector, S.activeSteerUntil = true, lateralDir, now + diveDuration
        hum:Move(lateralDir, false)
        pressScriptDirKey(lateralDir)
    else
        S.activeSteerUntil = 0
        releaseScriptDirKey()
    end

    -- Pulsación única en el mismo frame.
    Shot.pressQ()

    if hasSideOffset then
        local leadLat = absLat + 1.55
        local signedLatSpd = sideSign * math.clamp((leadLat / math.clamp(eta or 0.26, 0.10, 0.46)) * 1.35, math.clamp(leadLat * 6.8, 42, 82), (absLat > 7.5) and 124 or 94)
        local curV = root.AssemblyLinearVelocity
        -- Despegue mínimo de 10.5 st/s solo en t=0 para vencer la fricción del pasto y deslizarse raso al instante
        local turfUnstickVy = math.max(math.min(curV.Y, 0.8), 10.5)
        local launchVec = Vector3.new(S.goalRight.X * signedLatSpd, turfUnstickVy, S.goalRight.Z * signedLatSpd)
        root.AssemblyLinearVelocity = launchVec
        if Config.NaturalLaunchAssist then
            S.launchImpulseActive, S.launchImpulseUntil, S.launchImpulseVel = true, now + 0.26, Vector3.new(launchVec.X, 0.4, launchVec.Z)
        end
    end

    if isPointBlankShot or isHighThreatShot or absLat >= 1.5 or ((eta or 1) <= 0.85) then
        triggerGKReactionSkill(now, isHighThreatShot or isPointBlankShot)
    end

    task.delay(diveDuration, function()
        if mySeq == S.diveSequenceId then
            sendKey(Enum.KeyCode.Q, false)
            releaseScriptDirKey()
            if hum and hum.Parent then hum.Jump = false end
            S.isDiving, S.isPointBlankDiving, S.isAerialDiving, S.activeSteerUntil, S.activeDiveTargetPos = false, false, false, 0, nil
            releaseScriptMoveControl(hum, isUserManuallyMoving(hum, os.clock()))
        end
    end)
end

local function evaluatePostMortemGoal(ball, rootPos, goalCenterLine, grassContactY, now)
    if S.currentShotId == S.lastAnalyzedShotId or S.currentShotId <= 0 or (not S.wasInShotFlight and not S.spentAt) then return end
    local ballPos = ball.Position
    local signedDist = (ballPos - goalCenterLine):Dot(S.goalNormal)
    local latDist = math.abs((ballPos - goalCenterLine):Dot(S.goalRight))
    local heightAboveGrass = ballPos.Y - grassContactY
    if (signedDist > S.minGoalDistReachedInShot + 2.5) and ((now - S.shotReleaseClock) > 0.35) then return end

    if ((ball.AssemblyLinearVelocity.Magnitude > 4.0) or ((now - S.shotReleaseClock) < 2.2))
        and signedDist < -1.2 and signedDist > -12.0 and latDist <= (Config.GoalHalfWidth + 1.5) and heightAboveGrass <= 20.4 then
        S.lastAnalyzedShotId = S.currentShotId
        S.goalScoredPauseUntil = now + 2.20
        local predErr = S.lastPredTargetPos and (ballPos - S.lastPredTargetPos).Magnitude or 99
        local keeperErr = (ballPos - rootPos).Magnitude
        local reasonCode = (S.actedShotId ~= S.currentShotId and (string.find(S.lastStateTag, "FEINT", 1, true) or string.find(S.lastStateTag, "VERIFY", 1, true) or S.lastStateTag == "CARRIER_HOLD")) and "[BLOQUEADO_AMAGUE]"
            or (S.actedShotId == S.currentShotId and keeperErr <= 8.5 and "[CRUCE_CERCANO]")
            or (S.actedShotId == S.currentShotId and predErr > 3.8 and "[FALLO_PREDICCION]")
            or (S.actedShotId == S.currentShotId and "[FALTA_ALCANCE]" or "[TIMING_TARDE]")
        local profTag = S.lastShooterProfile and string.format(" | %s/%s%s", S.lastShooterProfile.style, S.lastShooterProfile.flow, S.lastShooterProfile.isAwakened and "[AWK]" or "") or ""
        S.lastPostMortemSummary = string.format("%s Origen=%.0fst | Alt=%.1fst | ErrPred=%.1fst | DistGK=%.1fst%s", reasonCode, S.shotOriginDist, heightAboveGrass, predErr, keeperErr, profTag)
        pushDiagFrame(now, "POST_MORTEM", ">>> CRUCE LOCAL " .. S.lastPostMortemSummary, true)
        local realCopy = table.clone(S.shotRealTrail); table.insert(realCopy, ballPos)
        S.lastGoalReplay = { realTrail = realCopy, predTrail = table.clone(S.lastPredictedTrail), keeperPos = rootPos, reason = S.lastPostMortemSummary }
    end
end

-- =========================================================================
-- INTERFAZ MODULAR COMPACTA V95.5
-- =========================================================================
local setTelemetry
do
    local sg = Instance.new("ScreenGui")
    sg.Name = "BLR_AutoGK_UI"; sg.ResetOnSpawn = false; sg.Parent = uiParent

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 308, 0, 592); main.Position = UDim2.new(0.02, 0, 0.04, 0)
    main.BackgroundColor3 = Color3.fromRGB(15, 17, 23); main.BorderSizePixel = 0; main.Active = true; main.Parent = sg
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
    local stroke = Instance.new("UIStroke", main); stroke.Color = Color3.fromRGB(0, 230, 145); stroke.Thickness = 1.5

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -16, 0, 22); title.Position = UDim2.new(0, 10, 0, 4); title.BackgroundTransparency = 1; title.Active = true
    title.Text = "BL:R AUTO-GK V95.5 Fix5 [RShift]"; title.TextColor3 = Color3.fromRGB(0, 235, 150)
    title.Font = Enum.Font.GothamBold; title.TextSize = 12; title.TextXAlignment = Enum.TextXAlignment.Left; title.Parent = main

    local activeDragController, dragStartPos, menuStartPos = nil, Vector2.zero, UDim2.new()
    title.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            activeDragController = "MENU"; dragStartPos = Vector2.new(inp.Position.X, inp.Position.Y); menuStartPos = main.Position
        end
    end)

    local telemetryLbl = Instance.new("TextLabel")
    telemetryLbl.Size = UDim2.new(1, -20, 0, 54); telemetryLbl.Position = UDim2.new(0, 10, 0, 27)
    telemetryLbl.BackgroundColor3 = Color3.fromRGB(23, 26, 35); telemetryLbl.TextColor3 = Color3.fromRGB(215, 225, 240)
    telemetryLbl.Font = Enum.Font.Code; telemetryLbl.TextSize = 11
    telemetryLbl.Text = "Estado: V95.5 IA (Salto Alto + Raso + 0ms Launch)\nVel: 0 | Dist: -- | Commit: --\nRival: -- | AWK: No"; telemetryLbl.Parent = main
    Instance.new("UICorner", telemetryLbl).CornerRadius = UDim.new(0, 6)

    local nextHudUpdate, lastHudText = 0, ""
    setTelemetry = function(txt, now)
        if txt ~= lastHudText and now >= nextHudUpdate then lastHudText, nextHudUpdate, telemetryLbl.Text = txt, now + 0.045, txt end
    end

    local toggleUpdaters, sliderUpdaters, sliderControllers = {}, {}, {}
    local function refreshAllUiControls()
        for _, fn in ipairs(toggleUpdaters) do fn() end
        for _, fn in ipairs(sliderUpdaters) do fn() end
    end

    local presetRow = Instance.new("Frame")
    presetRow.Size = UDim2.new(1, -20, 0, 22); presetRow.Position = UDim2.new(0, 10, 0, 85); presetRow.BackgroundTransparency = 1; presetRow.Parent = main

    local presets = {
        { name = "IA V95.5 (SIGILO)", color = Color3.fromRGB(25, 145, 95), apply = function()
            Config.StealthHitbox = true; Config.NativeHitboxBoost = false
            Config.AutoRegulateReaction = true; Config.AntiEarlyDiveGate = true; Config.PointBlankReaction = 0.88; Config.LongRangeReaction = 0.65
            Config.AutoSuperDefenseB = false; Config.PointBlankMaxDist = 56.0; Config.LongRangeStartDist = 88.0; Config.TimingOffset = 0.07
            Config.UltraFastReflex = true; Config.MaxBallDiveDist = 84.0; Config.MaxDiveRange = 82.0; Config.HighShotMinAboveGrass = 4.55; Config.PureVerticalJumpMaxLat = 1.55
            Config.AirDiveApexDelay = 0.028; Config.JumpHeightBoost = 1.42; Config.AutoJump = true; Config.AutoDive = true
            Config.AntiFeintFilter = true; Config.FeintConfirmFrames = 1; Config.AntiGhostRadius = 62.0; Config.AntiGhostBarrier = true
            Config.AntiGhostReachExtender = true; Config.AntiGhostAutoQSync = true; Config.SingleDefinitiveDive = true
            Config.CurveLockAssist = true; Config.CurveReadFrames = 2; Config.ManualMovePriority = true; Config.StyleFlowAwkAI = true; Config.ActiveZoneRadius = 68.0
        end },
        { name = "HITBOX FÍSICA MAX", color = Color3.fromRGB(165, 50, 175), apply = function()
            Config.StealthHitbox = false; Config.NativeHitboxBoost = true; Config.NativeHitboxSize = 24.0
            Config.AutoRegulateReaction = true; Config.AntiEarlyDiveGate = true; Config.PointBlankReaction = 0.92; Config.LongRangeReaction = 0.68
            Config.AutoSuperDefenseB = false; Config.PointBlankMaxDist = 58.0; Config.LongRangeStartDist = 90.0; Config.TimingOffset = 0.08
            Config.UltraFastReflex = true; Config.MaxBallDiveDist = 86.0; Config.MaxDiveRange = 84.0; Config.HighShotMinAboveGrass = 4.45; Config.PureVerticalJumpMaxLat = 1.50
            Config.AirDiveApexDelay = 0.025; Config.JumpHeightBoost = 1.48; Config.AutoJump = true; Config.AutoDive = true
            Config.AntiFeintFilter = true; Config.FeintConfirmFrames = 1; Config.AntiGhostRadius = 68.0; Config.AntiGhostBarrier = true
            Config.AntiGhostReachExtender = true; Config.AntiGhostAutoQSync = true; Config.SingleDefinitiveDive = true
            Config.CurveLockAssist = true; Config.CurveReadFrames = 2; Config.ManualMovePriority = true; Config.StyleFlowAwkAI = true; Config.ActiveZoneRadius = 68.0
        end },
        { name = "DISIMULADO", color = Color3.fromRGB(45, 105, 145), apply = function()
            Config.StealthHitbox = true; Config.NativeHitboxBoost = false
            Config.AutoRegulateReaction = true; Config.AntiEarlyDiveGate = true; Config.PointBlankReaction = 0.74; Config.LongRangeReaction = 0.58
            Config.AutoSuperDefenseB = false; Config.PointBlankMaxDist = 50.0; Config.LongRangeStartDist = 82.0; Config.TimingOffset = 0.03
            Config.UltraFastReflex = false; Config.MaxBallDiveDist = 76.0; Config.MaxDiveRange = 74.0; Config.HighShotMinAboveGrass = 4.75; Config.PureVerticalJumpMaxLat = 1.80
            Config.AirDiveApexDelay = 0.038; Config.JumpHeightBoost = 1.28; Config.AutoJump = true; Config.AutoDive = true
            Config.AntiFeintFilter = true; Config.FeintConfirmFrames = 2; Config.AntiGhostRadius = 38.0; Config.AntiGhostBarrier = false
            Config.AntiGhostReachExtender = false; Config.AntiGhostAutoQSync = false; Config.SingleDefinitiveDive = true
            Config.CurveLockAssist = true; Config.CurveReadFrames = 2; Config.StyleFlowAwkAI = true
            Config.ShowVisuals = false; Config.ShowAttackerAim = false; hideVisuals(); hideAttackerAimVisuals()
        end }
    }

    for i, p in ipairs(presets) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0.32, 0, 1, 0); b.Position = UDim2.new((i - 1) * 0.34, 0, 0, 0)
        b.BackgroundColor3 = p.color; b.Text = p.name; b.TextColor3 = Color3.fromRGB(255, 255, 255)
        b.Font = Enum.Font.GothamBold; b.TextSize = 9; b.Parent = presetRow
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
        b.MouseButton1Click:Connect(function() p.apply(); refreshAllUiControls(); saveUserConfig() end)
    end

    local tabRow = Instance.new("Frame")
    tabRow.Size = UDim2.new(1, -20, 0, 24); tabRow.Position = UDim2.new(0, 10, 0, 111)
    tabRow.BackgroundColor3 = Color3.fromRGB(24, 27, 36); tabRow.Parent = main
    Instance.new("UICorner", tabRow).CornerRadius = UDim.new(0, 6)

    local tabPages, tabButtons = {}, {}
    for idx, tName in ipairs({"[1] IA REACCIÓN", "[2] SIGILO / AG", "[3] VISUAL/DIAG"}) do
        local page = Instance.new("Frame")
        page.Size = UDim2.new(1, -20, 0, 386); page.Position = UDim2.new(0, 10, 0, 140)
        page.BackgroundTransparency = 1; page.Visible = (idx == 1); page.Parent = main
        tabPages[idx] = page

        local tb = Instance.new("TextButton")
        tb.Size = UDim2.new(1 / 3, 0, 1, 0); tb.Position = UDim2.new((idx - 1) / 3, 0, 0, 0)
        tb.BackgroundColor3 = (idx == 1) and Color3.fromRGB(0, 165, 110) or Color3.fromRGB(24, 27, 36)
        tb.Text = tName; tb.TextColor3 = Color3.fromRGB(255, 255, 255)
        tb.Font = Enum.Font.GothamBold; tb.TextSize = 10; tb.Parent = tabRow
        Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 6)
        tabButtons[idx] = tb
        tb.MouseButton1Click:Connect(function()
            for j = 1, #tabPages do
                tabPages[j].Visible = (j == idx)
                tabButtons[j].BackgroundColor3 = (j == idx) and Color3.fromRGB(0, 165, 110) or Color3.fromRGB(24, 27, 36)
            end
        end)
    end

    local function makeTabToggle(parentFrame, text, yPos, configKey, onToggle)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 0, 22); btn.Position = UDim2.new(0, 0, 0, yPos)
        btn.TextColor3 = Color3.fromRGB(255, 255, 255); btn.Font = Enum.Font.GothamBold; btn.TextSize = 11; btn.Parent = parentFrame
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
        local function syncVisual()
            local val = Config[configKey]
            btn.BackgroundColor3 = val and Color3.fromRGB(25, 118, 78) or Color3.fromRGB(44, 47, 58)
            btn.Text = text .. (val and ": ON" or ": OFF")
        end
        syncVisual(); table.insert(toggleUpdaters, syncVisual)
        local function toggle()
            Config[configKey] = not Config[configKey]
            syncVisual()
            if onToggle then onToggle(Config[configKey]) end
            saveUserConfig()
        end
        btn.MouseButton1Click:Connect(toggle)
        return toggle
    end

    local function makeTabSlider(parentFrame, labelPrefix, yPos, minVal, maxVal, configKey, fmtStr)
        local holder = Instance.new("Frame")
        holder.Size = UDim2.new(1, 0, 0, 29); holder.Position = UDim2.new(0, 0, 0, yPos)
        holder.BackgroundColor3 = Color3.fromRGB(25, 28, 38); holder.Parent = parentFrame
        Instance.new("UICorner", holder).CornerRadius = UDim.new(0, 6)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -12, 0, 13); lbl.Position = UDim2.new(0, 6, 0, 2); lbl.BackgroundTransparency = 1
        lbl.TextColor3 = Color3.fromRGB(220, 230, 245); lbl.Font = Enum.Font.Code; lbl.TextSize = 10
        lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = holder

        local track = Instance.new("TextButton")
        track.Size = UDim2.new(1, -16, 0, 8); track.Position = UDim2.new(0, 8, 0, 16)
        track.BackgroundColor3 = Color3.fromRGB(48, 52, 66); track.Text = ""; track.AutoButtonColor = false; track.Parent = holder
        Instance.new("UICorner", track).CornerRadius = UDim.new(0, 4)

        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(0.5, 0, 1, 0); fill.BackgroundColor3 = Color3.fromRGB(0, 215, 140); fill.BorderSizePixel = 0; fill.Parent = track
        Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 4)

        local function syncSlider()
            local v = math.clamp(Config[configKey], minVal, maxVal)
            fill.Size = UDim2.new((v - minVal) / math.max(0.0001, maxVal - minVal), 0, 1, 0)
            lbl.Text = string.format(fmtStr, labelPrefix, v)
        end
        syncSlider(); table.insert(sliderUpdaters, syncSlider)

        local ctrlId = #sliderControllers + 1
        local function applyInputX(x)
            local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
            local rawVal = minVal + rel * (maxVal - minVal)
            Config[configKey] = (configKey == "CurveReadFrames") and math.floor(rawVal + 0.5) or (math.floor(rawVal * 1000 + 0.5) / 1000)
            syncSlider()
        end
        sliderControllers[ctrlId] = applyInputX
        track.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                activeDragController = ctrlId; applyInputX(inp.Position.X)
            end
        end)
    end

    -- PESTAÑA 1
    -- La tecla U y el botón usan la misma transición y la misma configuración.
    local function stopControls()
        Config.Enabled = false
        local char = player.Character
        resetDiveState(nil, nil, true, os.clock())
        S.manualJumpUntil, S.wasHoldingBall = 0, false
        Shot.bind(nil, os.clock())
        hideVisuals()
        hideAttackerAimVisuals()
        clearAntiGhostParts(char, true)
    end
    env.BLR_AutoGK_ReleaseControls = stopControls

    local function showMode()
        nextHudUpdate = 0
        setTelemetry(Config.Enabled and "AUTO-GK ACTIVO  [U]" or "AUTO-GK PAUSADO  [U]\nControl manual", os.clock())
    end
    local toggleAutoGK = makeTabToggle(tabPages[1], "[U] Auto-GK General", 0, "Enabled", function(enabled)
        if not enabled then stopControls() end
        showMode()
    end)
    if not Config.Enabled then showMode() end
    makeTabToggle(tabPages[1], "IA Auto-Regula Ventana", 24, "AutoRegulateReaction")
    makeTabToggle(tabPages[1], "Gate Anti-Dive Lejos (Recomendado)", 48, "AntiEarlyDiveGate")
    makeTabToggle(tabPages[1], "Dive Alto Escuadra (Salto + Q)", 72, "AutoJump")
    makeTabToggle(tabPages[1], "Dive Raso Directo (A/D + Q)", 96, "AutoDive", function(v)
        if not v then
            local char = player.Character
            resetDiveState(char and char:FindFirstChild("HumanoidRootPart"), char and char:FindFirstChildOfClass("Humanoid"), true, os.clock())
        end
    end)
    makeTabToggle(tabPages[1], "Dive único (bloqueo completo)", 120, "SingleDefinitiveDive")
    makeTabToggle(tabPages[1], "Lock de Curva en Tiros Lejanos", 144, "CurveLockAssist")
    makeTabToggle(tabPages[1], "IA Estilo + Flujo + AWK", 168, "StyleFlowAwkAI")
    makeTabToggle(tabPages[1], "Prioridad WASD (Sin Conflicto Dive)", 192, "ManualMovePriority")
    makeTabSlider(tabPages[1], "Reacción Quemarropa", 216, 0.35, 2.50, "PointBlankReaction", "%s: %.2fs")
    makeTabSlider(tabPages[1], "Reacción Tiro Lejano", 250, 0.35, 1.50, "LongRangeReaction", "%s: %.2fs")
    makeTabSlider(tabPages[1], "Dist. Máx. Para Tirarse", 284, 55.0, 110.0, "MaxBallDiveDist", "%s: %.0f st")
    makeTabSlider(tabPages[1], "Potencia Salto Alto", 318, 1.00, 1.85, "JumpHeightBoost", "%s: %.2fx")
    makeTabSlider(tabPages[1], "Umbral Dive Raso vs Alto", 352, 4.00, 8.50, "HighShotMinAboveGrass", "%s: %.2f st")

    -- PESTAÑA 2
    makeTabToggle(tabPages[2], "Sigilo Hitbox (Anti-ShowHitboxes)", 0, "StealthHitbox", function(v)
        if v then
            clearAntiGhostParts(player.Character, true)
            Config.NativeHitboxBoost = false
        else
            Config.NativeHitboxBoost = true
        end
        refreshAllUiControls()
    end)
    makeTabToggle(tabPages[2], "Escudo Anti-Amagues (0ms Rasos)", 24, "AntiFeintFilter")
    makeTabToggle(tabPages[2], "Escudo Anti-Ghost + Dive Reach", 48, "AntiGhostEnabled", function(v)
        if not v then clearAntiGhostParts(player.Character, true) end
    end)
    makeTabToggle(tabPages[2], "Barrera + Sync Q Emergencia", 72, "AntiGhostBarrier", function(v) Config.AntiGhostReachExtender = v; Config.AntiGhostAutoQSync = v end)
    makeTabToggle(tabPages[2], "Modo Penalti / Balón Parado", 96, "PenaltySetPieceMode")
    makeTabToggle(tabPages[2], "Skill V (Accelerate) en t=0", 120, "AutoGKSkillBackup")
    makeTabToggle(tabPages[2], "Permitir B (No-break Dribble)", 144, "AutoSuperDefenseB")
    makeTabSlider(tabPages[2], "Frames Lectura Curva", 176, 1.0, 6.0, "CurveReadFrames", "%s: %.0f fr")
    makeTabSlider(tabPages[2], "Radio Quemarropa IA", 210, 32.0, 70.0, "PointBlankMaxDist", "%s: %.0f studs")
    makeTabSlider(tabPages[2], "Inicio Tiro Lejano IA", 244, 64.0, 115.0, "LongRangeStartDist", "%s: %.0f studs")
    makeTabSlider(tabPages[2], "Radio Anti-Ghost Virtual", 278, 24.0, 74.0, "AntiGhostRadius", "%s: %.1f studs")
    makeTabSlider(tabPages[2], "Ajuste Fino Timing", 312, -0.15, 0.25, "TimingOffset", "%s: %+.2fs")

    -- PESTAÑA 3
    makeTabToggle(tabPages[3], "Esfera Visual Predicción", 0, "ShowVisuals", function(v) if not v then hideVisuals() end end)
    makeTabToggle(tabPages[3], "Visor Mirada + Estilo/AWK", 27, "ShowAttackerAim", function(v) if not v then hideAttackerAimVisuals() end end)
    makeTabToggle(tabPages[3], "IA Guiada por Mirada 3D", 54, "UseAttackerAimAI")
    makeTabToggle(tabPages[3], "Salto en Rebotes Altos", 81, "BounceJumpAssist")
    makeTabToggle(tabPages[3], "Auto-Alinear Cuerpo al Campo", 108, "AutoAlignBody")

    local diagHelpLbl = Instance.new("TextLabel")
    diagHelpLbl.Size = UDim2.new(1, 0, 0, 165); diagHelpLbl.Position = UDim2.new(0, 0, 0, 140)
    diagHelpLbl.BackgroundColor3 = Color3.fromRGB(22, 25, 34); diagHelpLbl.TextColor3 = Color3.fromRGB(185, 200, 225)
    diagHelpLbl.Font = Enum.Font.Code; diagHelpLbl.TextSize = 10; diagHelpLbl.TextWrapped = true
    diagHelpLbl.Text = "V95.5: Salto alto potenciado (1.42x),\nDive raso 100% pegado al césped,\nLanzamiento 0ms sin conflicto WASD,\nAnti-Ghost pose horizontal + físico.\n\n[F8] Log | [F7] 3D Gol | [F6] VFX\n[RShift] Ocultar/Mostrar menú"
    diagHelpLbl.Parent = tabPages[3]
    Instance.new("UICorner", diagHelpLbl).CornerRadius = UDim.new(0, 6)

    local bottomRow = Instance.new("Frame")
    bottomRow.Size = UDim2.new(1, -20, 0, 26); bottomRow.Position = UDim2.new(0, 10, 0, 530); bottomRow.BackgroundTransparency = 1; bottomRow.Parent = main

    local function makeQuickBtn(text, xScale, wScale, color, onClick)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(wScale, 0, 1, 0); b.Position = UDim2.new(xScale, 0, 0, 0); b.BackgroundColor3 = color
        b.Text = text; b.TextColor3 = Color3.fromRGB(255, 255, 255); b.Font = Enum.Font.GothamBold; b.TextSize = 10; b.Parent = bottomRow
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
        b.MouseButton1Click:Connect(function() onClick(b) end)
        return b
    end

    makeQuickBtn("FIJAR ARCO", 0.00, 0.27, Color3.fromRGB(35, 105, 175), function(btn)
        local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if root then detectNearestGoal(root, true); btn.Text = "¡FIJADO!"; task.delay(1.1, function() btn.Text = "FIJAR ARCO" end) end
    end)
    local btnF6 = makeQuickBtn("[F6] VFX", 0.29, 0.21, Color3.fromRGB(115, 75, 165), function(btn)
        btn.Text = dumpSkillAndVfxToClipboard(workspace:FindFirstChild("Football"), S.lastShooterSnapshot and S.lastShooterSnapshot.model) and "¡COPIADO!" or "¡F9!"
        task.delay(1.1, function() btn.Text = "[F6] VFX" end)
    end)
    local btnF7 = makeQuickBtn("[F7] 3D GOL", 0.52, 0.24, Color3.fromRGB(175, 85, 35), function(btn)
        btn.Text = renderPostMortem3DReplay() and "¡3D ACTIVO!" or "SIN GOL"
        task.delay(1.2, function() btn.Text = "[F7] 3D GOL" end)
    end)
    local btnF8 = makeQuickBtn("[F8] LOG", 0.78, 0.22, Color3.fromRGB(75, 115, 95), function(btn)
        btn.Text = exportDiagLogToClipboard() and "¡COPIADO!" or "¡F9!"
        task.delay(1.1, function() btn.Text = "[F8] LOG" end)
    end)

    local xyzLegend = Instance.new("TextLabel")
    xyzLegend.Size = UDim2.new(1, -20, 0, 16); xyzLegend.Position = UDim2.new(0, 10, 0, 562); xyzLegend.BackgroundTransparency = 1
    xyzLegend.Text = "V95.5: Salto Alto + Dive Raso + Lanzamiento 0ms + AG Dive"; xyzLegend.TextColor3 = Color3.fromRGB(155, 170, 195)
    xyzLegend.Font = Enum.Font.Code; xyzLegend.TextSize = 9; xyzLegend.Parent = main

    env.BLR_AutoGK_Jump = trackConn(UserInputService.JumpRequest:Connect(function()
        if not Config.Enabled then return end
        local now = os.clock()
        if not S.scriptInitiatingJump and now >= S.scriptJumpProtectUntil and not S.isPureJumping and not S.isAerialDiving and not S.isPreparingAirDive then
            S.manualJumpUntil, S.lastUserMoveClock = now + 0.70, now
        end
    end))

    local uHeld = false
    trackConn(UserInputService.WindowFocusReleased:Connect(function() uHeld = false end))
    env.BLR_AutoGK_Input = trackConn(UserInputService.InputBegan:Connect(function(inp, gp)
        local kc = inp.KeyCode
        if kc == Enum.KeyCode.U then
            if not uHeld and not gp and not UserInputService:GetFocusedTextBox() then
                uHeld = true
                toggleAutoGK()
            end
            return
        end
        if not Config.Enabled and (MOVE_KEY_SET[kc] or kc == Enum.KeyCode.Space) then return end
        if MOVE_KEY_SET[kc] and kc ~= S.scriptHeldDirKey and not (S.isDiving or S.isAerialDiving or S.isPreparingAirDive) then
            S.heldMoveKeys[kc] = true
        end
        if gp then return end

        local now = os.clock()
        if kc == Enum.KeyCode.Space and not S.scriptInitiatingJump and now >= S.scriptJumpProtectUntil then
            S.lastUserMoveClock, S.manualJumpUntil = now, now + 0.70
        elseif MOVE_KEY_SET[kc] and kc ~= S.scriptHeldDirKey then
            if not (S.isDiving or S.isAerialDiving or S.isPreparingAirDive) then
                S.lastUserMoveClock, S.diveForwardGuardUntil = now, 0
                if not S.isPureJumping then S.activeSteerUntil, S.scriptDrivingMove = 0, false end
            end
        elseif kc == Enum.KeyCode.RightShift then
            main.Visible = not main.Visible
        elseif kc == Enum.KeyCode.F8 then
            btnF8.Text = exportDiagLogToClipboard() and "¡COPIADO!" or "¡F9!"
            task.delay(1.1, function() btnF8.Text = "[F8] LOG" end)
        elseif kc == Enum.KeyCode.F7 then
            btnF7.Text = renderPostMortem3DReplay() and "¡3D ACTIVO!" or "SIN GOL"
            task.delay(1.2, function() btnF7.Text = "[F7] 3D GOL" end)
        elseif kc == Enum.KeyCode.F6 then
            btnF6.Text = dumpSkillAndVfxToClipboard(workspace:FindFirstChild("Football"), S.lastShooterSnapshot and S.lastShooterSnapshot.model) and "¡COPIADO!" or "¡F9!"
            task.delay(1.1, function() btnF6.Text = "[F6] VFX" end)
        end
    end))

    env.BLR_AutoGK_InputChanged = trackConn(UserInputService.InputChanged:Connect(function(inp)
        if inp.KeyCode == Enum.KeyCode.Thumbstick1 then
            S.thumbstickActive = (inp.Position.Magnitude > 0.18)
            if S.thumbstickActive and not (S.isDiving or S.isAerialDiving or S.isPreparingAirDive) then
                S.lastUserMoveClock = os.clock()
                if not S.isPureJumping then S.activeSteerUntil, S.scriptDrivingMove = 0, false end
            end
        end
        if activeDragController and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            if activeDragController == "MENU" then
                local delta = Vector2.new(inp.Position.X, inp.Position.Y) - dragStartPos
                main.Position = UDim2.new(menuStartPos.X.Scale, menuStartPos.X.Offset + delta.X, menuStartPos.Y.Scale, menuStartPos.Y.Offset + delta.Y)
            elseif type(activeDragController) == "number" and sliderControllers[activeDragController] then
                sliderControllers[activeDragController](inp.Position.X)
            end
        end
    end))

    env.BLR_AutoGK_InputEnd = trackConn(UserInputService.InputEnded:Connect(function(inp)
        local kc = inp.KeyCode
        if kc == Enum.KeyCode.U then uHeld = false; return end
        if not Config.Enabled and (MOVE_KEY_SET[kc] or kc == Enum.KeyCode.Space) then return end
        if MOVE_KEY_SET[kc] and kc ~= S.scriptHeldDirKey then
            S.heldMoveKeys[kc], S.lastUserMoveClock = nil, os.clock()
            if not next(S.heldMoveKeys) and not isActionDrivingMovement(os.clock()) then
                releaseScriptMoveControl(player.Character and player.Character:FindFirstChildOfClass("Humanoid"), false)
            end
        elseif kc == Enum.KeyCode.Space and not S.scriptInitiatingJump and os.clock() >= S.scriptJumpProtectUntil then
            S.lastUserMoveClock = os.clock()
        elseif kc == Enum.KeyCode.Thumbstick1 then
            S.thumbstickActive, S.lastUserMoveClock = false, os.clock()
        end
        if activeDragController and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
            if type(activeDragController) == "number" then saveUserConfig() end
            activeDragController = nil
        end
    end))
end

local function formatShooterHudLine(aimData, activeProfile, awkAlert, now)
    local hbMode = Config.StealthHitbox and "AG:SIGILO" or "AG:FÍSICO"
    local agStatus = ((now - S.lastAntiGhostContactClock) < 0.35) and (" | " .. hbMode .. " cerca") or (" | " .. hbMode)
    if activeProfile and activeProfile.style ~= "?" then
        local awkTag = activeProfile.isAwakened and "[AWK ACTIVO]" or (awkAlert and ("AWK:" .. awkAlert) or "AWK:No")
        return string.format("%s/%s [%s] | %s%s", activeProfile.style, activeProfile.flow, activeProfile.trajMode, awkTag, agStatus)
    end
    if awkAlert then return string.format("AWK ACTIVO: %s%s", awkAlert, agStatus) end
    if aimData then
        local pt = aimData.aimPoint3D or aimData.rayEndPos
        return string.format("Mira[%s]: %.0f,%.1f,%.0f%s", aimData.onGoalFrame and "AL ARCO" or (aimData.lookingAtGoalSide and "CAMPO" or "AFUERA"), pt.X, pt.Y, pt.Z, agStatus)
    end
    return "Estilo/Flujo: Esperando | AWK: No" .. agStatus
end

local function runAutoGKStep()
    if not Config.Enabled then return end
    local now = os.clock()
    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end

    if Shot.finishBy and now>Shot.finishBy+0.050 then
        Shot.finishBy=nil
        if S.isDiving or S.isPureJumping or S.isPreparingAirDive then
            -- Si la tarea de fin no se ejecutó tras una pausa, cerrar solo las
            -- teclas propias. Conservar spentAt hasta el siguiente remate.
            S.diveSequenceId += 1
            S.isDiving, S.isPureJumping, S.isPreparingAirDive = false,false,false
            S.isPointBlankDiving, S.isAerialDiving, S.airLiftActive, S.launchImpulseActive=false,false,false,false
            S.apexLaunchCallback, S.activeDiveTargetPos, S.activeSteerUntil=nil,nil,0
            sendKey(Enum.KeyCode.Q,false)
            releaseScriptDirKey()
            releaseScriptMoveControl(hum,isUserManuallyMoving(hum,now))
            pushDiagFrame(now,"EXPIRE","[FIN] Se liberó una acción vencida",true)
        end
    end
    local isOnPitch = (root.Position.Y < 45)
    local needAutoRelock = isOnPitch and ((root.Position - S.myGoalPos).Magnitude > 88) and (now >= S.nextGoalRelockCheck)
    if (isOnPitch and not S.wasOnPitch) or (S.lastRootPos and (root.Position - S.lastRootPos).Magnitude > 45) or needAutoRelock then
        S.nextGoalRelockCheck = now + 0.75
        detectNearestGoal(root, false)
    end
    S.wasOnPitch, S.lastRootPos = isOnPitch, root.Position

    if hum.FloorMaterial ~= Enum.Material.Air and isOnPitch then
        S.lastGroundedClock = now
        if not S.hasExactPitchFloor then
            local hipOffset = (hum.RigType == Enum.HumanoidRigType.R15 and hum.HipHeight > 0.5)
                and (hum.HipHeight + (root.Size.Y * 0.5)) or 3.00
            S.cachedPitchFloorY = root.Position.Y - hipOffset
        end
        if S.isPureJumping and not S.isDiving and not S.isPreparingAirDive and not S.airLiftActive and (now - S.jumpTakeoffClock) >= 0.16 then
            S.isPureJumping, S.isAerialDiving, S.activeSteerUntil = false, false, 0
        end
    end

    local goalCenterLine = S.myGoalPos + S.goalNormal * S.goalLineOffset
    local keeperDistFromGoal = (root.Position - goalCenterLine).Magnitude
    local inOwnGoalZone = isOnPitch and (keeperDistFromGoal <= Config.ActiveZoneRadius)
    local userMovingNow = isUserManuallyMoving(hum, now)
    local userJumpingNow = isUserManuallyJumping(now)

    local globalAwkAlert = Config.StyleFlowAwkAI and scanGlobalActiveAwakenings(char, now) or nil
    if S.airLiftActive then applyAirLiftAssist(root, hum, now) end
    if S.launchImpulseActive then applyGroundLaunchImpulse(root, hum, now, userMovingNow) end

    if now < S.activeSteerUntil then
        if userMovingNow and not S.isDiving and not S.isPreparingAirDive and not S.isPureJumping then
            S.activeSteerUntil, S.scriptDrivingMove = 0, false
            releaseScriptDirKey()
        else
            S.scriptDrivingMove = true; hum:Move(S.activeSteerVector, false)
        end
    elseif userMovingNow then
        S.diveForwardGuardUntil = 0; releaseScriptMoveControl(hum, true)
    end

    if (S.isDiving or S.isPreparingAirDive or S.airLiftActive or S.launchImpulseActive or now < S.diveForwardGuardUntil) and keeperDistFromGoal <= 24.0 and not userMovingNow then
        local curVel = root.AssemblyLinearVelocity
        local forwardComp = curVel:Dot(S.goalNormal)
        if forwardComp > 0.15 then root.AssemblyLinearVelocity = curVel - S.goalNormal * forwardComp end
    end

    local ball = workspace:FindFirstChild("Football")
    local grassContactY = (S.cachedPitchFloorY or 8.17) + ((ball and ball:IsA("BasePart")) and (ball.Size.Y * 0.5) or 0.775)
    applyActiveDiveGuidance(root, hum, grassContactY, now)

    local currentAwkThreat = (S.lastShooterProfile and S.lastShooterProfile.isAwakened) or (globalAwkAlert ~= nil)
    local function syncAGNow(predTarget, allowEmergency)
        local isAct = S.isDiving or S.isPreparingAirDive or S.airLiftActive or S.launchImpulseActive or S.isPureJumping or ((now - S.lastDiveClock) < 0.55) or ((now - S.lastJumpClock) < 0.55)
        syncAntiGhostHitboxAndTouch(char, root, ball, predTarget, isAct, S.isPointBlankDiving, S.isAerialDiving, currentAwkThreat, S.lastDiveSide, inOwnGoalZone, now, allowEmergency)
    end

    if char:FindFirstChild("Football") then
        if S.trackedFootball then Shot.bind(nil,now) end
        rearmDive()
        hideVisuals(); hideAttackerAimVisuals(); S.wasInShotFlight, S.lastSelfKickClock, S.goalScoredPauseUntil = false, now, 0
        if not S.wasHoldingBall or S.launchImpulseActive or S.airLiftActive or S.isDiving or S.isPureJumping or S.isPreparingAirDive then
            S.wasHoldingBall = true; resetDiveState(root, hum, true, now)
        end
        syncAGNow(nil)
        setTelemetry("¡BALÓN ATRAPADO!\nDespeja libremente\nPosesión propia", now)
        return
    end
    S.wasHoldingBall = false

    if not ball or not ball:IsA("BasePart") then
        if S.trackedFootball then Shot.bind(nil,now) end
        hideVisuals(); hideAttackerAimVisuals(); releaseScriptMoveControl(hum, userMovingNow)
        S.flightSamples, S.measuredCurveLateralAccel = {}, Vector3.zero
        S.prevWasCarried, S.prevCarrierDist, S.prevHorizCarrierDist, S.prevCarrierTick, S.prevCarrierModel = false, nil, nil, 0, nil
        S.prevAttackerModel, S.prevAttackerHorizDir, S.prevAttackerTick, S.smoothedAimLat = nil, nil, 0, nil
        S.prevCarrierLatVel, S.prevCarrierLatVelModel, S.prevCarrierLatVelTick = 0, nil, 0
        S.lastAntiGhostBallPos, S.lastAntiGhostBallTick, S.lastHighBounceClock, S.lastGrassBounceResetClock, S.lastAdvanceTick = nil, 0, 0, 0, -1
        S.carrierClearFrames, S.feintConfirmFrames, S.measuredGravY, S.shotFlightFrames, S.wasInShotFlight = 0, 0, nil, 0, false
        syncAGNow(nil)
        return
    end

    local isBallAtKickoffCenter = (math.abs(ball.Position.X) < 10.0) and (math.abs(ball.Position.Z) < 10.0) and (ball.AssemblyLinearVelocity.Magnitude < 2.0)
    if isBallAtKickoffCenter and (S.wasInShotFlight or S.goalScoredPauseUntil > 0 or S.actedShotId ~= -1) then
        rearmDive()
        S.wasInShotFlight, S.goalScoredPauseUntil = false, 0
        S.actedShotId, S.diveCommittedShotId, S.reDiveCountForShot, S.diveLockedUntil = -1, -1, 0, 0
        S.activeKickOriginPos, S.lastPredTargetPos = nil, nil
    end

    local physCurveAccel = getBallPhysicalCurveAccel(ball)
    local hasPhysCurve = (physCurveAccel.Magnitude > 0.5)
    local spinOmega = getBallAngularSpinOmega(ball)

    if S.trackedFootball~=ball then Shot.bind(ball,now) end
    local isAtFeet, carrierModel, carrierRoot, justKicked, kickTriggeredNow, stateTag = getBallCarrierState(ball, now, grassContactY, char, physCurveAccel, spinOmega)
    checkNextShot(ball,now,stateTag,carrierRoot,kickTriggeredNow,justKicked)
    if isAtFeet then
        S.sideStart=now
        Shot.wasHeld=true
    elseif Shot.wasHeld and justKicked then
        -- No ajustar la curva con el último paso del regate.
        Shot.resetFlight(now)
        Shot.wasHeld=false
    end
    S.lastStateTag = stateTag
    local trackedModel, trackedRoot = resolveTrackedAttacker(ball, carrierModel, char)

    local activeProfile = trackedModel and inspectPlayerStyleFlowAwk(Players:GetPlayerFromCharacter(trackedModel), trackedModel, now)
        or ((S.lastShooterProfile and (now - S.shotReleaseClock) <= 2.5) and S.lastShooterProfile or nil)

    local aimData = (Config.ShowAttackerAim or Config.UseAttackerAimAI) and computeAttacker3DAim(trackedModel, trackedRoot, goalCenterLine, grassContactY, now) or nil
    if aimData and Config.ShowAttackerAim then
        updateAttackerAimVisuals(aimData.originPos, aimData.rayEndPos, aimData.aimPoint3D, aimData.onGoalFrame, aimData.lookingAtGoalSide, aimData.name, aimData.profile)
    else
        hideAttackerAimVisuals()
    end

    if not inOwnGoalZone then
        hideVisuals(); S.wasInShotFlight = false; syncAGNow(nil)
        setTelemetry(string.format("FUERA DE PORTERÍA (%.0fst)\nCamina hacia tu arco\n%s", keeperDistFromGoal, formatShooterHudLine(aimData, activeProfile, globalAwkAlert, now)), now)
        return
    end

    if Config.AutoAlignBody and not userMovingNow and not S.isDiving and not S.isPureJumping and not S.isPreparingAirDive and now >= S.activeSteerUntil and (ball.Position - goalCenterLine).Magnitude <= 145 then
        alignRootToField(root, 0.28)
    end

    local ballVel, hasForceObj = Shot.readVelocity or Vector3.zero, Shot.hasForce
    local liveOmega, liveCurveAccel, directionFlipped, isHighBounceNow = updateLiveCurveMeasurement(ball, ball.Position, ballVel, now, isAtFeet, grassContactY, spinOmega)
    if directionFlipped and activeProfile then S.lastShooterProfile = activeProfile end

    local targetBall=ball
    local ballHasSkillVfx=doesBallHaveActiveSkillVfx(ball,now)
    local isSpecialSkillShot=hasForceObj or ballHasSkillVfx
        or (activeProfile and (activeProfile.isAwakened or activeProfile.trajMode=="TIRO_AWK"))

    if isAtFeet then
        hideVisuals(); S.wasInShotFlight = false; S.goalScoredPauseUntil = 0
        if aimData then
            S.lastShooterSnapshot = aimData
            S.lastShooterProfile = aimData.profile
        end

        local distCarrierToGoal = carrierRoot and (carrierRoot.Position - goalCenterLine).Magnitude or 999
        local isSpecialCharging = isAttackerChargingSpecial(carrierModel, carrierRoot, ball, distCarrierToGoal, now)

        local isValidAimTarget = aimData and aimData.onGoalFrame and aimData.aimLat
            and math.abs(aimData.aimLat) <= (Config.GoalHalfWidth - 1.5)
            and ((now - S.lastFeintSnapClock) > 0.28)
            and (math.abs(aimData.turnRate or 0) <= 2.4)

        local isPositionalHold = (stateTag == "CARRIED" or stateTag == "CHARGING" or stateTag == "FEINT_HOLD" or stateTag == "FEINT_GUARD")
        if Config.UseAttackerAimAI and isValidAimTarget and isPositionalHold and not userMovingNow
            and not S.isDiving and not S.isPureJumping and not S.isPreparingAirDive and (isSpecialCharging or distCarrierToGoal <= 48.0) then
            local smoothedLat = aimData.smoothedAimLat or aimData.aimLat
            local desiredLat = math.clamp(smoothedLat * 0.42, -(Config.GoalHalfWidth - 5.5), Config.GoalHalfWidth - 5.5)
            local desiredPos = goalCenterLine + S.goalRight * desiredLat + S.goalNormal * 1.15
            local moveDiff = Vector3.new(desiredPos.X - root.Position.X, 0, desiredPos.Z - root.Position.Z)
            if moveDiff.Magnitude > 1.8 then
                S.scriptDrivingMove = true
                local stepDir = moveDiff.Unit
                hum:Move(stepDir, false)
                -- Movimiento de colocación más ágil (36 st/s) antes del tiro
                local curV = root.AssemblyLinearVelocity
                local glideSpd = math.min(moveDiff.Magnitude * 5.5, 36.0)
                root.AssemblyLinearVelocity = Vector3.new(stepDir.X * glideSpd, curV.Y, stepDir.Z * glideSpd)
            else
                releaseScriptMoveControl(hum, false)
            end
        elseif not userMovingNow and not isActionDrivingMovement(now) then
            releaseScriptMoveControl(hum, false)
        end

        syncAGNow(nil)
        local blockTag = isSpecialCharging and "CARGA ESPECIAL (ESPERANDO TIRO)"
            or (string.find(stateTag, "FEINT", 1, true) and "ESCUDO ANTI-AMAGUE" or (stateTag == "PENALTY_WAIT" and "PENALTI / BALÓN PARADO" or "EN POSESIÓN"))
        setTelemetry(string.format("%s | %.0fst\nNo se lanza hasta el tiro\n%s", blockTag, distCarrierToGoal, formatShooterHudLine(aimData, activeProfile, globalAwkAlert, now)), now)
        return
    end

    local signedDepth=(ball.Position-goalCenterLine):Dot(S.goalNormal)
    if signedDepth<=0 then
        evaluatePostMortemGoal(ball,root.Position,goalCenterLine,grassContactY,now)
        hideVisuals()
        syncAGNow(nil)
        if not userMovingNow and not isActionDrivingMovement(now) then releaseScriptMoveControl(hum,false) end
        local detail=S.currentShotId==S.lastAnalyzedShotId and S.lastPostMortemSummary or "Balón tras el plano"
        setTelemetry("CRUCE LOCAL\n"..detail.."\nEsperando nueva jugada",now)
        return
    end
    local inbound=-ballVel:Dot(S.goalNormal)
    -- Una pelota libre lenta sigue siendo válida si avanza por sí misma.
    if not justKicked and (inbound<8 or ballVel.Magnitude<Config.MinShotSpeed or carrierRoot) then
        hideVisuals()
        syncAGNow(nil)
        if not userMovingNow and not isActionDrivingMovement(now) then releaseScriptMoveControl(hum,false) end
        setTelemetry("ESPERANDO SALIDA\n"..stateTag.."\nSin orden de dive",now)
        return
    end
    local currentBallDist = (targetBall.Position - goalCenterLine).Magnitude
    local maxAllowedShotDist = (isSpecialSkillShot or (activeProfile and (activeProfile.isAwakened or activeProfile.powerMult >= 1.25)))
        and math.max(Config.MaxDiveRange + 14.0, 96.0) or Config.MaxDiveRange

    if not S.wasInShotFlight and not S.spentAt then
        S.wasInShotFlight = true
        S.goalScoredPauseUntil=0
        advanceShotSession(S.activeKickOriginPos or targetBall.Position, activeProfile)
    end
    if activeProfile and (not S.lastShooterProfile or activeProfile.isAwakened) then
        S.lastShooterProfile = activeProfile
    end

    S.minGoalDistReachedInShot = math.min(S.minGoalDistReachedInShot, currentBallDist)
    if (S.shotFlightFrames <= 14) and (#S.shotRealTrail == 0 or (targetBall.Position - S.shotRealTrail[#S.shotRealTrail]).Magnitude >= 4.0) then
        table.insert(S.shotRealTrail, targetBall.Position)
    end

    if now < S.goalScoredPauseUntil then
        S.prevGoalDistForShot = currentBallDist
        hideVisuals(); syncAGNow(nil)
        setTelemetry(string.format("BALÓN PASÓ LÍNEA | Dist: %.0fst\n%s\n%s", currentBallDist, S.lastPostMortemSummary, formatShooterHudLine(aimData, activeProfile, globalAwkAlert, now)), now)
        return
    end
    S.prevGoalDistForShot = currentBallDist

    local recordThisFrame = (#S.lastPredictedTrail == 0) or (S.shotFlightFrames == 2) or (S.shotFlightFrames == 4)
    local targetPos, eta, shotSpeed, distToGoal, usedOmega, straightTargetPos, highBounceBeforeGoal = predictBallIntercept(
        targetBall, ballVel, root, grassContactY, liveOmega, physCurveAccel, liveCurveAccel, justKicked, nil, isSpecialSkillShot, activeProfile, recordThisFrame
    )

    if not targetPos and Config.CurveLockAssist and not hasPhysCurve
        and (math.abs(liveOmega)>0.025 or liveCurveAccel.Magnitude>7.5) then
        local observed,shift=recentSideCrossing(ball.Position,ballVel,goalCenterLine,now)
        if observed and math.abs(observed)<=Config.GoalHalfWidth and math.abs(shift)<0.45
            and signedDepth/inbound<=0.45 then
            targetPos,eta,shotSpeed,distToGoal,usedOmega,straightTargetPos,highBounceBeforeGoal =
                predictBallIntercept(targetBall,ballVel,root,grassContactY,0,Vector3.zero,Vector3.zero,
                    justKicked,nil,isSpecialSkillShot,activeProfile,recordThisFrame)
            if targetPos then
                targetPos=targetPos+S.goalRight*(observed-(targetPos-goalCenterLine):Dot(S.goalRight))
                straightTargetPos=targetPos
            end
        end
    end
    local activeGoalHalfWidth = (math.abs(usedOmega or 0) > 0.03 or hasPhysCurve) and Config.CurvedGoalHalfWidth or Config.GoalHalfWidth

    if targetPos and eta and shotSpeed and distToGoal and distToGoal <= maxAllowedShotDist then
        local targetLat = (targetPos - goalCenterLine):Dot(S.goalRight)
        local targetHeightAboveGrass = targetPos.Y - grassContactY

        if Config.CurveLockAssist and math.abs(targetLat)>activeGoalHalfWidth then
            local observed=recentSideCrossing(ball.Position,ballVel,goalCenterLine,now)
            if observed and math.abs(observed)<=Config.GoalHalfWidth then
                targetPos=targetPos+S.goalRight*(observed-targetLat)
                targetLat=observed
            end
        end
        if math.abs(targetLat) <= activeGoalHalfWidth and targetHeightAboveGrass <= 22.0 then
            S.lastPredTargetPos = targetPos
            if (S.isDiving or S.isPureJumping or S.isPreparingAirDive) and (S.actedShotId == S.currentShotId) and ((now - S.lastDiveClock) <= 0.44) then
                S.activeDiveTargetPos = targetPos
                S.activeDiveGrassY = grassContactY
                S.activeDiveEta = eta
            end

            local hasRealCurve = (math.abs(usedOmega or 0) > 0.045) or (liveCurveAccel.Magnitude > 9.0) or hasPhysCurve
            if Config.CurveLockAssist and not hasRealCurve and straightTargetPos and S.shotFlightFrames <= 3
                and math.abs((straightTargetPos-targetPos):Dot(S.goalRight))<=1.5 then
                targetPos = straightTargetPos
                targetLat = (targetPos - goalCenterLine):Dot(S.goalRight)
                targetHeightAboveGrass = targetPos.Y - grassContactY
            end

            local lateral = (targetPos - root.Position):Dot(S.goalRight)
            local absLat = math.abs(lateral)
            local isHighShot = Config.AutoJump and (targetHeightAboveGrass >= Config.HighShotMinAboveGrass)
            local isSoftHighLob = isHighShot and (shotSpeed < 56) and (not isSpecialSkillShot)
            local isGrassBounceShot = Config.BounceJumpAssist and (isHighBounceNow or highBounceBeforeGoal or ((now - S.lastHighBounceClock) < 0.75))
                and (targetHeightAboveGrass >= math.max(4.45, Config.HighShotMinAboveGrass - 0.10))

            local isPointBlank = Config.PointBlankReflex and (
                (distToGoal <= Config.PointBlankMaxDist)
                or (S.shotOriginDist > 0 and S.shotOriginDist <= Config.PointBlankMaxDist)
                or (stateTag == "PB_SHOT_0MS" or stateTag == "PENALTY_0MS")
            )

            local shouldCommitDive, tCommit, urgencyRatio, curveUncertaintyHold, zoneBadge, stage1Active, effectiveGateEta = evaluateSmartDiveDecision(
                eta, absLat, targetHeightAboveGrass, isHighShot, shotSpeed, isSoftHighLob,
                isSpecialSkillShot, isGrassBounceShot, isPointBlank, (stateTag == "PENALTY_0MS"),
                currentBallDist, activeProfile, hasRealCurve, usedOmega, S.shotFlightFrames, now
            )

            -- El cálculo de reacción anterior usa los valores originales.
            do
                local rawTarget=targetPos
                targetPos=readKeeperSide(rawTarget,root.Position,goalCenterLine,ball,ballVel,hasRealCurve,now)
                S.lastPredTargetPos=targetPos
                if S.activeDiveTargetPos and S.actedShotId==S.currentShotId and now-S.lastDiveClock<=0.44 then
                    local correction=(targetPos-S.activeDiveTargetPos):Dot(S.goalRight)
                    S.activeDiveTargetPos=S.activeDiveTargetPos+S.goalRight*correction
                end
                lateral=(targetPos-root.Position):Dot(S.goalRight)
                absLat=math.abs(lateral)
            end

            local withinMaxDiveDist = (currentBallDist <= Config.MaxBallDiveDist) or (isSpecialSkillShot and currentBallDist <= (Config.MaxBallDiveDist + 10.0))

            if S.isDiving or S.isPureJumping or S.isPreparingAirDive then
                updateVisualIndicators(targetBall.Position, targetPos, Color3.fromRGB(0, 220, 255))
            elseif not withinMaxDiveDist or not stage1Active or not shouldCommitDive then
                updateVisualIndicators(targetBall.Position, targetPos, Color3.fromRGB(255, 195, 40))
            else
                updateVisualIndicators(targetBall.Position, targetPos, isHighShot and Color3.fromRGB(255, 50, 210) or Color3.fromRGB(45, 255, 110))
            end

            pushDiagFrame(now, string.format("%s_%d_%s", stateTag, S.currentShotId, shouldCommitDive and "GO" or "WAIT"),
                string.format("[%s#%d] Vel=%.0f Dist=%.0f/%.0f ETA=%.2fs Gate=%.2fs Alt=%.1f",
                    stateTag, S.currentShotId, shotSpeed, currentBallDist, Config.MaxBallDiveDist, eta, effectiveGateEta, targetHeightAboveGrass), false)

            local prePositionWindow = math.max(effectiveGateEta + 0.30, 0.90)
            if not S.spentAt and not userMovingNow and not S.isDiving and not S.isPureJumping and not S.isPreparingAirDive and eta <= prePositionWindow and absLat > 1.2 then
                S.scriptDrivingMove = true
                local stepDir = S.goalRight * ((lateral >= 0) and 1 or -1)
                hum:Move(stepDir, false)
                local curV = root.AssemblyLinearVelocity
                local glideSpd = math.min(absLat * 6.0, 38.0)
                root.AssemblyLinearVelocity = Vector3.new(stepDir.X * glideSpd, curV.Y, stepDir.Z * glideSpd)
            elseif not userMovingNow and not isActionDrivingMovement(now) then
                releaseScriptMoveControl(hum, false)
            end

            local blocked=userJumpingNow and "Salto manual" or nil
            if withinMaxDiveDist and shouldCommitDive and not userJumpingNow then
                blocked=triggerDefinitiveDiveOrJump(
                    root, hum, targetPos, grassContactY, isGrassBounceShot, eta, shotSpeed,
                    isPointBlank, isSpecialSkillShot, currentBallDist,
                    isSpecialSkillShot and (Config.MaxBallDiveDist + 10.0) or Config.MaxBallDiveDist,
                    userMovingNow
                )
            end

            syncAGNow(targetPos, justKicked and not userJumpingNow and withinMaxDiveDist)
            local act=Shot.action
            local modeStr
            if act and act.id==S.currentShotId and S.spentAt then
                if act.qAt then
                    modeStr=act.kind..(act.sent and " / Q enviada" or " / falló Q")
                elseif S.isPreparingAirDive then
                    modeStr="Salto / Q pendiente"
                else
                    modeStr="Salto sin Q"
                end
            elseif not withinMaxDiveDist then
                modeStr="Fuera de rango"
            elseif not shouldCommitDive then
                modeStr=curveUncertaintyHold and "Leyendo curva" or "Seguimiento"
            else
                modeStr=blocked or "Sin orden"
                local reason=string.format("HOLD_%d_%s",S.currentShotId,modeStr)
                if Shot.lastBlock~=reason then
                    pushDiagFrame(now,reason,string.format("[ESPERA #%d] %s | ETA=%.0fms",S.currentShotId,modeStr,1000*eta),true)
                    Shot.lastBlock=reason
                end
            end

            setTelemetry(
                string.format("[%s] %s | Alt:%.1fst\nVel:%.0f | Dist:%.0f | ETA:%.2fs (Gate:%.2fs)\n%s",
                    zoneBadge, modeStr, targetHeightAboveGrass, shotSpeed, currentBallDist, eta, effectiveGateEta,
                    formatShooterHudLine(aimData, activeProfile, globalAwkAlert, now)),
                now
            )
            evaluatePostMortemGoal(targetBall, root.Position, goalCenterLine, grassContactY, now)
            return
        end
    end

    hideVisuals(); syncAGNow(nil)
    if not userMovingNow and not isActionDrivingMovement(now) then releaseScriptMoveControl(hum, false) end
    setTelemetry(string.format("Vigilando Arco | %s | Ping: %.0fms\nVel: %.0f | Dist: %.0f st\n%s",
        stateTag, getCachedPing(now) * 1000, ballVel.Magnitude, currentBallDist, formatShooterHudLine(aimData, activeProfile, globalAwkAlert, now)), now)
    evaluatePostMortemGoal(targetBall, root.Position, goalCenterLine, grassContactY, now)
end

env.BLR_AutoGK_PreSim = trackConn(RunService.PreSimulation:Connect(function()
    if not Config.Enabled then return end
    local now = os.clock()
    S.lastPreSimClock = now
    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end
    local userMoving = isUserManuallyMoving(hum, now)
    if S.airLiftActive then applyAirLiftAssist(root, hum, now) end
    if S.launchImpulseActive then applyGroundLaunchImpulse(root, hum, now, userMoving) end
    local ball = workspace:FindFirstChild("Football")
    local grassContactY = (S.cachedPitchFloorY or 8.17) + ((ball and ball:IsA("BasePart")) and (ball.Size.Y * 0.5) or 0.775)
    applyActiveDiveGuidance(root, hum, grassContactY, now)
    if ball and ball:IsA("BasePart") then
        local goalCenterLine = S.myGoalPos + S.goalNormal * S.goalLineOffset
        local inOwnZone = (root.Position.Y < 45) and ((root.Position - goalCenterLine).Magnitude <= Config.ActiveZoneRadius)
        local isAct = S.isDiving or S.isPreparingAirDive or S.airLiftActive or S.launchImpulseActive or S.isPureJumping or ((now - S.lastDiveClock) < 0.55)
        local isAwk = (S.lastShooterProfile and S.lastShooterProfile.isAwakened) or (S.activeAwkAlert ~= nil)
        syncAntiGhostHitboxAndTouch(char, root, ball, S.activeDiveTargetPos or S.lastPredTargetPos, isAct, S.isPointBlankDiving, S.isAerialDiving, isAwk, S.lastDiveSide, inOwnZone, now)
    end
end))

env.BLR_AutoGK_Loop = trackConn(RunService.Heartbeat:Connect(runAutoGKStep))

env.BLR_AutoGK_PostLoop = trackConn(RunService.PostSimulation:Connect(function()
    if not Config.Enabled then return end
    local now = os.clock()
    S.lastPostSimClock = now
    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local ball = workspace:FindFirstChild("Football")
    if ball and ball:IsA("BasePart") then
        local goalCenterLine = S.myGoalPos + S.goalNormal * S.goalLineOffset
        local inOwnZone = (root.Position.Y < 45) and ((root.Position - goalCenterLine).Magnitude <= Config.ActiveZoneRadius)
        local isAct = S.isDiving or S.isPreparingAirDive or S.airLiftActive or S.launchImpulseActive or S.isPureJumping or ((now - S.lastDiveClock) < 0.55)
        local isAwk = (S.lastShooterProfile and S.lastShooterProfile.isAwakened) or (S.activeAwkAlert ~= nil)
        syncAntiGhostHitboxAndTouch(char, root, ball, S.activeDiveTargetPos or S.lastPredTargetPos, isAct, S.isPointBlankDiving, S.isAerialDiving, isAwk, S.lastDiveSide, inOwnZone, now)
    end
    if (now - S.lastPreSimClock) > 0.035 then runAutoGKStep() end
end))

env.BLR_AutoGK_RenderLoop = trackConn(RunService.RenderStepped:Connect(function()
    if not Config.Enabled then return end
    local now = os.clock()
    if (now - S.lastPostSimClock) > 0.045 and (now - S.lastPreSimClock) > 0.045 then runAutoGKStep() end
end))
