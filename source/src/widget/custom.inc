; widget/custom.inc - eigene Controls, die das Programm in PureBasic zeichnet und bedient
;
; Ein CUSTOM ist ein CONTROL wie jedes andere, nur zeichnet es eine Prozedur des Programms. Was es kann, folgt aus
; seiner Rolle: Zu jeder gehört eine CTLCLASS. Tastatur, Klick, Wert und Screenreader funktionieren dann wie beim
; eingebauten Control, ohne dass die Prozedur etwas dafür tut.
;
; Fremder Code darf alles, auch das Control, die View oder das Fenster freigeben und einen Dialog zeigen. Er läuft
; deshalb nur an Stellen, an denen niemand mehr einen Zeiger braucht oder ihn danach neu prüft:
;   - Zeichnen: vor BeginPaint, siehe cst_Record
;   - Eingaben: als Letztes in der Fensterprozedur; danach zählt nur, ob es das Control noch gibt
;   - Abbruch eines Mausvorgangs: über eine Nachricht, denn er entsteht mitten in anderen Funktionen
;   - Freigabe: wenn die äußerste Freigabe fertig ist, siehe obj_Leave

; Rollen für CustomCreate, der Build macht daraus zum Beispiel AUI::#Role_Button
AUI_ROLE_GENERAL  = 0                            ; nimmt Fokus und Eingaben an, bedient wird es nur von der Prozedur
AUI_ROLE_BUTTON   = 1                            ; Maus, Leertaste und Eingabetaste melden #Event_Click
AUI_ROLE_SWITCH   = 2                            ; Maus und Leertaste wechseln den Wert zwischen 0 und 1
AUI_ROLE_SLIDER   = 3                            ; Wert mit Bereich, Tasten und Mausrad wirken wie beim Slider
AUI_ROLE_PROGRESS = 4                            ; Wert mit Bereich, nur Anzeige ohne Fokus und Maus
AUI_ROLE_IMAGE    = 5                            ; nur Anzeige ohne Fokus und Maus
AUI_ROLE_TEXT     = 6                            ; nur Anzeige ohne Fokus und Maus, für Screenreader Text statt Bild
AUI_ROLE_LIST     = 7                            ; Liste mit Zeilen, der Wert ist die gewählte Zeile, -1 = keine

; Nachrichten an die Prozedur eines eigenen Controls
AUI_CUSTOM_PAINT        = 1                      ; zeichnen, X und Y sind Breite und Höhe
AUI_CUSTOM_MOUSE_DOWN   = 2                      ; linke Maustaste gedrückt
AUI_CUSTOM_MOUSE_MOVE   = 3                      ; Maus bewegt, Value = 1, solange die Taste unten ist, sonst 0
AUI_CUSTOM_MOUSE_UP     = 4                      ; losgelassen, Value = 1, wenn die Maus noch über dem Control steht
AUI_CUSTOM_MOUSE_CANCEL = 5                      ; kommt statt #Custom_MouseUp, wenn etwas dazwischenkam
AUI_CUSTOM_MOUSE_WHEEL  = 6                      ; Value = Drehung, 120 je Raste, positiv nach oben
AUI_CUSTOM_KEY_DOWN     = 7                      ; Value = Taste, zum Beispiel #VK_LEFT
AUI_CUSTOM_KEY_UP       = 8                      ; ebenso, auch wenn die Taste schon woanders gedrückt wurde
AUI_CUSTOM_CHAR         = 9                      ; Value = getipptes Zeichen
AUI_CUSTOM_FREE         = 10                     ; das Control ist freigegeben, jetzt darf auch *Info weg
AUI_CUSTOM_RIGHT_DOWN   = 11                     ; rechte Maustaste gedrückt; nur bei 1 folgt #Custom_RightUp
AUI_CUSTOM_RIGHT_UP     = 12                     ; losgelassen, Value wie bei #Custom_MouseUp; bei 0 folgt #Custom_Menu
AUI_CUSTOM_MENU         = 13                     ; Kontextmenü gewünscht: Value = 0 mit der Maus, 1 mit der Tastatur
AUI_CUSTOM_ROW          = 14                     ; nur #Role_List: Was steht in Zeile Value? Die Antwort gibt CustomRow()
AUI_CUSTOM_ROW_SHOW     = 15                     ; nur #Role_List: Zeile Value soll in den sichtbaren Teil rollen
AUI_CUSTOM_DOUBLE_CLICK = 16                     ; Doppelklick mit links, kommt nach dem zweiten #Custom_MouseDown

; Zustand von CustomState
AUI_STATE_HOVER    = 1                           ; die Maus steht darüber
AUI_STATE_PRESSED  = 2                           ; gedrückt, mit der Maus oder der Leertaste
AUI_STATE_FOCUSED  = 4                           ; hat den Tastaturfokus
AUI_STATE_DISABLED = 8                           ; gesperrt

; Mauszeiger für CustomSetCursor
AUI_CURSOR_ARROW     = 0                         ; Pfeil, so ist es am Anfang
AUI_CURSOR_HAND      = 1                         ; Hand wie über einem Link
AUI_CURSOR_TEXT      = 2                         ; Strich wie in einem Textfeld
AUI_CURSOR_CROSS     = 3                         ; Fadenkreuz
AUI_CURSOR_SIZE_X    = 4                         ; Doppelpfeil waagerecht
AUI_CURSOR_SIZE_Y    = 5                         ; Doppelpfeil senkrecht
AUI_CURSOR_MOVE      = 6                         ; Pfeile in alle vier Richtungen
AUI_CURSOR_FORBIDDEN = 7                         ; hier geht es nicht
AUI_CURSOR_WAIT      = 8                         ; bitte warten
AUI_CURSOR_HELP      = 9                         ; Pfeil mit Fragezeichen

CST_CANCEL = 1                                   ; WIN_MSG_COMMAND: Mausvorgang abgebrochen
CST_CAPS   = CTL_STATE+CTL_TEXT+CTL_CUSTOM        ; was alle Rollen können

extrn '__imp_VirtualQuery' as VirtualQuery:qword

