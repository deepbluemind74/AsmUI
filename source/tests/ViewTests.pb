; ViewTests.pb - prüft Lage und Sichtbarkeit von Controls, Doppelklick in eigenen Controls, eine View als Bild und Strg+Mausrad

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#FreeSelf = 1 : #Disable = 2 : #Hide = 3 : #Release = 4 : #FreeView = 5 : #Move = 6

Global Log$, Uses, Action, On, ThreadResult, HostWheels, Zooms, ZoomHandle

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure.l Proc(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  If Event = AUI::#Custom_Paint : AUI::PaintBox(0, 0, X, Y, RGB(200, 30, 30), 0, 0) : ProcedureReturn 0 : EndIf
  If Event = AUI::#Custom_Free Or Event = AUI::#Custom_MouseMove : ProcedureReturn 0 : EndIf
  Log$ + Str(Event) + ":" + Str(Value) + "@" + Str(X) + "," + Str(Y) + " "
  If Event = On
    Select Action
      Case #FreeSelf : AUI::ObjectFree(Control)
      Case #FreeView : AUI::ObjectFree(view)
      Case #Disable : AUI::ControlEnable(Control, 0)
      Case #Hide : AUI::ControlShow(Control, 0)
      Case #Release : ReleaseCapture_() ; so wirkt ein Dialog
      Case #Move : AUI::ControlResize(Control, 20, 20, 60, 40)
    EndSelect
  EndIf
  ProcedureReturn Uses
EndProcedure

Procedure.s TakeLog()
  Protected result$ : Pump() : result$ = Trim(Log$) : Log$ = "" : ProcedureReturn result$
EndProcedure

Procedure.s Place(control)
  ProcedureReturn Str(AUI::ControlGetX(control)) + "," + Str(AUI::ControlGetY(control)) + "," + Str(AUI::ControlGetWidth(control)) + "," + Str(AUI::ControlGetHeight(control))
EndProcedure

Procedure Ask(number, handle)
  Select number
    Case 0 : ProcedureReturn AUI::ControlGetX(handle)
    Case 1 : ProcedureReturn AUI::ControlGetY(handle)
    Case 2 : ProcedureReturn AUI::ControlGetWidth(handle)
    Case 3 : ProcedureReturn AUI::ControlGetHeight(handle)
    Case 4 : ProcedureReturn AUI::ControlGetVisible(handle)
    Case 5 : ProcedureReturn AUI::ViewEnableZoom(handle, 1)
  EndSelect
EndProcedure

Procedure.s Name(number)
  ProcedureReturn StringField("ControlGetX,ControlGetY,ControlGetWidth,ControlGetHeight,ControlGetVisible,ViewEnableZoom", number + 1, ",")
EndProcedure

Procedure ForeignThread(handle)
  Protected i
  For i = 0 To 4 : ThreadResult + Bool(Ask(i, handle) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongThread) : Next
EndProcedure

Procedure Fresh(dpi = 96)
  If view : AUI::ObjectFree(view) : EndIf
  view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, dpi)
  SetWindowPos_(window, 0, 0, 0, #Wide, #High, #SWP_NOZORDER | #SWP_NOACTIVATE)
  Pump() : Log$ = "" : Uses = 1 : On = 0 : Action = 0
EndProcedure

Procedure Host(window, message, wParam, lParam)
  If message = #WM_MOUSEWHEEL : HostWheels + 1 : EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Procedure Wheel(x, y, delta, keys = #MK_CONTROL, message = #WM_MOUSEWHEEL)
  Protected point.POINT : point\x = x : point\y = y : ClientToScreen_(window, @point)
  SendMessage_(window, message, (delta & $FFFF) << 16 | keys, (point\x & $FFFF) | (point\y & $FFFF) << 16)
EndProcedure

; Ereignisse und Zoom seit dem letzten Mal: "Zahl der #Event_Zoom, Prozent"
Procedure.s TakeZoom()
  Protected result$ : Pump() : If Clicks And (ClickType <> AUI::#Event_Zoom Or ClickHandle <> view Or ClickWindow <> 0) : result$ = "falsches Ereignis " : EndIf
  result$ + Str(Clicks) + "," + Str(AUI::ViewGetZoom(view)) : Clicks = 0 : ProcedureReturn result$
EndProcedure

Define a, b, c, i, k, n, x, y, area, tabs, page, other, group, row, thread, image, dc, delta, percent, ok, Dim Old.l(#Wide * #High), message.MSG

OpenTestWindow(0, #W, #H) : SetWindowCallback(@Host(), 0)

; --- Fehler ---

For i = 0 To 5 : CheckQuad(Ask(i, 1), 0, Name(i) + " ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, Name(i) + " ohne Init") : Next
AUI::Init() : Fresh() : a = AUI::ButtonCreate(view, 10, 20, 110, 30, "a") : b = AUISvg::Parse("<svg width='9' height='9'/>")
For i = 0 To 5
  CheckQuad(Ask(i, 4711), 0, Name(i) + ", falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, Name(i) + ", falsches Handle")
  k = view : If i = 5 : k = a : EndIf : CheckQuad(Ask(i, k), 0, Name(i) + ", View oder Button vertauscht") : CheckError(AUI::#ErrorCode_WrongType, Name(i) + ", View oder Button vertauscht")
  CheckQuad(Ask(i, b), 0, Name(i) + ", Bild") : CheckError(AUI::#ErrorCode_WrongType, Name(i) + ", Bild")
Next
AUI::ObjectFree(b) : thread = CreateThread(@ForeignThread(), a) : WaitThread(thread) : CheckQuad(ThreadResult, 5, "fremder Thread")

; --- Lage ---

CheckText(Place(a), "10,20,110,30", "wie angelegt") : AUI::ControlResize(a, -7, -9, 33, 44) : CheckText(Place(a), "-7,-9,33,44", "wie bei ControlResize, auch negativ")
AUI::ControlShow(a, 0) : CheckText(Place(a), "-7,-9,33,44", "auch versteckt") : AUI::ControlShow(a, 1)
AUI::TestSetDpi(view, 144) : CheckText(Place(a), "-7,-9,33,44", "bei 144 DPI gleich") : AUI::ViewSetZoom(view, 175) : CheckText(Place(a), "-7,-9,33,44", "bei 175 % gleich") : AUI::ViewSetZoom(view, 100) : AUI::TestSetDpi(view, 96)
row = AUI::RowCreate(view, 10) : b = AUI::ButtonCreate(view, 1, 2, 3, 4, "b") : AUI::LayoutAdd(row, a, 50, 0) : AUI::LayoutAdd(row, b, 0, 1) : AUI::ControlResize(row, 100, 40, 300, 60)
CheckText(Place(row) + " " + Place(a) + " " + Place(b), "100,40,300,60 100,40,50,60 160,40,240,60", "Zeile und was darin liegt")
AUI::ControlShow(a, 0) : CheckText(Place(b), "100,40,300,60", "ist eines versteckt, rückt das andere nach") : AUI::ControlShow(a, 1) : AUI::ObjectFree(row)
area = AUI::ScrollAreaCreate(view, 20, 100, 200, 100) : c = AUI::ButtonCreate(area, 5, 300, 80, 30, "c") : AUI::ControlSetValue(area, 150) : CheckQuad(AUI::ControlGetValue(area), 150, "gescrollt") : CheckText(Place(area) + " " + Place(c), "20,100,200,100 5,300,80,30", "im Scrollbereich zählt sein Inhalt")
row = AUI::ColumnCreate(area, 0) : b = AUI::ButtonCreate(area, 0, 0, 0, 0, "") : AUI::LayoutAdd(row, b, 700, 0) : AUI::LayoutFill(row, 0) : k = AUI::ControlGetWidth(b) : Pump() : Check(Bool(k = AUI::ControlGetWidth(b) And k = AUI::TestGet(b, 3) - AUI::TestGet(b, 1) And k < 200), "die Breite berücksichtigt schon die Bildlaufleiste", ": " + Str(k))
tabs = AUI::TabsCreate(view, 250, 100, 200, 150) : page = AUI::TabsAdd(tabs, "eins") : other = AUI::TabsAdd(tabs, "zwei") : b = AUI::ButtonCreate(page, 4, 6, 70, 20, "") : c = AUI::ButtonCreate(other, 7, 8, 71, 21, "")
CheckText(Place(tabs) + " " + Place(b) + " " + Place(c), "250,100,200,150 4,6,70,20 7,8,71,21", "Reiter und Controls auf den Seiten, auch der nicht gewählten") : Check(Bool(AUI::ControlGetWidth(page) = 200 And AUI::ControlGetHeight(page) < 150 And AUI::ControlGetHeight(page) > 90), "Größe einer Seite", ": " + Place(page))
group = AUI::GroupCreate(view, 250, 270, 200, 90, "Gruppe") : k = AUI::ButtonCreate(group, 12, 40, 60, 20, "") : CheckText(Place(group) + " " + Place(k), "250,270,200,90 12,40,60,20", "Gruppenrahmen")

; --- Sichtbarkeit ---

CheckQuad(AUI::ControlGetVisible(k), 1, "sichtbar") : AUI::ControlShow(k, 0) : CheckQuad(AUI::ControlGetVisible(k), 0, "versteckt") : AUI::ControlShow(group, 0) : CheckQuad(AUI::ControlGetVisible(k), 0, "beides versteckt") : AUI::ControlShow(k, 1) : CheckQuad(AUI::ControlGetVisible(k), 2, "nur der Rahmen versteckt") : CheckQuad(AUI::ControlGetVisible(group), 0, "der Rahmen selbst") : AUI::ControlShow(group, 1) : CheckQuad(AUI::ControlGetVisible(k), 1, "beides wieder da")
CheckText(Str(AUI::ControlGetVisible(b)) + Str(AUI::ControlGetVisible(c)), "12", "gewählte und andere Seite") : CheckText(Str(AUI::ControlGetVisible(page)) + Str(AUI::ControlGetVisible(other)), "10", "die Seiten selbst") : AUI::ControlSetValue(tabs, 1) : CheckText(Str(AUI::ControlGetVisible(b)) + Str(AUI::ControlGetVisible(c)), "21", "andere Seite gewählt") : AUI::ControlShow(tabs, 0) : CheckText(Str(AUI::ControlGetVisible(b)) + Str(AUI::ControlGetVisible(c)) + Str(AUI::ControlGetVisible(tabs)), "220", "Reiter versteckt")
a = AUI::ButtonCreate(area, 0, 5000, 50, 20, "") : CheckQuad(AUI::ControlGetVisible(a), 1, "weggescrollt zählt als sichtbar") : CheckQuad(AUI::ControlGetVisible(row), 1, "ein Layout")
AUI::ControlEnable(a, 0) : CheckQuad(AUI::ControlGetVisible(a), 1, "gesperrt ist sichtbar")

; --- Doppelklick ---

Fresh() : a = AUI::CustomCreate(view, 10, 10, 60, 40, "", AUI::#Role_General, @Proc(), 0) : b = AUI::CustomCreate(view, 100, 10, 60, 40, "", AUI::#Role_General, @Proc(), 0)
Click(20, 20) : CheckText(TakeLog(), "2:1@10,10 4:1@10,10", "ein Klick") : Click(20, 20) : CheckText(TakeLog(), "2:1@10,10 16:1@10,10 4:1@10,10", "der zweite") : Click(20, 20) : CheckText(TakeLog(), "2:1@10,10 4:1@10,10", "der dritte beginnt von vorn") : Click(21, 21) : CheckText(TakeLog(), "2:1@11,11 16:1@11,11 4:1@11,11", "der vierte, einen Pixel daneben")
Click(20, 20) : Click(50, 20) : CheckText(TakeLog(), "2:1@10,10 4:1@10,10 2:1@40,10 4:1@40,10", "zu weit auseinander") : Click(50, 20) : CheckText(TakeLog(), "2:1@40,10 16:1@40,10 4:1@40,10", "der zweite an der neuen Stelle")
Click(110, 20) : Click(20, 20) : CheckText(TakeLog(), "2:1@10,10 4:1@10,10 2:1@10,10 4:1@10,10", "zwei Controls") : Mouse(view, #WM_RBUTTONDOWN, 20, 20) : Mouse(view, #WM_RBUTTONUP, 20, 20) : TakeLog() : Click(20, 20) : CheckText(TakeLog(), "2:1@10,10 4:1@10,10", "dazwischen die rechte Taste")
Mouse(view, #WM_RBUTTONDOWN, 40, 30) : Mouse(view, #WM_RBUTTONUP, 40, 30) : Mouse(view, #WM_RBUTTONDOWN, 40, 30) : Mouse(view, #WM_RBUTTONUP, 40, 30) : Check(Bool(FindString(TakeLog(), "16:") = 0), "zweimal rechts ist keiner")
Click(20, 20) : TakeLog() : Delay(GetDoubleClickTime_() + 60) : PostMessage_(window, #WM_NULL, 0, 0) : GetMessage_(@message, window, #WM_NULL, #WM_NULL) : Click(20, 20) : CheckText(TakeLog(), "2:1@10,10 4:1@10,10", "zu langsam") ; GetMessageTime nennt die Zeit der letzten Nachricht
Uses = 0 : Click(55, 35) : Click(55, 35) : CheckText(TakeLog(), "2:1@45,25 4:1@45,25 2:1@45,25 16:1@45,25 4:1@45,25", "auch ohne Antwort")
On = AUI::#Custom_MouseDown : Click(20, 20) : TakeLog() : Action = #Release : Click(20, 20) : CheckText(TakeLog(), "2:1@10,10 5:0@0,0", "ein Dialog beim zweiten Drücken: keiner")
Action = 0 : Click(40, 40) : Action = #Move : TakeLog() : Click(40, 40) : CheckText(TakeLog(), "2:1@30,30 16:1@20,20 4:1@20,20", "verschiebt es sich dabei, gilt die neue Stelle") : Action = 0 : Click(50, 30) : TakeLog() : Action = #Disable : Click(50, 30) : Check(Bool(FindString(TakeLog(), "16:") = 0), "gesperrt beim zweiten Drücken: keiner") : AUI::ControlEnable(a, 1)
Action = 0 : Click(70, 50) : TakeLog() : Action = #FreeSelf : Click(70, 50) : CheckText(TakeLog(), "2:1@50,30", "freigegeben beim zweiten Drücken") : CheckQuad(AUI::ControlGetWidth(a), 0, "es ist weg")
On = AUI::#Custom_DoubleClick : Click(110, 20) : Click(110, 20) : CheckQuad(AUI::ControlGetWidth(b), 0, "freigegeben beim Doppelklick") : b = AUI::CustomCreate(view, 100, 10, 60, 40, "", AUI::#Role_Button, @Proc(), 0) : TakeLog() : Action = 0 : Clicks = 0 : Click(110, 20) : Click(110, 20) : CheckText(TakeLog(), "2:1@10,10 4:1@10,10 2:1@10,10 16:1@10,10 4:1@10,10", "#Role_Button") : CheckEvents(2, AUI::#Event_Click, b, "beide Klicks zählen")
Action = #FreeView : Click(110, 20) : Click(110, 20) : CheckQuad(IsWindow_(window), 0, "die View beim Doppelklick freigegeben") : view = 0
Fresh(192) : a = AUI::CustomCreate(view, 10, 10, 60, 40, "", AUI::#Role_List, @Proc(), 0) : Click(40, 40) : TakeLog() : Click(40, 40) : CheckText(TakeLog(), "2:1@10,10 16:1@10,10 4:1@10,10", "bei 192 DPI, #Role_List")

; --- Eine View als Bild, genau wie in der Referenz ---

Fresh() : AUI::ButtonCreate(view, 10, 10, 110, 30, "Größe") : a = AUI::TextFieldCreate(view, 10, 50, 200, 30, "Text") : AUI::CustomCreate(view, 230, 10, 60, 40, "", AUI::#Role_General, @Proc(), 0) : c = AUI::ListCreate(view, 10, 90, 200, 100) : AUI::ListAdd(c, "eins")
Shot() : CopyMemory(*Image, @Old(0), #Wide * #High * 4)
For i = 0 To 1
  image = CreateImage(#PB_Any, #Wide + 20, #High + 20, 24) : dc = StartDrawing(ImageOutput(image)) : If i : SetViewportOrgEx_(dc, 7, 9, 0) : ShowWindow_(window, #SW_HIDE) : EndIf
  SendMessage_(window, #WM_PRINTCLIENT, dc, #PRF_CLIENT) : If i : SetViewportOrgEx_(dc, 0, 0, 0) : EndIf : GdiFlush_() : n = 0
  For y = 0 To #High - 1 : For x = 0 To #Wide - 1 : k = Point(x + i * 7, y + i * 9) : k = RGB(Blue(k), Green(k), Red(k)) : n + Bool(k <> Old(y * #Wide + x) & $FFFFFF) : Next : Next : k = Point(#Wide + 15, #High + 15) : StopDrawing() : FreeImage(image)
  CheckQuad(n, 0, StringField("Bild der View gleich dem Bildschirm,Bild einer versteckten View an anderer Stelle", i + 1, ",")) : CheckQuad(k, 0, "daneben zeichnet sie nichts")
Next

; --- Strg+Mausrad ---

Fresh() : a = AUI::CustomCreate(view, 10, 10, 60, 40, "", AUI::#Role_General, @Proc(), 0) : area = AUI::ScrollAreaCreate(view, 100, 10, 100, 100) : AUI::ButtonCreate(area, 0, 0, 50, 900, "") : HostWheels = 0 : Clicks = 0
Wheel(20, 20, 120) : CheckText(TakeZoom() + " " + TakeLog() + " " + Str(HostWheels), "0,100  1", "am Anfang aus: das Fenster des Programms bekommt es") : HostWheels = 0
CheckQuad(AUI::ViewEnableZoom(view, 5), 1, "ViewEnableZoom") : Wheel(20, 20, 120) : CheckText(TakeZoom() + " " + TakeLog() + " " + Str(HostWheels), "1,110  0", "eine Raste nach oben, auch über einem eigenen Control")
Wheel(300, 300, 240) : CheckText(TakeZoom(), "1,130", "zwei Rasten auf einmal, über leerer Fläche") : Wheel(120, 20, -120) : CheckText(TakeZoom(), "1,120", "über einem Scrollbereich") : CheckQuad(AUI::ControlGetValue(area), 0, "er scrollt dabei nicht")
AUI::ViewSetZoom(view, 125) : CheckText(TakeZoom(), "0,125", "ViewSetZoom meldet nichts") : Wheel(300, 300, 120) : CheckText(TakeZoom(), "1,130", "von 125 nach oben") : AUI::ViewSetZoom(view, 125) : Wheel(300, 300, -120) : CheckText(TakeZoom(), "1,120", "von 125 nach unten")
AUI::ViewSetZoom(view, 100) : Wheel(300, 300, 50) : Wheel(300, 300, 50) : CheckText(TakeZoom(), "0,100", "Bruchteile einer Raste") : Wheel(300, 300, 50) : CheckText(TakeZoom(), "1,110", "zusammen eine") : Wheel(300, 300, -90) : CheckText(TakeZoom(), "0,110", "andere Richtung: der Rest verfällt") : Wheel(300, 300, -30) : CheckText(TakeZoom(), "1,100", "und zählt neu")
AUI::ViewSetZoom(view, 400) : Wheel(300, 300, 120) : CheckText(TakeZoom(), "0,400", "über die Grenze: kein Ereignis") : AUI::ViewSetZoom(view, 395) : Wheel(300, 300, 1200) : CheckText(TakeZoom(), "1,400", "bis zur Grenze") : AUI::ViewSetZoom(view, 30) : Wheel(300, 300, -240) : CheckText(TakeZoom(), "1,25", "untere Grenze") : Wheel(300, 300, -120) : CheckText(TakeZoom(), "0,25", "darunter nichts") : Wheel(300, 300, 120) : CheckText(TakeZoom(), "1,30", "von 25 nach oben")
AUI::ViewSetZoom(view, 100) : HostWheels = 0 : Wheel(300, 300, 120, #MK_CONTROL, $20E) : CheckText(TakeZoom(), "0,100", "waagerecht nicht") : Wheel(120, 20, -120, 0) : Check(Bool(AUI::ControlGetValue(area) > 0 And AUI::ViewGetZoom(view) = 100), "ohne Strg scrollt es weiter") : Pump() : Clicks = 0
Mouse(view, #WM_LBUTTONDOWN, 20, 20) : Wheel(20, 20, 120) : CheckText(TakeZoom(), "0,100", "während die Maus etwas zieht, nicht") : Mouse(view, #WM_LBUTTONUP, 20, 20)
c = AUI::ComboCreate(view, 10, 100, 80, 28) : AUI::ListAdd(c, "eins") : AUI::ControlFocus(c) : Key(#VK_F4) : Check(AUI::TestPopup(0, 0), "Klappliste offen") : Clicks = 0 : Wheel(300, 300, 120) : CheckText(TakeZoom(), "1,110", "eine offene Klappliste") : CheckQuad(AUI::TestPopup(0, 0), 0, "schließt sich")
AUI::ViewSetZoom(view, 100) : ok = 1 : percent = 100 : RandomSeed(7) : For i = 1 To 300 : delta = (Random(6) - 3) * 120 : Wheel(300, 300, delta) : k = percent : percent + delta / 12 : If percent < 25 : percent = 25 : EndIf : If k = 25 And percent > 25 : percent = 20 + delta / 12 : EndIf : If percent > 400 : percent = 400 : EndIf : n = Bool(percent <> k) : If TakeZoom() <> Str(n) + "," + Str(percent) : ok = 0 : Break : EndIf : Next : Check(ok, "300 zufällige Drehungen", ": " + Str(i) + ", " + Str(delta) + " von " + Str(k) + " ergibt " + Str(AUI::ViewGetZoom(view)))
AUI::ViewSetZoom(view, 100) : Wheel(300, 300, 60) : AUI::ViewEnableZoom(view, 0) : HostWheels = 0 : Wheel(300, 300, 120) : CheckText(TakeZoom() + " " + Str(HostWheels), "0,100 1", "wieder aus") : AUI::ViewEnableZoom(view, 1) : Wheel(300, 300, 60) : CheckText(TakeZoom(), "0,100", "der Rest von vorher ist weg")

For i = 0 To 5 : CheckMask(Name(i), 0, Name(i) + " hält die ABI ein") : Next
CheckQuad(AUI::Shutdown(), 0, "keine Lecks")
TestEnd()
