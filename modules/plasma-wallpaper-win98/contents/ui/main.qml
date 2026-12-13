import QtCore
import QtQuick
import QtQuick.Window
import QtMultimedia
import Qt.labs.folderlistmodel
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager

WallpaperItem {
    id: root

    // =========================================================================
    // Live Shutter JSON configuration (falls back to Plasma KConfig defaults)
    // =========================================================================
    property var shutterConfig: null
    property string lastConfigRaw: ""
    property var lastConfigPaused: null
    property double lastCommandId: 0
    property bool runtimePaused: false
    property int scheduleTick: 0
    property bool pendingReloadAdvance: false
    property string lastActivePlaylistName: ""

    readonly property string monitorResKey: Math.round(root.width) + "x" + Math.round(root.height)
    readonly property string monitorKey: (Screen.name && Screen.name.length > 0) ? Screen.name : monitorResKey

    function matchesMonitorTarget(target) {
        if (!target || target === "all")
            return true;
        return target === root.monitorKey || target === root.monitorResKey;
    }

    function activeMonitorOverride() {
        if (!root.shutterConfig || !root.shutterConfig.monitors)
            return null;
        var ov = root.shutterConfig.monitors[root.monitorKey];
        if (!ov)
            ov = root.shutterConfig.monitors[root.monitorResKey];
        if (ov && ov.enabled)
            return ov;
        return null;
    }

    function parseHHMM(txt) {
        if (!txt)
            return -1;
        var parts = String(txt).split(":");
        if (parts.length !== 2)
            return -1;
        var h = parseInt(parts[0], 10);
        var m = parseInt(parts[1], 10);
        if (isNaN(h) || isNaN(m) || h < 0 || h > 23 || m < 0 || m > 59)
            return -1;
        return h * 60 + m;
    }

    function activeScheduleRule() {
        var _tick = root.scheduleTick;
        if (!root.shutterConfig || !root.shutterConfig.schedules)
            return null;
        var now = new Date();
        var curMin = now.getHours() * 60 + now.getMinutes();
        var rules = root.shutterConfig.schedules;
        for (var i = 0; i < rules.length; i++) {
            var r = rules[i];
            if (!r || !r.enabled)
                continue;
            var s = parseHHMM(r.start_time);
            var e = parseHHMM(r.end_time);
            if (s < 0 || e < 0)
                continue;
            if (s === e)
                return r;
            if (s < e) {
                if (curMin >= s && curMin < e)
                    return r;
            } else {
                if (curMin >= s || curMin < e)
                    return r;
            }
        }
        return null;
    }

    function findPlaylistByName(name) {
        if (!name || !root.shutterConfig || !root.shutterConfig.playlists)
            return null;
        var pls = root.shutterConfig.playlists;
        for (var i = 0; i < pls.length; i++) {
            if (pls[i] && pls[i].name === name)
                return pls[i];
        }
        return null;
    }

    function activePlaylistObj() {
        var ov = activeMonitorOverride();
        if (ov && ov.playlist_name)
            return findPlaylistByName(ov.playlist_name);
        var rule = activeScheduleRule();
        if (rule && rule.playlist_name)
            return findPlaylistByName(rule.playlist_name);
        if (root.shutterConfig && root.shutterConfig.active_playlist)
            return findPlaylistByName(root.shutterConfig.active_playlist);
        return null;
    }

    function effectiveTransitionField(field, kcfgFallback) {
        var ov = activeMonitorOverride();
        if (ov && ov.transition && ov.transition[field] !== undefined && ov.transition[field] !== null)
            return ov.transition[field];
        if (root.shutterConfig && root.shutterConfig.transition && root.shutterConfig.transition[field] !== undefined && root.shutterConfig.transition[field] !== null)
            return root.shutterConfig.transition[field];
        return kcfgFallback;
    }

    // Effective resolved settings
    readonly property string configuredFolder: {
        var pl = activePlaylistObj();
        if (pl && pl.folder_path)
            return pl.folder_path;
        var ov = activeMonitorOverride();
        if (ov && ov.folder_path)
            return ov.folder_path;
        var rule = activeScheduleRule();
        if (rule && rule.folder_path)
            return rule.folder_path;
        if (root.shutterConfig && root.shutterConfig.folder_path)
            return root.shutterConfig.folder_path;
        return root.configuration.FolderPath || "";
    }

    readonly property string fallbackImage: {
        if (root.shutterConfig && root.shutterConfig.fallback_image !== undefined)
            return root.shutterConfig.fallback_image;
        return root.configuration.FallbackImage || "";
    }

    readonly property int intervalMinutes: {
        var ov = activeMonitorOverride();
        if (ov && ov.interval_minutes > 0)
            return Math.max(1, ov.interval_minutes);
        if (root.shutterConfig && root.shutterConfig.interval_minutes > 0)
            return Math.max(1, root.shutterConfig.interval_minutes);
        return Math.max(1, root.configuration.IntervalMinutes || 15);
    }

    readonly property bool randomOrder: {
        var ov = activeMonitorOverride();
        if (ov && ov.random_order !== undefined && ov.random_order !== null)
            return Boolean(ov.random_order);
        if (root.shutterConfig && root.shutterConfig.random_order !== undefined)
            return Boolean(root.shutterConfig.random_order);
        return root.configuration.RandomOrder !== undefined ? root.configuration.RandomOrder : true;
    }

    readonly property bool pauseOnMaximized: {
        if (root.shutterConfig && root.shutterConfig.pause_on_maximized !== undefined)
            return Boolean(root.shutterConfig.pause_on_maximized);
        return root.configuration.PauseOnMaximized !== undefined ? root.configuration.PauseOnMaximized : true;
    }

    readonly property bool muteVideo: {
        if (root.shutterConfig && root.shutterConfig.mute_video !== undefined)
            return Boolean(root.shutterConfig.mute_video);
        return root.configuration.MuteVideo !== undefined ? root.configuration.MuteVideo : true;
    }

    readonly property bool userPaused: root.runtimePaused

    readonly property var allAnimatedTransitions: [
        "crossfade", "fade_black", "fade_white",
        "slide_left", "slide_right", "slide_up", "slide_down",
        "cover_left", "cover_up",
        "wipe_right", "wipe_left", "wipe_down", "wipe_up",
        "split_horizontal", "split_vertical",
        "zoom_fade", "zoom_out_fade", "spin_fade"
    ]

    function normalizeTransitionKey(key) {
        if (key === "wipe")
            return "wipe_right";
        return key || "crossfade";
    }

    readonly property string transitionType: normalizeTransitionKey(
        effectiveTransitionField("type", root.configuration.TransitionType || "crossfade")
    )

    readonly property string transitionMode: String(
        effectiveTransitionField("mode", root.configuration.TransitionMode || "single")
    )

    readonly property var transitionPool: {
        var val = effectiveTransitionField("pool", null);
        if (Array.isArray(val) && val.length > 0)
            return val;
        var raw = String(root.configuration.TransitionPool || "");
        if (raw.length > 0) {
            var parts = raw.split(",");
            var out = [];
            for (var i = 0; i < parts.length; i++) {
                var p = normalizeTransitionKey(parts[i].trim());
                if (p && p !== "none")
                    out.push(p);
            }
            if (out.length > 0)
                return out;
        }
        return root.allAnimatedTransitions;
    }

    readonly property int transitionDurationMs: Math.max(
        0,
        Number(effectiveTransitionField(
            "duration_ms",
            root.configuration.TransitionDurationMs !== undefined ? root.configuration.TransitionDurationMs : 650
        ))
    )

    readonly property string transitionEasing: String(
        effectiveTransitionField("easing", root.configuration.TransitionEasing || "in_out_cubic")
    )

    readonly property string effectiveFillModeName: (root.shutterConfig && root.shutterConfig.fill_mode)
        ? root.shutterConfig.fill_mode
        : (root.configuration.FillMode || "crop")

    readonly property int effectiveImageFillMode: {
        if (effectiveFillModeName === "fit")
            return Image.PreserveAspectFit;
        if (effectiveFillModeName === "stretch")
            return Image.Stretch;
        return Image.PreserveAspectCrop;
    }

    readonly property int effectiveVideoFillMode: {
        if (effectiveFillModeName === "fit")
            return VideoOutput.PreserveAspectFit;
        if (effectiveFillModeName === "stretch")
            return VideoOutput.Stretch;
        return VideoOutput.PreserveAspectCrop;
    }

    // =========================================================================
    // Active media & A/B ping-pong transition state
    // =========================================================================
    property int currentIndex: -1
    property string currentUrl: ""
    property string currentType: "image" // "image" | "gif" | "video"
    property bool hasMaximizedWindow: false
    readonly property bool shouldPause: root.pauseOnMaximized && root.hasMaximizedWindow

    // Static image double-buffering (0 = slotA active, 1 = slotB active)
    property int activeSlot: 0
    property string slotAUrl: ""
    property string slotBUrl: ""
    property int pendingSlot: -1
    property real transitionProgress: 1.0 // 0.0 = outgoing visible, 1.0 = incoming visible
    property string activeAnimType: "none"
    property int poolCycleIndex: 0
    property string lastPickedAnim: ""

    contextualActions: [nextWallpaperAction]

    PlasmaCore.Action {
        id: nextWallpaperAction
        text: "Next Wallpaper"
        icon.name: "user-desktop"
        onTriggered: root.advanceWallpaper()
    }

    function normalizeFolderUrl(path) {
        if (!path || path.length === 0)
            return "";
        if (path.startsWith("file://"))
            return path;
        return "file://" + path;
    }

    function detectMediaType(urlStr) {
        var lower = String(urlStr || "").toLowerCase();
        if (lower.endsWith(".mp4") || lower.endsWith(".webm") || lower.endsWith(".mkv") || lower.endsWith(".mov") || lower.endsWith(".avi"))
            return "video";
        if (lower.endsWith(".gif"))
            return "gif";
        return "image";
    }

    function easingTypeFromName(name) {
        if (name === "out_cubic")
            return Easing.OutCubic;
        if (name === "in_out_quad")
            return Easing.InOutQuad;
        if (name === "linear")
            return Easing.Linear;
        return Easing.InOutCubic;
    }

    function compilePlaylistMatchers(pl) {
        if (!pl || !pl.include_pattern || pl.include_pattern.length === 0)
            return [];
        var tokens = String(pl.include_pattern).split(",");
        var matchers = [];
        for (var j = 0; j < tokens.length; j++) {
            var tok = tokens[j].trim().toLowerCase();
            if (tok.length === 0)
                continue;
            if (tok.indexOf("*") >= 0 || tok.indexOf("?") >= 0) {
                // Collapse consecutive '*' to prevent exponential regex backtracking (ReDoS)
                var escaped = tok
                    .replace(/\*+/g, "*")
                    .replace(/[.+^${}()|[\]\\]/g, "\\$&")
                    .replace(/\*/g, ".*")
                    .replace(/\?/g, ".");
                matchers.push({ regex: new RegExp("^" + escaped + "$") });
            } else {
                matchers.push({ text: tok });
            }
        }
        return matchers;
    }

    function matchesPlaylist(urlStr, pl, compiledMatchers) {
        if (!pl)
            return true;
        var kind = detectMediaType(urlStr);
        if (pl.media_kind === "images" && kind !== "image")
            return false;
        if (pl.media_kind === "animated" && kind === "image")
            return false;

        var clean = String(urlStr || "");
        var slashIdx = clean.lastIndexOf("/");
        var baseName = slashIdx >= 0 ? clean.slice(slashIdx + 1).toLowerCase() : clean.toLowerCase();

        if (pl.files && pl.files.length > 0) {
            var cleanLower = clean.toLowerCase();
            var found = false;
            for (var i = 0; i < pl.files.length; i++) {
                var target = String(pl.files[i]).toLowerCase();
                if (
                    baseName === target
                    || cleanLower === target
                    || cleanLower === ("file://" + target)
                    || (target.indexOf("/") >= 0 && cleanLower.endsWith("/" + target))
                ) {
                    found = true;
                    break;
                }
            }
            if (!found)
                return false;
        }

        if (compiledMatchers && compiledMatchers.length > 0) {
            var matched = false;
            for (var j = 0; j < compiledMatchers.length; j++) {
                var m = compiledMatchers[j];
                if (m.regex) {
                    if (m.regex.test(baseName)) {
                        matched = true;
                        break;
                    }
                } else if (baseName.indexOf(m.text) >= 0) {
                    matched = true;
                    break;
                }
            }
            if (!matched)
                return false;
        }
        return true;
    }

    function pickNextTransitionType() {
        var mode = root.transitionMode;
        if (mode === "random_all") {
            var all = root.allAnimatedTransitions;
            var idx = Math.floor(Math.random() * all.length);
            var picked = all[idx];
            if (picked === root.lastPickedAnim && all.length > 1)
                picked = all[(idx + 1) % all.length];
            root.lastPickedAnim = picked;
            return picked;
        }
        if (mode === "random_pool") {
            var pool = root.transitionPool;
            if (!pool || pool.length === 0)
                pool = root.allAnimatedTransitions;
            var rIdx = Math.floor(Math.random() * pool.length);
            var rPicked = normalizeTransitionKey(pool[rIdx]);
            if (rPicked === root.lastPickedAnim && pool.length > 1)
                rPicked = normalizeTransitionKey(pool[(rIdx + 1) % pool.length]);
            root.lastPickedAnim = rPicked;
            return rPicked;
        }
        if (mode === "cycle_pool") {
            var cPool = root.transitionPool;
            if (!cPool || cPool.length === 0)
                cPool = root.allAnimatedTransitions;
            var cPicked = normalizeTransitionKey(cPool[root.poolCycleIndex % cPool.length]);
            root.poolCycleIndex = (root.poolCycleIndex + 1) % cPool.length;
            root.lastPickedAnim = cPicked;
            return cPicked;
        }
        return root.transitionType;
    }

    function beginStaticTransition(targetSlot) {
        root.pendingSlot = -1;
        root.activeSlot = targetSlot;

        var tType = pickNextTransitionType();
        var tDur = root.transitionDurationMs;
        if (tType === "none" || tDur <= 0 || (root.slotAUrl.length === 0 || root.slotBUrl.length === 0)) {
            transitionAnim.stop();
            root.activeAnimType = "none";
            root.transitionProgress = 1.0;
            clearInactiveSlot();
            return;
        }

        root.activeAnimType = tType;
        transitionAnim.stop();
        transitionAnim.duration = tDur;
        transitionAnim.easing.type = easingTypeFromName(root.transitionEasing);
        root.transitionProgress = 0.0;
        transitionAnim.start();
    }

    function clearInactiveSlot() {
        if (root.activeSlot === 0) {
            root.slotBUrl = "";
        } else {
            root.slotAUrl = "";
        }
    }

    function clearSlotUrl(slotIndex) {
        if (slotIndex === 0)
            root.slotAUrl = "";
        else
            root.slotBUrl = "";
    }

    function applyMedia(urlStr) {
        var resolved = urlStr || "";
        if (resolved.length === 0 && root.fallbackImage.length > 0) {
            resolved = normalizeFolderUrl(root.fallbackImage);
        }
        var kind = detectMediaType(resolved);
        root.currentType = kind;
        root.currentUrl = resolved;

        if (kind === "video") {
            transitionAnim.stop();
            root.pendingSlot = -1;
            root.slotAUrl = "";
            root.slotBUrl = "";
            mediaPlayer.source = resolved;
            if (!root.shouldPause) {
                mediaPlayer.play();
            } else {
                mediaPlayer.pause();
            }
        } else if (kind === "gif") {
            transitionAnim.stop();
            root.pendingSlot = -1;
            root.slotAUrl = "";
            root.slotBUrl = "";
            mediaPlayer.stop();
            mediaPlayer.source = "";
        } else {
            mediaPlayer.stop();
            mediaPlayer.source = "";
            // Settle any in-flight transition cleanly so rapid "Next" clicks never overwrite a visible outgoing layer
            if (transitionAnim.running) {
                transitionAnim.stop();
                root.transitionProgress = 1.0;
                clearInactiveSlot();
            }
            var nextSlot = root.activeSlot === 0 ? 1 : 0;
            root.pendingSlot = nextSlot;
            if (nextSlot === 0) {
                root.slotAUrl = resolved;
                if (wrapSlotA.imageReady)
                    beginStaticTransition(0);
            } else {
                root.slotBUrl = resolved;
                if (wrapSlotB.imageReady)
                    beginStaticTransition(1);
            }
        }
    }

    function checkPlaylistTransition() {
        var pl = activePlaylistObj();
        var plName = pl ? String(pl.name || "") : "";
        if (plName !== root.lastActivePlaylistName) {
            root.lastActivePlaylistName = plName;
            if (root.currentUrl.length > 0 && folderModel.count > 0) {
                root.advanceWallpaper();
            }
        }
    }

    function advanceWallpaper() {
        var count = folderModel.count;
        if (count <= 0) {
            currentIndex = -1;
            applyMedia("");
            return;
        }

        var pl = activePlaylistObj();
        root.lastActivePlaylistName = pl ? String(pl.name || "") : "";
        var matchers = compilePlaylistMatchers(pl);
        var urls = [];
        var activeIdx = -1;
        for (var i = 0; i < count; i++) {
            var u = String(folderModel.get(i, "fileUrl") || "");
            if (!matchesPlaylist(u, pl, matchers))
                continue;
            if (u === root.currentUrl)
                activeIdx = urls.length;
            urls.push(u);
        }

        if (urls.length === 0) {
            currentIndex = -1;
            applyMedia("");
            return;
        }
        if (urls.length === 1) {
            currentIndex = 0;
            applyMedia(urls[0]);
            return;
        }

        var nextIdx = 0;
        if (root.randomOrder) {
            nextIdx = Math.floor(Math.random() * (urls.length - 1));
            if (activeIdx >= 0 && nextIdx >= activeIdx)
                nextIdx += 1;
        } else {
            nextIdx = (activeIdx + 1) % urls.length;
        }

        currentIndex = nextIdx;
        applyMedia(urls[nextIdx]);
        rotateTimer.restart();
    }

    // =========================================================================
    // Instant inotify-driven Shutter sync (0 idle forks, ~20 ms latency)
    // =========================================================================
    readonly property string shutterConfigDirUrl: {
        var base = String(StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) || "");
        if (base.endsWith("/"))
            base = base.slice(0, -1);
        return base + "/shutter";
    }
    readonly property string shutterReadCmd: "sh -c 'd=\"${XDG_CONFIG_HOME:-$HOME/.config}/shutter\"; if [ ! -d \"$d\" ]; then mkdir -p -m 700 \"$d\"; printf \"__SHUTTER_DIR_CREATED__\\n\"; fi; cat \"$d/config.json\" 2>/dev/null; printf \"\\n__SHUTTER_SEP__\\n\"; cat \"$d/command.json\" 2>/dev/null'"
    property int readSeq: 0

    function triggerShutterRead() {
        root.readSeq += 1;
        shutterPoller.connectSource(root.shutterReadCmd + " # " + root.readSeq);
    }

    Timer {
        id: tickDebounce
        interval: 30
        repeat: false
        onTriggered: root.triggerShutterRead()
    }

    Timer {
        id: scheduleClockTimer
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            root.scheduleTick += 1;
            root.checkPlaylistTransition();
        }
    }

    FolderListModel {
        id: shutterTickWatcher
        folder: root.shutterConfigDirUrl
        nameFilters: ["*.tick", "config.json"]
        showDirs: false
        showDotAndDotDot: false
        showHidden: false
        onRowsInserted: tickDebounce.restart()
        onStatusChanged: {
            if (status === FolderListModel.Ready)
                tickDebounce.restart();
        }
    }

    function applyParsedConfig(cfgText) {
        if (!cfgText || cfgText.length === 0)
            return false;
        try {
            var parsed = JSON.parse(cfgText);
            root.lastConfigRaw = cfgText;
            root.shutterConfig = parsed;
            var cfgPaused = Boolean(parsed && parsed.paused);
            // Only overwrite runtimePaused if config.json's paused flag actually changed
            if (root.lastConfigPaused === null || cfgPaused !== root.lastConfigPaused) {
                root.lastConfigPaused = cfgPaused;
                root.runtimePaused = cfgPaused;
            }
            rotateTimer.restart();
            return true;
        } catch (e) {
            console.warn("Shutter config.json parse error:", e);
            return false;
        }
    }

    function handleShutterSnapshot(stdout) {
        if (!stdout)
            return;
        var createdPrefix = "__SHUTTER_DIR_CREATED__\n";
        if (stdout.startsWith(createdPrefix)) {
            stdout = stdout.slice(createdPrefix.length);
            // Re-attach FolderListModel now that ~/.config/shutter exists on disk
            shutterTickWatcher.folder = "";
            shutterTickWatcher.folder = Qt.binding(function() {
                return root.shutterConfigDirUrl;
            });
        }
        var sep = "\n__SHUTTER_SEP__\n";
        var idx = stdout.indexOf(sep);
        if (idx < 0)
            return;
        var cfgText = stdout.slice(0, idx).trim();
        var cmdText = stdout.slice(idx + sep.length).trim();

        var configUpdated = false;
        if (cfgText.length > 0 && cfgText !== root.lastConfigRaw) {
            configUpdated = applyParsedConfig(cfgText);
        }

        if (cmdText.length > 0) {
            try {
                var cmd = JSON.parse(cmdText);
                if (!cmd || !cmd.id || cmd.id <= root.lastCommandId) {
                    if (configUpdated)
                        root.checkPlaylistTransition();
                    return;
                }
                root.lastCommandId = cmd.id;
                // Normalize microsecond (v0.2.0+), nanosecond (legacy), or millisecond IDs to ms
                var cmdMs = cmd.id >= 1e17
                    ? Math.floor(cmd.id / 1e6)
                    : (cmd.id >= 1e14 ? Math.floor(cmd.id / 1000) : cmd.id);
                if (Date.now() - cmdMs > 15000) {
                    if (configUpdated)
                        root.checkPlaylistTransition();
                    return;
                }
                if (!root.matchesMonitorTarget(cmd.monitor)) {
                    if (configUpdated)
                        root.checkPlaylistTransition();
                    return;
                }
                if (cmd.action === "next") {
                    root.advanceWallpaper();
                } else if (cmd.action === "pause") {
                    root.runtimePaused = true;
                } else if (cmd.action === "resume") {
                    root.runtimePaused = false;
                    rotateTimer.restart();
                } else if (cmd.action === "reload") {
                    applyParsedConfig(cfgText);
                    var targetUrl = root.normalizeFolderUrl(root.configuredFolder);
                    if (targetUrl.length > 0) {
                        // Force FolderListModel rescan while preserving the declarative binding
                        root.pendingReloadAdvance = true;
                        folderModel.folder = "";
                        folderModel.folder = Qt.binding(function() {
                            return root.normalizeFolderUrl(root.configuredFolder);
                        });
                    } else {
                        root.pendingReloadAdvance = false;
                        root.advanceWallpaper();
                    }
                }
                return;
            } catch (e) {
                console.warn("Shutter command.json parse error:", e);
            }
        }

        if (configUpdated)
            root.checkPlaylistTransition();
    }

    Plasma5Support.DataSource {
        id: shutterPoller
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            if (data && data["stdout"] !== undefined)
                root.handleShutterSnapshot(String(data["stdout"]));
            disconnectSource(sourceName);
        }
    }

    // =========================================================================
    // Smart auto-pause (occluded by maximized/fullscreen windows)
    // =========================================================================
    function updateOcclusionState() {
        if (!root.pauseOnMaximized) {
            root.hasMaximizedWindow = false;
            return;
        }
        var occluded = false;
        var n = tasksModel.count;
        for (var i = 0; i < n; i++) {
            var idx = tasksModel.index(i, 0);
            var minimized = Boolean(tasksModel.data(idx, TaskManager.AbstractTasksModel.IsMinimized));
            if (minimized)
                continue;
            var maximized = Boolean(tasksModel.data(idx, TaskManager.AbstractTasksModel.IsMaximized));
            var fullscreen = Boolean(tasksModel.data(idx, TaskManager.AbstractTasksModel.IsFullScreen));
            if (maximized || fullscreen) {
                occluded = true;
                break;
            }
        }
        root.hasMaximizedWindow = occluded;
    }

    onShouldPauseChanged: {
        if (root.currentType === "video") {
            if (root.shouldPause) {
                mediaPlayer.pause();
            } else if (mediaPlayer.source.toString().length > 0) {
                mediaPlayer.play();
            }
        }
    }

    FolderListModel {
        id: folderModel
        folder: root.normalizeFolderUrl(root.configuredFolder)
        nameFilters: [
            "*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp",
            "*.gif",
            "*.mp4", "*.webm", "*.mkv", "*.mov", "*.avi"
        ]
        showDirs: false
        showDotAndDotDot: false
        showHidden: false
        caseSensitive: false
        sortField: FolderListModel.Name

        onCountChanged: {
            if (root.pendingReloadAdvance)
                return;
            if (count > 0 && (root.currentIndex < 0 || root.currentUrl.length === 0)) {
                root.advanceWallpaper();
            } else if (count === 0) {
                root.currentIndex = -1;
                root.applyMedia("");
            }
        }

        onStatusChanged: {
            if (status === FolderListModel.Ready) {
                if (root.pendingReloadAdvance) {
                    root.pendingReloadAdvance = false;
                    root.advanceWallpaper();
                } else if (root.currentUrl.length === 0) {
                    root.advanceWallpaper();
                }
            }
        }
    }

    Timer {
        id: rotateTimer
        interval: root.intervalMinutes * 60 * 1000
        running: !root.userPaused
        repeat: true
        onTriggered: root.advanceWallpaper()
    }

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    TaskManager.TasksModel {
        id: tasksModel
        filterByVirtualDesktop: true
        virtualDesktop: virtualDesktopInfo.currentDesktop
        filterByScreen: root.parent && root.parent.screenGeometry !== undefined
        screenGeometry: (root.parent && root.parent.screenGeometry !== undefined)
            ? root.parent.screenGeometry
            : Qt.rect(0, 0, 0, 0)
        groupMode: TaskManager.TasksModel.GroupDisabled

        onCountChanged: occlusionDebounce.restart()
        onDataChanged: occlusionDebounce.restart()
        onRowsInserted: occlusionDebounce.restart()
        onRowsRemoved: occlusionDebounce.restart()
        onModelReset: occlusionDebounce.restart()
    }

    Timer {
        id: occlusionDebounce
        interval: 150
        repeat: false
        onTriggered: root.updateOcclusionState()
    }

    NumberAnimation {
        id: transitionAnim
        target: root
        property: "transitionProgress"
        from: 0.0
        to: 1.0
        duration: 650
        easing.type: Easing.InOutCubic
        onFinished: root.clearInactiveSlot()
    }

    Component.onCompleted: {
        triggerShutterRead();
        updateOcclusionState();
        if (folderModel.count > 0) {
            advanceWallpaper();
        } else {
            applyMedia("");
        }
    }

    // =========================================================================
    // Wallpaper Surface with consolidated A/B StaticSlot (19 effects)
    // =========================================================================
    component StaticSlot: Item {
        required property int slotIndex
        required property string imageUrl
        readonly property bool imageReady: slotImg.status === Image.Ready

        x: surface.layerX(slotIndex)
        y: surface.layerY(slotIndex)
        width: surface.layerClipWidth(slotIndex)
        height: surface.layerClipHeight(slotIndex)
        clip: surface.isClipTransition(root.activeAnimType)
        visible: root.currentType === "image" && imageUrl.length > 0
        opacity: surface.layerOpacity(slotIndex)
        scale: surface.layerScale(slotIndex)
        rotation: surface.layerRotation(slotIndex)
        z: root.activeSlot === slotIndex ? 2 : 1

        Image {
            id: slotImg
            x: surface.innerImageX(parent.slotIndex)
            y: surface.innerImageY(parent.slotIndex)
            width: surface.width
            height: surface.height
            source: parent.imageUrl
            sourceSize.width: surface.width > 1 ? Math.round(surface.width) : 0
            sourceSize.height: surface.height > 1 ? Math.round(surface.height) : 0
            fillMode: root.effectiveImageFillMode
            asynchronous: true
            smooth: true
            cache: false
            onStatusChanged: {
                if (status === Image.Ready && root.pendingSlot === parent.slotIndex) {
                    root.beginStaticTransition(parent.slotIndex);
                } else if (status === Image.Error && root.pendingSlot === parent.slotIndex) {
                    root.pendingSlot = -1;
                    root.clearSlotUrl(parent.slotIndex);
                }
            }
        }
    }

    Rectangle {
        id: surface
        anchors.fill: parent
        color: "#008080"
        clip: true

        function isClipTransition(kind) {
            return kind === "wipe_right" || kind === "wipe_left"
                || kind === "wipe_down" || kind === "wipe_up"
                || kind === "split_horizontal" || kind === "split_vertical";
        }

        function layerOpacity(slotIndex) {
            var isIncoming = (root.activeSlot === slotIndex);
            var t = root.transitionProgress;
            var kind = root.activeAnimType;
            if (kind === "none" || t >= 1.0)
                return isIncoming ? 1.0 : 0.0;
            if (kind === "crossfade" || kind === "zoom_fade" || kind === "zoom_out_fade" || kind === "spin_fade") {
                if (root.effectiveImageFillMode === Image.PreserveAspectFit)
                    return isIncoming ? t : (1.0 - t);
                return isIncoming ? t : 1.0;
            }
            if (kind === "fade_black" || kind === "fade_white") {
                if (t < 0.5)
                    return isIncoming ? 0.0 : (1.0 - t * 2.0);
                return isIncoming ? ((t - 0.5) * 2.0) : 0.0;
            }
            return 1.0;
        }

        function layerX(slotIndex) {
            var isIncoming = (root.activeSlot === slotIndex);
            var t = root.transitionProgress;
            var kind = root.activeAnimType;
            if (t >= 1.0)
                return 0;
            if (kind === "slide_left")
                return isIncoming ? surface.width * (1.0 - t) : -surface.width * t;
            if (kind === "slide_right")
                return isIncoming ? -surface.width * (1.0 - t) : surface.width * t;
            if (kind === "cover_left")
                return isIncoming ? surface.width * (1.0 - t) : 0;
            if (kind === "wipe_left" && isIncoming)
                return surface.width * (1.0 - t);
            if (kind === "split_horizontal" && isIncoming)
                return (surface.width - surface.width * t) * 0.5;
            return 0;
        }

        function layerY(slotIndex) {
            var isIncoming = (root.activeSlot === slotIndex);
            var t = root.transitionProgress;
            var kind = root.activeAnimType;
            if (t >= 1.0)
                return 0;
            if (kind === "slide_up")
                return isIncoming ? surface.height * (1.0 - t) : -surface.height * t;
            if (kind === "slide_down")
                return isIncoming ? -surface.height * (1.0 - t) : surface.height * t;
            if (kind === "cover_up")
                return isIncoming ? surface.height * (1.0 - t) : 0;
            if (kind === "wipe_up" && isIncoming)
                return surface.height * (1.0 - t);
            if (kind === "split_vertical" && isIncoming)
                return (surface.height - surface.height * t) * 0.5;
            return 0;
        }

        function layerClipWidth(slotIndex) {
            var isIncoming = (root.activeSlot === slotIndex);
            var t = root.transitionProgress;
            var kind = root.activeAnimType;
            if (t < 1.0 && isIncoming && (kind === "wipe_right" || kind === "wipe_left" || kind === "split_horizontal"))
                return surface.width * t;
            return surface.width;
        }

        function layerClipHeight(slotIndex) {
            var isIncoming = (root.activeSlot === slotIndex);
            var t = root.transitionProgress;
            var kind = root.activeAnimType;
            if (t < 1.0 && isIncoming && (kind === "wipe_down" || kind === "wipe_up" || kind === "split_vertical"))
                return surface.height * t;
            return surface.height;
        }

        function innerImageX(slotIndex) {
            var isIncoming = (root.activeSlot === slotIndex);
            var t = root.transitionProgress;
            var kind = root.activeAnimType;
            if (t < 1.0 && isIncoming && (kind === "wipe_left" || kind === "split_horizontal"))
                return -layerX(slotIndex);
            return 0;
        }

        function innerImageY(slotIndex) {
            var isIncoming = (root.activeSlot === slotIndex);
            var t = root.transitionProgress;
            var kind = root.activeAnimType;
            if (t < 1.0 && isIncoming && (kind === "wipe_up" || kind === "split_vertical"))
                return -layerY(slotIndex);
            return 0;
        }

        function layerScale(slotIndex) {
            var isIncoming = (root.activeSlot === slotIndex);
            var t = root.transitionProgress;
            var kind = root.activeAnimType;
            if (!isIncoming || t >= 1.0)
                return 1.0;
            if (kind === "zoom_fade")
                return 1.12 - 0.12 * t;
            if (kind === "zoom_out_fade")
                return 0.88 + 0.12 * t;
            if (kind === "spin_fade")
                return 1.10 - 0.10 * t;
            return 1.0;
        }

        function layerRotation(slotIndex) {
            var isIncoming = (root.activeSlot === slotIndex);
            var t = root.transitionProgress;
            if (root.activeAnimType === "spin_fade" && isIncoming && t < 1.0)
                return -6.0 * (1.0 - t);
            return 0.0;
        }

        Rectangle {
            anchors.fill: parent
            color: root.activeAnimType === "fade_white" ? "#ffffff" : "#000000"
            visible: (root.activeAnimType === "fade_black" || root.activeAnimType === "fade_white") && root.transitionProgress < 1.0
            z: 0
        }

        StaticSlot {
            id: wrapSlotA
            slotIndex: 0
            imageUrl: root.slotAUrl
        }

        StaticSlot {
            id: wrapSlotB
            slotIndex: 1
            imageUrl: root.slotBUrl
        }

        AnimatedImage {
            id: gifImage
            anchors.fill: parent
            visible: root.currentType === "gif"
            source: visible ? root.currentUrl : ""
            sourceSize.width: surface.width > 1 ? Math.round(surface.width) : 0
            sourceSize.height: surface.height > 1 ? Math.round(surface.height) : 0
            fillMode: root.effectiveImageFillMode
            asynchronous: true
            smooth: true
            cache: false
            playing: visible
            paused: root.shouldPause
            z: 3
        }

        MediaPlayer {
            id: mediaPlayer
            loops: MediaPlayer.Infinite
            audioOutput: AudioOutput {
                muted: root.muteVideo
                volume: root.muteVideo ? 0.0 : 0.5
            }
            videoOutput: videoOutput
            onErrorOccurred: function(error, errorString) {
                console.warn("Neo-Win98 Wallpaper video error:", errorString);
            }
        }

        VideoOutput {
            id: videoOutput
            anchors.fill: parent
            visible: root.currentType === "video"
            fillMode: root.effectiveVideoFillMode
            z: 3
        }
    }
}
