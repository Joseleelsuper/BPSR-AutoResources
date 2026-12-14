#Requires AutoHotkey v2.0
#SingleInstance Force

; ==============================================
;  AutoResources
; ----------------------------------------------
;   @name: AutoResources.ahk
;   @description: Automatiza el farmeo de materiales Life Skill.
;   @author: Joseleelsuper
;   @bpsr_guild: HusaresAlados [1818]
;   @use
;       - Pulsa F8 para activar/desactivar la automatización de recursos Focused.
;       - Pulsa F9 para activar/desactivar la automatización.
;       - Pulsa F10 para detener el script completamente.
;       - El script detecta el modo de cada botón y cambia de línea al agotarse.
; ==============================================

CoordMode("Pixel", "Screen")
CoordMode("Mouse", "Screen")

; ----------------------------
;  Configuración y Estado
; ----------------------------
global Config := {}
global State := {}

; El HUD se mide en píxeles físicos del área cliente.
DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")

Init() {
    global Config, State
    Config.TimerInterval := 200
    Config.Timings := { cooldown: 5000, empty: 1800, retry: 10000 }
    Config.GameWindowExecutables := ["BPSR_STEAM.exe", "BPSR_EPIC.exe", "BPSR.exe", "BPSR"]
    Config.LoggingEnabled := true
    Config.LogPath := A_ScriptDir . "\AutoResources.log"

    State.mode := ""
    State.revision := 0
    State.nextCheck := 0
    State.emptySince := 0
    State.altDown := false
    State.mouse := false
    State.window := false
}

Init()
OnExit(OnExitHandler)

F9::ToggleTarget("Normal")
F8::ToggleTarget("Focused")
F10::ExitApp()

ToggleTarget(mode) {
    global State, Config
    State.revision++
    State.mode := State.mode = mode ? "" : mode
    State.emptySince := 0
    SetTimer(CheckPixelsLogic, State.mode ? Config.TimerInterval : 0)
    SafeReleaseAll()
    Log("INFO", "Modo " (State.mode ? State.mode : "OFF"))
}

DetectGameWindow() {
    global State, Config
    hwnd := WinActive("A")
    if !hwnd || WinGetMinMax(hwnd) = -1
        return false
    for exe in Config.GameWindowExecutables {
        if WinActive("ahk_exe " exe) = hwnd {
            WinGetClientPos(&x, &y, &w, &h, hwnd)
            if w < 1 || h < 1
                return false
            old := State.window
            if !old || old.hwnd != hwnd || old.x != x || old.y != y || old.w != w || old.h != h {
                State.emptySince := 0
                State.window := { hwnd: hwnd, x: x, y: y, w: w, h: h, s: Min(w / 1920, h / 1080) }
                Log("INFO", "Ventana " w "x" h " en (" x "," y ")")
            }
            return State.window
        }
    }
    return false
}

StillActive(game, revision) {
    global State
    return State.mode != "" && revision = State.revision && WinActive(game.hwnd) && DetectGameWindow() = game
}

GamePoint(game, x, y) {
    point := (x & 0xFFFFFFFF) | (y << 32)
    return DllCall("WindowFromPoint", "int64", point, "ptr") = game.hwnd
}

FindResource(game, mode, &visible := 0) {
    visible := 0
    ox := game.x + game.w / 2
    oy := game.y + game.h / 2
    s := game.s
    ; La tecla [F] acompaña a la fila seleccionada, que puede no ser la primera.
    top := Round(oy + 9 * s)
    bottom := Round(oy + 200 * s)
    if !PixelSearch(&px, &py, Round(ox + 415 * s), top, Round(ox + 437 * s), bottom, 0xFFFFFF, 85)
        return false
    ; El desplazamiento de la lista también mueve las filas en vertical.
    ; Localizar el inicio del texto de cada botón antes de comprobar su icono.
    left := Round(ox + 496 * s)
    right := Round(ox + 565 * s)
    while top < bottom && PixelSearch(&px, &ty, left, top, right, bottom, 0xFFFFFF, 90) {
        y := ty + Round(6 * s)
        top := ty + Max(1, Round(3 * s))
        ; Descartar el borde iluminado de la fila seleccionada.
        if !PixelSearch(&px, &py, left, ty, right, ty, 0x000000, 95)
            || !PixelSearch(&px, &py, left, y, right, y + 1, 0xFFFFFF, 90)
            continue
        top := ty + Round(34 * s)
        if !PixelSearch(&px, &py, Round(ox + 456 * s), y - Round(13 * s),
            Round(ox + 475 * s), y + Round(8 * s), 0xFFFFFF, 45)
            continue
        visible++
        ; El rombo adicional de Focused puede aparecer en varias filas.
        focused := PixelSearch(&px, &py, Round(ox + 478 * s), y + Round(3 * s),
            Round(ox + 486 * s), y + Round(13 * s), 0xFFFFFF, 95)
        if (mode = "Focused") = focused
            return { x: Round(ox + 469 * s), y: y }
    }
    return false
}

