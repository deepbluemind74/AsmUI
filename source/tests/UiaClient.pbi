; UiaClient.pbi - ein Client für UI Automation, wie es ein Screenreader ist, nur für die Tests
;
; Das Testprogramm startet sich mit dem Parameter "client" noch einmal. Dieser zweite Prozess sieht die
; Controls nur über Windows. Er bekommt je Zeile einen Auftrag und antwortet mit einer Zeile, die Teile
; eines Auftrags trennt ein Tabulator. Elemente und Textbereiche behält er unter einer Nummer, bis er
; endet. Vorher Test.pbi einbinden, das Testprogramm ruft am Anfang UiaClientRun() auf.

XIncludeFile "Uia.pbi"

#T = Chr(9)
#UiaEvents = 512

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

Structure UiaEvent
  id.l
  type.l   ; Art des Elements
  *name    ; BSTR
  *text    ; BSTR
  number.d
EndStructure

Structure UiaHandler
  *table
  method.i[4]
  *iid
EndStructure

Global Uia.IUIAutomation2, Dim UiaElement.IUIAutomationElement(2000), UiaElements
Global Dim UiaRange.IUIAutomationTextRange(400), UiaRanges, UiaLast.l
Global Dim UiaEvents.UiaEvent(#UiaEvents), UiaEventCount, UiaLock, UiaProcess, *UiaFramework = @"AsmUI"

; Ordnet einer Nummer aus dem SDK ihren Namen zu, damit ein Fehlschlag lesbar ist
Procedure.s UiaTypeName(type)
  Select type
    Case #UIA_ButtonControlTypeId : ProcedureReturn "Button"
    Case #UIA_CheckBoxControlTypeId : ProcedureReturn "CheckBox"
    Case #UIA_ComboBoxControlTypeId : ProcedureReturn "ComboBox"
    Case #UIA_EditControlTypeId : ProcedureReturn "Edit"
    Case #UIA_ImageControlTypeId : ProcedureReturn "Image"
    Case #UIA_ListControlTypeId : ProcedureReturn "List"
    Case #UIA_ListItemControlTypeId : ProcedureReturn "Item"
    Case #UIA_MenuControlTypeId : ProcedureReturn "Menu"
    Case #UIA_MenuItemControlTypeId : ProcedureReturn "MenuItem"
    Case #UIA_MenuBarControlTypeId : ProcedureReturn "MenuBar"
    Case #UIA_PaneControlTypeId : ProcedureReturn "Pane"
    Case #UIA_ProgressBarControlTypeId : ProcedureReturn "Progress"
    Case #UIA_RadioButtonControlTypeId : ProcedureReturn "Radio"
    Case #UIA_SeparatorControlTypeId : ProcedureReturn "Separator"
    Case #UIA_SliderControlTypeId : ProcedureReturn "Slider"
    Case #UIA_TextControlTypeId : ProcedureReturn "Text"
    Case #UIA_ToolTipControlTypeId : ProcedureReturn "ToolTip"
    Case #UIA_TabControlTypeId : ProcedureReturn "Tab"
    Case #UIA_TabItemControlTypeId : ProcedureReturn "TabItem"
    Case #UIA_GroupControlTypeId : ProcedureReturn "Group"
    Case #UIA_SpinnerControlTypeId : ProcedureReturn "Spinner"
    Case #UIA_DataGridControlTypeId : ProcedureReturn "Grid"
    Case #UIA_DataItemControlTypeId : ProcedureReturn "Row"
    Case #UIA_HeaderControlTypeId : ProcedureReturn "Head"
    Case #UIA_HeaderItemControlTypeId : ProcedureReturn "Column"
  EndSelect
  ProcedureReturn Str(type)
EndProcedure

Procedure.s UiaBstr(*text)
  Protected text$
  If *text : text$ = PeekS(*text) : SysFreeString_(*text) : EndIf
  ProcedureReturn text$
EndProcedure

; Behält ein Element unter einer Nummer, 0 = keins ergibt -1
Procedure.s UiaKeep(element)
  If element = 0 : ProcedureReturn "-1" : EndIf
  UiaElements + 1 : UiaElement(UiaElements) = element
  ProcedureReturn Str(UiaElements)
EndProcedure

Procedure.s UiaKeepRange(range)
  If range = 0 : ProcedureReturn "-1" : EndIf
  UiaRanges + 1 : UiaRange(UiaRanges) = range
  ProcedureReturn Str(UiaRanges)
EndProcedure

; Zahlen eines SAFEARRAY aus double
Procedure.s UiaDoubles(*array)
  Protected text$, low.l, high.l, i.l, value.d
  If *array = 0 : ProcedureReturn "" : EndIf
  SafeArrayGetLBound_(*array, 1, @low) : SafeArrayGetUBound_(*array, 1, @high)
  For i = low To high
    SafeArrayGetElement_(*array, @i, @value)
    text$ + "," + StrD(value, 0)
  Next
  ProcedureReturn Mid(text$, 2)
EndProcedure

; Mit höchstens 3 Nachkommastellen
Procedure.s UiaNumber(number.d)
  ProcedureReturn RTrim(RTrim(StrD(number, 3), "0"), ".")
EndProcedure

; Wert als Text. Ein Element steht für seinen Namen, "-" heißt: gibt es nicht
Procedure.s UiaValue(*value.UiaVariant)
  Protected text$, name, element.IUIAutomationElement, none, unknown.IUnknown = *value\p
  Select *value\vt & $FFFF
    Case #VT_EMPTY : text$ = "leer"
    Case #VT_BSTR : text$ = PeekS(*value\p)
    Case #VT_BOOL : text$ = Str(Bool(*value\l & $FFFF))
    Case #VT_I4 : text$ = Str(*value\l)
    Case #VT_R8 : text$ = UiaNumber(*value\d)
    Case #VT_ARRAY | #VT_R8 : text$ = UiaDoubles(*value\p)
    Case #VT_UNKNOWN
      Uia\get_ReservedNotSupportedValue(@none)
      If *value\p = none
        text$ = "-"
      ElseIf unknown
        unknown\QueryInterface(?Guid_IUIAutomationElement, @element)
        If element : element\get_CurrentName(@name) : text$ = UiaBstr(name) : element\Release() : EndIf
      EndIf
    Default : text$ = "VT " + Str(*value\vt)
  EndSelect
  VariantClear_(*value)
  ProcedureReturn text$
EndProcedure

; Der Baum unter einem Element in einer Zeile: Art Name[Kinder,...]
Procedure.s UiaTree(walker.IUIAutomationTreeWalker, element.IUIAutomationElement, depth = 0)
  Protected type.l, name, child.IUIAutomationElement, after.IUIAutomationElement, text$, all$
  element\get_CurrentControlType(@type) : element\get_CurrentName(@name)
  text$ = Trim(UiaTypeName(type) + " " + UiaBstr(name))
  If depth < 10 : walker\GetFirstChildElement(element, @child) : EndIf
  While child
    all$ + "," + UiaTree(walker, child, depth + 1)
    after = 0 : walker\GetNextSiblingElement(child, @after)
    child\Release() : child = after
  Wend
  If all$ : text$ + "[" + Mid(all$, 2) + "]" : EndIf
  ProcedureReturn text$
EndProcedure

; --- Ereignisse ----------------------------------------------------------------------------------
; Sie kommen in Threads von UIA an, dort sind Strings von PureBasic nicht erlaubt.

Procedure UiaRecord(element.IUIAutomationElement, id.l, *value.UiaVariant, number.d)
  Protected *event.UiaEvent, process.l, *framework, ours
  If element = 0 : ProcedureReturn : EndIf
  element\get_CachedProcessId(@process) : element\get_CachedFrameworkId(@*framework)
  ours = Bool(process = UiaProcess And *framework And lstrcmp_(*framework, *UiaFramework) = 0) : SysFreeString_(*framework)
  If ours = 0 : ProcedureReturn : EndIf ; auch andere Programme und die Fenster von PureBasic melden sich
  LockMutex(UiaLock)
  If UiaEventCount < #UiaEvents
    *event = @UiaEvents(UiaEventCount) : UiaEventCount + 1
    *event\id = id : *event\number = number : *event\text = 0 : *event\name = 0
    element\get_CachedName(@*event\name) : element\get_CachedControlType(@*event\type)
    If *value
      Select *value\vt & $FFFF
        Case #VT_BSTR : *event\text = SysAllocString_(*value\p)
        Case #VT_BOOL : *event\number = Bool(*value\l & $FFFF)
        Case #VT_I4 : *event\number = *value\l
        Case #VT_R8 : *event\number = *value\d
      EndSelect
    EndIf
  EndIf
  UnlockMutex(UiaLock)
EndProcedure

Procedure.l UiaHandlerQuery(*this.UiaHandler, *iid, *result.Integer)
  *result\i = 0
  If CompareMemory(*iid, ?Guid_IUnknown, 16) Or CompareMemory(*iid, *this\iid, 16)
    *result\i = *this
    ProcedureReturn 0
  EndIf
  ProcedureReturn $80004002 ; E_NOINTERFACE
EndProcedure

Procedure.l UiaHandlerCount(*this)
  ProcedureReturn 1
EndProcedure

Procedure.l UiaOnEvent(*this, element, id.l)
  UiaRecord(element, id, 0, 0)
EndProcedure

Procedure.l UiaOnProperty(*this, element, id.l, *value)
  UiaRecord(element, id, *value, 0)
EndProcedure

Procedure.l UiaOnStructure(*this, element, change.l, *id)
  UiaRecord(element, #UIA_StructureChangedEventId, 0, change)
EndProcedure

Procedure.l UiaOnFocus(*this, element)
  UiaRecord(element, #UIA_AutomationFocusChangedEventId, 0, 0)
EndProcedure

Procedure UiaMakeHandler(*iid, *method)
  Protected *handler.UiaHandler = AllocateMemory(SizeOf(UiaHandler))
  *handler\table = @*handler\method[0] : *handler\iid = *iid
  *handler\method[0] = @UiaHandlerQuery() : *handler\method[1] = @UiaHandlerCount()
  *handler\method[2] = @UiaHandlerCount() : *handler\method[3] = *method
  ProcedureReturn *handler
EndProcedure

; Hört auf alles, was ein Prozess meldet. Ergebnis: 0 oder der erste Fehler
Procedure.l UiaListen(process)
  Protected element.IUIAutomationElement
  Protected cache.IUnknown, request.IUIAutomationCacheRequest, result.l, handler, i
  Protected Dim properties.l(8)
  UiaProcess = process
  Uia\GetRootElement(@element) ; Menüs und Tooltips haben eigene Fenster
  If element = 0 : ProcedureReturn -1 : EndIf
  Uia\CreateCacheRequest(@request) : request\AddProperty(#UIA_NamePropertyId)
  request\AddProperty(#UIA_ControlTypePropertyId) : request\AddProperty(#UIA_ProcessIdPropertyId) : request\AddProperty(#UIA_FrameworkIdPropertyId)
  handler = UiaMakeHandler(?Guid_IUIAutomationEventHandler, @UiaOnEvent())
  Restore UiaListenEvents
  For i = 1 To 13
    Protected id.l : Read.l id
    If result = 0 : result = Uia\AddAutomationEventHandler(id, element, 7, request, handler) : EndIf
  Next
  properties(0) = #UIA_NamePropertyId : properties(1) = #UIA_IsEnabledPropertyId
  properties(2) = #UIA_ToggleToggleStatePropertyId : properties(3) = #UIA_RangeValueValuePropertyId
  properties(4) = #UIA_ValueValuePropertyId : properties(5) = #UIA_ExpandCollapseExpandCollapseStatePropertyId
  If result = 0
    result = Uia\AddPropertyChangedEventHandlerNativeArray(element, 7, request, UiaMakeHandler(?Guid_IUIAutomationPropertyChangedEventHandler, @UiaOnProperty()), @properties(0), 6)
  EndIf
  If result = 0
    result = Uia\AddStructureChangedEventHandler(element, 7, request, UiaMakeHandler(?Guid_IUIAutomationStructureChangedEventHandler, @UiaOnStructure()))
  EndIf
  If result = 0
    result = Uia\AddFocusChangedEventHandler(request, UiaMakeHandler(?Guid_IUIAutomationFocusChangedEventHandler, @UiaOnFocus()))
  EndIf
  request\Release() : element\Release()
  ProcedureReturn result

  DataSection
    UiaListenEvents:
    Data.l #UIA_Invoke_InvokedEventId, #UIA_SelectionItem_ElementSelectedEventId, #UIA_Text_TextChangedEventId
    Data.l #UIA_Text_TextSelectionChangedEventId, #UIA_MenuOpenedEventId, #UIA_MenuClosedEventId
    Data.l #UIA_ToolTipOpenedEventId, #UIA_ToolTipClosedEventId, #UIA_LayoutInvalidatedEventId
    Data.l #UIA_SelectionItem_ElementAddedToSelectionEventId, #UIA_SelectionItem_ElementRemovedFromSelectionEventId, #UIA_Selection_InvalidatedEventId
    Data.l #UIA_LiveRegionChangedEventId
  EndDataSection
EndProcedure

Procedure.s UiaEventName(id)
  Select id
    Case #UIA_Invoke_InvokedEventId : ProcedureReturn "Invoked"
    Case #UIA_SelectionItem_ElementSelectedEventId : ProcedureReturn "Selected"
    Case #UIA_SelectionItem_ElementAddedToSelectionEventId : ProcedureReturn "Added"
    Case #UIA_SelectionItem_ElementRemovedFromSelectionEventId : ProcedureReturn "Removed"
    Case #UIA_Selection_InvalidatedEventId : ProcedureReturn "Selection"
    Case #UIA_Text_TextChangedEventId : ProcedureReturn "Text"
    Case #UIA_Text_TextSelectionChangedEventId : ProcedureReturn "Caret"
    Case #UIA_LiveRegionChangedEventId : ProcedureReturn "Live"
    Case #UIA_MenuOpenedEventId : ProcedureReturn "MenuOpened"
    Case #UIA_MenuClosedEventId : ProcedureReturn "MenuClosed"
    Case #UIA_ToolTipOpenedEventId : ProcedureReturn "TipOpened"
    Case #UIA_ToolTipClosedEventId : ProcedureReturn "TipClosed"
    Case #UIA_StructureChangedEventId : ProcedureReturn "Children"
    Case #UIA_AutomationFocusChangedEventId : ProcedureReturn "Focus"
    Case #UIA_NamePropertyId : ProcedureReturn "Name"
    Case #UIA_IsEnabledPropertyId : ProcedureReturn "Enabled"
    Case #UIA_ToggleToggleStatePropertyId : ProcedureReturn "Toggle"
    Case #UIA_RangeValueValuePropertyId : ProcedureReturn "Number"
    Case #UIA_ValueValuePropertyId : ProcedureReturn "Value"
    Case #UIA_ExpandCollapseExpandCollapseStatePropertyId : ProcedureReturn "Expanded"
  EndSelect
  ProcedureReturn Str(id)
EndProcedure

; Alle Ereignisse seit dem letzten Mal, nach dem Alphabet, denn auf ihre Reihenfolge ist kein Verlass.
; Wartet, bis mindestens so viele da sind, und dann noch, bis 60 ms lang keines mehr kommt.
; Eingabe: windows = 1, wenn Fenster auf- oder zugehen: Windows meldet dann selbst neue Kinder, wann es will,
; und noch einmal, wer darin den Fokus hat
Procedure.s UiaTakeEvents(expected, windows)
  Protected start = ElapsedMilliseconds(), i, all$, item$, count, known, last = -1
  Protected NewList item$()
  While last <> UiaEventCount Or (count < expected And ElapsedMilliseconds() - start < 3000)
    last = UiaEventCount : count = 0
    For i = 0 To last - 1 : count + Bool(windows = 0 Or UiaEvents(i)\id <> #UIA_StructureChangedEventId) : Next
    If count < expected : Delay(5) : Else : Delay(60) : EndIf
  Wend
  LockMutex(UiaLock)
  For i = 0 To UiaEventCount - 1
    item$ = UiaEventName(UiaEvents(i)\id) + " " + UiaBstr(UiaEvents(i)\name)
    Select UiaEvents(i)\id
      Case #UIA_NamePropertyId, #UIA_ValueValuePropertyId : item$ + "=" + UiaBstr(UiaEvents(i)\text)
      Case #UIA_IsEnabledPropertyId, #UIA_ToggleToggleStatePropertyId, #UIA_RangeValueValuePropertyId, #UIA_ExpandCollapseExpandCollapseStatePropertyId
        item$ + "=" + UiaNumber(UiaEvents(i)\number)
    EndSelect
    known = #False
    If windows And UiaEvents(i)\id = #UIA_AutomationFocusChangedEventId
      ForEach item$() : known | Bool(item$() = item$) : Next
    EndIf
    If known = 0 And (windows = 0 Or UiaEvents(i)\id <> #UIA_StructureChangedEventId) : AddElement(item$()) : item$() = item$ : EndIf
  Next
  UiaEventCount = 0
  UnlockMutex(UiaLock)
  SortList(item$(), #PB_Sort_Ascending)
  ForEach item$() : all$ + "," + item$() : Next
  ProcedureReturn Mid(all$, 2)
EndProcedure

; --- Aufträge ------------------------------------------------------------------------------------

; Benutzt ein Muster eines Elements. Ergebnis: "ok", ein HRESULT oder "kein Muster"
Procedure.s UiaAct(element.IUIAutomationElement, verb$, a$, b$)
  Protected id, *iid, pattern, result.l, text
  Protected invoke.IUIAutomationInvokePattern, toggle.IUIAutomationTogglePattern, value.IUIAutomationValuePattern
  Protected number.IUIAutomationRangeValuePattern, item.IUIAutomationSelectionItemPattern, scroll.IUIAutomationScrollPattern
  Protected expand.IUIAutomationExpandCollapsePattern, reveal.IUIAutomationScrollItemPattern
  Select verb$
    Case "focus" : result = element\SetFocus()
    Case "invoke" : id = #UIA_InvokePatternId
    Case "toggle" : id = #UIA_TogglePatternId
    Case "text" : id = #UIA_ValuePatternId
    Case "number" : id = #UIA_RangeValuePatternId
    Case "select", "add", "remove" : id = #UIA_SelectionItemPatternId
    Case "expand", "collapse" : id = #UIA_ExpandCollapsePatternId
    Case "scroll", "percent" : id = #UIA_ScrollPatternId
    Case "reveal" : id = #UIA_ScrollItemPatternId
  EndSelect
  If id
    element\GetCurrentPattern(id, @pattern)
    If pattern = 0 : ProcedureReturn "kein Muster" : EndIf
    Select verb$
      Case "invoke" : invoke = pattern : result = invoke\Invoke()
      Case "toggle" : toggle = pattern : result = toggle\Toggle()
      Case "text" : value = pattern : text = SysAllocString_(@a$) : result = value\SetValue(text) : SysFreeString_(text)
      Case "number" : number = pattern : result = number\SetValue(ValD(a$))
      Case "select" : item = pattern : result = item\Select()
      Case "add" : item = pattern : result = item\AddToSelection()
      Case "remove" : item = pattern : result = item\RemoveFromSelection()
      Case "expand" : expand = pattern : result = expand\Expand()
      Case "collapse" : expand = pattern : result = expand\Collapse()
      Case "scroll" : scroll = pattern : result = scroll\Scroll(Val(a$), Val(b$))
      Case "percent" : scroll = pattern : result = scroll\SetScrollPercent(ValD(a$), ValD(b$))
      Case "reveal" : reveal = pattern : result = reveal\ScrollIntoView()
    EndSelect
    invoke = pattern : invoke\Release()
  EndIf
  If result : ProcedureReturn Hex(result, #PB_Long) : EndIf
  ProcedureReturn "ok"
EndProcedure

; Der ganze Text eines Textfelds
Procedure.s UiaRead(element.IUIAutomationElement)
  Protected pattern.IUIAutomationTextPattern, range.IUIAutomationTextRange, text, result$
  element\GetCurrentPatternAs(#UIA_TextPatternId, ?Guid_IUIAutomationTextPattern, @pattern)
  If pattern = 0 : ProcedureReturn "kein Muster" : EndIf
  pattern\get_DocumentRange(@range) : pattern\Release()
  If range = 0 : ProcedureReturn "kein Bereich" : EndIf
  range\GetText(-1, @text) : range\Release()
  result$ = UiaBstr(text)
  ProcedureReturn result$
EndProcedure

; Namen der Elemente eines Felds, mit Komma getrennt, und gibt es frei
Procedure.s UiaNames(array.IUIAutomationElementArray)
  Protected count.l, i, name, element.IUIAutomationElement, all$
  If array = 0 : ProcedureReturn "" : EndIf
  array\get_Length(@count)
  For i = 0 To count - 1
    array\GetElement(i, @element) : name = 0 : element\get_CurrentName(@name) : element\Release() : all$ + "," + UiaBstr(name)
  Next
  array\Release()
  ProcedureReturn Mid(all$, 2)
EndProcedure

Procedure.s UiaAnswer(line$)
  Protected verb$ = StringField(line$, 1, #T), n = Val(StringField(line$, 2, #T)), a$ = StringField(line$, 3, #T)
  Protected element.IUIAutomationElement, other.IUIAutomationElement, walker.IUIAutomationTreeWalker, condition.IUIAutomationCondition
  Protected value.UiaVariant, answer$, point.POINT, same.l, array, i, id.l, start, name
  If FindString("tree find step same get all id act read selection time cell heads", verb$) And n < 1 : ProcedureReturn "kein Element" : EndIf
  Select verb$
    Case "window" : UiaLast = Uia\ElementFromHandle(n, @element) : ProcedureReturn UiaKeep(element)
    Case "error" : ProcedureReturn Hex(UiaLast, #PB_Long)
    Case "tree"
      Select a$
        Case "control" : Uia\get_ControlViewWalker(@walker)
        Case "content" : Uia\get_ContentViewWalker(@walker)
        Default : Uia\get_RawViewWalker(@walker)
      EndSelect
      answer$ = UiaTree(walker, UiaElement(n)) : walker\Release()
      ProcedureReturn answer$
    Case "find"
      value\vt = #VT_BSTR : value\p = SysAllocString_(@a$)
      Uia\CreatePropertyCondition(#UIA_NamePropertyId, @value, @condition) : VariantClear_(@value)
      If StringField(line$, 4, #T)
        value\vt = #VT_I4 : value\l = Val(StringField(line$, 4, #T))
        Uia\CreatePropertyCondition(#UIA_ControlTypePropertyId, @value, @other)
        Uia\CreateAndCondition(condition, other, @walker) : other\Release() : condition\Release() : condition = walker
      EndIf
      UiaLast = UiaElement(n)\FindFirst(4, condition, @element) : condition\Release()
      ProcedureReturn UiaKeep(element)
    Case "step"
      Uia\get_RawViewWalker(@walker)
      Select a$
        Case "parent" : UiaLast = walker\GetParentElement(UiaElement(n), @element)
        Case "first" : UiaLast = walker\GetFirstChildElement(UiaElement(n), @element)
        Case "last" : UiaLast = walker\GetLastChildElement(UiaElement(n), @element)
        Case "next" : UiaLast = walker\GetNextSiblingElement(UiaElement(n), @element)
        Case "previous" : UiaLast = walker\GetPreviousSiblingElement(UiaElement(n), @element)
      EndSelect
      walker\Release()
      ProcedureReturn UiaKeep(element)
    Case "point"
      point\x = n : point\y = Val(a$) : UiaLast = Uia\ElementFromPoint(PeekQ(@point), @element)
      ProcedureReturn UiaKeep(element)
    Case "focused" : UiaLast = Uia\GetFocusedElement(@element) : ProcedureReturn UiaKeep(element)
    Case "same" : Uia\CompareElements(UiaElement(n), UiaElement(Val(a$)), @same) : ProcedureReturn Str(same)
    Case "get"
      UiaLast = UiaElement(n)\GetCurrentPropertyValueEx(Val(a$), 1, @value)
      If UiaLast : ProcedureReturn Hex(UiaLast, #PB_Long) : EndIf
      ProcedureReturn UiaValue(@value)
    Case "all" ; mehrere Eigenschaften, das spart Zeit
      For i = 1 To CountString(a$, ",") + 1
        If UiaElement(n)\GetCurrentPropertyValueEx(Val(StringField(a$, i, ",")), 1, @value) = 0 : answer$ + UiaValue(@value) : EndIf
        answer$ + "|"
      Next
      ProcedureReturn answer$
    Case "id" ; Kennung, die ein Element eindeutig macht
      UiaElement(n)\GetRuntimeId(@array)
      If array = 0 : ProcedureReturn "" : EndIf
      SafeArrayGetUBound_(array, 1, @same)
      For i = 0 To same : id = i : SafeArrayGetElement_(array, @id, @start) : answer$ + "." + Hex(start, #PB_Long) : Next
      SafeArrayDestroy_(array)
      ProcedureReturn Mid(answer$, 2)
    Case "selection" ; Namen der gewählten Einträge
      Protected selection.IUIAutomationSelectionPattern, chosen.IUIAutomationElementArray
      UiaElement(n)\GetCurrentPattern(#UIA_SelectionPatternId, @selection)
      If selection = 0 : ProcedureReturn "kein Muster" : EndIf
      selection\GetCurrentSelection(@chosen) : selection\Release()
      If chosen = 0 : ProcedureReturn "nichts" : EndIf
      ProcedureReturn UiaNames(chosen)
    Case "cell" ; Zelle einer Tabelle nach Zeile und Spalte
      Protected grid.IUIAutomationGridPattern
      UiaElement(n)\GetCurrentPattern(#UIA_GridPatternId, @grid)
      If grid = 0 : ProcedureReturn "kein Muster" : EndIf
      UiaLast = grid\GetItem(Val(a$), Val(StringField(line$, 4, #T)), @element) : grid\Release()
      ProcedureReturn UiaKeep(element)
    Case "heads" ; Namen der Überschriften einer Tabelle oder Zelle: Zeilen | Spalten
      Protected table.IUIAutomationTablePattern, cell.IUIAutomationTableItemPattern, rows.IUIAutomationElementArray, columns.IUIAutomationElementArray
      UiaElement(n)\GetCurrentPattern(#UIA_TablePatternId, @table) : UiaElement(n)\GetCurrentPattern(#UIA_TableItemPatternId, @cell)
      If table : table\GetCurrentRowHeaders(@rows) : table\GetCurrentColumnHeaders(@columns) : table\Release() : EndIf
      If cell : cell\GetCurrentRowHeaderItems(@rows) : cell\GetCurrentColumnHeaderItems(@columns) : cell\Release() : EndIf
      If table = 0 And cell = 0 : ProcedureReturn "kein Muster" : EndIf
      ProcedureReturn UiaNames(rows) + "|" + UiaNames(columns)
    Case "act" : ProcedureReturn UiaAct(UiaElement(n), a$, StringField(line$, 4, #T), StringField(line$, 5, #T))
    Case "read" : ProcedureReturn UiaRead(UiaElement(n))
    Case "listen" : ProcedureReturn Hex(UiaListen(n), #PB_Long)
    Case "events" : ProcedureReturn UiaTakeEvents(n, Val(a$))
    Case "autofocus" : ProcedureReturn Hex(Uia\put_AutoSetFocus(n), #PB_Long)
    Case "deaf" : Uia\RemoveAllEventHandlers() : ProcedureReturn "ok"
    Case "storm" ; fragt so viele Millisekunden lang ein Fenster aus, ohne Rücksicht darauf, was dort gerade geschieht.
      ; Auf einem ausgelasteten Rechner fragt er weiter, bis die erste Antwort da ist
      Protected all.IUIAutomationElementArray, found.l, seen, stop = ElapsedMilliseconds() + Val(a$), pattern
      Uia\CreateTrueCondition(@condition)
      While ElapsedMilliseconds() < stop Or (seen = 0 And ElapsedMilliseconds() < stop + 5000)
        element = 0 : Uia\ElementFromHandle(n, @element) : If element = 0 : Continue : EndIf
        all = 0 : element\FindAll(4, condition, @all) : element\Release() : If all = 0 : Continue : EndIf
        found = 0 : all\get_Length(@found)
        For i = 0 To found - 1
          element = 0 : all\GetElement(i, @element) : If element = 0 : Continue : EndIf
          name = 0 : element\get_CurrentName(@name) : If name : seen + 1 : SysFreeString_(name) : EndIf
          pattern = 0 : element\GetCurrentPattern(#UIA_ValuePatternId, @pattern) : If pattern : other = pattern : other\Release() : EndIf
          other = 0 : Uia\get_RawViewWalker(@walker) : walker\GetNextSiblingElement(element, @other) : walker\Release() : If other : other\Release() : EndIf
          element\Release()
        Next
        all\Release()
      Wend
      condition\Release()
      ProcedureReturn Str(seen)
    Case "time" ; Mikrosekunden je Abfrage des Namens
      Protected from.q, till.q, frequency.q, count = Val(a$)
      QueryPerformanceCounter_(@from)
      For i = 1 To count : name = 0 : UiaElement(n)\get_CurrentName(@name) : SysFreeString_(name) : Next
      QueryPerformanceCounter_(@till) : QueryPerformanceFrequency_(@frequency)
      ProcedureReturn Str((till - from) * 1000000 / frequency / count)
  EndSelect
  ProcedureReturn "unbekannter Auftrag " + verb$
EndProcedure

; Liest Aufträge, bis das Testprogramm die Verbindung schließt. Die Threads von UIA vertragen sich nicht
; mit einem STA wie dem Hauptthread von PureBasic, deshalb läuft das in einem eigenen.
Procedure UiaClientThread(*unused)
  Protected *buffer = AllocateMemory(65536), length, got.l, answer$, *answer
  CoInitializeEx_(0, 0)
  CoCreateInstance_(?Guid_CUIAutomation8, 0, 1, ?Guid_IUIAutomation2, @Uia)
  While ReadFile_(GetStdHandle_(#STD_INPUT_HANDLE), *buffer + length, 65000 - length, @got, 0) And got
    length + got
    If PeekA(*buffer + length - 1) = 10
      PokeA(*buffer + length - 1, 0) : length = 0
      If Uia : answer$ = UiaAnswer(PeekS(*buffer, -1, #PB_UTF8)) : Else : answer$ = "UI Automation fehlt" : EndIf
      *answer = UTF8(">" + ReplaceString(ReplaceString(answer$, Chr(13), "\r"), Chr(10), "\n") + Chr(10))
      WriteFile_(GetStdHandle_(#STD_OUTPUT_HANDLE), *answer, MemorySize(*answer) - 1, @got, 0)
      FreeMemory(*answer)
    EndIf
  Wend
EndProcedure

Procedure UiaClientRun()
  If ProgramParameter(0) = "client"
    UiaLock = CreateMutex()
    WaitThread(CreateThread(@UiaClientThread(), 0))
    End
  EndIf
EndProcedure
