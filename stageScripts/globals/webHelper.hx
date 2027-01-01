import sys.io.Process;
import sys.io.File;
import sys.FileSystem;
import haxe.Json;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.ui.FlxButton;
import lime.system.System;

var webHelper:Dynamic = null;
var webRequestPath:String = "";
var webResultPrefix:String = "";
var webStatusPath:String = "";
var webLanguagePath:String = "";
var webScriptPath:String = "";
var webIpcDir:String = "";

var webProcessing:Bool = false;
var webStatus:Dynamic = null;
var webStatusTimer:Float = 0;
var webConfigTimer:Float = 0;

var webHudState:Dynamic = null;
var webHudBg:Dynamic = null;
var webHudTitle:Dynamic = null;
var webHudInfo:Dynamic = null;
var webStartButton:Dynamic = null;
var webOpenButton:Dynamic = null;
var webStopButton:Dynamic = null;

var webStarting:Bool = false;
var webLanMode:Bool = false;
var webRestarting:Bool = false;
var webStopRequested:Bool = false;
var webLastError:String = "";
var webLanguage:String = "English";
var webLanguageData:Dynamic = {};
var webHudFont:String = "";

var webPlatformSupported:Bool = false;
var webBuildTarget:String = "Unknown";
var webPythonAvailable:Bool = false;

function detectBuildTarget():String {
    try {
        var name = Sys.systemName();
        if (name == null || name == "") return "Unknown";

        var lower = name.toLowerCase();

        if (lower.indexOf("windows") >= 0) return "Windows";
        if (lower.indexOf("linux") >= 0) return "Linux";
        if (lower.indexOf("mac") >= 0 || lower.indexOf("darwin") >= 0) return "macOS";
        if (lower.indexOf("bsd") >= 0) return "BSD";
        if (lower.indexOf("android") >= 0) return "Android";
        if (lower.indexOf("ios") >= 0) return "iOS";

        return name;
    } catch (e:Dynamic) {
        trace("[UTB WebHelper] Build target detection failed: " + Std.string(e));
        return "Unknown";
    }
}

function isWindowsTarget():Bool {
    return webBuildTarget == "Windows";
}

function checkPythonEnvironment():Bool {
    if (!isWindowsTarget()) return false;

    var process:Dynamic = null;

    try {
        process = new Process("python", ["--version"]);
        var code = process.exitCode();
        process.close();

        if (code == 0) {
            trace("[UTB WebHelper] Python environment detected.");
            return true;
        }

        trace("[UTB WebHelper] Python check failed. Exit code: " + code);
    } catch (e:Dynamic) {
        trace("[UTB WebHelper] Python environment not found: " + Std.string(e));

        if (process != null) {
            try {
                process.close();
            } catch (closeError:Dynamic) {}
        }
    }

    return false;
}

function getUTBModSettings():Dynamic {
    try {
        var allSettings = Reflect.field(FlxG.save.data, "modSettings");
        if (allSettings == null) return null;

        var folder = Mods.currentModDirectory;
        if (folder == null || folder.length == 0) return null;

        return allSettings.get(folder);
    } catch (e:Dynamic) {
        trace("[UTB WebHelper] Settings lookup error: " + Std.string(e));
        return null;
    }
}

function settingEnabled(key:String):Bool {
    var settings = getUTBModSettings();
    return settings != null && settings.get(key) == true;
}

function setupWebIpcPaths():Bool {
    try {
        var tempDir = Sys.getEnv("TMP");

        if (tempDir == null || tempDir == "")
            tempDir = Sys.getEnv("TEMP");

        if (tempDir == null || tempDir == "") {
            trace("[UTB WebHelper] System temporary directory is unavailable.");
            return false;
        }

        webIpcDir = tempDir + "/UTB_WebHelper";

        if (!FileSystem.exists(webIpcDir))
            FileSystem.createDirectory(webIpcDir);

        webRequestPath = webIpcDir + "/request.json";
        webResultPrefix = webIpcDir + "/result_";
        webStatusPath = webIpcDir + "/status.json";

        trace("[UTB WebHelper] IPC directory: " + webIpcDir);
        return true;
    } catch (e:Dynamic) {
        trace("[UTB WebHelper] IPC path setup error: " + Std.string(e));
        return false;
    }
}

