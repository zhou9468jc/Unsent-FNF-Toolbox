-- ============================================================
-- Unsent's Pixel Note Splash
-- Pixel V-Slice Note Splash
-- Shared RGB Shader Support
-- ============================================================

-- ============================================================
-- Stage Mode Guard
-- ============================================================

if not (
    getPropertyFromClass('PlayState', 'isPixelStage') == true
    and getModSetting('originalHealthBar') == true
) then
    close()
end

local function isPixelStage()
    return true
end

-- ============================================================
-- Settings
-- ============================================================

local texture = 'pixelUI/noteSplashes/pixelNoteSplash'
local shaderTexture = 'pixelUI/noteSplashes/pixelNoteSplash-shader'

local splashAlpha = 0
local enableSystem = true

local pixelScaleX = 4
local pixelScaleY = 4

local pixelOffsetX = -24
local pixelOffsetY = -28

local pixelSpeed = 33
local pixelBlendMode = 'screen'
local pixelAntialiasing = false

local disableNoteRGB = false
local arrowShaderInitialized = false

local splashes = {}

local pixelSplashAnims = {
    'purple',
    'blue',
    'green',
    'orange'
}

-- ============================================================
-- RGB Detection
-- ============================================================

local function readDisableNoteRGB()
    local value = getPropertyFromClass(
        'states.PlayState',
        'SONG.disableNoteRGB'
    )

    return value == true
        or value == 1
        or value == 'true'
		or getModSetting('disableSplashRGB') == true
        or getPropertyFromClass('backend.ClientPrefs', 'data.shaders') ~= true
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

local function applyArrowRGBShader(name, direction)
    if disableNoteRGB then
        return false
    end

    local success, err = pcall(function()
        if not arrowShaderInitialized then
            initLuaShader('arrowRGB')
            arrowShaderInitialized = true
        end

        local path =
            'playerStrums.members[' ..
            direction ..
            '].rgbShader.r'

        local arrowColor = getProperty(path)

        if arrowColor == nil then
            error('Cannot read arrow RGB: ' .. path)
        end

        setSpriteShader(name, 'arrowRGB')

        setShaderFloatArray(
            name,
            'arrowColor',
            colorToRGB(arrowColor)
        )
    end)

    if not success then
        debugPrint("[Unsent's Toolbox] Pixel Note Splash Shader Error: " .. tostring(err), 'red')
        return false
    end

    return true
end

-- ============================================================
-- Disable Original Note Splash
-- ============================================================

local function disableNoteSplash(group, id)
    if not group or id == nil then
        return
    end

    pcall(function()
        setPropertyFromGroup(
            group,
            id,
            'noteSplashData.disabled',
            true
        )
    end)
end

local function disableAllNoteSplashes()
    local groups = {'unspawnNotes', 'notes'}

    for _, group in ipairs(groups) do
        local length = getProperty(group .. '.length') or 0

        for i = 0, length - 1 do
            disableNoteSplash(group, i)
        end
    end
end

-- ============================================================
-- Utility
-- ============================================================

local function getRandomAnim(direction)
    local prefix = pixelSplashAnims[direction + 1]

    if not prefix then
        return nil
    end

    return prefix .. math.random(1, 3)
end

local function setPixelBlend(name)
    if not luaSpriteExists(name) then
        return false
    end

    local success = setBlendMode(name, pixelBlendMode)

    setProperty(
        name .. '.antialiasing',
        pixelAntialiasing
    )

    return success
end

local function updateSplashPosition(name, direction)
    setProperty(
        name .. '.x',
        getPropertyFromGroup('playerStrums', direction, 'x')
    )

    setProperty(
        name .. '.y',
        getPropertyFromGroup('playerStrums', direction, 'y')
    )
end

-- ============================================================
-- Create
-- ============================================================

function onCreate()
    if not isPixelStage() then
        return
    end

    disableNoteRGB = readDisableNoteRGB()

    disableAllNoteSplashes()

    if version >= '0.7' then
        if enableSystem then
            splashAlpha = getPropertyFromClass(
                'backend.ClientPrefs',
                'data.splashAlpha'
            )
        end
    else
        splashAlpha = 0.6

        enableSystem = getPropertyFromClass(
            'ClientPrefs',
            'noteSplashes'
        ) == true
    end

	runHaxeCode([[
		trace("[Unsent's Toolbox] Pixel Note Splash: " + (]] ..
		(disableNoteRGB and 'true' or 'false') ..
		[[ ? "Legacy Assets" : "Shared RGB Shader Atlas"));
	]])
end

-- ============================================================
-- Destroy
-- ============================================================

