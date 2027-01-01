local completion = 0

function onUpdatePost()
    local sick = tonumber(getPropertyFromGroup('ratingsData', 0, 'hits')) or 0
    local good = tonumber(getPropertyFromGroup('ratingsData', 1, 'hits')) or 0
    local marvelous = tonumber(getPropertyFromGroup('ratingsData', 4, 'hits')) or 0
    local missed = tonumber(getProperty('songMisses')) or 0
    local totalPlayed = tonumber(getProperty('totalPlayed')) or 0

    local result = 0
    if totalPlayed > 0 then
        result = math.max(0, math.min(1,
            (marvelous + sick + good - missed) / totalPlayed
        ))
    end

    completion = result
    setRatingPercent(math.floor(completion * 100 + 0.5) / 100)
end