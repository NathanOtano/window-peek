#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn
#UseHook
InstallKeybdHook
InstallMouseHook

; Press one key/chord to switch between the current foreground window and the
; visible window directly below it on the same monitor while the input is held.
; Releasing the input always restores the original foreground window.
;
; Default hold inputs:
; - XButton2: common mouse thumb/forward button.
; - F13: useful when a mouse driver can map a button to F13.
; - Ctrl+!: physical Ctrl plus the key that produces ! on the active layout.
;
; Remove XButton2 below if you want to keep the browser-forward mouse action.
; AltGr chords are disabled by default because Windows emits AltGr as a
; layout-dependent Ctrl+Right Alt sequence, which is unreliable for hold/release.

global WINDOW_PEEK_APP_NAME := "Window Peek"
global WINDOW_PEEK_CONFIG_DIR := A_AppData "\WindowPeek"
global WINDOW_PEEK_CONFIG_FILE := WINDOW_PEEK_CONFIG_DIR "\config.ini"
global WINDOW_PEEK_STARTUP_SHORTCUT := A_Startup "\Window Peek.lnk"
global WINDOW_PEEK_DEFAULT_HOLD_KEYS := ["XButton2", "F13"]
global WINDOW_PEEK_HOLD_KEYS := WINDOW_PEEK_DEFAULT_HOLD_KEYS.Clone()
global WINDOW_PEEK_CTRL_BANG_ENABLED := true
global WINDOW_PEEK_CTRL_BANG_ID := "Ctrl+!"
global WINDOW_PEEK_CTRL_TOKENS := ["LControl", "RControl", "vk11", "Control", "Ctrl"]
global WINDOW_PEEK_CTRL_BANG_KEYS := ["vkDF", "sc035"]
global WINDOW_PEEK_ENABLE_ALTGR_CHORD := false
global WINDOW_PEEK_ALTGR_BANG_ID := "AltGr+:"
global WINDOW_PEEK_ALTGR_TOKENS := ["RAlt", "vkA5", "sc138"]
global WINDOW_PEEK_ALTGR_BANG_KEYS := ["SC034", "vkBE", "SC033", "SC035", "vkBA", "vkBF"]
global WINDOW_PEEK_BEEP_ON_EMPTY := false
global WINDOW_PEEK_ACTIVATE_TIMEOUT_MS := 120
global WINDOW_PEEK_HOLD_POLL_MS := 5
global windowPeekRegisteredHotkeys := []
global windowPeekState := Map(
    "active", false,
    "activeKey", "",
    "frontHwnd", 0,
    "peekHwnd", 0
)
global windowPeekPair := Map(
    "firstHwnd", 0,
    "secondHwnd", 0,
    "monitorIndex", 0
)

SetWinDelay(-1)
SetControlDelay(-1)
SetMouseDelay(-1)
SetKeyDelay(-1, -1)

if (HasSelfTestArg()) {
    try {
        RunSelfTests()
        ExitApp(0)
    } catch as err {
        FileAppend("Self-test failed: " err.Message "`n", A_Temp "\window-peek-self-test.log", "UTF-8")
        ExitApp(1)
    }
}

InitializeWindowPeek()
OnExit((*) => RestoreWindowPeek())
Persistent()

InitializeWindowPeek() {
    LoadWindowPeekConfig()
    RegisterWindowPeekInputs()
    ConfigureTrayMenu()
}

