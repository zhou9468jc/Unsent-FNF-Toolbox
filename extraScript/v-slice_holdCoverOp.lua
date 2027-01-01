-- ============================================================
-- Unsent's Opponent Hold Cover
-- V-Slice-style opponent hold cover effect
--
-- Opponent:
-- Hold animation only
-- No Start / End animation
--
-- RGB:
-- Disable Note RGB = true  -> Original individual assets
-- Disable Note RGB = false -> Shared shader asset
-- ============================================================

-- ============================================================
-- Settings
-- ============================================================

local limit = 50
local enableHoldCover = getModSetting('holdCover')

if enableHoldCover == nil then
    enableHoldCover = true
end

local holdCoverOffsetX = getModSetting('holdCoverOffsetX')
if holdCoverOffsetX == nil then
    holdCoverOffsetX = 0
end

local holdCoverOffsetY = getModSetting('holdCoverOffsetY')
if holdCoverOffsetY == nil then
    holdCoverOffsetY = 0
end

-- ============================================================
-- RGB Settings
-- ============================================================

local disableNoteRGB = false
local arrowShaderInitialized = false

local function readDisableNoteRGB()
    local value = getPropertyFromClass('states.PlayState', 'SONG.disableNoteRGB')

    if value == true or value == 1 or value == 'true' or getModSetting('disableCoverRGB') == true or getPropertyFromClass('backend.ClientPrefs', 'data.shaders') ~= true then
        return true
    end

    return false
end

local function colorToRGB(color)
    color = tonumber(color)

    if color == nil then
        return {1, 1, 1}
    end

    color = color % 4294967296

    return {
        math.floor(color / 65536) % 256 / 255,
        math.floor(color / 256) % 256 / 255,
        color % 256 / 255
    }
end

local function applyArrowRGBShader(tag, direction)
    if disableNoteRGB then
        return false
    end

    local success, err = pcall(function()
        if not arrowShaderInitialized then
            initLuaShader('arrowRGB')
            arrowShaderInitialized = true
        end

        local path =
            'opponentStrums.members[' ..
            direction ..
            '].rgbShader.r'

        local arrowColor = getProperty(path)

        if arrowColor == nil then
            error('Cannot read opponent arrow RGB: ' .. path)
        end

        setSpriteShader(tag, 'arrowRGB')

        setShaderFloatArray(
            tag,
            'arrowColor',
            colorToRGB(arrowColor)
        )
    end)

    if not success then
        debugPrint("[Unsent's Toolbox] Opponent Hold Cover Shader Error: " .. tostring(err), 'red')
        return false
    end

    return true
end

-- ============================================================
-- Base Offset
--
-- 0 = Purple
-- 1 = Blue
-- 2 = Green
-- 3 = Red
-- ============================================================

local baseOffset = {
    [0] = {-108, -98},
    [1] = {-108, -98},
    [2] = {-108, -98},
    [3] = {-108, -98}
}

-- ============================================================
-- Variables
-- ============================================================

local opponentCovers = {}
local opponentActive = {}
local opponentEndTimers = {}

-- ============================================================
-- Hold Cover Configuration
-- ============================================================

local coverData = {
    [0] = {
        oldImage = 'holdCoverPurple',
        image = 'holdCover-shader',
        hold = 'holdCoverPurple'
    },

    [1] = {
        oldImage = 'holdCoverBlue',
        image = 'holdCover-shader',
        hold = 'holdCoverBlue'
    },

    [2] = {
        oldImage = 'holdCoverGreen',
        image = 'holdCover-shader',
        hold = 'holdCoverGreen'
    },

    [3] = {
        oldImage = 'holdCoverRed',
        image = 'holdCover-shader',
        hold = 'holdCoverRed'
    }
}

-- ============================================================
-- Update Opponent Hold Cover Alpha
-- ============================================================

local function updateShowcaseAlpha(direction)
    local tag = opponentCovers[direction]

    if not tag then
        return
    end

    local strum =
        'opponentStrums.members[' .. direction .. ']'

    local strumVisible = true
    local strumAlpha = 1

    local visibleValue = getProperty(strum .. '.visible')

    if visibleValue ~= nil then
        strumVisible = visibleValue
    end

    local alphaValue = getProperty(strum .. '.alpha')

    if alphaValue ~= nil then
        strumAlpha = tonumber(alphaValue) or 0
    end

    -- 对手箭头隐藏或透明度为 0
    if not strumVisible or strumAlpha <= 0 then
        setProperty(tag .. '.alpha', 0)
        setProperty(tag .. '.visible', false)
        return
    end

    local alpha = 1
    local showcase = getModSetting('showCaseMode')

    if showcase then
        alpha = getModSetting('showCaseStrumAlpha')

        if alpha == nil then
            alpha = 0
        end

        alpha = tonumber(alpha) or 0
    else
        alpha = strumAlpha
    end

    alpha = math.min(1, alpha * 1.5)

    if alpha <= 0 then
        setProperty(tag .. '.alpha', 0)
        setProperty(tag .. '.visible', false)
        return
    end

    setProperty(tag .. '.alpha', alpha)
end

local function updateAllShowcaseAlpha()
    for direction = 0, 3 do
        updateShowcaseAlpha(direction)
    end
end

-- ============================================================
-- Create Opponent Cover
-- ============================================================

