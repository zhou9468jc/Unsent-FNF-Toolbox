
import openfl.Lib;
import openfl.display.Bitmap;
import openfl.text.TextField;
import openfl.text.TextFormat;

// ============================================================
// 状态
// ============================================================

var showMouseCoordinates:Bool = false;
var fixMouseCursorLayer:Bool = false;

var mouseText:TextField = null;
var cursorClone:Bitmap = null;
var lastOriginalCursor:Dynamic = null;
var cloneFailed:Bool = false;

var MOUSE_TEXT_NAME:String = "__NF_GLOBAL_MOUSE_XY__";
var MOUSE_CLONE_NAME:String = "__NF_GLOBAL_MOUSE_CLONE__";

// ============================================================
// Stage
// ============================================================

function getMainStage():Dynamic {
    try {
        if (Lib.current == null) return null;
        return Lib.current.stage;
    } catch (e:Dynamic) {
        return null;
    }
}

// ============================================================
// 查找已有对象
// ============================================================

function findStageObject(name:String):Dynamic {
    try {
        var stage:Dynamic = getMainStage();
        if (stage == null) return null;

        for (i in 0...stage.numChildren) {
            var child:Dynamic = stage.getChildAt(i);

            if (child != null && child.name == name)
                return child;
        }
    } catch (e:Dynamic) {
        trace("[MouseObject] Find failed: " + e);
    }

    return null;
}

// ============================================================
// 坐标显示
// ============================================================

function createMouseText():Void {
    try {
        var stage:Dynamic = getMainStage();
        if (stage == null) return;

        // 优先接管软重启前留下的对象
        if (mouseText == null) {
            var existing:Dynamic = findStageObject(MOUSE_TEXT_NAME);

            if (existing != null && Std.isOfType(existing, TextField)) {
                mouseText = cast existing;
                trace("[MouseXY] Existing TextField adopted");
            }
        }

        // 找不到才创建
        if (mouseText == null) {
            mouseText = new TextField();
            mouseText.name = MOUSE_TEXT_NAME;

            mouseText.width = 60;
            mouseText.height = 38;
            mouseText.multiline = true;
            mouseText.selectable = false;
            mouseText.mouseEnabled = false;
            mouseText.background = true;
            mouseText.backgroundColor = 0x202020;
            mouseText.alpha = 0.85;
            mouseText.defaultTextFormat = new TextFormat("_sans", 14, 0xFFFFFF, true);

            trace("[MouseXY] New TextField created");
        }

        if (mouseText.parent != stage)
            stage.addChild(mouseText);

        mouseText.visible = true;

    } catch (e:Dynamic) {
        trace("[MouseXY] Create failed: " + e);
    }
}

function removeMouseText():Void {
    // 不再真正删除对象，防止软重启后重复创建
    if (mouseText != null)
        mouseText.visible = false;
}

function updateMouseText():Void {
    try {
        var stage:Dynamic = getMainStage();
        if (stage == null) return;

        if (mouseText == null)
            createMouseText();

        if (mouseText == null) return;

        if (mouseText.parent != stage)
            stage.addChild(mouseText);

        mouseText.visible = true;

        var mx:Int = Std.int(stage.mouseX);
        var my:Int = Std.int(stage.mouseY);

        mouseText.text = "X: " + mx + "\nY: " + my;

        var offset:Float = 16;
        var sw:Float = stage.stageWidth;
        var sh:Float = stage.stageHeight;

        var tx:Float = mx + offset;
        var ty:Float = my + offset;

        // 右侧空间不足时显示在左侧
        if (tx + mouseText.width > sw)
            tx = mx - mouseText.width - offset;

        // 下方空间不足时显示在上方
        if (ty + mouseText.height > sh)
            ty = my - mouseText.height - offset;

        // 限制边界
        if (tx < 0) tx = 0;
        if (ty < 0) ty = 0;

        if (tx + mouseText.width > sw)
            tx = Math.max(0, sw - mouseText.width);

        if (ty + mouseText.height > sh)
            ty = Math.max(0, sh - mouseText.height);

        mouseText.x = tx;
        mouseText.y = ty;

        // 保持最顶层
        var count:Int = stage.numChildren;

        if (count > 0 && stage.getChildIndex(mouseText) != count - 1)
            stage.setChildIndex(mouseText, count - 1);

    } catch (e:Dynamic) {
        trace("[MouseXY] Update failed: " + e);
    }
}

// ============================================================
// 原始指针
// ============================================================