LoadWindowPeekConfig() {
    global WINDOW_PEEK_CONFIG_FILE, WINDOW_PEEK_DEFAULT_HOLD_KEYS
    global WINDOW_PEEK_HOLD_KEYS, WINDOW_PEEK_CTRL_BANG_ENABLED

    if (!FileExist(WINDOW_PEEK_CONFIG_FILE)) {
        WINDOW_PEEK_HOLD_KEYS := WINDOW_PEEK_DEFAULT_HOLD_KEYS.Clone()
        WINDOW_PEEK_CTRL_BANG_ENABLED := true
        return
    }

    holdKeysValue := IniRead(WINDOW_PEEK_CONFIG_FILE, "Shortcut", "HoldKeys", JoinArray(WINDOW_PEEK_DEFAULT_HOLD_KEYS, ","))
    ctrlBangValue := IniRead(WINDOW_PEEK_CONFIG_FILE, "Shortcut", "CtrlBang", "1")

    WINDOW_PEEK_HOLD_KEYS := ParseHoldKeys(holdKeysValue)
    WINDOW_PEEK_CTRL_BANG_ENABLED := ctrlBangValue != "0"
}

SaveWindowPeekConfig() {
    global WINDOW_PEEK_CONFIG_DIR, WINDOW_PEEK_CONFIG_FILE
    global WINDOW_PEEK_HOLD_KEYS, WINDOW_PEEK_CTRL_BANG_ENABLED

    DirCreate(WINDOW_PEEK_CONFIG_DIR)
    IniWrite(JoinArray(WINDOW_PEEK_HOLD_KEYS, ","), WINDOW_PEEK_CONFIG_FILE, "Shortcut", "HoldKeys")
    IniWrite(WINDOW_PEEK_CTRL_BANG_ENABLED ? "1" : "0", WINDOW_PEEK_CONFIG_FILE, "Shortcut", "CtrlBang")
    IniWrite(IsStartupEnabled() ? "1" : "0", WINDOW_PEEK_CONFIG_FILE, "Startup", "RunAtLogin")
}

ParseHoldKeys(holdKeysValue) {
    keys := []
    for entryIndex, entryValue in StrSplit(holdKeysValue, ",") {
        keyName := Trim(entryValue)
        if (keyName != "") {
            keys.Push(keyName)
        }
    }

    return keys
}

JoinArray(values, separator) {
    result := ""
    for valueIndex, value in values {
        if (valueIndex > 1) {
            result .= separator
        }
        result .= value
    }
    return result
}

RegisterWindowPeekInputs() {
    global WINDOW_PEEK_HOLD_KEYS, WINDOW_PEEK_CTRL_BANG_ENABLED
    global WINDOW_PEEK_ENABLE_ALTGR_CHORD, WINDOW_PEEK_CTRL_BANG_KEYS, WINDOW_PEEK_ALTGR_BANG_KEYS

    UnregisterWindowPeekInputs()

    for holdKeyIndex, holdKey in WINDOW_PEEK_HOLD_KEYS {
        RegisterWindowPeekHotkey(holdKey)
    }

    if (WINDOW_PEEK_CTRL_BANG_ENABLED) {
        AddLayoutKeyTokens(WINDOW_PEEK_CTRL_BANG_KEYS, "!")
        RegisterCtrlBangChord()
    }

    if (WINDOW_PEEK_ENABLE_ALTGR_CHORD) {
        AddLayoutKeyTokens(WINDOW_PEEK_ALTGR_BANG_KEYS, ":")
        RegisterAltGrBangChord()
    }
}

UnregisterWindowPeekInputs() {
    global windowPeekRegisteredHotkeys

    for hotkeyIndex, hotkeySpec in windowPeekRegisteredHotkeys {
        try {
            Hotkey(hotkeySpec, "Off")
        } catch {
        }
    }

    windowPeekRegisteredHotkeys := []
}

RegisterTrackedHotkey(hotkeySpec, callback) {
    global windowPeekRegisteredHotkeys

    try {
        Hotkey(hotkeySpec, callback, "On")
        windowPeekRegisteredHotkeys.Push(hotkeySpec)
    } catch {
    }
}

