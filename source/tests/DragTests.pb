; DragTests.pb - prüft Drag-and-drop: Ziele, Stellen, Hervorhebung, Scrollen am Rand, Quellen und alles, was dabei
; schiefgehen kann
;
; OLE selbst zieht nur mit echter Maus. Der Test ruft deshalb IDropTarget der View so auf wie OLE und ersetzt für
; DragStart die Funktion DoDragDrop. Fremde Daten kommen aus einem eigenen IDataObject, das sich auch falsch verhält.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#Copy = 1 : #Move = 2 : #Link = 4
#MK_L = 1 : #MK_R = 2 : #MK_Shift = 4 : #MK_Ctrl = 8
#NoFormat = $80040064

Interface DropTarget Extends IUnknown
  DragEnter.l(*data, keys.l, point.q, *effect)
  DragOver.l(keys.l, point.q, *effect)
  DragLeave.l()
  Drop.l(*data, keys.l, point.q, *effect)
EndInterface

Interface DropSource Extends IUnknown
  QueryContinueDrag.l(escape.l, keys.l)
  GiveFeedback.l(effect.l)
EndInterface

Interface DataObject Extends IUnknown
  GetData.l(*format, *medium)
  GetDataHere.l(*format, *medium)
  QueryGetData.l(*format)
  GetCanonicalFormatEtc.l(*format, *result)
  SetData.l(*format, *medium, release.l)
  EnumFormatEtc.l(direction.l, *result)
  DAdvise.l(*format, flags.l, *sink, *id)
  DUnadvise.l(id.l)
  EnumDAdvise.l(*result)
EndInterface

Interface EnumFormat Extends IUnknown
  Next.l(count.l, *format, *fetched)
EndInterface

Structure Format
  id.w : pad.w[3] : *device : aspect.l : index.l : medium.l : pad2.l
EndStructure

Structure Medium
  type.l : pad.l : handle.i : *release
EndStructure

Structure Mark ; drg_mark und alles dahinter
  mark.RECT : line.RECT : over.i : view.i : offer.l : format.l : action.l : index.l
EndStructure

Import "kernel32.lib"
  RtlZeroMemory_(*memory, size.i) As "RtlZeroMemory"
EndImport


