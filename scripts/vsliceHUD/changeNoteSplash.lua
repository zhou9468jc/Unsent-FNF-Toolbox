-- ============================================================
-- Unsent's Note Splash
-- Random V-Slice Note Splash Animations
-- Shared RGB Shader Support
-- ============================================================

-- ============================================================
-- Stage Mode Guard
-- ============================================================

if not (
    getPropertyFromClass('PlayState', 'isPixelStage') == false
    and getModSetting('originalHealthBar') == true
) then
    close()
end

function isPixelStage()
    return true
end

-- ============================================================
-- Settings
-- ============================================================

local texture = 'noteSplashes/noteSplashes-vslice'
local shaderTexture = 'noteSplashes/noteSplashes-vslice-shader'

local splashAlpha = 0
local enableSystem = true
local disableNoteRGB = false
local arrowShaderInitialized = false

local splashes = {}

-- V-Slice 水花动画前缀
local splashAnims = {
    'note impact %s purple',
    'note impact %s blue',
    'note impact %s green',
    'note impact %s red'
}

-- ============================================================
-- RGB Detection
-- ============================================================

local function readDisableNoteRGB()
    local value = getPropertyFromClass('states.PlayState', 'SONG.disableNoteRGB')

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
        debugPrint("[Unsent's Toolbox] Note Splash Shader Error: " .. tostring(err), 'red')
        return false
    end

    return true
end

-- ============================================================
-- Disable Original Note Splashes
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

function onSpawnNote(id, data, noteType, isSustainNote, isHurtNote)
    if not isPixelStage() then
        return
    end

    disableNoteSplash('notes', id)
end

-- ============================================================
-- Animation Selection
-- ============================================================

local function getRandomAnim(direction)
    local index = direction + 1

    if index < 1 or index > #splashAnims then
        return nil
    end

    return string.format(
        splashAnims[index],
        math.random(1, 2)
    )
end

local function getSplashAnim(direction)
    return getRandomAnim(direction)
end

-- ============================================================
-- Splash Position
-- ============================================================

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

    for i = 0, getProperty('unspawnNotes.length') - 1 do
        disableNoteSplash('unspawnNotes', i)
    end

    if version >= '0.7' then
        if enableSystem then
            splashAlpha = getPropertyFromClass(
                'backend.ClientPrefs',
                'data.splashAlpha'
            )
        end
    else
        splashAlpha = 0.6

        enableSystem =
            getPropertyFromClass(
                'ClientPrefs',
                'noteSplashes'
            ) == true
    end

	runHaxeCode([[
		trace("[Unsent's Toolbox] Note Splash: " + (]] ..
		(disableNoteRGB and 'true' or 'false') ..
		[[ ? "Legacy Assets" : "Shared RGB Shader Atlas"));
	]])
end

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

    precacheImage(
        disableNoteRGB and texture or shaderTexture
    )

    if splashAlpha > 0 and enableSystem then
        makeAnimatedLuaSprite(
            'noteSplashp',
            disableNoteRGB and texture or shaderTexture,
            100,
            100
        )

        addLuaSprite('noteSplashp', false)
        setProperty('noteSplashp.alpha', 0.001)
    end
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

    local rating = getPropertyFromGroup('notes', id, 'rating')

    if rating == 'sick' or rating == 'marvelous' then
        spawnSplash(data, noteType)
    end
end

-- ============================================================
-- Reuse Existing Splash
-- ============================================================

function hasSplash(direction, noteType)
    for i = 1, #splashes do
        local splash = splashes[i]
        local name = splash[3]

        if splash[1] == noteType
            and splash[2] == direction
            and luaSpriteExists(name)
            and getProperty(name .. '.animation.curAnim.finished') == true then

            local anim = getSplashAnim(direction)

            if not anim then
                return false
            end

            playAnim(name, anim, true)
            setProperty(name .. '.visible', true)

            updateSplashPosition(name, direction)

            -- 重新读取当前箭头颜色
            if splash[4] then
                applyArrowRGBShader(name, direction)
            end

            return true
        end
    end

    return false
end

-- ============================================================
-- Spawn Splash
-- ============================================================

function spawnSplash(direction, noteType)
    if hasSplash(direction, noteType) then
        return
    end

    local name = 'unsentSvsliceNoteSplash' .. #splashes

    local file = disableNoteRGB and texture or shaderTexture

    local speed = 26
    local offsetX = 85
    local offsetY = 85

    makeAnimatedLuaSprite(
        name,
        file,
        getPropertyFromGroup('playerStrums', direction, 'x'),
        getPropertyFromGroup('playerStrums', direction, 'y')
    )

    scaleObject(name, 1, 1)

    -- 注册四个方向的两套动画
    for i = 1, 4 do
        for n = 1, 2 do
            local anim = string.format(splashAnims[i], n)

            addAnimationByPrefix(
                name,
                anim,
                anim,
                speed,
                false
            )
        end
    end

    setObjectCamera(name, 'hud')

    -- 插入原版水花所在层级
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

    setProperty(name .. '.offset.x', offsetX)
    setProperty(name .. '.offset.y', offsetY)
    setProperty(name .. '.alpha', 1)

    -- 保存水花
    table.insert(
        splashes,
        {noteType, direction, name, not disableNoteRGB}
    )

    -- 应用双色 Shader
    if not disableNoteRGB then
        applyArrowRGBShader(name, direction)
    end

    -- 播放随机动画
    local anim = getSplashAnim(direction)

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
        local name = splashes[i][3]

        if luaSpriteExists(name)
            and getProperty(name .. '.animation.curAnim.finished') == true then

            setProperty(name .. '.visible', false)
        end
    end
end