function cleanupWebIpcFiles():Void {
    if (webIpcDir == "" || !FileSystem.exists(webIpcDir)) return;

    try {
        for (name in FileSystem.readDirectory(webIpcDir)) {
            var shouldDelete = name == "request.json"
                || name == "status.json"
                || name == "status.json.tmp"
                || StringTools.startsWith(name, "request.json.")
                || StringTools.startsWith(name, "result_");

            if (!shouldDelete) continue;

            var path = webIpcDir + "/" + name;

            try {
                if (FileSystem.exists(path) && !FileSystem.isDirectory(path))
                    FileSystem.deleteFile(path);
            } catch (e:Dynamic) {
                trace("[UTB WebHelper] IPC cleanup failed: " + name + " - " + Std.string(e));
            }
        }
    } catch (e:Dynamic) {
        trace("[UTB WebHelper] IPC cleanup error: " + Std.string(e));
    }
}

function loadWebLanguage():Void {
    try {
        webLanguageData = {};

        if (webLanguagePath != "" && FileSystem.exists(webLanguagePath))
            webLanguageData = Json.parse(File.getContent(webLanguagePath));

        var settings = getUTBModSettings();
        var selected = "English";

        if (settings != null && settings.exists("language")) {
            var value = settings.get("language");

            if (value != null && Std.string(value) != "")
                selected = Std.string(value);
        }

        webLanguage = selected;
    } catch (e:Dynamic) {
        trace("[UTB WebHelper] Language loading error: " + Std.string(e));
        webLanguageData = {};
        webLanguage = "English";
    }
}

function tr(key:String):String {
    try {
        if (webLanguageData != null) {
            var current = Reflect.field(webLanguageData, webLanguage);
            var value = current == null ? null : Reflect.field(current, key);

            if (value != null && Std.string(value) != "")
                return Std.string(value);

            var english = Reflect.field(webLanguageData, "English");
            value = english == null ? null : Reflect.field(english, key);

            if (value != null && Std.string(value) != "")
                return Std.string(value);
        }
    } catch (e:Dynamic) {}

    return key;
}

function getStatusState():String {
    if (webStatus == null) return "stopped";

    var state = Reflect.field(webStatus, "state");
    return state == null ? "stopped" : Std.string(state);
}

function getServerPid():Int {
    if (webStatus == null) return 0;

    var value = Reflect.field(webStatus, "pid");
    if (value == null) return 0;

    var pid = Std.parseInt(Std.string(value));
    return pid == null ? 0 : pid;
}

function killWebHelper(pid:Int):Bool {
    if (!isWindowsTarget()) {
        trace("[UTB WebHelper] Stop skipped: unsupported target " + webBuildTarget);
        return false;
    }

    if (pid <= 0) {
        trace("[UTB WebHelper] No valid server PID available.");
        return false;
    }

    try {
        trace("[UTB WebHelper] Stopping server PID " + pid);

        var killer = new Process("taskkill", [
            "/PID", Std.string(pid), "/T", "/F"
        ]);

        var code = killer.exitCode();
        killer.close();

        if (code == 0) {
            trace("[UTB WebHelper] Server process terminated.");
            return true;
        }

        trace("[UTB WebHelper] taskkill exit code: " + code);
    } catch (e:Dynamic) {
        trace("[UTB WebHelper] Stop error: " + Std.string(e));
    }

    return false;
}