ConfigureTrayMenu() {
    global WINDOW_PEEK_APP_NAME

    try {
        A_TrayMenu.Delete()
    } catch {
    }

    activeLabel := "Raccourci actif: " GetShortcutSummary()
    A_IconTip := WINDOW_PEEK_APP_NAME " - " GetShortcutSummary()
    A_TrayMenu.Add(activeLabel, (*) => ShowShortcutSettings())
    A_TrayMenu.Disable(activeLabel)
    A_TrayMenu.Add("Changer le raccourci...", (*) => ShowShortcutSettings())
    A_TrayMenu.Add()

    startupLabel := IsStartupEnabled() ? "Desactiver au demarrage" : "Activer au demarrage"
    A_TrayMenu.Add(startupLabel, (*) => ToggleStartup())
    A_TrayMenu.Add("Suspendre Window Peek", (*) => ToggleSuspend())
    A_TrayMenu.Add("Relancer", (*) => Reload())
    A_TrayMenu.Add("Quitter", (*) => ExitApp())
    A_TrayMenu.Default := "Changer le raccourci..."
}

GetShortcutSummary() {
    global WINDOW_PEEK_HOLD_KEYS, WINDOW_PEEK_CTRL_BANG_ENABLED, WINDOW_PEEK_CTRL_BANG_ID

    labels := WINDOW_PEEK_HOLD_KEYS.Clone()
    if (WINDOW_PEEK_CTRL_BANG_ENABLED) {
        labels.Push(WINDOW_PEEK_CTRL_BANG_ID)
    }

    return labels.Length ? JoinArray(labels, " + ") : "aucun"
}

ShowShortcutSettings(*) {
    global WINDOW_PEEK_APP_NAME

    settingsGui := Gui(, WINDOW_PEEK_APP_NAME " - raccourci")
    settingsGui.MarginX := 16
    settingsGui.MarginY := 14
    settingsGui.SetFont("s9", "Segoe UI")
    settingsGui.Add("Text", "w360", "Choisissez le raccourci a maintenir pour voir la fenetre en dessous.")

    choices := GetShortcutChoices()
    shortcutChoice := settingsGui.Add("DropDownList", "w260 Choose" GetShortcutChoiceIndex(), choices)
    startupChoice := settingsGui.Add("Checkbox", (IsStartupEnabled() ? "Checked " : "") "w320", "Lancer Window Peek au demarrage")

    applyButton := settingsGui.Add("Button", "Default w90", "Appliquer")
    applyButton.OnEvent("Click", (*) => ApplyShortcutSettings(settingsGui, shortcutChoice, startupChoice))
    cancelButton := settingsGui.Add("Button", "x+8 w90", "Annuler")
    cancelButton.OnEvent("Click", (*) => settingsGui.Destroy())

    settingsGui.Show()
}

GetShortcutChoices() {
    return [
        "XButton2",
        "F13",
        "Ctrl+!",
        "XButton2 + F13",
        "F13 + Ctrl+!",
        "XButton2 + F13 + Ctrl+!"
    ]
}

GetShortcutChoiceIndex() {
    summary := GetShortcutSummary()

    switch summary {
        case "XButton2":
            return 1
        case "F13":
            return 2
        case "Ctrl+!":
            return 3
        case "XButton2 + F13":
            return 4
        case "F13 + Ctrl+!":
            return 5
        case "XButton2 + F13 + Ctrl+!":
            return 6
        default:
            return 6
    }
}

ApplyShortcutSettings(settingsGui, shortcutChoice, startupChoice) {
    global WINDOW_PEEK_APP_NAME

    shortcut := BuildShortcutConfigFromChoice(shortcutChoice.Text)
    SetWindowPeekShortcuts(shortcut["holdKeys"], shortcut["ctrlBang"])
    SetStartupEnabled(startupChoice.Value = 1)
    SaveWindowPeekConfig()
    ConfigureTrayMenu()
    settingsGui.Destroy()
    TrayTip(WINDOW_PEEK_APP_NAME, "Raccourci actif: " GetShortcutSummary(), 2)
}

