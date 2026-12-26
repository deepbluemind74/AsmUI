; ReviewTests.pb - Regressionstests zu den Befunden des unabhängigen Reviews vor Version 1.0
;
; Fast alles hier endete in 0.17.1 mit einem Absturz, einer Endlosschleife oder einem falschen Ergebnis. Die Zahlen in
; den Überschriften sind Bereich und Nummer des Befunds aus dem Review vor 1.0.

#GUARD = 1

DataSection ; steht absichtlich vor AsmUI: Diagramme dürfen den Lesezeiger des Programms nicht verschieben
  Data.l 11, 22, 33
EndDataSection
Define readA.l, readB.l, readC.l
Read.l readA

XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "../build/test/window1/AsmUI_Chart.pbi"
XIncludeFile "Uia.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Ime.pbi"

#UIA_E_ELEMENTNOTAVAILABLE = $80040201
#WM_MOUSEWHEEL = $20A
#Slow = 1 + 29 * #PB_Compiler_Debugger ; mit Debugger dauern Schleifen in PureBasic bis zu 60-mal so lange

Structure ReviewVariant
  vt.l
  pad.l
  value.q
  more.q
EndStructure

Structure ReviewMemory ; PROCESS_MEMORY_COUNTERS
  cb.l
  faults.l
  peak.i
  rest.i[8]
EndStructure

Import "user32.lib"
  InfoSlot() As "__imp_SystemParametersInfoW"
EndImport
Import "psapi.lib"
  GetProcessMemoryInfo.l(process.i, *info, size.l)
EndImport

Global Freed, Refused, Answered, Rooted, *Real, Depth, Live, Listening.l = 1, WheelLines.l
Global NewList Held.i()

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": '" + is$ + "' statt '" + expected$ + "'")
EndProcedure

Procedure NewView()
  view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view)
EndProcedure

Procedure CheckShutdown(name$)
  CheckQuad(AUI::Shutdown(), 0, name$ + ": Shutdown") : AUI::Init() : NewView()
EndProcedure

; --- 1.1: Seite eines Reiters, während Shutdown() die Controls freigibt ---

Global FreePage, FreeTabs