function onDestroy()
    if not isPixelStage() then
        return
    end

    if version >= '0.7' then
        if enableSystem then
            setPropertyFromClass(
                'backend.ClientPrefs',
                'data.splashAlpha',
                splashAlpha
            )
        end
    else
        setPropertyFromClass(
            'ClientPrefs',
            'noteSplashes',
            splashAlpha > 0
        )
    end
end

-- ============================================================
-- Create Post
-- ============================================================

function onCreatePost()
    if not isPixelStage() then
        return
    end

    local selectedTexture =
        disableNoteRGB and texture or shaderTexture

    precacheImage(selectedTexture)

    if splashAlpha > 0 and enableSystem then
        makeAnimatedLuaSprite(
            'noteSplashp',
            selectedTexture,
            100,
            100
        )

        addLuaSprite('noteSplashp', false)
        setProperty('noteSplashp.alpha', 0.001)
    end

    disableAllNoteSplashes()
end

-- ============================================================
-- Newly Spawned Notes
-- ============================================================

function onSpawnNote(id, data, noteType, isSustainNote, isHurtNote)
    if not isPixelStage() then
        return
    end

    disableNoteSplash('notes', id)
end

-- ============================================================
-- Note Hit
-- ============================================================

function goodNoteHit(id, data, noteType, isSustainNote)
    if not isPixelStage() then
        return
    end

    if splashAlpha <= 0 or not enableSystem then
        return
    end

    local rating = getPropertyFromGroup(
        'notes',
        id,
        'rating'
    )

    if rating == 'sick' or rating == 'marvelous' then
        spawnSplash(data)
    end
end

-- ============================================================
-- Reuse Existing Splash
-- ============================================================

function hasSplash(direction)
    for i = 1, #splashes do
        local name = splashes[i][2]

        if splashes[i][1] == direction
            and luaSpriteExists(name)
            and getProperty(name .. '.animation.curAnim.finished') == true then

            local anim = getRandomAnim(direction)

            if not anim then
                return false
            end

            playAnim(name, anim, true)

            setProperty(name .. '.visible', true)

            updateSplashPosition(name, direction)

            setPixelBlend(name)

            -- 更新当前箭头颜色
            if not disableNoteRGB then
                applyArrowRGBShader(name, direction)
            end

            return true
        end
    end

    return false
end

-- ============================================================
-- Spawn Pixel Splash
-- ============================================================

function spawnSplash(direction)
    if hasSplash(direction) then
        return
    end

    local name = 'unsentPixelNoteSplash' .. #splashes

    local selectedTexture =
        disableNoteRGB and texture or shaderTexture

    makeAnimatedLuaSprite(
        name,
        selectedTexture,
        getPropertyFromGroup('playerStrums', direction, 'x'),
        getPropertyFromGroup('playerStrums', direction, 'y')
    )

    scaleObject(
        name,
        pixelScaleX,
        pixelScaleY
    )

    -- 注册四个方向的三套动画
    for i = 1, 4 do
        for n = 1, 3 do
            local anim = pixelSplashAnims[i] .. n

            addAnimationByPrefix(
                name,
                anim,
                anim,
                pixelSpeed,
                false
            )
        end
    end

    setObjectCamera(name, 'hud')

    -- 插入到原版 Note Splash 所在层级
    if version >= '0.7' then
        runHaxeCode([[
            var obj = game.getLuaObject("]] .. name .. [[");
            if (obj != null && game.noteGroup != null)
                game.noteGroup.insert(
                    game.noteGroup.members.indexOf(game.grpNoteSplashes),
                    obj
                );
        ]])
    else
        runHaxeCode([[
            var obj = game.getLuaObject("]] .. name .. [[");
            if (obj != null)
                game.insert(
                    game.members.indexOf(game.grpNoteSplashes),
                    obj
                );
        ]])
    end

    setPixelBlend(name)

    setProperty(name .. '.offset.x', pixelOffsetX)
    setProperty(name .. '.offset.y', pixelOffsetY)
    setProperty(name .. '.alpha', 1)

    table.insert(
        splashes,
        {direction, name}
    )

    -- 应用双色 Shader
    if not disableNoteRGB then
        applyArrowRGBShader(name, direction)
    end

    -- 播放随机动画
    local anim = getRandomAnim(direction)

    if anim then
        playAnim(name, anim, true)
    end
end

-- ============================================================
-- Update
-- ============================================================

function onUpdate()
    if not isPixelStage() then
        return
    end

    for i = 1, #splashes do
        local name = splashes[i][2]

        if luaSpriteExists(name)
            and getProperty(name .. '.animation.curAnim.finished') == true then

            setProperty(name .. '.visible', false)
        end
    end
end