BuildShortcutConfigFromChoice(choiceText) {
    switch choiceText {
        case "XButton2":
            return Map("holdKeys", ["XButton2"], "ctrlBang", false)
        case "F13":
            return Map("holdKeys", ["F13"], "ctrlBang", false)
        case "Ctrl+!":
            return Map("holdKeys", [], "ctrlBang", true)
        case "XButton2 + F13":
            return Map("holdKeys", ["XButton2", "F13"], "ctrlBang", false)
        case "F13 + Ctrl+!":
            return Map("holdKeys", ["F13"], "ctrlBang", true)
        default:
            return Map("holdKeys", ["XButton2", "F13"], "ctrlBang", true)
    }
}

SetWindowPeekShortcuts(holdKeys, ctrlBangEnabled) {
    global WINDOW_PEEK_HOLD_KEYS, WINDOW_PEEK_CTRL_BANG_ENABLED

    WINDOW_PEEK_HOLD_KEYS := holdKeys
    WINDOW_PEEK_CTRL_BANG_ENABLED := ctrlBangEnabled
    RegisterWindowPeekInputs()
}

ToggleStartup(*) {
    SetStartupEnabled(!IsStartupEnabled())
    SaveWindowPeekConfig()
    ConfigureTrayMenu()
}

IsStartupEnabled() {
    global WINDOW_PEEK_STARTUP_SHORTCUT

    return FileExist(WINDOW_PEEK_STARTUP_SHORTCUT)
}

SetStartupEnabled(enabled) {
    global WINDOW_PEEK_STARTUP_SHORTCUT, WINDOW_PEEK_APP_NAME

    if (enabled) {
        target := A_IsCompiled ? A_ScriptFullPath : A_AhkPath
        args := A_IsCompiled ? "" : '"' A_ScriptFullPath '"'
        FileCreateShortcut(target, WINDOW_PEEK_STARTUP_SHORTCUT, A_ScriptDir, args, WINDOW_PEEK_APP_NAME)
        return
    }

    if (FileExist(WINDOW_PEEK_STARTUP_SHORTCUT)) {
        FileDelete(WINDOW_PEEK_STARTUP_SHORTCUT)
    }
}

ToggleSuspend(*) {
    Suspend(-1)
}

RegisterWindowPeekHotkey(holdKey) {
    RegisterTrackedHotkey("*" holdKey, (*) => HandleWindowPeekGesture(holdKey))
    RegisterTrackedHotkey("*" holdKey " Up", (*) => FinishWindowPeekGestureForKey(holdKey))
}

RegisterCtrlBangChord() {
    global WINDOW_PEEK_CTRL_TOKENS, WINDOW_PEEK_CTRL_BANG_KEYS

    for ctrlIndex, ctrlToken in WINDOW_PEEK_CTRL_TOKENS {
        TryRegisterCtrlBangToken(ctrlToken)
    }

    for keyIndex, keyToken in WINDOW_PEEK_CTRL_BANG_KEYS {
        TryRegisterCtrlBangToken(keyToken)
    }
}

TryRegisterCtrlBangToken(keyToken) {
    RegisterTrackedHotkey("~*" keyToken, (*) => MaybeBeginCtrlBang())
    RegisterTrackedHotkey("~*" keyToken " Up", (*) => MaybeEndCtrlBang())
}

RegisterAltGrBangChord() {
    global WINDOW_PEEK_ALTGR_TOKENS, WINDOW_PEEK_ALTGR_BANG_KEYS

    for altIndex, altToken in WINDOW_PEEK_ALTGR_TOKENS {
        TryRegisterAltGrToken(altToken)
    }

    for keyIndex, keyToken in WINDOW_PEEK_ALTGR_BANG_KEYS {
        TryRegisterAltGrBangKey(keyToken)
    }
}

TryRegisterAltGrToken(altToken) {
    RegisterTrackedHotkey("~*" altToken, (*) => MaybeBeginAltGrBang())
    RegisterTrackedHotkey("~*" altToken " Up", (*) => MaybeEndAltGrBang())
}

