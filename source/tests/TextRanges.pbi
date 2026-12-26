; TextRanges.pbi - vergleicht die Textbereiche für UI Automation mit einer Referenz, für AccessTextTests.pb und
; AccessEditorTests.pb
;
; Das Testprogramm sagt, wo Einheiten beginnen (Border) und woraus ein zufälliger Text besteht (RandomText). field ist
; das Textfeld oder der Editor. Vorher Test.pbi, AsmUI.pbi mit dem Prüfkörper, Uia.pbi, Window.pbi und Control.pbi
; einbinden.

Declare Border(position, unit)
Declare.s RandomText()

#Gone = $80040201 : #Locked = $80040200 : #Refused = $80131509 : #Invalid = $80070057 : #NoMemory = $8007000E : #NoInterface = $80004002
#Ranges = 4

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

Structure Span
  start.l
  stop.l
EndStructure

Global field, Content$, Steps, Errors, RowUnits ; RowUnits = 1: Das Feld kennt Zeile und Absatz
Global Dim Range.ITextRangeProvider(#Ranges), Dim Model.Span(#Ranges), TextProvider.ITextProvider

Procedure CheckResult(is.l, expected.l, name$)
  Check(Bool(is = expected), name$, ": $" + Hex(is, #PB_Long) + " statt $" + Hex(expected, #PB_Long))
EndProcedure

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure.s Bstr(*text)
  Protected text$
  If *text : text$ = PeekS(*text) : SysFreeString_(*text) : EndIf
  ProcedureReturn text$
EndProcedure

; Eine Schnittstelle eines Elements oder 0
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

; Eine Eigenschaft als Text, "-" heißt: gibt es hier nicht
Procedure.s Property(handle, id, row = -1)
  Protected element.IRawElementProviderSimple = Provider(handle, ?Guid_IRawElementProviderSimple, row), value.UiaVariant, text$ = "-"
  element\GetPropertyValue(id, @value) : element\Release()
  Select value\vt & $FFFF
    Case #VT_BSTR : text$ = PeekS(value\p)
    Case #VT_EMPTY
    Default : text$ = Str(value\l)
  EndSelect
  VariantClear_(@value)
  ProcedureReturn text$
EndProcedure

Procedure.s NameOf(handle)
  ProcedureReturn Property(handle, #UIA_NamePropertyId)
EndProcedure

; Das einzige Objekt eines SAFEARRAY, das danach frei ist
Procedure Only(*array)
  Protected index.l, high.l = -9, object
  If *array
    SafeArrayGetUBound_(*array, 1, @high)
    If high = 0 : SafeArrayGetElement_(*array, @index, @object) : EndIf
    SafeArrayDestroy_(*array)
  EndIf
  ProcedureReturn object
EndProcedure

Procedure.s Doubles(*array)
  Protected text$, i.l, high.l, value.d
  If *array = 0 : ProcedureReturn "kein Array" : EndIf
  SafeArrayGetUBound_(*array, 1, @high)
  For i = 0 To high : SafeArrayGetElement_(*array, @i, @value) : text$ + " " + StrD(value, 0) : Next
  SafeArrayDestroy_(*array)
  ProcedureReturn Trim(text$)
EndProcedure

Procedure.s Words(range.ITextRangeProvider, length = -1)
  Protected text
  If range = 0 : ProcedureReturn "kein Bereich" : EndIf
  range\GetText(length, @text)
  ProcedureReturn Bstr(text)
EndProcedure

Procedure Release(object.IUnknown)
  If object : ProcedureReturn object\Release() : EndIf
  ProcedureReturn -1
EndProcedure

; --- Referenz ---

Procedure Forward(position, unit)
  If position < Len(Content$)
    Repeat : position + 1 : Until Border(position, unit)
  EndIf
  ProcedureReturn position
EndProcedure

Procedure Backward(position, unit)
  If position > 0
    Repeat : position - 1 : Until Border(position, unit)
  EndIf
  ProcedureReturn position
EndProcedure

; Nach einer Änderung des Texts: auf seine Länge begrenzt, angeschnittene Zeichen ganz
Procedure Settle(*span.Span)
  Protected length = Len(Content$), empty
  If *span\start > length : *span\start = length : EndIf
  If *span\stop > length : *span\stop = length : EndIf
  empty = Bool(*span\start = *span\stop)
  While Border(*span\start, #TextUnit_Character) = 0 : *span\start - 1 : Wend
  If empty : *span\stop = *span\start : EndIf
  While Border(*span\stop, #TextUnit_Character) = 0 : *span\stop + 1 : Wend
EndProcedure

Procedure ModelExpand(*span.Span, unit)
  If RowUnits And (unit = #TextUnit_Line Or unit = #TextUnit_Paragraph)
    If *span\start And *span\start = Len(Content$) And Right(Content$, 1) <> #LF$ : *span\start - 1 : EndIf ; am Ende ist es die letzte
  ElseIf unit <> #TextUnit_Character And unit <> #TextUnit_Word
    *span\start = 0 ; auch am Ende des Texts
  EndIf
  While Border(*span\start, unit) = 0 : *span\start - 1 : Wend
  *span\stop = Forward(*span\start, unit)
EndProcedure

Procedure ModelMove(*span.Span, unit, count)
  Protected moved, position = *span\start, empty = Bool(*span\start = *span\stop), after
  If empty = 0 : While Border(position, unit) = 0 : position - 1 : Wend : EndIf
  While moved <> count
    If count > 0 : after = Forward(position, unit) : Else : after = Backward(position, unit) : EndIf
    If after = position Or (count > 0 And empty = 0 And after = Len(Content$)) : Break : EndIf
    position = after : moved + Sign(count)
  Wend
  If moved
    *span\start = position : *span\stop = position
    If empty = 0 : *span\stop = Forward(position, unit) : EndIf
  EndIf
  ProcedureReturn moved
EndProcedure

Procedure ModelSet(*span.Span, which, position)
  If which = #TextPatternRangeEndpoint_Start
    *span\start = position : If *span\stop < position : *span\stop = position : EndIf
  Else
    *span\stop = position : If *span\start > position : *span\start = position : EndIf
  EndIf
EndProcedure

Procedure ModelEnd(*span.Span, which)
  If which = #TextPatternRangeEndpoint_Start : ProcedureReturn *span\start : EndIf
  ProcedureReturn *span\stop
EndProcedure

Procedure.s ModelText(*span.Span)
  ProcedureReturn Mid(Content$, *span\start + 1, *span\stop - *span\start)
EndProcedure

; Beide Enden als Zahl, gemessen vom Anfang des Texts
Procedure.s Where(range.ITextRangeProvider)
  Protected all.ITextRangeProvider, start.l, stop.l, copy.ITextRangeProvider, a$, b$
  TextProvider\get_DocumentRange(@all) : range\Clone(@copy)
  all\MoveEndpointByRange(#TextPatternRangeEndpoint_End, copy, #TextPatternRangeEndpoint_Start) : a$ = Words(all)
  all\MoveEndpointByRange(#TextPatternRangeEndpoint_End, copy, #TextPatternRangeEndpoint_End) : b$ = Words(all)
  all\Release() : copy\Release()
  ProcedureReturn Str(Len(a$)) + "-" + Str(Len(b$))
EndProcedure

Procedure SetText(new$)
  Content$ = new$ : AUI::ControlSetText(field, new$)
EndProcedure

Procedure Expect(ok, what$)
  Steps + 1
  If ok = 0
    Errors + 1
    If Errors < 10 : PrintN("  Schritt " + Str(Steps) + " " + what$ + " in '" + Content$ + "'") : EndIf
  EndIf
EndProcedure

; Zufällige Aufrufe an mehreren Bereichen, die sich dabei überholen. Der Text ändert sich dazwischen, die Bereiche bleiben.
; units$ = Nummern der Einheiten mit Komma getrennt, häufige öfter
Procedure RandomRanges(rounds, units$)
  Protected i, n, a, b, x, unit, count, which, other, moved.l, expected, text, start, a$, copy.ITextRangeProvider, span.Span
  SetText("")
  For i = 0 To #Ranges - 1 : TextProvider\get_DocumentRange(@Range(i)) : Next
  start = ElapsedMilliseconds()
  For i = 1 To rounds
    a = Random(#Ranges - 1) : b = Random(#Ranges - 1) : unit = Val(StringField(units$, Random(CountString(units$, ",") + 1, 1), ",")) : which = Random(1) : other = Random(1)
    count = Random(8) - 4 : If Random(20) = 0 : count * 1000000 : EndIf
    moved = 0 : n = Random(11) : If n < 11 : Settle(@Model(a)) : EndIf
    If n = 4 Or n = 7 Or n = 8 : Settle(@Model(b)) : EndIf ; jeder Bereich passt sich erst an, wenn er gebraucht wird
    Select n
      Case 0, 1 : Range(a)\Move(unit, count, @moved) : expected = ModelMove(@Model(a), unit, count) : Expect(Bool(moved = expected), "Move(" + Str(unit) + "," + Str(count) + ") " + Str(moved) + " statt " + Str(expected))
      Case 2, 3
        n = ModelEnd(@Model(a), which) : expected = 0
        While expected <> count
          If count > 0 : x = Forward(n, unit) : Else : x = Backward(n, unit) : EndIf
          If x = n : Break : EndIf
          n = x : expected + Sign(count)
        Wend
        Range(a)\MoveEndpointByUnit(which, unit, count, @moved) : ModelSet(@Model(a), which, n) : Expect(Bool(moved = expected), "MoveEndpointByUnit " + Str(moved) + " statt " + Str(expected))
      Case 4 : Range(a)\MoveEndpointByRange(which, Range(b), other) : ModelSet(@Model(a), which, ModelEnd(@Model(b), other))
      Case 5 : Range(a)\ExpandToEnclosingUnit(unit) : ModelExpand(@Model(a), unit)
      Case 6 : If a <> b : Range(b)\Release() : Range(a)\Clone(@Range(b)) : CopyStructure(@Model(a), @Model(b), Span) : EndIf
      Case 7 : Range(a)\Compare(Range(b), @moved) : Expect(Bool(moved = Bool(Model(a)\start = Model(b)\start And Model(a)\stop = Model(b)\stop)), "Compare")
      Case 8 : Range(a)\CompareEndpoints(which, Range(b), other, @moved) : Expect(Bool(Sign(moved) = Sign(ModelEnd(@Model(a), which) - ModelEnd(@Model(b), other))), "CompareEndpoints")
      Case 9
        Range(a)\Select() : Expect(Bool(AUI::TextFieldSelectionStart(field) = Model(a)\start And AUI::TextFieldSelectionLength(field) = Model(a)\stop - Model(a)\start), "Select")
        TextProvider\GetSelection(@text) : copy = Only(text) : Expect(Bool(Words(copy) = ModelText(@Model(a))), "GetSelection") : copy\Release()
      Case 10
        a$ = Mid(Content$, Random(Len(Content$) + 1, 1), Random(2, 1)) : If a$ = "" Or Len(a$) <> CountString(UCase(a$), "") + Len(a$) : a$ = "b" : EndIf
        span\start = -1
        If which : n = Model(a)\stop - Len(a$) : Else : n = Model(a)\start : EndIf
        While n >= Model(a)\start And n + Len(a$) <= Model(a)\stop And span\start < 0
          If Mid(Content$, n + 1, Len(a$)) = a$ : span\start = n : span\stop = n + Len(a$) : EndIf
          n + 1 - 2 * which
        Wend
        text = SysAllocString_(@a$) : Range(a)\FindText(text, which, 0, @copy) : SysFreeString_(text)
        If span\start < 0 Or copy = 0 : Expect(Bool(span\start < 0 And copy = 0), "FindText '" + a$ + "'") : Else : Settle(@span) : Expect(Bool(Where(copy) = Str(span\start) + "-" + Str(span\stop)), "FindText '" + a$ + "' " + Where(copy)) : EndIf
        Release(copy)
      Case 11 : SetText(RandomText()) : Settle(@Model(a))
    EndSelect
    Expect(Bool(Words(Range(a)) = ModelText(@Model(a))), "Text '" + Words(Range(a)) + "' statt '" + ModelText(@Model(a)) + "'")
    If i % 10 = 0 : Expect(Bool(Where(Range(a)) = Str(Model(a)\start) + "-" + Str(Model(a)\stop)), "Lage " + Where(Range(a))) : EndIf
  Next
  Check(Bool(Errors = 0 And Steps > rounds * 3 / 2), Str(Steps) + " Vergleiche mit der Referenz", ": " + Str(Errors) + " Fehler") : PrintN("info  Referenz " + Str(ElapsedMilliseconds() - start) + " ms")
EndProcedure