local function makeOpponentCover(direction)
    local data = coverData[direction]

    if not data then
        return
    end

    local tag = 'opponentHoldCover' .. direction

    -- 根据 Disable Note RGB 选择素材
    local image = disableNoteRGB and data.oldImage or data.image

    makeAnimatedLuaSprite(tag, image, 0, 0)

    addAnimationByPrefix(
        tag,
        'hold',
        data.hold,
        24,
        true
    )

    setObjectCamera(tag, 'hud')
    setObjectOrder(tag, 10001)

    setProperty(tag .. '.visible', false)
    setProperty(tag .. '.alpha', 0)

    addLuaSprite(tag, true)

    opponentCovers[direction] = tag
    opponentActive[direction] = false
    opponentEndTimers[direction] = nil

    -- 只在 RGB 模式下应用 Shader
    if not disableNoteRGB then
        applyArrowRGBShader(tag, direction)
    end
end

-- ============================================================
-- Create All Opponent Covers
-- ============================================================

function onCreatePost()
    if not enableHoldCover then
        return
    end

    disableNoteRGB = readDisableNoteRGB()

	runHaxeCode([[
		trace("[Unsent's Toolbox] Hold Cover (Opponent): " + (]] ..
		(disableNoteRGB and 'true' or 'false') ..
		[[ ? "Legacy Assets" : "Shared RGB Shader Atlas"));
	]])

    for direction = 0, 3 do
        makeOpponentCover(direction)
    end

    updateAllShowcaseAlpha()
end

-- ============================================================
-- Update Opponent Cover Position
-- ============================================================

local function updateCoverPosition(direction)
    local tag = opponentCovers[direction]

    if not tag then
        return
    end

    local strum =
        'opponentStrums.members[' .. direction .. ']'

    local offset = baseOffset[direction]

    setProperty(
        tag .. '.x',
        getProperty(strum .. '.x')
        + offset[1]
        + holdCoverOffsetX
    )

    setProperty(
        tag .. '.y',
        getProperty(strum .. '.y')
        + offset[2]
        + holdCoverOffsetY
    )
end

-- ============================================================
-- Start Opponent Hold
--
-- Opponent only uses Hold animation.
-- No Start / End animation.
-- ============================================================

local function startCover(direction, sustainLength)
    if not sustainLength or sustainLength <= limit then
        return
    end

    local tag = opponentCovers[direction]

    if not tag then
        return
    end

    local oldTimer = opponentEndTimers[direction]

    if oldTimer then
        cancelTimer(oldTimer)
        opponentEndTimers[direction] = nil
    end

    local timerName = 'opponentHoldCoverEnd' .. direction

    opponentEndTimers[direction] = timerName

    updateCoverPosition(direction)
    updateShowcaseAlpha(direction)

    if getProperty(tag .. '.alpha') <= 0 then
        setProperty(tag .. '.visible', false)
        opponentEndTimers[direction] = nil
        return
    end

    setProperty(tag .. '.visible', true)

    playAnim(tag, 'hold', true)

    opponentActive[direction] = true

    local rate = getProperty('playbackRate')

    if type(rate) ~= 'number' or rate <= 0 then
        rate = 1
    end

    local duration =
        ((sustainLength / 1000) / rate) - (0.100 / rate)

    runTimer(timerName, duration)
end

-- ============================================================
-- End Opponent Hold
-- ============================================================

local function endCover(direction)
    local tag = opponentCovers[direction]

    if not tag then
        return
    end

    if not opponentActive[direction] then
        return
    end

    opponentActive[direction] = false
    opponentEndTimers[direction] = nil

    setProperty(tag .. '.visible', false)
end

-- ============================================================
-- Opponent Note Hit
-- ============================================================

function opponentNoteHit(id, direction, noteType, isSustainNote)
    if not enableHoldCover then
        return
    end

    -- Sustain ticks do not restart cover
    if isSustainNote then
        return
    end

    local sustainLength = 0

    local value = getPropertyFromGroup(
        'notes',
        id,
        'sustainLength'
    )

    if value ~= nil then
        sustainLength = tonumber(value) or 0
    end

    if sustainLength <= 0 then
        return
    end

    startCover(direction, sustainLength)
end

-- ============================================================
-- Update
-- ============================================================

function onUpdate(elapsed)
    if not enableHoldCover then
        return
    end

    updateAllShowcaseAlpha()

    for direction = 0, 3 do
        local tag = opponentCovers[direction]

        if tag and opponentActive[direction] then
            updateCoverPosition(direction)

            if getProperty(tag .. '.alpha') <= 0 then
                setProperty(tag .. '.visible', false)
            else
                setProperty(tag .. '.visible', true)

                local animName = getProperty(
                    tag .. '.animation.curAnim.name'
                )

                if animName ~= 'hold' then
                    playAnim(tag, 'hold', true)
                end
            end
        end
    end
end

-- ============================================================
-- Timer
-- ============================================================

function onTimerCompleted(tag)
    if not enableHoldCover then
        return
    end

    for direction = 0, 3 do
        if tag == opponentEndTimers[direction] then
            endCover(direction)
            return
        end
    end
end

-- ============================================================
-- Opponent Miss
-- ============================================================

function opponentNoteMiss(id, direction, noteType, isSustainNote)
    if not enableHoldCover then
        return
    end

    if opponentActive[direction] then
        local oldTimer = opponentEndTimers[direction]

        if oldTimer then
            cancelTimer(oldTimer)
        end

        opponentEndTimers[direction] = nil

        endCover(direction)
    end
end

-- ============================================================
-- Cleanup
-- ============================================================

function onDestroy()
    if not enableHoldCover then
        return
    end

    for direction = 0, 3 do
        local timerName = opponentEndTimers[direction]

        if timerName then
            cancelTimer(timerName)
        end

        local tag = opponentCovers[direction]

        if tag then
            setProperty(tag .. '.alpha', 0)
            setProperty(tag .. '.visible', false)
        end
    end
end