TryRegisterAltGrBangKey(keyToken) {
    RegisterTrackedHotkey("~*" keyToken, (*) => MaybeBeginAltGrBang())
    RegisterTrackedHotkey("~*" keyToken " Up", (*) => MaybeEndAltGrBang())
}

MaybeBeginCtrlBang() {
    global WINDOW_PEEK_CTRL_BANG_ID, WINDOW_PEEK_CTRL_BANG_ENABLED

    if (WINDOW_PEEK_CTRL_BANG_ENABLED && IsCtrlBangHeld()) {
        HandleWindowPeekGesture(WINDOW_PEEK_CTRL_BANG_ID)
    }
}

MaybeEndCtrlBang() {
    global windowPeekState, WINDOW_PEEK_CTRL_BANG_ID

    if (windowPeekState["active"] && windowPeekState["activeKey"] = WINDOW_PEEK_CTRL_BANG_ID) {
        FinishWindowPeekGesture()
    }
}

IsCtrlBangHeld() {
    global WINDOW_PEEK_CTRL_TOKENS, WINDOW_PEEK_CTRL_BANG_KEYS, WINDOW_PEEK_CTRL_BANG_ENABLED

    if (!WINDOW_PEEK_CTRL_BANG_ENABLED) {
        return false
    }

    if (!IsAnyKeyPhysicallyHeld(WINDOW_PEEK_CTRL_TOKENS)) {
        return false
    }

    return IsAnyKeyPhysicallyHeld(WINDOW_PEEK_CTRL_BANG_KEYS)
}

MaybeBeginAltGrBang() {
    global WINDOW_PEEK_ALTGR_BANG_ID

    if (IsAltGrBangHeld()) {
        HandleWindowPeekGesture(WINDOW_PEEK_ALTGR_BANG_ID)
    }
}

MaybeEndAltGrBang() {
    global windowPeekState, WINDOW_PEEK_ALTGR_BANG_ID

    if (windowPeekState["active"] && windowPeekState["activeKey"] = WINDOW_PEEK_ALTGR_BANG_ID) {
        FinishWindowPeekGesture()
    }
}

IsAltGrBangHeld() {
    global WINDOW_PEEK_ALTGR_TOKENS, WINDOW_PEEK_ALTGR_BANG_KEYS

    if (!IsAnyKeyPhysicallyHeld(WINDOW_PEEK_ALTGR_TOKENS)) {
        return false
    }

    return IsAnyKeyPhysicallyHeld(WINDOW_PEEK_ALTGR_BANG_KEYS)
}

AddLayoutKeyTokens(keyTokens, keyName) {
    vkValue := GetKeyVK(keyName)
    if (vkValue) {
        AddUniqueToken(keyTokens, Format("vk{:02X}", vkValue))
    }

    scValue := GetKeySC(keyName)
    if (scValue) {
        AddUniqueToken(keyTokens, Format("sc{:03X}", scValue))
    }
}

AddUniqueToken(keyTokens, keyToken) {
    for keyIndex, existingToken in keyTokens {
        if (StrCompare(existingToken, keyToken, "Off") = 0) {
            return
        }
    }

    keyTokens.Push(keyToken)
}

IsAnyKeyPhysicallyHeld(keyTokens) {
    for keyIndex, keyToken in keyTokens {
        try {
            if (GetKeyState(keyToken, "P")) {
                return true
            }
        } catch {
        }
    }

    return false
}

HandleWindowPeekGesture(gestureId) {
    global windowPeekState

    if (windowPeekState["active"]) {
        if (IsWindowPeekGestureHeld(windowPeekState["activeKey"])) {
            return
        }

        ResetWindowPeekGestureState()
    }

    frontHwnd := GetRootWindow(WinGetID("A"))
    if (!frontHwnd) {
        EmptyPeekFeedback()
        return
    }

    targetHwnd := ResolveWindowPeekTarget(frontHwnd)
    if (!targetHwnd) {
        EmptyPeekFeedback()
        return
    }

    BeginWindowPeekToTarget(gestureId, frontHwnd, targetHwnd)
}