struct CUSTOM
  control  CONTROL
  callback dq ?                                  ; Prozedur des Programms, 0, solange CustomCreate läuft
  info     dq ?                                  ; gehört dem Programm
  self     dq ?                                  ; Handle, auch noch nach der Freigabe
  items    dq ?                                  ; DRWITEM: was zu sehen ist
  stale    dd ?                                  ; 1 = es muss neu zeichnen, setzt wgt_Invalidate
  retry    dd ?                                  ; 1 = der Speicher hat nicht gereicht, beim nächsten Malen erneut
  epoch    dd ?                                  ; thm_epoch der letzten Aufzeichnung
  stamp    dd ?                                  ; cst_pass der letzten Aufzeichnung
  drawing  dd ?                                  ; 1 = seine Prozedur zeichnet gerade
  held     dd ?                                  ; letzte gemeldete Bewegung: Value, x und y
  seen_x   dd ?
  seen_y   dd ?
  cursor   dd ?                                  ; IDC_... oder 0 für den Pfeil
  kept     dd ?                                  ; 1 = Bereich und Name gehören dem Modul AUIChart
  own      dq ?                                  ; HCURSOR des Programms, geht vor cursor, 0 = keiner
  row_text dq ?                                  ; Text der letzten Antwort auf AUI_CUSTOM_ROW oder 0, siehe cst_Ask
  rows     dd ?                                  ; Zahl der Zeilen, nur bei CTL_ROWS
           dd ?
  clicks   CLICKS
ends

; Eine Antwort von CustomRow, sie liegt auf dem Stack von cst_Ask
struct CSTROW
  text   dq ?                                    ; eigene Kopie, 0 = noch keine Antwort
  x      dd ?                                    ; FLOAT, logisch ab der Ecke des Controls
  y      dd ?
  width  dd ?
  height dd ?
ends

; --- Öffentlich ---

