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

global WINDOW_PEEK_HOLD_KEYS := ["XButton2", "F13"]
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

for holdKeyIndex, holdKey in WINDOW_PEEK_HOLD_KEYS {
    RegisterWindowPeekHotkey(holdKey)
}

AddLayoutKeyTokens(WINDOW_PEEK_CTRL_BANG_KEYS, "!")
RegisterCtrlBangChord()

if (WINDOW_PEEK_ENABLE_ALTGR_CHORD) {
    AddLayoutKeyTokens(WINDOW_PEEK_ALTGR_BANG_KEYS, ":")
    RegisterAltGrBangChord()
}

OnExit((*) => RestoreWindowPeek())
Persistent()

RegisterWindowPeekHotkey(holdKey) {
    Hotkey("*" holdKey, (*) => HandleWindowPeekGesture(holdKey), "On")
    Hotkey("*" holdKey " Up", (*) => FinishWindowPeekGestureForKey(holdKey), "On")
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
    try {
        Hotkey("~*" keyToken, (*) => MaybeBeginCtrlBang(), "On")
        Hotkey("~*" keyToken " Up", (*) => MaybeEndCtrlBang(), "On")
    } catch {
    }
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
    try {
        Hotkey("~*" altToken, (*) => MaybeBeginAltGrBang(), "On")
        Hotkey("~*" altToken " Up", (*) => MaybeEndAltGrBang(), "On")
    } catch {
    }
}

TryRegisterAltGrBangKey(keyToken) {
    try {
        Hotkey("~*" keyToken, (*) => MaybeBeginAltGrBang(), "On")
        Hotkey("~*" keyToken " Up", (*) => MaybeEndAltGrBang(), "On")
    } catch {
    }
}

MaybeBeginCtrlBang() {
    global WINDOW_PEEK_CTRL_BANG_ID

    if (IsCtrlBangHeld()) {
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
    global WINDOW_PEEK_CTRL_TOKENS, WINDOW_PEEK_CTRL_BANG_KEYS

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
    if (WINDOW_PEEK_HOLD_KEYS.Length = 0) {
        throw Error("At least one hold key must be registered.")
    }

    if (!IsExcludedWindowClass("Shell_TrayWnd")) {
        throw Error("Expected Shell_TrayWnd to be excluded.")
    }

    if (IsExcludedWindowClass("Notepad")) {
        throw Error("Expected Notepad to be allowed by class filter.")
    }
}
