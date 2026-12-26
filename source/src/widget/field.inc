; widget/field.inc - das einzeilige Textfeld
;
; Der mehrzeilige Editor baut darauf auf und steht in editor.inc. Wo er etwas anders macht, prüft der Code hier
; CTL_LINES.
;
; Ein FIELD ist ein CONTROL mit Cursor, Auswahl, Verlauf und Eingabemethode. Stellen im Text zählen
; UTF-16-Einheiten ab 0, so wie Len() in PureBasic. Der Cursor steht nur zwischen ganzen Zeichen: Ein
; Emoji aus mehreren Teilen oder ein Buchstabe mit kombinierendem Akzent zählt als eines. Wo ein
; Zeichen beginnt und endet, sagt DirectWrite.
;
; Jede Änderung baut den Text neu auf und tauscht ihn mit ctl_SwapText aus. Der alte Text wandert in
; den Verlauf, Rückgängig tauscht ihn einfach zurück.
;
; Als Passwortfeld zeigt es je Zeichen einen Punkt, siehe ctl_Layout. Stellen und Zeichengrenzen bleiben
; dabei gleich. Es verrät auch sonst nichts: kein Kopieren, keine Wortgrenzen, keine Eingabemethode.

extrn '__imp_CreateCaret' as CreateCaret:qword
extrn '__imp_DestroyCaret' as DestroyCaret:qword
extrn '__imp_SetCaretPos' as SetCaretPos:qword
extrn '__imp_ShowCaret' as ShowCaret:qword
extrn '__imp_GetMessageTime' as GetMessageTime:qword
extrn '__imp_GetDoubleClickTime' as GetDoubleClickTime:qword
extrn '__imp_GetSystemMetrics' as GetSystemMetrics:qword
extrn '__imp_GetStringTypeW' as GetStringTypeW:qword
extrn '__imp_IsClipboardFormatAvailable' as IsClipboardFormatAvailable:qword
extrn '__imp_GetThreadUILanguage' as GetThreadUILanguage:qword

FLD_AWAY  = -30000                               ; dort ist der Cursor nicht zu sehen
FLD_MAX   = 32767                                ; Zeichen, wie bei einem Eingabefeld von Windows
FLD_STEPS = 100                                  ; so oft geht Rückgängig
FLD_INSET = 8                                    ; Abstand des Texts zu den Seiten
FLD_CLIP  = 6                                    ; ab hier wird er abgeschnitten

; Art einer Änderung. Gleiche direkt nacheinander sind im Verlauf ein Schritt
FLD_SINGLE = 0                                   ; immer ein eigener Schritt
FLD_TYPE   = 1
FLD_BACK   = 2
FLD_DELETE = 3
FLD_STEP   = 4                                   ; Zahlenfeld: Pfeil, Taste oder Mausrad
FLD_PROGRAM = 5                                  ; TextFieldReplace: eigener Schritt ohne Ereignis

; FIELD.flags
FLD_READONLY = 1                                 ; der Benutzer kann den Text nicht ändern
FLD_PASSWORD = 2                                 ; Punkte statt Text
FLD_NUMBER   = 4                                 ; Zahlenfeld, siehe number.inc
FLD_BARE     = 8                                 ; ohne Rahmen, Fläche und Abstände
FLD_NO_IME   = FLD_READONLY+FLD_PASSWORD+FLD_NUMBER ; damit ist die Eingabemethode abgeschaltet

; Was im Kontextmenü gerade geht, ein Bit je Eintrag von fld_menu_keys
FLD_CAN_UNDO   = 1
FLD_CAN_REDO   = 2
FLD_CAN_CUT    = 8
FLD_CAN_COPY   = 16
FLD_CAN_PASTE  = 32
FLD_CAN_DELETE = 64
FLD_CAN_ALL    = 256

; Art eines Zeichens, bestimmt die Wortgrenzen
FLD_SPACE = 1
FLD_WORD  = 2
FLD_OTHER = 3
FLD_BREAK = 4                                    ; Zeilenvorschub, nur im Editor, jeder steht für sich

struct FIELD
  base         CONTROL
  undo         dq ?                              ; Listen aus FLDSTEP, der neueste zuerst
  redo         dq ?
  length       dd ?                              ; Zeichen in CONTROL.text
  caret        dd ?                              ; bewegliches Ende der Auswahl
  anchor       dd ?                              ; festes Ende, ohne Auswahl gleich caret
  scroll       dd ?                              ; so viele Pixel ist der Text nach links verschoben
  group        dd ?                              ; Art der letzten Änderung, solange nichts dazwischen kam
  lead         dd ?                              ; erste Hälfte eines Zeichens aus zwei WM_CHAR
  clicks       dd ?                              ; 1 bis 3
  click_time   dd ?
  click_x      dd ?
  click_y      dd ?
  caret_x      dd ?                              ; Cursor in Pixeln der View
  caret_top    dd ?
  caret_bottom dd ?
  ime_length   dd ?                              ; CONTROL.shown ist der Text mit so vielen Zeichen der
  ime_caret    dd ?                              ; laufenden Eingabe an der Stelle caret
  ime_start    dd ?                              ; davon wird dieser Teil gerade umgewandelt
  ime_stop     dd ?
  flags        dd ?                              ; FLD_READONLY, FLD_PASSWORD, FLD_NUMBER, FLD_BARE
ends

struct FLDSTEP
  next   dq ?
  text   dq ?                                    ; Stand vor der Änderung
  length dd ?
  caret  dd ?
  anchor dd ?
         dd ?
ends

; --- Öffentlich ---

; Einzeiliges Textfeld, meldet AUI::#Event_Change. Der Text hat höchstens 32767 Zeichen,
; Zeilenumbrüche und Tabulatoren werden Leerzeichen, andere Steuerzeichen fallen weg.
; Ausgabe: Handle, bei Fehler 0
api TextFieldCreate:i, view:i, x:l, y:l, width:l, height:l, text:s
  fastcall ctl_Create,addr fld_class,[view],[x],[y],[width],[height],[text],TXT_LEFT+TXT_MIDDLE
  ret
endp

; Wählt Text aus und setzt den Cursor dahinter, im Editor scrollt er dorthin. Die Stelle zählt ab 0 und wird auf den Text begrenzt,
; count = 0 setzt nur den Cursor, count < 0 wählt bis zum Ende. Angeschnittene Zeichen kommen ganz in
; die Auswahl.
; Ausgabe: 1, bei Fehler 0
api TextFieldSelect:l uses rbx rsi rdi, field:i, start:l, count:l
  fastcall ctl_Get,[field],CTL_FIELD
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall fld_Finish,rbx
  mov    edi,[rbx+FIELD.length]
  xor    eax,eax
  mov    esi,[start]
  test   esi,esi
  cmovs  esi,eax
  cmp    esi,edi
  cmovg  esi,edi                                 ; esi, edi = Anfang und Ende
  mov    eax,[count]
  test   eax,eax
  js     .limited
  add    rax,rsi
  cmp    rax,rdi
  cmovl  edi,eax
.limited:
  cmp    [count],0
  cmove  edi,esi
  fastcall fld_SelectWhole,rbx,esi,edi
.failed:
  ret
endp

; Ersetzt die Auswahl oder fügt Text am Cursor ein, der Cursor steht danach dahinter. Anders als bei ControlSetText
; bleibt der Verlauf: Der Benutzer kann es mit Strg+Z in einem Schritt zurücknehmen. Ein leerer Text löscht die
; Auswahl. Das geht auch, wenn der Text für den Benutzer schreibgeschützt ist. Ein Ereignis gibt es nicht. Wird der
; Text zu lang, bleibt alles, wie es war. Bei Zahlenfeldern geht es nicht.
; Ausgabe: 1, bei Fehler 0
api TextFieldReplace:l uses rbx rsi rdi r12 r13 r14, field:i, text:s
  fastcall ctl_Get,[field],CTL_FIELD+CTL_TEXT
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  xor    esi,esi                                 ; rsi, edi = bereinigter Text und seine Länge
  xor    edi,edi
  cmp    [text],0
  je     .measured
  invoke lstrlenW,[text]
  mov    edi,eax
.measured:
  mov    r14d,FLD_MAX                            ; r14d = Grenze
  lea    r12,[fld_Clean]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  mov    r14d,EDT_MAX
  lea    r12,[edt_Clean]
.no_lines:
  cmp    edi,r14d
  ja     .too_long
  fastcall fld_Finish,rbx
  lea    rcx,[rdi*2+2]
  fastcall mem_Alloc,rcx
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  test   edi,edi
  jz     .cleaned
  fastcall r12,rsi,[text],edi
  mov    edi,eax
.cleaned:
  fastcall fld_Edges,rbx
  mov    r12d,eax                                ; r12d, r13d = Auswahl
  mov    r13d,edx
  mov    ecx,edx
  sub    ecx,eax
  mov    eax,ecx
  or     eax,edi
  jz     .same
  mov    eax,[rbx+FIELD.length]
  sub    eax,ecx
  add    eax,edi
  cmp    eax,r14d
  ja     .too_long
  mov    r14d,[rbx+FIELD.flags]                  ; der Schutz gilt nur für den Benutzer
  and    [rbx+FIELD.flags],not FLD_READONLY
  mov    [rbx+FIELD.group],FLD_SINGLE
  fastcall fld_Edit,rbx,r12d,r13d,rsi,edi,FLD_PROGRAM
  mov    edi,eax
  mov    [rbx+FIELD.flags],r14d
  mov    [rbx+FIELD.group],FLD_SINGLE
  fastcall mem_Free,rsi
  test   edi,edi
  jz     .failed
.done:
  mov    [core_error_ui],AUI_ERROR_NONE          ; Der Text ist da, alles andere lässt sich nachholen
  mov    eax,1
  ret
.same:
  fastcall mem_Free,rsi
  jmp    .done
.too_long:
  fastcall mem_Free,rsi
  fastcall core_Fail,AUI_ERROR_TEXT_TOO_LONG
.failed:
  xor    eax,eax
  ret
endp

; Ausgabe: Anfang der Auswahl oder Stelle des Cursors, ab 0; bei Fehler 0, siehe LastError
api TextFieldSelectionStart:l, field:i
  fastcall ctl_Get,[field],CTL_FIELD
  test   rax,rax
  jz     .failed
  fastcall fld_Edges,rax
.failed:
  ret
endp

; Ausgabe: Anzahl der ausgewählten Zeichen, bei Fehler 0, siehe LastError
api TextFieldSelectionLength:l, field:i
  fastcall ctl_Get,[field],CTL_FIELD
  test   rax,rax
  jz     .failed
  fastcall fld_Edges,rax
  sub    edx,eax
  mov    eax,edx
