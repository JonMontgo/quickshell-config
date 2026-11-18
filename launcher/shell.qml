// Quickshell launcher for Hyprland.
//
// Run with:
//   qs -p ~/.config/quickshell/launcher/shell.qml -d
//
// Toggle with:
//   qs ipc -p ~/.config/quickshell/launcher/shell.qml call launcher toggle
//
// The UI is a stack of pages. Any item can either run an action or open a
// child page, which is what makes multi-level menus (store -> pet -> action)
// work without any special picker support.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "Theme.js" as Theme

PanelWindow {
    id: root

    visible: false
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-launcher"
    WlrLayershell.keyboardFocus: root.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    focusable: true

    readonly property string home: String(Quickshell.env("HOME"))
    readonly property string vpnHelper: home + "/.config/quickshell/launcher/scripts/vpn.sh"
    readonly property string opHelper: home + "/.config/quickshell/launcher/scripts/1password.sh"

    readonly property color cBg: Theme.bg
    readonly property color cBase: Theme.base
    readonly property color cBase2: Theme.base2
    readonly property color cText: Theme.text
    readonly property color cMuted: Theme.muted
    readonly property color cAccent: Theme.accent
    readonly property color cRed: Theme.red

    property var pageStack: []
    property var filtered: []
    property var opItemsCache: null
    property bool opLoading: false
    property bool opAutoHidden: false
    property string pendingFocusAddress: ""
    property string query: ""
    property int selected: 0
    property string pageTitle: "Launcher"
    property string status: ""

    // ---------------------------------------------------------------- pages

    function currentPage() {
        return root.pageStack.length > 0 ? root.pageStack[root.pageStack.length - 1] : null;
    }

    function rootItems() {
        var items = [
            { label: "VPN — connect", subtitle: "WireGuard profiles and NordVPN", glyph: "󰖂", open: function() { root.loadVpnRoot(); } },
            { label: "1Password — copy a field", subtitle: "Passwords, usernames, and OTPs", glyph: "󰌾", open: function() { root.loadOpItems(false); } },
            { label: "Windows — switch", subtitle: "Focus an open window", glyph: "󰖯", open: function() { root.loadWindows(); } }
        ];

        var apps = DesktopEntries.applications.values.slice();
        apps.sort(function(a, b) { return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1; });

        for (var i = 0; i < apps.length; ++i) {
            var e = apps[i];
            var kw = e.keywords && e.keywords.length ? e.keywords.join(" ") : "";
            items.push({
                label: e.name,
                subtitle: e.comment || e.genericName || "",
                keywords: (e.genericName || "") + " " + kw + " " + (e.id || ""),
                iconPath: e.icon ? Quickshell.iconPath(e.icon, true) : "",
                glyph: "󰀻",
                run: (function(entry) { return function() { entry.execute(); }; })(e),
                close: true
            });
        }

        return items;
    }

    function refreshRoot() {
        var page = root.currentPage();
        if (!page || page.title !== "Launcher")
            return;
        page.items = root.rootItems();
        root.pageStack = root.pageStack.slice();
        root.applyFilter();
    }

    function backItem() {
        return {
            label: "← Back",
            subtitle: "Return to the previous menu",
            glyph: "󰁍",
            run: function() { root.popPage(); },
            close: false
        };
    }

    function loadingItem(text) {
        return { label: text || "Loading…", subtitle: "", glyph: "󰔟", disabled: true };
    }

    function errorItem(msg) {
        return {
            label: "Error",
            subtitle: String(msg || "Unknown error").trim(),
            glyph: "󰅚",
            disabled: true
        };
    }

    function pushPage(title, items) {
        var page = { title: title, items: items };
        root.pageStack = root.pageStack.concat([page]);
        root.pageTitle = title;
        root.query = "";
        input.text = "";
        root.selected = 0;
        root.applyFilter();
        return page;
    }

    function replacePage(items) {
        var page = root.currentPage();
        if (!page)
            return;
        page.items = items;
        root.pageStack = root.pageStack.slice();
        root.applyFilter();
    }

    function replacePageIf(page, items) {
        if (root.currentPage() === page)
            root.replacePage(items);
    }

    function popPage() {
        if (root.pageStack.length > 1) {
            root.pageStack = root.pageStack.slice(0, -1);
            var page = root.currentPage();
            if (page && page.title === "Launcher") {
                page.items = root.rootItems();
                root.pageStack = root.pageStack.slice();
            }
            root.pageTitle = page ? page.title : "Launcher";
            root.query = "";
            input.text = "";
            root.selected = 0;
            root.applyFilter();
        } else {
            root.close();
        }
    }

    function openRoot() {
        root.opAutoHidden = false;
        root.pageStack = [{ title: "Launcher", items: root.rootItems() }];
        root.pageTitle = "Launcher";
        root.query = "";
        input.text = "";
        root.selected = 0;
        root.status = "";
        root.applyFilter();
        root.visible = true;
        Qt.callLater(function() { input.forceActiveFocus(); });
    }

    function close() {
        root.opAutoHidden = false;
        root.visible = false;
        root.status = "";
        root.query = "";
    }

    function setStatus(msg) {
        root.status = msg;
        statusTimer.restart();
    }

    function notifyUser(title, body) {
        Quickshell.execDetached(["notify-send", "-a", "Quickshell", "-u", "normal", "-t", "6000", title, body]);
    }

    // op can block while 1Password is locked, and its auth prompt would be
    // hidden behind our layer-shell overlay. If the item load is still running
    // after a short grace period, get out of the way and let authentication
    // happen; the load callback reopens the launcher when op succeeds.
    function maybeHideForOpAuth() {
        if (!root.opLoading || !root.visible || !opProc.running)
            return;
        root.opAutoHidden = true;
        root.visible = false;
        root.notifyUser("1Password", "Unlock the 1Password app to continue. The launcher will return when it's ready.");
    }

    // ------------------------------------------------------------- filtering

    // Score a fuzzy subsequence. Gaps, late starts, and long haystacks are
    // penalized so a real prefix match always beats a stretched match.
    function fuzzyText(text, q) {
        var ti = 0, qi = 0, score = 0, streak = 0, first = -1, last = -1, gaps = 0;
        for (; ti < text.length && qi < q.length; ++ti) {
            if (text.charAt(ti) === q.charAt(qi)) {
                if (first < 0)
                    first = ti;
                if (last >= 0)
                    gaps += ti - last - 1;
                last = ti;
                ++qi;
                ++streak;
                score += 10 + streak * 5;
            } else {
                streak = 0;
            }
        }
        if (qi < q.length)
            return -1;
        return score - first * 8 - gaps * 6 - (text.length - q.length) * 0.2;
    }

    // Tiered text score:
    //   exact > prefix > word-boundary substring > substring > fuzzy
    function scoreText(text, q) {
        if (!text)
            return -1;

        if (text === q)
            return 200000;

        var idx = text.indexOf(q);
        if (idx === 0)
            return 100000 - text.length;

        if (idx > 0) {
            var boundary = /[\s\-_.\/:()\[\]]/.test(text.charAt(idx - 1));
            return (boundary ? 70000 : 50000) - idx * 100 - text.length;
        }

        var f = root.fuzzyText(text, q);
        if (f < 0)
            return -1;
        return 20000 + Math.max(0, f);
    }

    // The desktop-entry name is the only thing that can produce a high score.
    // Comment/generic-name/keywords matches are deliberately much weaker and
    // only count when contiguous, so "disc" cannot match "Disk Usage Analyzer"
    // through a stretched subsequence in its comment.
    function scoreItem(item, q) {
        if (!item || item.disabled)
            return -1;

        var label = String(item.label || "").toLowerCase();
        var meta = (String(item.subtitle || "") + " " + String(item.keywords || "")).toLowerCase();

        var labelScore = root.scoreText(label, q);
        if (labelScore >= 0)
            return 1000000 + labelScore;

        var metaIdx = meta.indexOf(q);
        if (metaIdx >= 0) {
            var boundary = metaIdx === 0 || /[\s\-_.\/:()\[\]]/.test(meta.charAt(metaIdx - 1));
            return (boundary ? 8000 : 5000) - metaIdx * 10 - meta.length * 0.1;
        }

        return -1;
    }

    function applyFilter() {
        var page = root.currentPage();
        var items = page ? page.items : [];
        var q = root.query.trim().toLowerCase();

        if (q === "") {
            root.filtered = items;
            root.selected = 0;
            return;
        }

        var scored = [];
        for (var i = 0; i < items.length; ++i) {
            var s = root.scoreItem(items[i], q);
            if (s >= 0)
                scored.push({ item: items[i], score: s });
        }
        scored.sort(function(a, b) {
            if (b.score !== a.score)
                return b.score - a.score;
            var la = String(a.item.label || "").length;
            var lb = String(b.item.label || "").length;
            if (la !== lb)
                return la - lb;
            return String(a.item.label || "").localeCompare(String(b.item.label || ""));
        });
        root.filtered = scored.map(function(x) { return x.item; });
        root.selected = 0;
    }

    // ---------------------------------------------------------- activation

    function activateItem(item) {
        if (!item || item.disabled)
            return;
        if (item.open) {
            item.open();
            return;
        }
        if (item.run) {
            item.run();
            if (item.close === true)
                root.close();
        }
    }

    function activateCurrent() {
        if (root.selected < 0 || root.selected >= root.filtered.length)
            return;
        root.activateItem(root.filtered[root.selected]);
    }

    function move(delta) {
        if (root.filtered.length === 0)
            return;
        root.selected = Math.max(0, Math.min(root.filtered.length - 1, root.selected + delta));
        list.positionViewAtIndex(root.selected, ListView.Contain);
    }

    // ------------------------------------------------------------ VPN pages

    function vpnRun(args, cb) {
        if (vpnProc.running) {
            if (cb)
                cb(1, "", "VPN is busy; wait for the current action to finish");
            return;
        }
        vpnProc.done = cb || function() {};
        vpnProc.outText = "";
        vpnProc.errText = "";
        vpnProc.command = [root.vpnHelper].concat(args);
        vpnProc.running = true;
    }

    function vpnAction(args, msg) {
        root.setStatus(msg);
        root.vpnRun(args, function(code, out, err) {
            if (code === 0) {
                root.close();
            } else {
                root.setStatus(String(err || "VPN action failed").trim());
            }
        });
    }

    function loadVpnRoot() {
        var page = root.pushPage("VPN", [root.loadingItem("Loading VPN state…")]);
        root.vpnRun(["root"], function(code, out, err) {
            if (code !== 0) {
                root.replacePageIf(page, [root.errorItem(err), root.backItem()]);
                return;
            }
            var data;
            try {
                data = JSON.parse(out);
            } catch (e) {
                root.replacePageIf(page, [root.errorItem("Bad JSON from vpn helper"), root.backItem()]);
                return;
            }

            var items = data.map(function(d) {
                if (d.kind === "disconnect") {
                    return {
                        label: d.label, subtitle: d.subtitle || "", glyph: d.glyph || "󰅖",
                        run: function() { root.vpnAction(["disconnect"], "Disconnecting…"); },
                        close: false
                    };
                }
                if (d.kind === "wireguard") {
                    return {
                        label: d.label, subtitle: d.subtitle || "", glyph: d.glyph || "󰖂",
                        run: function() { root.vpnAction(["connect-wg", d.arg], "Connecting " + d.arg + "…"); },
                        close: false
                    };
                }
                if (d.kind === "nord_quick") {
                    return {
                        label: d.label, subtitle: d.subtitle || "", glyph: d.glyph || "󰌾",
                        run: function() { root.vpnAction(["nord-connect"], "Connecting NordVPN…"); },
                        close: false
                    };
                }
                if (d.kind === "nord_countries") {
                    return { label: d.label, subtitle: d.subtitle || "", glyph: d.glyph || "󰖟", open: function() { root.loadNordCountries(); } };
                }
                if (d.kind === "nord_groups") {
                    return { label: d.label, subtitle: d.subtitle || "", glyph: d.glyph || "󰒓", open: function() { root.loadNordGroups(); } };
                }
                return { label: d.label || "?", subtitle: d.subtitle || "", glyph: d.glyph || "•", disabled: true };
            });

            items.unshift(root.backItem());
            root.replacePageIf(page, items);
        });
    }

    function loadNordCountries() {
        var page = root.pushPage("NordVPN — Countries", [root.loadingItem("Loading countries…")]);
        root.vpnRun(["nord-countries"], function(code, out, err) {
            if (code !== 0) {
                root.replacePageIf(page, [root.errorItem(err), root.backItem()]);
                return;
            }
            var data;
            try {
                data = JSON.parse(out);
            } catch (e) {
                root.replacePageIf(page, [root.errorItem("Bad JSON from vpn helper"), root.backItem()]);
                return;
            }
            var items = data.map(function(d) {
                return {
                    label: d.label, subtitle: d.subtitle || "", glyph: d.glyph || "󰇧",
                    open: function() { root.loadNordCities(d.arg); }
                };
            });
            items.unshift(root.backItem());
            root.replacePageIf(page, items);
        });
    }

    function loadNordCities(country) {
        var title = "NordVPN — " + country.replace(/_/g, " ");
        var page = root.pushPage(title, [root.loadingItem("Loading cities…")]);
        root.vpnRun(["nord-cities", country], function(code, out, err) {
            if (code !== 0) {
                root.replacePageIf(page, [root.errorItem(err), root.backItem()]);
                return;
            }
            var data;
            try {
                data = JSON.parse(out);
            } catch (e) {
                root.replacePageIf(page, [root.errorItem("Bad JSON from vpn helper"), root.backItem()]);
                return;
            }
            var items = data.map(function(d) {
                return {
                    label: d.label, subtitle: d.subtitle || "", glyph: d.glyph || "󰅆",
                    run: function() {
                        var args = ["nord-connect", country];
                        if (d.kind === "nord_city" && d.arg)
                            args.push(d.arg);
                        root.vpnAction(args, "Connecting…");
                    },
                    close: false
                };
            });
            items.unshift(root.backItem());
            root.replacePageIf(page, items);
        });
    }

    function loadNordGroups() {
        var page = root.pushPage("NordVPN — Groups", [root.loadingItem("Loading groups…")]);
        root.vpnRun(["nord-groups"], function(code, out, err) {
            if (code !== 0) {
                root.replacePageIf(page, [root.errorItem(err), root.backItem()]);
                return;
            }
            var data;
            try {
                data = JSON.parse(out);
            } catch (e) {
                root.replacePageIf(page, [root.errorItem("Bad JSON from vpn helper"), root.backItem()]);
                return;
            }
            var items = data.map(function(d) {
                return {
                    label: d.label, subtitle: d.subtitle || "", glyph: d.glyph || "󰒓",
                    run: function() { root.vpnAction(["nord-connect", "--group", d.arg], "Connecting…"); },
                    close: false
                };
            });
            items.unshift(root.backItem());
            root.replacePageIf(page, items);
        });
    }

    // ------------------------------------------------------ 1Password pages

    function opRun(args, cb) {
        if (opProc.running) {
            if (cb)
                cb(1, "", "1Password is busy; wait for the current request to finish");
            return;
        }
        opProc.done = cb || function() {};
        opProc.outText = "";
        opProc.errText = "";
        opProc.command = [root.opHelper].concat(args);
        opProc.running = true;
    }

    function opItemGlyph(category) {
        var cat = category || "";
        if (cat === "PASSWORD" || cat === "API_CREDENTIAL")
            return "󰌆";
        if (cat === "CREDIT_CARD" || cat === "BANK_ACCOUNT")
            return "󰳏";
        if (cat === "SECURE_NOTE" || cat === "DOCUMENT")
            return "󰈙";
        if (cat === "SSH_KEY" || cat === "SERVER" || cat === "DATABASE")
            return "󰒍";
        if (cat === "IDENTITY")
            return "󰀄";
        return "󰌾";
    }

    function buildOpItems(data) {
        var items = data.map(function(d) {
            var sub = [];
            if (d.subtitle)
                sub.push(d.subtitle);
            if (d.vault)
                sub.push("[" + d.vault + "]");
            return {
                label: d.title,
                subtitle: sub.join(" "),
                glyph: root.opItemGlyph(d.category),
                open: function() { root.loadOpFields(d.id, d.title); }
            };
        });

        items.unshift(root.backItem());
        items.splice(1, 0, {
            label: "Refresh 1Password items",
            subtitle: "Re-read the item list from 1Password",
            glyph: "󰑐",
            run: function() { root.loadOpItems(true, true); },
            close: false
        });
        return items;
    }

    function opErrorItems(err) {
        return [
            root.errorItem(err),
            {
                label: "Retry",
                subtitle: "Unlock the 1Password app, then retry",
                glyph: "󰑐",
                run: function() { root.loadOpItems(true, true); },
                close: false
            },
            root.backItem()
        ];
    }

    function loadOpItems(replace, force) {
        if (!force && root.opItemsCache) {
            if (replace)
                root.replacePage(root.buildOpItems(root.opItemsCache));
            else
                root.pushPage("1Password", root.buildOpItems(root.opItemsCache));
            return;
        }

        if (root.opLoading) {
            if (!replace)
                root.pushPage("1Password", [root.loadingItem("Loading items…")]);
            return;
        }

        var page = replace ? root.currentPage() : root.pushPage("1Password", [root.loadingItem("Loading items…")]);
        if (replace)
            root.replacePage([root.loadingItem("Loading items…")]);
        root.opLoading = true;
        opAuthTimer.restart();

        root.opRun(["items"], function(code, out, err) {
            opAuthTimer.stop();
            root.opLoading = false;

            var wasAutoHidden = root.opAutoHidden;
            root.opAutoHidden = false;

            var cur = root.currentPage();
            var stillOp = cur === page || (cur && cur.title === "1Password");

            if (code !== 0) {
                if (stillOp)
                    root.replacePage(root.opErrorItems(err));
                if (wasAutoHidden)
                    root.notifyUser("1Password", "Still locked. Press Super+Space and open 1Password to retry.");
                return;
            }
            var data;
            try {
                data = JSON.parse(out);
            } catch (e) {
                if (stillOp)
                    root.replacePage([root.errorItem("Bad JSON from 1Password helper"), root.backItem()]);
                if (wasAutoHidden)
                    root.notifyUser("1Password", "Could not load items. Press Super+Space and open 1Password to retry.");
                return;
            }
            root.opItemsCache = data;
            if (stillOp)
                root.replacePage(root.buildOpItems(data));
            if (wasAutoHidden && stillOp) {
                root.visible = true;
                Qt.callLater(function() { input.forceActiveFocus(); });
            }
        });
    }

    function loadOpFields(id, title) {
        var page = root.pushPage(title, [root.loadingItem("Loading item…")]);
        root.opRun(["fields", id], function(code, out, err) {
            if (code !== 0) {
                root.replacePageIf(page, [root.errorItem(err), root.backItem()]);
                return;
            }
            var data;
            try {
                data = JSON.parse(out);
            } catch (e) {
                root.replacePageIf(page, [root.errorItem("Bad JSON from 1Password helper"), root.backItem()]);
                return;
            }
            var items = data.map(function(f) {
                var glyph = "󰆏";
                if (f.is_otp)
                    glyph = "󰔛";
                else if (f.concealed)
                    glyph = "󰌆";
                else if (f.purpose === "USERNAME" || String(f.label || "").toLowerCase().indexOf("username") >= 0)
                    glyph = "󰀄";
                else if (f.type === "URL")
                    glyph = "󰇧";
                else if (f.purpose === "NOTES")
                    glyph = "󰈙";

                return {
                    label: f.label,
                    subtitle: f.preview || "",
                    glyph: glyph,
                    run: function() { root.copyField(id, f.idx, f.label); },
                    close: false
                };
            });
            items.unshift(root.backItem());
            root.replacePageIf(page, items);
        });
    }

    function copyField(id, idx, label) {
        root.setStatus("Copying " + label + "…");
        root.opRun(["copy", id, String(idx)], function(code, out, err) {
            if (code === 0)
                root.setStatus("Copied " + label);
            else
                root.setStatus(String(err || "Copy failed").trim());
        });
    }

    // ----------------------------------------------------------- windows

    function clientsRun(cb) {
        clientsProc.done = cb || function() {};
        clientsProc.outText = "";
        clientsProc.errText = "";
        clientsProc.running = true;
    }

    function focusWindow(addr) {
        if (!addr)
            return;
        root.pendingFocusAddress = addr;
        root.close();
        focusTimer.restart();
    }

    function loadWindows() {
        var page = root.pushPage("Windows", [root.loadingItem("Loading windows…")]);
        root.clientsRun(function(code, out, err) {
            if (code !== 0) {
                root.replacePageIf(page, [root.errorItem(err), root.backItem()]);
                return;
            }
            var data;
            try {
                data = JSON.parse(out);
            } catch (e) {
                root.replacePageIf(page, [root.errorItem("Bad JSON from hyprctl"), root.backItem()]);
                return;
            }
            var items = [];
            for (var i = 0; i < data.length; ++i) {
                var w = data[i];
                if (!w.workspace || w.workspace.id === -1)
                    continue;
                items.push({
                    label: w.title || w.class || "Untitled",
                    subtitle: (w.class || "") + (w.workspace ? " · " + w.workspace.name : ""),
                    glyph: "󰖯",
                    run: (function(win) {
                        return function() { root.focusWindow(win.address); };
                    })(w),
                    close: false
                });
            }
            items.unshift(root.backItem());
            root.replacePageIf(page, items);
        });
    }

    // ------------------------------------------------------------- processes

    Process {
        id: vpnProc
        property var done: null
        property string outText: ""
        property string errText: ""
        running: false
        command: []
        stdout: StdioCollector { onStreamFinished: vpnProc.outText = this.text }
        stderr: StdioCollector { onStreamFinished: vpnProc.errText = this.text }
        onExited: function(code, exitStatus) {
            var cb = vpnProc.done;
            vpnProc.done = null;
            var out = vpnProc.outText;
            var err = vpnProc.errText;
            vpnProc.outText = "";
            vpnProc.errText = "";
            if (cb)
                cb(code, out, err);
        }
    }

    Process {
        id: opProc
        property var done: null
        property string outText: ""
        property string errText: ""
        running: false
        command: []
        stdout: StdioCollector { onStreamFinished: opProc.outText = this.text }
        stderr: StdioCollector { onStreamFinished: opProc.errText = this.text }
        onExited: function(code, exitStatus) {
            var cb = opProc.done;
            opProc.done = null;
            var out = opProc.outText;
            var err = opProc.errText;
            opProc.outText = "";
            opProc.errText = "";
            if (cb)
                cb(code, out, err);
        }
    }

    Process {
        id: clientsProc
        property var done: null
        property string outText: ""
        property string errText: ""
        running: false
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector { onStreamFinished: clientsProc.outText = this.text }
        stderr: StdioCollector { onStreamFinished: clientsProc.errText = this.text }
        onExited: function(code, exitStatus) {
            var cb = clientsProc.done;
            clientsProc.done = null;
            var out = clientsProc.outText;
            var err = clientsProc.errText;
            clientsProc.outText = "";
            clientsProc.errText = "";
            if (cb)
                cb(code, out, err);
        }
    }

    Timer {
        id: statusTimer
        interval: 2500
        repeat: false
        onTriggered: root.status = ""
    }

    Timer {
        id: opAuthTimer
        interval: 1200
        repeat: false
        onTriggered: root.maybeHideForOpAuth()
    }

    Timer {
        id: focusTimer
        interval: 120
        repeat: false
        onTriggered: {
            var addr = root.pendingFocusAddress;
            if (!addr)
                return;
            root.pendingFocusAddress = "";
            // Lua-backed Hyprland (the active config) uses hl.dsp.* syntax.
            // Fall back to the classic dispatcher for a hyprlang config.
            var lua = 'hl.dsp.focus({ window = "address:' + addr + '" })';
            var cmd = "hyprctl dispatch '" + lua + "' 2>/dev/null || hyprctl dispatch focuswindow address:" + addr + " 2>/dev/null";
            Quickshell.execDetached(["sh", "-c", cmd]);
        }
    }

    Timer {
        id: rootRefreshTimer
        interval: 300
        repeat: false
        onTriggered: root.refreshRoot()
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() { rootRefreshTimer.restart(); }
    }

    // Navigation keys are window-level shortcuts so the focused TextInput
    // cannot swallow them. Back is done with the "← Back" entry on each page.
    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.close()
    }

    Shortcut {
        sequence: "Up"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.move(-1)
    }

    Shortcut {
        sequence: "Down"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.move(1)
    }

    Shortcut {
        sequence: "Ctrl+P"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.move(-1)
    }

    Shortcut {
        sequence: "Ctrl+N"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.move(1)
    }

    Shortcut {
        sequence: "Return"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.activateCurrent()
    }

    Shortcut {
        sequence: "Enter"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.activateCurrent()
    }

    onVisibleChanged: {
        if (root.visible)
            Qt.callLater(function() { input.forceActiveFocus(); });
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            if (root.visible)
                root.close();
            else
                root.openRoot();
        }

        function openApps(): void {
            root.openRoot();
        }

        function openVpn(): void {
            root.openRoot();
            root.loadVpnRoot();
        }

        function openOp(): void {
            root.openRoot();
            root.loadOpItems(false);
        }

        function openWindows(): void {
            root.openRoot();
            root.loadWindows();
        }

        function focus(address: string): void {
            root.focusWindow(address);
        }

        function close(): void {
            root.close();
        }

        function state(): string {
            var labels = [];
            for (var i = 0; i < Math.min(root.filtered.length, 5); ++i)
                labels.push(root.filtered[i].label);
            return JSON.stringify({
                visible: root.visible,
                title: root.pageTitle,
                count: root.filtered.length,
                labels: labels,
                status: root.status,
                opLoading: root.opLoading,
                opAutoHidden: root.opAutoHidden,
                opProcRunning: opProc.running,
                opCache: root.opItemsCache ? root.opItemsCache.length : 0
            });
        }

        function search(q: string): string {
            var page = root.currentPage();
            var items = page ? page.items : root.rootItems();
            var query = q.toLowerCase();
            var scored = [];
            for (var i = 0; i < items.length; ++i) {
                var s = root.scoreItem(items[i], query);
                if (s >= 0)
                    scored.push({ label: items[i].label, score: Math.round(s) });
            }
            scored.sort(function(a, b) { return b.score - a.score; });
            return JSON.stringify(scored.slice(0, 8));
        }
    }

    // ------------------------------------------------------------------ UI

    Rectangle {
        id: dim
        anchors.fill: parent
        color: Theme.scrim

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        Rectangle {
            id: panel
            width: Math.min(760, root.width - 80)
            height: Math.min(560, root.height - 120)
            anchors.centerIn: parent
            radius: 14
            color: root.cBg
            border.width: 1
            border.color: Theme.border

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: root.pageTitle
                        color: root.cText
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeTitle
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Text {
                        text: "esc"
                        color: root.cMuted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeHint
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.border
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    radius: 8
                    color: root.cBase

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰍉"
                        color: root.cAccent
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeTitle
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 40
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Type to search…"
                        visible: input.text.length === 0
                        color: root.cMuted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeInput
                    }

                    TextInput {
                        id: input
                        anchors.left: parent.left
                        anchors.leftMargin: 40
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.cText
                        selectionColor: root.cAccent
                        selectedTextColor: root.cBg
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSizeInput
                        clip: true

                        onTextChanged: {
                            root.query = text;
                            root.applyFilter();
                        }
                    }
                }

                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 2
                    model: root.filtered
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        width: list.width
                        height: 54
                        radius: 8
                        color: index === root.selected ? root.cBase2 : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 12

                            Item {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26
                                Layout.alignment: Qt.AlignVCenter

                                Image {
                                    anchors.centerIn: parent
                                    width: 24
                                    height: 24
                                    fillMode: Image.PreserveAspectFit
                                    visible: !!modelData.iconPath
                                    source: modelData.iconPath ? modelData.iconPath : ""
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !modelData.iconPath
                                    text: modelData.glyph || "•"
                                    color: root.cAccent
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSizeIcon
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.label || ""
                                    color: root.cText
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSizeRow
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.subtitle || ""
                                    visible: !!modelData.subtitle
                                    color: root.cMuted
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSizeSub
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                root.selected = index;
                                root.activateCurrent();
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.status !== "" ? root.status : "↑↓ navigate · Enter select · Esc quit · type to filter"
                    color: root.status !== "" ? root.cAccent : root.cMuted
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSizeHint
                    elide: Text.ElideRight
                }
            }
        }
    }
}
