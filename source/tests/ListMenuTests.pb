; ListMenuTests.pb - prüft das Kontextmenü für Listen und Tabellen: ListEnableMenu, ListMenuRow, #Event_Menu und wo MenuShow aufklappt
;
; Mausklicks und Tasten laufen über Windows, das daraus WM_CONTEXTMENU macht, so wie bei echten. Dasselbe für Reiter
; prüft TabMenuTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#Row = 28 : #Head = 30 : #Frame = 2 ; aus list.inc und table.inc

Global list, menu, ThreadResult, Asked, Menus, Others, From, Order$, Doomed, Table, Dpi = 9600 ; Dpi = Skalierung mal Zoom in Prozent

; Das Fenster des Programms: Hier kommt an, was die Liste nicht will. Verliert es den Fokus, gibt es auf Wunsch die Liste frei
Procedure Host(hwnd, message, wParam, lParam)
  If message = #WM_CONTEXTMENU : Asked + 1 : EndIf
  If message = #WM_KILLFOCUS And Doomed : AUI::ObjectFree(Doomed) : Doomed = 0 : EndIf
  If message = #WM_SYSCOMMAND And wParam & $FFF0 = #SC_KEYMENU : ProcedureReturn 0 : EndIf ; sonst wartete Windows dort auf Tasten
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Procedure Gather()
  Protected event, idle, message.MSG
  While idle < 3
    event = WindowEvent()
    If event = AUI::#Event
      Select EventType()
        Case AUI::#Event_Menu : Menus + 1 : From = EventData() : Order$ + "M"
        Case AUI::#Event_Change : Order$ + "C"
        Case AUI::#Event_Click : Order$ + "K"
        Default : Order$ + "?"
      EndSelect
    EndIf
    If event Or PeekMessage_(@message, 0, 0, 0, #PM_NOREMOVE) : idle = 0 : Else : idle + 1 : EndIf
  Wend
EndProcedure

Procedure Fresh() : Gather() : Menus = 0 : Asked = 0 : From = 0 : Order$ = "" : EndProcedure

; Welche Zeilen gewählt sind
Procedure.s Chosen(list)
  Protected row = AUI::ListNextSelected(list, -1), all$
  While row >= 0 : all$ + Str(row) + " " : row = AUI::ListNextSelected(list, row) : Wend
  ProcedureReturn Trim(all$)
EndProcedure

; Diese Ereignisse in dieser Reihenfolge (M = Menü, C = Auswahl, K = Klick), so viele WM_CONTEXTMENU, danach diese Zeile und Auswahl
Procedure CheckMenu(events$, messages, row, chosen$, name$)
  Protected is$, expected$ = events$ + ", " + Str(messages) + " Nachrichten, Zeile " + Str(row) + ", gewählt " + chosen$
  Gather() : is$ = Order$ + ", " + Str(Asked) + " Nachrichten, Zeile " + Str(AUI::ListMenuRow(list)) + ", gewählt " + Chosen(list)
  Check(Bool(is$ = expected$ And (Menus = 0 Or From = list)), name$, ": " + is$ + " statt " + expected$ + " von " + Str(list) + "/" + Str(From))
  Fresh()
EndProcedure

Procedure Scaled(value) : ProcedureReturn Round((value * Dpi + 4800) / 9600.0, #PB_Round_Down) : EndProcedure

; Obere Kante einer Zeile in Pixeln der View, unabhängig nachgerechnet
Procedure RowTop(row)
  Protected box.RECT : AUI::TestBox(list, @box)
  ProcedureReturn box\top + Scaled(#Frame + #Head * Table + row * #Row - AUI::TestList(list, 0))
EndProcedure
Procedure RowY(row) : ProcedureReturn (RowTop(row) + RowTop(row + 1)) / 2 : EndProcedure

Procedure RightClick(x, y)
  Mouse(view, #WM_RBUTTONDOWN, x, y) : Mouse(view, #WM_RBUTTONUP, x, y)
EndProcedure
Procedure RightOn(row) : RightClick(60, RowY(row)) : EndProcedure

Procedure MenuKey()
  PostMessage_(GetFocus_(), #WM_KEYDOWN, #VK_APPS, 1) : PostMessage_(GetFocus_(), #WM_KEYUP, #VK_APPS, 1 | 3 << 30) : PostMessage_(GetFocus_(), #WM_CONTEXTMENU, GetFocus_(), -1) : Gather()
EndProcedure

Procedure Hold(key, *old) ; hält Umschalt oder Strg gedrückt
  Protected Dim keys.a(255)
  GetKeyboardState_(*old) : CopyMemory(*old, @keys(0), 256) : keys(key) = $80 : SetKeyboardState_(@keys(0))
EndProcedure

Procedure ShiftF10(count = 0)
  Protected Dim old.a(255), i
  Hold(#VK_SHIFT, @old(0))
  PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, #VK_F10, 1) : Gather()
  For i = 1 To count : PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, #VK_F10, 1 | 1 << 30) : Gather() : Next
  PostMessage_(GetFocus_(), #WM_SYSKEYUP, #VK_F10, 1 | 3 << 30) : Gather() : SetKeyboardState_(@old(0))
EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = AUI::ListEnableMenu(list, 1) + (AUI::ListMenuRow(list) + 1) * 2
EndProcedure

Procedure Popup() : ProcedureReturn AUI::TestMenu(3, 1) : EndProcedure
Procedure CloseMenu() : PostMessage_(GetFocus_(), #WM_KEYDOWN, #VK_ESCAPE, 1) : Gather() : EndProcedure

; Klappt das offene Menü an diesem Rechteck der View auf? Unter ihm oder, wenn der Platz fehlt, darüber
Procedure.s Misplaced(left, top, bottom)
  Protected box.RECT, work.RECT, point.POINT
  If Popup() = 0 : ProcedureReturn "kein Menü" : EndIf
  SystemParametersInfo_(#SPI_GETWORKAREA, 0, @work, 0) : GetWindowRect_(Popup(), @box) : ClientToScreen_(window, @point)
  left + point\x : top + point\y : bottom + point\y
  If left > work\right - (box\right - box\left) : left = work\right - (box\right - box\left) : EndIf : If left < work\left : left = work\left : EndIf
  If box\left <> left Or (box\top <> bottom And box\bottom <> top) : ProcedureReturn Edges(@box) + " bei " + Str(left) + "," + Str(top) + "," + Str(bottom) : EndIf
EndProcedure

; Öffnet das Menü an der Liste und prüft, wo
Procedure CheckPlace(left, top, bottom, name$)
  Protected detail$
  CheckQuad(AUI::MenuShow(menu, list), 1, "MenuShow " + name$) : detail$ = Misplaced(left, top, bottom) : Check(Bool(detail$ = ""), "klappt auf " + name$, " " + detail$) : CloseMenu() : Fresh()
EndProcedure
Procedure CheckBelow(name$)
  Protected box.RECT : AUI::TestBox(list, @box) : CheckPlace(box\left, box\top, box\bottom, name$)
EndProcedure

; Eine Liste oder Tabelle mit so vielen Zeilen
Procedure Make(parent, kind, rows, height = 230)
  Protected i
  Table = kind
  If kind
    list = AUI::TableCreate(parent, 10, 10, 300, height) : AUI::TableAddColumn(list, "Nummer", 100, AUI::#Column_Number) : AUI::TableAddColumn(list, "Text", 120, AUI::#Column_Left)
  Else
    list = AUI::ListCreate(parent, 10, 10, 300, height)
  EndIf
  For i = 0 To rows - 1 : AUI::ListAdd(list, Str(i) + #LF$ + "Text " + Str(i)) : AUI::ListSetData(list, i, i) : Next
  Gather()
EndProcedure

Define i, j, k, row, ok, detail$, thread, button, area, combo, before, item, wants, multi, count, name$, box.RECT, expected$, value, events$
Define Dim old.a(255)

; --- Fehler ---

OpenTestWindow(0, #W, #H) : SetWindowCallback(@Host(), 0)
CheckQuad(AUI::ListEnableMenu(0, 1), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
CheckQuad(AUI::ListMenuRow(0), -1, "Zeile ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Zeile ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
button = AUI::ButtonCreate(view, 400, 300, 80, 30, "daneben") : combo = AUI::ComboCreate(view, 400, 10, 100, 30) : AUI::ListAdd(combo, "x") : menu = AUI::MenuCreate(view) : item = AUI::MenuAdd(menu, "Löschen")
Make(view, 0, 3)
CheckQuad(AUI::ListEnableMenu(4711, 1), 0, "kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "kein Handle") : CheckQuad(AUI::ListMenuRow(4711), -1, "Zeile, kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "Zeile, kein Handle")
CheckQuad(AUI::ListEnableMenu(button, 1), 0, "ein Button") : CheckError(AUI::#ErrorCode_WrongType, "ein Button") : CheckQuad(AUI::ListMenuRow(button), -1, "Zeile, ein Button") : CheckError(AUI::#ErrorCode_WrongType, "Zeile, ein Button")
CheckQuad(AUI::ListEnableMenu(combo, 1), 0, "eine ComboBox") : CheckError(AUI::#ErrorCode_WrongType, "eine ComboBox") : CheckQuad(AUI::ListMenuRow(combo), -1, "Zeile, eine ComboBox") : CheckError(AUI::#ErrorCode_WrongType, "Zeile, eine ComboBox")
CheckQuad(AUI::ListEnableMenu(view, 1), 0, "eine View") : CheckError(AUI::#ErrorCode_WrongType, "eine View")
i = AUI::ListCreate(view, 0, 0, 10, 10) : AUI::ObjectFree(i) : CheckQuad(AUI::ListEnableMenu(i, 1), 0, "freigegeben") : CheckError(AUI::#ErrorCode_InvalidHandle, "freigegeben") : CheckQuad(AUI::ListMenuRow(i), -1, "Zeile, freigegeben")
thread = CreateThread(@ForeignThread(), 0) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "nicht aus einem anderen Thread")
AUI::ObjectFree(list)

For k = 0 To 1
  name$ = StringField("Liste,Tabelle", k + 1, ",") + ": "

  ; --- Am Anfang aus: alles wie in 1.8 ---

  Make(view, k, 5) : AUI::ControlSetValue(list, 1) : AUI::ControlFocus(button) : Fresh()
  RightOn(3) : CheckMenu("", 1, -1, "1", name$ + "aus: Rechtsklick") : CheckQuad(AUI::ViewGetFocus(view), button, name$ + "aus: der Fokus bleibt") : CheckBelow("aus: unter der Liste")
  AUI::ControlFocus(list) : MenuKey() : CheckMenu("", 1, -1, "1", name$ + "aus: Menütaste") : ShiftF10() : CheckMenu("", 1, -1, "1", name$ + "aus: Umschalt+F10")
  AUI::MenuShow(menu, list) : PostMessage_(window, #WM_LBUTTONDOWN, 0, 60 | RowY(3) << 16) : PostMessage_(window, #WM_LBUTTONUP, 0, 60 | RowY(3) << 16) : CheckMenu("", 0, -1, "1", name$ + "aus: ein Klick daneben schließt nur das Menü") : CheckQuad(Popup(), 0, "zu")

  ; --- Maus ---

  CheckQuad(AUI::ListEnableMenu(list, 7), 1, name$ + "einschalten") : AUI::ControlFocus(button) : CheckQuad(AUI::ListMenuRow(list), -1, "noch keine Meldung")
  RightOn(3) : CheckMenu("CM", 0, 3, "3", name$ + "Rechtsklick wählt und meldet, in dieser Reihenfolge") : CheckQuad(AUI::ViewGetFocus(view), list, "und nimmt den Fokus")
  For i = 0 To 4 : RightOn(i) : CheckMenu("CM", 0, i, Str(i), name$ + "Zeile " + Str(i)) : RightOn(i) : CheckMenu("M", 0, i, Str(i), name$ + "dieselbe noch einmal") : Next
  Mouse(view, #WM_RBUTTONDOWN, 60, RowY(0)) : CheckMenu("", 0, 4, "4", name$ + "erst beim Loslassen") : Mouse(view, #WM_RBUTTONUP, 60, RowY(2)) : CheckMenu("CM", 0, 2, "2", name$ + "es zählt, wo losgelassen wird")
  RightClick(60, RowTop(5) + 5) : CheckMenu("M", 0, -1, "2", name$ + "freie Fläche: keine Zeile, die Auswahl bleibt") : CheckPlace(60, RowTop(5) + 5, RowTop(5) + 5, "an der Maus in der freien Fläche")
  If k : RightClick(60, 20) : CheckMenu("", 1, -1, "2", name$ + "Überschrift wie bisher") : EndIf
  RightOn(1) : Fresh() : AUI::ControlEnable(list, 0) : RightOn(3) : CheckMenu("", 1, 1, "1", name$ + "gesperrt") : AUI::ControlEnable(list, 1) : RightOn(3) : CheckMenu("CM", 0, 3, "3", name$ + "wieder frei")
  Mouse(view, #WM_LBUTTONDOWN, 60, RowY(0)) : CheckMenu("C", 0, 3, "0", name$ + "links gedrückt") : RightOn(3) : CheckMenu("", 0, 3, "0", name$ + "solange kommt nichts") : If k : RightClick(60, 20) : CheckMenu("", 0, 3, "0", name$ + "auch nicht auf der Überschrift") : EndIf
  Mouse(view, #WM_LBUTTONUP, 60, RowY(0)) : Fresh() : RightOn(0) : Mouse(view, #WM_LBUTTONDOWN, 60, RowY(0)) : Mouse(view, #WM_LBUTTONUP, 60, RowY(0)) : CheckMenu("M", 0, 0, "0", name$ + "links, rechts, links ist kein Doppelklick")

  ; --- Tastatur ---

  AUI::ControlSetValue(list, 2) : MenuKey() : CheckMenu("M", 0, 2, "2", name$ + "Menütaste") : CheckPlace(10, RowTop(2), RowTop(3), "unter der Zeile") : CheckBelow("beim zweiten Mal unter der Liste")
  AUI::ControlSetValue(list, 4) : ShiftF10(3) : CheckMenu("M", 0, 4, "4", name$ + "Umschalt+F10, gehalten nur einmal") : CheckPlace(10, RowTop(4), RowTop(5), "unter der letzten Zeile")
  AUI::ControlSetValue(list, -1) : MenuKey() : CheckMenu("M", 0, -1, "", name$ + "nichts gewählt") : CheckBelow("ohne Zeile unter der Liste")
  AUI::ControlFocus(button) : MenuKey() : CheckMenu("", 1, -1, "", name$ + "mit dem Fokus daneben")

  ; --- Mehrfachauswahl ---

  AUI::ListSetMultiSelect(list, 1) : AUI::ListSelect(list, 1, 1) : AUI::ListSelect(list, 3, 1) : Fresh()
  RightOn(3) : CheckMenu("M", 0, 3, "1 3", name$ + "schon gewählt: die Auswahl bleibt") : CheckQuad(AUI::ControlGetValue(list), 3, "der Fokus kommt hierher") : RightOn(1) : CheckMenu("M", 0, 1, "1 3", name$ + "auch auf der anderen") : CheckQuad(AUI::ControlGetValue(list), 1, "und wieder der Fokus")
  RightClick(60, RowTop(5) + 5) : CheckMenu("M", 0, -1, "1 3", name$ + "freie Fläche lässt sie auch") : RightOn(2) : CheckMenu("CM", 0, 2, "2", name$ + "nicht gewählt: nur noch diese")
  AUI::ListSelect(list, 0, 1) : Hold(#VK_CONTROL, @old(0)) : RightOn(4) : SetKeyboardState_(@old(0)) : CheckMenu("CM", 0, 4, "4", name$ + "Strg ändert daran nichts") : Hold(#VK_SHIFT, @old(0)) : RightOn(1) : SetKeyboardState_(@old(0)) : CheckMenu("CM", 0, 1, "1", name$ + "Umschalt auch nicht")
  AUI::ListSelect(list, 3, 1) : AUI::ControlFocus(list) : MenuKey() : CheckMenu("M", 0, AUI::ControlGetValue(list), "1 3", name$ + "Tastatur auf einer gewählten") : ShiftF10() : CheckMenu("M", 0, AUI::ControlGetValue(list), "1 3", name$ + "Umschalt+F10 wählt keinen Bereich")
  AUI::ControlSetValue(list, 1) : Key(#VK_DOWN, 0, 1) : Fresh() : CheckQuad(AUI::ControlGetValue(list), 2, "Fokus neben der Auswahl") : MenuKey() : CheckMenu("CM", 0, 2, "2", name$ + "dann wählt die Menütaste ihn")
  AUI::ListSetMultiSelect(list, 0)

  ; --- Die Zeile bleibt dieselbe ---

  RightOn(2) : Fresh() : AUI::ListInsert(list, 0, "9") : CheckQuad(AUI::ListMenuRow(list), 3, name$ + "davor eingefügt") : AUI::ListInsert(list, 3, "8") : CheckQuad(AUI::ListMenuRow(list), 4, "genau dort eingefügt") : AUI::ListInsert(list, 5, "7") : AUI::ListAdd(list, "6") : CheckQuad(AUI::ListMenuRow(list), 4, "dahinter")
  AUI::ListRemove(list, 5) : CheckQuad(AUI::ListMenuRow(list), 4, "dahinter entfernt") : AUI::ListRemove(list, 0) : CheckQuad(AUI::ListMenuRow(list), 3, "davor entfernt") : AUI::ListSetText(list, 3, "2") : CheckQuad(AUI::ListMenuRow(list), 3, "anderer Text")
  If k
    AUI::TableSort(list, 0, 1) : CheckQuad(AUI::ListGetData(list, AUI::ListMenuRow(list)), 2, "absteigend sortiert") : AUI::TableSort(list, 0, 0) : CheckQuad(AUI::ListGetData(list, AUI::ListMenuRow(list)), 2, "aufsteigend sortiert") : CheckQuad(AUI::ListMenuRow(list), 2, "an der richtigen Stelle")
  EndIf
  AUI::ListRemove(list, AUI::ListMenuRow(list)) : CheckQuad(AUI::ListMenuRow(list), -1, "selbst entfernt") : If k : AUI::TableSort(list, 0, 1) : CheckQuad(AUI::ListMenuRow(list), -1, "ohne Zeile sortiert") : EndIf
  RightOn(1) : AUI::ListClear(list) : CheckMenu("CM", 0, -1, "", name$ + "zwischen Klick und Ereignis geleert") : MenuKey() : CheckMenu("M", 0, -1, "", name$ + "leer mit der Tastatur") : RightClick(60, 100) : CheckMenu("M", 0, -1, "", name$ + "leer mit der Maus")
  AUI::ListAdd(list, "1") : AUI::ControlSetValue(list, 0) : MenuKey() : AUI::ListRemove(list, 0) : CheckMenu("M", 0, -1, "", name$ + "Zeile weg") : CheckBelow("wenn die Zeile fehlt unter der Liste")

  ; --- Das Menü ---

  AUI::ObjectFree(list) : Make(view, k, 40) : AUI::ListEnableMenu(list, 1)
  RightClick(150, RowY(3)) : Fresh() : CheckPlace(150, RowY(3), RowY(3), "an der Maus") : CheckBelow("danach unter der Liste")
  RightOn(2) : Fresh() : AUI::MenuShow(menu, list) : PostMessage_(window, #WM_LBUTTONDOWN, 0, 60 | RowY(4) << 16) : PostMessage_(window, #WM_LBUTTONUP, 0, 60 | RowY(4) << 16) : CheckMenu("C", 0, 2, "4", name$ + "ein Klick auf eine andere Zeile wählt sie gleich") : CheckQuad(Popup(), 0, "und schließt das Menü")
  RightOn(2) : Fresh() : AUI::MenuShow(menu, list) : PostMessage_(window, #WM_RBUTTONDOWN, 0, 60 | RowY(5) << 16) : PostMessage_(window, #WM_RBUTTONUP, 0, 60 | RowY(5) << 16) : CheckMenu("CM", 0, 5, "5", name$ + "ein Rechtsklick auf eine andere meldet sich neu") : CheckPlace(60, RowY(5), RowY(5), "an der neuen Stelle")
  AUI::MenuShow(menu, list) : MenuKey() : CheckMenu("", 0, 5, "5", name$ + "bei offenem Menü kommt keine Meldung") : If Popup() : CloseMenu() : EndIf
  RightOn(2) : Fresh() : AUI::MenuShow(menu, list) : PostMessage_(GetFocus_(), #WM_KEYDOWN, #VK_DOWN, 1) : PostMessage_(GetFocus_(), #WM_KEYDOWN, #VK_RETURN, 1) : Pump() : CheckEvents(1, AUI::#Event_Click, item, name$ + "Eintrag gewählt") : CheckQuad(AUI::ViewGetFocus(view), list, "danach hat die Liste den Fokus") : CheckQuad(AUI::ListMenuRow(list), 2, "und die Zeile gilt noch")
  RightClick(150, RowY(3)) : Fresh() : AUI::ListEnableMenu(list, 1) : CheckBelow("neu eingeschaltet vergisst die Stelle") : RightClick(150, RowY(3)) : Fresh() : AUI::MenuShow(menu, button) : AUI::TestBox(button, @box) : detail$ = Misplaced(box\left, box\top, box\bottom) : Check(Bool(detail$ = ""), "andere Controls wie bisher", detail$) : CloseMenu()
  AUI::ListEnableMenu(list, 0) : RightOn(1) : CheckMenu("", 1, 3, "3", name$ + "ausgeschaltet") : AUI::ListEnableMenu(list, 1)

  ; Gescrollt: Die Tastatur holt die Zeile zurück, scrollt das Programm danach, klemmt das Menü am Rand der Liste
  AUI::ControlSetValue(list, 0) : AUI::TestScroll(list, 500) : CheckQuad(AUI::TestList(list, 0), 500, "gescrollt") : MenuKey() : CheckMenu("M", 0, 0, "0", name$ + "Zeile außerhalb") : CheckQuad(AUI::TestList(list, 0), 0, "ist wieder zu sehen") : CheckPlace(10, RowTop(0), RowTop(1), "unter ihr")
  AUI::TestBox(list, @box) : MenuKey() : AUI::TestScroll(list, 500) : CheckPlace(box\left, box\top, box\top, "am oberen Rand") : AUI::TestScroll(list, 0) : AUI::ControlSetValue(list, 1) : AUI::ControlSetValue(list, 30) : MenuKey() : AUI::TestScroll(list, 0) : CheckPlace(box\left, box\bottom, box\bottom, "am unteren Rand")
  Fresh() : RightClick(box\right - 6, 150) : CheckMenu("", 1, 30, "30", name$ + "Bildlaufleiste wie bisher")
  AUI::TestScroll(list, 13) : RightOn(4) : CheckMenu("CM", 0, 4, "4", name$ + "bei halb gescrollten Zeilen")
  AUI::ObjectFree(list)

  ; Jede Skalierung, jeder Zoom, auch in einem Scrollbereich
  ok = #True : detail$ = "" : area = AUI::ScrollAreaCreate(view, 0, 0, 500, 350)
  For j = 0 To 1
    If j : Make(area, k, 9) : AUI::ButtonCreate(area, 0, 900, 50, 30, "unten") : Else : Make(view, k, 9) : EndIf : AUI::ListEnableMenu(list, 1)
    For i = 0 To 19
      count = Val(StringField("96,120,144,192", i / 5 + 1, ",")) : row = Val(StringField("25,85,100,150,400", i % 5 + 1, ","))
      AUI::TestSetDpi(view, count) : AUI::ViewSetZoom(view, row) : Dpi = count * row : If j : AUI::ControlSetValue(area, 7) : EndIf : AUI::ControlSetValue(list, -1) : Fresh()
      AUI::TestBox(list, @box) : RightClick(box\left + 10, RowY(1)) : Gather() : value = RowY(1) : If ok And (AUI::ListMenuRow(list) <> 1 Or Menus <> 1) : ok = #False : detail$ = "Zeile " + Str(AUI::ListMenuRow(list)) : EndIf : AUI::MenuShow(menu, list) : If ok : detail$ = Misplaced(box\left + 10, value, value) : EndIf : CloseMenu()
      If detail$ = "" : MenuKey() : AUI::TestBox(list, @box) : AUI::MenuShow(menu, list) : detail$ = Misplaced(box\left, RowTop(1), RowTop(2)) : CloseMenu() : EndIf
      If detail$ : ok = #False : detail$ = ": " + Str(count) + " DPI, Zoom " + Str(row) + ", " + Str(j) + ": " + detail$ : Break 2 : EndIf
    Next
    AUI::ObjectFree(list)
  Next : Check(ok, name$ + "an der Maus und unter der Zeile bei 96 bis 192 DPI und Zoom 25 bis 400 %", detail$)
  AUI::ObjectFree(area) : AUI::TestSetDpi(view, 96) : AUI::ViewSetZoom(view, 100) : Dpi = 9600

  ; --- Freigaben ---

  For j = 1 To 3 ; beim ersten Mal entstehen noch Schriften und Zeichenflächen, die bleiben
    If j = 2 : before = AUI::TestCounter(0) : EndIf
    Make(view, k, 5) : AUI::ListEnableMenu(list, 1) : Fresh()
    RightOn(1) : AUI::ObjectFree(list) : Gather() : Check(Bool(Order$ = "CM" And From = list), name$ + "Liste schon frei", Order$) : CheckQuad(AUI::ListMenuRow(list), -1, "dann keine Zeile") : CheckQuad(AUI::MenuShow(menu, list), 0, "MenuShow mit ihr") : CheckError(AUI::#ErrorCode_InvalidHandle, "MenuShow mit ihr")
    Make(view, k, 5) : AUI::ListEnableMenu(list, 1) : RightOn(1) : Gather() : AUI::MenuShow(menu, list) : Check(Popup(), "Menü an der Liste") : AUI::ObjectFree(list) : Gather() : CheckQuad(Popup(), 0, "geht mit ihr zu")
    Make(view, k, 5) : AUI::ListEnableMenu(list, 1) : SetFocus_(WindowID(0)) : Fresh() : Doomed = list : RightOn(1) : Gather() : CheckQuad(Doomed, 0, "beim Wechsel des Fokus freigegeben") : CheckQuad(Menus, 0, "dann kommt nichts")
  Next : CheckQuad(AUI::TestCounter(0), before, name$ + "kein Leck")
Next

; --- Zufall gegen ein Modell ---

RandomSeed(2912)
For k = 0 To 1
  Make(view, k, 7) : AUI::ControlFocus(list) : Fresh() : wants = 0 : multi = 0 : count = 7 : ok = #True : detail$ = ""
  Define Dim on(6) : value = -1 : j = -1 ; gewählte Zeilen, Fokus, letzte Zeile mit Kontextmenü
  For i = 0 To 6 : on(i) = 0 : Next
  For i = 1 To 800
    row = Random(6)
    Select Random(7)
      Case 0 : wants = Random(1) : AUI::ListEnableMenu(list, wants) : Continue
      Case 1
        If multi = 0 : multi = 1 : AUI::ListSetMultiSelect(list, 1) : EndIf : Continue
      Case 2
        If multi : on(row) = Random(1) : AUI::ListSelect(list, row, on(row)) : value = AUI::ControlGetValue(list) : EndIf : Fresh() : Continue
      Case 3
        AUI::ControlSetValue(list, row) : value = row : For area = 0 To 6 : on(area) = Bool(area = row) : Next : Fresh() : Continue
      Case 4 : row = value : MenuKey() ; Tastatur
      Default : RightOn(row)
    EndSelect
    events$ = ""
    If wants
      j = row : events$ = "M"
      If row >= 0 And on(row) = 0 : events$ = "CM" : For area = 0 To 6 : on(area) = Bool(area = row) : Next : EndIf
      If row >= 0 : value = row : EndIf
    EndIf
    expected$ = "" : For area = 0 To 6 : If on(area) : expected$ + Str(area) + " " : EndIf : Next : expected$ = Trim(expected$)
    Gather()
    If Order$ <> events$ Or Asked <> 1 - wants Or AUI::ListMenuRow(list) <> j Or Chosen(list) <> expected$ Or AUI::ControlGetValue(list) <> value
      ok = #False : detail$ = ": Schritt " + Str(i) + ", " + Order$ + " statt " + events$ + ", " + Str(Asked) + " Nachrichten, Zeile " + Str(AUI::ListMenuRow(list)) + " statt " + Str(j) + ", gewählt " + Chosen(list) + " statt " + expected$ + ", Fokus " + Str(AUI::ControlGetValue(list)) + " statt " + Str(value) : Break
    EndIf
    Fresh()
  Next : Check(ok, "800 zufällige Schritte gleich Modell, " + Str(k), detail$)
  If k = 0 : AUI::ObjectFree(list) : EndIf
Next

AUI::ListEnableMenu(list, 1) : RightOn(0) : AUI::ObjectFree(view) : Gather() : CheckQuad(AUI::MenuShow(menu, From), 0, "die View ist schon frei")
CheckQuad(AUI::Shutdown(), 0, "Shutdown ohne Leck")
CheckMask("ListEnableMenu", 0, "ListEnableMenu hält die ABI ein") : CheckMask("ListMenuRow", 0, "ListMenuRow hält die ABI ein")
TestEnd()