function getOriginalCursor():Dynamic {
    try {
        if (FlxG.mouse == null) return null;
        return Reflect.getProperty(FlxG.mouse, "cursor");
    } catch (e:Dynamic) {
        return null;
    }
}

// ============================================================
// 创建或接管 Stage 顶层副本
// ============================================================

function createCursorClone(original:Dynamic):Void {
    try {
        var stage:Dynamic = getMainStage();
        if (stage == null || original == null) return;

        // 优先寻找软重启前的副本
        if (cursorClone == null) {
            var existing:Dynamic = findStageObject(MOUSE_CLONE_NAME);

            if (existing != null && Std.isOfType(existing, Bitmap)) {
                cursorClone = cast existing;
                trace("[MouseFix] Existing cursor clone adopted");
            }
        }

        // 找不到才创建
        if (cursorClone == null) {
            if (original.bitmapData == null) return;

            cursorClone = new Bitmap(original.bitmapData);
            cursorClone.name = MOUSE_CLONE_NAME;
            cursorClone.smoothing = original.smoothing;

            trace("[MouseFix] New cursor clone created");
        }

        if (cursorClone.parent != stage)
            stage.addChild(cursorClone);

        lastOriginalCursor = original;
        cloneFailed = false;

    } catch (e:Dynamic) {
        cloneFailed = true;
        trace("[MouseFix] Clone creation failed: " + e);
    }
}

// ============================================================
// 隐藏副本
// ============================================================

function removeCursorClone():Void {
    // 软重启时保留 Stage 对象
    if (cursorClone != null)
        cursorClone.visible = false;

    lastOriginalCursor = null;
}

// ============================================================
// 检查可见性
// ============================================================

function isCursorVisible(original:Dynamic):Bool {
    try {
        if (FlxG.mouse == null || FlxG.mouse.visible != true)
            return false;

        var current:Dynamic = original;

        while (current != null) {
            if (Reflect.getProperty(current, "visible") != true)
                return false;

            current = Reflect.getProperty(current, "parent");
        }

        return true;
    } catch (e:Dynamic) {
        return false;
    }
}

// ============================================================
// 更新 Stage 顶层副本
// ============================================================

function updateCursorClone():Void {
    try {
        var original:Dynamic = getOriginalCursor();
        var stage:Dynamic = getMainStage();

        if (original == null || stage == null) {
            if (cursorClone != null)
                cursorClone.visible = false;
            return;
        }

        // 脚本重新加载或原始指针发生变化时重新绑定
        if (lastOriginalCursor != original) {
            createCursorClone(original);
        } else if (cursorClone == null) {
            createCursorClone(original);
        }

        if (cursorClone == null) return;

        if (original.bitmapData == null) {
            cursorClone.visible = false;
            return;
        }

        // 同步位图资源
        if (cursorClone.bitmapData != original.bitmapData)
            cursorClone.bitmapData = original.bitmapData;

        // 同步完整变换矩阵
        var matrix:Dynamic = original.transform.concatenatedMatrix;
        cursorClone.transform.matrix = matrix;

        // 同步透明度和平滑设置
        cursorClone.alpha = original.alpha;
        cursorClone.smoothing = original.smoothing;

        // 同步可见性
        cursorClone.visible = isCursorVisible(original);

        // 确保位于 Stage
        if (cursorClone.parent != stage)
            stage.addChild(cursorClone);

        // 保持最顶层
        var count:Int = stage.numChildren;

        if (count > 0 && stage.getChildIndex(cursorClone) != count - 1)
            stage.setChildIndex(cursorClone, count - 1);

    } catch (e:Dynamic) {
        trace("[MouseFix] Update failed: " + e);
    }
}

// ============================================================
// 每帧更新
// ============================================================

function onUpdate(elapsed:Float):Void {
    try {
        showMouseCoordinates = getModSetting("mouseXY") == true;
        fixMouseCursorLayer = getModSetting("mouseDisplayFix") == true;
    } catch (e:Dynamic) {
        trace("[MouseSettings] " + e);
    }

    if (showMouseCoordinates)
        updateMouseText();
    else
        removeMouseText();

    if (fixMouseCursorLayer)
        updateCursorClone();
    else
        removeCursorClone();
}

// ============================================================
// 销毁
// ============================================================

function onDestroy():Void {
    // 不删除 OpenFL Stage 对象。
    // 软重启后新脚本会通过唯一名称重新接管。

    if (mouseText != null)
        mouseText.visible = false;

    if (cursorClone != null)
        cursorClone.visible = false;

    mouseText = null;
    cursorClone = null;
    lastOriginalCursor = null;
    cloneFailed = false;
}