HudVisible(game) {
    ; El porcentaje de carga también puede ser blanco. Exigir el HUD en ambas esquinas.
    x := game.x + game.w
    y := game.y + game.h
    s := game.s
    return PixelSearch(&px, &py, x - Round(108 * s), y - Round(65 * s),
        x - Round(60 * s), y - Round(36 * s), 0xFFFFFF, 35)
        && PixelSearch(&px, &py, game.x + Round(72 * s), y - Round(72 * s),
            game.x + Round(110 * s), y - Round(45 * s), 0xFFFFFF, 35)
}

CheckPixelsLogic() {
    global State, Config
    if !State.mode || A_TickCount < State.nextCheck
        return
    revision := State.revision
    try {
        game := DetectGameWindow()
        if !game || !HudVisible(game) || PanelVisible(game) {
            State.emptySince := 0
            return
        }
        target := FindResource(game, State.mode, &visible)
        if target {
            State.emptySince := 0
            Gather(game, revision, target)
        } else if !State.emptySince {
            State.emptySince := A_TickCount
        } else if A_TickCount - State.emptySince >= Config.Timings.empty {
            State.emptySince := 0
            if StillActive(game, revision)
                ChangeLine(game, revision)
        } else if visible >= 3 && StillActive(game, revision) {
            ; Si las tres filas son del otro modo puede haber más opciones fuera de la vista.
            MouseGetPos(&mx, &my)
            if GamePoint(game, mx, my) {
                Click(State.mode = "Normal" ? "WheelDown" : "WheelUp")
                Sleep(300)
            }
        }
    } catch as err {
        State.emptySince := 0
        State.nextCheck := A_TickCount + Config.Timings.retry
        Log("WARN", err.Message " (" err.Line ")")
    } finally {
        SafeReleaseAll()
    }
}

Gather(game, revision, target) {
    global State, Config
    if !StillActive(game, revision)
        return
    SaveMousePosition()
    State.altDown := true
    Send("{Alt down}")
    Sleep(90)
    ; La lista puede reordenarse al recoger o reaparecer otro recurso.
    if !StillActive(game, revision)
        return
    check := FindResource(game, State.mode)
    if !check || target.y != check.y || !StillActive(game, revision) || !GamePoint(game, target.x, target.y)
        return
    Click(target.x, target.y)
    State.nextCheck := A_TickCount + Config.Timings.cooldown
    Log("INFO", "Alt+Click " State.mode " (" target.x "," target.y ")")
    Sleep(75)
}

SaveMousePosition() {
    global State
    MouseGetPos(&x, &y)
    State.mouse := { x: x, y: y }
}

SafeReleaseAll() {
    global State
    if State.altDown {
        Send("{Alt up}")
        State.altDown := false
    }
    if State.mouse && State.window && WinActive(State.window.hwnd)
        MouseMove(State.mouse.x, State.mouse.y, 0)
    State.mouse := false
}

; El panel de líneas está anclado al borde derecho.
PanelVisible(game) {
    right := game.x + game.w
    y := game.y + game.h - Round(132 * game.s)
    for dx, color in Map(555, 0x1DC428, 414, 0xFFBA00, 273, 0xFF4B13) {
        x := right - Round(dx * game.s)
        if !PixelSearch(&px, &py, x - 3, y - 3, x + 3, y + 3, color, 35)
            return false
    }
    return true
}