Procedure.l FreeCallback(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  If Event = AUI::#Custom_Free
    Freed + 1
    CheckText(AUI::ControlGetText(FreePage), "", "Seite in #Custom_Free") : CheckError(AUI::#ErrorCode_InvalidHandle, "ControlGetText")
    CheckQuad(AUI::ControlSetText(FreePage, "neu"), 0, "ControlSetText") : CheckError(AUI::#ErrorCode_InvalidHandle, "ControlSetText")
    CheckQuad(AUI::ControlEnable(FreePage, 0), 0, "ControlEnable") : CheckError(AUI::#ErrorCode_InvalidHandle, "ControlEnable")
    CheckQuad(AUI::ControlSetTooltip(FreePage, "x"), 0, "ControlSetTooltip") : CheckError(AUI::#ErrorCode_InvalidHandle, "ControlSetTooltip")
    CheckQuad(AUI::ControlGetValue(FreeTabs), 0, "ControlGetValue") : CheckError(AUI::#ErrorCode_InvalidHandle, "ControlGetValue")
  EndIf
EndProcedure

Procedure TestShutdown()
  Protected first, i, Dim labels(30)
  AUI::Shutdown() : AUI::Init()
  first = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100)
  For i = 1 To 30 : labels(i) = AUI::LabelCreate(first, 0, 0, 10, 10, "x", 0) : Next
  ; Zuletzt freigegebene Plätze werden zuerst wieder vergeben. So kommt der Reiterkopf vor dem eigenen Control an
  ; die Reihe und dieses vor der Seite
  AUI::ObjectFree(labels(7)) : AUI::ObjectFree(labels(30)) : AUI::ObjectFree(labels(8)) : AUI::ObjectFree(labels(6)) : AUI::ObjectFree(labels(20)) : AUI::ObjectFree(labels(21))
  NewView()
  FreeTabs = AUI::TabsCreate(view, 0, 0, 300, 200) : FreePage = AUI::TabsAdd(FreeTabs, "Allgemein")
  AUI::CustomCreate(view, 0, 210, 50, 50, "", 0, @FreeCallback(), 0) : Pump()
  CheckShutdown("Reiter und #Custom_Free") : CheckQuad(Freed, 1, "#Custom_Free kam an")
EndProcedure

; --- 1.2: Nach einem Erfolg ist der Fehlercode 0, auch wenn nebenbei etwas scheiterte ---

Procedure TestLastError()
  Protected kind, n, i, ok, error, bad$, area = AUI::ScrollAreaCreate(view, 0, 100, 150, 60), tabs = AUI::TabsCreate(view, 200, 100, 200, 100), page, button, slider
  For i = 0 To 9 : button = AUI::ButtonCreate(area, 0, i * 30, 200, 26, "Knopf " + i) : Next
  AUI::ScrollAreaSetHorizontal(area, #True) : slider = AUI::SliderCreate(view, 300, 0, 100, 30, 0, 100) : page = AUI::TabsAdd(tabs, "Seite") : AUI::TabsAdd(tabs, "Seite 2") : Pump()
  For kind = 0 To 1
    For n = 1 To 4
      For i = 0 To 2
        AUI::ControlSetText(page, "Text " + Str(n * 10 + i)) ; die Reiter ordnen sich erst beim nächsten Aufruf neu
        If kind : AUI::TestFailCom(n) : Else : AUI::TestFailAlloc(n) : EndIf
        Select i
          Case 0 : ok = AUI::ControlReveal(button)
          Case 1 : ok = AUI::ControlSetScrollX(area, 5)
          Case 2 : ok = AUI::ControlSetValue(area, n)
        EndSelect
        error = AUI::LastError() : AUI::TestFailCom(0) : AUI::TestFailAlloc(0)
        If Bool(ok) = Bool(error) : bad$ + " " + Str(kind) + "/" + Str(n) + "/" + Str(i) + "=" + Str(ok) + "," + Str(error) : EndIf
      Next
    Next
  Next
  Check(Bool(bad$ = ""), "Erfolg und Fehlercode passen zusammen", bad$)
  AUI::ObjectFree(tabs) : AUI::ObjectFree(area) : AUI::ObjectFree(slider) : Pump()
EndProcedure

; --- 1.3: Mausrad auf „eine Seite“ und ein sehr flacher Scrollbereich ---

Procedure.l MockInfo(action.l, param.l, *result.LONG, flags.l)
  If action = $68 : *result\l = WheelLines : ProcedureReturn 1 : EndIf ; SPI_GETWHEELSCROLLLINES
  CompilerIf #PB_Compiler_64Bit : ProcedureReturn CallFunctionFast(*Real, action, param, *result, flags) : CompilerEndIf
EndProcedure

Procedure TestWheel()
  Protected *slot.Integer = @InfoSlot(), old.l, area = AUI::ScrollAreaCreate(view, 10, 10, 200, 12), point.POINT
  AUI::ButtonCreate(area, 0, 0, 100, 300, "hoch") : Pump()
  point\x = 50 : point\y = 15 : ClientToScreen_(window, @point)
  VirtualProtect_(*slot, 8, #PAGE_READWRITE, @old) : *Real = *slot\i : *slot\i = @MockInfo() : WheelLines = -1
  SendMessage_(window, #WM_MOUSEWHEEL, -120 << 16, (point\x & $FFFF) | (point\y & $FFFF) << 16)
  Check(Bool(AUI::ControlGetValue(area) > 0), "eine Seite abwärts scrollt abwärts", ": " + Str(AUI::ControlGetValue(area)))
  *slot\i = *Real : VirtualProtect_(*slot, 8, old, @old)
  AUI::ObjectFree(area) : Pump()
EndProcedure

; --- 2.1: Ziehen mit der Maus während einer Eingabemethode ---

Procedure CheckSelection(field, name$)
  Protected start = AUI::TextFieldSelectionStart(field), count = AUI::TextFieldSelectionLength(field), length = Len(AUI::ControlGetText(field))
  Check(Bool(start + count <= length), name$ + ": Auswahl liegt im Text", ": " + Str(start) + "+" + Str(count) + " von " + Str(length))
EndProcedure

Procedure TestIme(way, name$, expected$)
  Protected field, other = AUI::ButtonCreate(view, 10, 200, 100, 30, "x"), from = 250, too = 260
  MockIme()
  If way < 2 : field = AUI::TextFieldCreate(view, 10, 10, 300, 30, "ab") : Else : field = AUI::EditorCreate(view, 10, 10, 300, 100, "ab") : EndIf
  If way = 4 : AUI::ControlSetText(field, "abcdefgh ijklmnop") : from = 20 : too = 90 : EndIf
  AUI::ControlFocus(field) : Pump()
  Mouse(view, #WM_LBUTTONDOWN, from, 22) : SendMessage_(window, #WM_IME_STARTCOMPOSITION, 0, 0) : Compose("nihongo", 7)
  CheckSelection(field, name$ + ", laufende Eingabe")
  Mouse(view, #WM_MOUSEMOVE, too, 22) : CheckSelection(field, name$ + ", Maus mit gehaltener Taste")
  If way = 4 : CheckText(AUI::ControlGetText(field), "nihongoabcdefgh ijklmnop", "die Eingabe ist übernommen, bevor die Maus auswählt") : EndIf
  If way & 1 : AUI::ControlFocus(other) : Else : SendMessage_(window, #WM_CHAR, 'x', 1) : EndIf
  Mouse(view, #WM_LBUTTONUP, too, 22) : Pump() : CheckSelection(field, name$ + ", danach")
  If expected$ : CheckText(AUI::ControlGetText(field), expected$, name$ + ": Text") : Else : Check(Bool(FindString(AUI::ControlGetText(field), "ijklmnop")), name$ + ": der Rest steht noch da") : EndIf
  AUI::ObjectFree(field) : AUI::ObjectFree(other) : Pump()
EndProcedure

; --- 2.2: Editor, wenn DirectWrite beim Umstellen scheitert ---

Procedure TestEditorShortage()
  Protected editor = AUI::EditorCreate(view, 10, 10, 300, 200, ReplaceString(Space(200), " ", "Zeile" + #LF$)), way, kind, i
  AUI::ControlFocus(editor) : Pump()
  For way = 0 To 2
    For kind = 0 To 1
      For i = 1 To 6
        TestLast$ = "Editor bei Mangel " + Str(way) + "/" + Str(kind) + "/" + Str(i)
        If kind : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
        AUI::EditorSetWrap(editor, i & 1)
        AUI::TestFailCom(0) : AUI::TestFailAlloc(0)
        Select way
          Case 0 : Send(#WM_KEYDOWN, #VK_NEXT)
          Case 1 : Mouse(view, #WM_LBUTTONDOWN, 303, 190) : Mouse(view, #WM_LBUTTONUP, 303, 190)
          Case 2 : SendMessage_(window, #WM_MOUSEWHEEL, -120 << 16, 0)
        EndSelect
        Pump()
      Next
    Next
  Next
  Check(#True, "Editor: Bild ab, Leiste und Mausrad nach gescheitertem Umbruch")
  AUI::ObjectFree(editor) : Pump()
EndProcedure

; --- 2.3: #CRLF$ auf zwei Aufrufe verteilt; 2.4: ein sehr langes Wort ---

Procedure TestEditorText()
  Protected editor = AUI::EditorCreate(view, 10, 10, 300, 200, ""), time.q, i, long$ = LSet("", 100000, "b ")
  For i = 1 To 6 ; 5.7: Scheitert ein Aufruf am Speicher, lässt er sich wiederholen
    AUI::ControlSetText(editor, "") : AUI::EditorAppend(editor, "a" + #CR$)
    AUI::TestFailAlloc(i) : If AUI::EditorAppend(editor, #LF$ + "b") = 0 : AUI::TestFailAlloc(0) : AUI::EditorAppend(editor, #LF$ + "b") : EndIf : AUI::TestFailAlloc(0)
    CheckText(ReplaceString(AUI::ControlGetText(editor), #LF$, "|"), "a|b", "geteiltes #CRLF$ bei Mangel " + Str(i))
    AUI::ControlSetText(editor, "") : AUI::EditorAppend(editor, "a" + #CR$) ; langer Text braucht mehrere Zuteilungen
    AUI::TestFailAlloc(i) : If AUI::EditorAppend(editor, #LF$ + long$) = 0 : AUI::TestFailAlloc(0) : AUI::EditorAppend(editor, #LF$ + long$) : EndIf : AUI::TestFailAlloc(0)
    CheckQuad(Len(AUI::ControlGetText(editor)), 100002, "geteiltes #CRLF$ mit langem Text bei Mangel " + Str(i))
  Next
  AUI::ControlSetText(editor, "")
  AUI::EditorAppend(editor, "a" + #CR$) : AUI::EditorAppend(editor, #LF$ + "b") : CheckText(ReplaceString(AUI::ControlGetText(editor), #LF$, "|"), "a|b", "geteiltes #CRLF$ ist ein Umbruch")
  AUI::EditorAppend(editor, #CR$) : AUI::EditorAppend(editor, "") : AUI::EditorAppend(editor, #LF$) : AUI::EditorAppend(editor, #LF$ + "c") : CheckText(ReplaceString(AUI::ControlGetText(editor), #LF$, "|"), "a|b||c", "das nächste #LF$ zählt wieder")
  AUI::EditorAppend(editor, #CR$) : AUI::ControlSetText(editor, "x") : AUI::EditorAppend(editor, #LF$) : CheckText(ReplaceString(AUI::ControlGetText(editor), #LF$, "|"), "x|", "neuer Text beginnt von vorn")
  AUI::EditorSetWrap(editor, 0) : AUI::ControlSetText(editor, LSet("", 1000000, "a")) : AUI::ControlFocus(editor) : Pump() : Key(#VK_END, #False, #True)
  time = ElapsedMilliseconds() : Key(#VK_LEFT, #False, #True) : time = ElapsedMilliseconds() - time
  CheckQuad(AUI::TextFieldSelectionStart(editor), 0, "Strg+Links an den Anfang des Worts") : Check(Bool(time < 400), "ein Wort aus 1 Mio Zeichen ist kein Problem", ": " + Str(time) + " ms")
  AUI::ObjectFree(editor) : Pump()
EndProcedure

; --- 2.5: der Pfeil eines Zahlenfelds nach ControlSetRange() ---

Procedure Darkest()
  Protected x, y, dark = 255
  For y = 12 To 24 : For x = 108 To 126 : If Pixel(x, y) & 255 < dark : dark = Pixel(x, y) & 255 : EndIf : Next : Next
  ProcedureReturn dark
EndProcedure

Procedure TestRange()
  Protected field = AUI::NumberFieldCreate(view, 10, 10, 120, 30, 0, 10), before, after
  AUI::ControlSetValue(field, 10) : Shot() : before = Darkest()
  CheckQuad(AUI::ControlSetRange(field, 0, 20), 1, "ControlSetRange") : Shot() : after = Darkest() : InvalidateRect_(window, 0, 0) : Shot()
  Check(Bool(after = Darkest() And after < before), "der Pfeil ist gleich wieder bedienbar gezeichnet", ": " + Str(before) + ", " + Str(after) + ", " + Str(Darkest()))
  AUI::ObjectFree(field) : Pump()
EndProcedure

; --- 2.6, 2.7: Zahlenspalten mit Bindestrich und mit einem einzelnen Tausenderzeichen ---

Procedure CheckSort(table, items$, expected$, name$)
  Protected i, text$
  AUI::ListClear(table) : For i = 1 To CountString(items$, "|") + 1 : AUI::ListAdd(table, StringField(items$, i, "|")) : Next
  AUI::TableSort(table, 0, 0) : For i = 0 To AUI::ListCount(table) - 1 : text$ + "|" + AUI::TableGetText(table, i, 0) : Next
  CheckText(Mid(text$, 2), expected$, name$)
EndProcedure

Procedure TestSort()
  Protected table = AUI::TableCreate(view, 10, 10, 300, 300), point$ = Space(8), group$ = ".", i, part$
  AUI::TableAddColumn(table, "Fach", 100, AUI::#Column_Number)
  CheckSort(table, "Regal A-12|Regal A-2|Regal A-1", "Regal A-1|Regal A-2|Regal A-12", "Bindestrich in einem Namen ist kein Minus")
  CheckSort(table, "E-Mail 7|Brief 6|E-Mail 5|-3", "-3|E-Mail 5|Brief 6|E-Mail 7", "vor einer Zahl schon")
  GetLocaleInfo_(#LOCALE_USER_DEFAULT, #LOCALE_SDECIMAL, @point$, 8) : If Left(point$, 1) = "." : group$ = "," : EndIf
  CheckSort(table, ReplaceString("1.234.567|12.500|950|1.234", ".", group$), ReplaceString("950|1.234|12.500|1.234.567", ".", group$), "ein einzelnes Zeichen vor drei Ziffern gliedert")
  CheckSort(table, ReplaceString("1.234|0.5|1.2", ".", Left(point$, 1)), ReplaceString("0.5|1.2|1.234", ".", Left(point$, 1)), "das Dezimalzeichen von Windows nicht")
  For i = 1 To 2 ; 5.2: Gliedern kann ein Zeichen nur nach ein bis drei Ziffern, deren erste keine 0 ist. StrD() schreibt immer einen Punkt
    part$ = StringField(". ,", i, " ")
    CheckSort(table, ReplaceString("2|0.125|0.5|-1|-0.125|007.125", ".", part$), ReplaceString("-1|-0.125|0.125|0.5|2|007.125", ".", part$), "vor drei Ziffern gliedert " + part$ + " nach einer 0 nicht")
    CheckSort(table, ReplaceString("2000|1234.567|3|.250", ".", part$), ReplaceString(".250|3|1234.567|2000", ".", part$), "auch nicht nach vier Ziffern oder keiner " + part$)
  Next
  CheckSort(table, "5000|1,234.567|1.234,568|1.234.567", "1,234.567|1.234,568|5000|1.234.567", "mit beiden Zeichen ist das letzte das Dezimalzeichen")
  AUI::ObjectFree(table) : Pump()
EndProcedure

; --- 2.8: riesige Controls ---

Procedure TestHuge()
  Protected i, height, list, box.RECT
  Shot() : Ground = Pixel(5, 5)
  For i = 1 To 4
    height = Val(StringField("134217700,134217728,150000000,2147483647", i, ","))
    list = AUI::ListCreate(view, 10, 10, 200, height) : Shot() : Ink(0, 0, #Wide, #High, Ground, @box) : Check(Bool(box\right > 200), "Höhe " + Str(height) + " wird gezeichnet", Edges(@box))
    AUI::ControlShow(list, 0) : Shot() : Ink(0, 0, #Wide, #High, Ground, @box) : Check(Bool(box\right = 0), "Höhe " + Str(height) + " verschwindet", Edges(@box))
    AUI::ObjectFree(list)
  Next
EndProcedure

; --- 3.1 bis 3.3: Beim Loslassen eines Providers lässt Windows fremde Aufrufe herein ---

Procedure AskAll(*fragment.IRawElementProviderFragment)
  Protected simple.IRawElementProviderSimple, id, value.ReviewVariant, pattern.IUnknown, expand.IExpandCollapseProvider, result.l
  *fragment\QueryInterface(?Guid_IRawElementProviderSimple, @simple)
  For id = 30000 To 30170
    value\vt = 0 : value\value = 0 : result = simple\GetPropertyValue(id, @value) : VariantClear_(@value)
    If result = 0 : Answered + 1 : ElseIf result & $FFFFFFFF = #UIA_E_ELEMENTNOTAVAILABLE : Refused + 1 : EndIf
  Next
  If simple\GetPatternProvider(#UIA_ExpandCollapsePatternId, @pattern) = 0 And pattern
    pattern\QueryInterface(?Guid_IExpandCollapseProvider, @expand) : pattern\Release() : If expand : expand\Expand() : expand\Release() : EndIf
  EndIf
  simple\Release()
EndProcedure

Procedure HoldAll(*fragment.IRawElementProviderFragment)
  Protected child.IRawElementProviderFragment, after.IRawElementProviderFragment
  AddElement(Held()) : Held() = *fragment
  *fragment\Navigate(3, @child) ; erstes Kind
  While child : HoldAll(child) : after = 0 : child\Navigate(1, @after) : child = after : Wend
EndProcedure

Procedure.l MockDisconnect(*provider)
  Protected fragment.IRawElementProviderFragment
  If Depth : ProcedureReturn 0 : EndIf
  Depth = 1
  ForEach Held() : fragment = Held() : AskAll(fragment) : Next
  Rooted + Bool(SendMessage_(window, #WM_GETOBJECT, 0, -25)) ; so holt sich ein Screenreader den Provider der View neu
  Depth = 0
EndProcedure

Procedure TestAccess()
  Protected *table = AUI::TestAccessTable(), saved, round, i, simple.IRawElementProviderSimple, fragment.IRawElementProviderFragment
  Protected bar, file, tabs, page, group, name$, Dim made(4)
  simple = AUI::TestProvider(view, -1) : simple\Release() : saved = PeekI(*table + 56) : PokeI(*table + 56, @MockDisconnect())
  For round = 0 To 7
    name$ = StringField("Menüleiste|Untermenü|Reiter|Seite|Gruppe|View|Fenster|Shutdown", round + 1, "|")
    bar = AUI::MenuBarCreate(view, 0, 0, 300, 25) : file = AUI::MenuAddSub(bar, "Datei") : AUI::MenuAdd(AUI::MenuAddSub(file, "Weitere"), "Eins")
    tabs = AUI::TabsCreate(view, 0, 30, 300, 200) : page = AUI::TabsAdd(tabs, "Seite 1") : AUI::TabsAdd(tabs, "Seite 2") : AUI::ButtonCreate(page, 0, 0, 80, 30, "Knopf")
    group = AUI::GroupCreate(view, 310, 0, 200, 150, "Gruppe") : AUI::OptionCreate(group, 10, 30, 100, 25, "Option", 0)
    made(0) = bar : made(1) = file : made(2) = tabs : made(3) = page : made(4) = group : Pump(1)
    simple = AUI::TestProvider(view, -1) : simple\QueryInterface(?Guid_IRawElementProviderFragment, @fragment) : simple\Release() : HoldAll(fragment)
    Answered = 0 : Refused = 0 : Rooted = 0 : TestLast$ = name$ + " freigeben, während jemand fragt"
    Select round
      Case 5 : AUI::ObjectFree(view)
      Case 6 : DestroyWindow_(window)
      Case 7 : CheckQuad(AUI::Shutdown(), 0, "Shutdown, während jemand fragt")
      Default : AUI::ObjectFree(made(round))
    EndSelect
    Check(Bool(Answered = 0 And Refused > 0), name$ + ": Fragen beim Freigeben werden abgelehnt", ": beantwortet " + Str(Answered) + ", abgelehnt " + Str(Refused))
    If round = 5 Or round = 6 : CheckQuad(Rooted, 0, name$ + ": keinen neuen Provider, wenn sie verschwindet") : EndIf
    If round = 7 : AUI::Init() : EndIf
    If round >= 5 : NewView() : Else : For i = 0 To 4 : AUI::ObjectFree(made(i)) : Next : EndIf
    ForEach Held() : fragment = Held() : fragment\Release() : Next : ClearList(Held()) : Pump(1)
  Next
  PokeI(*table + 56, saved) : CheckShutdown("Screenreader")
EndProcedure

; --- 3.4: eine Meldung, während niemand zuhört; 3.6: kein Speicher mehr ---

Procedure.l MockListening() : ProcedureReturn Listening : EndProcedure
Procedure.l MockEvent(*provider, id.l) : Live + Bool(id = #UIA_LiveRegionChangedEventId) : EndProcedure

Procedure TestLive()
  Protected *table = AUI::TestAccessTable(), listen, event, status, simple.IRawElementProviderSimple, pattern.IUnknown, edit.IValueProvider, range.IRangeValueProvider, field, number, text$ = "neu"
  simple = AUI::TestProvider(view, -1) : simple\Release()
  listen = PeekI(*table + 40) : event = PeekI(*table + 16) : PokeI(*table + 40, @MockListening()) : PokeI(*table + 16, @MockEvent())
  status = AUI::LabelCreate(view, 10, 10, 200, 24, "", 0) : AUI::ControlSetAccessibleLive(status, AUI::#Live_Polite) : Pump()
  AUI::ControlSetText(status, "Gespeichert") : Pump() : CheckQuad(Live, 1, "die Meldung kommt")
  Listening = 0 : AUI::ControlSetText(status, "Fehler") : Pump() : CheckQuad(Live, 1, "niemand hört zu")
  Listening = 1 : AUI::ControlSetText(status, "Gespeichert") : Pump() : CheckQuad(Live, 2, "danach ist derselbe Text wieder neu")
  PokeI(*table + 40, listen) : PokeI(*table + 16, event) : AUI::ObjectFree(status)

  field = AUI::TextFieldCreate(view, 10, 50, 100, 30, "alt") : number = AUI::NumberFieldCreate(view, 10, 90, 100, 30, 0, 100) : Pump()
  simple = AUI::TestProvider(field, -1) : simple\GetPatternProvider(#UIA_ValuePatternId, @pattern) : pattern\QueryInterface(?Guid_IValueProvider, @edit)
  AUI::TestFailAlloc(1) : CheckQuad(edit\SetValue(@text$) & $FFFFFFFF, $8007000E, "SetValue ohne Speicher") : AUI::TestFailAlloc(0) : CheckText(AUI::ControlGetText(field), "alt", "der alte Text bleibt")
  CheckQuad(edit\SetValue(@text$), 0, "SetValue") : CheckText(AUI::ControlGetText(field), "neu", "der neue Text") : edit\Release() : pattern\Release() : simple\Release()
  simple = AUI::TestProvider(number, -1) : simple\GetPatternProvider(#UIA_RangeValuePatternId, @pattern) : pattern\QueryInterface(?Guid_IRangeValueProvider, @range)
  AUI::TestFailAlloc(1) : CheckQuad(range\SetValue(50) & $FFFFFFFF, $8007000E, "Zahl ohne Speicher") : AUI::TestFailAlloc(0) : CheckQuad(AUI::ControlGetValue(number), 0, "die alte Zahl bleibt")
  CheckQuad(range\SetValue(50), 0, "Zahl setzen") : CheckQuad(AUI::ControlGetValue(number), 50, "die neue Zahl") : range\Release() : pattern\Release() : simple\Release()
  AUI::ObjectFree(field) : AUI::ObjectFree(number) : Pump()
EndProcedure

; --- 3.5: Tabellenkopf bei hohem Kontrast; 3.8, 3.9: Fallen in der Schnittstelle ---

Procedure TestLook()
  Protected Dim colors.l(4), table, x, y, ink, wrong, left, both, *first = AllocateMemory(#Wide * #High * 4), text$ = "eins zwei drei vier fünf sechs"
  colors(1) = $FFFFFF : colors(2) = $808080 : colors(3) = $202020 : colors(4) = $3FF23F ; Fläche, Schrift, Auswahl, Schrift darauf, gesperrt
  AUI::TestContrast(1, @colors(0)) : Pump()
  table = AUI::TableCreate(view, 0, 0, 200, 100) : AUI::TableAddColumn(table, "MMMM", 150, 0) : Pump()
  Mouse(view, #WM_MOUSEMOVE, 60, 12) : Mouse(view, #WM_LBUTTONDOWN, 60, 12) : UpdateWindow_(window) : Capture(window, #Wide, #High) : Mouse(view, #WM_LBUTTONUP, 60, 12)
  For y = 6 To 20 : For x = 6 To 140 : ink + Bool(Pixel(x, y) & 255 < $48) : wrong + Bool(Pixel(x, y) & 255 > $90) : Next : Next
  Check(Bool(ink > 20 And wrong = 0), "gedrückte Überschrift bei hohem Kontrast", ": " + Str(ink) + " richtig, " + Str(wrong) + " falsch")
  AUI::TestContrast(0, 0) : AUI::ObjectFree(table) : Pump()

  left = AUI::LabelCreate(view, 10, 10, 90, 100, text$, AUI::#Label_Wrap) : ShotAway() : CopyMemory(*Image, *first, #Wide * #High * 4) : AUI::ObjectFree(left)
  both = AUI::LabelCreate(view, 10, 10, 90, 100, text$, AUI::#Label_Wrap | AUI::#Label_Right | AUI::#Label_Center) : ShotAway()
  Check(CompareMemory(*Image, *first, #Wide * #High * 4), "rechtsbündig und zentriert zugleich zählt wie linksbündig") : AUI::ObjectFree(both) : FreeMemory(*first)

  CheckQuad(AUI::ThemeSetColor(AUI::#Theme_Light, AUI::#Palette_Accent, RGBA(255, 255, 255, 255)), 0, "RGBA() statt RGB()") : CheckError(AUI::#ErrorCode_InvalidColor, "RGBA() statt RGB()")
  CheckQuad(AUI::ThemeSetColor(AUI::#Theme_Light, AUI::#Palette_Accent, RGBA(254, 255, 255, 255)), 0, "auch dieses nicht") : CheckError(AUI::#ErrorCode_InvalidColor, "auch dieses nicht")
EndProcedure

; --- 4.1 bis 4.9: SVG aus fremder Quelle ---

Procedure.s Nested(open$, inner$, close$, count)
  Protected opened$ = ReplaceString(Space(count), " ", open$), closed$ = ReplaceString(Space(count), " ", close$)
  ProcedureReturn opened$ + inner$ + closed$
EndProcedure

Procedure.s Q(text$) ; einfache Anführungszeichen lesen sich in PureBasic besser
  ProcedureReturn "<svg xmlns='http://www.w3.org/2000/svg' xmlns:xlink='http://www.w3.org/1999/xlink' width='200' height='200'>" + text$ + "</svg>"
EndProcedure

Procedure CheckBad(name$, svg$, error, limit)
  Protected time.q = ElapsedMilliseconds(), picture
  TestLast$ = name$ : picture = AUISvg::Parse(svg$) : time = ElapsedMilliseconds() - time
  Check(Bool(picture = 0 And AUI::LastError() = error And time < limit * #Slow), name$, ": " + Str(picture) + ", Fehler " + Str(AUI::LastError()) + ", " + Str(time) + " ms")
  If picture : AUI::ObjectFree(picture) : EndIf
EndProcedure

; Zahl der Pixel, die nicht leer sind, und die Farbe in der Mitte
Procedure CheckPicture(name$, svg$, filled, middle.q, limit = 2000)
  Protected *bits = AllocateMemory(200 * 200 * 4), picture, i, sum, time.q = ElapsedMilliseconds(), color.q
  TestLast$ = name$ : picture = AUISvg::Parse(svg$)
  If picture : AUI::TestPicture(picture, *bits, 200, 200, $FF000000) : AUI::ObjectFree(picture) : EndIf
  time = ElapsedMilliseconds() - time
  For i = 0 To 200 * 200 - 1 : sum + Bool(PeekL(*bits + i * 4)) : Next : color = PeekL(*bits + (100 * 200 + 100) * 4) & $FFFFFFFF
  Check(Bool(picture And sum = filled And color = middle And time < limit * #Slow), name$, ": Fehler " + Str(AUI::LastError()) + ", " + Str(sum) + " Pixel, Mitte $" + Hex(color) + ", " + Str(time) + " ms")
  FreeMemory(*bits)
EndProcedure

Procedure CheckGui(name$, svg$, control$, expected$)
  Protected time.q = ElapsedMilliseconds(), gui
  TestLast$ = name$ : gui = AUISvg::GuiParse(view, svg$) : time = ElapsedMilliseconds() - time
  CheckText(AUI::ControlGetText(AUISvg::GuiControl(gui, control$)), expected$, name$) : Check(Bool(time < 2000 * #Slow), name$ + ", Dauer", ": " + Str(time) + " ms")
  If gui : AUI::ObjectFree(gui) : EndIf
EndProcedure

Procedure TestSvg()
  Protected i, k, text$, part$, memory.ReviewMemory, before, red$ = "<rect width='200' height='200' fill='red'/>"
  CheckBad("30000 Ebenen tief", Q(Nested("<g>", "", "</g>", 30000)), AUI::#ErrorCode_PictureTooBig, 2000)
  CheckBad("300000 Ebenen ohne Ende", "<svg>" + ReplaceString(Space(300000), " ", "<g>"), AUI::#ErrorCode_InvalidSvg, 2000)
  GetProcessMemoryInfo(GetCurrentProcess_(), @memory, SizeOf(ReviewMemory)) : before = memory\peak
  CheckPicture("lange Schriftliste, von 2000 Teilen geerbt", Q("<text x='5' y='50' font-family='" + LSet("Arial", 140000, "x") + "'>" + Nested("<tspan> </tspan>", "", "", 2000) + "</text>"), 0, 0)
  GetProcessMemoryInfo(GetCurrentProcess_(), @memory, SizeOf(ReviewMemory)) : Check(Bool(memory\peak - before < 60 << 20), "sie wird dabei nicht kopiert", ": " + Str((memory\peak - before) >> 20) + " MB")
  CheckPicture("200000 leere Angaben in style", Q("<rect width='200' height='200' fill='red' style='" + LSet("", 200000, ";") + "'/>"), 40000, $FFFF0000)
  text$ = "" : For i = 0 To 249 : part$ = "" : For k = 0 To 399 : part$ + "<g id='i" + Str(i * 400 + k) + "'/>" : Next : text$ + part$ : Next
  CheckPicture("100000 Namen", Q("<defs><rect id='erster' width='200' height='100' fill='red'/></defs>" + text$ + "<g id='letzter'/><use href='#erster'/><use href='#erster' y='100'/><use href='#i99999'/>"), 40000, $FFFF0000)
  text$ = "" : For i = 0 To 1999 : text$ + "<rect fill='x" + Str(i) + "'/>" : Next : CheckPicture("2000 verschiedene Hinweise", Q(text$ + red$), 40000, $FFFF0000)
  text$ = AUISvg::Report() : Check(Bool(CountString(text$, #LF$) <= 1001 And FindString(text$, "weitere")), "der Bericht bleibt lesbar", ": " + Str(CountString(text$, #LF$)) + " Zeilen, " + Right(text$, 60))
  CheckPicture("dicke Linie aus 4000 runden Strichen", Q("<path d='M0 100H200' stroke='#000' stroke-width='150' stroke-linecap='round' stroke-dasharray='0.025'/>"), 30000, $FF000000)
  CheckPicture("Verlauf auf durchsichtiger Füllung", Q("<linearGradient id='g'><stop offset='0' stop-color='red'/><stop offset='1' stop-color='red'/></linearGradient><g fill='rgba(0,0,0,0)'><rect width='200' height='200' fill='url(#g)'/></g>"), 40000, $FFFF0000)
  CheckPicture("symbol schneidet ab", Q("<symbol id='s' viewBox='0 0 10 10'><rect width='50' height='50' fill='red'/></symbol><use href='#s' width='20' height='20'/>"), 400, 0)
  CheckPicture("svg im svg auch", Q("<svg width='20' height='20'><rect width='100' height='100' fill='red'/></svg>"), 400, 0)
  CheckPicture("mit overflow nicht", Q("<svg width='20' height='20' overflow='visible'><rect width='200' height='200' fill='red'/></svg>"), 40000, $FFFF0000)
  CheckPicture("Deckkraft am symbol", Q("<symbol id='s' viewBox='0 0 10 10' opacity='0.5'><rect width='10' height='10' fill='red'/></symbol><use href='#s' width='200' height='200'/>"), 40000, $80800000)
  CheckGui("verborgene Schleife", Q("<g id='button-x'><rect width='90' height='30'/><text>OK</text><g id='a' display='none'><text>Hi</text><use href='#a'/><use href='#a'/></g></g>"), "button-x", "OK")
  CheckGui("verborgener Text", Q("<g id='button-x'><rect width='90' height='30'/><text>Speichern</text><text display='none'>Alt</text><text visibility='hidden'>Neu</text></g>"), "button-x", "Speichern")
  CheckGui("switch", Q("<g id='button-x'><rect width='90' height='20'/><switch><text systemLanguage='xx'>Ukendt</text><text>Save</text><text>Zuviel</text></switch></g>"), "button-x", "Save")
EndProcedure

; --- 5.1, 5.3 bis 5.6: SVG in der Nachprüfung ---

Procedure.s Double(inner$, levels) ; inner$ hat die id d0, und d<levels> zeigt es 2^levels mal
  Protected i, text$ = "<defs>" + inner$
  For i = 1 To levels : text$ + "<g id='d" + Str(i) + "'><use href='#d" + Str(i - 1) + "'/><use href='#d" + Str(i - 1) + "'/></g>" : Next
  ProcedureReturn text$ + "</defs><use href='#d" + Str(levels) + "'/>"
EndProcedure

Procedure.s Rules(count) ; .a1{fill:lime}.a2{fill:lime}...
  Protected i, k, text$, part$
  For i = 0 To count / 400 - 1 : part$ = "" : For k = 1 To 400 : part$ + ".a" + Str(i * 400 + k) + "{fill:lime}" : Next : text$ + part$ : Next
  ProcedureReturn "<style>" + text$ + "</style>"
EndProcedure

Procedure CheckGuiBad(name$, svg$)
  Protected time.q = ElapsedMilliseconds(), gui
  TestLast$ = name$ : gui = AUISvg::GuiParse(view, svg$) : time = ElapsedMilliseconds() - time
  Check(Bool(gui = 0 And AUI::LastError() = AUI::#ErrorCode_PictureTooBig And time < 5000 * #Slow), name$, ": " + Str(gui) + ", Fehler " + Str(AUI::LastError()) + ", " + Str(time) + " ms")
  If gui : AUI::ObjectFree(gui) : EndIf
EndProcedure

Procedure CheckReport(line$, name$) ; line$ mit ! davor darf nicht dastehen
  Protected found = Bool(FindString(AUISvg::Report(), LTrim(line$, "!")))
  Check(Bool(found = Bool(Left(line$, 1) <> "!")), name$, ": " + ReplaceString(AUISvg::Report(), #LF$, "; "))
EndProcedure

Procedure TestSvgAgain()
  Protected i, k, text$, red$ = "<rect width='200' height='200' fill='red'/>", box$ = "<g id='button-x'><rect width='90' height='30'/>", big$ = "<rect x='-300' y='-300' width='900' height='900' fill='red'/>"
  ; Wenige Zeichen, die sich vervielfachen
  CheckGuiBad("Beschriftung aus 400 Mio Zeichen", Q(box$ + Double("<text id='d0'>" + LSet("", 100000, "abcdefgh ") + "</text>", 12) + "</g>"))
  For i = 1 To 400 : text$ + "<g id='button-" + Str(i) + "'><rect width='9' height='9'/><use href='#t'/></g>" : Next
  CheckGuiBad("400 Beschriftungen aus je 90000 Zeichen", Q("<defs><text id='t'>" + LSet("", 90000, "x") + "</text></defs>" + text$))
  CheckPicture("eine lange Regel für 1600 Klassen", Q("<style>" + ReplaceString(Space(1600), " ", ".a,") + ".b{" + ReplaceString(Space(250000), " ", "x:y;") + "}</style>" + red$), 40000, $FFFF0000)
  CheckBad("2 Mio Selektoren", Q("<style>" + ReplaceString(Space(2000000), " ", "a,") + "b{fill:red}</style>" + red$), AUI::#ErrorCode_PictureTooBig, 5000)
  CheckPicture("40000 Regeln", Q(Rules(40000) + "<rect class='a39999' width='200' height='200'/>"), 40000, $FF00FF00)
  CheckPicture("4000 Regeln für 30000 Elemente", Q(Rules(4000) + ReplaceString(Space(30000), " ", "<g class='b c'/>") + "<rect class='b a4000' width='200' height='200'/>"), 40000, $FF00FF00)
  CheckPicture("100000 Kommentare in style", Q("<style>" + ReplaceString(Space(100000), " ", "/*x*/") + "rect{fill:red}/* ohne Ende</style><rect width='200' height='200'/>"), 40000, $FFFF0000)
  CheckPicture("transform aus 100000 Teilen", Q("<g transform='" + ReplaceString(Space(100000), " ", "scale(1)") + "'>" + red$ + "</g>"), 40000, $FFFF0000)
  CheckBad("transform mit 1 Mio Zeichen, 16384-fach", Q(Double("<rect id='d0' width='9' height='9' transform='" + Space(1000000) + "'/>", 14)), AUI::#ErrorCode_PictureTooBig, 10000)
  CheckBad("Verlauf aus 10000 Stellen für 10000 Formen", Q("<linearGradient id='g'>" + ReplaceString(Space(10000), " ", "<stop offset='0.5' stop-color='red'/>") + "</linearGradient><g fill='url(#g)'>" + ReplaceString(Space(10000), " ", "<rect width='9' height='9'/>") + "</g>"), AUI::#ErrorCode_PictureTooBig, 15000)
  CheckPicture("clipPath aus 100000 Teilen, 16384-fach", Q("<clipPath id='c'>" + ReplaceString(Space(100000), " ", "<g/>") + "</clipPath>" + Double("<g id='d0' clip-path='url(#c)'/>", 14) + red$), 40000, $FFFF0000)
  ; Dasselbe an Stellen, die der erste Entwurf der Grenze übersah
  CheckGuiBad("text aus 850000 Leerzeichen, 16384-fach", Q(Double("<text id='d0'>" + ReplaceString(Space(9), " ", Space(95000) + "<tspan/>") + "</text>", 14)))
  CheckPicture("class mit 800000 Zeichen und 10000 Regeln", Q("<style>" + ReplaceString(Space(10000), " ", ".a{}") + ".a{fill:red}</style>" + Double("<rect id='d0' class='" + LSet("", 800000, "x") + " a' width='200' height='200'/>", 5)), 40000, $FFFF0000)
  CheckBad("clipPath mit 900000 Leerzeichen, 32768-fach", Q("<clipPath id='c'><rect width='" + Space(900000) + "9' height='9'/></clipPath>" + Double("<rect id='d0' width='9' height='9' clip-path='url(#c)'/>", 15)), AUI::#ErrorCode_PictureTooBig, 5000)
  CheckBad("Verlauf mit 900000 Leerzeichen, 65536-fach", Q("<linearGradient id='g' x1='" + Space(900000) + "0'><stop/><stop offset='1'/></linearGradient>" + Double("<rect id='d0' width='9' height='9' fill='url(#g)'/>", 16)), AUI::#ErrorCode_PictureTooBig, 5000)
  CheckBad("switch mit 900000 Zeichen, 65536-fach", Q(Double("<switch id='d0'><g systemLanguage='" + LSet("", 900000, "x") + "'/></switch>", 16)), AUI::#ErrorCode_PictureTooBig, 5000)
  CheckBad("Elementname aus 900000 Zeichen", Q("<" + LSet("", 900000, "x") + "/>"), AUI::#ErrorCode_InvalidSvg, 5000)
  CheckBad("Attributname aus 900000 Zeichen, 65536-fach", Q(Double("<g id='d0' " + LSet("", 900000, "x") + "=''/>", 16)), AUI::#ErrorCode_PictureTooBig, 5000)
  text$ = "" : For i = 0 To 511 : text$ + "<g id='" + LSet("", 900, "n") : For k = 0 To 8 : text$ + StringField("Aa BB", 1 + (i >> k & 1), " ") : Next : text$ + "'/>" : Next ; alle im selben Fach
  CheckBad("512 gleich verteilte Namen, 131072-fach", Q(text$ + Double("<use id='d0' href='#" + LSet("", 900, "n") + "AaAaAaAaAaAaAaAaAa'/>", 17)), AUI::#ErrorCode_PictureTooBig, 5000)
  CheckPicture("transform mit Umbruch vor der Klammer", Q("<rect width='100' height='100' fill='red' transform='scale&#10;&#9;(2) , translate (0,0)'/>"), 40000, $FFFF0000) : CheckReport("!transform", "das ist erlaubt")
  ; Reihenfolge der Regeln
  CheckPicture("die spätere Klasse gilt, nicht die letzte in class", Q("<style>.a{fill:lime}.b{fill:red}</style><rect class='b a' width='200' height='200'/>"), 40000, $FFFF0000)
  CheckPicture("Element mit Klasse vor Klasse", Q("<style>rect.a{fill:red}.b{fill:lime}*{fill:blue}rect{fill:blue}</style><rect class='a b' width='200' height='200'/>"), 40000, $FFFF0000)
  CheckPicture("Name mit Klasse", Q("<style>#r{fill:red}#r.b{fill:blue}#r.a{stroke:none}</style><rect id='r' class='a' width='200' height='200'/>"), 40000, $FFFF0000)
  CheckPicture("Name vor allem, mehrfache Klassen schaden nicht", Q("<style>#r{fill:red}rect.a,.a{fill:lime}rect#x,g{fill:blue}</style><rect id='r' class='a  a x' width='200' height='200'/>"), 40000, $FFFF0000)
  CheckPicture("Kommentar, @media und @import", Q("<style>@import url(x);/*rect{fill:blue}*/@media print{rect{fill:blue}g{}}rect/**/{fill:/**/red}</style><rect width='200' height='200'/>"), 40000, $FFFF0000)
  CheckReport("CSS @import: 1" + #LF$, "@import steht im Bericht") : CheckReport("CSS @media: 1" + #LF$, "@media auch")
  CheckPicture("leere Namen in Regeln", Q("<style>.{fill:blue}#{fill:blue}rect.{fill:blue}</style><rect width='200' height='200' fill='red'/>"), 40000, $FFFF0000)
  ; 5.4: <use> gibt <svg> die Größe vor
  CheckPicture("use mit Größe auf svg", Q("<defs><svg id='s' width='10' height='10'>" + red$ + "</svg></defs><use href='#s' width='50' height='50'/>"), 2500, 0)
  CheckPicture("mit viewBox", Q("<defs><svg id='s' viewBox='0 0 10 10' width='10' height='10'>" + big$ + "</svg></defs><use href='#s' width='50' height='40'/>"), 2000, 0)
  CheckPicture("ohne Größe am use gilt die eigene", Q("<defs><svg id='s' width='10' height='10'>" + red$ + "</svg></defs><use href='#s' height='20'/>"), 200, 0)
  CheckPicture("und nur dort", Q("<defs><svg id='s' width='10' height='10'>" + red$ + "</svg></defs><use href='#s' width='50' height='50'/><use href='#s' x='150'/>"), 2600, 0)
  ; 5.5: verborgener Text ist kein Titel
  text$ = "<g id='group-x'><rect width='150' height='90'/>"
  CheckGui("Titel, verborgen", Q(text$ + "<text display='none'>Alt</text><text visibility='hidden'>Alt</text><g style='display:none'><text>Alt</text></g><text>Neu</text><text>Zuviel</text></g>"), "group-x", "Neu")
  CheckGui("Titel aus switch", Q(text$ + "<switch><text systemLanguage='xx'>Ukendt</text><text>Titel</text></switch></g>"), "group-x", "Titel")
  CheckGui("Titel, nicht aus einem Control", Q(text$ + "<g id='button-y'><rect width='60' height='20'/><text>Knopf</text></g><g><text>Titel</text></g></g>"), "group-x", "Titel")
  CheckGui("verborgenes tspan", Q(box$ + "<text>O<tspan>K</tspan><tspan display='none'>Alt</tspan><tspan visibility='hidden'>Alt</tspan></text></g>"), "button-x", "OK")
  CheckGui("title in text", Q(box$ + "<text><title>Hinweis</title>OK<desc>Hinweis</desc></text></g>"), "button-x", "OK")
  CheckGui("Zeilen und Leerraum", Q(box$ + "<text xml:space='preserve'>  Zwei  <tspan x='0' dy='9'>Zeilen" + #TAB$ + #LF$ + "</tspan></text><text>Text</text></g>"), "button-x", "Zwei Zeilen Text")
  CheckGui("symbol zählt nur mit use", Q(box$ + "<symbol id='s'><text>OK</text></symbol><use href='#s'/></g>"), "button-x", "OK")
  ; 5.6: Ausschnitt von symbol und svg
  CheckPicture("Breite 0", Q("<svg width='0' height='20'>" + red$ + "</svg><svg width='20' height='0' overflow='visible'>" + red$ + "</svg><rect width='1' height='1'/>"), 1, 0)
  CheckPicture("symbol mit Breite 0", Q("<symbol id='s'>" + red$ + "</symbol><use href='#s' width='0' height='20'/><rect width='1' height='1'/>"), 1, 0)
  text$ = "<symbol id='s' viewBox='0 0 10 10'>" + big$ + "</symbol><use href='#s' width='50' height='40' transform='translate(100 100) rotate("
  CheckPicture("symbol um 90 Grad gedreht", Q(text$ + "90)'/>"), 2000, 0) : CheckReport("!Ausschnitt", "das ist genau")
  AUI::ObjectFree(AUISvg::Parse(Q(text$ + "45)'/>"))) : CheckReport("gedrehter Ausschnitt: 1" + #LF$, "um 45 Grad nicht, das steht im Bericht")
EndProcedure

; Wächst der Speicher, wenn dasselbe immer wieder gelesen wird? PureBasics eigene Texte zählt AUI::Shutdown() nicht
Procedure.q Used()
  Protected memory.ReviewMemory
  GetProcessMemoryInfo(GetCurrentProcess_(), @memory, SizeOf(ReviewMemory)) : ProcedureReturn memory\rest[5] ; PagefileUsage
EndProcedure

Procedure CheckGrowth(name$, svg$, gui)
  Protected i, handle, before.q
  TestLast$ = name$
  For i = 1 To 700
    If i = 200 : before = Used() : EndIf
    If gui : handle = AUISvg::GuiParse(view, svg$) : Else : handle = AUISvg::Parse(svg$) : EndIf
    If handle : AUI::ObjectFree(handle) : EndIf
    If i % 50 = 0 : Pump() : EndIf
  Next
  Check(Bool(Used() - before < 2 << 20), name$, ": " + Str((Used() - before) >> 10) + " KB")
EndProcedure

Procedure TestGrowth()
  Protected text$, long$ = " x" + LSet("", 200, "y") + "='1' z" + LSet("", 200, "y") + "='2'"
  text$ = Q("<g id='group-x'><rect width='150' height='90'" + long$ + "/>" + ReplaceString(Space(20), " ", "<g" + long$ + "><path d='M0 0'" + long$ + "/></g>") + "</g>")
  CheckGrowth("viele Attribute, 500-mal gelesen", text$, #False) : CheckGrowth("dasselbe als Oberfläche", text$, #True)
  text$ = "<linearGradient id='theme-text'><stop/></linearGradient><linearGradient id='g' spreadMethod='" + LSet("", 200, "x") + "'><stop/><stop offset='1' stop-color='var(--theme-text)'/></linearGradient>"
  text$ + "<g transform='" + LSet("", 2000, "x") + "(1)'/><rect width='9' height='9' fill='url(#theme-text)' stroke='url(#g)'/><rect fill='var(--" + LSet("", 900, "x") + ")'/>"
  CheckGrowth("Farben, Verläufe und Unbekanntes", Q(text$ + ReplaceString(Space(20), " ", "<use href='#g'/><rect width='9' height='9' fill='url(#g)' stroke='var(--theme-accent)'/>")), #False)
  CheckGrowth("Schriften", Q(ReplaceString(Space(20), " ", "<text y='9' font-family=', ,Gibtsnicht" + LSet("", 200, "x") + ",sans-serif'>a</text>")), #False)
EndProcedure

; --- 4.10, 4.11: Diagramme ---

Procedure TestChart()
  Protected chart = AUIChart::Create(view, 0, 0, 400, 300, "D", 0), i
  AUIChart::SeriesAdd(chart, "a") : For i = 0 To 9 : AUIChart::ValueAdd(chart, 0, i) : AUIChart::LabelSet(chart, i, "S" + i) : Next : Pump()
  For i = 0 To 3
    TestLast$ = "ControlSetRange an einem Diagramm"
    CheckQuad(AUI::ControlSetRange(chart, -Pow(100, i), -Pow(100, i)), 0, "Stellen gehören dem Diagramm") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetRange")
    Pump() : AUI::ControlSetText(chart, "Titel " + i) : Pump()
  Next
  CheckText(AUIChart::ValueText(chart, -1), "", "vor der ersten Stelle ist nichts") : CheckText(AUIChart::ValueText(chart, -100000000), "", "auch nicht weit davor")
  CheckQuad(AUI::ControlSetAccessibleName(chart, "x"), 0, "es nennt sich selbst") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetAccessibleName")
  AUI::ObjectFree(chart) : Pump()
EndProcedure

; Andere eigene Controls behalten beide Funktionen
Procedure.l PlainCallback(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
EndProcedure

Procedure TestCustom()
  Protected custom = AUI::CustomCreate(view, 0, 0, 50, 50, "", AUI::#Role_Slider, @PlainCallback(), 0)
  CheckQuad(AUI::ControlSetRange(custom, 1, 5), 1, "ControlSetRange für ein eigenes Control") : CheckQuad(AUI::ControlSetAccessibleName(custom, "x"), 1, "ControlSetAccessibleName auch")
  AUI::ObjectFree(custom) : Pump()
EndProcedure

; --- Ablauf ---

OpenTestWindow(0, #W, #H) : CheckQuad(AUI::Init(), 1, "Init") : NewView()
TestShutdown()
TestLastError()
TestWheel()
TestIme(0, "Textfeld", "abnihongox") : TestIme(1, "Textfeld, dann woanders", "abnihongo")
TestIme(2, "Editor", "abnihongox") : TestIme(3, "Editor, dann woanders", "abnihongo") : TestIme(4, "Editor, Text gewählt", "")
TestEditorShortage()
TestEditorText()
TestRange()
TestSort()
TestHuge()
TestAccess()
TestLive()
TestLook()
TestSvg()
TestSvgAgain()
TestGrowth()
TestChart()
Read.l readB : Read.l readC
Check(Bool(readA = 11 And readB = 22 And readC = 33), "Read liest dort weiter, wo das Programm war", ": " + Str(readA) + ", " + Str(readB) + ", " + Str(readC))
TestCustom()
CheckQuad(AUI::Shutdown(), 0, "Lecks")
TestEnd()