function startWebHelper():Void {
    if (!isWindowsTarget()) {
        trace("[UTB WebHelper] Startup skipped: unsupported target " + webBuildTarget);
        return;
    }

    if (webStarting || webRestarting) return;
    if (getStatusState() == "running") return;

    webPythonAvailable = checkPythonEnvironment();

    if (!webPythonAvailable) {
        webStarting = false;
        webLastError = "未检测到 Python 环境，请安装 Python 并将 Python 添加到 PATH";
        webStatus = {state: "error", error: webLastError};
        trace("[UTB WebHelper] " + webLastError);
        return;
    }

    try {
        if (webScriptPath == "" || !FileSystem.exists(webScriptPath)) {
            webLastError = "Python script not found";
            webStatus = {state: "error", error: webLastError};
            trace("[UTB WebHelper] " + webLastError);
            return;
        }

        if (webIpcDir == "" && !setupWebIpcPaths()) {
            webLastError = "System temporary directory unavailable";
            webStatus = {state: "error", error: webLastError};
            return;
        }

        webLanMode = settingEnabled("allowLan");
        webStarting = true;
        webStopRequested = false;
        webLastError = "";

        webStatus = {
            state: "starting",
            host: webLanMode ? "0.0.0.0" : "127.0.0.1",
            port: 49152,
            lan: webLanMode
        };

        if (webStatusPath != "" && FileSystem.exists(webStatusPath)) {
            try {
                FileSystem.deleteFile(webStatusPath);
            } catch (e:Dynamic) {}
        }

        var lanArg = webLanMode ? "1" : "0";
        webHelper = new Process("python", [webScriptPath, "49152", lanArg]);

        trace("[UTB WebHelper] Python process started.");
    } catch (e:Dynamic) {
        webStarting = false;
        webLastError = Std.string(e);
        webStatus = {state: "error", error: webLastError};
        trace("[UTB WebHelper] ERROR: " + webLastError);
    }
}

function stopWebHelper(restart:Bool = false):Void {
    if (!isWindowsTarget()) {
        trace("[UTB WebHelper] Stop skipped: unsupported target " + webBuildTarget);
        return;
    }

    if (webRestarting || webStopRequested) return;

    var pid = getServerPid();

    webRestarting = restart;
    webStopRequested = true;
    webStarting = false;

    trace("[UTB WebHelper] " + (restart ? "Restarting..." : "Stopping..."));

    webStatus = {state: restart ? "restarting" : "stopping"};

    var stopped = killWebHelper(pid);

    if (stopped) {
        cleanupWebIpcFiles();

        webStarting = false;
        webStopRequested = false;
        webStatus = {state: "stopped"};

        if (restart) {
            webRestarting = false;
            startWebHelper();
        } else {
            webRestarting = false;
        }
    } else {
        webLastError = "Unable to stop server process. PID: " + pid;
        webStatus = {state: "error", error: webLastError};
        webStopRequested = false;
        webRestarting = false;
    }

    webConfigTimer = 0;
}

function writeWebResult(id:String, result:Dynamic):Void {
    if (id == "" || webResultPrefix == "") return;

    try {
        var path = webResultPrefix + id + ".json";
        var temp = path + ".tmp";

        File.saveContent(temp, Json.stringify(result));

        if (FileSystem.exists(path))
            FileSystem.deleteFile(path);

        FileSystem.rename(temp, path);
    } catch (e:Dynamic) {
        trace("[UTB WebHelper] Result write error: " + Std.string(e));
    }
}