; Lee los números de la cabecera y de las filas a partir de una sola captura.
; Evita depender del desplazamiento de la lista o de que las líneas sean consecutivas.
class LinePanel {
    __New(game) {
        this.w := Round(612 * game.s)
        this.h := game.h
        this.s := game.s
        this.data := Buffer(4 * this.w * this.h)
        screen := DllCall("GetDC", "ptr", 0, "ptr")
        dc := DllCall("CreateCompatibleDC", "ptr", screen, "ptr")
        bmp := DllCall("CreateCompatibleBitmap", "ptr", screen, "int", this.w, "int", this.h, "ptr")
        old := DllCall("SelectObject", "ptr", dc, "ptr", bmp, "ptr")
        try {
            ok := DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", this.w, "int", this.h,
                "ptr", screen, "int", game.x + game.w - this.w, "int", game.y, "uint", 0xCC0020)
            DllCall("SelectObject", "ptr", dc, "ptr", old)
            info := Buffer(40, 0)
            NumPut("uint", 40, "int", this.w, "int", -this.h, "ushort", 1, "ushort", 32, info)
            if !ok || !DllCall("GetDIBits", "ptr", dc, "ptr", bmp, "uint", 0, "uint", this.h,
                "ptr", this.data, "ptr", info, "uint", 0)
                throw Error("No se pudo leer el panel")
        } finally {
            DllCall("DeleteObject", "ptr", bmp)
            DllCall("DeleteDC", "ptr", dc)
            DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
        }
    }

    Pixel(x, y) {
        return NumGet(this.data, 4 * (Round(y) * this.w + this.w + Round((x - 611.5) * this.s - 0.5)), "uint") & 0xFFFFFF
    }

    ; Intensidad de los trazos de cada cifra en una cuadrícula de 5 x 7.
    Number(y, header := false) {
        static digits := [
            "17881460556403874028740385605618682", "16820149200192001920019200192036963",
            "58871310830007400291007500760069765", "58881200840028205960001742006577692",
            "00581028910749147191865954459400191", "28884281103742026593000561005667682",
            "05885381015522068685550284603817684", "78887111730037000730019100280003800",
            "18782460553816407881551768303848584", "28871730648204657487044560007457770"]
        x := header ? 239.8 : 162
        ratio := header ? 0.875 : 1
        value := 0
        loop 4 {
            sample := []
            loop 7 {
                top := (A_Index - 4) * 3
                loop 5 {
                    left := x + (A_Index - 3) * 3 * ratio
                    light := 0
                    loop 9 {
                        color := this.Pixel(left + (Mod(A_Index - 1, 3) - 1) * ratio,
                            y + (top + (A_Index - 1) // 3 - 1) * this.s * ratio)
                        light += Min(color >> 16, (color >> 8) & 255, color & 255)
                    }
                    sample.Push(Max(0, (light / 9 - (header ? 0 : 54)) / (header ? 28 : 22)))
                }
            }
            if Max(sample*) < 3
                return value
            best := 10000
            for index, pattern in digits {
                errorSum := 0
                for pos, light in sample
                    errorSum += (light - Integer(SubStr(pattern, pos, 1))) ** 2
                if errorSum < best {
                    best := errorSum
                    digit := index - 1
                }
            }
            if best > 280
                return 0
            value := value * 10 + digit
            x += 17.25 * ratio
        }
        return value
    }

    Available() {
        rows := Map()
        y := Round(206 * this.s)
        bottom := this.h - Round(158 * this.s)
        while y < bottom {
            start := y
            while y < bottom {
                c := this.Pixel(64, y)
                r := c >> 16, g := (c >> 8) & 255, b := c & 255
                if !((g > 140 && r < 100 && b < 105) || (r > 200 && g > 135 && b < 80))
                    break
                y++
            }
            mid := (start + y - 1) / 2
            if y - start >= 5 * this.s && mid > 220 * this.s && mid < bottom - 14 * this.s {
                number := this.Number(mid)
                if number
                    rows[number] := Round(mid)
            }
            y++
        }
        return rows
    }
}

ChooseLine(available, current) {
    choices := []
    for number in available {
        if number != current
            choices.Push(number)
    }
    return choices.Length ? choices[Random(1, choices.Length)] : 0
}

InLineMenu(game, revision) {
    return StillActive(game, revision) && PanelVisible(game)
}

ScrollLines(game, revision, direction) {
    ; Mantener solapamiento entre páginas y esperar a que cese la inercia.
    loop 5 {
        if !InLineMenu(game, revision)
            return false
        MouseGetPos(&mx, &my)
        if !GamePoint(game, mx, my)
            return false
        Click(direction)
        Sleep(85)
    }
    Sleep(620)
    return InLineMenu(game, revision)
}

SelectLine(game, revision) {
    global State, Config
    right := game.x + game.w
    s := game.s
    MouseMove(right - Round(310 * s), game.y + game.h // 2, 0)
    Sleep(150)
    if !InLineMenu(game, revision)
        return false
    panel := LinePanel(game)
    current := panel.Number(111 * s, true)
    if !current
        return false

    ; Un número solo participa una vez aunque se vea en varias páginas.
    available := Map()
    pages := 0
    barX := right - Round(15 * s)
    barY := game.y + game.h - Round(165 * s)
    loop {
        rows := panel.Available()
        for number in rows
            available[number] := true
        if PixelSearch(&px, &py, barX - 2, barY - 1, barX + 2, barY + 1, 0xD4D4D4, 30)
            break
        if !PixelSearch(&px, &py, barX - 2, game.y + Round(209 * s), barX + 2, barY, 0xD4D4D4, 30)
            break
        if pages >= 50 || !ScrollLines(game, revision, "WheelDown")
            return false
        panel := LinePanel(game)
        pages++
    }

    chosen := ChooseLine(available, current)
    Log("INFO", "Línea actual " current ", disponibles " available.Count ", elegida " chosen)
    if !chosen
        return false
    loop pages + 1 {
        if rows.Has(chosen)
            break
        if !ScrollLines(game, revision, "WheelUp")
            return false
        rows := LinePanel(game).Available()
    }
    if !rows.Has(chosen) || !InLineMenu(game, revision)
        return false
    x := right - Round(318 * s)
    y := game.y + rows[chosen]
    MouseMove(x, y, 0)
    Sleep(150)
    if !InLineMenu(game, revision)
        return false
    check := LinePanel(game).Available()
    if !check.Has(chosen) || Abs(check[chosen] - rows[chosen]) > 2 || !GamePoint(game, x, y)
        return false
    Click(x, y)
    Sleep(300)
    ; Solo pulsar Go si la fila elegida está resaltada y sigue disponible.
    if !InLineMenu(game, revision)
        return false
    ; En la primera fila desplazada el borde superior puede quedar recortado.
    edge := y + Round((rows[chosen] < 250 * s ? 40 : -40) * s)
    if !PixelSearch(&px, &py, x - 5, edge - 4, x + 5, edge + 4, 0xFFFFFF, 50)
        return false
    goX := right - Round(125 * s)
    goY := game.y + game.h - Round(73 * s)
    MouseMove(goX, goY, 0)
    Sleep(160)
    if !InLineMenu(game, revision) || !LinePanel(game).Available().Has(chosen)
        return false
    if !GamePoint(game, goX, goY) || !StillActive(game, revision)
        return false
    Click(goX, goY)
    Log("INFO", "Cambio de línea solicitado " current " -> " chosen)
    State.nextCheck := A_TickCount + Config.Timings.cooldown
    Sleep(850)
    return !InLineMenu(game, revision)
}

ChangeLine(game, revision) {
    global State, Config
    State.nextCheck := A_TickCount + Config.Timings.retry
    Log("INFO", "Sin recurso " State.mode " disponible, abriendo líneas")
    SetKeyDelay(40, 70)
    SendEvent("{p}")
    Sleep(650)
    if !InLineMenu(game, revision)
        return
    SaveMousePosition()
    if !SelectLine(game, revision) && InLineMenu(game, revision) {
        Log("WARN", "No se pudo cambiar de línea, esperando para reintentar")
        SendEvent("{Esc}")
        State.nextCheck := A_TickCount + Config.Timings.retry
    }
}

; ============================
;  Sistema de Logs
; ============================

Log(type, msg) {
    global Config
    if (!Config.LoggingEnabled)
        return
    type := StrUpper(type)
    _date := FormatTime(, "yy-MM-dd")
    _time := FormatTime(, "HH:mm:ss")
    line := "[" . _date . "] [" . _time . "] [" . type . "] <" . msg . ">`r`n"
    FileAppend(line, Config.LogPath, "UTF-8")
}

OnExitHandler(ExitReason, ExitCode) {
    SafeReleaseAll()
    Log("EXIT", "OnExit -> Razón=" . ExitReason)
}
