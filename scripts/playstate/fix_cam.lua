-- 修正 Lua 接管相机时的两个问题：
-- 1) camFollow 被写成 scroll 值 → 重新跟随跳半屏
-- 2) 补间写 scroll 的同时引擎跟随也在写 → 抖动
if getModSetting("fixCamera") ~= true then
    close()
end

function onUpdatePost(elapsed)
    runHaxeCode([[
        var takeover = game.modchartTweens.get('moveCamera');
        if (takeover != null && takeover.active)
        {
            // 有脚本正在补间 camGame.scroll：关掉跟随，保证只有一个写者
            FlxG.camera.target = null;
        }

        if (FlxG.camera.target == null)
        {
            // 跟随被关着时，把 camFollow 保持成“当前视口的中心”
            // 这样任何时刻重新 follow，镜头都不会跳半屏
            game.camFollow.setPosition(
                FlxG.camera.scroll.x + FlxG.camera.width * 0.5,
                FlxG.camera.scroll.y + FlxG.camera.height * 0.5
            );
        }
    ]])
end
