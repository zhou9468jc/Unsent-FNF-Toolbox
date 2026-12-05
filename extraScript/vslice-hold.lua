
local keyNames = {
    [0] = 'LEFT',
    [1] = 'DOWN',
    [2] = 'UP',
    [3] = 'RIGHT'
}

local timers = {}
local locked = {false, false, false, false}
local timerSerial = 0

local function playPressed(direction)
    local strum = 'playerStrums.members[' .. direction .. ']'
    callMethod(strum .. '.playAnim', {'pressed', true})
    setProperty(strum .. '.resetAnim', 0)
end

local function releaseLock(direction)
    locked[direction + 1] = false
end

function goodNoteHit(id, direction, noteType, isSustainNote)
    if isSustainNote or direction < 0 or direction > 3 then return end

    local length = tonumber(
        getPropertyFromGroup('notes', id, 'sustainLength')
    ) or 0

    if length <= 0 then return end

    if timers[direction] then
        cancelTimer(timers[direction])
        timers[direction] = nil
    end

    local rate = tonumber(getProperty('playbackRate')) or 1
    if rate <= 0 then rate = 1 end

    timerSerial = timerSerial + 1
    local tag = 'strumPressed_' .. direction .. '_' .. timerSerial

    timers[direction] = tag
    runTimer(tag, length / 1000 / rate + 1 / 24)
end

function onTimerCompleted(tag)
    for direction = 0, 3 do
        if timers[direction] == tag then
            timers[direction] = nil

            -- 长按结束时检查对应按键是否仍然按下
            if keyboardPressed(keyNames[direction]) then
                locked[direction + 1] = true
                playPressed(direction)
            end

            return
        end
    end
end

function onUpdatePost()
    for direction = 0, 3 do
        if locked[direction + 1] then
            local keyDown = keyboardPressed(keyNames[direction])

            if not keyDown then
                -- 松开后立即交还引擎
                releaseLock(direction)
            else
                local strum = 'playerStrums.members[' .. direction .. ']'
                local animPath = strum .. '.animation.curAnim'
                local anim = getProperty(animPath .. '.name')

                -- 防止引擎覆盖 pressed 动画
                if anim ~= 'pressed' then
                    playPressed(direction)
                else
                    -- 动画结束后停留在最后一帧
                    if getProperty(animPath .. '.finished') then
                        setProperty(animPath .. '.paused', true)
                    end

                    setProperty(strum .. '.resetAnim', 0)
                end
            end
        end
    end
end

function onDestroy()
    for direction = 0, 3 do
        if timers[direction] then
            cancelTimer(timers[direction])
            timers[direction] = nil
        end
        locked[direction + 1] = false
    end
end