IsWindowPeekGestureHeld(gestureId) {
    global WINDOW_PEEK_CTRL_BANG_ID, WINDOW_PEEK_ALTGR_BANG_ID

    if (gestureId = WINDOW_PEEK_CTRL_BANG_ID) {
        return IsCtrlBangHeld()
    }

    if (gestureId = WINDOW_PEEK_ALTGR_BANG_ID) {
        return IsAltGrBangHeld()
    }

    try {
        return GetKeyState(gestureId, "P")
    } catch {
        return false
    }
}

BeginWindowPeekToTarget(holdKey, frontHwnd, peekHwnd) {
    global windowPeekState

    windowPeekState["active"] := true
    windowPeekState["activeKey"] := holdKey
    windowPeekState["frontHwnd"] := frontHwnd
    windowPeekState["peekHwnd"] := peekHwnd

    RememberWindowPeekPair(frontHwnd, peekHwnd)
    StartHoldWatchdog()
    ActivateWindowFast(peekHwnd)
}

FinishWindowPeekGesture() {
    global windowPeekState

    if (!windowPeekState["active"]) {
        return
    }

    RestoreWindowPeek()
}

FinishWindowPeekGestureForKey(gestureId) {
    global windowPeekState

    if (windowPeekState["active"] && windowPeekState["activeKey"] = gestureId) {
        FinishWindowPeekGesture()
    }
}

ResetWindowPeekGestureState() {
    global windowPeekState

    windowPeekState["active"] := false
    windowPeekState["activeKey"] := ""
    windowPeekState["frontHwnd"] := 0
    windowPeekState["peekHwnd"] := 0
}

RestoreWindowPeek() {
    global windowPeekState

    StopHoldWatchdog()

    frontHwnd := windowPeekState["frontHwnd"]
    if (frontHwnd && DllCall("User32.dll\IsWindow", "ptr", frontHwnd, "int")) {
        ActivateWindowFast(frontHwnd)
    }

    ResetWindowPeekGestureState()
}

ResolveWindowPeekTarget(frontHwnd) {
    monitorIndex := GetWindowMonitorIndex(frontHwnd)
    if (!monitorIndex) {
        return 0
    }

    pairedHwnd := ResolvePairedWindow(frontHwnd, monitorIndex)
    if (pairedHwnd) {
        return pairedHwnd
    }

    targetHwnd := FindVisibleWindowBelow(frontHwnd, monitorIndex)
    if (targetHwnd) {
        RememberWindowPeekPair(frontHwnd, targetHwnd, monitorIndex)
    }

    return targetHwnd
}

ResolvePairedWindow(frontHwnd, monitorIndex) {
    global windowPeekPair

    if (windowPeekPair["monitorIndex"] != monitorIndex) {
        return 0
    }

    firstHwnd := windowPeekPair["firstHwnd"]
    secondHwnd := windowPeekPair["secondHwnd"]

    if (frontHwnd = firstHwnd) {
        candidateHwnd := secondHwnd
    } else if (frontHwnd = secondHwnd) {
        candidateHwnd := firstHwnd
    } else {
        return 0
    }

    if (candidateHwnd && IsWindowPeekCandidate(candidateHwnd) && GetWindowMonitorIndex(candidateHwnd) = monitorIndex) {
        return candidateHwnd
    }

    ClearWindowPeekPair()
    return 0
}

RememberWindowPeekPair(firstHwnd, secondHwnd, monitorIndex := 0) {
    global windowPeekPair

    if (!monitorIndex) {
        monitorIndex := GetWindowMonitorIndex(firstHwnd)
    }

    windowPeekPair["firstHwnd"] := firstHwnd
    windowPeekPair["secondHwnd"] := secondHwnd
    windowPeekPair["monitorIndex"] := monitorIndex
}

