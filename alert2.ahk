#Requires AutoHotkey v2.0
#SingleInstance Force

; ======= KONFIGURASI =======
coords := [ ; daftar koordinat indikator
    {x: 1138, y: 466, name: "Accelerator"},
    {x: 1140, y: 589, name: "Safety Interlock"},
    {x: 1143, y: 716, name: "VIS"}
]
CheckInterval := 500   ; seberapa sering warna dicek (ms)
RedThreshold := 200
BeepDuration := 300     ; durasi beep tiap nada (ms)
BeepInterval := 200     ; jeda antar beep (ms)
ContinuousDuration := 3000 ; berapa lama beep terus-menerus saat merah (ms)

; ============================
running := true
isAlerting := Map() ; simpan status aktif beep tiap mesin

; Tray menu
A_TrayMenu.Delete()
A_TrayMenu.Add("Pause / Resume (Ctrl+Alt+P)", (*) => Toggle())
A_TrayMenu.Add("Exit (Ctrl+Alt+Q)", (*) => ExitApp())

^!p:: Toggle()
Toggle() {
    global running
    running := !running
    TrayTip("Machine Alert", running ? "Monitoring resumed" : "Monitoring paused", 1000)
}
^!q:: ExitApp()

GetPixelRGB(x, y) {
    CoordMode("Pixel", "Screen")
    color := PixelGetColor(x, y, "RGB")
    r := (color >> 16) & 0xFF
    g := (color >> 8) & 0xFF
    b := color & 0xFF
    return {r: r, g: g, b: b}
}

IsRed(rgb) {
    global RedThreshold
    return rgb && (rgb.r >= RedThreshold) && (rgb.r > rgb.g + 30) && (rgb.r > rgb.b + 30)
}

StartContinuousBeep(machineName) {
    global BeepDuration, BeepInterval, ContinuousDuration, isAlerting
    if isAlerting.Has(machineName) && isAlerting[machineName]
        return  ; sudah bunyi, jangan duplikat
    isAlerting[machineName] := true
    TrayTip("Machine Alert", "⚠ " machineName " MERAH!", 1500)
    ; jalankan beep berulang dalam thread terpisah agar tidak blok loop utama
    Thread := ThreadObj(machineName)
    Thread.Start()
}

class ThreadObj {
    __New(name) {
        this.name := name
    }
    Start() {
        global BeepDuration, BeepInterval, ContinuousDuration, isAlerting
        SetTimer(() => this.BeepLoop(), -1)
    }
    BeepLoop() {
        global BeepDuration, BeepInterval, ContinuousDuration, isAlerting
        endTime := A_TickCount + ContinuousDuration
        while (A_TickCount < endTime) && isAlerting[this.name] {
            SoundBeep(1000, BeepDuration)
            Sleep(BeepInterval)
        }
        isAlerting[this.name] := false
    }
}

StopBeep(machineName) {
    global isAlerting
    if isAlerting.Has(machineName) && isAlerting[machineName] {
        isAlerting[machineName] := false
        TrayTip("Machine Alert", "✅ " machineName " normal kembali", 1000)
    }
}

Loop {
    if running {
        for c in coords {
            rgb := GetPixelRGB(c.x, c.y)
            if IsRed(rgb) {
                StartContinuousBeep(c.name)
            } else {
                StopBeep(c.name)
            }
        }
    }
    Sleep(CheckInterval)
}
