; Access.pbi - gemeinsame Hilfen der Tests für UI Automation: startet den Client und fragt ihn aus
;
; Vorher UiaClient.pbi und Window.pbi einbinden. Während der Client arbeitet, holt dieses Programm seine
; Nachrichten ab, wie jedes Programm mit einem Fenster.

#Silent = "" ; keine Ereignisse
#Gone = "80040201" : #Locked = "80040200" : #Refused = "80131509" : #Invalid = "80070057" ; HRESULT

Global Client, Root ; Root = Element der View

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

; Wartet auf die Antwort des Clients. Andere Zeilen stammen vom Debugger
Procedure.s Answer()
  Protected line$, start = ElapsedMilliseconds()
  Repeat
    While AvailableProgramOutput(Client) = 0
      Pump(1)
      If ElapsedMilliseconds() - start > 10000 Or ProgramRunning(Client) = 0 : ProcedureReturn "keine Antwort" : EndIf
    Wend
    line$ = ReadProgramString(Client, #PB_UTF8)
  Until Left(line$, 1) = ">"
  ProcedureReturn Mid(line$, 2)
EndProcedure

Procedure.s Ask(verb$, a$ = "", b$ = "", c$ = "", d$ = "", e$ = "")
  If Client = 0 : ProcedureReturn "kein Client" : EndIf
  WriteProgramStringN(Client, verb$ + #T + a$ + #T + b$ + #T + c$ + #T + d$ + #T + e$, #PB_UTF8)
  ProcedureReturn Answer()
EndProcedure

; Sucht ein Element nach Namen und Art. Ergebnis: seine Nummer im Client oder -1
Procedure Find(name$, type = 0, from = 0)
  Protected type$
  If type : type$ = Str(type) : EndIf
  If from = 0 : from = Root : EndIf
  ProcedureReturn Val(Ask("find", Str(from), name$, type$))
EndProcedure

Procedure.s Get(element, property)
  ProcedureReturn Ask("get", Str(element), Str(property))
EndProcedure

Procedure.s Act(element, verb$, a$ = "", b$ = "")
  Protected result$ = Ask("act", Str(element), verb$, a$, b$)
  Pump()
  ProcedureReturn result$
EndProcedure

; Zelle einer Tabelle, Zeile und Spalte ab 0
Procedure CellOf(element, row, column)
  ProcedureReturn Val(Ask("cell", Str(element), Str(row), Str(column)))
EndProcedure

Procedure Walk(element, direction$)
  ProcedureReturn Val(Ask("step", Str(element), direction$))
EndProcedure

Procedure.s Tree(element = 0, kind$ = "raw")
  If element = 0 : element = Root : EndIf
  ProcedureReturn Ask("tree", Str(element), kind$)
EndProcedure

; Holt die Ereignisse seit dem letzten Mal, nach dem Alphabet und mit Komma getrennt.
; Eingabe: windows = 1 ohne die Meldung neuer Kinder, siehe UiaTakeEvents()
Procedure CheckNews(expected$, name$, windows = #False)
  Pump()
  CheckText(Ask("events", Str(Bool(expected$ <> "") * (CountString(expected$, ",") + 1)), Str(windows)), expected$, name$)
EndProcedure

; Lässt alle Ereignisse bis hierher weg
Procedure SkipNews()
  Pump() : Ask("events", "0")
EndProcedure

Procedure StartClient()
  Client = RunProgram(ProgramFilename(), "client", "", #PB_Program_Open | #PB_Program_Read | #PB_Program_Write | #PB_Program_Hide)
  Root = Val(Ask("window", Str(window)))
  Check(Bool(Root > 0), "der Client findet die View", " " + Ask("error"))
  ; Sonst wartet er vor jeder Aktion zwei Sekunden auf den Vordergrund, den es auf diesem Desktop nicht gibt
  CheckText(Ask("autofocus", "0"), "0", "ohne Vordergrund")
EndProcedure

Procedure StopClient()
  If Client
    CloseProgram(Client) : Client = 0
  EndIf
EndProcedure

; Alles, was ein Element von sich sagt. Was es dort nicht gibt, fehlt. Die Lage ist die in der View
Procedure.s Describe(element)
  Protected property, name$, value$, values$, all$, list$, i, origin.POINT
  ClientToScreen_(window, @origin)
  Restore Properties
  Repeat
    Read.i property : Read.s name$
    If property : list$ + "," + Str(property) : EndIf
  Until property = 0
  values$ = Ask("all", Str(element), Mid(list$, 2))
  Restore Properties
  Repeat
    Read.i property : Read.s name$
    If property = 0 : Break : EndIf
    i + 1 : value$ = StringField(values$, i, "|")
    If property = #UIA_BoundingRectanglePropertyId And value$ <> "-"
      value$ = Str(Val(StringField(value$, 1, ",")) - origin\x) + "," + Str(Val(StringField(value$, 2, ",")) - origin\y) + "," + StringField(value$, 3, ",") + "," + StringField(value$, 4, ",")
    EndIf
    If Left(name$, 1) = "+"
      If value$ = "1" : all$ + " " + name$ : EndIf
    ElseIf value$ <> "-"
      all$ + " " + name$ + "=" + value$
    EndIf
  ForEver
  ProcedureReturn Mid(all$, 2)

  DataSection
    Properties:
    Data.i #UIA_NamePropertyId : Data.s "Name"
    Data.i #UIA_LabeledByPropertyId : Data.s "Label"
    Data.i #UIA_HelpTextPropertyId : Data.s "Hilfe"
    Data.i #UIA_AcceleratorKeyPropertyId : Data.s "Tasten"
    Data.i #UIA_AccessKeyPropertyId : Data.s "Alt"
    Data.i #UIA_HeadingLevelPropertyId : Data.s "Ebene"
    Data.i #UIA_LandmarkTypePropertyId : Data.s "Bereich"
    Data.i #UIA_LocalizedLandmarkTypePropertyId : Data.s "Bereichsname"
    Data.i #UIA_LiveSettingPropertyId : Data.s "Live"
    Data.i #UIA_BoundingRectanglePropertyId : Data.s "Lage"
    Data.i #UIA_IsOffscreenPropertyId : Data.s "+verborgen"
    Data.i #UIA_IsKeyboardFocusablePropertyId : Data.s "+fokussierbar"
    Data.i #UIA_IsEnabledPropertyId : Data.s "+benutzbar"
    Data.i #UIA_IsPasswordPropertyId : Data.s "+Passwort"
    Data.i #UIA_PositionInSetPropertyId : Data.s "Nr"
    Data.i #UIA_SizeOfSetPropertyId : Data.s "von"
    Data.i #UIA_OrientationPropertyId : Data.s "Richtung"
    Data.i #UIA_ValueValuePropertyId : Data.s "Wert"
    Data.i #UIA_ValueIsReadOnlyPropertyId : Data.s "+fest"
    Data.i #UIA_ToggleToggleStatePropertyId : Data.s "Haken"
    Data.i #UIA_RangeValueValuePropertyId : Data.s "Zahl"
    Data.i #UIA_RangeValueMinimumPropertyId : Data.s "von"
    Data.i #UIA_RangeValueMaximumPropertyId : Data.s "bis"
    Data.i #UIA_RangeValueSmallChangePropertyId : Data.s "Schritt"
    Data.i #UIA_RangeValueLargeChangePropertyId : Data.s "Sprung"
    Data.i #UIA_RangeValueIsReadOnlyPropertyId : Data.s "+fest"
    Data.i #UIA_SelectionItemIsSelectedPropertyId : Data.s "gewählt"
    Data.i #UIA_SelectionItemSelectionContainerPropertyId : Data.s "in"
    Data.i #UIA_SelectionCanSelectMultiplePropertyId : Data.s "mehrere"
    Data.i #UIA_ExpandCollapseExpandCollapseStatePropertyId : Data.s "offen"
    Data.i #UIA_ScrollVerticalScrollPercentPropertyId : Data.s "Stelle"
    Data.i #UIA_ScrollVerticalViewSizePropertyId : Data.s "Ausschnitt"
    Data.i #UIA_ScrollVerticallyScrollablePropertyId : Data.s "+scrollbar"
    Data.i #UIA_ScrollHorizontalScrollPercentPropertyId : Data.s "Stelle"
    Data.i #UIA_ScrollHorizontallyScrollablePropertyId : Data.s "+quer"
    Data.i #UIA_GridRowCountPropertyId : Data.s "Zeilen"
    Data.i #UIA_GridColumnCountPropertyId : Data.s "Spalten"
    Data.i #UIA_GridItemRowPropertyId : Data.s "Zeile"
    Data.i #UIA_GridItemColumnPropertyId : Data.s "Spalte"
    Data.i #UIA_GridItemRowSpanPropertyId : Data.s "hoch"
    Data.i #UIA_GridItemColumnSpanPropertyId : Data.s "breit"
    Data.i #UIA_GridItemContainingGridPropertyId : Data.s "in"
    Data.i #UIA_TableRowOrColumnMajorPropertyId : Data.s "Folge"
    Data.i #UIA_IsInvokePatternAvailablePropertyId : Data.s "+Invoke"
    Data.i #UIA_IsTogglePatternAvailablePropertyId : Data.s "+Toggle"
    Data.i #UIA_IsValuePatternAvailablePropertyId : Data.s "+Value"
    Data.i #UIA_IsRangeValuePatternAvailablePropertyId : Data.s "+RangeValue"
    Data.i #UIA_IsSelectionPatternAvailablePropertyId : Data.s "+Selection"
    Data.i #UIA_IsSelectionItemPatternAvailablePropertyId : Data.s "+SelectionItem"
    Data.i #UIA_IsExpandCollapsePatternAvailablePropertyId : Data.s "+ExpandCollapse"
    Data.i #UIA_IsScrollPatternAvailablePropertyId : Data.s "+Scroll"
    Data.i #UIA_IsScrollItemPatternAvailablePropertyId : Data.s "+ScrollItem"
    Data.i #UIA_IsTextPatternAvailablePropertyId : Data.s "+Text"
    Data.i #UIA_IsGridPatternAvailablePropertyId : Data.s "+Grid"
    Data.i #UIA_IsGridItemPatternAvailablePropertyId : Data.s "+GridItem"
    Data.i #UIA_IsTablePatternAvailablePropertyId : Data.s "+Table"
    Data.i #UIA_IsTableItemPatternAvailablePropertyId : Data.s "+TableItem"
    Data.i 0 : Data.s ""
  EndDataSection
EndProcedure

Procedure CheckElement(element, expected$, name$)
  CheckText(Describe(element), expected$, name$)
EndProcedure
