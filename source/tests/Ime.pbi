; Ime.pbi - nachgestellte Eingabemethode für die Tests von Textfeld und Editor
;
; Ein echtes IME lässt sich nicht fernsteuern. MockIme() ersetzt deshalb die Funktionen von Windows in der Tabelle des
; Prüfkörpers. Vorher AsmUI.pbi mit dem Prüfkörper, Window.pbi und Control.pbi einbinden.

#WM_IME_STARTCOMPOSITION = $10D : #WM_IME_ENDCOMPOSITION = $10E : #WM_IME_COMPOSITION = $10F
#GCS_COMPSTR = 8 : #GCS_COMPATTR = $10 : #GCS_CURSORPOS = $80 : #GCS_RESULTSTR = $800

Global ImeOn, ImeOpen, ImeResult$, ImeComp$, ImeAttributes$, ImeCursor, ImeCancels, ImeX, ImeY, ImeEcho, ImeShort

Procedure.l MockAssociate(window, context, flags.l)
  ImeOn = Bool(context = 0 And flags = $10) : ProcedureReturn 1
EndProcedure

Procedure.i MockGetContext(window)
  ImeOpen + 1 : ProcedureReturn 77
EndProcedure

Procedure.l MockReleaseContext(window, context)
  ImeOpen - Bool(context = 77) : ProcedureReturn 1
EndProcedure

Procedure.l MockGetString(context, what.l, *buffer, size.l)
  Protected i, *text, length
  Select what
    Case #GCS_CURSORPOS : ProcedureReturn ImeCursor
    Case #GCS_COMPSTR : *text = @ImeComp$ : length = Len(ImeComp$) * 2
    Case #GCS_RESULTSTR : *text = @ImeResult$ : length = Len(ImeResult$) * 2
    Case #GCS_COMPATTR
      length = Len(ImeAttributes$)
      If *buffer : For i = 0 To length - 1 : PokeA(*buffer + i, Val(Mid(ImeAttributes$, i + 1, 1))) : Next : EndIf
      ProcedureReturn length
  EndSelect
  If *buffer And length : CopyMemory(*text, *buffer, length) : length - ImeShort : EndIf
  ProcedureReturn length
EndProcedure

Procedure.l MockNotify(context, action.l, index.l, value.l)
  If action = $15 And index = 4 : ImeCancels + 1 : EndIf
  If ImeEcho ; manche schicken das sofort
    ImeComp$ = "" : SendMessage_(window, #WM_IME_COMPOSITION, 0, 0) : SendMessage_(window, #WM_IME_ENDCOMPOSITION, 0, 0)
  EndIf
  ProcedureReturn 1
EndProcedure

Procedure.l MockSetComposition(context, *form.LONG)
  ImeX = PeekL(*form + 4) : ImeY = PeekL(*form + 8) : ProcedureReturn 1
EndProcedure

Procedure.l MockSetCandidate(context, *form)
  If PeekL(*form + 8) <> ImeX Or PeekL(*form + 12) <= ImeY : ImeX = -1 : EndIf
  ProcedureReturn 1
EndProcedure

Procedure MockIme()
  Protected *table = AUI::TestImeTable()
  PokeI(*table, @MockAssociate()) : PokeI(*table + 8, @MockGetContext()) : PokeI(*table + 16, @MockReleaseContext())
  PokeI(*table + 24, @MockGetString()) : PokeI(*table + 32, @MockNotify()) : PokeI(*table + 40, @MockSetComposition()) : PokeI(*table + 48, @MockSetCandidate())
EndProcedure

; Schickt den Stand einer laufenden Eingabe
Procedure Compose(text$, cursor, attributes$ = "", more = 0)
  ImeComp$ = text$ : ImeCursor = cursor : ImeAttributes$ = attributes$
  SendMessage_(window, #WM_IME_COMPOSITION, 0, #GCS_COMPSTR | #GCS_COMPATTR | #GCS_CURSORPOS | more)
EndProcedure