ClearWindowPeekPair() {
    global windowPeekPair

    windowPeekPair["firstHwnd"] := 0
    windowPeekPair["secondHwnd"] := 0
    windowPeekPair["monitorIndex"] := 0
}

StartHoldWatchdog() {
    global WINDOW_PEEK_HOLD_POLL_MS

    SetTimer(MonitorWindowPeekHold, WINDOW_PEEK_HOLD_POLL_MS)
}

StopHoldWatchdog() {
    SetTimer(MonitorWindowPeekHold, 0)
}

MonitorWindowPeekHold() {
    global windowPeekState

    if (!windowPeekState["active"]) {
        StopHoldWatchdog()
        return
    }

    activeKey := windowPeekState["activeKey"]
    if (activeKey = "") {
        return
    }

    if (!ShouldPollWindowPeekRelease(activeKey)) {
        return
    }

    try {
        isHeld := GetKeyState(activeKey, "P")
    } catch {
        isHeld := false
    }

    if (!isHeld) {
        FinishWindowPeekGesture()
    }
}

ShouldPollWindowPeekRelease(gestureId) {
    global WINDOW_PEEK_CTRL_BANG_ID, WINDOW_PEEK_ALTGR_BANG_ID

    return gestureId != WINDOW_PEEK_CTRL_BANG_ID && gestureId != WINDOW_PEEK_ALTGR_BANG_ID
}

FindVisibleWindowBelow(frontHwnd, monitorIndex) {
    hwnd := DllCall("User32.dll\GetWindow", "ptr", frontHwnd, "uint", 2, "ptr")
    while (hwnd) {
        rootHwnd := GetRootWindow(hwnd)
        if (rootHwnd && rootHwnd != frontHwnd && IsWindowPeekCandidate(rootHwnd) && GetWindowMonitorIndex(rootHwnd) = monitorIndex) {
            return rootHwnd
        }

        hwnd := DllCall("User32.dll\GetWindow", "ptr", hwnd, "uint", 2, "ptr")
    }

    return 0
}

GetWindowMonitorIndex(hwnd) {
    rect := GetWindowRect(hwnd)
    if (!IsObject(rect)) {
        return 0
    }

    bestIndex := 0
    bestArea := 0
    monitorCount := MonitorGetCount()

    Loop monitorCount {
        MonitorGet(A_Index, &left, &top, &right, &bottom)
        monitorRect := Map("left", left, "top", top, "right", right, "bottom", bottom)
        area := GetIntersectionArea(rect, monitorRect)
        if (area > bestArea) {
            bestArea := area
            bestIndex := A_Index
        }
    }

    return bestIndex
}

GetWindowRect(hwnd) {
    try {
        WinGetPos(&x, &y, &width, &height, "ahk_id " hwnd)
        if (width <= 0 || height <= 0) {
            return 0
        }

        return Map("left", x, "top", y, "right", x + width, "bottom", y + height)
    } catch {
        return 0
    }
}

GetIntersectionArea(firstRect, secondRect) {
    left := Max(firstRect["left"], secondRect["left"])
    top := Max(firstRect["top"], secondRect["top"])
    right := Min(firstRect["right"], secondRect["right"])
    bottom := Min(firstRect["bottom"], secondRect["bottom"])

    if (right <= left || bottom <= top) {
        return 0
    }

    return (right - left) * (bottom - top)
}

IsWindowPeekCandidate(hwnd) {
    try {
        if (!DllCall("User32.dll\IsWindow", "ptr", hwnd, "int")) {
            return false
        }

        if (!DllCall("User32.dll\IsWindowVisible", "ptr", hwnd, "int")) {
            return false
        }

        if (WinGetMinMax("ahk_id " hwnd) = -1) {
            return false
        }

        if (IsWindowCloaked(hwnd)) {
            return false
        }

        className := WinGetClass("ahk_id " hwnd)
        if (IsExcludedWindowClass(className)) {
            return false
        }

        exStyle := WinGetExStyle("ahk_id " hwnd)
        if (exStyle & 0x80) {
            return false
        }

        style := WinGetStyle("ahk_id " hwnd)
        if (style & 0x08000000) {
            return false
        }

        title := WinGetTitle("ahk_id " hwnd)
        return title != ""
    } catch {
        return false
    }
}