function processWebRequest():Void {
    if (!isWindowsTarget()) return;
    if (webProcessing || webRequestPath == "" || !FileSystem.exists(webRequestPath)) return;

    webProcessing = true;
    var requestId = "";

    try {
        var content = File.getContent(webRequestPath);
        FileSystem.deleteFile(webRequestPath);

        var request:Dynamic = Json.parse(content);
        requestId = Std.string(Reflect.field(request, "id"));

        var op:String = Std.string(Reflect.field(request, "op"));
        var settings = getUTBModSettings();
        var result:Dynamic = {success: false, message: ""};

        if (settings == null) {
            result.message = "无法获取当前 Mod 的设置";
        } else if (op == "read") {
            var values:Dynamic = {};

            for (key in settings.keys())
                Reflect.setField(values, Std.string(key), settings.get(key));

            result.success = true;
            result.values = values;
            result.message = "已读取当前存档设置";
        } else if (op == "apply") {
            var key:String = Std.string(Reflect.field(request, "key"));
            var value:Dynamic = Reflect.field(request, "value");
            var valueType:String = Std.string(Reflect.field(request, "type"));
            var valid = true;

            if (key == "" || StringTools.startsWith(key.toLowerCase(), "title")) {
                valid = false;
                result.message = "无效的设置项";
            } else if (valueType == "int" || valueType == "integer") {
                var n = Std.parseFloat(Std.string(value));

                if (Math.isNaN(n) || !Math.isFinite(n) || n != Math.floor(n)) {
                    valid = false;
                    result.message = "无效的整数";
                } else {
                    value = Std.int(n);
                }
            } else if (valueType == "float" || valueType == "percent" || valueType == "number") {
                value = Std.parseFloat(Std.string(value));

                if (Math.isNaN(value) || !Math.isFinite(value)) {
                    valid = false;
                    result.message = "无效的数字";
                }
            } else if (valueType == "bool") {
                if (value != true && value != false) {
                    valid = false;
                    result.message = "无效的 Boolean";
                }
            } else if (valueType != "string") {
                valid = false;
                result.message = "不支持的值类型";
            }

            if (valid) {
                settings.set(key, value);
                FlxG.save.flush();

                result.success = true;
                result.key = key;
                result.value = value;
                result.message = "设置已应用并保存";

                trace("[UTB WebHelper] Applied: " + key + " = " + Std.string(value));
            }
        } else {
            result.message = "未知请求类型";
        }

        writeWebResult(requestId, result);
    } catch (e:Dynamic) {
        trace("[UTB WebHelper] Request error: " + Std.string(e));

        if (requestId != "") {
            writeWebResult(requestId, {
                success: false,
                message: Std.string(e)
            });
        }
    }

    webProcessing = false;
}

function readWebStatus():Void {
    if (!isWindowsTarget()) return;
    if (webStatusPath == "" || !FileSystem.exists(webStatusPath)) return;

    try {
        var newStatus:Dynamic = Json.parse(File.getContent(webStatusPath));
        var stateValue = Reflect.field(newStatus, "state");
        var state = stateValue == null ? "" : Std.string(stateValue);

        if (state == "") return;

        webStatus = newStatus;

        if (state == "running") {
            webStarting = false;
            webLanMode = Reflect.field(newStatus, "lan") == true;
            webLastError = "";
            return;
        }

        if (state == "starting") {
            webStarting = true;
            return;
        }

        if (state == "stopped" || state == "error") {
            webStarting = false;

            if (state == "error") {
                var error = Reflect.field(newStatus, "error");
                webLastError = error == null ? "" : Std.string(error);
            }

            if (webRestarting) {
                webRestarting = false;
                webStopRequested = false;
                webStatus = {state: "stopped"};
                startWebHelper();
            } else if (webStopRequested) {
                webStopRequested = false;
                webStatus = {state: "stopped"};
            }

            return;
        }

        if (state == "stopping" || state == "restarting")
            webStarting = false;

    } catch (e:Dynamic) {
        trace("[UTB WebHelper] Status read error: " + Std.string(e));
    }
}

function checkWebConfig():Void {
    if (!isWindowsTarget()) return;
    if (getStatusState() != "running") return;
    if (webRestarting || webStopRequested) return;

    var newLanMode = settingEnabled("allowLan");

    if (newLanMode != webLanMode) {
        trace("[UTB WebHelper] allowLan changed. Restarting...");
        stopWebHelper(true);
    }
}

