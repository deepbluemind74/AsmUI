; RowTests.pb - prüft eigene Controls mit Zeilen (#Role_List) und mit Text (#Role_Text) von innen
;
; Die Lage der Zeilen zählt an den gezeichneten Pixeln, nicht an einer zweiten Rechnung: Jede Zeile hat ihre eigene Farbe.
; Gefragt wird über die Provider für UI Automation. Mit einem Screenreader prüft AccessRowTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Uia.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 40
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261226
CompilerEndIf
#MaxRows = 64
#Gone = $80040201 : #Locked = $80040200

Enumeration ; was die Prozedur außer Antworten tut
  #Nothing : #FreeSelf : #FreeView : #CloseHost : #FreeAll : #Shut : #Dialog : #DialogFree : #Shrink : #Again : #Twice : #Mute : #Lock : #Hide : #Move : #Cut : #Late
EndEnumeration

Enumeration 1 ; womit jemand nach einer Zeile fragt oder eine wählt
  #ByName : #ByBounds : #ByPoint : #BySelected : #ByFocus : #BySelect : #ByInvoke : #ByReveal : #ByKey : #ByReturn : #ByKeyDown
EndEnumeration

Structure UiaVariant
  vt.l
  pad.l
  StructureUnion
    q.q
    l.l
    d.d
    *p
  EndStructureUnion
  more.q
EndStructure

Structure Row
  x.f
  y.f
  w.f
  h.f
EndStructure

Global Dim Row.Row(#MaxRows), Rows, Scroll.f, Huge ; Huge = 1: Zeilen zu je 24 ohne Tabelle
Global Asked, BadAsk, Log$, Shown, Gone, Action, ActionOn, Inside, InsideError, Refusals, Host, Other, List, ThreadResult, Depth, Paints, Outside, LastResult.l, Again$

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure Provider(handle, *iid, row = -1)
  Protected object.IUnknown = AUI::TestProvider(handle, row), result
  If object : object\QueryInterface(*iid, @result) : object\Release() : EndIf
  ProcedureReturn result
EndProcedure

Procedure Pattern(handle, id, *iid, row = -1)
  Protected element.IRawElementProviderSimple = Provider(handle, ?Guid_IRawElementProviderSimple, row), unknown.IUnknown, result
  If element : element\GetPatternProvider(id, @unknown) : element\Release() : EndIf
  If unknown : unknown\QueryInterface(*iid, @result) : unknown\Release() : EndIf
  ProcedureReturn result
EndProcedure

; Eine Eigenschaft als Text, "-" heißt: gibt es hier nicht. LastResult = HRESULT
Procedure.s Property(handle, id, row = -1)
  Protected element.IRawElementProviderSimple = Provider(handle, ?Guid_IRawElementProviderSimple, row), value.UiaVariant, text$ = "-"
  If element = 0 : LastResult = -1 : ProcedureReturn "kein Provider" : EndIf
  LastResult = element\GetPropertyValue(id, @value) : element\Release()
  Select value\vt & $FFFF
    Case #VT_BSTR : text$ = PeekS(value\p)
    Case #VT_EMPTY
    Default : text$ = Str(value\l)
  EndSelect
  VariantClear_(@value)
  ProcedureReturn text$
EndProcedure

Procedure.s NameOf(handle, row = -1)
  Protected text$ = Property(handle, #UIA_NamePropertyId, row)
  ProcedureReturn text$
EndProcedure

; Lage in Pixeln der View, "0,0,0,0" = nicht zu sehen
Procedure.s BoundsOf(handle, row = -1, *box.RECT = 0)
  Protected element.IRawElementProviderFragment = Provider(handle, ?Guid_IRawElementProviderFragment, row), Dim edge.d(3), origin.POINT
  If element = 0 : ProcedureReturn "kein Provider" : EndIf
  LastResult = element\get_BoundingRectangle(@edge(0)) : element\Release() : ClientToScreen_(window, @origin)
  If edge(2) = 0 And edge(3) = 0
    If *box : ClearStructure(*box, RECT) : EndIf
    ProcedureReturn "0,0,0,0"
  EndIf
  If *box : *box\left = edge(0) - origin\x : *box\top = edge(1) - origin\y : *box\right = *box\left + edge(2) : *box\bottom = *box\top + edge(3) : EndIf
  ProcedureReturn Str(edge(0) - origin\x) + "," + Str(edge(1) - origin\y) + "," + Str(edge(2)) + "," + Str(edge(3))
EndProcedure

; Name des Elements an einem Punkt der View
Procedure.s At(x, y)
  Protected root.IRawElementProviderFragmentRoot = Provider(view, ?Guid_IRawElementProviderFragmentRoot), found.IUnknown, simple.IRawElementProviderSimple
  Protected origin.POINT, value.UiaVariant, text$, px.d, py.d
  If root = 0 : ProcedureReturn "keine View" : EndIf
  ClientToScreen_(window, @origin) : px = origin\x + x : py = origin\y + y
  LastResult = root\ElementProviderFromPoint(px, py, @found) : root\Release()
  If found = 0 : ProcedureReturn "nichts" : EndIf
  found\QueryInterface(?Guid_IRawElementProviderSimple, @simple) : found\Release()
  If simple\GetPropertyValue(#UIA_NamePropertyId, @value) = 0 And value\vt = #VT_BSTR : text$ = PeekS(value\p) : EndIf
  VariantClear_(@value) : simple\Release()
  ProcedureReturn text$
EndProcedure

; Ist eine Zeile gewählt?
Procedure Chosen(handle, row)
  Protected item.ISelectionItemProvider = Pattern(handle, #UIA_SelectionItemPatternId, ?Guid_ISelectionItemProvider, row), on.l = -1
  LastResult = item\get_IsSelected(@on) : item\Release() : ProcedureReturn Bool(on)
EndProcedure

; Fragt nach einer Zeile oder benutzt sie. Ergebnis: HRESULT, bei Tasten 0
Procedure.l Use(how, handle, row)
  Protected fragment.IRawElementProviderFragment, item.ISelectionItemProvider, invoke.IInvokeProvider, reveal.IScrollItemProvider, result.l
  Select how
    Case #ByName : NameOf(handle, row) : result = LastResult
    Case #ByBounds : BoundsOf(handle, row) : result = LastResult
    Case #ByPoint : At(20, 35) : result = LastResult
    Case #BySelected : Chosen(handle, row) : result = LastResult
    Case #ByFocus : fragment = Provider(handle, ?Guid_IRawElementProviderFragment, row) : result = fragment\SetFocus() : fragment\Release()
    Case #BySelect : item = Pattern(handle, #UIA_SelectionItemPatternId, ?Guid_ISelectionItemProvider, row) : result = item\Select() : item\Release()
    Case #ByInvoke : invoke = Pattern(handle, #UIA_InvokePatternId, ?Guid_IInvokeProvider, row) : result = invoke\Invoke() : invoke\Release()
    Case #ByReveal : reveal = Pattern(handle, #UIA_ScrollItemPatternId, ?Guid_IScrollItemProvider, row) : result = reveal\ScrollIntoView() : reveal\Release()
    Case #ByKey, #ByKeyDown : Send(#WM_KEYDOWN, #VK_DOWN)
    Case #ByReturn : Send(#WM_KEYDOWN, #VK_RETURN)
  EndSelect
  ProcedureReturn result
EndProcedure

Procedure Tint(row) : ProcedureReturn RGB(40 + row * 3, 77, 111) : EndProcedure

; Welche Zeile hat diese Farbe? -1 = keine
Procedure RowOf(color)
  If color & $FFFF <> $4D6F : ProcedureReturn -1 : EndIf
  ProcedureReturn ((color >> 16) - 40) / 3
EndProcedure

Procedure Act(Control, what)
  Protected i, message.MSG
  Select what
    Case #FreeSelf : AUI::ObjectFree(Control)
    Case #FreeView : AUI::ObjectFree(view)
    Case #CloseHost : DestroyWindow_(Host)
    Case #FreeAll : AUI::ObjectFree(Other) : AUI::ObjectFree(Control) : AUI::ObjectFree(view) : DestroyWindow_(Host)
    Case #Shut : If AUI::Shutdown() = -1 And AUI::LastError() = AUI::#ErrorCode_Busy : Refusals + 1 : EndIf
    Case #Dialog, #DialogFree
      If Depth < 3
        Depth + 1 : AUI::CustomRedraw(Other) : AUI::CustomRedraw(Control)
        If what = #DialogFree : AUI::ObjectFree(Control) : EndIf
        For i = 1 To 20 : If PeekMessage_(@message, 0, 0, 0, #PM_REMOVE) : TranslateMessage_(@message) : DispatchMessage_(@message) : EndIf : Next
        Depth - 1
      EndIf
    Case #Shrink : AUI::CustomSetRowCount(Control, 0)
    Case #Cut : AUI::CustomSetRowCount(Control, 1)
    Case #Again : Inside + 1 : Again$ = NameOf(Control, 0) + "|" + BoundsOf(Control, 0) + "|" + At(20, 35)
    Case #Lock : AUI::ControlEnable(Control, 0)
    Case #Hide : AUI::ControlShow(Control, 0)
    Case #Move : AUI::ControlResize(Control, 200, 100, 150, 100)
  EndSelect
EndProcedure

Procedure.l Proc(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected i, count, before = Gone, own = Bool(Control = List)
  Select Event
    Case AUI::#Custom_Free : Gone + 1
    Case AUI::#Custom_Paint
      Paints + 1 : If AUI::CustomRow("beim Zeichnen", 0, 0, 1, 1) : Outside + 1 : EndIf
      If own And Huge = 0
        For i = 0 To Rows - 1 : AUI::PaintBox(Row(i)\x, Row(i)\y - Scroll, Row(i)\w, Row(i)\h, Tint(i), 0, 0) : Next
      EndIf
    Case AUI::#Custom_Row
      Asked + 1 : count = Rows : If Value < 0 Or Value >= count Or X <> 0 Or Y <> 0 : BadAsk + 1 : EndIf
      If AUI::PaintBox(0, 0, 1, 1, 0, 0, 0) : Outside + 1 : EndIf
      If Action = #Mute And ActionOn = Event : ProcedureReturn 0 : EndIf
      If Action = #Late And ActionOn = Event : AUI::CustomRedraw(Control) : UpdateWindow_(window) : EndIf ; zeichnet erst, dann kommt die Antwort
      If Action = #Twice And ActionOn = Event : AUI::CustomRow("falsch", 1, 2, 3, 4) : EndIf
      If Huge
        AUI::CustomRow("Zeile " + Str(Value), 0, Value * 24.0 - Scroll, 180, 24)
      Else
        If AUI::CustomRow("Zeile " + Str(Value), Row(Value)\x, Row(Value)\y - Scroll, Row(Value)\w, Row(Value)\h) <> 1 : BadAsk + 1 : EndIf
      EndIf
      If ActionOn = Event : Act(Control, Action) : EndIf
    Case AUI::#Custom_RowShow
      Shown = Value : Log$ + "zeigen " + Str(Value) + " " : If AUI::CustomRow("beim Rollen", 0, 0, 1, 1) : Outside + 1 : EndIf
      If ActionOn = Event : Act(Control, Action) : EndIf
    Case AUI::#Custom_KeyDown : Log$ + "Taste " + Str(Value) + " " : If ActionOn = Event : Act(Control, Action) : EndIf
    Case AUI::#Custom_MouseDown : Log$ + "Maus "
  EndSelect
  If before <> Gone And Event <> AUI::#Custom_Free : AUI::LastError() : EndIf
  ProcedureReturn 0
EndProcedure

Procedure.s TakeLog()
  Protected result$ = Trim(Log$) : Log$ = "" : ProcedureReturn result$
EndProcedure

Procedure Fresh(dpi = 96, zoom = 100)
  If view : AUI::ObjectFree(view) : EndIf
  view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, dpi) : AUI::ViewSetZoom(view, zoom)
  SetWindowPos_(window, 0, 0, 0, #Wide, #High, #SWP_NOZORDER | #SWP_NOACTIVATE)
  Pump() : Clicks = 0 : Log$ = "" : Scroll = 0 : Huge = 0
EndProcedure

; Zeilen zu je 24 Einheiten
Procedure Even(count)
  Protected i
  Rows = count
  For i = 0 To count - 1 : Row(i)\x = 0 : Row(i)\y = i * 24 : Row(i)\w = 150 : Row(i)\h = 24 : Next
EndProcedure

; Verschieden hohe Zeilen, dazwischen manchmal Lücken, manchmal mehrere nebeneinander. Alles in Achteln, die sind als
; FLOAT genau
Procedure Uneven()
  Protected y.f, x.f, w.f, h.f, across
  Rows = 0 : y = Random(40) / 8
  While Rows < #MaxRows - 4 And y < 700
    h = (Random(300) + 8) / 8 : x = Random(100) / 8 : across = 1 : If Random(2) = 0 : across = Random(3, 1) : EndIf
    While across
      w = (Random(600) + 40) / 8 : Row(Rows)\x = x : Row(Rows)\y = y : Row(Rows)\w = w : Row(Rows)\h = h : Rows + 1
      x + w + Random(2) * Random(20) / 8 : across - 1
    Wend
    y + h + Random(1) * Random(24) / 8
  Wend
EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = AUI::CustomSetRowCount(List, 3) + AUI::CustomRow("", 0, 0, 0, 0)
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

Define i, k, n, x, y, how, on, a, b, area, ok, tests, bounds, points, seen, want$, got$, detail$, dpi, zoom, box.RECT, inked.RECT, count, before, result.l, value
Define selection.ISelectionProvider, array, item.ISelectionItemProvider, start.q

OpenTestWindow(0, #W, #H)

; --- Fehler und Grenzen ---

CheckQuad(AUI::CustomSetRowCount(1, 1), 0, "CustomSetRowCount ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "CustomSetRowCount ohne Init") : CheckQuad(AUI::CustomRow("", 0, 0, 0, 0), 0, "CustomRow ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "CustomRow ohne Init")
AUI::Init() : Fresh() : Even(10)
CheckQuad(AUI::CustomRow("x", 0, 0, 1, 1), 0, "CustomRow ohne Frage") : CheckError(AUI::#ErrorCode_NotAsked, "CustomRow ohne Frage")
CheckQuad(AUI::CustomSetRowCount(4711, 1), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle") : CheckQuad(AUI::CustomSetRowCount(view, 1), 0, "View") : CheckError(AUI::#ErrorCode_WrongType, "View")
For i = AUI::#Role_General To AUI::#Role_List + 1
  a = AUI::CustomCreate(view, 200, 0, 50, 50, "x", i, @Proc(), 0) : k = Bool(i = AUI::#Role_List)
  CheckQuad(AUI::CustomSetRowCount(a, 5), k, "Rolle " + Str(i)) : If k = 0 : CheckError(AUI::#ErrorCode_WrongType, "Rolle " + Str(i)) : EndIf
  AUI::ObjectFree(a)
Next
a = AUI::ListCreate(view, 200, 0, 50, 50) : CheckQuad(AUI::CustomSetRowCount(a, 5), 0, "eingebaute Liste") : CheckError(AUI::#ErrorCode_WrongType, "eingebaute Liste") : AUI::ObjectFree(a)
CheckQuad(AUI::#Role_Text, 6, "#Role_Text") : CheckQuad(AUI::#Role_List, 7, "#Role_List") : CheckQuad(AUI::#Custom_Row, 14, "#Custom_Row") : CheckQuad(AUI::#Custom_RowShow, 15, "#Custom_RowShow")

List = AUI::CustomCreate(view, 10, 20, 150, 100, "Liste", AUI::#Role_List, @Proc(), 0) : CheckQuad(AUI::ControlGetValue(List), -1, "am Anfang ist nichts gewählt")
AUI::ControlSetValue(List, 0) : CheckQuad(AUI::ControlGetValue(List), -1, "ohne Zeilen geht das auch nicht") : AUI::CustomChange(List, 3) : CheckQuad(AUI::ControlGetValue(List), -1, "auch nicht mit CustomChange") : CheckEvents(0, 0, 0, "kein Ereignis")
CheckQuad(AUI::CustomSetRowCount(List, 10), 1, "zehn Zeilen") : CheckQuad(AUI::CustomSetRowCount(List, 10), 1, "dieselbe Zahl noch einmal") : CheckQuad(AUI::ControlGetValue(List), -1, "noch ist nichts gewählt")
Pump() : k = Paints : AUI::CustomSetRowCount(List, 10) : Pump() : CheckQuad(Paints - k, 0, "dieselbe Zahl zeichnet nicht neu") : AUI::CustomSetRowCount(List, 11) : Pump() : CheckQuad(Paints - k, 1, "eine andere Zahl zeichnet einmal neu") : AUI::CustomSetRowCount(List, 10) : Pump()
AUI::ControlSetValue(List, 99) : CheckQuad(AUI::ControlGetValue(List), 9, "begrenzt auf die letzte") : AUI::ControlSetValue(List, -5) : CheckQuad(AUI::ControlGetValue(List), -1, "und auf keine") : AUI::ControlSetValue(List, 4) : CheckEvents(0, 0, 0, "ControlSetValue meldet nichts")
AUI::CustomChange(List, 7) : CheckQuad(AUI::ControlGetValue(List), 7, "CustomChange") : CheckEvents(1, AUI::#Event_Change, List, "CustomChange") : AUI::CustomChange(List, 7) : CheckEvents(0, 0, 0, "dieselbe Zeile noch einmal") : AUI::CustomChange(List, -1) : CheckQuad(AUI::ControlGetValue(List), -1, "CustomChange auf keine") : CheckEvents(1, AUI::#Event_Change, List, "CustomChange auf keine")
AUI::ControlSetValue(List, 7) : AUI::CustomSetRowCount(List, 8) : CheckQuad(AUI::ControlGetValue(List), 7, "die gewählte gibt es noch") : AUI::CustomSetRowCount(List, 7) : CheckQuad(AUI::ControlGetValue(List), -1, "jetzt nicht mehr") : AUI::CustomSetRowCount(List, 20) : CheckQuad(AUI::ControlGetValue(List), -1, "sie kommt nicht wieder") : CheckEvents(0, 0, 0, "CustomSetRowCount meldet nichts")
AUI::ControlSetValue(List, 3) : CheckQuad(AUI::CustomSetRowCount(List, -7), 1, "negative Zahl") : CheckQuad(AUI::ControlGetValue(List), -1, "zählt wie 0")
CheckQuad(AUI::CustomSetRowCount(List, 4194304), 1, "größte Zahl") : AUI::ControlSetValue(List, $7FFFFFFF) : CheckQuad(AUI::ControlGetValue(List), 4194303, "letzte Zeile") : CheckQuad(AUI::CustomSetRowCount(List, 4194305), 0, "eine zu viel") : CheckError(AUI::#ErrorCode_OutOfMemory, "eine zu viel") : CheckQuad(AUI::ControlGetValue(List), 4194303, "dann bleibt alles") : CheckQuad(AUI::CustomSetRowCount(List, $7FFFFFFF), 0, "viel zu viele") : AUI::LastError()
AUI::ControlSetRange(List, 0, 5) : AUI::LastError() : AUI::CustomSetRowCount(List, 10) : AUI::ControlSetValue(List, 9) : CheckQuad(AUI::ControlGetValue(List), 9, "ControlSetRange ändert die Zeilen nicht") : AUI::ControlSetValue(List, -1)
WaitThread(CreateThread(@ForeignThread(), 0)) : CheckQuad(ThreadResult, 0, "aus einem fremden Thread")
CheckQuad(Asked, 0, "ohne Screenreader fragt niemand nach Zeilen")

; --- Tasten ---

SetFocus_(window) : AUI::ControlFocus(List) : TakeLog() : Clicks = 0
Send(#WM_KEYDOWN, #VK_UP) : CheckQuad(AUI::ControlGetValue(List), 0, "ohne Auswahl geht Pfeil hoch zur ersten") : CheckText(TakeLog(), "Taste 38 zeigen 0", "erst fragt AsmUI das Programm, dann soll es die Zeile zeigen") : CheckEvents(1, AUI::#Event_Change, List, "Pfeil hoch")
Send(#WM_KEYDOWN, #VK_UP) : CheckQuad(AUI::ControlGetValue(List), 0, "oben ist Schluss") : CheckEvents(0, 0, 0, "oben ist Schluss") : CheckText(TakeLog(), "Taste 38 zeigen 0", "gezeigt wird sie trotzdem")
AUI::ControlSetValue(List, -1) : Send(#WM_KEYDOWN, #VK_DOWN) : CheckQuad(AUI::ControlGetValue(List), 0, "ohne Auswahl geht Pfeil runter zur ersten") : Send(#WM_KEYDOWN, #VK_DOWN) : CheckQuad(AUI::ControlGetValue(List), 1, "Pfeil runter")
Send(#WM_KEYDOWN, #VK_END) : CheckQuad(AUI::ControlGetValue(List), 9, "Ende") : Send(#WM_KEYDOWN, #VK_DOWN) : CheckQuad(AUI::ControlGetValue(List), 9, "unten ist Schluss") : Send(#WM_KEYDOWN, #VK_UP) : CheckQuad(AUI::ControlGetValue(List), 8, "Pfeil hoch") : Send(#WM_KEYDOWN, #VK_HOME) : CheckQuad(AUI::ControlGetValue(List), 0, "Pos1") : Pump() : Clicks = 0 : TakeLog()
Send(#WM_KEYDOWN, #VK_RETURN) : CheckEvents(1, AUI::#Event_Click, List, "Eingabetaste") : CheckText(TakeLog(), "Taste 13 zeigen 0", "Eingabetaste") : Send(#WM_KEYDOWN, #VK_RETURN, $40000001) : CheckEvents(0, 0, 0, "gehalten löst sie nicht noch einmal aus")
AUI::ControlSetValue(List, -1) : TakeLog() : Send(#WM_KEYDOWN, #VK_RETURN) : CheckEvents(0, 0, 0, "ohne Auswahl löst sie nichts aus") : CheckText(TakeLog(), "Taste 13", "ohne Auswahl zeigt sie nichts")
AUI::ControlSetValue(List, 3) : Send(#WM_KEYDOWN, #VK_PRIOR) : Send(#WM_KEYDOWN, #VK_NEXT) : Send(#WM_KEYDOWN, #VK_SPACE) : Send(#WM_KEYDOWN, #VK_LEFT) : CheckQuad(AUI::ControlGetValue(List), 3, "Bild auf und ab, Leertaste und Pfeil links gehören dem Programm") : CheckEvents(0, 0, 0, "andere Tasten")
AUI::CustomSetRowCount(List, 0) : TakeLog() : Send(#WM_KEYDOWN, #VK_DOWN) : Send(#WM_KEYDOWN, #VK_END) : CheckQuad(AUI::ControlGetValue(List), -1, "leere Liste") : CheckText(TakeLog(), "Taste 40 Taste 35", "leere Liste zeigt nichts") : CheckEvents(0, 0, 0, "leere Liste") : AUI::CustomSetRowCount(List, 10)
AUI::ControlSetValue(List, 2) : AUI::ControlEnable(List, 0) : Send(#WM_KEYDOWN, #VK_DOWN) : CheckQuad(AUI::ControlGetValue(List), 2, "gesperrt") : AUI::ControlEnable(List, 1) : Clicks = 0
TakeLog() : Click(20, 30) : CheckText(TakeLog(), "Maus", "die Maus bleibt Sache des Programms") : CheckQuad(AUI::ControlGetValue(List), 2, "ein Klick wählt nicht von selbst") : CheckEvents(0, 0, 0, "ein Klick")
a = AUI::CustomCreate(view, 200, 20, 50, 50, "Text", AUI::#Role_Text, @Proc(), 0) : TakeLog() : Click(210, 30) : CheckText(TakeLog(), "", "#Role_Text bekommt keine Maus") : AUI::ControlFocus(a) : CheckQuad(AUI::TestFocus(view), List, "und keinen Fokus") : CheckText(Property(a, #UIA_IsContentElementPropertyId), "-1", "mit Namen gehört es zum Inhalt") : AUI::ControlSetText(a, "") : CheckText(Property(a, #UIA_IsContentElementPropertyId), "0", "ohne Namen nicht") : AUI::ControlSetText(a, "Text") : CheckText(Property(a, #UIA_ControlTypePropertyId) + " " + NameOf(a) + " " + BoundsOf(a), Str(#UIA_TextControlTypeId) + " Text 200,20,50,50", "#Role_Text") : AUI::ObjectFree(a)

; --- Antworten ---

AUI::CustomSetRowCount(List, 10) : Asked = 0
CheckText(NameOf(List) + " " + Property(List, #UIA_ControlTypePropertyId), "Liste " + Str(#UIA_ListControlTypeId), "die Liste") : CheckQuad(Asked, 0, "dafür fragt AsmUI nicht nach Zeilen")
CheckText(NameOf(List, 2), "Zeile 2", "Name") : CheckText(BoundsOf(List, 2), "10,68,150,24", "Lage") : CheckText(BoundsOf(List, 4), "10,116,150,4", "halb zu sehen") : CheckText(BoundsOf(List, 5), "0,0,0,0", "nicht zu sehen") : CheckText(NameOf(List, 5), "Zeile 5", "der Name gilt trotzdem")
NameOf(List, 10) : CheckQuad(LastResult & $FFFFFFFF, #Gone, "eine Zeile zu weit") : CheckText(At(20, 30) + At(20, 118) + At(20, 121), "Zeile 0Zeile 4", "unter einem Punkt") : Scroll = 100 : CheckText(At(20, 21), "Zeile 4", "gerollt")
Scroll = -30 : CheckText(At(20, 30) + At(20, 55), "ListeZeile 0", "über der ersten Zeile liegt nur die Liste") : Scroll = 0
ActionOn = AUI::#Custom_Row : Action = #Twice : CheckText(NameOf(List, 1) + " " + BoundsOf(List, 1), "Zeile 1 10,44,150,24", "der zweite Aufruf ersetzt den ersten")
Action = #Mute : CheckText(NameOf(List, 1) + " " + BoundsOf(List, 1) + " " + At(20, 30), "- 0,0,0,0 Liste", "keine Antwort: weder Name noch Lage")
Action = #Again : Asked = 0 : CheckText(NameOf(List, 1) + " " + BoundsOf(List, 1), "Zeile 1 10,44,150,24", "eine zweite Frage während der Antwort stört die erste nicht") : CheckText(Again$, "-|0,0,0,0|Liste", "sie bleibt selbst ohne Antwort") : CheckQuad(Asked, 2, "und das Programm erfährt nichts von ihr")
Action = #Shrink : CheckText(NameOf(List, 1), "-", "während der Antwort verschwindet die Zeile") : AUI::CustomSetRowCount(List, 10) : CheckText(BoundsOf(List, 1), "0,0,0,0", "ebenso ihre Lage") : AUI::CustomSetRowCount(List, 10) : CheckText(At(20, 30), "Liste", "ebenso unter einem Punkt") : AUI::CustomSetRowCount(List, 10)
Action = #Cut : CheckText(NameOf(List, 1), "-", "die Liste endet genau vor der gefragten Zeile") : AUI::CustomSetRowCount(List, 10)
Action = #Late : k = Paints : CheckText(NameOf(List, 1) + " " + BoundsOf(List, 1), "Zeile 1 10,44,150,24", "vor der Antwort zeichnet das Control") : CheckQuad(Paints - k, 2, "es hat wirklich gezeichnet")
Action = #Move : CheckText(BoundsOf(List, 1), "200,124,150,24", "während der Antwort verschoben: Es gilt die neue Lage") : AUI::ControlResize(List, 10, 20, 150, 100)
Action = #Hide : CheckText(BoundsOf(List, 1), "0,0,0,0", "während der Antwort versteckt") : AUI::ControlShow(List, 1)
Action = #Dialog : CheckText(NameOf(List, 1) + " " + BoundsOf(List, 1), "Zeile 1 10,44,150,24", "ein Dialog in der Antwort") : Action = 0 : CheckQuad(AUI::CustomRow("x", 0, 0, 1, 1), 0, "nach der Antwort gilt keine mehr") : CheckError(AUI::#ErrorCode_NotAsked, "nach der Antwort")
Row(3)\w = NaN() : Row(3)\h = Infinity() : CheckText(NameOf(List, 3), "Zeile 3", "Unsinn als Größe") : BoundsOf(List, 3) : At(20, 95) : Row(3)\w = -20 : Row(3)\h = -5 : CheckText(BoundsOf(List, 3), "0,0,0,0", "negative Größe") : Even(10)

; Wählen, auslösen, zeigen
TakeLog() : Clicks = 0
CheckQuad(Use(#BySelect, List, 3), 0, "Select") : CheckQuad(AUI::ControlGetValue(List), 3, "Select") : CheckText(TakeLog(), "zeigen 3", "Select zeigt die Zeile") : CheckEvents(1, AUI::#Event_Change, List, "Select")
CheckText(Str(Chosen(List, 2)) + Str(Chosen(List, 3)) + Str(Chosen(List, 4)), "010", "genau eine ist gewählt")
CheckQuad(Use(#ByReveal, List, 8), 0, "ScrollIntoView") : CheckText(TakeLog(), "zeigen 8", "ScrollIntoView") : CheckQuad(AUI::ControlGetValue(List), 3, "ScrollIntoView wählt nicht") : CheckEvents(0, 0, 0, "ScrollIntoView")
CheckQuad(Use(#ByInvoke, List, 5), 0, "Invoke") : CheckQuad(AUI::ControlGetValue(List), 5, "Invoke wählt") : CheckText(TakeLog(), "zeigen 5", "Invoke zeigt") : CheckEvents(2, AUI::#Event_Click, List, "Invoke: erst #Event_Change, dann #Event_Click") : Use(#ByInvoke, List, 5) : CheckEvents(1, AUI::#Event_Click, List, "Invoke auf die gewählte")
SetFocus_(WindowID(0)) : Pump() : TakeLog() : CheckQuad(Use(#ByFocus, List, 6), 0, "SetFocus") : CheckQuad(AUI::ControlGetValue(List), 6, "SetFocus wählt") : CheckQuad(GetFocus_(), window, "SetFocus") : CheckText(TakeLog(), "zeigen 6", "SetFocus zeigt")
AUI::ControlEnable(List, 0) : For how = #ByFocus To #ByReveal : If how <> #ByReveal : CheckQuad(Use(how, List, 1) & $FFFFFFFF, #Locked, "gesperrt, Weg " + Str(how)) : EndIf : Next : CheckQuad(AUI::ControlGetValue(List), 6, "gesperrt bleibt die Auswahl") : AUI::ControlEnable(List, 1) : Pump() : Clicks = 0
item = Pattern(List, #UIA_SelectionItemPatternId, ?Guid_ISelectionItemProvider, 9) : AUI::CustomSetRowCount(List, 9) : CheckQuad(item\Select() & $FFFFFFFF, #Gone, "die Zeile gibt es nicht mehr") : AUI::CustomSetRowCount(List, 10) : CheckQuad(item\Select(), 0, "wieder da") : item\Release()
AUI::ControlSetValue(List, -1) : selection = Pattern(List, #UIA_SelectionPatternId, ?Guid_ISelectionProvider) : k = 9 : selection\GetSelection(@array) : If array : SafeArrayGetUBound_(array, 1, @k) : SafeArrayDestroy_(array) : EndIf : CheckQuad(PeekL(@k), -1, "nichts gewählt: leeres Array") : selection\Release()

; Im Scrollbereich rollt erst er, dann das Programm
area = AUI::ScrollAreaCreate(view, 200, 20, 200, 100) : a = List : List = AUI::CustomCreate(area, 10, 300, 150, 60, "Unten", AUI::#Role_List, @Proc(), 0) : AUI::CustomSetRowCount(List, 10) : Pump() : CheckText(BoundsOf(List, 0), "0,0,0,0", "im Scrollbereich nicht zu sehen") : Use(#ByReveal, List, 0) : Pump()
got$ = BoundsOf(List, 0, @box) : Check(Bool(box\left = 210 And box\right = 360 And box\bottom - box\top = 24), "danach schon", ": " + got$) : CheckText(At(220, box\top + 5), "Zeile 0", "auch unter dem Punkt") : AUI::ObjectFree(area) : List = a

; --- Lage gegen die gezeichneten Pixel ---

RandomSeed(#SEED) : ok = #True
For n = 1 To #ROUNDS
  dpi = PeekL(?Dpis + Random(7) * 4) : zoom = 100 : If Random(1) : zoom = Random(250, 50) : EndIf
  Fresh(dpi, zoom) : area = view : If n % 4 = 0 : area = AUI::ScrollAreaCreate(view, 3, 3, 300, 200) : AUI::LabelCreate(area, 0, 500, 10, 10, "", 0) : EndIf
  Uneven() : List = AUI::CustomCreate(area, Random(30), Random(30), Random(300, 60), Random(260, 40), "Liste", AUI::#Role_List, @Proc(), 0) : AUI::CustomSetRowCount(List, Rows)
  If area <> view : AUI::ControlSetValue(area, Random(40)) : EndIf
  Scroll = Random(Random(4800)) / 8 : Pump() : Shot() : GetClientRect_(window, @box) : BadAsk = 0
  Dim Pixels.RECT(#MaxRows) : For i = 0 To #MaxRows : Pixels(i)\left = 99999 : Pixels(i)\top = 99999 : Next
  For y = 0 To #High - 1 : For x = 0 To #Wide - 1
    i = RowOf(Pixel(x, y)) : If i < 0 : Continue : EndIf
    If x < Pixels(i)\left : Pixels(i)\left = x : EndIf : If y < Pixels(i)\top : Pixels(i)\top = y : EndIf
    If x >= Pixels(i)\right : Pixels(i)\right = x + 1 : EndIf : If y >= Pixels(i)\bottom : Pixels(i)\bottom = y + 1 : EndIf
  Next : Next
  For i = 0 To Rows - 1
    got$ = BoundsOf(List, i) : want$ = "0,0,0,0" : If Pixels(i)\right : seen + 1 : want$ = Str(Pixels(i)\left) + "," + Str(Pixels(i)\top) + "," + Str(Pixels(i)\right - Pixels(i)\left) + "," + Str(Pixels(i)\bottom - Pixels(i)\top) : EndIf
    bounds + 1 : If got$ <> want$ And detail$ = "" : ok = #False : detail$ = ": Runde " + Str(n) + ", " + Str(dpi) + " DPI, " + Str(zoom) + " %, Zeile " + Str(i) + ": " + got$ + " statt " + want$ : EndIf
  Next
  Asked = 0
  For k = 1 To 60
    x = Random(#Wide - 1) : y = Random(#High - 1) : If k % 2 And Rows : i = Random(Rows - 1) : If Pixels(i)\right : x = Pixels(i)\left + Random(1) * (Pixels(i)\right - Pixels(i)\left - 1) : y = Pixels(i)\top + Random(1) * (Pixels(i)\bottom - Pixels(i)\top - 1) : EndIf : EndIf
    i = RowOf(Pixel(x, y)) : got$ = At(x, y) : points + 1
    If (i >= 0 And got$ <> "Zeile " + Str(i)) Or (i < 0 And Left(got$, 5) = "Zeile") : ok = #False : If detail$ = "" : detail$ = ": Runde " + Str(n) + ", " + Str(dpi) + " DPI, " + Str(zoom) + " %, Punkt " + Str(x) + "," + Str(y) + ": " + got$ + " statt Zeile " + Str(i) : EndIf : EndIf
  Next
  If BadAsk Or Asked > 60 * 8 : ok = #False : If detail$ = "" : detail$ = ": Fragen " + Str(BadAsk) + "/" + Str(Asked) : EndIf : EndIf
Next
Check(ok, Str(#ROUNDS) + " zufällige Listen: Lage und Treffer stimmen mit den Pixeln überein", detail$) : Check(Bool(seen > #ROUNDS * 3 And bounds > seen), "sichtbare und verdeckte Zeilen waren dabei", ": " + Str(seen) + " von " + Str(bounds)) : CheckQuad(points, #ROUNDS * 60, "Punkte")

; 100.000 und so viele, wie es überhaupt gibt
Fresh() : Huge = 1
For n = 0 To 1
  Rows = 100000 : If n : Rows = 4194304 : EndIf
  List = AUI::CustomCreate(view, 10, 20, 180, 100, "Liste", AUI::#Role_List, @Proc(), 0) : AUI::CustomSetRowCount(List, Rows) : BadAsk = 0 : ok = #True : k = 0
  For i = 1 To 200 : value = Random(Rows - 5) : Scroll = value * 24.0 : Asked = 0 : got$ = At(20, 21 + 24 * (i % 4)) : If got$ <> "Zeile " + Str(value + i % 4) : ok = #False : detail$ = ": " + got$ + " statt " + Str(value + i % 4) : EndIf : If Asked > k : k = Asked : EndIf : Next
  Check(ok, Str(Rows) + " Zeilen: unter dem Punkt", detail$) : Check(Bool(k <= 24 And BadAsk = 0), "höchstens 24 Fragen", ": " + Str(k)) : Asked = 0 : NameOf(List, Rows - 1) : CheckQuad(Asked, 1, "ein Name, eine Frage") : AUI::ObjectFree(List)
Next

; --- Freigabe, Fenster schließen, Shutdown und Dialog in jeder Frage, auf jedem Weg ---

AUI::ObjectFree(view) : view = 0 : Huge = 0 : Scroll = 0 : ok = #True : Even(10)
For how = #ByName To #ByKeyDown
  on = AUI::#Custom_RowShow : If how <= #BySelected : on = AUI::#Custom_Row : EndIf : If how = #ByKeyDown : on = AUI::#Custom_KeyDown : EndIf
  For i = #FreeSelf To #Late
    For b = 0 To 1
      Gone = 0 : Refusals = 0 : Action = 0 : Host = CreateWindowEx_(0, "STATIC", "", #WS_CHILD | #WS_VISIBLE, 0, 0, #Wide, #High, WindowID(0), 0, 0, 0)
      view = AUI::ViewCreate(Host, 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : SetWindowPos_(window, 0, 0, 0, #Wide, #High, #SWP_NOZORDER | #SWP_NOACTIVATE)
      area = view : If b : area = AUI::ScrollAreaCreate(view, 0, 0, 300, 200) : AUI::LabelCreate(area, 0, 900, 10, 10, "", 0) : EndIf
      List = AUI::CustomCreate(area, 10, 20, 150, 100, "Liste", AUI::#Role_List, @Proc(), 0) : AUI::CustomSetRowCount(List, 10) : AUI::ControlSetValue(List, 1) : Other = AUI::CustomCreate(area, 200, 20, 50, 50, "", 0, @Proc(), 0)
      Pump(1) : SetFocus_(window) : AUI::ControlFocus(List) : Pump(1) : ActionOn = on : Action = i : tests + 1 : result = Use(how, List, 2) : Action = 0
      If how <> #BySelected
        If i = #Shut And Refusals < 1 : ok = #False : PrintN("Shutdown, Weg " + Str(how)) : EndIf
        k = Bool(i = #FreeSelf Or i = #FreeView Or i = #CloseHost Or i = #FreeAll Or i = #DialogFree)
        If Bool(AUI::ControlGetValue(List) = 0 And AUI::LastError() = AUI::#ErrorCode_InvalidHandle) <> k : ok = #False : PrintN("Freigabe, Weg " + Str(how) + ", Aktion " + Str(i)) : EndIf
        If k And (how = #ByName Or how = #ByBounds) And result <> #Gone : ok = #False : PrintN("Antwort $" + Hex(result, #PB_Long) + ", Weg " + Str(how) + ", Aktion " + Str(i)) : EndIf
        If k = 0 And result : ok = #False : PrintN("Fehler $" + Hex(result, #PB_Long) + ", Weg " + Str(how) + ", Aktion " + Str(i)) : EndIf
      EndIf
      DestroyWindow_(Host) : Pump(1) : AUI::ObjectFree(view) : AUI::LastError() : If Gone <> 2 : ok = #False : PrintN("#Custom_Free " + Str(Gone) + ", Weg " + Str(how) + ", Aktion " + Str(i)) : EndIf
      view = 0
    Next
  Next
Next
Check(ok, Str(tests) + "-mal etwas anderes während #Custom_Row, #Custom_RowShow und #Custom_KeyDown")

; --- Speichermangel an jeder Stelle ---

CheckQuad(BadAsk, 0, "bis hier jede Frage gültig, jede Antwort angenommen")
Fresh() : List = AUI::CustomCreate(view, 10, 20, 150, 100, "Liste", AUI::#Role_List, @Proc(), 0) : AUI::CustomSetRowCount(List, 10) : ok = #True : before = AUI::TestCounter(0) : k = 0
For how = #ByName To #ByPoint
  For i = 1 To 40
    AUI::TestFailAlloc(i)
    Select how
      Case #ByName : got$ = NameOf(List, 2) : want$ = "Zeile 2"
      Case #ByBounds : got$ = BoundsOf(List, 2) : want$ = "10,68,150,24"
      Case #ByPoint : got$ = At(20, 70) : want$ = "Zeile 2"
    EndSelect
    count = AUI::TestFailAlloc(0) : AUI::LastError() : If count : Break : EndIf
    k + 1 : If got$ <> want$ And Left(got$, 4) <> "kein" And got$ <> "-" And got$ <> "0,0,0,0" And got$ <> "Liste" And got$ <> "nichts" And got$ <> "" : ok = #False : detail$ = ": " + got$ : EndIf
  Next
  If got$ <> want$ Or i > 39 : ok = #False : detail$ = ": danach " + got$ : EndIf
Next
Check(Bool(BadAsk > 0), "ohne Speicher lehnt CustomRow die Antwort ab") : Check(ok, "ohne Speicher keine falsche Antwort", detail$) : Check(Bool(k >= 6), "an jeder Stelle", ": " + Str(k))
AUI::CustomSetRowCount(List, 10) : AUI::TestFailAlloc(1) : AUI::CustomSetRowCount(List, 5) : i = AUI::TestFailAlloc(0) : CheckQuad(i, 1, "CustomSetRowCount braucht keinen Speicher")

; --- Ende ---

CheckQuad(Outside, 0, "CustomRow und PaintBox gehen nur bei ihrer eigenen Nachricht") : Gone = 0 : AUI::ObjectFree(view) : CheckQuad(Gone, 1, "#Custom_Free")
CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : CheckQuad(AUI::TestCounter(3), 0, "kein COM-Objekt übrig")
TestEnd()

DataSection
  Dpis: : Data.l 96, 120, 144, 192, 97, 110, 168, 288
EndDataSection