ActivateWindowFast(hwnd) {
    global WINDOW_PEEK_ACTIVATE_TIMEOUT_MS

    if (!hwnd) {
        return false
    }

    winTitle := "ahk_id " hwnd
    timeoutSeconds := WINDOW_PEEK_ACTIVATE_TIMEOUT_MS / 1000

    try {
        WinActivate(winTitle)
        if (WinWaitActive(winTitle, , timeoutSeconds)) {
            return true
        }
    } catch {
    }

    DllCall("User32.dll\ShowWindow", "ptr", hwnd, "int", 5)
    DllCall("User32.dll\BringWindowToTop", "ptr", hwnd)
    DllCall("User32.dll\SetForegroundWindow", "ptr", hwnd)
    return WinWaitActive(winTitle, , timeoutSeconds)
}

GetRootWindow(hwnd) {
    if (!hwnd) {
        return 0
    }

    rootHwnd := DllCall("User32.dll\GetAncestor", "ptr", hwnd, "uint", 2, "ptr")
    return rootHwnd ? rootHwnd : hwnd
}

IsWindowCloaked(hwnd) {
    cloaked := Buffer(4, 0)
    result := DllCall("Dwmapi.dll\DwmGetWindowAttribute", "ptr", hwnd, "uint", 14, "ptr", cloaked, "uint", 4, "int")
    return result = 0 && NumGet(cloaked, 0, "UInt") != 0
}

IsExcludedWindowClass(className) {
    static excludedClasses := Map(
        "Progman", true,
        "WorkerW", true,
        "Shell_TrayWnd", true,
        "Shell_SecondaryTrayWnd", true,
        "DV2ControlHost", true,
        "MsgrIMEWindowClass", true,
        "SysShadow", true,
        "tooltips_class32", true
    )

    return excludedClasses.Has(className)
}

EmptyPeekFeedback() {
    global WINDOW_PEEK_BEEP_ON_EMPTY

    if (WINDOW_PEEK_BEEP_ON_EMPTY) {
        SoundBeep(650, 70)
    }
}

HasSelfTestArg() {
    for argIndex, arg in A_Args {
        if (arg = "--self-test") {
            return true
        }
    }

    return InStr(DllCall("GetCommandLine", "str"), "--self-test")
}

RunSelfTests() {
    if (WINDOW_PEEK_HOLD_KEYS.Length = 0 && !WINDOW_PEEK_CTRL_BANG_ENABLED) {
        throw Error("At least one hold shortcut must be registered.")
    }

    testKeys := ParseHoldKeys("XButton2,F13")
    if (testKeys.Length != 2 || testKeys[1] != "XButton2" || testKeys[2] != "F13") {
        throw Error("Expected hold key parser to preserve configured keys.")
    }

    shortcut := BuildShortcutConfigFromChoice("F13 + Ctrl+!")
    if (shortcut["holdKeys"].Length != 1 || shortcut["holdKeys"][1] != "F13" || !shortcut["ctrlBang"]) {
        throw Error("Expected shortcut UI choice to map to F13 plus Ctrl+!.")
    }

    if (!IsExcludedWindowClass("Shell_TrayWnd")) {
        throw Error("Expected Shell_TrayWnd to be excluded.")
    }

    if (IsExcludedWindowClass("Notepad")) {
        throw Error("Expected Notepad to be allowed by class filter.")
    }

    RegisterWindowPeekInputs()
    if (windowPeekRegisteredHotkeys.Length = 0) {
        throw Error("Expected at least one hotkey to be registered.")
    }
    UnregisterWindowPeekInputs()

    ConfigureTrayMenu()
}