function isUTBModsMenu():Bool {
    try {
        var state = FlxG.state;
        if (state == null) return false;

        var className = Type.getClassName(Type.getClass(state));
        if (className == null || className.indexOf("ModsMenuState") < 0) return false;

        var group = Reflect.field(state, "modsGroup");
        var selected = Reflect.field(state, "curSelectedMod");
        if (group == null || selected == null) return false;

        var members = Reflect.field(group, "members");
        var index:Int = Std.int(selected);

        if (members == null || index < 0 || index >= members.length) return false;

        var item = members[index];
        return Reflect.field(item, "folder") == "Unsent's toolbox NF Ver";
    } catch (e:Dynamic) {
        return false;
    }
}

function applyHudFont():Void {
    try {
        webHudFont = Paths.modFolders("fonts/vcr.ttf");

        if (webHudTitle != null) {
            webHudTitle.font = webHudFont;
            webHudTitle.size = 16;
        }

        if (webHudInfo != null) {
            webHudInfo.font = webHudFont;
            webHudInfo.size = 12;
        }

        if (webStartButton != null && webStartButton.label != null) {
            webStartButton.label.font = webHudFont;
            webStartButton.label.size = 12;
        }

        if (webOpenButton != null && webOpenButton.label != null) {
            webOpenButton.label.font = webHudFont;
            webOpenButton.label.size = 12;
        }

        if (webStopButton != null && webStopButton.label != null) {
            webStopButton.label.font = webHudFont;
            webStopButton.label.size = 12;
        }
    } catch (e:Dynamic) {
        trace("[UTB WebHelper] Font loading error: " + Std.string(e));
    }
}

function createWebHud():Void {
    if (!isWindowsTarget()) return;
    if (webHudState == FlxG.state && webHudBg != null) return;

    webHudState = FlxG.state;
    var x = FlxG.width - 350;

    webHudBg = new FlxSprite(x, 12);
    webHudBg.makeGraphic(338, 132, 0xDD111722);
    webHudBg.scrollFactor.set(0, 0);

    webHudTitle = new FlxText(x + 12, 20, 314, tr("webhelper_title"), 16);
    webHudTitle.scrollFactor.set(0, 0);

    webHudInfo = new FlxText(x + 12, 46, 314, tr("webhelper_stopped"), 12);
    webHudInfo.scrollFactor.set(0, 0);

    webStartButton = new FlxButton(x + 12, 94, tr("webhelper_start"), function() {
        startWebHelper();
    }, 150, 28);
    webStartButton.scrollFactor.set(0, 0);

    webOpenButton = new FlxButton(x + 12, 94, tr("webhelper_open"), function() {
        if (!isWindowsTarget()) return;

        var url = "http://127.0.0.1:49152/";

        if (webStatus != null) {
            var lan = Reflect.field(webStatus, "lan") == true;
            var ipValue = Reflect.field(webStatus, "ip");
            var ip = ipValue == null ? "" : Std.string(ipValue);

            if (lan && ip != "" && ip != "null")
                url = "http://" + ip + ":49152/";
        }

        System.openURL(url);
    }, 150, 28);
    webOpenButton.scrollFactor.set(0, 0);

    webStopButton = new FlxButton(x + 174, 94, tr("webhelper_stop"), function() {
        stopWebHelper(false);
    }, 152, 28);
    webStopButton.scrollFactor.set(0, 0);

    FlxG.state.add(webHudBg);
    FlxG.state.add(webHudTitle);
    FlxG.state.add(webHudInfo);
    FlxG.state.add(webStartButton);
    FlxG.state.add(webOpenButton);
    FlxG.state.add(webStopButton);

    applyHudFont();
}

