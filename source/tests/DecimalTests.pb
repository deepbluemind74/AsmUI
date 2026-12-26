; DecimalTests.pb - prüft Kommazahlen und Schrittweite im Zahlenfeld
;
; Das Modell rechnet nur mit Text und ganzen Zahlen, wie das Zahlenfeld selbst es soll, und sagt bei zufälligen Eingaben
; Text, Wert, Cursor und Ereignisse voraus. Ganze Zahlen prüft NumberTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

Import "user32.lib"
  CreateWindowStationW.i(name.i, flags.l, access.l, security.i)
EndImport

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 120
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261224
CompilerEndIf
#None = -1 << 60

Global field, ThreadResult, KeysDown = -1
Global M$, MCaret, MAnchor, MValue, MLow, MHigh, MEvents, Places, Unit = 1, Point$ = ","

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure Hold(shift, control)
  Protected Dim state.a(255), keys = shift | control << 1
  If keys = KeysDown : ProcedureReturn : EndIf
  KeysDown = keys : state(#VK_SHIFT) = shift * $80 : state(#VK_CONTROL) = control * $80 : SetKeyboardState_(@state(0))
EndProcedure

Procedure Press(key, shift = #False, control = #False) : Hold(shift, control) : Send(#WM_KEYDOWN, key) : EndProcedure
Procedure Type(text$)
  Protected i : Hold(#False, #False) : For i = 1 To Len(text$) : Send(#WM_CHAR, Asc(Mid(text$, i))) : Next
EndProcedure
Procedure Enter(text$) : Press('A', #False, #True) : Press(#VK_DELETE) : Type(text$) : EndProcedure

Procedure Wheel(delta)
  Protected at.POINT : at\x = 140 : at\y = 115 : ClientToScreen_(window, @at)
  SendMessage_(window, #WM_MOUSEWHEEL, (delta & $FFFF) << 16, (at\x & $FFFF) | (at\y & $FFFF) << 16)
EndProcedure

; Text, Wert, Cursor und Auswahl
Procedure.s Fields()
  ProcedureReturn AUI::ControlGetText(field) + " " + Str(AUI::ControlGetValue(field)) + " " + Str(AUI::TextFieldSelectionStart(field)) + "+" + Str(AUI::TextFieldSelectionLength(field))
EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = AUI::NumberFieldSetDecimals(field, 3) + AUI::NumberFieldSetStep(field, 3)
EndProcedure

; --- Modell ---

Procedure.s Figure(value.q)
  Protected text$, sign$ : If value < 0 : sign$ = "-" : value = -value : EndIf
  text$ = Str(value) : If Places : text$ = RSet(text$, Places + 1, "0") : If Len(Str(value)) > Places + 1 : text$ = Str(value) : EndIf : text$ = Left(text$, Len(text$) - Places) + Point$ + Right(text$, Places) : EndIf
  ProcedureReturn sign$ + text$
EndProcedure

; Zahl im Text oder #None
Procedure.q Number(text$)
  Protected sign = 1, whole$, part$, result.q
  If Left(text$, 1) = "-" : sign = -1 : text$ = Mid(text$, 2) : EndIf
  whole$ = StringField(text$, 1, Point$) : If Places : part$ = StringField(text$, 2, Point$) : EndIf : If whole$ + part$ = "" : ProcedureReturn #None : EndIf
  whole$ + LSet(part$, Places, "0") : whole$ = LTrim(whole$, "0") : If Len(whole$) > 12 : result = 1 << 50 : Else : result = Val(whole$) : EndIf
  ProcedureReturn sign * result
EndProcedure

Procedure.q Limit(value.q)
  If value > MHigh : value = MHigh : EndIf : If value < MLow : value = MLow : EndIf : ProcedureReturn value
EndProcedure

Procedure Typed()
  Protected value.q = Number(M$) : If value <> #None And Limit(value) = value And value <> MValue : MValue = value : MEvents + 1 : EndIf
EndProcedure

; Kann dieser Text beim Tippen entstehen?
Procedure Allowed(text$)
  Protected i, c$, commas, after
  If Len(text$) > 11 + Bool(Places) : ProcedureReturn 0 : EndIf
  For i = 1 To Len(text$)
    c$ = Mid(text$, i, 1)
    If c$ = "-" : If i > 1 Or MLow >= 0 : ProcedureReturn 0 : EndIf
    ElseIf c$ = Point$ : commas + 1 : If commas > 1 Or Places = 0 : ProcedureReturn 0 : EndIf
    ElseIf FindString("0123456789", c$) = 0 : ProcedureReturn 0
    Else : after + commas : EndIf
  Next
  ProcedureReturn Bool(after <= Places)
EndProcedure

Procedure Insert(text$)
  Protected low = MCaret, high = MAnchor, all$ : If low > high : Swap low, high : EndIf
  If text$ = "," Or text$ = "." : text$ = Point$ : EndIf
  all$ = Left(M$, low) + text$ + Mid(M$, high + 1) : If text$ <> "" And Allowed(all$) : M$ = all$ : MCaret = low + Len(text$) : MAnchor = MCaret : Typed() : EndIf
EndProcedure

Procedure Erase(back)
  Protected low = MCaret, high = MAnchor : If low > high : Swap low, high : EndIf
  If low = high : If back : low - 1 : Else : high + 1 : EndIf : EndIf
  If low < 0 Or high > Len(M$) : ProcedureReturn : EndIf
  M$ = Left(M$, low) + Mid(M$, high + 1) : MCaret = low : MAnchor = low : Typed()
EndProcedure

Procedure Count(steps)
  Protected value.q = Number(M$) : If value = #None : value = MValue : EndIf
  M$ = Figure(Limit(Limit(value) + steps * Unit)) : MAnchor = 0 : MCaret = Len(M$) : Typed()
EndProcedure

Procedure Put(value.q)
  If M$ <> Figure(value) : M$ = Figure(value) : MCaret = Len(M$) : MAnchor = MCaret : EndIf
EndProcedure

Procedure Settle()
  Protected value.q = Number(M$) : If value = #None : value = MValue : EndIf
  value = Limit(value) : Put(value) : If value <> MValue : MValue = value : MEvents + 1 : EndIf
EndProcedure

Procedure.s Model()
  Protected low = MCaret, high = MAnchor : If low > high : Swap low, high : EndIf
  ProcedureReturn M$ + " " + Str(MValue) + " " + Str(low) + "+" + Str(high - low)
EndProcedure

Define a, b, i, j, k, n, ok, detail$, text$, other, label, thread, station, oldStation, mutex, value, sum.d, before
AUI::Init() : OpenTestWindow(0, #W, #H) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
other = AUI::ButtonCreate(view, 10, 10, 50, 30, "") : label = AUI::TextFieldCreate(view, 10, 50, 50, 30, "") : field = AUI::NumberFieldCreate(view, 100, 100, 120, 30, 0, 100000) : AUI::ControlFocus(field)

; --- Vom Programm ---

text$ = Space(8) : GetLocaleInfo_(#LOCALE_USER_DEFAULT, #LOCALE_SDECIMAL, @text$, 8) : AUI::ControlSetValue(field, 1250) : CheckText(AUI::ControlGetText(field), "1250", "vorher eine ganze Zahl")
CheckQuad(AUI::NumberFieldSetDecimals(field, 2), 1, "NumberFieldSetDecimals") : CheckText(AUI::ControlGetText(field), "12" + Left(text$, 1) + "50", "mit dem Zeichen aus Windows") : CheckQuad(AUI::ControlGetValue(field), 1250, "der Wert bleibt") : CheckEvents(0, 0, 0, "kein Ereignis")
AUI::TestPoint(field, ',') : AUI::ControlSetValue(field, 5) : CheckText(Fields(), "0,05 5 4+0", "führende Nullen") : AUI::ControlSetValue(field, 0) : CheckText(Fields(), "0,00 0 4+0", "Null") : AUI::ControlSetValue(field, 999999) : CheckText(Fields(), "1000,00 100000 7+0", "begrenzt")
AUI::ControlSetRange(field, -2147483648, 2147483647) : AUI::ControlSetValue(field, -5) : CheckText(Fields(), "-0,05 -5 5+0", "negativ und kleiner als eins") : AUI::ControlSetValue(field, -2147483648) : CheckText(Fields(), "-21474836,48 -2147483648 12+0", "kleinste Zahl")
AUI::NumberFieldSetDecimals(field, 99) : AUI::TestPoint(field, ',') : CheckText(Fields(), "-2,147483648 -2147483648 12+0", "höchstens neun Stellen") : AUI::ControlSetValue(field, 1) : CheckText(Fields(), "0,000000001 1 11+0", "neun Stellen")
Enter("99999999999") : CheckText(Fields(), "99999999999 1 11+0", "viel zu groß: der Wert bleibt") : Type(",") : Press(#VK_RETURN) : CheckText(Fields(), "2,147483647 2147483647 11+0", "nichts läuft über") : Pump() : Clicks = 0
AUI::NumberFieldSetDecimals(field, -3) : CheckText(Fields(), "2147483647 2147483647 10+0", "wieder ganze Zahlen") : Type(",") : CheckText(Fields(), "2147483647 2147483647 10+0", "dort gibt es kein Komma")

; --- Tippen ---

AUI::ControlSetRange(field, 0, 10000) : AUI::NumberFieldSetDecimals(field, 2) : AUI::TestPoint(field, ',') : AUI::ControlSetValue(field, 100) : Enter("1") : CheckText(Fields(), "1 100 1+0", "die Eins ist wieder 1,00") : CheckEvents(0, 0, 0, "schon derselbe Wert")
Type("2,5") : CheckText(Fields(), "12,5 1250 4+0", "der Wert folgt") : CheckEvents(2, AUI::#Event_Change, field, "bei 12 und 12,5, nicht beim Komma") : Type("07") : CheckText(Fields(), "12,50 1250 5+0", "zwei Stellen, mehr nicht") : Type(",") : CheckText(Fields(), "12,50 1250 5+0", "nur ein Komma")
Enter(".5") : CheckText(Fields(), ",5 50 2+0", "ein Punkt wird zum Komma") : Press(#VK_RETURN) : CheckText(Fields(), "0,50 50 4+0", "aufgeräumt") : Enter(",") : CheckText(Fields(), ", 50 1+0", "nur ein Komma ist keine Zahl") : Press(#VK_RETURN) : CheckText(Fields(), "0,50 50 4+0", "der letzte Wert kommt zurück") : Enter("-") : CheckText(Fields(), " 50 0+0", "kein Minus ohne negative Werte")
Enter("100,01") : CheckText(Fields(), "100,01 10000 6+0", "zu groß") : AUI::ControlFocus(other) : CheckText(Fields(), "100,00 10000 6+0", "ohne Fokus der nächste erlaubte") : AUI::ControlFocus(field) : AUI::ControlSetValue(field, 1234) : Press(#VK_HOME) : Press(#VK_RIGHT) : Press(#VK_RIGHT) : Press(#VK_DELETE) : CheckText(Fields(), "1234 1234 2+0", "Komma gelöscht: 1234,00 ist zu groß") : Type(",") : CheckText(Fields(), "12,34 1234 3+0", "wieder da") : Press(#VK_HOME) : Type(",") : CheckText(Fields(), "12,34 1234 0+0", "davor keins")
AUI::TestPoint(field, '.') : AUI::ControlSetValue(field, 100) : Enter("1,5") : CheckText(Fields(), "1.5 150 3+0", "wo der Punkt gilt, wird das Komma dazu") : AUI::TestPoint(field, ',')
AUI::ControlSetValue(field, 1250) : AUI::NumberFieldSetDecimals(field, 1) : AUI::TestPoint(field, ',') : Enter("7,5") : AUI::NumberFieldSetDecimals(field, 0) : Press('Z', #False, #True) : CheckText(Fields(), "75 75 2+0", "Rückgängig holt keine Kommazahl zurück") : Pump() : Clicks = 0

; --- Zählen ---

AUI::NumberFieldSetDecimals(field, 1) : AUI::TestPoint(field, ',') : AUI::ControlSetValue(field, 0) : For i = 1 To 1000 : Press(#VK_UP) : sum + 0.1 : Next : CheckText(Fields(), "100,0 1000 0+5", "tausendmal 0,1 sind 100,0") : Check(Bool(sum <> 100.0), "mit double wären sie es nicht") : CheckEvents(1000, AUI::#Event_Change, field, "tausend Schritte")
AUI::NumberFieldSetDecimals(field, 2) : AUI::TestPoint(field, ',') : CheckQuad(AUI::NumberFieldSetStep(field, 25), 1, "NumberFieldSetStep") : AUI::ControlSetValue(field, 10) : Press(#VK_UP) : CheckText(Fields(), "0,35 35 0+4", "Schritt von 0,25") : Press(#VK_PRIOR) : CheckText(Fields(), "2,85 285 0+4", "Bild auf zählt zehn davon") : Click(208, 125) : CheckText(Fields(), "2,60 260 0+4", "Pfeil mit der Maus") : Wheel(240) : CheckText(Fields(), "3,10 310 0+4", "Mausrad")
Press(#VK_NEXT) : Press(#VK_NEXT) : CheckText(Fields(), "0,00 0 0+4", "am Rand ist Schluss") : AUI::NumberFieldSetStep(field, 2147483647) : AUI::ControlSetRange(field, -2147483648, 2147483647) : Press(#VK_PRIOR) : CheckQuad(AUI::ControlGetValue(field), 2147483647, "größter Schritt läuft nicht über") : Press(#VK_NEXT) : CheckQuad(AUI::ControlGetValue(field), -2147483648, "auch nicht zurück")
AUI::NumberFieldSetStep(field, 0) : AUI::ControlSetValue(field, 5) : Press(#VK_UP) : CheckQuad(AUI::ControlGetValue(field), 6, "Schritt 0 zählt wie 1") : AUI::NumberFieldSetStep(field, -7) : Press(#VK_UP) : CheckQuad(AUI::ControlGetValue(field), 7, "auch ein negativer") : Pump() : Clicks = 0

; --- Einfügen ---

mutex = CreateMutex_(0, 0, "AsmUI-Test-Clipboard") : oldStation = GetProcessWindowStation_() ; wie in FieldTests.pb
If WaitForSingleObject_(mutex, 15000) <> #WAIT_TIMEOUT : station = CreateWindowStationW(0, 0, $2000000, 0) : EndIf
If station And SetProcessWindowStation_(station)
  Restore Pastes
  Repeat
    Read.s text$ : Read.s detail$ : If text$ = "" : Break : EndIf
    AUI::ControlSetRange(field, -500000, 500000) : AUI::ControlSetValue(field, 20) : Press('A', #False, #True) : SetClipboardText(text$) : Press('V', #False, #True) : CheckText(AUI::ControlGetText(field), detail$, "Einfügen von '" + text$ + "'")
  ForEver
  AUI::ControlSetValue(field, 1250) : Press(#VK_END) : SetClipboardText("1") : Press('V', #False, #True) : CheckText(AUI::ControlGetText(field), "12,50", "dahinter ist kein Platz") : Press(#VK_HOME) : SetClipboardText("3,") : Press('V', #False, #True) : CheckText(AUI::ControlGetText(field), "12,50", "ein zweites Komma") : SetClipboardText("-3") : Press('V', #False, #True) : CheckText(AUI::ControlGetText(field), "-312,50", "davor geht es")
  ClearClipboard() : SetProcessWindowStation_(oldStation) : CloseWindowStation_(station)
Else
  PrintN("NOT TESTED  Zwischenablage, sie ließ sich nicht abtrennen")
EndIf
ReleaseMutex_(mutex) : CloseHandle_(mutex) : Pump() : Clicks = 0
DataSection
  Pastes:
  Data.s "3,5", "3,5", " -12,34 ", "-12,34", "1.234,50", "0,20", "1.234", "0,20", "3.5", "0,20", "1,234", "0,20", "1,2,3", "0,20", ",5", ",5", ".", ",", "7,", "7,", "12 ,5", "0,20", "3,5 €", "0,20", "1234567890,12", "0,20", "", ""
EndDataSection

; --- Zufällige Eingaben gegen das Modell ---

AUI::ObjectFree(field) : RandomSeed(#SEED) : ok = #True : detail$ = ""
For j = 1 To #ROUNDS
  Places = Random(4) : If Random(9) = 0 : Places = 9 : EndIf : Unit = 1 : Point$ = Mid(",.'", Random(2) + 1, 1) : n = 1 : For i = 1 To Places : n * 10 : Next
  If n > 100000 : n = 100000 : EndIf : MLow = Random(60 * n) - 40 * n : MHigh = MLow + Random(300 * n) : If Random(9) = 0 : MLow = -2147483648 : MHigh = 2147483647 : EndIf
  field = AUI::NumberFieldCreate(view, 100, 100, 120, 30, MLow, MHigh) : AUI::NumberFieldSetDecimals(field, Places) : AUI::TestPoint(field, Asc(Point$)) : AUI::ControlFocus(field) : Press(#VK_END) : M$ = Figure(MLow) : MValue = MLow : MCaret = Len(M$) : MAnchor = MCaret : MEvents = 0 : Pump() : Clicks = 0
  For i = 1 To 100
    k = Random(20)
    Select k
      Case 0 To 5 : text$ = Mid("0123456789-", Random(10) + 1, 1) : Type(text$) : Insert(text$)
      Case 6, 7 : text$ = Mid(",.", Random(1) + 1, 1) : Type(text$) : Insert(text$)
      Case 8, 9 : Press(#VK_BACK) : Erase(#True)
      Case 10 : Press(#VK_DELETE) : Erase(#False)
      Case 11 : Press(#VK_HOME) : MCaret = 0 : MAnchor = 0
      Case 12 : Press(#VK_END, #True) : MCaret = Len(M$)
      Case 13 : n = Random(3) : Press(Val(StringField("33,34,38,40", n + 1, ","))) : Count(Val(StringField("10,-10,1,-1", n + 1, ",")))
      Case 14 : n = Random(1) : Click(208, 105 + n * 20) : Count(1 - n * 2)
      Case 15 : Press(#VK_RETURN) : Settle()
      Case 16 : AUI::ControlFocus(other) : AUI::ControlFocus(field) : Press(#VK_END) : Settle() : MCaret = Len(M$) : MAnchor = MCaret
      Case 17 : n = MLow + Random(500) : If MLow > -2147483000 : n - 100 : EndIf : AUI::ControlSetValue(field, n) : MValue = Limit(n) : Put(MValue)
      Case 18 : n = Random(1) * 2 - 1 : Wheel(n * 120) : Count(n)
      Case 19 : Unit = 1 + Random(200) : AUI::NumberFieldSetStep(field, Unit)
      Case 20 : n = Places : Places = Random(5) : AUI::NumberFieldSetDecimals(field, Places) : AUI::TestPoint(field, Asc(Point$)) : M$ = Figure(MValue) : MCaret = Len(M$) : MAnchor = MCaret
    EndSelect
    If Fields() <> Model() : ok = #False : detail$ = ": " + Fields() + " statt " + Model() + ", Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(k) + ", Stellen " + Str(Places) : Break 2 : EndIf
  Next
  Pump() : If Clicks <> MEvents : ok = #False : detail$ = ": " + Str(Clicks) + " Ereignisse statt " + Str(MEvents) + " in Runde " + Str(j) : Break : EndIf
  AUI::ObjectFree(field)
Next
Check(ok, Str(#ROUNDS * 100) + " zufällige Eingaben gleich Modell", detail$) : Pump() : Clicks = 0

; --- Fehler, Speichermangel, Lecks ---

If ok : field = AUI::NumberFieldCreate(view, 100, 100, 120, 30, 0, 5000) : EndIf : AUI::ControlSetValue(field, 1250) : AUI::NumberFieldSetDecimals(field, 0)
CheckQuad(AUI::NumberFieldSetDecimals(0, 2), 0, "kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "kein Handle") : CheckQuad(AUI::NumberFieldSetDecimals(label, 2), 0, "ein Textfeld") : CheckError(AUI::#ErrorCode_WrongType, "ein Textfeld") : CheckQuad(AUI::NumberFieldSetDecimals(view, 2), 0, "eine View") : CheckError(AUI::#ErrorCode_WrongType, "eine View")
CheckQuad(AUI::NumberFieldSetStep(0, 2), 0, "Schritt ohne Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "Schritt ohne Handle") : CheckQuad(AUI::NumberFieldSetStep(other, 2), 0, "Schritt für einen Button") : CheckError(AUI::#ErrorCode_WrongType, "Schritt für einen Button")
thread = CreateThread(@ForeignThread(), 0) : WaitThread(thread, 10000) : CheckQuad(ThreadResult, 0, "fremder Thread") : text$ = Fields() : b = #True : n = 0
For i = 1 To 12
  AUI::TestFailAlloc(i) : k = AUI::NumberFieldSetDecimals(field, 3) : a = AUI::LastError() : AUI::TestFailAlloc(0)
  If k = 0 : n + 1 : If a <> AUI::#ErrorCode_OutOfMemory Or Fields() <> text$ : b = #False : EndIf : Press(#VK_UP) : AUI::ControlSetValue(field, 1250) : If AUI::ControlGetText(field) <> "1250" : b = #False : EndIf : EndIf
  AUI::NumberFieldSetDecimals(field, 0) : AUI::ControlSetValue(field, 1250)
Next
Check(Bool(b And n), "Speichermangel: alles bleibt beim Alten", " " + Str(n) + " Fehler") : CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")
CheckAllFunctions("Font,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,Knob,ScrollArea,List,Combo,Menu,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Version,Event,View,Label,Option,Checkbox,Switch,Slider,Progress,Control,TextField,Theme,Table,Editor")
TestEnd()