.failed:
  ret
endp

; Macht daraus ein Passwortfeld (on <> 0) oder wieder ein normales. Es zeigt je Zeichen einen Punkt,
; Kopieren und Ausschneiden gehen dann nicht. ControlGetText liefert weiter den Text. Bei Zahlenfeld und
; Editor geht es nicht.
; Ausgabe: 1, bei Fehler 0
api TextFieldSetPassword:l, field:i, on:l
  fastcall fld_SetFlag,[field],FLD_PASSWORD,[on]
  ret
endp

; Schützt den Text vor Änderungen durch den Benutzer (on <> 0) oder gibt ihn wieder frei. Auswählen und
; Kopieren gehen weiter, auch ControlSetText.
; Ausgabe: 1, bei Fehler 0
api TextFieldSetReadOnly:l, field:i, on:l
  fastcall fld_SetFlag,[field],FLD_READONLY,[on]
  ret
endp

; Zeigt Textfeld oder Editor ohne Rahmen (on = 0) oder wieder mit, so beginnt jedes. Ohne Rahmen zeichnet es nur Text,
; Auswahl und Cursor, was darunter liegt, bleibt zu sehen. Der Text beginnt genau an der linken Kante, im Editor auch
; genau an der oberen. Dass das Feld den Fokus hat, zeigt dann nur noch der Cursor; das Programm erfährt es mit
; ViewGetFocus. Der Editor behält seine Bildlaufleisten. Beim Zahlenfeld geht es nicht.
; Ausgabe: 1, bei Fehler 0
api TextFieldSetFrame:l uses rbx, field:i, on:l
  fastcall ctl_Get,[field],CTL_FIELD+CTL_TEXT
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    eax,[rbx+FIELD.flags]
  mov    ecx,eax
  or     eax,FLD_BARE
  and    ecx,not FLD_BARE
  cmp    [on],0
  cmovne eax,ecx
  cmp    eax,[rbx+FIELD.flags]
  je     .done
  mov    [rbx+FIELD.flags],eax
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  mov    [rbx+EDITOR.dpi],0                      ; der Platz für den Text gilt nicht mehr
.no_lines:
  fastcall wgt_Send,rbx,WGT_ON_LAYOUT,0,0
  fastcall wgt_Invalidate,rbx
.done:
  mov    eax,1
.failed:
  ret
endp

; Rechnet einen Abstand zwischen Rand und Text in Pixel um, ohne Rahmen ist er 0.
; Ausgabe: eax, zerstört: flüchtige Register
func fld_Px, field:i, value:l
  xor    eax,eax
  test   [rcx+FIELD.flags],FLD_BARE
  jnz    .done
  fastcall ctl_Px,rcx,rdx
.done:
  ret
endp

; Ausgabe: eax = Abstand des Texts nach rechts, einzeilig, ohne Rahmen nur der Platz für den Cursor;
;          zerstört: flüchtige Register
func fld_Right, field:i
  mov    rax,[rcx+OBJECT.class]
  mov    edx,[rax+CTLCLASS.right]
  mov    eax,EDT_CARET
  test   [rcx+FIELD.flags],FLD_BARE
  cmovnz edx,eax
  fastcall ctl_Px,rcx,rdx
  ret
endp

