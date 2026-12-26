; Control.pbi - gemeinsame Hilfen der Tests für Controls: Farben, Bildvergleich, Eingaben in eine View
;
; Vorher Test.pbi, AsmUI.pbi mit dem Prüfkörper und Window.pbi einbinden. view und window setzt das
; Testprogramm.

; Farben aus control.inc
#Ground = -1
#Fill = $FDFDFD : #FillHover = $EAF3FB : #FillPressed = $D3E5F5 : #FillDisabled = $F5F5F5
#Line = $C4C4C4 : #Mark = $767676 : #Ink = $1B1B1B
#Accent = $0067C0 : #AccentHover = $1975C5 : #AccentPressed = $00559E : #AccentDisabled = $BDBDBD
#Rail = $CDCDCD : #White = $FFFFFF
#Wide = 600 : #High = 400 ; View

Global view, window, Ground

Procedure Pixel(x, y)
  ProcedureReturn PeekL(*Image + (y * #Wide + x) * 4) & $FFFFFF
EndProcedure

Procedure Shot()
  Pump() : Capture(window, #Wide, #High)
EndProcedure

Procedure CheckPixel(x, y, color, name$)
  If color = #Ground : color = Ground : EndIf
  Check(Bool(Pixel(x, y) = color), name$, ": Pixel " + Str(x) + "," + Str(y) + " ist $" + Hex(Pixel(x, y)) + " statt $" + Hex(color))
EndProcedure

; Umriss von allem, was sich in einem Rechteck von einer Farbe abhebt; leer: left = right
Procedure Ink(left, top, right, bottom, color, *box.RECT)
  Protected x, y
  *box\left = right : *box\top = bottom : *box\right = 0 : *box\bottom = 0
  For y = top To bottom - 1
    For x = left To right - 1
      If Pixel(x, y) <> color
        If x < *box\left : *box\left = x : EndIf
        If y < *box\top : *box\top = y : EndIf
        If x >= *box\right : *box\right = x + 1 : EndIf
        If y >= *box\bottom : *box\bottom = y + 1 : EndIf
      EndIf
    Next
  Next
  If *box\right = 0 : *box\left = 0 : *box\top = 0 : EndIf
EndProcedure

Procedure.s Edges(*box.RECT)
  ProcedureReturn ": " + Str(*box\left) + "," + Str(*box\top) + "," + Str(*box\right) + "," + Str(*box\bottom)
EndProcedure

Procedure Send(message, key, flags = 1)
  SendMessage_(window, message, key, flags)
EndProcedure

Procedure Click(x, y)
  Mouse(view, #WM_LBUTTONDOWN, x, y) : Mouse(view, #WM_LBUTTONUP, x, y)
EndProcedure

; Bild, während die Maus nirgends steht
Procedure ShotAway()
  Send(#WM_MOUSELEAVE, 0, 0) : Shot()
EndProcedure

; Arbeitet die Nachrichten ab und prüft die Ereignisse seit dem letzten Mal
Procedure CheckEvents(count, type, handle, name$)
  Pump()
  Check(Bool(Clicks = count And (count = 0 Or (ClickType = type And ClickHandle = handle And ClickWindow = 0))), name$, ": " + Str(Clicks) + " Ereignisse, zuletzt " + Str(ClickType) + " von " + Str(ClickHandle) + " in " + Str(ClickWindow) + ", erwartet " + Str(type) + " von " + Str(handle))
  Clicks = 0
EndProcedure