Global *Mark.Mark, *Table, Effect.l
Global ForeignText$, ForeignFiles$, ForeignMode, ForeignFree, ForeignCalls, Foreign ; Zeiger auf die Tabelle
Global Dim ForeignTable(11)
Global DragMode, DragX, DragY, DragKeys, DragAllowed, DragResult, DragLog$, DragCalls, DragFree, KeptData.DataObject
Global Drops, LastDrop, LastDropWindow, Drags, LastDrag, OtherEvents, ThreadResult

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + ReplaceString(is$, #LF$, "|") + " statt " + ReplaceString(expected$, #LF$, "|"))
EndProcedure

; --- Eine fremde Datenquelle ---

Procedure.l ForeignQuery(*this, *iid, *result.Integer)
  *result\i = 0 : ProcedureReturn #E_NOINTERFACE
EndProcedure
Procedure.l ForeignRef(*this)
  ProcedureReturn 2
EndProcedure

Procedure.l ForeignHas(*this, *format.Format)
  If *format\medium & 1 = 0 Or *format\aspect <> 1 Or *format\index <> -1 : ProcedureReturn #E_INVALIDARG : EndIf
  If *format\id = #CF_UNICODETEXT And ForeignText$ : ProcedureReturn 0 : EndIf
  If *format\id = #CF_HDROP And ForeignFiles$ : ProcedureReturn 0 : EndIf
  ProcedureReturn #NoFormat
EndProcedure

Procedure.l ForeignGet(*this, *format.Format, *medium.Medium)
  Protected handle, *memory, size, i, *char.Unicode
  ForeignCalls + 1
  If ForeignFree : AUI::ObjectFree(ForeignFree) : ForeignFree = 0 : EndIf
  Select ForeignMode
    Case 1 : ProcedureReturn #E_FAIL
    Case 2 : *medium\type = 4 : *medium\handle = 0 : ProcedureReturn 0 ; TYMED_ISTREAM
    Case 3 : *medium\type = 1 : *medium\handle = 0 : ProcedureReturn 0
    Case 4 : *medium\type = 1 : *medium\handle = GlobalAlloc_(#GMEM_MOVEABLE, 7) : *memory = GlobalLock_(*medium\handle) : FillMemory(*memory, 7, 'A') : PokeU(*memory, 'x') : PokeU(*memory + 2, 'y') : PokeU(*memory + 4, 'z') : GlobalUnlock_(*medium\handle) : ProcedureReturn 0 ; ohne Null am Ende
    Case 5 : ThreadResult = AUI::Shutdown() + 100 * AUI::LastError()
  EndSelect
  If *format\id = #CF_UNICODETEXT
    size = StringByteLength(ForeignText$) + 2 : handle = GlobalAlloc_(#GMEM_MOVEABLE | #GMEM_ZEROINIT, size) : *memory = GlobalLock_(handle) : CopyMemory(@ForeignText$, *memory, size)
  Else
    size = 20 + StringByteLength(ForeignFiles$) + 4 : handle = GlobalAlloc_(#GMEM_MOVEABLE | #GMEM_ZEROINIT, size) : *memory = GlobalLock_(handle)
    PokeL(*memory, 20) : PokeL(*memory + 16, 1) : CopyMemory(@ForeignFiles$, *memory + 20, size - 24)
    For i = 0 To Len(ForeignFiles$) - 1 : *char = *memory + 20 + i * 2 : If *char\u = 10 : *char\u = 0 : EndIf : Next
  EndIf
  GlobalUnlock_(handle) : *medium\type = 1 : *medium\handle = handle : *medium\release = 0
  ProcedureReturn 0
EndProcedure

Procedure.l ForeignNothing(*this)
  ProcedureReturn #E_NOTIMPL
EndProcedure

; --- Hilfen ---

Procedure.q At(x, y)
  Protected point.POINT : point\x = x : point\y = y : ClientToScreen_(window, @point) : ProcedureReturn PeekQ(@point)
EndProcedure

Procedure Target()
  ProcedureReturn AUI::TestDrag(view, 0)
EndProcedure

; Zieht die fremden Daten an eine Stelle. Ausgabe: was dort geschähe
Procedure Enter(x, y, keys = #MK_L, allowed = #Copy | #Move | #Link)
  Protected target.DropTarget = Target() : Effect = allowed : target\DragEnter(@Foreign, keys, At(x, y), @Effect) : ProcedureReturn Effect
EndProcedure
Procedure Over(x, y, keys = #MK_L, allowed = #Copy | #Move | #Link)
  Protected target.DropTarget = Target() : Effect = allowed : target\DragOver(keys, At(x, y), @Effect) : ProcedureReturn Effect
EndProcedure
Procedure Leave()
  Protected target.DropTarget = Target() : target\DragLeave()
EndProcedure
Procedure LetGo(x, y, keys = 0, allowed = #Copy | #Move | #Link)
  Protected target.DropTarget = Target() : Effect = allowed : target\Drop(@Foreign, keys, At(x, y), @Effect) : ProcedureReturn Effect
EndProcedure
Procedure Whole(x, y, keys = 0, allowed = #Copy | #Move | #Link)
  Enter(x, y, keys | #MK_L, allowed) : ProcedureReturn LetGo(x, y, keys, allowed)
EndProcedure

Procedure Collect()
  Protected event, idle, message.MSG
  Drops = 0 : LastDrop = 0 : Drags = 0 : LastDrag = 0 : OtherEvents = 0
  While idle < 3
    event = WindowEvent()
    If event = AUI::#Event
      Select EventType()
        Case AUI::#Event_Drop : Drops + 1 : LastDrop = EventData() : LastDropWindow = EventWindow()
        Case AUI::#Event_Drag : Drags + 1 : LastDrag = EventData()
        Default : OtherEvents + 1
      EndSelect
    EndIf
    If event Or PeekMessage_(@message, 0, 0, 0, #PM_NOREMOVE) : idle = 0 : Else : idle + 1 : EndIf
  Wend
EndProcedure

Procedure CheckDrop(target, text$, format, action, index, name$)
  Collect()
  Check(Bool(Drops = Bool(target) And (target = 0 Or (LastDrop = target And LastDropWindow = 0))), name$, ": " + Str(Drops) + " Ereignisse von " + Str(LastDrop) + " statt " + Str(target))
  If target : CheckText(AUI::DropText() + "," + Str(AUI::DropFormat()) + "," + Str(AUI::DropAction()) + "," + Str(AUI::DropIndex()), text$ + "," + Str(format) + "," + Str(action) + "," + Str(index), name$ + ", Daten") : EndIf
EndProcedure

; Was der Thread über die Maustaste weiß, und mit real, wie sie wirklich steht: 1 = unten, 2 = oben
Procedure MouseKey(down, real = 1)
  Protected Dim state.a(255) : GetKeyboardState_(@state(0)) : state(#VK_LBUTTON) = down * $80 : SetKeyboardState_(@state(0)) : PokeL(AUI::TestDrag(0, 3), real)
EndProcedure

Procedure.s Lines(list)
  Protected i, text$ : For i = 0 To AUI::ListCount(list) - 1 : If AUI::ListIsSelected(list, i) : text$ + Str(i) + " " : EndIf : Next : ProcedureReturn RTrim(text$)
EndProcedure

Procedure ForeignThread(control)
  ThreadResult = AUI::DropEnable(control, 1) + AUI::DragEnable(control, 1) + AUI::DragStart(control, 1, "x", 1) + AUI::DropFormat() + AUI::DropIndex() + 1 + Len(AUI::DropText())
EndProcedure

; Steht an Stelle von DoDragDrop und spielt den Benutzer
Procedure.l FakeDrag(*data.DataObject, *source.DropSource, allowed.l, *effect.Long)
  Protected target.DropTarget, result.l, other, format.Format, medium.Medium
  DragCalls + 1 : DragAllowed = allowed : DragLog$ = "" : Effect = allowed
  Select DragMode
    Case 0 ; ablegen bei DragX, DragY
      DragLog$ + Hex(*source\QueryContinueDrag(0, #MK_L)) + " " + Hex(*source\GiveFeedback(1)) + " "
      target = Target() : target\DragEnter(*data, DragKeys | #MK_L, At(DragX, DragY), @Effect) : Effect = allowed : target\DragOver(DragKeys | #MK_L, At(DragX, DragY), @Effect)
      result = *source\QueryContinueDrag(0, 0) : DragLog$ + Hex(result, #PB_Long) : If Effect = 0 : target\DragLeave() : ProcedureReturn result : EndIf
      Effect = allowed : target\Drop(*data, DragKeys, At(DragX, DragY), @Effect) : *effect\l = Effect : ProcedureReturn result
    Case 1 : target = Target() : target\DragEnter(*data, #MK_L, At(DragX, DragY), @Effect) : result = *source\QueryContinueDrag(1, #MK_L) : target\DragLeave() : ProcedureReturn result
    Case 2 : ProcedureReturn *source\QueryContinueDrag(0, #MK_L | #MK_R)
    Case 3 ; die Quelle verschwindet
      target = Target() : target\DragEnter(*data, #MK_L, At(DragX, DragY), @Effect) : AUI::ObjectFree(DragFree) : ProcedureReturn *source\QueryContinueDrag(0, #MK_L)
    Case 4 : ProcedureReturn #E_FAIL
    Case 5 : *effect\l = DragResult : ProcedureReturn $40100 ; ein anderes Programm nimmt es
    Case 6 : other = AUI::DragStart(DragFree, 1, "innen", 3) : DragLog$ = Str(other) + " " + Str(AUI::LastError()) + " " + Str(AUI::Shutdown()) + " " + Str(AUI::LastError()) : ProcedureReturn $40101
    Case 7 : *data\AddRef() : KeptData = *data : ProcedureReturn $40101
    Case 8 : target = Target() : target\DragEnter(*data, #MK_L, At(DragX, DragY), @Effect) : AUI::ObjectFree(view) : *effect\l = 0 : ProcedureReturn *source\QueryContinueDrag(0, #MK_L)
  EndSelect
EndProcedure

Define i, j, k, n, x, y, ok, before, thread, list, multi, table, field, editor, area, page, tabs, button, label, picture, group, combo, inner, number, second, detail$, a$, box.RECT, target.DropTarget, format.Format, medium.Medium, canonical.Format, enum.EnumFormat, source.DropSource, *memory, points, custom
For i = 0 To 11 : ForeignTable(i) = @ForeignNothing() : Next : ForeignTable(0) = @ForeignQuery() : ForeignTable(1) = @ForeignRef() : ForeignTable(2) = @ForeignRef() : ForeignTable(3) = @ForeignGet() : ForeignTable(5) = @ForeignHas()
Foreign = @ForeignTable(0)

; --- Fehler ---

OpenTestWindow(0, #W, #H)
CheckQuad(AUI::DropEnable(0, 1) + AUI::DragEnable(0, 1) + AUI::DragStart(0, 1, "", 1) + AUI::DropFormat() + AUI::DropAction() + AUI::DropSource() + AUI::DropX() + AUI::DropY() + Len(AUI::DropText()), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init") : CheckQuad(AUI::DropIndex(), -1, "Stelle ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
AUI::DropEnable(4711, 1) : CheckError(AUI::#ErrorCode_InvalidHandle, "Ziel: kein Handle") : AUI::DragEnable(4711, 1) : CheckError(AUI::#ErrorCode_InvalidHandle, "Quelle: kein Handle") : CheckQuad(AUI::DragStart(4711, 1, "x", 1), 0, "Ziehen: kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "Ziehen: kein Handle")
i = AUI::RowCreate(view, 0) : CheckQuad(AUI::DropEnable(i, 1), 0, "Zeile als Ziel") : AUI::ObjectFree(i)
button = AUI::ButtonCreate(view, 0, 0, 10, 10, "") : CheckQuad(AUI::DragEnable(button, 1), 0, "Button als Quelle") : CheckError(AUI::#ErrorCode_WrongType, "Button als Quelle") : CheckQuad(AUI::DragEnable(view, 1), 0, "View als Quelle") : CheckError(AUI::#ErrorCode_WrongType, "View als Quelle")
i = AUI::MenuCreate(view) : CheckQuad(AUI::DropEnable(i, 1), 0, "Menü als Ziel") : CheckError(AUI::#ErrorCode_WrongType, "Menü als Ziel") : AUI::ObjectFree(i)
CheckQuad(AUI::DropFormat() + AUI::DropAction() + AUI::DropSource() + AUI::DropX() + AUI::DropY(), 0, "noch nichts abgelegt") : CheckError(0, "noch nichts abgelegt") : CheckQuad(AUI::DropIndex(), -1, "noch keine Stelle") : CheckText(AUI::DropText(), "", "noch kein Text")
thread = CreateThread(@ForeignThread(), button) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "nicht aus einem anderen Thread") : AUI::ObjectFree(button)
*Mark = AUI::TestDrag(0, 2) : *Table = AUI::TestDrag(0, 1) : Check(Bool(PeekI(*Table) And PeekI(*Table + 24)), "OLE ist geladen")

; --- Anmelden ---

button = AUI::ButtonCreate(view, 500, 10, 100, 40, "Ziel") : CheckQuad(Target(), 0, "am Anfang kein Ziel") : CheckQuad(GetProp_(window, "OleDropTargetInterface"), 0, "auch nicht bei Windows")
CheckQuad(AUI::DropEnable(button, AUI::#Drop_Text), 1, "Ziel") : Check(Bool(Target() And GetProp_(window, "OleDropTargetInterface")), "bei Windows angemeldet") : before = Target() : AUI::DropEnable(view, AUI::#Drop_Files) : CheckQuad(Target(), before, "nur einmal")
AUI::DropEnable(button, 0) : CheckQuad(Target(), before, "die View bleibt Ziel") : CheckQuad(AUI::DropEnable(view, 8), 1, "unbekanntes Format zählt wie keines") : CheckQuad(Target(), 0, "das letzte meldet ab") : CheckQuad(GetProp_(window, "OleDropTargetInterface"), 0, "auch bei Windows") : CheckQuad(AUI::TestCounter(3), 0, "und kein Objekt bleibt")

; --- Ziel und Aktion ---

AUI::DropEnable(button, AUI::#Drop_Text) : ForeignText$ = "Grüße" + #LF$ + "zwei" : ForeignFiles$ = ""
CheckQuad(Enter(20, 20), 0, "neben dem Ziel") : CheckQuad(*Mark\over, 0, "nichts hervorgehoben") : CheckQuad(Over(550, 30), #Copy, "über dem Ziel") : CheckQuad(*Mark\over, button, "hervorgehoben")
Shot() : CheckPixel(500, 10, #Accent, "Rahmen links oben") : CheckPixel(599, 49, #Accent, "Rahmen rechts unten") : CheckPixel(501, 30, #Accent, "zwei Pixel dick") : Check(Bool(Pixel(502, 30) <> #Accent And Pixel(499, 30) <> #Accent), "nicht mehr") : Check(Bool(Pixel(500, 51) <> #Accent And Pixel(599, 51) <> #Accent And Pixel(500, 8) <> #Accent), "auch nicht darunter oder darüber")
Over(20, 20) : Shot() : Check(Bool(Pixel(500, 30) <> #Accent), "daneben ist er wieder weg") : Over(550, 30) : Leave() : Shot() : Check(Bool(Pixel(500, 30) <> #Accent), "nach dem Verlassen auch") : CheckQuad(*Mark\over, 0, "vergessen") : CheckDrop(0, "", 0, 0, 0, "bis hierher kein Ereignis")
CheckQuad(Whole(550, 35), #Copy, "abgelegt") : CheckDrop(button, "Grüße" + #LF$ + "zwei", 1, #Copy, -1, "abgelegt") : CheckQuad(AUI::DropX() * 1000 + AUI::DropY(), 50025, "Stelle im Control") : CheckQuad(AUI::DropSource(), 0, "von außen") : CheckQuad(*Mark\over, 0, "danach nichts hervorgehoben") : CheckText(AUI::DropText(), "Grüße" + #LF$ + "zwei", "der Text bleibt")
CheckQuad(Whole(20, 20), 0, "daneben abgelegt") : CheckDrop(0, "", 0, 0, 0, "daneben abgelegt") : CheckText(AUI::DropText(), "Grüße" + #LF$ + "zwei", "auch dann bleibt er")
CheckQuad(Whole(550, 30, #MK_Shift), #Move, "mit Umschalt") : CheckQuad(AUI::DropAction(), #Move, "mit Umschalt") : CheckQuad(Whole(550, 30, #MK_Ctrl | #MK_Shift), #Copy, "Strg geht vor") : CheckQuad(Whole(550, 30, #MK_Shift, #Copy), #Copy, "Verschieben ist nicht erlaubt") : CheckQuad(Whole(550, 30, #MK_Ctrl, #Move), #Move, "Kopieren ist nicht erlaubt")
CheckQuad(Whole(550, 30, 0, #Link), #Link, "nur Verknüpfen") : CheckQuad(AUI::DropAction(), #Copy, "zählt als Kopieren") : CheckQuad(Whole(550, 30, 0, 0), 0, "nichts ist erlaubt") : CheckQuad(Whole(550, 30, 0, 8), 0, "nur Unbekanntes") : Collect()
AUI::ControlEnable(button, 0) : CheckQuad(Enter(550, 30), 0, "gesperrt") : AUI::DropEnable(view, 1) : CheckQuad(Over(550, 30), 0, "gesperrt gibt es nicht nach hinten weiter") : AUI::ControlEnable(button, 1) : AUI::ControlShow(button, 0) : Over(550, 30) : CheckQuad(*Mark\over, view, "versteckt schon") : AUI::ControlShow(button, 1) : Over(550, 30) : CheckQuad(*Mark\over, button, "wieder da") : Leave()
EnableWindow_(WindowID(0), 0) : CheckQuad(Enter(550, 30), 0, "Fenster gesperrt, zum Beispiel hinter einem Dialog") : EnableWindow_(WindowID(0), 1) : Leave()
; Dateien
ForeignFiles$ = "C:\eins.txt" + #LF$ + "D:\zwei drei" + #LF$ + "\\server\vier.ä" : CheckQuad(Whole(550, 30), #Copy, "der Button nimmt den Text") : CheckDrop(button, ForeignText$, 1, #Copy, -1, "der Button nimmt den Text")
AUI::DropEnable(button, 3) : CheckQuad(Whole(550, 30, #MK_Shift), #Copy, "Dateien gehen vor und werden nur kopiert") : CheckDrop(button, ForeignFiles$, 2, #Copy, -1, "Dateien") : CheckQuad(Whole(550, 30, 0, #Move), 0, "nur Verschieben: lieber nicht") : ForeignText$ = "" : AUI::DropEnable(button, 1) : AUI::DropEnable(view, 2) : Whole(550, 30) : CheckDrop(view, ForeignFiles$, 2, #Copy, -1, "was der Button nicht nimmt, nimmt die View") : CheckQuad(AUI::DropX() * 1000 + AUI::DropY(), 550030, "Stelle in der View")
ForeignFiles$ = "C:\allein" : Whole(5, 5) : CheckDrop(view, "C:\allein", 2, #Copy, -1, "eine Datei") : Enter(5, 5) : Shot() : CheckPixel(0, 300, #Accent, "Rahmen um die View") : CheckPixel(#Wide - 1, 300, #Accent, "auch rechts") : Leave()
ForeignFiles$ = "" : CheckQuad(Enter(5, 5), 0, "weder Text noch Dateien") : Leave() : AUI::DropEnable(view, 0) : AUI::DropEnable(button, AUI::#Drop_Private) : ForeignText$ = "x" : CheckQuad(Enter(550, 30), 0, "private Daten kommen nie von außen") : Leave() : AUI::DropEnable(button, 1)

; --- Stellen in Listen, Tabellen und Texten ---

list = AUI::ListCreate(view, 10, 10, 200, 200) : AUI::DropEnable(list, 1) : ok = #True ; Zeilen zu 28 ab 12
Enter(50, 100) : CheckQuad(*Mark\index, 0, "leere Liste") : For i = 0 To 2 : AUI::ListAdd(list, Str(i)) : Next
For y = 11 To 208 : Over(50, y) : n = (y - 12 + 14) / 28 : If n > 3 : n = 3 : EndIf : If *Mark\index <> n Or *Mark\line\bottom - *Mark\line\top <> 2 Or *Mark\line\top < 12 Or Abs(*Mark\line\top + 1 - 12 - n * 28) > 1 : ok = #False : detail$ = " bei " + Str(y) + ": " + Str(*Mark\index) + Edges(*Mark\line) : Break : EndIf : Next : Check(ok, "jede Höhe trifft die richtige Lücke", detail$)
Over(50, 40) : Shot() : CheckPixel(100, 40, #Accent, "Strich zwischen den Zeilen") : Check(Bool(Pixel(100, 42) <> #Accent And Pixel(100, 37) <> #Accent), "nur dort") : Whole(50, 60) : CheckDrop(list, "x", 1, #Copy, 2, "Liste") : CheckQuad(AUI::ListCount(list), 3, "einfügen muss das Programm")
For i = 3 To 99 : AUI::ListAdd(list, Str(i)) : Next : AUI::TestScroll(list, 40) : Enter(50, 100) : CheckQuad(*Mark\index, (88 + 40 + 14) / 28, "gescrollt") : Leave()
table = AUI::TableCreate(view, 220, 10, 200, 200) : AUI::TableAddColumn(table, "A", 300, 0) : AUI::DropEnable(table, 1) : For i = 0 To 2 : AUI::ListAdd(table, Str(i)) : Next
Enter(300, 15) : CheckQuad(*Mark\index, 0, "Tabelle, Überschrift") : y = *Mark\line\top : Over(300, y + 20) : CheckQuad(*Mark\index, 1, "erste Zeile, untere Hälfte") : Over(300, 205) : CheckQuad(*Mark\index, 3, "unter den Zeilen") : CheckQuad(*Mark\line\top, y + 3 * 28 - 1, "Strich hinter der letzten") : Leave() : AUI::ObjectFree(table)
combo = AUI::ComboCreate(view, 220, 10, 100, 30) : AUI::ListAdd(combo, "a") : AUI::DropEnable(combo, 1) : Whole(240, 20) : CheckDrop(combo, "x", 1, #Copy, -1, "ComboBox hat keine Stelle") : AUI::ObjectFree(combo)
field = AUI::TextFieldCreate(view, 220, 10, 200, 30, "Wort und Text") : AUI::DropEnable(field, 1) : ok = #True : n = -1
For k = 1 To 0 Step -1 : AUI::TextFieldSetFrame(field, k) : n = -1 ; auch ohne Rahmen
For x = 221 To 418 : Enter(x, 25) : i = *Mark\index : Mouse(view, #WM_LBUTTONDOWN, x, 25) : Mouse(view, #WM_LBUTTONUP, x, 25) : AUI::ControlFocus(field) : If i <> AUI::TextFieldSelectionStart(field) And AUI::TextFieldSelectionLength(field) = 0 : ok = #False : detail$ = " bei " + Str(x) + ": " + Str(i) + " statt " + Str(AUI::TextFieldSelectionStart(field)) : EndIf : If i < n : ok = #False : EndIf : n = i : AUI::TextFieldSelect(field, 0, 0) : Delay(0) : Next : Check(Bool(ok And n = 13), "Textfeld: dieselbe Stelle wie ein Klick, Rahmen " + Str(k), detail$)
Over(300, 25) : AUI::TextFieldSelect(field, *Mark\index, 0) : AUI::ControlFocus(field) : Shot() : GetCaretPos_(@box) : Check(Bool(Abs(box\left - *Mark\line\left) <= 1), "der Strich steht dort, wo der Cursor stünde", " " + Str(*Mark\line\left) + " statt " + Str(box\left)) : Check(Bool(*Mark\line\top >= 12 And *Mark\line\top < 20 And *Mark\line\bottom > 30 And *Mark\line\bottom <= 38), "und ist so hoch wie die Zeile", Edges(*Mark\line)) : i = *Mark\index : LetGo(300, 25) : CheckDrop(field, "x", 1, #Copy, i, "Textfeld") : AUI::TextFieldSelect(field, AUI::DropIndex(), 0) : AUI::TextFieldReplace(field, AUI::DropText()) : CheckText(AUI::ControlGetText(field), Left("Wort und Text", i) + "x" + Mid("Wort und Text", i + 1), "so fügt es das Programm ein") : AUI::ControlSetText(field, "Wort und Text")
Next
AUI::TextFieldSetReadOnly(field, 1) : CheckQuad(Enter(300, 25), 0, "nur lesbar") : Leave() : AUI::ObjectFree(field)
number = AUI::NumberFieldCreate(view, 220, 10, 100, 30, 0, 99) : AUI::DropEnable(number, 1) : Whole(230, 25) : CheckDrop(number, "x", 1, #Copy, 0, "Zahlenfeld") : AUI::ObjectFree(number)
editor = AUI::EditorCreate(view, 220, 10, 200, 100, "") : AUI::DropEnable(editor, 1) : Whole(300, 50) : CheckDrop(editor, "x", 1, #Copy, 0, "leerer Editor") : For i = 0 To 30 : a$ + "Zeile " + Str(i) + " mit etwas Text zum Umbrechen" + #LF$ : Next : AUI::ControlSetText(editor, a$) : ok = #True : detail$ = ""
AUI::ControlFocus(editor) : RandomSeed(7)
For j = 1 To 120 : If j = 61 : AUI::TextFieldSetFrame(editor, 0) : EndIf : x = 222 + Random(175) : y = 12 + Random(82) : Enter(x, y) : i = *Mark\index : CopyMemory(*Mark\line, @box, SizeOf(RECT)) : Leave() : Click(x, y) : n = AUI::TextFieldSelectionStart(editor) : k = AUI::TextFieldSelectionLength(editor) : If k = 0 : GetCaretPos_(@points) : If i <> n Or Abs(PeekL(@points) - box\left) > 1 Or Abs(PeekL(@points + 4) - box\top) > 1 : ok = #False : detail$ + " " + Str(x) + "," + Str(y) + ":" + Str(i) + "/" + Str(n) + Edges(@box) + "/" + Str(PeekL(@points)) + "," + Str(PeekL(@points + 4)) : EndIf : EndIf : Next : Check(ok, "Editor: Stelle und Strich wie beim Cursor", detail$) : AUI::TextFieldSetFrame(editor, 1)
ok = #True : For y = 0 To 120 : Enter(300, y) : If (y > 10 And y < 110) And (*Mark\line\top < 11 Or *Mark\line\bottom > 109 Or *Mark\line\bottom <= *Mark\line\top) : ok = #False : detail$ = " bei " + Str(y) + Edges(*Mark\line) : EndIf : Leave() : Next : Check(ok, "Editor: der Strich ist immer zu sehen", detail$) : AUI::ObjectFree(editor)

; --- Bereiche, Scrollen am Rand ---

area = AUI::ScrollAreaCreate(view, 220, 10, 200, 200) : inner = AUI::ListCreate(area, 10, 10, 150, 100) : AUI::ButtonCreate(area, 10, 600, 50, 50, "") : AUI::DropEnable(area, 1) : AUI::DropEnable(inner, 1) : For i = 0 To 9 : AUI::ListAdd(inner, Str(i)) : Next : AUI::ControlSetValue(area, 30)
Whole(400, 100) : CheckDrop(area, "x", 1, #Copy, -1, "Scrollbereich") : CheckQuad(AUI::DropX() * 1000 + AUI::DropY(), 180120, "Stelle im Inhalt") : Enter(250, 60) : CheckQuad(*Mark\over, inner, "die Liste darin geht vor") : CheckQuad(*Mark\mark\top, 10, "der Rahmen bleibt im Bereich") : Over(250, 5) : CheckQuad(Effect, 0, "darüber ist nichts mehr") : Leave() : Collect()
AUI::TestAnimation(-1, 1000) : AUI::ControlSetValue(area, 0) : Enter(400, 205) : Over(400, 205) : CheckQuad(AUI::ControlGetValue(area), 0, "am Rand nicht sofort") : AUI::TestAnimation(-1, 1299) : Over(400, 205) : CheckQuad(AUI::ControlGetValue(area), 0, "nach 299 ms noch nicht") : AUI::TestAnimation(-1, 1300) : Over(400, 205) : CheckQuad(AUI::ControlGetValue(area), 32, "nach 300 ms") : Over(400, 205) : CheckQuad(AUI::ControlGetValue(area), 32, "dann erst wieder") : AUI::TestAnimation(-1, 1360) : Over(400, 205) : CheckQuad(AUI::ControlGetValue(area), 64, "nach 60 ms")
AUI::TestAnimation(-1, 1420) : Over(400, 100) : AUI::TestAnimation(-1, 1500) : Over(400, 205) : CheckQuad(AUI::ControlGetValue(area), 64, "nach der Mitte beginnt das Warten neu") : AUI::TestAnimation(-1, 3000) : Over(400, 12) : CheckQuad(AUI::ControlGetValue(area), 64, "andere Richtung auch") : AUI::TestAnimation(-1, 3300) : Over(400, 12) : CheckQuad(AUI::ControlGetValue(area), 32, "und zurück") : Leave()
AUI::ControlSetValue(area, 0) : AUI::TestAnimation(-1, 5000) : Enter(250, 115) : Over(250, 115) : AUI::TestAnimation(-1, 5300) : Over(250, 115) : Check(Bool(AUI::TestList(inner, 0) > 0 And AUI::ControlGetValue(area) = 0), "zuerst scrollt die Liste") : Leave() : AUI::ObjectFree(area)
AUI::TestAnimation(-1, 10000) : AUI::TestScroll(list, 0) : Enter(50, 205) : k = *Mark\index : For i = 0 To 300 : AUI::TestAnimation(-1, 10300 + i * 60) : Over(50, 205) : Next : CheckQuad(*Mark\index, 100, "bis ans Ende") : Check(Bool(*Mark\line\top > 180), "der Strich ist dort zu sehen", Edges(*Mark\line)) : Leave() : AUI::TestAnimation(-1, 0)
tabs = AUI::TabsCreate(view, 220, 10, 200, 150) : page = AUI::TabsAdd(tabs, "Seite") : AUI::DropEnable(page, 1) : Whole(240, 80) : CheckDrop(page, "x", 1, #Copy, -1, "Seite eines Reiters") : group = AUI::GroupCreate(page, 10, 10, 100, 80, "Rahmen") : AUI::DropEnable(group, 1) : Enter(250, 90) : CheckQuad(*Mark\over, group, "Gruppenrahmen") : AUI::TabsAdd(tabs, "andere") : AUI::ControlSetValue(tabs, 1) : Over(250, 90) : CheckQuad(Effect, 0, "nicht auf einer versteckten Seite") : Leave() : AUI::ObjectFree(tabs)
label = AUI::LabelCreate(view, 220, 10, 100, 30, "Label", 0) : AUI::DropEnable(label, 1) : Whole(230, 20) : CheckDrop(label, "x", 1, #Copy, -1, "Label")

; --- Schlechte Daten und Freigaben ---

AUI::DropEnable(button, 3) : before = AUI::TestCounter(0)
For i = 1 To 3 : ForeignMode = i : CheckQuad(Whole(550, 30), 0, "die Quelle liefert nichts, Art " + Str(i)) : CheckDrop(0, "", 0, 0, 0, "Art " + Str(i)) : Next : CheckText(AUI::DropText(), "x", "das Vorige bleibt")
ForeignMode = 4 : Whole(550, 30) : CheckDrop(button, "xyz", 1, #Copy, -1, "Text ohne Null am Ende") : ForeignMode = 5 : Whole(550, 30) : CheckQuad(ThreadResult, AUI::#ErrorCode_Busy * 100 - 1, "Shutdown mitten im Ablegen") : ForeignMode = 0 : Collect()
AUI::TestFailAlloc(1) : CheckQuad(Whole(550, 30), 0, "kein Speicher für den Text") : AUI::TestFailAlloc(0) : ForeignFiles$ = "a" + #LF$ + "b" : AUI::TestFailAlloc(1) : CheckQuad(Whole(550, 30), 0, "kein Speicher für die Dateien") : AUI::TestFailAlloc(0) : ForeignFiles$ = "" : CheckDrop(0, "", 0, 0, 0, "kein Speicher")
CheckQuad(AUI::TestCounter(0), before, "nichts bleibt liegen") : target = Target() : n = At(550, 30) : AUI::ObjectFree(9) : Effect = 1 : target\DragEnter(@Foreign, 1, n, @Effect) : target\DragOver(1, n, @Effect) : target\Drop(@Foreign, 0, n, @Effect) : CheckError(AUI::#ErrorCode_InvalidHandle, "Ablegen ändert den Fehlercode nicht") : Collect()
Enter(550, 30) : AUI::ObjectFree(button) : Shot() : CheckQuad(Over(550, 30), 0, "das Ziel verschwindet") : Leave() : button = AUI::ButtonCreate(view, 500, 10, 100, 40, "Ziel") : AUI::DropEnable(button, 1) : ForeignFree = button : CheckQuad(Whole(550, 30), 0, "das Ziel verschwindet beim Lesen") : CheckDrop(0, "", 0, 0, 0, "das Ziel verschwindet beim Lesen")
button = AUI::ButtonCreate(view, 500, 10, 100, 40, "Ziel") : AUI::DropEnable(button, 1) : Enter(550, 30) : AUI::DropEnable(button, 0) : CheckQuad(*Mark\over, 0, "kein Ziel mehr, während etwas darüber ist") : AUI::DropEnable(button, 1) : target = Target() : target\AddRef() : Enter(550, 30) : ForeignFree = view : LetGo(550, 30) : CheckQuad(Effect, 0, "die View verschwindet beim Lesen") : Effect = 7 : target\DragOver(1, At(550, 30), @Effect) : CheckQuad(Effect, 0, "danach nimmt sie nichts mehr") : target\DragLeave() : target\Release() : Collect() : CheckQuad(AUI::TestCounter(3), 0, "und ist ganz weg")
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view) : AUI::DropEnable(view, 1) : i = GetProp_(window, "OleDropTargetInterface") : DestroyWindow_(window) : Check(i, "war angemeldet") : CheckQuad(AUI::TestCounter(3), 0, "Windows zerstört das Fenster")

; --- Quelle: Beginn ---

view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
list = AUI::ListCreate(view, 10, 10, 200, 200) : multi = AUI::ListCreate(view, 220, 10, 200, 200) : AUI::ListSetMultiSelect(multi, 1) : For i = 0 To 9 : AUI::ListAdd(list, "Zeile " + Str(i)) : AUI::ListAdd(multi, "Mehr " + Str(i)) : Next
Mouse(view, #WM_LBUTTONDOWN, 50, 20) : Mouse(view, #WM_MOUSEMOVE, 50, 80) : Mouse(view, #WM_LBUTTONUP, 50, 80) : CheckQuad(AUI::ControlGetValue(list), 2, "ohne DragEnable wählt Ziehen") : Collect() : CheckQuad(Drags, 0, "ohne DragEnable")
CheckQuad(AUI::DragEnable(list, 5), 1, "Liste als Quelle") : AUI::DragEnable(multi, 1) : Mouse(view, #WM_LBUTTONDOWN, 50, 20) : Mouse(view, #WM_MOUSEMOVE, 50 + GetSystemMetrics_(68) - 1, 20 - GetSystemMetrics_(69) + 1) : Collect() : CheckQuad(Drags, 0, "wacklige Hand") : Mouse(view, #WM_MOUSEMOVE, 50, 20 + GetSystemMetrics_(69)) : Collect() : Check(Bool(Drags = 1 And LastDrag = list), "ab der Strecke von Windows") : Mouse(view, #WM_MOUSEMOVE, 50, 150) : Mouse(view, #WM_LBUTTONUP, 50, 150) : Collect() : CheckQuad(Drags, 0, "nur einmal") : CheckQuad(AUI::ControlGetValue(list), 0, "gewählt ist, was unter der Maus lag")
Click(250, 20) : k = GetSystemMetrics_(68) : Mouse(view, #WM_LBUTTONDOWN, 250, 100) : Mouse(view, #WM_LBUTTONUP, 250, 100) : CheckText(Lines(multi), "3", "Mehrfachauswahl, Klick") : AUI::ListSelect(multi, 5, 1) : AUI::ListSelect(multi, 6, 1) : Collect()
Mouse(view, #WM_LBUTTONDOWN, 250, 160) : CheckText(Lines(multi), "3 5 6", "auf einer gewählten: noch bleiben alle") : Mouse(view, #WM_MOUSEMOVE, 250 + k, 160) : Collect() : Check(Bool(Drags = 1 And LastDrag = multi And OtherEvents = 0), "alle zusammen ziehen") : Mouse(view, #WM_LBUTTONUP, 250 + k, 160) : CheckText(Lines(multi), "3 5 6", "danach auch")
Mouse(view, #WM_LBUTTONDOWN, 250, 160) : Mouse(view, #WM_LBUTTONUP, 250, 160) : CheckText(Lines(multi), "5", "nur geklickt: diese eine") : Collect() : CheckQuad(OtherEvents, 1, "mit Ereignis") : AUI::ListSelect(multi, 6, 1) : Mouse(view, #WM_LBUTTONDOWN, 250, 160) : ReleaseCapture_() : Mouse(view, #WM_LBUTTONUP, 250, 160) : CheckText(Lines(multi), "5 6", "Abbruch ändert nichts")
Mouse(view, #WM_LBUTTONDOWN, 250, 160) : AUI::ListClear(multi) : Mouse(view, #WM_LBUTTONUP, 250, 160) : CheckQuad(AUI::ListSelectedCount(multi), 0, "inzwischen geleert") : AUI::ListAdd(multi, "a") : Click(250, 20) : Click(250, 20) : Collect() : Check(Bool(OtherEvents >= 2), "der Doppelklick geht noch") : AUI::DragEnable(list, 0) : Mouse(view, #WM_LBUTTONDOWN, 50, 20) : Mouse(view, #WM_MOUSEMOVE, 50, 80) : Mouse(view, #WM_LBUTTONUP, 50, 80) : Collect() : CheckQuad(Drags, 0, "wieder aus")
label = AUI::LabelCreate(view, 500, 100, 100, 30, "Label", 0) : picture = AUI::ImageCreate(view, 500, 150, 50, 50, 0) : table = AUI::TableCreate(view, 10, 220, 200, 100) : AUI::TableAddColumn(table, "A", 90, 0) : AUI::ListAdd(table, "a")
Mouse(view, #WM_LBUTTONDOWN, 520, 110) : Mouse(view, #WM_MOUSEMOVE, 560, 110) : Mouse(view, #WM_LBUTTONUP, 560, 110) : Collect() : CheckQuad(Drags, 0, "Label von sich aus nicht")
For i = 0 To 2 : k = Val(StringField(Str(label) + " " + Str(picture) + " " + Str(table), i + 1, " ")) : CheckQuad(AUI::DragEnable(k, 1), 1, "Quelle " + Str(i)) : AUI::TestBox(k, @box) : x = (box\left + box\right) / 2 - 20 : y = box\top + 20 + 20 * Bool(i = 2) : Mouse(view, #WM_LBUTTONDOWN, x, y) : Mouse(view, #WM_MOUSEMOVE, x + 30, y) : Mouse(view, #WM_LBUTTONUP, x + 30, y) : Collect() : Check(Bool(Drags = 1 And LastDrag = k), "Quelle " + Str(i) + " meldet sich") : AUI::DragEnable(k, 0) : Next
CheckQuad(AUI::TestBox(label, @box) & 8, 8, "Label ohne Ziehen: die Maus geht wieder hindurch") : AUI::DragEnable(table, 1) : Mouse(view, #WM_LBUTTONDOWN, 98, 230) : Mouse(view, #WM_MOUSEMOVE, 150, 230) : Mouse(view, #WM_LBUTTONUP, 150, 230) : Collect() : CheckQuad(Drags, 0, "an der Überschrift zieht man nichts heraus")

; --- Quelle: DragStart ---

PokeI(*Table + 16, @FakeDrag()) : AUI::DropEnable(view, 7) : AUI::DropEnable(list, 7) : MouseKey(0) : CheckQuad(AUI::DragStart(label, 1, "x", 3), 0, "Maustaste ist oben") : CheckError(0, "Maustaste ist oben") : CheckQuad(DragCalls, 0, "dann beginnt nichts")
MouseKey(1, 2) : CheckQuad(AUI::DragStart(label, 1, "x", 3), 0, "das Loslassen ging an ein anderes Fenster") : CheckError(0, "das Loslassen ging an ein anderes Fenster") : CheckQuad(DragCalls, 0, "auch dann beginnt nichts, OLE würde endlos warten") : MouseKey(1)
DragX = 50 : DragY = 45 : CheckQuad(AUI::DragStart(label, 1, "Täxt" + #LF$ + "2", 3), #Move, "ins eigene Programm") : CheckText(DragLog$, "0 40102 40100", "Antworten an OLE") : CheckQuad(DragAllowed, 3, "erlaubt") : CheckQuad(AUI::DropSource(), label, "die Quelle ist gleich bekannt") : CheckDrop(list, "Täxt" + #LF$ + "2", 1, #Move, 1, "im eigenen Programm")
DragKeys = #MK_Ctrl : CheckQuad(AUI::DragStart(view, 4, "geheim", 0), #Copy, "mit Strg, von der View") : CheckQuad(AUI::DropSource(), view, "von der View") : CheckDrop(list, "geheim", 4, #Copy, 1, "private Daten") : DragKeys = 0 : CheckQuad(AUI::DragStart(label, 99, "", 1), #Copy, "nur Kopieren") : CheckQuad(DragAllowed, 1, "nur Kopieren") : CheckDrop(list, "", 1, #Copy, 1, "leerer Text")
CheckQuad(AUI::DragStart(label, 2, #LF$ + "C:\a" + #CRLF$ + #LF$ + "C:\b c" + #LF$, 3), #Move, "Dateien") : CheckDrop(list, "C:\a" + #LF$ + "C:\b c", 2, #Move, 1, "Dateien ohne leere Zeilen") : DragCalls = 0 : CheckQuad(AUI::DragStart(label, 2, #CRLF$, 3), 0, "keine Datei") : CheckError(0, "keine Datei") : CheckQuad(DragCalls, 0, "keine Datei") : CheckText(AUI::DropText(), "C:\a" + #LF$ + "C:\b c", "das Vorige bleibt")
AUI::DropEnable(view, 0) : DragX = 600 : DragY = 600 : CheckQuad(AUI::DragStart(label, 1, "x", 3), 0, "neben jedem Ziel") : CheckQuad(AUI::DropSource() + AUI::DropFormat(), 0, "dann ist nichts abgelegt") : DragX = 50 : DragY = 45 : DragMode = 1 : CheckQuad(AUI::DragStart(label, 1, "x", 3), 0, "Escape") : CheckError(0, "Escape") : CheckQuad(*Mark\over, 0, "Escape räumt auf") : DragMode = 2 : CheckQuad(AUI::DragStart(label, 1, "x", 3), 0, "rechte Taste") : CheckError(0, "rechte Taste")
DragMode = 4 : CheckQuad(AUI::DragStart(label, 1, "x", 3), 0, "OLE scheitert") : CheckError(AUI::#ErrorCode_System, "OLE scheitert") : DragMode = 5 : For i = 0 To 3 : DragResult = PeekL(?Effects + i * 8) : CheckQuad(AUI::DragStart(label, 1, "x", 3), PeekL(?Effects + i * 8 + 4), "fremdes Ziel antwortet " + Str(DragResult)) : Next : CheckQuad(AUI::DropSource(), 0, "das war nicht das eigene Programm")
DragMode = 6 : DragFree = label : AUI::DragStart(label, 1, "x", 3) : CheckText(DragLog$, "0 12 -1 12", "kein zweites Ziehen und kein Shutdown darin") : CheckError(0, "Fehler aus fremdem Code zählen nicht") : DragMode = 3 : DragFree = AUI::LabelCreate(view, 0, 0, 10, 10, "", 0) : CheckQuad(AUI::DragStart(DragFree, 1, "x", 3), 0, "die Quelle verschwindet") : CheckError(0, "die Quelle verschwindet") : CheckQuad(*Mark\over, 0, "und das Ziel ist nicht mehr hervorgehoben") : Collect() : CheckQuad(Drops, 0, "ohne Ereignis")
DragMode = 0 : before = AUI::TestCounter(0) : n = AUI::TestCounter(3) : For i = 1 To 200 : AUI::DragStart(label, 1 + i & 1, "x" + Str(i), 3) : Next : Collect() : CheckQuad(Drops, 200, "200-mal") : CheckText(AUI::DropText(), "x200", "das letzte") : CheckQuad(AUI::TestCounter(3), n, "kein Objekt bleibt übrig") : AUI::TestFailAlloc(1) : CheckQuad(AUI::DragStart(label, 1, "x", 3), 0, "kein Speicher") : CheckError(AUI::#ErrorCode_OutOfMemory, "kein Speicher") : AUI::TestFailAlloc(0)

; --- Das eigene IDataObject, wie es andere Programme sehen ---

DragMode = 7
For j = 0 To 2
  AUI::DragStart(label, 1 << j, StringField("Täxt,C:\a" + #LF$ + "C:\bc,geheim", j + 1, ","), 3) : k = Val(StringField("13,15," + Str(RegisterClipboardFormat_("AsmUI private data")), j + 1, ",")) : a$ = " (" + Str(j) + ")"
  CheckQuad(AUI::TestCounter(3), n + 1, "es lebt weiter" + a$) : RtlZeroMemory_(@format, SizeOf(Format)) : format\id = k : format\aspect = 1 : format\index = -1 : format\medium = 1
  CheckQuad(KeptData\QueryGetData(@format), 0, "hat das Format" + a$) : CheckQuad(KeptData\GetData(@format, @medium), 0, "liefert es" + a$) : *memory = GlobalLock_(medium\handle)
  Select j
    Case 0 : CheckText(PeekS(*memory), "Täxt", "als Text") : *memory + 10
    Case 1 : Check(Bool(PeekL(*memory) = 20 And PeekL(*memory + 16) = 1), "Kopf von DROPFILES") : CheckText(PeekS(*memory + 20) + "+" + PeekS(*memory + 30) + "+" + PeekS(*memory + 42), "C:\a+C:\bc+", "zwei Dateien") : CheckQuad(DragQueryFile_(medium\handle, -1, 0, 0), 2, "Windows sieht zwei")
    Case 2 : CheckText(PeekS(*memory), "geheim", "privat")
  EndSelect
  GlobalUnlock_(medium\handle) : GlobalFree_(medium\handle) : format\medium = 4 : CheckQuad(KeptData\GetData(@format, @medium) & $FFFFFFFF, #NoFormat, "nur als HGLOBAL" + a$) : format\medium = 1 : format\id = 1 : CheckQuad(KeptData\QueryGetData(@format) & $FFFFFFFF, #NoFormat, "kein anderes Format" + a$)
  CheckQuad(KeptData\EnumFormatEtc(1, @enum), 0, "Liste der Formate" + a$) : ok = Bool(enum\Next(1, @format, 0) = 0 And format\id & $FFFF = k) : Check(Bool(ok And enum\Next(1, @format, 0) = 1), "genau eines" + a$) : enum\Release() : If j < 2 : KeptData\Release() : EndIf
Next
CheckQuad(KeptData\EnumFormatEtc(2, @enum) & $FFFFFFFF, #E_NOTIMPL & $FFFFFFFF, "setzen kann man nichts") : CheckQuad(KeptData\SetData(@format, @medium, 0) & $FFFFFFFF, #E_NOTIMPL & $FFFFFFFF, "SetData") : CheckQuad(KeptData\GetDataHere(@format, @medium) & $FFFFFFFF, #E_NOTIMPL & $FFFFFFFF, "GetDataHere") : canonical\device = 1 : CheckQuad(KeptData\GetCanonicalFormatEtc(@format, @canonical), $40130, "GetCanonicalFormatEtc") : CheckQuad(canonical\device, 0, "ohne Gerät") : CheckQuad(KeptData\DAdvise(0, 0, 0, 0) & $FFFFFFFF, $80040003, "DAdvise") : CheckQuad(KeptData\GetData(0, 0) & $FFFFFFFF, #E_INVALIDARG & $FFFFFFFF, "ohne Zeiger")
CheckQuad(KeptData\QueryInterface(?IID_Source, @source), 0, "IDropSource") : CheckQuad(source\QueryInterface(?IID_Data, @i), 0, "IDataObject") : CheckQuad(i, KeptData, "dasselbe Objekt") : KeptData\Release() : source\Release() : CheckQuad(KeptData\QueryInterface(?IID_Target, @i) & $FFFFFFFF, #E_NOINTERFACE & $FFFFFFFF, "sonst nichts")

; --- DPI und Ende ---

DragMode = 0 : AUI::TestSetDpi(view, 144) : DragX = 100 : DragY = 15 + 3 + 42 + 40 : AUI::DragStart(label, 1, "x", 3) : CheckDrop(list, "x", 1, #Move, 2, "150 %") : CheckQuad(AUI::DropX() * 1000 + AUI::DropY(), 56056, "150 %, Stelle") : AUI::TestSetDpi(view, 96) : AUI::ViewSetZoom(view, 150) : AUI::DragStart(label, 1, "x", 3) : CheckDrop(list, "x", 1, #Move, 2, "Zoom 150 %") : CheckQuad(AUI::DropX() * 1000 + AUI::DropY(), 56056, "Zoom 150 %, Stelle") : AUI::ViewSetZoom(view, 100) : ForeignText$ = "Ende"
DragMode = 8 : CheckQuad(AUI::DragStart(label, 1, "x", 3), 0, "die View verschwindet beim Ziehen") : CheckError(0, "die View verschwindet beim Ziehen") : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::DropEnable(view, 1) : Whole(5, 5) : Enter(5, 5)
CheckQuad(AUI::Shutdown(), 0, "Shutdown, während etwas darüber gezogen wird: kein Leck") : format\id = RegisterClipboardFormat_("AsmUI private data") : format\medium = 1 : format\aspect = 1 : CheckQuad(KeptData\GetData(@format, @medium), 0, "das Objekt überlebt auch das") : GlobalFree_(medium\handle) : CheckQuad(KeptData\Release(), 0, "bis zur letzten Referenz") : CheckQuad(AUI::TestCounter(3), 0, "dann ist alles weg") : AUI::Init() : CheckText(AUI::DropText() + Str(AUI::DropFormat()), "0", "nach dem Neustart ist nichts abgelegt") : AUI::Shutdown()
For i = 1 To 10 : detail$ = StringField("DropEnable,DropTextPointer,DropFormat,DropAction,DropSource,DropIndex,DropX,DropY,DragEnable,DragStart", i, ",") : CheckMask(detail$, 0, detail$ + " hält die ABI ein") : Next
TestEnd()

DataSection
  Effects: : Data.l 0, 0, 1, 1, 2, 2, 4, 1
  IID_Target: : Data.l $122 : Data.w 0, 0 : Data.b $C0, 0, 0, 0, 0, 0, 0, $46
  IID_Source: : Data.l $121 : Data.w 0, 0 : Data.b $C0, 0, 0, 0, 0, 0, 0, $46
  IID_Data: : Data.l $10E : Data.w 0, 0 : Data.b $C0, 0, 0, 0, 0, 0, 0, $46
EndDataSection