; Eigenes Control. Alles, was mit ihm geschieht, erfährt eine Prozedur des Programms:
; Procedure.l MeinControl(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
; Event ist eine der Konstanten AUI::#Custom_..., X und Y zählen in denselben Einheiten wie alle Maße, ab der linken
; oberen Ecke des Controls. Liefert die Prozedur bei einer Eingabe 1, ist diese erledigt; bei 0 macht das Control
; damit, was zu seiner Rolle gehört, und Mausrad und Tasten bewegen sonst den Scrollbereich. Gezeichnet wird nur bei
; #Custom_Paint, aufgerufen wird es von selbst, sobald sich Größe, Zustand, Wert, Text oder Design ändern.
; Die Prozedur darf alles aufrufen, auch ObjectFree() für ihr eigenes Control, nur nicht Shutdown().
; Eingabe: text = Name für Screenreader, zeichnen muss ihn das Control selbst; role = AUI::#Role_..., andere Werte
; zählen wie #Role_General. Der Wert geht mit #Role_Slider und #Role_Progress von 0 bis 100, das
; ändert ControlSetRange(); callback = @MeinControl(); info = beliebiger Wert oder Zeiger, bei #Custom_Free wird er
; nicht mehr gebraucht. Scheitert CustomCreate, kommt kein #Custom_Free
; Ausgabe: Handle, bei Fehler 0
api CustomCreate:i uses rbx, view:i, x:l, y:l, width:l, height:l, text:s, role:l, callback:i, info:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall cst_IsCode,[callback]
  test   eax,eax
  jz     .no_code
  mov    eax,[role]
  xor    ecx,ecx
  cmp    eax,AUI_ROLE_LIST
  cmova  eax,ecx
  imul   eax,sizeof.CTLCLASS
  lea    rbx,[cst_classes]
  add    rbx,rax
  fastcall ctl_Create,rbx,[view],[x],[y],[width],[height],[text],TXT_CENTER+TXT_MIDDLE+TXT_ELLIPSIS
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall ctl_Get,rbx,0
  mov    rcx,[callback]
  mov    [rax+CUSTOM.callback],rcx
  mov    rcx,[info]
  mov    [rax+CUSTOM.info],rcx
  mov    [rax+CUSTOM.self],rbx
  mov    [rax+CUSTOM.stale],1
  mov    [rax+CUSTOM.held],-1
  inc    [cst_count]
  mov    rcx,[rax+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_ROWS
  jz     .no_rows
  mov    [rax+CONTROL.minimum],-1
  mov    [rax+CONTROL.maximum],-1
  mov    [rax+CONTROL.value],-1
.no_rows:
  test   [rcx+CTLCLASS.patterns],ACC_RANGE
  jz     .ready
  mov    [rax+CONTROL.maximum],100
.ready:
  mov    rax,rbx
  ret
.no_code:
  fastcall core_Fail,AUI_ERROR_INVALID_CALLBACK
.failed:
  ret
endp

; Der Wert, den CustomCreate als info bekam. So finden eigene Funktionen zu einem Control seine Daten.
; Ausgabe: info, bei Fehler 0
api CustomInfo:i, control:i
  fastcall ctl_Get,[control],CTL_CUSTOM
  test   rax,rax
  jz     .failed
  mov    rax,[rax+CUSTOM.info]
.failed:
  ret
endp

; Lässt ein eigenes Control neu zeichnen, zum Beispiel, weil sich seine Daten geändert haben. Mehrere Aufrufe
; hintereinander kosten nichts, gezeichnet wird einmal danach. Während es selbst zeichnet, bleibt der Aufruf
; ohne Wirkung.
; Ausgabe: 1, bei Fehler 0
api CustomRedraw:l, control:i
  fastcall ctl_Get,[control],CTL_CUSTOM
  test   rax,rax
  jz     .failed
  mov    rcx,[drw_tape]
  test   rcx,rcx
  jz     .redraw
  cmp    [rcx+DRWTAPE.control],rax
  je     .done
.redraw:
  fastcall wgt_Invalidate,rax
.done:
  mov    eax,1
.failed:
  ret
endp

; Zustand eines eigenen Controls: AUI::#State_..., mit | verknüpft. Ändert er sich, zeichnet es von selbst neu.
; Ausgabe: Zustand, bei Fehler 0; ob es ein Fehler war, sagt LastError
api CustomState:l, control:i
  fastcall ctl_Get,[control],CTL_CUSTOM
  test   rax,rax
  jz     .failed
  mov    r8,rax
  mov    ecx,[r8+WIDGET.flags]
  xor    eax,eax
  test   ecx,WGT_HOVER
  jz     .no_hover
  or     eax,AUI_STATE_HOVER
  test   ecx,WGT_PRESSED                         ; aus dem Control gezogen gilt es nicht als gedrückt
  jnz    .pressed
.no_hover:
  cmp    [r8+CONTROL.key],0
  je     .no_press
.pressed:
  or     eax,AUI_STATE_PRESSED
.no_press:
  test   ecx,WGT_FOCUSED
  jz     .no_focus
  or     eax,AUI_STATE_FOCUSED
.no_focus:
  test   ecx,WGT_ENABLED
  jnz    .failed
  or     eax,AUI_STATE_DISABLED
.failed:
  ret
endp

; Nur für das Modul AUIChart: Ein Diagramm setzt Bereich und Namen selbst. Mit on = 1 lehnen ControlSetRange und
; ControlSetAccessibleName es ab, sonst zeigte es auf Werte, die es nicht gibt.
; Ausgabe: 1, bei Fehler 0
api CustomKeep:l, control:i, on:l
  fastcall ctl_Get,[control],CTL_CUSTOM
  test   rax,rax
  jz     .failed
  mov    ecx,[on]
  mov    [rax+CUSTOM.kept],ecx
  mov    eax,1
.failed:
  ret
endp

; Nur für das Modul AUIChart: meldet dem Programm ein Ereignis, type = AUI_EVENT_...
; Ausgabe: 1, bei Fehler 0
api CustomPost:l, control:i, type:l
  fastcall ctl_Get,[control],CTL_CUSTOM
  test   rax,rax
  jz     .failed
  fastcall wgt_Post,rax,[type]
  mov    eax,1
.failed:
  ret
endp

; Breite eines eigenen Controls, auch wenn ein Layout sie bestimmt.
; Ausgabe: Breite, bei Fehler 0
api CustomWidth:l, control:i
  fastcall cst_Settled,[control]
  test   rax,rax
  jz     .failed
  mov    eax,[rax+WIDGET.width]
.failed:
  ret
endp

; Höhe eines eigenen Controls, sonst wie CustomWidth.
; Ausgabe: Höhe, bei Fehler 0
api CustomHeight:l, control:i
  fastcall cst_Settled,[control]
  test   rax,rax
  jz     .failed
  mov    eax,[rax+WIDGET.height]
.failed:
  ret
endp

; Meldet #Event_Click, als hätte der Benutzer das Control betätigt. Mit #Role_Switch wechselt dabei der Wert wie
; bei einem echten Klick, gemeldet wird dann #Event_Change.
; Ausgabe: 1, bei Fehler 0
api CustomClick:l uses rbx, control:i
  fastcall ctl_Get,[control],CTL_CUSTOM
  test   rax,rax
  jz     .failed
  mov    rcx,[rax+OBJECT.class]
  test   [rcx+CTLCLASS.patterns],ACC_INVOKE+ACC_TOGGLE
  jz     .other
  fastcall ctl_Press,rax
  jmp    .done
.other:
  fastcall wgt_Post,rax,AUI_EVENT_CLICK
.done:
  mov    eax,1
.failed:
  ret
endp

; Der Benutzer hat den Wert geändert: begrenzt ihn auf den Bereich, setzt ihn und meldet #Event_Change, wenn er
; wirklich anders ist. Das geht mit #Role_Switch, #Role_Slider, #Role_Progress und #Role_List. Ohne Ereignis setzt ihn
; ControlSetValue().
; Ausgabe: 1, bei Fehler 0
api CustomChange:l, control:i, value:l
  fastcall ctl_Get,[control],CTL_CUSTOM+CTL_VALUE
  test   rax,rax
  jz     .failed
  movsxd rdx,[value]
  fastcall ctl_Change,rax,rdx
  mov    eax,1
.failed:
  ret
endp

; Gibt einem eigenen Control einen anderen Mauszeiger. Er gilt, solange die Maus darüber steht oder etwas damit zieht,
; und ändert sich sofort. In #Custom_MouseMove aufgerufen, kann jede Stelle des Controls ihren eigenen haben.
; Eingabe: cursor = AUI::#Cursor_..., andere Werte zählen wie #Cursor_Arrow
; Ausgabe: 1, bei Fehler 0
api CustomSetCursor:l, control:i, cursor:l
  fastcall ctl_Get,[control],CTL_CUSTOM
  test   rax,rax
  jz     .failed
  mov    ecx,[cursor]
  xor    edx,edx
  cmp    ecx,AUI_CURSOR_HELP
  cmova  ecx,edx
  lea    rdx,[cst_cursors]
  mov    edx,[rdx+rcx*4]
  fastcall cst_SetCursor,rax,rdx,0
  mov    eax,1
.failed:
  ret
endp

; Wie CustomSetCursor, aber mit einem Mauszeiger von Windows, zum Beispiel aus LoadCursor_(), LoadCursorFromFile_() oder
; CreateCursor_(). Er gehört weiter dem Programm und muss so lange bestehen, wie das Control ihn benutzt. CustomSetCursor
; ersetzt ihn wieder. Ist er ungültig oder schon zerstört, erscheint der Pfeil.
; Eingabe: cursor = Handle von Windows (HCURSOR), 0 = Pfeil
; Ausgabe: 1, bei Fehler 0
api CustomSetCursorHandle:l, control:i, cursor:i
  fastcall ctl_Get,[control],CTL_CUSTOM
  test   rax,rax
  jz     .failed
  fastcall cst_SetCursor,rax,IDC_ARROW,[cursor]
  mov    eax,1
.failed:
  ret
endp

; Sagt, wie viele Zeilen ein eigenes Control mit #Role_List hat, am Anfang 0. Was darin steht, behält das Programm: AsmUI
; fragt mit #Custom_Row nach einer Zeile, wenn ein Screenreader sie wissen will. Haben sich nur Texte oder Reihenfolge
; geändert, erfährt ein Screenreader davon durch einen Aufruf mit derselben Zahl. Gibt es die gewählte Zeile nicht mehr,
; ist danach keine gewählt. Ein Ereignis kommt dafür nicht.
; Eingabe: count = Zahl der Zeilen, höchstens 4194304, negative zählen wie 0
; Ausgabe: 1, bei Fehler 0
api CustomSetRowCount:l uses rbx rsi, control:i, count:l
  fastcall ctl_Get,[control],CTL_ROWS
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    esi,[count]
  xor    eax,eax
  test   esi,esi
  cmovs  esi,eax
  cmp    esi,LST_MAX
  ja     .full
  cmp    [rbx+CUSTOM.rows],esi
  je     .same
  mov    [rbx+CUSTOM.rows],esi
  cmp    [rbx+CONTROL.value],esi
  jl     .kept
  fastcall ctl_SetValue,rbx,-1
.kept:
  dec    esi
  mov    [rbx+CONTROL.maximum],esi
  fastcall wgt_Invalidate,rbx
.same:
  fastcall acc_Note,rbx,ACC_NEW_CHILDREN
  mov    eax,1
  ret
.full:
  fastcall core_Fail,AUI_ERROR_OUT_OF_MEMORY
.failed:
  ret
endp

; Beantwortet #Custom_Row, geht also nur in der Prozedur eines eigenen Controls, während sie diese Nachricht bekommt. Die
; Lage zählt wie bei PaintBox. Sie muss auch bei Zeilen stimmen, die gerade nicht zu sehen sind, und liegt dann über oder
; unter dem Control: Daran erkennt ein Screenreader, welche Zeile unter der Maus steht. Dafür müssen die Zeilen der Reihe
; nach untereinander liegen, verschieden hoch dürfen sie sein.
; Eingabe: text = was ein Screenreader zu dieser Zeile vorliest; x bis height = ihre Lage ab der linken oberen Ecke des
; Controls. Beim zweiten Aufruf gilt die neue Antwort
; Ausgabe: 1, bei Fehler 0
api CustomRow:l uses rbx, text:s, x:f, y:f, width:f, height:f
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  mov    rbx,[cst_answer]
  test   rbx,rbx
  jz     .not_asked
  fastcall lst_Copy,[text]
  test   rax,rax
  jz     .failed
  xchg   rax,[rbx+CSTROW.text]
  fastcall mem_Free,rax
  mov    eax,dword [x]
  mov    [rbx+CSTROW.x],eax
  mov    eax,dword [y]
  mov    [rbx+CSTROW.y],eax
  mov    eax,dword [width]
  mov    [rbx+CSTROW.width],eax
  mov    eax,dword [height]
  mov    [rbx+CSTROW.height],eax
  mov    eax,1
  ret
.not_asked:
  fastcall core_Fail,AUI_ERROR_NOT_ASKED
.failed:
  ret
endp

; Merkt sich den Mauszeiger und zeigt ihn sofort, wenn die Maus darüber steht oder etwas damit zieht.
; Eingabe: number = IDC_..., own = HCURSOR, das vorgeht, oder 0, zerstört: flüchtige Register
func cst_SetCursor, control:i, number:l, own:i
  cmp    [rcx+CUSTOM.cursor],edx
  jne    .changed
  cmp    [rcx+CUSTOM.own],r8
  je     .done
.changed:
  mov    [rcx+CUSTOM.cursor],edx
  mov    [rcx+CUSTOM.own],r8
  mov    rax,rcx
  mov    rcx,[rax+WIDGET.view]
  cmp    [rcx+VIEW.capture],rax
  je     .show
  cmp    [rcx+VIEW.hover],rax
  jne    .done
  cmp    [rcx+VIEW.tracking],0                   ; die Maus steht vielleicht über einem anderen Fenster
  je     .done
.show:
  fastcall win_ShowCursor,rcx
.done:
  ret
endp

; --- Prozedur des Programms ---

; Liegt an dieser Adresse Code? Sonst wäre erst der Aufruf der Absturz.
; Ausgabe: eax <> 0, wenn ja, zerstört: flüchtige Register
func cst_IsCode, address:i
  locals
    .memory MEMORY_BASIC_INFORMATION
  endl
  invoke VirtualQuery,[address],addr .memory,sizeof.MEMORY_BASIC_INFORMATION
  test   rax,rax
  jz     .done
  mov    eax,[.memory.Protect]
  and    eax,PAGE_EXECUTE+PAGE_EXECUTE_READ+PAGE_EXECUTE_READWRITE+PAGE_EXECUTE_WRITECOPY
.done:
  ret
endp

; Darf das Programm Bereich und Namen ändern? Siehe CustomKeep.
; Ausgabe: rax = control oder 0 mit Fehlercode, zerstört: flüchtige Register
func cst_Check, control:i
  fastcall cst_Is,rcx
  test   eax,eax
  mov    rax,[control]
  jz     .done
  cmp    [rax+CUSTOM.kept],0
  je     .done
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.done:
  ret
endp

; Ruft die Prozedur des Programms auf. Danach können Control, View und Fenster freigegeben sein: Der Aufrufer
; benutzt seine Zeiger nur weiter, wenn die Antwort nicht -1 ist oder core_busy bei ihm schon größer war.
; Eingabe: event = AUI_CUSTOM_..., x, y = FLOAT, tape = DRWTAPE beim Zeichnen, sonst 0
; Ausgabe: eax = 1 erledigt, 0 nicht, -1 das Control gibt es nicht mehr, zerstört: flüchtige Register
func cst_Call uses rbx rsi rdi r12 r13, control:i, event:l, value:l, x:l, y:l, tape:i
  mov    rbx,[control]
  mov    rsi,[drw_tape]                          ; auch in einer anderen Zeichenprozedur, zeigt sie einen Dialog
  mov    edi,[core_error_ui]
  mov    rax,[tape]
  mov    [drw_tape],rax
  mov    r13,[cst_answer]                        ; ebenso: CustomRow gilt nur für die Frage selbst
  cmp    [event],AUI_CUSTOM_ROW
  je     .asked
  mov    [cst_answer],0
.asked:
  inc    [core_busy]
  mov    r10,[rbx+CUSTOM.callback]
  fastcall r10,[rbx+CUSTOM.self],[rbx+CUSTOM.info],[event],[value],[x],[y]
  xor    r12d,r12d
  test   eax,eax
  setnz  r12b
  cmp    [rbx+OBJECT.handle],0
  jne    .alive
  mov    r12d,-1
.alive:
  mov    [drw_tape],rsi
  mov    [cst_answer],r13
  fastcall obj_Leave
  mov    [core_error_ui],edi
  mov    eax,r12d
  ret
endp

; OBJCLASS.gone: Der Speicher des Controls verschwindet gleich. Zerstört: flüchtige Register
func cst_Gone, control:i
  cmp    [rcx+CUSTOM.callback],0
  je     .done
  fastcall cst_Call,rcx,AUI_CUSTOM_FREE,0,0,0,0
.done:
  ret
endp

; Von ctl_Free. Zerstört: flüchtige Register
func cst_Free uses rbx, control:i
  mov    rbx,[control]
  cmp    [rbx+CUSTOM.callback],0
  je     .done
  dec    [cst_count]
  mov    rcx,[rbx+CUSTOM.items]
  mov    [rbx+CUSTOM.items],0
  fastcall drw_Free,rcx
  xor    ecx,ecx
  xchg   rcx,[rbx+CUSTOM.row_text]
  fastcall mem_Free,rcx
.done:
  ret
endp

; ctl_Get für Lage und Größe, die ein Scrollbereich noch ändern kann.
; Ausgabe: rax = CUSTOM, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func cst_Settled uses rbx, control:i
  fastcall ctl_Get,[control],CTL_CUSTOM
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall scr_Settle,[rbx+WIDGET.view]
  mov    rax,rbx
.failed:
  ret
endp

; --- Zeilen: nur Controls mit CTL_ROWS ---

; Fragt das Programm nach einer Zeile, ihr Text steht danach in CUSTOM.row_text und gilt bis zur nächsten Frage. Danach
; kann alles anders und das Control freigegeben sein. Den Speicher hält der Aufrufer: core_busy ist bei ihm nicht 0.
; Während einer Antwort gibt es keine zweite Frage, sonst könnte ein Dialog darin den nächsten öffnen.
; Eingabe: box = RECT für die Lage in Pixeln der View, nicht beschnitten, oder 0
; Ausgabe: eax = 1, 0 = keine Antwort oder das Control oder die Zeile gibt es nicht mehr, zerstört: flüchtige Register
func cst_Ask uses rbx, control:i, row:l, box:i
  locals
    .answer CSTROW
  endl
  mov    rbx,[control]
  cmp    [cst_asking],0
  jne    .none
  cmp    [rbx+OBJECT.handle],0
  je     .none
  mov    [.answer.text],0
  lea    rax,[.answer]
  mov    [cst_answer],rax
  mov    [cst_asking],1
  fastcall cst_Call,rbx,AUI_CUSTOM_ROW,[row],0,0,0
  mov    [cst_asking],0
  mov    [cst_answer],0
  mov    rcx,[.answer.text]
  test   rcx,rcx
  jz     .none
  test   eax,eax
  js     .drop
  mov    eax,[row]
  cmp    eax,[rbx+CUSTOM.rows]
  jae    .drop
  xchg   rcx,[rbx+CUSTOM.row_text]
  fastcall mem_Free,rcx
  cmp    [box],0
  je     .done
  fastcall cst_RowBox,rbx,addr .answer,[box]
.done:
  mov    eax,1
  ret
.drop:
  fastcall mem_Free,rcx
.none:
  xor    eax,eax
  ret
endp

; Rechnet die Lage einer Zeile genau so in Pixel der View um, wie PaintBox sie zeichnet.
; Eingabe: answer = CSTROW, box = RECT für das Ergebnis, zerstört: flüchtige Register
func cst_RowBox uses rbx rsi rdi, control:i, answer:i, box:i
  locals
    .tape DRWTAPE
    .item DRWITEM
  endl
  mov    rbx,[control]
  mov    rsi,[answer]
  mov    rdi,[box]
  mov    rax,[rbx+WIDGET.view]
  mov    edx,[rax+VIEW.dpi]
  mov    [.tape.dpi],edx
  movsxd rcx,[rbx+WIDGET.x]
  mov    [.tape.x],ecx
  fastcall win_Scale,rcx,edx
  mov    [.tape.left],eax
  movsxd rcx,[rbx+WIDGET.y]
  mov    [.tape.y],ecx
  fastcall win_Scale,rcx,[.tape.dpi]
  mov    [.tape.top],eax
  fastcall drw_Place,addr .tape,addr .item,[rsi+CSTROW.x],[rsi+CSTROW.y],[rsi+CSTROW.width],[rsi+CSTROW.height]
  mov    eax,[rbx+WIDGET.rect.left]
  mov    ecx,[rbx+WIDGET.rect.top]
  mov    edx,[.item.left]
  add    edx,eax
  mov    [rdi+RECT.left],edx
  add    eax,[.item.right]
  mov    [rdi+RECT.right],eax
  mov    edx,[.item.top]
  add    edx,ecx
  mov    [rdi+RECT.top],edx
  add    ecx,[.item.bottom]
  mov    [rdi+RECT.bottom],ecx
  ret
endp

; Sucht die Zeile an einer Stelle. Weil sie der Reihe nach liegen, genügen auch bei Millionen gut 20 Fragen.
; Eingabe: x, y in Pixeln der View
; Ausgabe: eax = Zeile oder -1, zerstört: flüchtige Register, sonst wie cst_Ask
func cst_RowAt uses rbx rsi rdi r12, control:i, x:l, y:l
  locals
    .box RECT
  endl
  mov    rbx,[control]
  xor    esi,esi                                 ; esi bis edi = wo sie noch sein kann
  mov    edi,[rbx+CUSTOM.rows]
  dec    edi
.next:
  cmp    esi,edi
  jg     .none
  lea    r12d,[rsi+rdi]
  shr    r12d,1
  fastcall cst_Ask,rbx,r12d,addr .box
  test   eax,eax
  jz     .none
  mov    eax,[y]
  cmp    eax,[.box.top]
  jl     .before
  cmp    eax,[.box.bottom]
  jge    .behind
  mov    eax,[x]                                 ; auf derselben Höhe können mehrere nebeneinander liegen
  cmp    eax,[.box.left]
  jl     .before
  cmp    eax,[.box.right]
  jge    .behind
  mov    eax,r12d
  ret
.before:
  lea    edi,[r12-1]
  jmp    .next
.behind:
  lea    esi,[r12+1]
  jmp    .next
.none:
  mov    eax,-1
  ret
endp

; Das Programm soll eine Zeile in den sichtbaren Teil rollen. Danach kann das Control freigegeben sein.
; Zerstört: flüchtige Register
func cst_ShowRow, control:i, row:l
  cmp    edx,[rcx+CUSTOM.rows]                   ; auch -1
  jae    .done
  cmp    [rcx+OBJECT.handle],0
  je     .done
  fastcall cst_Call,rcx,AUI_CUSTOM_ROW_SHOW,[row],0,0,0
.done:
  ret
endp

; Der Benutzer wählt eine Zeile. Sonst wie cst_ShowRow
func cst_Choose, control:i, row:l
  movsxd rdx,edx
  fastcall ctl_Change,rcx,rdx
  fastcall cst_ShowRow,[control],[row]
  ret
endp

; Tasten einer Liste: Pfeile, Pos1 und Ende wählen, die Eingabetaste löst aus. Bild auf und ab kennt nur das Programm.
; Eingabe: key, bits = wParam und lParam, Ausgabe: eax = 0, wenn unbenutzt, zerstört: flüchtige Register
func cst_RowKey uses rbx, control:i, key:i, bits:i
  mov    rbx,[control]
  mov    ecx,[rbx+CUSTOM.rows]
  dec    ecx                                     ; ecx = letzte Zeile
  mov    edx,[rbx+CONTROL.value]
  mov    rax,[key]
  cmp    rax,VK_RETURN
  je     .return
  cmp    rax,VK_DOWN
  je     .down
  cmp    rax,VK_UP
  je     .up
  cmp    rax,VK_HOME
  je     .home
  cmp    rax,VK_END
  jne    .unused
  mov    edx,ecx
  jmp    .choose
.home:
  xor    edx,edx
  jmp    .choose
.up:
  dec    edx
  jmp    .choose
.down:
  inc    edx
.choose:
  test   ecx,ecx                                 ; ohne Zeilen gibt es nichts zu wählen
  js     .used
  cmp    edx,ecx
  cmovg  edx,ecx
  xor    eax,eax
  test   edx,edx
  cmovs  edx,eax
  fastcall cst_Choose,rbx,edx
.used:
  mov    eax,1
  ret
.return:
  test   edx,edx
  js     .unused
  bt     dword [bits],30                         ; Wiederholung einer gehaltenen Taste
  jc     .used
  fastcall wgt_Post,rbx,AUI_EVENT_CLICK
  fastcall cst_ShowRow,rbx,[rbx+CONTROL.value]
  jmp    .used
.unused:
  xor    eax,eax
  ret
endp

; --- Eingaben ---

; Rechnet eine Stelle der View in logische Einheiten ab der Ecke des Controls um.
; Eingabe: x, y in Pixeln, Ausgabe: xmm0, xmm1, zerstört: rax, xmm2, xmm3
func cst_Local, control:i, x:l, y:l
  sub    edx,[rcx+WIDGET.rect.left]
  sub    r8d,[rcx+WIDGET.rect.top]
  cvtsi2ss xmm0,edx
  cvtsi2ss xmm1,r8d
  mov    rax,[rcx+WIDGET.view]
  cvtsi2ss xmm2,[rax+VIEW.dpi]
  mov    eax,WIN_DPI
  cvtsi2ss xmm3,eax
  mulss  xmm0,xmm3
  mulss  xmm1,xmm3
  divss  xmm0,xmm2
  divss  xmm1,xmm2
  ret
endp

; WGTCLASS.event. Liefert auch dann 1, wenn es das Control nicht mehr gibt: Dann ist nichts mehr zu tun
func cst_Event uses rbx rsi, control:i, event:l, a:i, b:i
  mov    rbx,[control]
  cmp    [event],WGT_ON_RIGHTDOWN
  je     .other
  cmp    [event],WGT_ON_DOWN
  jne    .pass
  fastcall wgt_CountClick,addr rbx+CUSTOM.clicks,dword [a],dword [b]
  cmp    eax,2
  jne    .pass
  mov    [rbx+CUSTOM.clicks.count],0             ; ein dritter Klick beginnt von vorn
  mov    rsi,[rbx+OBJECT.handle]
  fastcall cst_Input,rbx,[event],[a],[b]
  fastcall wgt_Get,rsi                           ; seine Prozedur darf es dabei freigeben
  test   rax,rax
  jz     .used
  mov    rbx,rax
  test   [rbx+WIDGET.flags],WGT_PRESSED          ; ein Dialog oder eine Sperre hat den Klick abgebrochen
  jz     .used
  fastcall cst_Local,rbx,dword [a],dword [b]
  movd   r10d,xmm0
  movd   r11d,xmm1
  fastcall cst_Call,rbx,AUI_CUSTOM_DOUBLE_CLICK,1,r10d,r11d,0
.used:
  mov    eax,1
  ret
.other:                                          ; zwei verschiedene Tasten sind kein Doppelklick
  mov    [rbx+CUSTOM.clicks.count],0
.pass:
  fastcall cst_Input,rbx,[event],[a],[b]
  ret
endp

; Der Rest von cst_Event
func cst_Input uses rbx rsi rdi, control:i, event:l, a:i, b:i
  mov    rbx,[control]
  mov    eax,[event]
  mov    edi,1                                   ; edi = Value, esi = Nachricht an die Prozedur
  mov    esi,AUI_CUSTOM_MOUSE_DOWN
  cmp    eax,WGT_ON_DOWN
  je     .first
  mov    esi,AUI_CUSTOM_MOUSE_MOVE
  cmp    eax,WGT_ON_MOVE
  je     .move
  cmp    eax,WGT_ON_GLIDE
  je     .glide
  mov    esi,AUI_CUSTOM_MOUSE_UP
  cmp    eax,WGT_ON_UP
  je     .up
  mov    esi,AUI_CUSTOM_RIGHT_DOWN
  cmp    eax,WGT_ON_RIGHTDOWN
  je     .first
  mov    esi,AUI_CUSTOM_RIGHT_UP
  cmp    eax,WGT_ON_RIGHTUP
  je     .up
  mov    esi,AUI_CUSTOM_MENU
  cmp    eax,WGT_ON_MENUKEY
  je     .key
  cmp    eax,WGT_ON_MENU
  je     .menu
  mov    edi,dword [a]
  mov    esi,AUI_CUSTOM_KEY_DOWN
  cmp    eax,WGT_ON_KEYDOWN
  je     .key
  mov    esi,AUI_CUSTOM_KEY_UP
  cmp    eax,WGT_ON_KEYUP
  je     .key
  mov    esi,AUI_CUSTOM_CHAR
  cmp    eax,WGT_ON_CHAR
  je     .key
  mov    esi,AUI_CUSTOM_MOUSE_WHEEL
  cmp    eax,WGT_ON_WHEEL
  je     .wheel
  cmp    eax,WGT_ON_CANCEL
  je     .cancel
  cmp    eax,WGT_ON_COMMAND
  je     .command
  cmp    eax,WGT_ON_LAYOUT
  jne    .common
  mov    [rbx+CUSTOM.stale],1
.common:
  fastcall ctl_Common,rbx,[event],[a]
  xor    eax,eax
  ret

.first:                                          ; danach ist auch eine Bewegung an derselben Stelle eine neue
  mov    [rbx+CUSTOM.held],-1
  jmp    .mouse
.up:
  mov    [rbx+CUSTOM.held],-1
  mov    edi,[rbx+WIDGET.flags]
  and    edi,WGT_HOVER
  neg    edi
  sbb    edi,edi
  neg    edi
  jmp    .mouse
.menu:
  xor    edi,edi
  jmp    .mouse
.glide:
  xor    edi,edi
.move:                                           ; Windows meldet Bewegungen auch ohne Bewegung
  mov    eax,dword [a]
  mov    ecx,dword [b]
  cmp    [rbx+CUSTOM.held],edi
  jne    .moved
  cmp    [rbx+CUSTOM.seen_x],eax
  jne    .moved
  cmp    [rbx+CUSTOM.seen_y],ecx
  je     .used
.moved:
  mov    [rbx+CUSTOM.held],edi
  mov    [rbx+CUSTOM.seen_x],eax
  mov    [rbx+CUSTOM.seen_y],ecx
.mouse:
  fastcall cst_Local,rbx,dword [a],dword [b]
  jmp    .call
.wheel:
  mov    rax,[rbx+WIDGET.view]
  fastcall cst_Local,rbx,[rax+VIEW.mouse_x],[rax+VIEW.mouse_y]
  jmp    .call
.key:
  xorps  xmm0,xmm0
  xorps  xmm1,xmm1
.call:
  movd   r10d,xmm0
  movd   r11d,xmm1
  fastcall cst_Call,rbx,esi,edi,r10d,r11d,0
  test   eax,eax
  jnz    .used

  ; Die Prozedur hat es nicht benutzt: Jetzt gilt, was zur Rolle gehört
  mov    rax,[rbx+OBJECT.class]
  mov    eax,[rax+CTLCLASS.patterns]
  test   eax,ACC_INVOKE+ACC_TOGGLE
  jnz    .press
  test   eax,ACC_SELECTION
  jnz    .rows
  test   eax,ACC_RANGE
  jz     .unused
  cmp    [event],WGT_ON_KEYDOWN
  je     .slide
  cmp    [event],WGT_ON_WHEEL
  jne    .unused
  cmp    [rbx+CUSTOM.kept],0                     ; ein Diagramm überlässt das Mausrad dem Bereich darum
  jne    .unused
.slide:
  fastcall ctl_SliderEvent,rbx,[event],[a],[b]
  ret
.rows:
  cmp    [event],WGT_ON_KEYDOWN
  jne    .unused
  fastcall cst_RowKey,rbx,[a],[b]
  ret
.press:
  fastcall ctl_PressEvent,rbx,[event],[a],[b]
  ret

.cancel:                                         ; hier läuft vielleicht gerade eine Freigabe
  mov    rcx,[rbx+WIDGET.view]
  mov    r9,[rbx+OBJECT.handle]
  test   r9,r9
  jz     .unused
  invoke PostMessageW,[rcx+VIEW.window],WIN_MSG_COMMAND,CST_CANCEL,r9
  jmp    .used                                   ; scheitert das, gibt es das Fenster nicht mehr
.command:
  cmp    edi,CST_CANCEL
  jne    .unused
  fastcall cst_Call,rbx,AUI_CUSTOM_MOUSE_CANCEL,0,0,0,0
.used:
  mov    eax,1
  ret
.unused:
  xor    eax,eax
  ret
endp

; --- Zeichnen ---

; WGTCLASS.draw: malt, was die Prozedur zuletzt aufgezeichnet hat
func cst_Draw, control:i, canvas:i
  mov    r10,rcx
  fastcall drw_Play,[r10+CUSTOM.items],[canvas],[r10+WIDGET.rect.left],[r10+WIDGET.rect.top]
  ret
endp

; Ausgabe: eax = 1, wenn das Control zu sehen ist und neu zeichnen muss, sonst 0, zerstört: flüchtige Register
func cst_IsStale uses rbx, control:i
  locals
    .part RECT
  endl
  mov    rbx,[control]
  mov    eax,[rbx+WIDGET.flags]
  and    eax,WGT_VISIBLE+WGT_COVERED
  cmp    eax,WGT_VISIBLE
  jne    .no
  cmp    [rbx+CUSTOM.drawing],0
  jne    .no
  mov    eax,[rbx+CUSTOM.stale]
  or     eax,[rbx+CUSTOM.retry]
  jnz    .stale
  mov    eax,[rbx+CUSTOM.epoch]
  cmp    eax,[thm_epoch]
  je     .no
.stale:
  fastcall wgt_Clip,rbx,addr .part
  ret
.no:
  xor    eax,eax
  ret
endp

; Ist es ein eigenes Control? Ausgabe: eax = 1 oder 0, zerstört: rdx, r8
func cst_Is, widget:i
  mov    rdx,[rcx+OBJECT.class]
  lea    r8,[cst_Event]
  xor    eax,eax
  cmp    [rdx+WGTCLASS.event],r8
  sete   al
  ret
endp

; Lässt vor dem Malen alle eigenen Controls einer View zeichnen, bei denen es nötig ist. Jedes ist höchstens einmal
; an der Reihe, und was währenddessen entsteht, wartet bis zum nächsten Mal: So kommt auch dann ein Ende, wenn die
; Prozeduren immer neue Controls anlegen.
; Ausgabe: eax = Zahl der Aufrufe, -1 = die View gibt es nicht mehr, zerstört: flüchtige Register
func cst_Record uses rbx rsi rdi r12 r13, view:i
  locals
    .handle dq ?
    .self   dq ?
  endl
  xor    r13d,r13d
  cmp    [cst_count],0
  je     .done
  mov    rsi,[view]
  mov    rax,[rsi+OBJECT.handle]
  mov    [.handle],rax
  mov    rdi,[obj_serial]
  inc    [cst_pass]
  mov    r12d,[cst_pass]
.again:
  mov    rbx,[rsi+VIEW.first]
.widget:
  test   rbx,rbx
  jz     .done
  fastcall cst_Is,rbx
  test   eax,eax
  jz     .next
  cmp    [rbx+CUSTOM.stamp],r12d
  je     .next
  mov    rax,[rbx+OBJECT.handle]
  shr    rax,OBJ_INDEX_BITS
  cmp    rax,rdi
  ja     .next
  fastcall cst_IsStale,rbx
  test   eax,eax
  jz     .next
  mov    [rbx+CUSTOM.stamp],r12d
  mov    rax,[rbx+OBJECT.handle]
  mov    [.self],rax
  inc    r13d
  fastcall cst_Render,rbx
  fastcall obj_Get,[.handle],addr win_class
  test   rax,rax
  jz     .gone
  fastcall obj_Get,[.self],0
  test   rax,rax
  jz     .again
.next:
  mov    rbx,[rbx+WIDGET.next]
  jmp    .widget
.gone:
  mov    r13d,-1
.done:
  mov    eax,r13d
  ret
endp

; Nach dem Malen: Hat ein Control ein anderes geändert oder angelegt, wird das gleich noch einmal gemalt.
; Zerstört: flüchtige Register
func cst_Late uses rbx, view:i
  mov    rax,[view]
  mov    rbx,[rax+VIEW.first]
.widget:
  test   rbx,rbx
  jz     .done
  fastcall cst_Is,rbx
  test   eax,eax
  jz     .next
  cmp    [rbx+CUSTOM.stale],0
  je     .next
  fastcall wgt_Invalidate,rbx
.next:
  mov    rbx,[rbx+WIDGET.next]
  jmp    .widget
.done:
  ret
endp

; Lässt die Prozedur eines Controls zeichnen und ersetzt damit, was bisher zu sehen war.
; Zerstört: flüchtige Register, das Control ist danach vielleicht freigegeben
func cst_Render uses rbx rdi, control:i
  locals
    .tape DRWTAPE
  endl
  mov    rbx,[control]
  lea    rdi,[.tape]
  xor    eax,eax
  mov    ecx,sizeof.DRWTAPE/8
  assert sizeof.DRWTAPE and 7 = 0
  rep    stosq
  mov    [.tape.control],rbx
  mov    rax,[rbx+OBJECT.handle]
  mov    [.tape.handle],rax
  mov    rax,[rbx+WIDGET.view]
  mov    edi,[rax+VIEW.dpi]
  mov    [.tape.dpi],edi
  cvtsi2sd xmm0,edi
  divsd  xmm0,[drw_unit]
  cvtsd2ss xmm0,xmm0
  movss  [.tape.scale],xmm0
  movsxd rcx,[rbx+WIDGET.x]
  mov    [.tape.x],ecx
  fastcall win_Scale,rcx,edi
  mov    [.tape.left],eax
  fastcall cst_Shift,[rbx+WIDGET.x],edi,eax
  movss  [.tape.shift_x],xmm0
  movsxd rcx,[rbx+WIDGET.y]
  mov    [.tape.y],ecx
  fastcall win_Scale,rcx,edi
  mov    [.tape.top],eax
  fastcall cst_Shift,[rbx+WIDGET.y],edi,eax
  movss  [.tape.shift_y],xmm0

  mov    [rbx+CUSTOM.stale],0                    ; vorher: Ändert sich unterwegs etwas, zeichnet es noch einmal
  mov    [rbx+CUSTOM.retry],0
  mov    eax,[thm_epoch]
  mov    [rbx+CUSTOM.epoch],eax
  mov    [rbx+CUSTOM.drawing],1
  inc    [core_busy]                             ; hält den Speicher des Controls bis zum Schluss
  cvtsi2ss xmm0,[rbx+WIDGET.width]
  cvtsi2ss xmm1,[rbx+WIDGET.height]
  movd   r10d,xmm0
  movd   r11d,xmm1
  fastcall cst_Call,rbx,AUI_CUSTOM_PAINT,0,r10d,r11d,addr .tape
  mov    edi,eax
  mov    [rbx+CUSTOM.drawing],0
  fastcall drw_PathFree,addr .tape.path
  fastcall drw_PathFree,addr .tape.own
  fastcall mem_Free,[.tape.stops.data]
  fastcall mem_Free,[.tape.dashes.data]
  fastcall fnt_Release,[.tape.font]
  mov    rcx,[.tape.first]
  test   edi,edi
  js     .drop
  mov    eax,[.tape.failed]
  mov    [rbx+CUSTOM.retry],eax
  xchg   rcx,[rbx+CUSTOM.items]
  mov    rdi,rcx
  fastcall drw_Keep,[rbx+CUSTOM.items],rdi
  mov    rcx,rdi
.drop:
  fastcall drw_Free,rcx
  fastcall obj_Leave
  ret
endp

; Was durch das Runden der Lage dazukam. Eingabe: value = logisch, pixels = gerundet
; Ausgabe: xmm0 = FLOAT in Pixeln, zerstört: xmm1
func cst_Shift, value:l, dpi:l, pixels:l
  cvtsi2sd xmm0,ecx
  cvtsi2sd xmm1,edx
  mulsd  xmm0,xmm1
  divsd  xmm0,[drw_unit]
  cvtsi2sd xmm1,r8d
  subsd  xmm0,xmm1
  cvtsd2ss xmm0,xmm0
  ret
endp

postpone
{
section '.data' data readable writeable align 16

; Je Rolle eine, in der Reihenfolge von AUI_ROLE_...
cst_classes:
  CTLCLASS <<wgt_Destroy,cst_Gone>,cst_Draw,cst_Event,ctl_Free,0>,CST_CAPS,WGT_FOCUSABLE,0,0,sizeof.CUSTOM,\
           UIA_CustomControlTypeId,0
  CTLCLASS <<wgt_Destroy,cst_Gone>,cst_Draw,cst_Event,ctl_Free,0>,CST_CAPS,WGT_FOCUSABLE,0,0,sizeof.CUSTOM,\
           UIA_ButtonControlTypeId,ACC_INVOKE
  CTLCLASS <<wgt_Destroy,cst_Gone>,cst_Draw,cst_Event,ctl_Free,0>,CST_CAPS+CTL_VALUE,WGT_FOCUSABLE,0,0,sizeof.CUSTOM,\
           UIA_CheckBoxControlTypeId,ACC_TOGGLE
  CTLCLASS <<wgt_Destroy,cst_Gone>,cst_Draw,cst_Event,ctl_Free,0>,CST_CAPS+CTL_VALUE+CTL_RANGE,WGT_FOCUSABLE,0,0,sizeof.CUSTOM,\
           UIA_SliderControlTypeId,ACC_RANGE
  CTLCLASS <<wgt_Destroy,cst_Gone>,cst_Draw,cst_Event,ctl_Free,0>,CST_CAPS+CTL_VALUE+CTL_RANGE,WGT_PASSIVE,0,0,sizeof.CUSTOM,\
           UIA_ProgressBarControlTypeId,ACC_RANGE
  CTLCLASS <<wgt_Destroy,cst_Gone>,cst_Draw,cst_Event,ctl_Free,0>,CST_CAPS,WGT_PASSIVE,0,0,sizeof.CUSTOM,\
           UIA_ImageControlTypeId,0
  CTLCLASS <<wgt_Destroy,cst_Gone>,cst_Draw,cst_Event,ctl_Free,0>,CST_CAPS,WGT_PASSIVE,0,0,sizeof.CUSTOM,\
           UIA_TextControlTypeId,0
  CTLCLASS <<wgt_Destroy,cst_Gone>,cst_Draw,cst_Event,ctl_Free,0>,CST_CAPS+CTL_VALUE+CTL_ROWS,WGT_FOCUSABLE,0,0,sizeof.CUSTOM,\
           UIA_ListControlTypeId,ACC_SELECTION
assert $-cst_classes = (AUI_ROLE_LIST+1)*sizeof.CTLCLASS

cst_cursors dd IDC_ARROW,IDC_HAND,IDC_IBEAM,IDC_CROSS,IDC_SIZEWE,IDC_SIZENS,IDC_SIZEALL,IDC_NO,IDC_WAIT,IDC_HELP
assert $-cst_cursors = (AUI_CURSOR_HELP+1)*4

cst_answer dq 0                                  ; CSTROW, solange CustomRow antworten darf, sonst 0
cst_asking dd 0                                  ; 1 = eine Frage nach einer Zeile läuft
cst_count dd 0                                   ; eigene Controls in allen Views
cst_pass  dd 0                                   ; zählt cst_Record
}