function updateWebHud():Void {
    if (!isWindowsTarget()) return;

    if (!isUTBModsMenu()) {
        if (webHudBg != null) {
            webHudBg.visible = false;
            webHudTitle.visible = false;
            webHudInfo.visible = false;
            webStartButton.visible = false;
            webOpenButton.visible = false;
            webStopButton.visible = false;
        }
        return;
    }

    createWebHud();

    webHudBg.visible = true;
    webHudTitle.visible = true;
    webHudInfo.visible = true;

    webStartButton.visible = false;
    webOpenButton.visible = false;
    webStopButton.visible = false;

    webHudTitle.text = tr("webhelper_title");

    var state = getStatusState();
    var info = "";

    if (!webPythonAvailable) {
        info = "未检测到 Python 环境，请安装 Python 并将 Python 添加到 PATH";
        webStartButton.visible = true;
        webStartButton.label.text = tr("webhelper_retry");
    } else if (state == "running") {
        var ipValue = Reflect.field(webStatus, "ip");
        var ip = ipValue == null ? "127.0.0.1" : Std.string(ipValue);
        var lan = Reflect.field(webStatus, "lan") == true;

        info = tr(lan ? "webhelper_lan" : "webhelper_local") + "：" + ip + ":49152";
        webOpenButton.visible = true;
        webStopButton.visible = true;
    } else if (state == "starting" || webStarting) {
        info = tr("webhelper_starting");
    } else if (state == "restarting" || webRestarting) {
        info = tr("webhelper_restarting");
    } else if (state == "stopping" || webStopRequested) {
        info = tr("webhelper_stopping");
    } else if (state == "error") {
        info = webLastError;
        webStartButton.visible = true;
        webStartButton.label.text = tr("webhelper_retry");
    } else {
        info = tr("webhelper_stopped");
        webStartButton.visible = true;
        webStartButton.label.text = tr("webhelper_start");
    }

    webHudInfo.text = info;
    webOpenButton.label.text = tr("webhelper_open");
    webStopButton.label.text = tr("webhelper_stop");

    applyHudFont();
}

function onCreate() {
    webBuildTarget = detectBuildTarget();

    trace("[UTB WebHelper] Initializing...");
    trace("[UTB WebHelper] Build target: " + webBuildTarget);

    webPlatformSupported = isWindowsTarget();

    if (!webPlatformSupported) {
        trace("[UTB WebHelper] WebHelper disabled: Windows target required.");
        return;
    }

    try {
        webScriptPath = Paths.modFolders("web_server.py");
        webLanguagePath = Paths.modFolders("data/language.json");

        if (!setupWebIpcPaths()) {
            trace("[UTB WebHelper] Initialization aborted: IPC directory unavailable.");
            return;
        }

        trace("[UTB WebHelper] Script: " + webScriptPath);
        trace("[UTB WebHelper] Language: " + webLanguagePath);

        loadWebLanguage();

        if (!FileSystem.exists(webScriptPath)) {
            trace("[UTB WebHelper] Script not found: " + webScriptPath);
            return;
        }

        webPythonAvailable = checkPythonEnvironment();

        if (!webPythonAvailable) {
            webLastError = "未检测到 Python 环境，请安装 Python 并将 Python 添加到 PATH";
            webStatus = {state: "error", error: webLastError};
            trace("[UTB WebHelper] " + webLastError);
        } else {
            trace("[UTB WebHelper] Python environment is available.");
        }

        if (settingEnabled("startSettingServerOnStart")) {
            trace("[UTB WebHelper] Automatic server startup enabled.");
            startWebHelper();
        } else {
            trace("[UTB WebHelper] Automatic server startup disabled.");
        }

    } catch (e:Dynamic) {
        trace("[UTB WebHelper] ERROR: " + Std.string(e));
    }
}

function onUpdate(elapsed:Float) {
    if (!webPlatformSupported) return;

    processWebRequest();

    webStatusTimer += elapsed;
    if (webStatusTimer >= 0.5) {
        webStatusTimer = 0;
        readWebStatus();
        loadWebLanguage();
    }

    webConfigTimer += elapsed;
    if (webConfigTimer >= 0.5) {
        webConfigTimer = 0;
        checkWebConfig();
    }

    updateWebHud();
}