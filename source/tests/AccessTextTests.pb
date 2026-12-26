; AccessTextTests.pb - prüft die Provider für UI Automation von innen
;
; AccessTests.pb fragt wie ein Screenreader von außen. Hier geht es um das, was ein solcher Client nicht
; auslösen kann: Textbereiche gegen eine Referenz, fehlende Zeiger, kein Speicher, fremde Threads und
; dass am Ende jedes COM-Objekt frei ist.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Uia.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "TextRanges.pbi"

#Accent$ = Chr($301)
Global Smiley$ = "  " : PokeL(@Smiley$, $DE00D83D) ; ein Zeichen aus zwei Werten
Global button, list, secret, OldFocus
Global LateElement.IRawElementProviderSimple, LateBusy, LateAsked, LateFailed

; --- Referenz: Grenzen von Zeichen und Wörtern ---------------------------------------------------

Procedure Kind(position)
  Protected c = PeekU(@Content$ + position * 2)
  Select c
    Case ' ' : ProcedureReturn 1
    Case '0' To '9', 'A' To 'Z', 'a' To 'z', '_', $C0 To $FF, $3041 To $3096, $4E00 To $9FFF : ProcedureReturn 2
  EndSelect
  ProcedureReturn 3
EndProcedure

; Beginnt an einer Stelle eine Einheit?
Procedure Border(position, unit)
  Protected c, before
  If position = 0 Or position = Len(Content$) : ProcedureReturn #True : EndIf
  If unit <> #TextUnit_Character And unit <> #TextUnit_Word : ProcedureReturn #False : EndIf
  c = PeekU(@Content$ + position * 2)
  If c = $301 Or (c >= $DC00 And c <= $DFFF) : ProcedureReturn #False : EndIf
  If unit = #TextUnit_Character : ProcedureReturn #True : EndIf
  before = position - 1 : While Border(before, #TextUnit_Character) = 0 : before - 1 : Wend
  ProcedureReturn Bool(Kind(position) <> 1 And Kind(position) <> Kind(before))
EndProcedure

Procedure.s RandomText()
  Protected i, text$
  For i = 1 To Random(24)
    text$ + StringField("a|b|B|ä|7|_| | |  |.|,|(|e" + #Accent$ + "|" + Smiley$ + "|" + Chr($65E5) + "|" + Chr($3042), Random(16, 1), "|")
  Next
  ProcedureReturn text$
EndProcedure

; --- Fremder Thread ------------------------------------------------------------------------------

Structure Foreign
  thread.i
  *simple.IRawElementProviderSimple
  *button.IInvokeProvider
  *field.IValueProvider
  *text
  name.UiaVariant
  result.l[4]
  loops.l
  stop.l
  failed.l
EndStructure

; Strings von PureBasic sind hier nicht erlaubt
Procedure ForeignThread(*job.Foreign)
  Protected element.IRawElementProviderSimple = *job\simple, invoke.IInvokeProvider = *job\button, value.IValueProvider = *job\field
  CoInitializeEx_(0, 0)
  *job\result[0] = element\GetPropertyValue(#UIA_NamePropertyId, @*job\name)
  *job\result[1] = invoke\Invoke()
  *job\result[2] = value\SetValue(*job\text)
  *job\result[3] = value\get_IsReadOnly(0)
  CoUninitialize_()
EndProcedure

; Fragt ohne Pause, während der UI-Thread alles freigibt
Procedure ForeignLoop(*job.Foreign)
  Protected element.IRawElementProviderSimple = *job\simple, value.UiaVariant, result.l
  CoInitializeEx_(0, 0)
  While *job\stop = 0
    result = element\GetPropertyValue(#UIA_IsEnabledPropertyId, @value) : *job\loops + 1
    If result And result <> #Gone : *job\failed + 1 : EndIf
    If result = #Gone : Delay(1) : EndIf
  Wend
  element\Release()
  CoUninitialize_()
EndProcedure

; --- Nachgestellte Eingabemethode, siehe FieldTests.pb -------------------------------------------

Global ImeComp$

Procedure.l MockAssociate(window, context, flags.l)
  ProcedureReturn 1
EndProcedure

Procedure.i MockGetContext(window)
  ProcedureReturn 77
EndProcedure

Procedure.l MockReleaseContext(window, context)
  ProcedureReturn 1
EndProcedure

Procedure.l MockGetString(context, what.l, *buffer, size.l)
  Select what
    Case #GCS_CURSORPOS : ProcedureReturn Len(ImeComp$)
    Case #GCS_COMPSTR
      If *buffer : CopyMemory(@ImeComp$, *buffer, Len(ImeComp$) * 2) : EndIf
      ProcedureReturn Len(ImeComp$) * 2
  EndSelect
  ProcedureReturn 0
EndProcedure

Procedure.l MockForm(context, *form)
  ProcedureReturn 1
EndProcedure

Procedure.l MockNotify(context, action.l, index.l, value.l)
  ProcedureReturn 1
EndProcedure

; Fragt einen Provider bei jeder Nachricht, die irgendein Fenster bekommt
Procedure AskAlways(code, wParam, lParam)
  Protected value.UiaVariant, result.l
  If LateElement And LateBusy = 0
    LateBusy = 1 : result = LateElement\GetPropertyValue(#UIA_NamePropertyId, @value) : VariantClear_(@value) : LateBusy = 0
    LateAsked + 1 : If result <> #Gone : LateFailed + 1 : EndIf
  EndIf
  ProcedureReturn CallNextHookEx_(0, code, wParam, lParam)
EndProcedure

; --- Nachgestelltes UIA: Während einer Meldung gibt das Programm etwas frei ---------------------

Global Told, TellAt, Victim, Refusals, Nobody

Procedure.l MockListening()
  ProcedureReturn 1
EndProcedure

Procedure Strike(*provider)
  Told + 1 : If *provider = 0 : Nobody + 1 : EndIf
  If Told = TellAt
    If AUI::Shutdown() = -1 And AUI::LastError() = AUI::#ErrorCode_Busy : Refusals + 1 : EndIf
    AUI::ObjectFree(Victim)
  EndIf
EndProcedure

Procedure.l MockEvent(*provider, event.l)
  Strike(*provider)
EndProcedure

Procedure.l MockChange(*provider, property.l, *old, *new)
  Strike(*provider)
EndProcedure

Procedure.l MockStructure(*provider, type.l, *id, length.l)
  Strike(*provider)
EndProcedure

; Gibt ein Control frei, sobald ein Fenster den Fokus bekommt
Procedure FreeOnFocus(code, wParam, *info.CWPSTRUCT)
  If code >= 0 And *info\message = #WM_SETFOCUS : AUI::ObjectFree(Victim) : EndIf
  ProcedureReturn CallNextHookEx_(0, code, wParam, *info)
EndProcedure

; Fokus setzen über den Provider. Ausgabe: HRESULT
Procedure.l Focus(handle, row = -1)
  Protected element.IRawElementProviderFragment = Provider(handle, ?Guid_IRawElementProviderFragment, row), result.l = element\SetFocus()
  element\Release() : ProcedureReturn result
EndProcedure

; --- Ablauf --------------------------------------------------------------------------------------

Define font, i, k, n, a, b, unit, count, which, other, moved.l, expected, text, value.UiaVariant, result.l, box.RECT, origin.POINT, x.d, y.d, start, a$, b$, state
Define object.IUnknown, same.IUnknown, simple.IRawElementProviderSimple, fragment.IRawElementProviderFragment, root.IRawElementProviderFragmentRoot, found.IRawElementProviderFragment
Define range.ITextRangeProvider, copy.ITextRangeProvider, all.ITextRangeProvider, foreign.Foreign, invoke.IInvokeProvider, item.ISelectionItemProvider, span.Span, chosen.Span
Dim Spot.d(1)

AUI::Init() : OpenTestWindow(0, #W, #H)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96)
AUI::LabelCreate(view, 10, 10, 100, 20, "Notiz", 0) : field = AUI::TextFieldCreate(view, 10, 40, 200, 30, "")
button = AUI::ButtonCreate(view, 10, 100, 100, 30, "Los") : list = AUI::ListCreate(view, 10, 150, 100, 60) : AUI::ListAdd(list, "Eins") : AUI::ListAdd(list, "Zwei")
secret = AUI::TextFieldCreate(view, 10, 250, 200, 30, "geheim") : AUI::TextFieldSetPassword(secret, 1) : Pump()

; --- Objekte ---

object = AUI::TestProvider(button, -1) : same = AUI::TestProvider(button, -1) : Check(Bool(object And object = same), "ein Control hat einen Provider") : same\Release()
object\QueryInterface(?Guid_IUnknown, @same) : simple = Provider(button, ?Guid_IRawElementProviderSimple) : fragment = Provider(button, ?Guid_IRawElementProviderFragment)
Check(Bool(same = object And simple And fragment And fragment <> simple), "Schnittstellen eines Elements") : same\Release()
fragment\QueryInterface(?Guid_IUnknown, @same) : Check(Bool(same = object), "IUnknown ist überall dasselbe") : same\Release()
result = fragment\QueryInterface(?Guid_IRawElementProviderFragmentRoot, @same) : CheckResult(result, #NoInterface, "ein Control ist nicht die Wurzel") : CheckQuad(same, 0, "dann ist das Ergebnis 0")
CheckResult(object\QueryInterface(?Guid_IUnknown, 0), #Invalid, "QueryInterface ohne Ergebnis") : CheckResult(object\QueryInterface(0, @same), #Invalid, "QueryInterface ohne IID")
CheckQuad(object\AddRef(), object\Release() + 1, "AddRef und Release zählen")
fragment\get_FragmentRoot(@root) : object\Release() : object = Provider(view, ?Guid_IRawElementProviderFragmentRoot) : Check(Bool(root And root = object), "alle haben dieselbe Wurzel") : object\Release()
simple\get_HostRawElementProvider(@object) : CheckQuad(object, 0, "ein Control hat kein eigenes Fenster") : simple\Release() : simple = Provider(view, ?Guid_IRawElementProviderSimple)
simple\get_HostRawElementProvider(@object) : Check(object, "die View schon") : Release(object) : simple\get_ProviderOptions(@result) : CheckQuad(result, #ProviderOptions_ServerSideProvider | #ProviderOptions_UseComThreading, "Optionen") : simple\Release()

; Ohne Platz für das Ergebnis und mit unsinnigen Werten
simple = Provider(field, ?Guid_IRawElementProviderSimple) : TextProvider = Pattern(field, #UIA_TextPatternId, ?Guid_ITextProvider) : TextProvider\get_DocumentRange(@range)
result = simple\GetPropertyValue(#UIA_NamePropertyId, 0) : CheckResult(result, #Invalid, "GetPropertyValue ohne Ergebnis") : CheckResult(simple\GetPatternProvider(#UIA_TextPatternId, 0), #Invalid, "GetPatternProvider ohne Ergebnis")
CheckResult(simple\get_ProviderOptions(0), #Invalid, "ProviderOptions ohne Ergebnis") : CheckResult(simple\GetPropertyValue(4711, @value), 0, "unbekannte Eigenschaft") : CheckQuad(value\vt, #VT_EMPTY, "bleibt leer")
CheckResult(simple\GetPatternProvider(4711, @object), 0, "unbekanntes Muster") : CheckQuad(object, 0, "bleibt 0") : CheckResult(fragment\Navigate(77, @found), 0, "unbekannte Richtung") : CheckQuad(found, 0, "führt nirgendwohin")
CheckResult(fragment\Navigate(#NavigateDirection_Parent, 0), #Invalid, "Navigate ohne Ergebnis") : CheckResult(fragment\get_BoundingRectangle(0), #Invalid, "Lage ohne Ergebnis") : CheckResult(root\ElementProviderFromPoint(0, 0, 0), #Invalid, "FromPoint ohne Ergebnis")
CheckResult(range\Move(#TextUnit_Word, 1, 0), #Invalid, "Move ohne Ergebnis") : CheckResult(range\Move(7, 1, @moved), #Invalid, "Move mit falscher Einheit") : CheckResult(range\Move(-1, 1, @moved), #Invalid, "Move mit negativer Einheit")
CheckResult(range\MoveEndpointByUnit(0, 7, 1, @moved), #Invalid, "MoveEndpointByUnit mit falscher Einheit") : CheckResult(range\ExpandToEnclosingUnit(7), #Invalid, "ExpandToEnclosingUnit mit falscher Einheit")
CheckResult(range\GetText(-2, @text), #Invalid, "GetText mit falscher Länge") : CheckResult(range\FindText(0, 0, 0, @copy), #Invalid, "FindText ohne Text") : text = SysAllocString_(@"") : CheckResult(range\FindText(text, 0, 0, @copy), #Invalid, "FindText mit leerem Text") : SysFreeString_(text)
CheckResult(range\MoveEndpointByRange(0, 0, 0), #Invalid, "MoveEndpointByRange ohne Bereich") : CheckResult(range\CompareEndpoints(0, 0, 0, @moved), #Invalid, "CompareEndpoints ohne Bereich") : result = 1 : CheckResult(range\Compare(0, @result), 0, "Compare ohne Bereich") : CheckQuad(result, 0, "ist ungleich")
CheckResult(range\MoveEndpointByRange(0, simple, 0), #Invalid, "ein Element ist kein Bereich") : n = AUI::TextFieldCreate(view, 300, 40, 100, 30, "anderer") : object = Pattern(n, #UIA_TextPatternId, ?Guid_ITextProvider)
Define elsewhere.ITextProvider = object : elsewhere\get_DocumentRange(@copy) : elsewhere\Release() : CheckResult(range\MoveEndpointByRange(0, copy, 0), #Invalid, "Bereich eines anderen Felds") : result = 1 : range\Compare(copy, @result) : CheckQuad(result, 0, "ist auch ungleich")
AUI::ObjectFree(n) : CheckResult(copy\GetText(-1, @text), #Gone, "sein Feld ist fort") : CheckResult(copy\Clone(@object), #Gone, "auch Clone") : copy\Release()
CheckResult(TextProvider\RangeFromPoint(0, @copy), #Invalid, "RangeFromPoint ohne Punkt") : CheckResult(TextProvider\RangeFromChild(simple, @copy), #Refused, "Text enthält keine Elemente") : CheckResult(range\AddToSelection(), #Refused, "nur eine Auswahl") : CheckResult(range\RemoveFromSelection(), #Refused, "sie bleibt")
range\GetChildren(@text) : CheckQuad(text, 0, "keine Kinder im Text") : range\FindAttribute(#UIA_IsReadOnlyAttributeId, 0, 0, @copy) : CheckQuad(copy, 0, "FindAttribute findet nichts")
range\GetEnclosingElement(@object) : Check(Bool(object = simple), "der Text gehört zum Feld") : Release(object) : TextProvider\get_SupportedTextSelection(@result) : CheckQuad(result, #SupportedTextSelection_Single, "eine Auswahl")

; --- Text ---

SetText("Hallo Welt, wie geht's?") : TextProvider\get_DocumentRange(@all) : CheckText(Words(all), Content$, "ganzer Text") : CheckText(Words(all, 5), "Hallo", "nur der Anfang") : CheckText(Words(all, 0), "", "gar nichts") : CheckText(Words(all, 1000), Content$, "nicht mehr als da ist")
CheckText(Words(range), "", "ein leerer Bereich wächst nicht mit") : range\Release() : AUI::TextFieldSelect(field, 6, 4) : TextProvider\GetSelection(@text) : range = Only(text) : CheckText(Words(range), "Welt", "Auswahl")
AUI::TextFieldSelect(field, 9, 0) : TextProvider\GetSelection(@text) : copy = Only(text) : CheckText(Words(copy) + Where(copy), "9-9", "ohne Auswahl der Cursor") : copy\ExpandToEnclosingUnit(#TextUnit_Word) : CheckText(Words(copy), "Welt", "Wort am Cursor") : copy\Release()
range\Move(#TextUnit_Word, 1, @moved) : CheckText(Words(range) + Str(moved), ", 1", "nächstes Wort") : range\Move(#TextUnit_Word, -100, @moved) : CheckText(Words(range) + Str(moved), "Hallo -2", "ganz nach vorn")
range\MoveEndpointByUnit(#TextPatternRangeEndpoint_End, #TextUnit_Character, 3, @moved) : CheckText(Words(range) + Str(moved), "Hallo Wel3", "Ende verschieben") : range\Release()
text = SysAllocString_(@"WELT") : all\FindText(text, 0, 0, @range) : CheckQuad(range, 0, "FindText mit Groß und Klein") : all\FindText(text, 0, 1, @range) : CheckText(Words(range), "Welt", "ohne") : range\FindText(text, 1, 1, @copy) : CheckText(Words(copy), "Welt", "auch im engsten Bereich") : Release(copy) : Release(range) : SysFreeString_(text)
text = SysAllocString_(@"l") : all\FindText(text, 1, 0, @range) : CheckText(Where(range), "8-9", "rückwärts das letzte") : range\Release() : all\FindText(text, 0, 0, @range) : CheckText(Where(range), "2-3", "vorwärts das erste") : range\Release() : SysFreeString_(text)
text = SysAllocString_(@"Hallo Welt, wie geht's? Und mehr") : all\FindText(text, 0, 0, @range) : CheckQuad(range, 0, "länger als der Text") : SysFreeString_(text)
all\GetAttributeValue(#UIA_FontNameAttributeId, @value) : CheckText(PeekS(value\p), "Segoe UI", "Schrift") : VariantClear_(@value) : all\GetAttributeValue(#UIA_FontSizeAttributeId, @value) : CheckText(StrD(value\d, 1), "9.0", "Größe in Punkt")
font = AUI::FontCreate("Consolas", 0, 0, 0) : AUI::ControlSetFont(field, font, 20) : AUI::ObjectFree(font) : all\GetAttributeValue(#UIA_FontNameAttributeId, @value) : CheckText(PeekS(value\p), "Consolas", "Schrift aus ControlSetFont") : VariantClear_(@value) : all\GetAttributeValue(#UIA_FontSizeAttributeId, @value) : CheckText(StrD(value\d, 2), "15.00", "deren Größe in Punkt") : AUI::ControlSetFont(field, 0, 0)
all\GetAttributeValue(#UIA_IsReadOnlyAttributeId, @value) : CheckText(Str(value\vt) + Str(value\q), Str(#VT_BOOL) + "0", "änderbar") : AUI::TextFieldSetReadOnly(field, 1) : all\GetAttributeValue(#UIA_IsReadOnlyAttributeId, @value) : CheckText(Str(value\vt) + Str(value\l & $FFFF), Str(#VT_BOOL) + "65535", "nur lesen") : AUI::TextFieldSetReadOnly(field, 0)
all\GetAttributeValue(#UIA_IsItalicAttributeId, @value) : CheckQuad(value\vt, #VT_UNKNOWN, "von anderer Formatierung weiß es nichts") : VariantClear_(@value)

; Auswählen: wie mit der Maus, aber ohne Ereignis
all\Clone(@range) : range\Move(#TextUnit_Word, 1, @moved) : range\Select() : CheckText(Str(AUI::TextFieldSelectionStart(field)) + "+" + Str(AUI::TextFieldSelectionLength(field)), "6+4", "auswählen") : CheckEvents(0, 0, 0, "auswählen")
AUI::ControlEnable(field, 0) : CheckResult(range\Select(), #Locked, "gesperrt") : CheckText(Words(range), "Welt", "lesen geht noch") : AUI::ControlEnable(field, 1) : AUI::ControlShow(field, 0) : CheckResult(range\Select(), #Gone, "verborgen") : AUI::ControlShow(field, 1)

; --- Lage: gemessen am gezeichneten Bild ---

ClientToScreen_(window, @origin) : range\GetBoundingRectangles(@text) : a$ = Doubles(text) : range\Select() : SetFocus_(window) : AUI::ControlFocus(field) : ShotAway() : y = Val(StringField(a$, 2, " ")) - origin\y
For n = 12 To 200
  If Pixel(n, y) = #Accent
    If box\left = 0 : box\left = n : EndIf : box\right = n + 1
  EndIf
Next
CheckText(StringField(a$, 1, " ") + "," + StringField(a$, 3, " "), Str(origin\x + box\left) + "," + Str(box\right - box\left), "Rechteck eines Worts ist das, was markiert aussieht")
Check(Bool(ValD(StringField(a$, 2, " ")) >= origin\y + 40 And ValD(StringField(a$, 2, " ")) + ValD(StringField(a$, 4, " ")) <= origin\y + 70), "und liegt im Feld", ": " + a$)
range\Clone(@copy) : copy\MoveEndpointByRange(1, range, 0) : copy\GetBoundingRectangles(@text) : CheckText(Doubles(text), "", "ein leerer Bereich hat keins") : copy\Release()
SetText("Anfang " + RSet("", 200, "m") + " Ende") : TextProvider\GetVisibleRanges(@text) : copy = Only(text) : a$ = Words(copy) : copy\Release() : Check(Bool(a$ = Left(Content$, Len(a$)) And Len(a$) > 8 And Len(a$) < 40), "sichtbarer Teil am Anfang", ": " + a$)
AUI::TextFieldSelect(field, Len(Content$), 0) : TextProvider\GetVisibleRanges(@text) : copy = Only(text) : a$ = Words(copy) : copy\Release() : Check(Bool(a$ = Right(Content$, Len(a$)) And Len(a$) > 8 And Len(a$) < 40), "am Ende", ": " + a$)
all\Release() : TextProvider\get_DocumentRange(@all) : all\GetBoundingRectangles(@text) : a$ = Doubles(text) : Check(Bool(Val(StringField(a$, 1, " ")) >= origin\x + 10 And Val(StringField(a$, 1, " ")) + Val(StringField(a$, 3, " ")) <= origin\x + 210 And CountString(a$, " ") = 3), "nur der sichtbare Teil", ": " + a$)
all\Clone(@copy) : copy\ExpandToEnclosingUnit(#TextUnit_Word) : copy\GetBoundingRectangles(@text) : CheckText(Doubles(text), "", "weggescrollt: keins") : copy\ScrollIntoView(1) : copy\Release()
SetText("abcdef") : AUI::TextFieldSelect(field, 0, 0) : all\Release() : TextProvider\get_DocumentRange(@all)
For i = 0 To 5 ; die Stelle unter einem Punkt gehört zum Zeichen, dessen Rechteck dort ist
  all\Clone(@copy) : copy\Move(#TextUnit_Character, i, @moved) : copy\GetBoundingRectangles(@text) : a$ = Doubles(text) : Spot(0) = ValD(StringField(a$, 1, " ")) + 1 : Spot(1) = ValD(StringField(a$, 2, " ")) + 2 : copy\Release()
  TextProvider\RangeFromPoint(@Spot(), @copy) : b$ + Where(copy) + " " : copy\Release()
Next
CheckText(b$, "0-0 1-1 2-2 3-3 4-4 5-5 ", "Punkt zu Stelle und zurück")
AUI::TestSetDpi(view, 192) : all\GetBoundingRectangles(@text) : a$ = Doubles(text) : AUI::TestSetDpi(view, 96) : all\GetBoundingRectangles(@text) : b$ = Doubles(text) : Check(Bool(Abs(Val(StringField(a$, 3, " ")) - 2 * Val(StringField(b$, 3, " "))) <= 2), "bei 200 % doppelt so breit", ": " + a$ + " und " + b$)

; Ohne Rahmen beginnt der Text an der Kante, das Rechteck ist weiter das, was markiert aussieht
AUI::TextFieldSetFrame(field, 0) : AUI::TextFieldSelect(field, 0, 3) : TextProvider\GetSelection(@text) : copy = Only(text) : copy\GetBoundingRectangles(@text) : a$ = Doubles(text) : copy\Release() : ShotAway() : y = Val(StringField(a$, 2, " ")) - origin\y + 1 : n = 10 : While Pixel(n, y) = #Accent : n + 1 : Wend
CheckText(StringField(a$, 1, " ") + "," + StringField(a$, 3, " "), Str(origin\x + 10) + "," + Str(n - 10), "ohne Rahmen: Rechteck der Auswahl") : Spot(0) = origin\x + 10 : Spot(1) = origin\y + 55 : TextProvider\RangeFromPoint(@Spot(), @copy) : CheckText(Where(copy), "0-0", "ohne Rahmen: Punkt an der Kante") : copy\Release()
AUI::ControlSetText(field, LSet("", 300, "i") + "e") : AUI::TextFieldSelect(field, 301, 0) : TextProvider\GetVisibleRanges(@text) : copy = Only(text) : copy\GetBoundingRectangles(@text) : a$ = Doubles(text) : n = Val(StringField(a$, 1, " ")) - origin\x : k = n + Val(StringField(a$, 3, " ")) : Check(Bool(n = 10 And k >= 206 And k <= 210 And Right(Words(copy), 1) = "e"), "ohne Rahmen: sichtbar bis zur Kante", " " + Str(n) + " bis " + Str(k)) : copy\Release()
AUI::TextFieldSetFrame(field, 1) : SetText("abcdef") : AUI::TextFieldSelect(field, 0, 0)

; Textbereiche gegen die Referenz
RandomSeed(20261224) : RandomRanges(6000, "0,0,0,2,2,2,1,3,4,5,6")

; Langer Text: Wort für Wort und Zeichen für Zeichen bis ans Ende, das kann ein Client jederzeit verlangen
SetText(RSet("", 32700, "ab cd, ")) : Content$ = "" : For i = 1 To 5400 : Content$ + "ab c, " : Next : AUI::ControlSetText(field, Content$)
Range(0)\Release() : TextProvider\get_DocumentRange(@Range(0)) : Range(0)\MoveEndpointByUnit(1, 0, -1000000, @moved) : start = ElapsedMilliseconds() : Range(0)\Move(0, 1000000, @moved) : n = ElapsedMilliseconds() - start : PrintN("info  " + Str(moved) + " Zeichen weit in " + Str(n) + " ms")
start = ElapsedMilliseconds() : Range(0)\Move(2, -1000000, @moved) : b = ElapsedMilliseconds() - start : PrintN("info  " + Str(-moved) + " Wörter zurück in " + Str(b) + " ms")
SetText("Kurz")

; --- Passwort: kein Text, auch nicht über früher geholte Bereiche ---

CheckQuad(Pattern(secret, #UIA_TextPatternId, ?Guid_ITextProvider), 0, "ein Passwortfeld hat keinen Text") : SetText("geheim") : all\Release() : TextProvider\get_DocumentRange(@all) : AUI::TextFieldSetPassword(field, 1)
CheckResult(all\GetText(-1, @text), #Gone, "früher geholter Bereich") : CheckQuad(text, 0, "verrät nichts") : CheckResult(all\GetAttributeValue(#UIA_FontNameAttributeId, @value), #Gone, "auch keine Formatierung") : CheckResult(TextProvider\GetSelection(@text), #Gone, "keine Auswahl") : CheckResult(all\GetBoundingRectangles(@text), #Gone, "keine Breiten")
CheckResult(all\Move(0, 1, @moved), #Gone, "kein Abzählen") : CheckResult(all\Clone(@copy), #Gone, "keine Kopie") : AUI::TextFieldSetPassword(field, 0) : CheckText(Words(all), "geheim", "ohne Passwort wieder")

; --- Was der Benutzer nicht darf, darf auch hier niemand. UIA fragt meist vorher selbst, aber nicht jeder Client nutzt UIA ---

Define writer.IValueProvider = Pattern(field, #UIA_ValuePatternId, ?Guid_IValueProvider) : text = SysAllocString_(@"fremd") : AUI::TextFieldSetReadOnly(field, 1) : CheckResult(writer\SetValue(text), #Refused, "Nur-Lesen-Feld")
CheckText(AUI::ControlGetText(field), "geheim", "bleibt, wie es ist") : AUI::TextFieldSetReadOnly(field, 0) : CheckResult(writer\SetValue(text), 0, "sonst geht es") : CheckText(AUI::ControlGetText(field), "fremd", "sonst geht es") : SysFreeString_(text) : writer\Release()
n = AUI::ProgressCreate(view, 300, 10, 100, 20, 0, 9) : Define bar.IRangeValueProvider = Pattern(n, #UIA_RangeValuePatternId, ?Guid_IRangeValueProvider) : CheckResult(bar\SetValue(5), #Refused, "Fortschrittsbalken") : CheckQuad(AUI::ControlGetValue(n), 0, "steht noch auf 0") : bar\Release() : AUI::ObjectFree(n)
; Werte, die UIA selbst abfängt oder gar nicht erst schickt
writer = Pattern(field, #UIA_ValuePatternId, ?Guid_IValueProvider) : a$ = RSet("", 40000, "x") : text = SysAllocString_(@a$) : CheckResult(writer\SetValue(text), #Invalid, "mehr als ein Textfeld fasst") : CheckText(AUI::ControlGetText(field), "fremd", "dann bleibt der Text") : SysFreeString_(text)
CheckResult(writer\SetValue(0), 0, "SetValue ohne Text") : CheckText(AUI::ControlGetText(field), "", "leert das Feld") : writer\Release()
n = AUI::ComboCreate(view, 300, 10, 100, 30) : AUI::ListAdd(n, "Klein") : AUI::ListAdd(n, "Groß") : AUI::ControlSetValue(n, 0) : writer = Pattern(n, #UIA_ValuePatternId, ?Guid_IValueProvider) : text = SysAllocString_(@"Groß") : CheckResult(writer\SetValue(text), #Refused, "in eine ComboBox tippt niemand") : CheckText(AUI::ControlGetText(n), "Klein", "sie bleibt") : SysFreeString_(text) : writer\Release() : AUI::ObjectFree(n)
n = AUI::ListCreate(view, 300, 150, 100, 60) : AUI::ListAdd(n, "Eine") : Pump() : Define scroller.IScrollProvider = Pattern(n, #UIA_ScrollPatternId, ?Guid_IScrollProvider) : CheckResult(scroller\Scroll(#ScrollAmount_NoAmount, #ScrollAmount_SmallIncrement), #Refused, "alles zu sehen: kein Scrollen") : CheckResult(scroller\SetScrollPercent(-1, 50), #Refused, "auch nicht in Prozent")
scroller\get_VerticalScrollPercent(@x) : scroller\get_VerticalViewSize(@y) : CheckText(StrD(x, 1) + " " + StrD(y, 1), "-1.0 100.0", "Stelle und Größe ohne Scrollen") : For i = 1 To 9 : AUI::ListAdd(n, "Zeile " + i) : Next : Pump()
CheckResult(scroller\SetScrollPercent(NaN(), 50), #Refused, "quer keine Zahl") : CheckResult(scroller\SetScrollPercent(-1, NaN()), #Invalid, "längs keine Zahl") : CheckQuad(AUI::TestList(n, 0), 0, "nichts bewegt sich") : CheckResult(scroller\SetScrollPercent(-1, 100), 0, "ans Ende") : Check(AUI::TestList(n, 0), "ans Ende") : scroller\Release() : AUI::ObjectFree(n)

; --- Laufende Eingabe einer Eingabemethode: der angezeigte Text ist länger als der echte ---

i = AUI::TestImeTable() : PokeI(i, @MockAssociate()) : PokeI(i + 8, @MockGetContext()) : PokeI(i + 16, @MockReleaseContext()) : PokeI(i + 24, @MockGetString()) : PokeI(i + 32, @MockNotify()) : PokeI(i + 40, @MockForm()) : PokeI(i + 48, @MockForm())
SetText("ab") : AUI::ControlFocus(field) : AUI::TextFieldSelect(field, 1, 0) : ImeComp$ = RSet("", 200, Chr($3042)) : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_COMPSTR | #GCS_CURSORPOS)
all\Release() : TextProvider\get_DocumentRange(@all) : CheckText(Words(all), "ab", "der Text bleibt während der Eingabe") : range\Release() : all\Clone(@range) : range\MoveEndpointByRange(1, all, 0)
CheckResult(range\Move(0, 5, @moved), 0, "Zeichen weiter") : CheckText(Str(moved) + Where(range), "12-2", "der ganze Text ist eine Einheit") : range\MoveEndpointByUnit(0, 2, -9, @moved) : CheckText(Str(moved) + Words(range), "-1ab", "zurück") : range\ExpandToEnclosingUnit(0) : CheckText(Words(range), "ab", "Zeichen")
TextProvider\GetSelection(@text) : copy = Only(text) : copy\ExpandToEnclosingUnit(0) : CheckText(Where(copy), "0-2", "auch mitten im Text ist alles eine Einheit") : copy\Release()
ImeComp$ = "" : SendMessage_(window, #WM_IME_COMPOSITION, 0, 0) : SendMessage_(window, #WM_IME_ENDCOMPOSITION, 0, 0) : range\ExpandToEnclosingUnit(0) : CheckText(Words(range), "a", "danach wieder Zeichen") : range\Release()
SetText("a" + Chr($3042) + "b") : TextProvider\get_DocumentRange(@range) : range\MoveEndpointByUnit(0, 0, 2, @moved) : range\GetBoundingRectangles(@text) : a$ = Doubles(text) : range\Release() : SetText("ab") : TextProvider\get_DocumentRange(@range) : range\MoveEndpointByUnit(0, 0, 1, @moved) : AUI::TextFieldSelect(field, 1, 0)
ImeComp$ = Chr($3042) : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_COMPSTR | #GCS_CURSORPOS) : range\GetBoundingRectangles(@text) : CheckText(Words(range) + Doubles(text), "b" + a$, "das Rechteck liegt hinter der laufenden Eingabe") : range\Release() : ImeComp$ = "" : SendMessage_(window, #WM_IME_COMPOSITION, 0, 0) : SendMessage_(window, #WM_IME_ENDCOMPOSITION, 0, 0)
; Bereiche von vorher: einer reicht über das Ende des neuen Texts, einer endet dort, wo die Eingabe steht
SetText("ein langer Text") : all\Release() : TextProvider\get_DocumentRange(@all) : SetText("Köln") : all\Clone(@range) : range\MoveEndpointByUnit(1, 0, -2, @moved) : SetText("Kiel") : AUI::TextFieldSelect(field, 1, 0) : ImeComp$ = Smiley$ : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_COMPSTR | #GCS_CURSORPOS)
SetText("ein langer Text") : TextProvider\get_DocumentRange(@copy) : SetText("Kiel") : AUI::TextFieldSelect(field, 1, 0) : SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_COMPSTR | #GCS_CURSORPOS) : copy\GetText(-1, @text) : CheckQuad(SysStringLen_(text), 4, "Bereich länger als der Text") : CheckText(Bstr(text), "Kiel", "Bereich länger als der Text") : copy\Release()
CheckText(Where(range) + Words(range), "0-2Ki", "ein früherer Bereich zählt weiter im echten Text") : range\Release() : ImeComp$ = "" : SendMessage_(window, #WM_IME_COMPOSITION, 0, 0) : SendMessage_(window, #WM_IME_ENDCOMPOSITION, 0, 0)

; Eine leere Auswahl ist ein leeres Array und kein Fehler
Define chooser.ISelectionProvider = Pattern(list, #UIA_SelectionPatternId, ?Guid_ISelectionProvider) : text = 0 : n = 9 : CheckResult(chooser\GetSelection(@text), 0, "nichts gewählt") : If text : SafeArrayGetUBound_(text, 1, @n) : SafeArrayDestroy_(text) : EndIf : Check(Bool(text And PeekL(@n) = -1), "nichts gewählt: leeres Array") : chooser\Release()
SendMessage_(window, #WM_USER + 3, 0, 0) ; WIN_MSG_ACCESS kann jeder schicken, ohne Aufruf dahinter geschieht nichts

; --- Lage und Fokus ---

x = origin\x + 15 : y = origin\y + 105 : root\ElementProviderFromPoint(x, y, @found) : object = Provider(button, ?Guid_IRawElementProviderFragment) : Check(Bool(found = object), "Element unter einem Punkt") : object\Release() : found\Release()
x = origin\x + 15 : y = origin\y + 155 + 28 : root\ElementProviderFromPoint(x, y, @found) : found\QueryInterface(?Guid_IRawElementProviderSimple, @object) : simple\Release() : simple = object : simple\GetPropertyValue(#UIA_NamePropertyId, @value) : CheckText(PeekS(value\p), "Zwei", "Zeile unter einem Punkt") : VariantClear_(@value) : found\Release()
x = origin\x + 500 : root\ElementProviderFromPoint(x, y, @found) : Check(Bool(found And found <> fragment), "sonst die View") : found\QueryInterface(?Guid_IRawElementProviderFragmentRoot, @object) : Check(Bool(object = root), "sonst die View") : object\Release() : found\Release()
root\GetFocus(@found) : object = Provider(field, ?Guid_IRawElementProviderFragment) : Check(Bool(found = object), "Fokus") : Release(found) : Release(object) : CheckResult(fragment\SetFocus(), 0, "Fokus setzen") : CheckQuad(AUI::TestFocus(view), button, "Fokus setzen")
Define rootSimple.IRawElementProviderSimple = Provider(view, ?Guid_IRawElementProviderSimple) : rootSimple\GetPropertyValue(#UIA_HasKeyboardFocusPropertyId, @value) : CheckText(Str(value\vt) + Str(value\q), Str(#VT_BOOL) + "0", "die View hat ihn dann nicht")
SetFocus_(WindowID(0)) : rootSimple\GetPropertyValue(#UIA_HasKeyboardFocusPropertyId, @value) : CheckQuad(value\vt, #VT_EMPTY, "sonst antwortet Windows für das Fenster") : SetFocus_(window) : Pump() : rootSimple\Release()
found = Provider(list, ?Guid_IRawElementProviderFragment, 1) : CheckResult(found\SetFocus(), 0, "auf eine Zeile") : CheckText(Str(Bool(AUI::TestFocus(view) = list)) + Str(AUI::ControlGetValue(list)), "11", "sie ist dann gewählt") : root\GetFocus(@object) : same = Provider(list, ?Guid_IRawElementProviderFragment)
Check(Bool(object And object <> same), "und hat ihn") : Release(object) : Release(same) : SetFocus_(WindowID(0)) : Pump() : root\GetFocus(@object) : CheckQuad(object, 0, "ohne Fokus im Fenster keins") : found\Release()
AUI::ControlEnable(button, 0) : CheckResult(fragment\SetFocus(), #Locked, "gesperrt") : AUI::ControlEnable(button, 1) : AUI::ControlShow(button, 0) : CheckResult(fragment\SetFocus(), #Gone, "verborgen") : AUI::ControlShow(button, 1) : Pump() : Clicks = 0

n = AUI::ListCreate(view, 300, 150, 100, 60) : For i = 1 To 9 : AUI::ListAdd(n, "Zeile " + i) : Next : Pump() : x = origin\x + 392 : y = origin\y + 180 : root\ElementProviderFromPoint(x, y, @found) : object = Provider(n, ?Guid_IRawElementProviderFragment) : Check(Bool(found And found = object), "die Bildlaufleiste gehört zur Liste, nicht zu einer Zeile") : Release(object) : Release(found) : AUI::ObjectFree(n)

; Jede Kante gehört noch dazu oder gerade nicht mehr
Define spots$ = "9,105,V 10,105,B 109,105,B 110,105,V 15,99,V 15,100,B 15,129,B 15,130,V 105,155,Z 109,165,Z 60,175,Z" : b$ = "" : object = Provider(button, ?Guid_IRawElementProviderFragment) : same = Provider(view, ?Guid_IRawElementProviderFragment) : other = Provider(list, ?Guid_IRawElementProviderFragment)
For i = 1 To CountString(spots$, " ") + 1
  a$ = StringField(spots$, i, " ") : x = origin\x + Val(StringField(a$, 1, ",")) : y = origin\y + Val(StringField(a$, 2, ",")) : root\ElementProviderFromPoint(x, y, @found) : b$ + StringField(a$, 1, ",") + "," + StringField(a$, 2, ",") + ","
  If found = object : b$ + "B " : ElseIf found = same : b$ + "V " : ElseIf found = other : b$ + "L " : Else : b$ + "Z " : EndIf
  Release(found)
Next
CheckText(Trim(b$), spots$, "Element an den Kanten") : Release(object) : Release(same) : Release(other) : Dim Edge.d(3) : found = Provider(list, ?Guid_IRawElementProviderFragment, 0) : found\get_BoundingRectangle(@Edge()) : found\Release()
CheckText(StrD(Edge(0) - origin\x, 0) + " " + StrD(Edge(2), 0), "12 96", "ohne Bildlaufleiste ist eine Zeile so breit wie die Liste ohne ihren Rand")

; Zwei Views: Jede kennt nur ihren eigenen Fokus, auch bei offenem Menü, und Nachbarn hat keine
n = AUI::ViewCreate(WindowID(0), 700, 0, 100, 100) : i = AUI::ButtonCreate(n, 0, 0, 80, 30, "nebenan") : Define second.IRawElementProviderFragmentRoot = Provider(n, ?Guid_IRawElementProviderFragmentRoot), aside.IRawElementProviderFragment = Provider(n, ?Guid_IRawElementProviderFragment)
aside\Navigate(#NavigateDirection_NextSibling, @found) : CheckQuad(found, 0, "eine View hat keine Nachbarn") : aside\Navigate(#NavigateDirection_PreviousSibling, @found) : CheckQuad(found, 0, "auch nicht davor") : aside\Navigate(#NavigateDirection_Parent, @found) : CheckQuad(found, 0, "darüber ist das Fenster") : aside\Release()
a = AUI::MenuCreate(view) : AUI::MenuAdd(a, "Eintrag") : SetFocus_(window) : AUI::ControlFocus(button) : AUI::MenuShow(a, button) : Pump() : Key(#VK_DOWN) : second\GetFocus(@object) : CheckQuad(object, 0, "das Menü der anderen zählt hier nicht") : root\GetFocus(@object) : Check(object, "dort schon") : Release(object) : AUI::ObjectFree(a)
AUI::ObjectFree(i) : SetFocus_(AUI::ViewWindow(n)) : second\GetFocus(@object) : CheckQuad(object, 0, "Fenster mit Fokus, aber kein Control") : second\Release() : AUI::ObjectFree(n) : SetFocus_(window) : Pump() : Clicks = 0

; Fokus setzen: wo es nicht geht, im Menü, im Aufklappfenster und wenn das Control dabei verschwindet
n = AUI::LabelCreate(view, 300, 10, 80, 20, "Notiz", 0) : CheckResult(Focus(n), #Refused, "ein Label nimmt ihn nicht") : AUI::ObjectFree(n) : CheckResult(Focus(view), 0, "das Fenster holt sich Windows")
aside = Provider(view, ?Guid_IRawElementProviderFragment) : text = 1 : CheckResult(aside\GetRuntimeId(@text), 0, "Kennung der View") : CheckQuad(text, 0, "die hat ihr Fenster") : aside\Release() : fragment\GetRuntimeId(@text) : Check(text, "ein Control hat eine eigene") : SafeArrayDestroy_(text)
SetFocus_(WindowID(0)) : EnableWindow_(window, 0) : CheckResult(Focus(button), #Refused, "Fenster gesperrt") : EnableWindow_(window, 1) : CheckResult(Focus(button), 0, "wieder frei")
a = AUI::MenuCreate(view) : AUI::MenuAdd(a, "Eins") : i = AUI::MenuAdd(a, "Zwei") : AUI::MenuShow(a, button) : Pump() : CheckResult(Focus(i), 0, "Menüeintrag") : CheckQuad(AUI::TestPopup(0, 1), i, "er ist markiert") : CheckQuad(AUI::TestFocus(view), button, "der Fokus bleibt am Button") : AUI::ObjectFree(a)
n = AUI::ComboCreate(view, 300, 10, 100, 30) : AUI::ListAdd(n, "Klein") : AUI::ListAdd(n, "Groß") : AUI::ControlSetValue(n, 0) : AUI::ControlFocus(n) : Pump() : Key(#VK_F4) : i = AUI::TestPopup(0, 2) : CheckResult(Focus(i, 1), 0, "Eintrag im Aufklappfenster") : CheckText(Str(AUI::ControlGetValue(i)) + Str(AUI::ControlGetValue(n)), "10", "markiert, aber noch nicht gewählt")
Key(#VK_ESCAPE) : AUI::ObjectFree(n) : Victim = AUI::ButtonCreate(view, 300, 10, 80, 30, "flüchtig") : SetFocus_(WindowID(0)) : b = SetWindowsHookEx_(#WH_CALLWNDPROC, @FreeOnFocus(), 0, GetCurrentThreadId_()) : CheckResult(Focus(Victim), #Gone, "das Control verschwindet dabei") : UnhookWindowsHookEx_(b) : Victim = 0
AUI::ControlFocus(button) : Pump() : Clicks = 0

; --- Namen: das erste Control einer View, ein Button nur mit Icon ---

n = AUI::ViewCreate(WindowID(0), 700, 0, 100, 100) : i = AUI::TextFieldCreate(n, 0, 0, 80, 30, "Inhalt") : CheckText(NameOf(i), "-", "davor steht kein Label") : a = AUI::ButtonCreate(n, 0, 40, 80, 30, "") : CheckText(NameOf(a), "-", "Button ohne alles")
AUI::ControlSetTooltip(a, "Löschen") : CheckText(NameOf(a), "Löschen", "ein Button nur mit Icon heißt wie sein Tooltip") : AUI::ControlSetText(a, "links" + #TAB$ + "rechts") : CheckText(NameOf(a), "links" + #TAB$ + "rechts", "Tastenkürzel gibt es nur im Menü")
CheckText(Property(a, #UIA_AcceleratorKeyPropertyId) + Property(a, #UIA_LocalizedControlTypePropertyId) + Property(a, #UIA_HelpTextPropertyId), "--Löschen", "Button: kein Kürzel, seine Art benennt Windows, der Tooltip ist jetzt die Hilfe")
b = AUI::ListCreate(n, 0, 80, 80, 60) : AUI::ListAdd(b, "Zeile") : AUI::ControlSetAccessibleName(b, "Liste") : AUI::ControlSetTooltip(b, "Hilfe zur Liste") : CheckText(Property(b, #UIA_HelpTextPropertyId, 0) + Property(b, #UIA_NamePropertyId, 0), "-Zeile", "die Hilfe gehört der Liste, nicht jeder Zeile")
CheckText(Property(n, #UIA_HelpTextPropertyId) + Property(n, #UIA_IsKeyboardFocusablePropertyId) + Property(n, #UIA_IsEnabledPropertyId) + Property(n, #UIA_IsOffscreenPropertyId) + Property(n, #UIA_NamePropertyId), "-----", "was für die View gilt, sagt Windows selbst") : AUI::ObjectFree(n)
; Ein Textfeld, das aus seinem Scrollbereich gescrollt ist, hat Text, aber keine Rechtecke
n = AUI::ViewCreate(WindowID(0), 700, 0, 100, 100) : a = AUI::ScrollAreaCreate(n, 0, 0, 100, 60) : b = AUI::TextFieldCreate(a, 0, 0, 80, 30, "oben") : AUI::ButtonCreate(a, 0, 300, 80, 30, "unten") : Pump() : elsewhere = Pattern(b, #UIA_TextPatternId, ?Guid_ITextProvider) : elsewhere\get_DocumentRange(@copy)
copy\GetBoundingRectangles(@text) : a$ = Doubles(text) : AUI::ControlSetValue(a, 200) : Pump() : copy\GetBoundingRectangles(@text) : b$ = Doubles(text) : CheckText(Str(CountString(a$, " ")) + b$ + Words(copy), "3oben", "nach oben hinausgescrollt") : copy\Release() : elsewhere\Release() : AUI::ObjectFree(n)
; Zwei Gruppen von Optionsfeldern, eines davon ist verborgen
n = AUI::ViewCreate(WindowID(0), 700, 0, 100, 100) : a = AUI::OptionCreate(n, 0, 0, 80, 20, "a", 0) : b = AUI::OptionCreate(n, 0, 20, 80, 20, "b", a) : AUI::ControlShow(b, 0) : b = AUI::OptionCreate(n, 0, 40, 80, 20, "c", a) : i = AUI::OptionCreate(n, 0, 60, 80, 20, "d", 0)
CheckText(Property(b, #UIA_PositionInSetPropertyId) + Property(b, #UIA_SizeOfSetPropertyId) + " " + Property(i, #UIA_PositionInSetPropertyId) + Property(i, #UIA_SizeOfSetPropertyId), "22 11", "das wievielte von wie vielen") : AUI::ObjectFree(n)

; --- Während eine View verschwindet, gibt es ihre Controls schon nicht mehr ---

n = AUI::ViewCreate(WindowID(0), 700, 0, 100, 100) : i = AUI::ButtonCreate(n, 0, 0, 80, 30, "Letzter") : a = AUI::MenuCreate(n) : AUI::MenuAdd(a, "Eintrag") : AUI::MenuShow(a, i) : Pump() : LateElement = Provider(i, ?Guid_IRawElementProviderSimple)
b = SetWindowsHookEx_(#WH_CALLWNDPROC, @AskAlways(), 0, GetCurrentThreadId_()) : AUI::ObjectFree(n) : UnhookWindowsHookEx_(b) : Check(Bool(LateAsked > 3 And LateFailed = 0), "Fragen, während die View verschwindet", ": " + Str(LateFailed) + " von " + Str(LateAsked) + " beantwortet") : LateElement\Release() : LateElement = 0

; --- Während einer Meldung verschwindet die View, das gemeldete Control oder ein anderes ---

Define *table = AUI::TestAccessTable(), Dim saved(7), kind, rounds, Dim part(4) : CopyMemory(*table, @saved(), 64)
PokeI(*table + 16, @MockEvent()) : PokeI(*table + 24, @MockChange()) : PokeI(*table + 32, @MockStructure()) : PokeI(*table + 40, @MockListening())
For kind = 0 To 5
  TellAt = 0
  Repeat
    TellAt + 1 : n = AUI::ViewCreate(WindowID(0), 700, 0, 200, 200) : part(0) = n : part(1) = AUI::ButtonCreate(n, 0, 0, 80, 30, "a") : part(2) = AUI::TextFieldCreate(n, 0, 40, 80, 30, "b") : part(3) = AUI::ListCreate(n, 0, 80, 80, 60) : AUI::ListAdd(part(3), "c") : part(4) = AUI::ComboCreate(n, 0, 150, 80, 30) : AUI::ListAdd(part(4), "d") : AUI::ListAdd(part(4), "e")
    Pump() : SetFocus_(AUI::ViewWindow(n)) : AUI::ControlFocus(part(1)) : Pump() : If kind < 5 : Victim = part(kind) : Else : AUI::ControlFocus(part(4)) : Key(#VK_F4) : Victim = part(4) : EndIf
    Told = 0 : AUI::ButtonCreate(n, 100, 0, 80, 30, "neu") : AUI::ControlSetText(part(1), "x") : AUI::ControlEnable(part(1), 0) : AUI::ControlSetText(part(2), "y") : AUI::ListAdd(part(3), "z") : AUI::ControlSetValue(part(3), 1) : AUI::ControlSetValue(part(4), 1) : AUI::ControlSetText(part(1), "xx") : AUI::ControlFocus(part(2))
    Pump() : AUI::ObjectFree(n) : Pump() : rounds + 1
  Until Told < TellAt Or rounds > 200
Next
; Mehr als 64 Controls gehen in mehreren Nachrichten hinaus. Hört gerade niemand zu, ist alles sofort vergessen
Procedure.l MockDeaf()
  ProcedureReturn 0
EndProcedure
Procedure.l MockString(*text, length.l)
  ProcedureReturn 0
EndProcedure
TellAt = 0 : n = AUI::ViewCreate(WindowID(0), 700, 0, 200, 200) : Dim lot(99) : For i = 0 To 99 : lot(i) = AUI::ButtonCreate(n, 0, i, 80, 30, "a") : Next : Pump()
Told = 0 : For i = 0 To 99 : AUI::ControlSetText(lot(i), "b") : Next : Pump() : CheckQuad(Told, 100, "100 neue Namen, 100 Meldungen")
PokeI(*table + 40, @MockDeaf()) : Told = 0 : For i = 0 To 99 : AUI::ControlSetText(lot(i), "c") : Next : Pump() : PokeI(*table + 40, @MockListening()) : AUI::ControlSetText(lot(0), "d") : Pump() : CheckQuad(Told, 1, "ohne Zuhörer sammelt sich nichts an")
; Kein Speicher für den Provider, die View oder den Text: Dann fällt die Meldung aus
For i = 1 To 5
  a = AUI::ListCreate(n, 0, 0, 80, 60) : AUI::ListAdd(a, "x") : AUI::TestFailAlloc(1) : Pump() : AUI::TestFailAlloc(0) : If i < 4 : AUI::ControlSetAccessibleName(a, "x") : AUI::ListAdd(a, "y") : EndIf : AUI::ControlSetValue(a, 0) : AUI::TestFailAlloc(i % 4) : Pump() : AUI::TestFailAlloc(0) : AUI::ObjectFree(a)
Next
CheckQuad(Nobody, 0, "nie eine Meldung ohne Element")
AUI::ObjectFree(n) : n = AUI::ViewCreate(WindowID(0), 700, 0, 200, 200) : AUI::TestFailAlloc(1) : CheckQuad(SendMessage_(AUI::ViewWindow(n), #WM_GETOBJECT, 0, -25), 0, "WM_GETOBJECT ohne Speicher") : AUI::TestFailAlloc(0)
b = PeekI(*table + 72) : a = AUI::ComboCreate(n, 0, 0, 80, 30) : AUI::ListAdd(a, "x") : AUI::ListAdd(a, "y") : Pump() : PokeI(*table + 72, @MockString()) : Told = 0 : AUI::ControlSetValue(a, 1) : AUI::ControlSetAccessibleName(a, "z") : Pump() : PokeI(*table + 72, b) : CheckQuad(Told, 0, "ohne Speicher für den Text keine Meldung") : AUI::ObjectFree(n) : Pump()
CopyMemory(@saved(), *table, 64) : Check(Bool(rounds > 40 And rounds < 200 And Refusals > 30), "etwas verschwindet mitten in einer Meldung", ": " + Str(rounds) + " Runden, " + Str(Refusals) + "-mal Shutdown abgelehnt") : Clicks = 0 : SetFocus_(window) : Pump()

; --- Ohne Speicher ---

AUI::TestFailAlloc(1) : CheckResult(all\Clone(@copy), #NoMemory, "Clone ohne Speicher") : CheckQuad(copy, 0, "kein Bereich") : AUI::TestFailAlloc(1) : CheckResult(TextProvider\GetSelection(@text), #NoMemory, "GetSelection ohne Speicher") : CheckQuad(text, 0, "kein Array")
AUI::TestFailAlloc(1) : CheckQuad(AUI::TestProvider(list, 0), 0, "Zeile ohne Speicher") : AUI::TestFailAlloc(0) : n = AUI::ButtonCreate(view, 200, 100, 50, 30, "neu") : For i = 1 To 2 : AUI::TestFailAlloc(1) : CheckQuad(AUI::TestProvider(n, -1), 0, "Control ohne Speicher") : Next : AUI::TestFailAlloc(0)
object = AUI::TestProvider(n, -1) : Check(object, "danach geht es") : object\Release() : AUI::ObjectFree(n)
n = AUI::ViewCreate(WindowID(0), 700, 0, 100, 100) : i = AUI::ButtonCreate(n, 0, 0, 80, 30, "neu") : AUI::TestFailAlloc(2) : CheckQuad(AUI::TestProvider(i, -1), 0, "View ohne Speicher") : AUI::TestFailAlloc(0) : object = AUI::TestProvider(i, -1) : Check(object, "danach auch hier") : object\Release() : AUI::ObjectFree(n) : CheckError(0, "der Client setzt keinen Fehlercode")

; --- Fremde Threads: der UI-Thread erledigt es, sobald er Nachrichten abholt ---

foreign\simple = Provider(button, ?Guid_IRawElementProviderSimple) : foreign\button = Pattern(button, #UIA_InvokePatternId, ?Guid_IInvokeProvider) : foreign\field = Pattern(field, #UIA_ValuePatternId, ?Guid_IValueProvider) : foreign\text = SysAllocString_(@"von nebenan")
foreign\thread = CreateThread(@ForeignThread(), @foreign) : While WaitThread(foreign\thread, 0) = 0 : Pump() : Wend
CheckText(PeekS(foreign\name\p) + Str(foreign\result[0]) + Str(foreign\result[1]) + Str(foreign\result[2]) + " " + Hex(foreign\result[3], #PB_Long), "Los000 " + Hex(#Invalid, #PB_Long), "Aufrufe aus einem anderen Thread") : VariantClear_(@foreign\name) : SysFreeString_(foreign\text)
CheckText(AUI::ControlGetText(field), "von nebenan", "Text gesetzt") : CheckEvents(2, AUI::#Event_Change, field, "beide Ereignisse kommen an")
invoke = foreign\button : invoke\Release() : Release(foreign\field)
; Der Client fragt weiter, während View und AsmUI verschwinden und wiederkommen
foreign\thread = CreateThread(@ForeignLoop(), @foreign)
i = foreign\loops : While foreign\loops < i + 50 : Pump(1) : Wend : AUI::ObjectFree(button) : i = foreign\loops : While foreign\loops < i + 5 : Pump(1) : Wend
For n = 1 To 4 : Range(n - 1)\Release() : Next : all\Release() : TextProvider\Release() : simple\Release() : fragment\Release() : root\Release()
CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : i = foreign\loops : While foreign\loops < i + 5 : Pump(1) : Wend
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : button = AUI::ButtonCreate(view, 0, 0, 50, 30, "neu") : i = foreign\loops : While foreign\loops < i + 5 : Pump(1) : Wend : foreign\stop = 1
While WaitThread(foreign\thread, 0) = 0 : Pump(1) : Wend : CheckQuad(foreign\failed, 0, "nie eine andere Antwort") : Check(Bool(foreign\loops > 60), "der Thread kam durch") : CheckQuad(AUI::Shutdown(), 0, "keine Lecks nach dem Neustart")
CheckQuad(AUI::TestCounter(3), 0, "kein COM-Objekt übrig")
TestEnd()