; Ändert ein Flag. Bei einem Fehler bleibt alles, wie es war.
; Eingabe: field = Handle, flag = FLD_READONLY oder FLD_PASSWORD
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func fld_SetFlag uses rbx rsi rdi, field:i, flag:l, on:l
  mov    edx,CTL_FIELD
  mov    eax,CTL_FIELD+CTL_TEXT                  ; den Wert eines Zahlenfelds zu verbergen, wäre witzlos
  test   [flag],FLD_PASSWORD
  cmovnz edx,eax
  fastcall ctl_Get,[field],edx
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    rcx,[rbx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  test   [flag],FLD_PASSWORD
  jnz    .wrong_type
.no_lines:
  fastcall fld_Finish,rbx
  mov    esi,[rbx+FIELD.flags]                   ; esi, rdi = bisheriger Stand
  mov    eax,[flag]
  mov    ecx,eax
  not    ecx
  and    ecx,esi
  or     eax,esi
  cmp    [on],0
  cmove  eax,ecx
  mov    [rbx+FIELD.flags],eax
  test   [flag],FLD_PASSWORD
  jz     .same_text
  xor    edi,edi
  xchg   rdi,[rbx+CONTROL.layout]
  fastcall ctl_Layout,rbx
  test   rax,rax
  jz     .undo
  fastcall txt_LayoutFree,rdi
  fastcall fld_Update,rbx,1
.same_text:
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .update
  fastcall fld_EnableIme,rbx
.update:
  fastcall wgt_Invalidate,rbx
  mov    eax,1
  ret
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
  ret
.undo:
  mov    [rbx+FIELD.flags],esi
  mov    [rbx+CONTROL.layout],rdi
.failed:
  xor    eax,eax
  ret
endp

; Erlaubt die Eingabemethode nur in einem Feld, dessen Text der Benutzer sehen und ändern darf.
; Zerstört: flüchtige Register
func fld_EnableIme, field:i
  xor    edx,edx
  test   [rcx+FIELD.flags],FLD_NO_IME
  setz   dl
  fastcall ime_Enable,[rcx+WIDGET.view],edx
  ret
endp

; --- Zeichen und Wörter ---

; Sucht das Zeichen, zu dem eine Stelle im angezeigten Text gehört.
; Eingabe: hit = TXTHIT
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func fld_Locate, field:i, position:l, hit:i
  mov    rax,[rcx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jnz    .lines
  fastcall ctl_Layout,rcx
  test   rax,rax
  jz     .failed
  fastcall txt_HitPosition,rax,[position],[hit],0
.failed:
  ret
.lines:
  fastcall edt_Locate,rcx,rdx,r8
  ret
endp

; Ausgabe: eax = Stelle hinter dem Zeichen an position, am Ende dieselbe, zerstört: flüchtige Register
func fld_Next, field:i, position:l
  locals
    .hit TXTHIT
  endl
  fastcall fld_Locate,[field],[position],addr .hit
  test   eax,eax
  mov    eax,[position]
  cmovnz eax,[.hit.stop]
  ret
endp

; Ausgabe: eax = Anfang des Zeichens vor position, am Anfang 0, zerstört: flüchtige Register
func fld_Prev, field:i, position:l
  locals
    .hit TXTHIT
  endl
  mov    edx,[position]
  test   edx,edx
  jz     .none
  dec    edx
  fastcall fld_Locate,[field],edx,addr .hit
  test   eax,eax
.none:
  mov    eax,[position]
  cmovnz eax,[.hit.start]
  ret
endp

; Ausgabe: eax = FLD_SPACE, FLD_WORD, FLD_BREAK oder FLD_OTHER, wie am Ende des Texts; ein Passwort ist ein
; einziges Wort. Zerstört: flüchtige Register
func fld_Class, field:i, position:l
  locals
    .type dd ?
  endl
  mov    eax,FLD_WORD
  test   [rcx+FIELD.flags],FLD_PASSWORD
  jnz    .done
  mov    edx,[position]
  mov    rcx,[rcx+CONTROL.text]
  lea    rdx,[rcx+rdx*2]
  movzx  ecx,word [rdx]
  mov    eax,FLD_SPACE
  cmp    ecx,' '
  je     .done
  cmp    ecx,0A0h                                ; geschützt
  je     .done
  cmp    ecx,3000h                               ; in chinesischer Breite
  je     .done
  cmp    ecx,9
  je     .done
  mov    eax,FLD_BREAK
  cmp    ecx,10
  je     .done
  mov    eax,FLD_WORD
  cmp    ecx,'_'
  je     .done
  mov    [.type],0                               ; IsCharAlphaNumeric kennt keine japanischen Silben
  invoke GetStringTypeW,CT_CTYPE1,rdx,1,addr .type
  mov    eax,FLD_OTHER
  mov    ecx,FLD_WORD
  test   [.type],C1_ALPHA+C1_DIGIT
  cmovnz eax,ecx
.done:
  ret
endp

; Ist es ein Buchstabe ohne Akzent, eine Ziffer oder ein Unterstrich? Zwischen zwei solchen darf der Cursor immer stehen.
; Ausgabe: eax = 1 oder 0, zerstört: rcx, rdx
func fld_IsPlain, char:l
  xor    eax,eax
  cmp    ecx,'_'
  je     .yes
  lea    edx,[rcx-'0']
  cmp    edx,10
  jb     .yes
  or     ecx,20h
  sub    ecx,'a'
  cmp    ecx,26
  jae    .done
.yes:
  inc    eax
.done:
  ret
endp

; Geht so weit, wie die Zeichen von einer Art sind.
; Eingabe: class = FLD_SPACE, FLD_WORD, FLD_OTHER oder FLD_BREAK, dann steht dort ein Zeilenvorschub
; Ausgabe: eax = neue Stelle, zerstört: flüchtige Register
func fld_Run uses rbx rsi rdi, field:i, position:l, backwards:l, class:l
  mov    rbx,[field]
  mov    esi,[position]
  cmp    [class],FLD_BREAK
  je     .break
.next:
  cmp    [class],FLD_WORD
  jne    .slow
  test   [rbx+FIELD.flags],FLD_PASSWORD
  jnz    .slow
.plain:                                          ; so weit geht es ohne das Layout, sonst dauerten Wörter mit Millionen
  mov    rdi,[rbx+CONTROL.text]                  ; Zeichen Sekunden
  cmp    [backwards],0
  jne    .plain_back
  movzx  ecx,word [rdi+rsi*2]
  fastcall fld_IsPlain,ecx
  test   eax,eax
  jz     .slow
  movzx  ecx,word [rdi+rsi*2+2]
  fastcall fld_IsPlain,ecx
  test   eax,eax
  jz     .slow
  inc    esi
  jmp    .plain
.plain_back:
  cmp    esi,2
  jb     .slow
  movzx  ecx,word [rdi+rsi*2-2]
  fastcall fld_IsPlain,ecx
  test   eax,eax
  jz     .slow
  movzx  ecx,word [rdi+rsi*2-4]
  fastcall fld_IsPlain,ecx
  test   eax,eax
  jz     .slow
  dec    esi
  jmp    .plain
.slow:
  cmp    [backwards],0
  jne    .back
  fastcall fld_Next,rbx,esi
  mov    edi,eax
  fastcall fld_Class,rbx,esi
  jmp    .compare
.back:
  fastcall fld_Prev,rbx,esi
  mov    edi,eax
  fastcall fld_Class,rbx,edi
.compare:
  cmp    eax,[class]
  jne    .done
  cmp    edi,esi                                 ; am Rand oder kein Speicher für das Layout
  je     .done
  mov    esi,edi
  jmp    .next
.break:
  cmp    [backwards],0
  sete   al
  movzx  eax,al
  add    esi,eax
.done:
  mov    eax,esi
  ret
endp

; Ein Schritt des Cursors: ein Zeichen oder mit word = 1 bis zum nächsten Wortanfang. Dabei hält er auch am
; Ende und am Anfang jeder Zeile.
; Ausgabe: eax = neue Stelle, zerstört: flüchtige Register
func fld_Step uses rbx rsi rdi, field:i, position:l, backwards:l, word:l
  mov    rbx,[field]
  mov    esi,[position]
  cmp    [backwards],0
  jne    .back
  cmp    [word],0
  jne    .next_word
  fastcall fld_Next,rbx,esi
  ret
.next_word:
  fastcall fld_Class,rbx,esi
  mov    edi,eax
  fastcall fld_Run,rbx,esi,0,edi
  cmp    edi,FLD_BREAK                           ; der Zeilenanfang zählt auch vor Leerzeichen
  je     .stepped
  fastcall fld_Run,rbx,eax,0,FLD_SPACE
.stepped:
  ret
.back:
  cmp    [word],0
  jne    .last_word
  fastcall fld_Prev,rbx,esi
  ret
.last_word:
  fastcall fld_Run,rbx,esi,1,FLD_SPACE
  mov    esi,eax
  fastcall fld_Prev,rbx,esi
  mov    edi,eax
  fastcall fld_Class,rbx,eax
  cmp    eax,FLD_BREAK
  je     .line
  fastcall fld_Run,rbx,esi,1,eax
  ret
.line:
  mov    eax,esi
  cmp    esi,[position]
  cmove  eax,edi
  ret
endp

; --- Cursor und Auswahl ---

; Ausgabe: eax, edx = Anfang und Ende der Auswahl, zerstört: r8
func fld_Edges, field:i
  mov    eax,[rcx+FIELD.caret]
  mov    edx,[rcx+FIELD.anchor]
  cmp    eax,edx
  jbe    .done
  xchg   eax,edx
.done:
  ret
endp

; Setzt Cursor und Auswahl. Neu gezeichnet wird nur, wenn sich dadurch etwas ändert: Der Cursor
; selbst gehört Windows. Zerstört: flüchtige Register
func fld_Select, field:i, anchor:l, caret:l
  mov    rcx,[field]
  mov    [rcx+FIELD.group],FLD_SINGLE
  mov    rax,[rcx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  xor    eax,eax
  xchg   eax,[rcx+EDITOR.tail_next]
  mov    [rcx+EDITOR.tail],eax
  mov    [rcx+EDITOR.goal],-1
.no_lines:
  mov    eax,[rcx+FIELD.caret]
  mov    edx,[rcx+FIELD.anchor]
  mov    r8d,[caret]
  mov    r9d,[anchor]
  mov    [rcx+FIELD.caret],r8d
  mov    [rcx+FIELD.anchor],r9d
  sub    edx,eax
  sub    r9d,r8d
  or     edx,r9d                                 ; 0 = weder vorher noch jetzt etwas ausgewählt
  setnz  dl
  movzx  edx,dl
  fastcall fld_Update,rcx,edx
  fastcall acc_Note,[field],ACC_NEW_CARET
  ret
endp

; Wählt einen Teil des Texts, angeschnittene Zeichen ganz, und setzt den Cursor dahinter.
; Eingabe: 0 <= start <= stop <= Länge
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func fld_SelectWhole uses rbx rsi rdi, field:i, start:l, stop:l
  locals
    .hit TXTHIT
  endl
  mov    rbx,[field]
  mov    esi,[start]
  mov    edi,[stop]
  fastcall fld_Locate,rbx,esi,addr .hit
  test   eax,eax
  jz     .failed
  cmp    esi,edi
  mov    esi,[.hit.start]
  cmove  edi,esi
  je     .select
  fastcall fld_Locate,rbx,edi,addr .hit
  test   eax,eax
  jz     .failed
  cmp    edi,[.hit.start]
  cmovne edi,[.hit.stop]
.select:
  fastcall fld_Select,rbx,esi,edi
  mov    eax,1
.failed:
  ret
endp

; Bewegt den Cursor, mit extend = 1 bleibt das andere Ende der Auswahl stehen.
; Zerstört: flüchtige Register
func fld_Move, field:i, position:l, extend:l
  mov    rcx,[field]
  mov    edx,[position]
  cmp    [extend],0
  cmovne edx,[rcx+FIELD.anchor]
  fastcall fld_Select,rcx,edx,[position]
  ret
endp

; Holt den Cursor in den sichtbaren Bereich und stellt ihn dar. Scheitert das, ist es kein Fehler der
; Funktion, die den Text geändert hat.
; Eingabe: repaint = 1, wenn neu zu zeichnen ist, zerstört: flüchtige Register
func fld_Update uses rbx rsi, field:i, repaint:l
  mov    rbx,[field]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  fastcall edt_Update,rbx,[repaint]
  ret
.no_lines:
  mov    esi,[core_error_ui]
  fastcall fld_Reveal,rbx
  or     eax,[repaint]
  jz     .caret
  fastcall wgt_Invalidate,rbx
.caret:
  fastcall fld_PlaceCaret,rbx
  mov    [core_error_ui],esi
  ret
endp

; Verschiebt den Text so, dass der Cursor zu sehen ist und am Ende keine Lücke bleibt.
; Ausgabe: eax = 1, wenn er sich verschoben hat, zerstört: flüchtige Register
func fld_Reveal uses rbx rsi rdi r12 r13, field:i
  locals
    .hit TXTHIT
  endl
  mov    rbx,[field]
  mov    r12d,[rbx+FIELD.length]
  mov    r13d,[rbx+FIELD.caret]
  cmp    [rbx+CONTROL.shown],0
  je     .measure
  add    r12d,[rbx+FIELD.ime_length]
  add    r13d,[rbx+FIELD.ime_caret]
.measure:
  fastcall fld_Locate,rbx,r12d,addr .hit
  test   eax,eax
  jz     .done
  mov    r12d,[.hit.x]                           ; r12d = Breite des Texts
  fastcall fld_Locate,rbx,r13d,addr .hit
  test   eax,eax
  jz     .done
  fastcall fld_Px,rbx,FLD_INSET
  mov    r13d,eax
  fastcall fld_Right,rbx
  mov    edi,[rbx+WIDGET.rect.right]             ; edi = Platz für den Text
  sub    edi,[rbx+WIDGET.rect.left]
  sub    edi,eax
  sub    edi,r13d
  mov    esi,r12d
  sub    esi,edi
  cmp    esi,[rbx+FIELD.scroll]
  cmovg  esi,[rbx+FIELD.scroll]
  mov    eax,[.hit.x]
  sub    eax,edi
  cmp    esi,eax
  cmovl  esi,eax
  mov    eax,[.hit.x]                            ; zuletzt, damit es auch ohne jeden Platz gilt
  cmp    esi,eax
  cmovg  esi,eax
  xor    eax,eax
  test   esi,esi
  cmovs  esi,eax
  cmp    esi,[rbx+FIELD.scroll]
  setne  al
  mov    [rbx+FIELD.scroll],esi

  mov    ecx,[rbx+WIDGET.rect.left]
  add    ecx,r13d
  add    ecx,[.hit.x]
  sub    ecx,esi
  mov    [rbx+FIELD.caret_x],ecx
  mov    ecx,[rbx+WIDGET.rect.top]
  add    ecx,[.hit.top]
  mov    [rbx+FIELD.caret_top],ecx
  mov    ecx,[rbx+WIDGET.rect.top]
  add    ecx,[.hit.bottom]
  mov    [rbx+FIELD.caret_bottom],ecx
.done:
  ret
endp

; Setzt den Cursor von Windows an seine Stelle. Das Blinken übernimmt Windows, und Hilfen wie die
; Bildschirmlupe folgen ihm. Zerstört: flüchtige Register
func fld_PlaceCaret uses rbx rsi, field:i
  locals
    .width dd ?
    .part  RECT
  endl
  mov    rbx,[field]
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .done
  mov    esi,[rbx+FIELD.caret_bottom]
  sub    esi,[rbx+FIELD.caret_top]
  jle    .done
  cmp    [fld_caret],rbx
  jne    .create
  cmp    [fld_caret_height],esi
  je     .place
.create:
  fastcall fld_DropCaret,[fld_caret]
  mov    [.width],1
  invoke SystemParametersInfoW,SPI_GETCARETWIDTH,0,addr .width,0
  fastcall ctl_Px,rbx,[.width]
  mov    rcx,[rbx+WIDGET.view]
  invoke CreateCaret,[rcx+VIEW.window],0,eax,esi
  test   eax,eax
  jz     .done
  mov    [fld_caret],rbx
  mov    [fld_caret_height],esi
  inc    [mem_count]
  mov    rcx,[rbx+WIDGET.view]
  invoke ShowCaret,[rcx+VIEW.window]
.place:
  mov    r8d,[rbx+FIELD.caret_top]
  cmp    [rbx+WIDGET.area],0
  je     .set
  fastcall wgt_Clip,rbx,addr .part               ; den Cursor schneidet niemand ab: ganz oder gar nicht
  mov    r8d,[rbx+FIELD.caret_top]
  mov    ecx,FLD_AWAY
  cmp    r8d,[.part.top]
  cmovl  r8d,ecx
  mov    eax,[rbx+FIELD.caret_bottom]
  cmp    eax,[.part.bottom]
  cmovg  r8d,ecx
  mov    eax,[rbx+FIELD.caret_x]
  cmp    eax,[.part.left]
  cmovl  r8d,ecx
  cmp    eax,[.part.right]
  cmovge r8d,ecx
.set:
  invoke SetCaretPos,[rbx+FIELD.caret_x],r8d
.done:
  ret
endp

; Entfernt den Cursor, wenn er zu diesem Feld gehört, 0 ist erlaubt. Zerstört: flüchtige Register
func fld_DropCaret, field:i
  test   rcx,rcx
  jz     .done
  cmp    rcx,[fld_caret]
  jne    .done
  mov    [fld_caret],0
  dec    [mem_count]
  invoke DestroyCaret
.done:
  ret
endp

; --- Text ändern ---

; Übernimmt Text und macht daraus eine Zeile: Umbrüche und Tabulatoren werden Leerzeichen, andere
; Steuerzeichen fallen weg. Hinter dem Text muss noch ein Zeichen lesbar sein, zum Beispiel die Null.
; Ausgabe: eax = Anzahl der Zeichen in target, höchstens count, zerstört: flüchtige Register
func fld_Clean uses rsi rdi, target:i, source:i, count:l
  mov    rdi,[target]
  mov    rsi,[source]
  mov    ecx,[count]
.next:
  dec    ecx
  js     .done
  lodsw
  movzx  eax,ax
  cmp    eax,13
  jne    .no_pair
  cmp    word [rsi],10                           ; ein Umbruch aus zwei Zeichen
  je     .next
.no_pair:
  cmp    eax,85h
  je     .space
  cmp    eax,2028h
  je     .space
  cmp    eax,2029h
  je     .space
  lea    edx,[rax-7Fh]
  cmp    edx,9Fh-7Fh
  jbe    .next
  cmp    eax,' '
  jae    .store
  lea    edx,[rax-9]
  cmp    edx,13-9
  ja     .next
.space:
  mov    eax,' '
.store:
  stosw
  jmp    .next
.done:
  mov    rax,rdi
  sub    rax,[target]
  shr    eax,1
  ret
endp

; Setzt den Inhalt neu und vergisst den Verlauf, 0 zählt als leer. Bei einem Fehler bleibt der alte.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func fld_SetText uses rbx rsi rdi, field:i, text:s
  locals
    .text dq ?
  endl
  mov    rbx,[field]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  fastcall edt_SetText,rbx,[text]
  ret
.no_lines:
  xor    esi,esi
  cmp    [text],0
  je     .measured
  invoke lstrlenW,[text]
  mov    esi,eax
.measured:
  cmp    esi,FLD_MAX
  ja     .too_long
  lea    rcx,[rsi*2+2]
  fastcall mem_Alloc,rcx
  mov    [.text],rax
  test   rax,rax
  jz     .failed
  fastcall fld_Clean,rax,[text],esi
  mov    esi,eax
  cmp    [rbx+CONTROL.shown],0
  je     .swap
  fastcall fld_Unshow,rbx
  fastcall ime_Cancel,[rbx+WIDGET.view]
.swap:
  fastcall ctl_SwapText,rbx,addr rbx+CONTROL.text,addr .text
  mov    edi,eax
  fastcall mem_Free,[.text]
  test   edi,edi
  jz     .failed
  fastcall fld_StepsFree,addr rbx+FIELD.undo
  fastcall fld_StepsFree,addr rbx+FIELD.redo
  mov    [rbx+FIELD.length],esi
  fastcall fld_Select,rbx,0,0
  mov    eax,1
  ret
.too_long:
  fastcall core_Fail,AUI_ERROR_TEXT_TOO_LONG
.failed:
  xor    eax,eax
  ret
endp

; Der Benutzer oder TextFieldReplace ersetzt den Text von start bis stop. Scheitert das oder ist das Feld schreibgeschützt,
; bleibt alles, wie es war.
; Eingabe: text und count = neuer Text, kind = FLD_SINGLE, FLD_TYPE, FLD_BACK, FLD_DELETE oder FLD_PROGRAM
; Ausgabe: rax = 1, wenn sich etwas geändert hat, sonst 0, zerstört: flüchtige Register
func fld_Edit uses rbx rsi rdi r12 r13 r14, field:i, start:l, stop:l, text:i, count:l, kind:l
  locals
    .text dq ?
    .hit  TXTHIT
  endl
  mov    rbx,[field]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  fastcall edt_Edit,rbx,[start],[stop],[text],[count],[kind]
  ret
.no_lines:
  test   [rbx+FIELD.flags],FLD_READONLY
  jnz    .failed
  mov    r12d,[start]
  mov    r13d,[stop]
  mov    r14d,r12d
  sub    r14d,r13d
  mov    eax,r14d
  or     eax,[count]
  jz     .failed
  add    r14d,[count]
  add    r14d,[rbx+FIELD.length]                 ; r14d = neue Länge
  lea    rcx,[r14*2+2]
  fastcall mem_Alloc,rcx
  mov    [.text],rax
  test   rax,rax
  jz     .failed
  mov    rdi,rax
  mov    rsi,[rbx+CONTROL.text]
  mov    ecx,r12d
  rep    movsw
  mov    rsi,[text]
  mov    ecx,[count]
  rep    movsw
  mov    rsi,[rbx+CONTROL.text]
  lea    rsi,[rsi+r13*2]
  mov    ecx,[rbx+FIELD.length]
  sub    ecx,r13d
  rep    movsw

  xor    esi,esi                                 ; rsi = neuer Schritt im Verlauf oder 0
  mov    eax,[kind]
  test   eax,eax
  jz     .step
  cmp    eax,[rbx+FIELD.group]
  je     .swap
.step:
  fastcall mem_Alloc,sizeof.FLDSTEP
  mov    rsi,rax
  test   rax,rax
  jz     .undo
.swap:
  fastcall ctl_SwapText,rbx,addr rbx+CONTROL.text,addr .text
  test   eax,eax
  jz     .undo
  fastcall fld_StepsFree,addr rbx+FIELD.redo
  test   rsi,rsi
  jz     .stored
  xor    eax,eax
  xchg   rax,[.text]
  mov    [rsi+FLDSTEP.text],rax
  mov    eax,[rbx+FIELD.length]
  mov    [rsi+FLDSTEP.length],eax
  mov    eax,[rbx+FIELD.caret]
  mov    [rsi+FLDSTEP.caret],eax
  mov    eax,[rbx+FIELD.anchor]
  mov    [rsi+FLDSTEP.anchor],eax
  mov    rax,[rbx+FIELD.undo]
  mov    [rsi+FLDSTEP.next],rax
  mov    [rbx+FIELD.undo],rsi
  fastcall fld_StepsTrim,addr rbx+FIELD.undo
.stored:
  fastcall mem_Free,[.text]
  mov    [rbx+FIELD.length],r14d

  add    r12d,[count]                            ; Der neue Text kann mit dem dahinter zu einem
  fastcall fld_Locate,rbx,r12d,addr .hit         ; Zeichen verschmelzen
  test   eax,eax
  jz     .placed
  cmp    r12d,[.hit.start]
  cmovne r12d,[.hit.stop]
.placed:
  fastcall fld_Select,rbx,r12d,r12d
  mov    eax,[kind]
  mov    [rbx+FIELD.group],eax
  cmp    eax,FLD_PROGRAM
  je     .quiet
  fastcall fld_Changed,rbx
.quiet:
  mov    eax,1
  ret
.undo:
  fastcall mem_Free,[.text]
  fastcall mem_Free,rsi
.failed:
  xor    eax,eax
  ret
endp

; Der Benutzer hat den Text geändert. Bei einem Zahlenfeld zählt erst der neue Wert.
; Zerstört: flüchtige Register
func fld_Changed, field:i
  test   [rcx+FIELD.flags],FLD_NUMBER
  jnz    .number
  fastcall wgt_Post,rcx,AUI_EVENT_CHANGE
  ret
.number:
  fastcall num_Typed,rcx
  ret
endp

; Ersetzt die Auswahl durch bereinigten Text. Was nicht mehr hineinpasst, fällt weg.
; Eingabe: kind wie bei fld_Edit, zerstört: flüchtige Register
func fld_Insert uses rbx rsi rdi r12 r13 r14, field:i, text:i, count:l, kind:l
  mov    rbx,[field]
  mov    rax,[rbx+OBJECT.class]
  mov    r14d,[rax+CTLCLASS.caps]
  and    r14d,CTL_LINES                          ; r14d = 0 beim einzeiligen Feld
  mov    eax,[count]
  lea    rcx,[rax*2+2]
  fastcall mem_Alloc,rcx
  mov    rsi,rax                                 ; rsi, edi = bereinigter Text und seine Länge
  test   rax,rax
  jz     .done
  lea    r10,[fld_Clean]
  lea    r11,[edt_Clean]
  test   r14d,r14d
  cmovnz r10,r11
  fastcall r10,rsi,[text],[count]
  mov    edi,eax
  fastcall fld_Edges,rbx
  mov    r12d,eax
  mov    r13d,edx
  test   [rbx+FIELD.flags],FLD_NUMBER
  jnz    .number
  mov    ecx,FLD_MAX                             ; ecx = Platz
  mov    r8d,EDT_MAX
  test   r14d,r14d
  cmovnz ecx,r8d
  sub    ecx,[rbx+FIELD.length]
  add    ecx,edx
  sub    ecx,eax
  cmp    edi,ecx
  jle    .fits
  mov    edi,ecx
  test   ecx,ecx
  jz     .free
  movzx  eax,word [rsi+rcx*2-2]
  and    eax,0FC00h
  cmp    eax,0D800h                              ; ein halbes Zeichen am Ende
  jne    .fits
  dec    edi
.fits:
  test   edi,edi
  jz     .free
  cmp    [kind],FLD_TYPE                         ; jedes getippte Wort ist ein eigener Schritt, aber
  jne    .edit                                   ; Rückgängig soll die Wörter im Passwort nicht zeigen
  test   [rbx+FIELD.flags],FLD_PASSWORD
  jnz    .edit
  test   r12d,r12d
  jz     .edit
  mov    rax,[rbx+CONTROL.text]
  movzx  ecx,word [rax+r12*2-2]
  fastcall fld_IsGap,rcx
  test   eax,eax
  jz     .edit
  movzx  ecx,word [rsi]
  fastcall fld_IsGap,rcx
  test   eax,eax
  jnz    .edit
  mov    [rbx+FIELD.group],FLD_SINGLE
.edit:
  fastcall fld_Edit,rbx,r12d,r13d,rsi,edi,[kind]
.free:
  fastcall mem_Free,rsi
.done:
  ret
.number:
  fastcall num_Filter,rbx,rsi,edi,r12d,r13d
  mov    edi,eax
  test   eax,eax
  jz     .free
  jmp    .edit
endp

; Trennt das Zeichen beim Tippen zwei Wörter? Ausgabe: eax = 1 oder 0, zerstört: nichts weiter
func fld_IsGap, code:l
  xor    eax,eax
  cmp    ecx,' '
  je     .gap
  cmp    ecx,10
  je     .gap
  cmp    ecx,9
  jne    .done
.gap:
  inc    eax
.done:
  ret
endp

; Löscht die Auswahl oder, wenn es keine gibt, ein Zeichen oder Wort neben dem Cursor.
; Zerstört: flüchtige Register
func fld_Erase uses rbx rsi rdi, field:i, backwards:l, word:l, kind:l
  mov    rbx,[field]
  fastcall fld_Edges,rbx
  mov    esi,eax
  mov    edi,edx
  cmp    eax,edx
  je     .step
  mov    [kind],FLD_SINGLE
  jmp    .edit
.step:
  fastcall fld_Step,rbx,esi,[backwards],[word]
  cmp    eax,esi
  cmovb  esi,eax
  cmova  edi,eax
.edit:
  fastcall fld_Edit,rbx,esi,edi,0,0,[kind]
  ret
endp

; --- Verlauf ---

; Macht den letzten Schritt einer Liste rückgängig und legt ihn in die andere.
; Eingabe: list, other = Adressen von FIELD.undo und FIELD.redo oder umgekehrt
; Zerstört: flüchtige Register
func fld_Revert uses rbx rsi, field:i, list:i, other:i
  mov    rbx,[field]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  fastcall edt_Revert,rbx,[list],[other]
  ret
.no_lines:
  test   [rbx+FIELD.flags],FLD_READONLY
  jnz    .done
  mov    rax,[list]
  mov    rsi,[rax]
  test   rsi,rsi
  jz     .done
  fastcall ctl_SwapText,rbx,addr rbx+CONTROL.text,addr rsi+FLDSTEP.text
  test   eax,eax
  jz     .done
  mov    rcx,[list]
  mov    rax,[rsi+FLDSTEP.next]
  mov    [rcx],rax
  mov    rcx,[other]
  mov    rax,[rcx]
  mov    [rsi+FLDSTEP.next],rax
  mov    [rcx],rsi
  mov    eax,[rsi+FLDSTEP.length]
  xchg   eax,[rbx+FIELD.length]
  mov    [rsi+FLDSTEP.length],eax
  mov    edx,[rsi+FLDSTEP.anchor]
  mov    r8d,[rsi+FLDSTEP.caret]
  mov    eax,[rbx+FIELD.anchor]
  mov    [rsi+FLDSTEP.anchor],eax
  mov    eax,[rbx+FIELD.caret]
  mov    [rsi+FLDSTEP.caret],eax
  fastcall fld_Select,rbx,edx,r8d
  fastcall fld_Changed,rbx
.done:
  ret
endp

; Lässt höchstens FLD_STEPS Schritte übrig, list = Adresse der Liste. Zerstört: flüchtige Register
func fld_StepsTrim, list:i
  mov    edx,FLD_STEPS
.next:
  mov    rax,[rcx]
  test   rax,rax
  jz     .done
  dec    edx
  js     .cut
  lea    rcx,[rax+FLDSTEP.next]
  jmp    .next
.cut:
  fastcall fld_StepsFree,rcx
.done:
  ret
endp

; Gibt eine Liste ab dieser Stelle frei. Zerstört: flüchtige Register
func fld_StepsFree uses rbx rsi, list:i
  mov    rax,[list]
  xor    ebx,ebx
  xchg   rbx,[rax]
.next:
  test   rbx,rbx
  jz     .done
  mov    rsi,rbx
  mov    rbx,[rbx+FLDSTEP.next]
  fastcall mem_Free,[rsi+FLDSTEP.text]
  fastcall mem_Free,rsi
  jmp    .next
.done:
  ret
endp

; Von ctl_Free aufgerufen, Text und Layout gibt es dort. Zerstört: flüchtige Register
func fld_Free uses rbx, field:i
  mov    rbx,[field]
  fastcall fld_DropCaret,rbx
  fastcall fld_StepsFree,addr rbx+FIELD.undo
  fastcall fld_StepsFree,addr rbx+FIELD.redo
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .done
  fastcall edt_Free,rbx
.done:
  ret
endp

; --- Zwischenablage ---

; Kopiert die Auswahl, aber nicht aus einem Passwortfeld.
; Ausgabe: rax = 1, sonst 0, zerstört: flüchtige Register
func fld_CopySelection, field:i
  test   [rcx+FIELD.flags],FLD_PASSWORD
  jnz    .empty
  fastcall fld_Edges,[field]
  sub    edx,eax
  jz     .empty
  mov    r8d,edx
  mov    rcx,[field]
  mov    rdx,[rcx+OBJECT.class]
  test   [rdx+CTLCLASS.caps],CTL_LINES
  jnz    .lines
  mov    rdx,[rcx+CONTROL.text]
  lea    rdx,[rdx+rax*2]
  mov    rcx,[rcx+WIDGET.view]
  mov    rcx,[rcx+VIEW.window]
  fastcall clp_Write,rcx,rdx,r8d
  ret
.lines:
  fastcall edt_Copy,rcx,eax,r8d
  ret
.empty:
  xor    eax,eax
  ret
endp

; --- Tasten: func(field, ctrl, shift), Umschalt und Strg sind 0 oder 1 ---
; Alle zerstören die flüchtigen Register.

func fld_OnLeft, field:i, ctrl:l, shift:l
  fastcall fld_Arrow,[field],1,[ctrl],[shift]
  ret
endp

func fld_OnRight, field:i, ctrl:l, shift:l
  fastcall fld_Arrow,[field],0,[ctrl],[shift]
  ret
endp

; Ein Pfeil ohne Umschalt und Strg springt an das Ende einer Auswahl, statt sich weiter zu bewegen
func fld_Arrow uses rbx, field:i, backwards:l, ctrl:l, shift:l
  mov    rbx,[field]
  mov    eax,[ctrl]
  or     eax,[shift]
  jnz    .step
  fastcall fld_Edges,rbx
  cmp    eax,edx
  je     .step
  cmp    [backwards],0
  cmove  eax,edx
  jmp    .move
.step:
  fastcall fld_Step,rbx,[rbx+FIELD.caret],[backwards],[ctrl]
.move:
  fastcall fld_Move,rbx,eax,[shift]
  ret
endp

func fld_OnHome, field:i, ctrl:l, shift:l
  fastcall fld_Move,[field],0,[shift]
  ret
endp

func fld_OnEnd, field:i, ctrl:l, shift:l
  mov    rax,[field]
  fastcall fld_Move,rax,[rax+FIELD.length],[shift]
  ret
endp

func fld_OnBack, field:i, ctrl:l, shift:l
  fastcall fld_Erase,[field],1,[ctrl],FLD_BACK
  ret
endp

func fld_OnDelete, field:i, ctrl:l, shift:l
  mov    eax,[shift]
  cmp    eax,[ctrl]
  jg     .cut
  fastcall fld_Erase,[field],0,[ctrl],FLD_DELETE
  ret
.cut:
  fastcall fld_OnCut,[field],0,0
  ret
endp

func fld_OnInsert, field:i, ctrl:l, shift:l
  mov    eax,[ctrl]
  cmp    eax,[shift]
  je     .done
  jg     .copy
  fastcall fld_OnPaste,[field],0,0
  ret
.copy:
  fastcall fld_CopySelection,[field]
.done:
  ret
endp

func fld_OnSelectAll, field:i, ctrl:l, shift:l
  mov    rax,[field]
  mov    rdx,[rax+OBJECT.class]
  test   [rdx+CTLCLASS.caps],CTL_LINES
  jz     .select
  mov    [rax+EDITOR.hold],1                     ; es soll nicht ans Ende springen
.select:
  fastcall fld_Select,rax,0,[rax+FIELD.length]
  ret
endp

func fld_OnCopy, field:i, ctrl:l, shift:l
  fastcall fld_CopySelection,[field]
  ret
endp

func fld_OnCut uses rbx, field:i, ctrl:l, shift:l
  mov    rcx,[field]
  test   [rcx+FIELD.flags],FLD_READONLY
  jnz    .done
  mov    rbx,[rcx+OBJECT.handle]
  fastcall fld_CopySelection,rcx
  test   eax,eax
  jz     .done
  fastcall wgt_Get,rbx                           ; siehe clip.inc
  test   rax,rax
  jz     .done
  fastcall fld_Erase,rax,0,0,FLD_SINGLE
.done:
  ret
endp

func fld_OnPaste uses rbx rsi, field:i, ctrl:l, shift:l
  locals
    .count dd ?
  endl
  mov    rcx,[field]
  mov    rbx,[rcx+OBJECT.handle]
  mov    rcx,[rcx+WIDGET.view]
  fastcall clp_Read,[rcx+VIEW.window],addr .count
  mov    rsi,rax
  test   rax,rax
  jz     .done
  fastcall wgt_Get,rbx                           ; siehe clip.inc
  test   rax,rax
  jz     .free
  fastcall fld_Insert,rax,rsi,[.count],FLD_SINGLE
.free:
  fastcall mem_Free,rsi
.done:
  ret
endp

func fld_OnUndo, field:i, ctrl:l, shift:l
  cmp    [shift],0
  jne    .redo
  mov    rax,[field]
  fastcall fld_Revert,rax,addr rax+FIELD.undo,addr rax+FIELD.redo
  ret
.redo:
  fastcall fld_OnRedo,[field],0,0
  ret
endp

func fld_OnRedo, field:i, ctrl:l, shift:l
  mov    rax,[field]
  fastcall fld_Revert,rax,addr rax+FIELD.redo,addr rax+FIELD.undo
  ret
endp

; Ausgabe: eax = 1, wenn die Taste gerade unten ist, zerstört: flüchtige Register
func fld_IsDown, key:l
  invoke GetKeyState,[key]
  movzx  eax,ax
  shr    eax,15
  ret
endp

; Ausgabe: rax = 0, wenn das Feld die Taste nicht benutzt, zerstört: flüchtige Register
func fld_KeyDown uses rbx rsi rdi, field:i, key:i
  fastcall fld_IsDown,VK_MENU                    ; auch AltGr, das zählt sonst als Strg
  test   eax,eax
  jnz    .unused
  fastcall fld_IsDown,VK_CONTROL
  mov    esi,eax
  fastcall fld_IsDown,VK_SHIFT
  mov    edi,eax
  mov    rcx,[key]
  test   esi,esi
  jnz    .search
  lea    rax,[rcx-'A']
  cmp    rax,'Z'-'A'
  jbe    .unused                                 ; Buchstaben ohne Strg kommen als WM_CHAR
.search:
  lea    rdx,[fld_keys]
  mov    r8,[field]
  mov    r8,[r8+OBJECT.class]
  test   [r8+CTLCLASS.caps],CTL_LINES
  jz     .next
  lea    rdx,[fld_keys_lines]
.next:
  mov    rbx,[rdx+8]
  cmp    [rdx],rcx
  je     .found
  add    rdx,16
  cmp    qword [rdx],0
  jne    .next
.unused:
  xor    eax,eax
  ret
.found:
  fastcall fld_Finish,[field]
  fastcall rbx,[field],esi,edi
  mov    eax,1
  ret
endp

; Ein Zeichen wurde getippt. Zeichen außerhalb der ersten Ebene, zum Beispiel Emoji, kommen als zwei
; Nachrichten.
; Ausgabe: rax = 0, wenn das Feld es nicht benutzt, zerstört: flüchtige Register
func fld_Char uses rbx, field:i, code:l
  locals
    .text rw 2
  endl
  mov    rbx,[field]
  movzx  eax,word [code]
  cmp    eax,' '
  jb     .unused
  xor    ecx,ecx
  xchg   ecx,[rbx+FIELD.lead]
  mov    edx,eax
  and    edx,0FC00h
  cmp    edx,0D800h
  jne    .no_lead
  mov    [rbx+FIELD.lead],eax
  jmp    .used
.no_lead:
  mov    r8d,1
  mov    [.text],ax
  cmp    edx,0DC00h
  jne    .insert
  test   ecx,ecx
  jz     .used                                   ; zweite Hälfte ohne erste
  mov    [.text],cx
  mov    [.text+2],ax
  inc    r8d
.insert:
  mov    [code],r8d
  fastcall fld_Finish,rbx
  fastcall fld_Insert,rbx,addr .text,[code],FLD_TYPE
.used:
  mov    eax,1
  ret
.unused:
  xor    eax,eax
  ret
endp

; --- Maus ---

; Sucht das Zeichen unter der Maus.
; Eingabe: x, y in Pixeln der View, hit = TXTHIT
; Ausgabe: rax = 1, bei Fehler 0, zerstört: flüchtige Register
func fld_HitMouse uses rbx rsi, field:i, x:l, y:l, hit:i
  mov    rbx,[field]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  fastcall edt_Hit,rbx,[x],[y],[hit]
  ret
.no_lines:
  fastcall ctl_Layout,rbx
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall fld_Px,rbx,FLD_INSET
  mov    edx,[x]
  sub    edx,[rbx+WIDGET.rect.left]
  sub    edx,eax
  add    edx,[rbx+FIELD.scroll]
  fastcall txt_HitPoint,rsi,edx,0,[hit]
.failed:
  ret
endp

; Zählt schnelle Klicks an derselben Stelle.
; Ausgabe: eax = 1 bis 3, danach wieder 1, zerstört: flüchtige Register
func fld_CountClick uses rbx rsi rdi, field:i, x:l, y:l
  mov    rbx,[field]
  invoke GetMessageTime
  mov    esi,eax
  invoke GetDoubleClickTime
  mov    edi,1                                   ; edi = Klicks
  mov    ecx,esi
  sub    ecx,[rbx+FIELD.click_time]
  cmp    ecx,eax
  ja     .store
  invoke GetSystemMetrics,SM_CXDOUBLECLK
  mov    ecx,[x]
  sub    ecx,[rbx+FIELD.click_x]
  add    ecx,ecx
  add    ecx,eax                                 ; -Breite/2 <= Abstand <= Breite/2
  lea    edx,[rax*2]
  cmp    ecx,edx
  ja     .store
  invoke GetSystemMetrics,SM_CYDOUBLECLK
  mov    ecx,[y]
  sub    ecx,[rbx+FIELD.click_y]
  add    ecx,ecx
  add    ecx,eax
  lea    edx,[rax*2]
  cmp    ecx,edx
  ja     .store
  mov    eax,[rbx+FIELD.clicks]
  cmp    eax,3
  jae    .store
  lea    edi,[rax+1]
.store:
  mov    [rbx+FIELD.clicks],edi
  mov    [rbx+FIELD.click_time],esi
  mov    eax,[x]
  mov    [rbx+FIELD.click_x],eax
  mov    eax,[y]
  mov    [rbx+FIELD.click_y],eax
  mov    eax,edi
  ret
endp

; Ein Klick setzt den Cursor, ein doppelter wählt das Wort und ein dreifacher alles, im Editor den Absatz. Mit
; Umschalt wird die Auswahl erweitert. Zerstört: flüchtige Register
func fld_MouseDown uses rbx rsi rdi, field:i, x:l, y:l
  locals
    .hit TXTHIT
  endl
  mov    rbx,[field]
  fastcall fld_Finish,rbx
  mov    eax,[x]
  mov    [rbx+CONTROL.mouse],eax
  fastcall fld_CountClick,rbx,[x],[y]
  mov    esi,eax
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  mov    eax,[y]
  mov    [rbx+EDITOR.mouse_y],eax
  jmp    .hit_text
.no_lines:
  cmp    esi,3
  je     .all
.hit_text:
  fastcall fld_HitMouse,rbx,[x],[y],addr .hit
  test   eax,eax
  jz     .done
  cmp    esi,3
  je     .paragraph
  cmp    esi,2
  je     .word
  fastcall fld_IsDown,VK_SHIFT
  mov    r8d,eax
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jnz    .go
  fastcall fld_Move,rbx,[.hit.edge],r8d
.done:
  ret
.go:
  fastcall edt_Go,rbx,[.hit.edge],r8d
  ret
.word:
  fastcall fld_Class,rbx,[.hit.start]
  mov    edi,eax
  fastcall fld_Run,rbx,[.hit.start],1,edi
  mov    esi,eax
  fastcall fld_Run,rbx,[.hit.start],0,edi
  fastcall fld_Select,rbx,esi,eax
  ret
.paragraph:
  fastcall edt_LineStart,rbx,[.hit.start]
  mov    esi,eax
  fastcall edt_LineStop,rbx,[.hit.start]
  fastcall fld_Select,rbx,esi,eax
  ret
.all:
  fastcall fld_OnSelectAll,rbx,0,0
  ret
endp

; Ziehen nach einem einfachen Klick wählt aus. Eine laufende Eingabe der Eingabemethode wird vorher übernommen: Mit
; ihr zählen die Stellen unter der Maus anders als im Text. Zerstört: flüchtige Register
func fld_MouseMove uses rbx, field:i, x:l
  locals
    .hit TXTHIT
  endl
  mov    rbx,[field]
  cmp    [rbx+FIELD.clicks],1
  jne    .done
  mov    eax,[x]
  cmp    eax,[rbx+CONTROL.mouse]                 ; Windows meldet Bewegungen auch ohne Bewegung. Hat
  je     .done                                   ; der Klick den Text verschoben, stünde die Maus
  mov    [rbx+CONTROL.mouse],eax                 ; plötzlich über einem anderen Zeichen
  fastcall fld_Finish,rbx
  fastcall fld_HitMouse,rbx,[x],0,addr .hit
  test   eax,eax
  jz     .done
  fastcall fld_Move,rbx,[.hit.edge],1
.done:
  ret
endp

; --- Kontextmenü ---

; Öffnet das Menü. Was der Benutzer wählt, führt fld_Command aus. Ein Klick neben die Auswahl setzt vorher
; den Cursor dorthin.
; Eingabe: x, y in Pixeln der View, key = 1: das Menü kommt von der Tastatur und steht am Cursor
; Zerstört: flüchtige Register
func fld_Menu uses rbx rsi rdi r12, field:i, x:l, y:l, key:l
  locals
    .hit    TXTHIT
    .anchor RECT
  endl
  mov    rbx,[field]
  mov    rsi,[rbx+OBJECT.handle]
  fastcall win_FocusWidget,rbx                   ; dabei kann das Programm das Feld freigeben oder sperren
  fastcall wgt_Get,rsi
  test   rax,rax
  jz     .done
  mov    rbx,rax
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .done
  fastcall fld_Finish,rbx
  cmp    [key],0
  jne    .at_caret
  fastcall fld_HitMouse,rbx,[x],[y],addr .hit
  test   eax,eax
  jz     .show
  fastcall fld_Edges,rbx
  cmp    [.hit.start],eax
  jb     .place
  cmp    [.hit.stop],edx
  ja     .place
  cmp    eax,edx
  jne    .show
.place:
  fastcall fld_Select,rbx,[.hit.edge],[.hit.edge]
  jmp    .show
.at_caret:
  fastcall fld_Update,rbx,0                      ; im Editor kann der Cursor außerhalb stehen
  mov    eax,[rbx+FIELD.caret_x]
  mov    [x],eax
  mov    eax,[rbx+FIELD.caret_bottom]
  mov    [y],eax
.show:
  fastcall fld_MenuState,rbx
  mov    edi,eax
  invoke GetThreadUILanguage
  and    eax,3FFh                                ; ohne das Land
  lea    r9,[fld_menu_english]
  lea    rcx,[fld_menu_german]
  cmp    eax,LANG_GERMAN
  cmove  r9,rcx
  mov    r12,r9
  fastcall pop_Find,[rbx+WIDGET.view],POP_FIELD  ; das vorige, vielleicht mit anderer Sprache
  test   rax,rax
  jz     .create
  fastcall obj_Free,[rax+OBJECT.handle]
.create:
  fastcall mnu_Make,[rbx+WIDGET.view],POP_FIELD
  mov    [field],rax
  test   rax,rax
  jz     .done
  xor    esi,esi
.item:
  mov    rdx,[r12+rsi*8]
  cmp    rdx,-1
  je     .open
  fastcall mnu_Append,[field],rdx
  test   rax,rax
  jz     .failed
  cmp    qword [r12+rsi*8],0
  je     .next
  mov    rcx,[rbx+OBJECT.handle]
  mov    [rax+MNUITEM.target],rcx
  mov    [rax+MNUITEM.command],rsi
  bt     edi,esi
  jc     .next
  and    [rax+WIDGET.flags],not WGT_ENABLED
.next:
  inc    esi
  jmp    .item
.open:
  mov    eax,[x]
  mov    [.anchor.left],eax
  mov    eax,[y]
  mov    [.anchor.top],eax
  mov    rax,[rbx+WIDGET.view]
  invoke ClientToScreen,[rax+VIEW.window],addr .anchor
  mov    rax,qword [.anchor]
  mov    qword [.anchor.right],rax
  fastcall mnu_Open,[field],rbx,addr .anchor
.done:
  ret
.failed:
  mov    rax,[field]
  fastcall obj_Free,[rax+OBJECT.handle]
  ret
endp

; Führt aus, was der Benutzer im Menü gewählt hat, falls es inzwischen noch geht.
; Eingabe: command = Stelle in fld_menu_keys, zerstört: flüchtige Register
func fld_Command, field:i, command:i
  mov    rcx,[field]
  mov    eax,[rcx+WIDGET.flags]
  and    eax,WGT_FOCUSED+WGT_ENABLED
  cmp    eax,WGT_FOCUSED+WGT_ENABLED
  jne    .done
  fastcall fld_MenuState,rcx
  mov    ecx,dword [command]
  bt     eax,ecx
  jnc    .done
  lea    rdx,[fld_menu_keys]
  mov    r10,[rdx+rcx*8]
  fastcall r10,[field],0,0
.done:
  ret
endp

; Was geht gerade? Ausgabe: eax = ein Bit je Eintrag von fld_menu_keys, zerstört: flüchtige Register
func fld_MenuState uses rbx rsi, field:i
  mov    rbx,[field]
  xor    esi,esi
  fastcall fld_Edges,rbx
  mov    ecx,edx
  sub    ecx,eax                                 ; ecx = ausgewählte Zeichen
  cmp    ecx,[rbx+FIELD.length]
  je     .no_rest                                ; alles ist schon ausgewählt oder es gibt nichts
  or     esi,FLD_CAN_ALL
.no_rest:
  test   ecx,ecx
  jz     .no_selection
  or     esi,FLD_CAN_CUT+FLD_CAN_COPY+FLD_CAN_DELETE
.no_selection:
  cmp    [rbx+FIELD.undo],0
  je     .no_undo
  or     esi,FLD_CAN_UNDO
.no_undo:
  cmp    [rbx+FIELD.redo],0
  je     .no_redo
  or     esi,FLD_CAN_REDO
.no_redo:
  invoke IsClipboardFormatAvailable,CF_UNICODETEXT
  test   eax,eax
  jz     .no_paste
  or     esi,FLD_CAN_PASTE
.no_paste:
  test   [rbx+FIELD.flags],FLD_PASSWORD
  jz     .no_password
  and    esi,not (FLD_CAN_CUT+FLD_CAN_COPY)
.no_password:
  test   [rbx+FIELD.flags],FLD_READONLY
  jz     .done
  and    esi,FLD_CAN_COPY+FLD_CAN_ALL
.done:
  mov    eax,esi
  ret
endp

; --- Eingabemethode ---

; WM_IME_COMPOSITION: erst fertigen Text übernehmen, dann den laufenden anzeigen.
; Eingabe: what = GCS_..., 0 = Eingabe abgebrochen, zerstört: flüchtige Register
func fld_Compose uses rbx rsi, field:i, what:l
  locals
    .size dd ?
  endl
  mov    rbx,[field]
  test   [what],GCS_RESULTSTR
  jz     .no_result
  fastcall ime_Read,[rbx+WIDGET.view],GCS_RESULTSTR,addr .size
  mov    rsi,rax
  fastcall fld_Unshow,rbx
  test   rsi,rsi
  jz     .no_result
  mov    r8d,[.size]
  shr    r8d,1
  fastcall fld_Insert,rbx,rsi,r8d,FLD_TYPE
  fastcall mem_Free,rsi
.no_result:
  test   [what],GCS_COMPSTR+GCS_COMPATTR+GCS_CURSORPOS
  jnz    .running
  cmp    [what],0
  jne    .done
.nothing:
  fastcall fld_Unshow,rbx
.done:
  ret
.running:
  fastcall ime_Read,[rbx+WIDGET.view],GCS_COMPSTR,addr .size
  mov    rsi,rax
  test   rax,rax
  jz     .nothing
  mov    r8d,[.size]
  shr    r8d,1
  fastcall fld_Show,rbx,rsi,r8d
  fastcall mem_Free,rsi
  ret
endp

; Zeigt die laufende Eingabe im Text an, eine Auswahl wird vorher gelöscht.
; Zerstört: flüchtige Register
func fld_Show uses rbx rsi rdi r12, field:i, text:i, count:l
  locals
    .text dq ?
    .size dd ?
  endl
  mov    rbx,[field]
  fastcall fld_Edges,rbx
  cmp    eax,edx
  je     .no_selection
  fastcall fld_Erase,rbx,0,0,FLD_SINGLE
  test   eax,eax
  jz     .done
.no_selection:
  mov    r12d,[count]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jnz    .lines
  mov    eax,[rbx+FIELD.length]
  add    eax,r12d
  lea    rcx,[rax*2+2]
  fastcall mem_Alloc,rcx
  mov    [.text],rax
  test   rax,rax
  jz     .done
  mov    rdi,rax
  mov    rsi,[rbx+CONTROL.text]
  mov    ecx,[rbx+FIELD.caret]
  rep    movsw
  mov    rdx,rsi
  mov    rsi,[text]
  mov    ecx,r12d
  rep    movsw
  mov    rsi,rdx
  mov    ecx,[rbx+FIELD.length]
  sub    ecx,[rbx+FIELD.caret]
  rep    movsw
  fastcall ctl_SwapText,rbx,addr rbx+CONTROL.shown,addr .text
  mov    edi,eax
  fastcall mem_Free,[.text]
  test   edi,edi
  jz     .done
.shown:
  mov    [rbx+FIELD.ime_length],r12d
  mov    [rbx+FIELD.ime_start],0
  mov    [rbx+FIELD.ime_stop],0
  fastcall ime_Cursor,[rbx+WIDGET.view]
  cmp    eax,r12d
  cmova  eax,r12d
  mov    [rbx+FIELD.ime_caret],eax
  fastcall ime_Read,[rbx+WIDGET.view],GCS_COMPATTR,addr .size
  test   rax,rax
  jz     .update
  xor    ecx,ecx                                 ; ein Byte je Zeichen
.attribute:
  cmp    ecx,r12d
  jae    .attributes
  cmp    ecx,[.size]
  jae    .attributes
  movzx  edx,byte [rax+rcx]
  inc    ecx
  cmp    edx,ATTR_TARGET_CONVERTED
  je     .target
  cmp    edx,ATTR_TARGET_NOTCONVERTED
  jne    .attribute
.target:
  cmp    [rbx+FIELD.ime_stop],0
  jne    .extend
  lea    edx,[rcx-1]
  mov    [rbx+FIELD.ime_start],edx
.extend:
  mov    [rbx+FIELD.ime_stop],ecx
  jmp    .attribute
.attributes:
  fastcall mem_Free,rax
.update:
  fastcall fld_Update,rbx,1
  fastcall fld_PlaceIme,rbx
.done:
  ret
.lines:                                          ; der Editor merkt sich nur die Eingabe selbst
  lea    ecx,[r12*2+2]
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .done
  mov    rdi,rax
  mov    rdx,rax
  mov    rsi,[text]
  mov    ecx,r12d
  rep    movsw
  xchg   rdx,[rbx+CONTROL.shown]
  fastcall mem_Free,rdx
  fastcall edt_PartAt,rbx,[rbx+FIELD.caret]
  fastcall edt_Drop,rbx,rax
  mov    [rbx+EDITOR.tail],0
  jmp    .shown
endp

; Zeigt wieder den Text ohne die laufende Eingabe. Zerstört: flüchtige Register
func fld_Unshow uses rbx, field:i
  mov    rbx,[field]
  fastcall fld_TakeShown,rbx
  test   rax,rax
  jz     .done
  fastcall mem_Free,rax
  fastcall fld_Update,rbx,1
.done:
  ret
endp

; Übernimmt die laufende Eingabe so, wie sie ist, zum Beispiel vor einem Klick oder Fokuswechsel. Der Fehlercode bleibt.
; Zerstört: flüchtige Register
func fld_Finish uses rbx rsi rdi r12 r13, field:i
  mov    rbx,[field]
  fastcall fld_TakeShown,rbx                     ; vor ime_Cancel, das schickt Nachrichten
  mov    rsi,rax
  test   rax,rax
  jz     .done
  mov    eax,[rbx+FIELD.caret]
  mov    rcx,[rbx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_LINES
  jz     .take
  xor    eax,eax
.take:
  lea    rdi,[rsi+rax*2]
  mov    r12d,[rbx+FIELD.ime_length]
  mov    r13d,[core_error_ui]
  fastcall ime_Cancel,[rbx+WIDGET.view]
  fastcall fld_Insert,rbx,rdi,r12d,FLD_TYPE
  fastcall mem_Free,rsi
  fastcall wgt_Invalidate,rbx
  mov    [core_error_ui],r13d
.done:
  ret
endp

; Ausgabe: rax = CONTROL.shown, gehört danach dem Aufrufer, oder 0, zerstört: flüchtige Register
func fld_TakeShown uses rbx rsi, field:i
  mov    rbx,[field]
  xor    esi,esi
  xchg   rsi,[rbx+CONTROL.shown]
  test   rsi,rsi
  jz     .done
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jnz    .lines
  fastcall txt_LayoutFree,[rbx+CONTROL.layout]
  mov    [rbx+CONTROL.layout],0
  jmp    .done
.lines:
  fastcall edt_PartAt,rbx,[rbx+FIELD.caret]
  fastcall edt_Drop,rbx,rax
.done:
  mov    rax,rsi
  ret
endp

; Zerstört: flüchtige Register
func fld_PlaceIme, field:i
  mov    rax,[field]
  mov    rcx,[rax+WIDGET.view]
  fastcall ime_Place,rcx,[rax+FIELD.caret_x],[rax+FIELD.caret_top],[rax+FIELD.caret_bottom]
  ret
endp

; --- Nachrichten und Zeichnen ---

; WGTCLASS.event
func fld_Event uses rbx, field:i, event:l, a:i, b:i
  mov    rbx,[field]
  mov    eax,[event]
  cmp    eax,WGT_ON_STATE
  je     .state
  cmp    eax,WGT_ON_LAYOUT
  je     .layout
  cmp    eax,WGT_ON_MOVED
  je     .moved
  cmp    eax,WGT_ON_KEYDOWN
  je     .key
  cmp    eax,WGT_ON_CHAR
  je     .char
  cmp    eax,WGT_ON_DOWN
  je     .down
  cmp    eax,WGT_ON_MOVE
  je     .move
  cmp    eax,WGT_ON_IME
  je     .ime
  cmp    eax,WGT_ON_IMEEDGE
  je     .ime_edge
  cmp    eax,WGT_ON_MENU
  je     .menu
  cmp    eax,WGT_ON_MENUKEY
  je     .menu_key
  cmp    eax,WGT_ON_COMMAND
  je     .command
.unused:
  xor    eax,eax
  ret

.state:
  test   dword [a],WGT_FOCUSED
  jz     .unused
  mov    [rbx+FIELD.lead],0
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .blur
  fastcall fld_EnableIme,rbx
  fastcall fld_IsDown,VK_TAB
  mov    rcx,[rbx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_LINES
  jnz    .lines
  test   eax,eax
  jz     .no_tab
  fastcall fld_OnSelectAll,rbx,0,0               ; so ist es unter Windows üblich
.no_tab:
  fastcall fld_Update,rbx,0
  jmp    .unused
.lines:                                          ; Bei einem Klick darf der Editor nicht vorher zum Cursor
  test   eax,eax                                 ; scrollen, sonst trifft der Klick etwas anderes
  jnz    .no_tab
  fastcall edt_Settle,rbx
  jmp    .unused
.blur:
  fastcall fld_Finish,rbx
  mov    [rbx+FIELD.group],FLD_SINGLE
  fastcall fld_DropCaret,rbx
  fastcall ime_Enable,[rbx+WIDGET.view],0
  jmp    .unused

.layout:
  fastcall ctl_Common,rbx,eax,0
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .unused                                 ; dann reicht es beim Zeichnen
  fastcall fld_Update,rbx,0
  jmp    .unused

.key:
  fastcall fld_KeyDown,rbx,[a]
  ret
.char:
  fastcall fld_Char,rbx,dword [a]
  ret
.down:
  fastcall fld_MouseDown,rbx,dword [a],dword [b]
  jmp    .used
.move:
  fastcall fld_MouseMove,rbx,dword [a]
  jmp    .used
.moved:                                          ; der Text bleibt gesetzt, nur der Cursor muss mit
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .unused
  fastcall fld_Update,rbx,0
  jmp    .unused
.menu:
  fastcall fld_Menu,rbx,dword [a],dword [b],0
  jmp    .used
.menu_key:
  fastcall fld_Menu,rbx,0,0,1
  jmp    .used
.command:
  fastcall fld_Command,rbx,[a]
  jmp    .used
.ime:
  test   [rbx+WIDGET.flags],WGT_FOCUSED          ; verspätet, die Eingabe ist schon übernommen
  jz     .used
  test   [rbx+FIELD.flags],FLD_NO_IME            ; hier ist sie abgeschaltet
  jnz    .used
  fastcall fld_Compose,rbx,dword [a]
  jmp    .used
.ime_edge:
  test   [rbx+FIELD.flags],FLD_NO_IME
  jnz    .used
  cmp    [a],0
  jne    .ime_start
  fastcall fld_Unshow,rbx
  jmp    .used
.ime_start:
  fastcall fld_PlaceIme,rbx
.used:
  mov    eax,1
  ret
endp

; Zeichnet Fläche und Rahmen von Textfeld und Editor, wenn sie zu sehen sind. Zerstört: flüchtige Register
func fld_DrawFrame, field:i, canvas:i
  mov    r8d,[rcx+FIELD.flags]
  test   r8d,FLD_BARE
  jnz    .done
  and    r8d,FLD_READONLY                        ; Fläche wie gesperrt, der Text bleibt gut lesbar
  fastcall ctl_DrawField,rcx,rdx,r8d
.done:
  ret
endp

; WGTCLASS.draw
func fld_Draw uses rbx rsi rdi r12 r13, field:i, canvas:i
  mov    rbx,[field]
  fastcall fld_Reveal,rbx                        ; Lage oder DPI können sich geändert haben
  fastcall fld_DrawFrame,rbx,[canvas]

  fastcall fld_Px,rbx,2                          ; den Clip stellt win_Paint wieder her
  mov    edi,eax
  fastcall fld_Px,rbx,FLD_CLIP
  mov    esi,eax
  mov    rax,[rbx+OBJECT.class]
  mov    edx,[rax+CTLCLASS.right]
  sub    edx,FLD_INSET-FLD_CLIP
  fastcall fld_Px,rbx,edx
  mov    edx,[rbx+WIDGET.rect.left]
  add    edx,esi
  mov    r9d,[rbx+WIDGET.rect.right]
  sub    r9d,eax
  sub    r9d,edx
  mov    r8d,[rbx+WIDGET.rect.top]
  add    r8d,edi
  mov    eax,[rbx+WIDGET.rect.bottom]
  sub    eax,edi
  sub    eax,r8d
  fastcall gfx_ClipIntersect,[canvas],edx,r8d,r9d,eax

  fastcall ctl_Layout,rbx
  mov    rsi,rax
  test   rax,rax
  jz     .done
  fastcall fld_Px,rbx,FLD_INSET
  mov    edi,eax
  add    edi,[rbx+WIDGET.rect.left]
  sub    edi,[rbx+FIELD.scroll]                  ; edi = linke Kante des Texts
  mov    r12,rsi                                 ; r12, r13d = Layout und Oberkante
  mov    r13d,[rbx+WIDGET.rect.top]
  fastcall ctl_Color,rbx,addr ctl_colors_text
  fastcall txt_Draw,[canvas],r12,edi,r13d,eax

  cmp    [rbx+CONTROL.shown],0
  jne    .composition
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .done
  fastcall fld_Edges,rbx
  sub    edx,eax
  jz     .done
  mov    r10d,eax
  mov    r11d,edx
  fastcall fld_DrawRange,rbx,[canvas],r12,edi,r13d,r10d,r11d,0
.done:
  ret
.composition:                                    ; unterstrichen, der gerade umgewandelte Teil dicker
  fastcall fld_DrawRange,rbx,[canvas],r12,edi,r13d,[rbx+FIELD.caret],[rbx+FIELD.ime_length],1
  mov    esi,[rbx+FIELD.ime_stop]
  sub    esi,[rbx+FIELD.ime_start]
  jz     .done
  mov    r10d,[rbx+FIELD.caret]
  add    r10d,[rbx+FIELD.ime_start]
  fastcall fld_DrawRange,rbx,[canvas],r12,edi,r13d,r10d,esi,2
  ret
endp

; Hebt ein Stück des angezeigten Texts hervor.
; Eingabe: layout = TXTLAYOUT, x, y = seine linke obere Ecke, start = Stelle darin, line = 0 als Auswahl, sonst
; Dicke der Unterstreichung, logisch
; Zerstört: flüchtige Register
func fld_DrawRange uses rbx rsi rdi r12 r13, field:i, canvas:i, layout:i, x:l, y:l, start:l, count:l, line:l
  locals
    .paint  GFXPAINT
    .clip   rd 4
    .block  dq ?
    .number dd ?
  endl
  mov    rbx,[field]
  fastcall txt_RangeRects,[layout],[start],[count],addr .number
  mov    [.block],rax
  mov    rsi,rax
  test   rax,rax
  jz     .done
  mov    [.paint.type],GFX_SOLID
.next:
  dec    [.number]
  js     .free
  mov    edi,[rsi+RECT.left]                     ; edi, r12d = links und Breite
  mov    r12d,[rsi+RECT.right]
  sub    r12d,edi
  add    edi,[x]
  mov    r13d,[rsi+RECT.bottom]
  cmp    [line],0
  jne    .line
  mov    rax,[canvas]
  movups xmm0,dqword [rax+GFXCANVAS.clip_left]
  movups dqword [.clip],xmm0
  mov    r8d,[rsi+RECT.top]
  sub    r13d,r8d                                ; r13d = Höhe
  add    r8d,[y]
  fastcall gfx_ClipIntersect,[canvas],edi,r8d,r12d,r13d
  mov    eax,[ctl_colors_accent]
  mov    [.paint.color1],eax
  mov    r8d,[rsi+RECT.top]
  add    r8d,[y]
  fastcall gfx_Shape,[canvas],edi,r8d,r12d,r13d,0,GFX_FILL,addr .paint
  fastcall txt_Draw,[canvas],[layout],[x],[y],[ctl_colors_on_accent]
  mov    rax,[canvas]
  movups xmm0,dqword [.clip]
  movups dqword [rax+GFXCANVAS.clip_left],xmm0
  jmp    .drawn
.line:
  mov    eax,[ctl_colors_text]
  mov    [.paint.color1],eax
  fastcall ctl_Px,rbx,[line]
  mov    r8d,[y]
  add    r8d,r13d
  sub    r8d,eax
  fastcall gfx_Shape,[canvas],edi,r8d,r12d,eax,0,GFX_FILL,addr .paint
.drawn:
  add    rsi,sizeof.RECT
  jmp    .next
.free:
  fastcall mem_Free,[.block]
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

fld_class CTLCLASS <<wgt_Destroy>,fld_Draw,fld_Event,ctl_Free,IDC_IBEAM>,CTL_FONT+CTL_TEXT+CTL_FIELD+CTL_STATE,\
                   WGT_FOCUSABLE,FLD_INSET,FLD_INSET,sizeof.FIELD,UIA_EditControlTypeId,ACC_VALUE+ACC_TEXT
fld_keys_lines dq VK_UP,edt_OnUp                 ; Der Editor sucht erst hier und dann in fld_keys
          dq VK_DOWN,edt_OnDown
          dq VK_PRIOR,edt_OnPrior
          dq VK_NEXT,edt_OnNext
          dq VK_HOME,edt_OnHome
          dq VK_END,edt_OnEnd
          dq VK_RETURN,edt_OnReturn
fld_keys  dq VK_LEFT,fld_OnLeft                  ; Buchstaben nur mit Strg
          dq VK_RIGHT,fld_OnRight
          dq VK_HOME,fld_OnHome
          dq VK_END,fld_OnEnd
          dq VK_BACK,fld_OnBack
          dq VK_DELETE,fld_OnDelete
          dq VK_INSERT,fld_OnInsert
          dq 'A',fld_OnSelectAll
          dq 'C',fld_OnCopy
          dq 'X',fld_OnCut
          dq 'V',fld_OnPaste
          dq 'Z',fld_OnUndo
          dq 'Y',fld_OnRedo
          dq 0

; Kontextmenü: Texte, 0 = Trennlinie, -1 = Ende. Dieselbe Reihenfolge wie fld_menu_keys
fld_menu_german  dq fld_de_undo,fld_de_redo,0,fld_de_cut,fld_de_copy,fld_de_paste,fld_de_delete,0,fld_de_all,-1
fld_menu_english dq fld_en_undo,fld_en_redo,0,fld_en_cut,fld_en_copy,fld_en_paste,fld_en_delete,0,fld_en_all,-1
fld_menu_keys    dq fld_OnUndo,fld_OnRedo,0,fld_OnCut,fld_OnCopy,fld_OnPaste,fld_OnDelete,0,fld_OnSelectAll
fld_caret        dq 0                            ; FIELD, dem der Cursor von Windows gehört
fld_caret_height dd 0
fld_de_undo   du 'Rückgängig',9,'Strg+Z',0
fld_de_redo   du 'Wiederholen',9,'Strg+Y',0
fld_de_cut    du 'Ausschneiden',9,'Strg+X',0
fld_de_copy   du 'Kopieren',9,'Strg+C',0
fld_de_paste  du 'Einfügen',9,'Strg+V',0
fld_de_delete du 'Löschen',9,'Entf',0
fld_de_all    du 'Alles markieren',9,'Strg+A',0
fld_en_undo   du 'Undo',9,'Ctrl+Z',0
fld_en_redo   du 'Redo',9,'Ctrl+Y',0
fld_en_cut    du 'Cut',9,'Ctrl+X',0
fld_en_copy   du 'Copy',9,'Ctrl+C',0
fld_en_paste  du 'Paste',9,'Ctrl+V',0
fld_en_delete du 'Delete',9,'Del',0
fld_en_all    du 'Select all',9,'Ctrl+A',0
}
