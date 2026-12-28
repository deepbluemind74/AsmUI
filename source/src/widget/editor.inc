; widget/editor.inc - das mehrzeilige Textfeld
;
; Ein EDITOR ist ein FIELD: Tippen, Auswahl, Kontextmenü, Zwischenablage und Eingabemethode stehen in
; field.inc und verzweigen bei CTL_LINES hierher. Anders als dort steht der Text in einem Block mit Reserve
; und wird an Ort und Stelle geändert, und gesetzt wird nur, was zu sehen ist.
;
; Der Text besteht aus Abschnitten (EDTPART). Ein Abschnitt ist ein Absatz mit dem Zeilenvorschub an seinem
; Ende; einen Absatz mit mehr als EDT_PIECE Zeichen teilt edt_Cut. Wo geteilt wird, hängt nur vom Text ab,
; nicht davon, wie er entstanden ist. Hinter dem letzten Abschnitt steht noch einer als Ende: Er beginnt bei
; FIELD.length und hat keine Reihen.
;
; Eine Reihe ist eine umbrochene Zeile, alle sind row_height hoch. Wie viele ein Abschnitt hat, steht erst
; fest, wenn DirectWrite ihn gesetzt hat; bis dahin ist die Zahl geschätzt. Deshalb zählt beim Scrollen nicht
; die Nummer der obersten Reihe, sondern ihr Abschnitt und ihre Reihe darin (top_part, top_row). Alles, was
; genau sein muss, geht von dort oder vom Cursor aus Reihe für Reihe weiter (edt_Walk).

extrn '__imp_RtlMoveMemory' as RtlMoveMemory:qword

EDT_MAX     = 1 shl 24                           ; Zeichen
EDT_PIECE   = 4096                               ; längster Abschnitt, ohne den Zeilenvorschub
EDT_SEEK    = 256                                ; so weit vor dessen Ende wird eine Lücke zum Teilen gesucht
EDT_STEPS   = 1000                               ; so oft geht Rückgängig, höchstens
EDT_HISTORY = 1 shl 24                           ; und mit so vielen gemerkten Zeichen
EDT_SLOTS   = 256                                ; gesetzte Abschnitte, Zweierpotenz
EDT_CACHED  = 1 shl 19                           ; und höchstens so viele Zeichen darin
EDT_EXACT   = 8192                               ; bis zu dieser Länge wird nichts geschätzt
EDT_TOP     = 6                                  ; Abstand des Texts nach oben und unten
EDT_RIGHT   = BAR_WIDTH+2                        ; und nach rechts: Der Platz der Leiste bleibt immer frei, sonst
                                                 ; bräche der ganze Text um, sobald sie erscheint
EDT_CARET   = 2                                  ; ohne Umbruch bleibt rechts so viel Platz für den Cursor
EDT_STRIP   = 4                                  ; so breit ist ein ausgewählter Zeilenvorschub
EDT_WIDE    = 1 shl 20                           ; Kasten ohne Umbruch, Pixel
EDT_TIMER   = 5                                  ; Nummer des Timers im Fenster der View, siehe number.inc
EDT_SPEED   = 50                                 ; Millisekunden je Schritt beim Ziehen über den Rand

struct EDITOR
  field      FIELD                               ; scroll nur ohne Umbruch
  parts      dq ?                                ; count+1 mal EDTPART
  count      dd ?
  part_room  dd ?                                ; Platz in parts
  text_room  dd ?                                ; Platz in CONTROL.text, mit der Null
  sum        dd ?                                ; ab diesem Abschnitt kann EDTPART.row falsch sein
  top_part   dd ?                                ; oberste sichtbare Reihe
  top_row    dd ?
  ended      dd ?                                ; 1 = weiter nach unten geht es nicht
  unwrapped  dd ?                                ; 1 = kein Umbruch
  row_height dd ?                                ; Pixel, 0 = noch nicht bestimmt
  baseline   dd ?
  room       dd ?                                ; Platz für den Text, Pixel
  dpi        dd ?                                ; dafür gelten row_height und room
  per_row    dd ?                                ; geschätzte Zeichen je Reihe
  wide       dd ?                                ; breitester gesetzter Abschnitt ohne Umbruch, Pixel
  goal       dd ?                                ; hoch und runter: diese Spalte halten, Pixel, -1 = keine
  tail       dd ?                                ; 1 = der Cursor steht am Ende einer umbrochenen Reihe, nicht am
                                                 ; Anfang der nächsten, beides ist dieselbe Stelle im Text
  tail_next  dd ?                                ; das gilt nach dem nächsten fld_Select
  tail_hit   dd ?                                ; und das wäre es bei der Stelle aus edt_HitRow
  hold       dd ?                                ; 1 = der nächste edt_Update scrollt nicht
  shows      dd ?                                ; 1 = der Cursor ist im Bild
  wheel      dd ?                                ; Reste des Mausrads, siehe win_WheelStep
  side       dd ?
  mouse_y    dd ?                                ; dazu CONTROL.mouse
  turn       dd ?                                ; nächster Platz in keys
  cached     dd ?                                ; Zeichen in allen Layouts
  split      dd ?                                ; 1 = zuletzt hängte EditorAppend Text mit Chr(13) am Ende an
  bar        dq ?                                ; Leisten: senkrecht und waagerecht
  across     dq ?
  layouts    rq EDT_SLOTS                        ; TXTLAYOUT
  keys       rd EDT_SLOTS                        ; Nummer des Abschnitts dazu, -1 = frei
  sizes      rd EDT_SLOTS                        ; und seine Zeichen
ends

struct EDTPART
  start dd ?                                     ; Stelle des ersten Zeichens
  row   dd ?                                     ; Reihen davor
  rows  dd ?                                     ; eigene, mindestens 1
  width dd ?                                     ; -1 = nie gesetzt, rows ist geschätzt; ohne Umbruch die Breite
ends
assert sizeof.EDTPART = 16

; Ein Schritt im Verlauf merkt sich nur den Unterschied: Rückgängig ersetzt length Zeichen ab start durch text
struct EDTSTEP
  next   dq ?
  text   dq ?                                    ; count Zeichen oder 0
  count  dd ?
  start  dd ?
  length dd ?
  caret  dd ?                                    ; danach
  anchor dd ?
         dd ?
ends
assert EDTSTEP.next = FLDSTEP.next & EDTSTEP.text = FLDSTEP.text

struct EDTSPOT
  part dd ?
  row  dd ?                                      ; im Abschnitt
  x    dd ?                                      ; Pixel ab der linken Kante des Texts
ends

; --- Öffentlich ---

; Mehrzeiliges Textfeld mit Bildlaufleisten, meldet AUI::#Event_Change. Es bricht an Wortgrenzen um, siehe
; EditorSetWrap. Die Funktionen für Textfelder gehen auch hier, nur nicht TextFieldSetPassword. Der Text hat
; höchstens 16777216 Zeichen. Jeder Zeilenumbruch darin wird zu einem Zeichen, #LF$, und so liefert ihn auch
; ControlGetText. Tabulatoren bleiben, andere Steuerzeichen fallen weg.
; Ausgabe: Handle, bei Fehler 0
api EditorCreate:i uses rbx rsi, view:i, x:l, y:l, width:l, height:l, text:s
  fastcall ctl_Create,addr edt_class,[view],[x],[y],[width],[height],[text],0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall wgt_Get,rsi
  mov    rbx,rax
  fastcall bar_Create,rbx,0
  mov    [rbx+EDITOR.bar],rax
  test   rax,rax
  jz     .no_bar
  fastcall bar_Create,rbx,1
  mov    [rbx+EDITOR.across],rax
  test   rax,rax
  jz     .no_bar
  fastcall edt_Settle,rbx
  mov    rax,rsi
  ret
.no_bar:
  fastcall obj_Free,rsi
  xor    eax,eax
.failed:
  ret
endp

; Bricht zu lange Zeilen um (on <> 0, so beginnt jeder Editor) oder zeigt sie in einer und lässt dafür
; waagerecht scrollen. Eine Zeile mit mehr als 4096 Zeichen wird auch dann geteilt.
; Ausgabe: 1, bei Fehler 0
api EditorSetWrap:l uses rbx, editor:i, on:l
  fastcall ctl_Get,[editor],CTL_LINES
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  xor    eax,eax
  cmp    [on],0
  sete   al
  cmp    eax,[rbx+EDITOR.unwrapped]
  je     .done
  fastcall fld_Finish,rbx
  fastcall edt_TopText,rbx
  mov    [on],eax
  xor    [rbx+EDITOR.unwrapped],1
  mov    [rbx+FIELD.scroll],0
  fastcall edt_Refit,rbx,[on]
.done:
  mov    eax,1
.failed:
  ret
endp

; Hängt Text an, zum Beispiel eine Zeile an ein Protokoll. Das geht auch bei sehr langem Text schnell.
; Cursor, Auswahl und Rückgängig bleiben, wie sie sind, und ein Ereignis gibt es nicht. War das Ende des Texts
; zu sehen, scrollt der Editor mit. Ein Zeilenende #CRLF$ darf auf zwei Aufrufe verteilt sein.
; Ausgabe: 1, bei Fehler 0
api EditorAppend:l uses rbx rsi rdi r12, editor:i, text:s
  locals
    .hit TXTHIT
  endl
  fastcall ctl_Get,[editor],CTL_LINES
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  cmp    [text],0
  je     .done
  invoke lstrlenW,[text]
  mov    edi,eax
  test   eax,eax
  jz     .done
  cmp    eax,EDT_MAX
  ja     .too_long
  fastcall fld_Finish,rbx
  mov    rax,[text]
  xor    r12d,r12d                               ; r12d = 1: am Ende fehlt vielleicht noch Chr(10)
  cmp    word [rax+rdi*2-2],13
  sete   r12b
  cmp    [rbx+EDITOR.split],0
  je     .whole
  cmp    word [rax],10
  jne    .whole
  add    [text],2                                ; gehört zum Zeilenende, das schon da ist
  dec    edi
  jnz    .whole                                  ; ohne Speicher bleibt split stehen, der Aufruf lässt sich wiederholen
  mov    [rbx+EDITOR.split],0
  jmp    .done
.whole:
  lea    rcx,[rdi*2+2]
  fastcall mem_Alloc,rcx
  mov    rsi,rax                                 ; rsi, edi = bereinigter Text und seine Länge
  test   rax,rax
  jz     .failed
  fastcall edt_Clean,rsi,[text],edi
  mov    edi,eax
  mov    eax,[rbx+FIELD.length]
  mov    dword [editor],eax                      ; hier beginnt er
  mov    eax,[rbx+EDITOR.ended]
  mov    dword [text],eax
  fastcall edt_Replace,rbx,dword [editor],dword [editor],rsi,edi
  mov    edi,eax
  fastcall mem_Free,rsi
  test   edi,edi
  jz     .failed
  mov    [rbx+EDITOR.split],r12d
  cmp    dword [text],0
  je     .no_end
  fastcall edt_ToEnd,rbx
.no_end:
  mov    eax,dword [editor]                      ; Stand der Cursor am Ende, steht er jetzt vielleicht mitten in
  mov    ecx,[rbx+FIELD.caret]                   ; einem Zeichen: ein Akzent kam dazu
  cmp    ecx,eax
  je     .snap
  cmp    [rbx+FIELD.anchor],eax
  jne    .settle
.snap:
  fastcall fld_Locate,rbx,eax,addr .hit
  test   eax,eax
  jz     .settle
  mov    eax,[.hit.start]
  mov    ecx,dword [editor]
  cmp    [rbx+FIELD.caret],ecx
  jne    .anchor
  mov    [rbx+FIELD.caret],eax
.anchor:
  cmp    [rbx+FIELD.anchor],ecx
  jne    .settle
  mov    [rbx+FIELD.anchor],eax
.settle:
  mov    [core_error_ui],AUI_ERROR_NONE          ; Der Text ist da, alles andere lässt sich nachholen
  fastcall edt_Settle,rbx
  fastcall wgt_Invalidate,rbx
  fastcall acc_Note,rbx,ACC_NEW_VALUE
.done:
  mov    eax,1
  ret
.too_long:
  fastcall core_Fail,AUI_ERROR_TEXT_TOO_LONG
.failed:
  xor    eax,eax
  ret
endp

; --- Abschnitte ---

; Sucht den Abschnitt, in dem eine Stelle liegt. Eine Stelle an der Grenze gehört zum hinteren.
; Ausgabe: eax = Nummer, zerstört: flüchtige Register
func edt_PartAt, editor:i, position:l
  mov    r8,[rcx+EDITOR.parts]
  mov    r9d,[rcx+EDITOR.count]                  ; eax <= gesuchte Nummer < r9d
  xor    eax,eax
.next:
  lea    r10d,[rax+r9]
  shr    r10d,1
  cmp    r10d,eax
  je     .done
  mov    r11,r10
  shl    r11,4
  cmp    [r8+r11+EDTPART.start],edx
  ja     .before
  mov    eax,r10d
  jmp    .next
.before:
  mov    r9d,r10d
  jmp    .next
.done:
  ret
endp

; Ebenso den Abschnitt mit einer Reihe, gezählt ab Anfang des Texts. Vorher edt_Sum aufrufen.
func edt_PartOfRow, editor:i, row:l
  mov    r8,[rcx+EDITOR.parts]
  mov    r9d,[rcx+EDITOR.count]
  xor    eax,eax
.next:
  lea    r10d,[rax+r9]
  shr    r10d,1
  cmp    r10d,eax
  je     .done
  mov    r11,r10
  shl    r11,4
  cmp    [r8+r11+EDTPART.row],edx
  ja     .before
  mov    eax,r10d
  jmp    .next
.before:
  mov    r9d,r10d
  jmp    .next
.done:
  ret
endp

; Ausgabe: rax = EDTPART, zerstört: rdx
func edt_Part, editor:i, part:l
  mov    eax,edx
  shl    rax,4
  add    rax,[rcx+EDITOR.parts]
  ret
endp

; Wo beginnt und endet ein Abschnitt?
; Ausgabe: eax = Anfang, edx = Ende ohne Zeilenvorschub, r8d = Anfang des nächsten, zerstört: r9, r10
func edt_Bounds, editor:i, part:l
  mov    r9d,edx
  shl    r9,4
  add    r9,[rcx+EDITOR.parts]
  mov    eax,[r9+EDTPART.start]
  mov    r8d,[r9+sizeof.EDTPART+EDTPART.start]
  mov    edx,r8d
  cmp    edx,eax
  je     .done
  mov    r10,[rcx+CONTROL.text]
  cmp    word [r10+rdx*2-2],10
  jne    .done
  dec    edx
.done:
  ret
endp

; Rechnet EDTPART.row nach, wo es veraltet ist. Zerstört: flüchtige Register
func edt_Sum, editor:i
  mov    edx,[rcx+EDITOR.sum]
  mov    eax,[rcx+EDITOR.count]
  cmp    edx,eax
  ja     .done
  mov    r8d,edx
  shl    r8,4
  add    r8,[rcx+EDITOR.parts]
  xor    r9d,r9d
  test   edx,edx
  jz     .next
  mov    r9d,[r8-sizeof.EDTPART+EDTPART.row]
  add    r9d,[r8-sizeof.EDTPART+EDTPART.rows]
.next:
  mov    [r8+EDTPART.row],r9d
  add    r9d,[r8+EDTPART.rows]
  add    r8,sizeof.EDTPART
  inc    edx
  cmp    edx,eax
  jbe    .next
  mov    [rcx+EDITOR.sum],edx
.done:
  ret
endp

; Schätzt, wie viele Reihen so viele Zeichen brauchen.
; Ausgabe: eax, zerstört: rdx
func edt_Guess, editor:i, length:l
  mov    eax,1
  cmp    [rcx+EDITOR.unwrapped],0
  jne    .done
  test   edx,edx
  jz     .done
  mov    eax,edx
  dec    eax
  xor    edx,edx
  div    [rcx+EDITOR.per_row]
  inc    eax
.done:
  ret
endp

; Wo endet der Abschnitt, der bei start beginnt? Hinter dem nächsten Zeilenvorschub. Kommt so bald keiner,
; hinter der letzten Lücke auf den letzten EDT_SEEK von EDT_PIECE Zeichen, und gibt es dort keine, zwischen zwei
; Zeichen. Das Ergebnis hängt nur vom Text ab start ab.
; Eingabe: length = Länge des ganzen Texts
; Ausgabe: eax = Anfang des nächsten Abschnitts oder length, zerstört: flüchtige Register
func edt_Cut uses rbx rsi rdi, text:i, start:l, length:l
  mov    rdi,[text]
  mov    eax,[start]
  lea    rdi,[rdi+rax*2]
  mov    edx,[length]
  sub    edx,eax                                 ; edx = Zeichen bis zum Ende
  mov    ecx,EDT_PIECE
  cmp    ecx,edx
  cmova  ecx,edx
  mov    esi,ecx
  test   ecx,ecx
  jz     .rest
  mov    eax,10
  repne  scasw
  jne    .long
  mov    eax,esi
  sub    eax,ecx
  add    eax,[start]
  ret
.long:
  cmp    esi,edx
  je     .rest
  cmp    word [rdi],10                           ; gerade noch
  jne    .search
  mov    eax,[start]
  add    eax,EDT_PIECE+1
  ret
.rest:
  mov    eax,[length]
  ret
.search:
  mov    rsi,rdi
  mov    ebx,EDT_SEEK
.gap:
  movzx  eax,word [rsi-2]
  cmp    eax,' '
  je     .check
  cmp    eax,9
  jne    .no_gap
.check:
  fastcall edt_Joins,rsi                         ; ein Akzent hinter dem Leerzeichen gehört zu ihm
  test   eax,eax
  jz     .found
.no_gap:
  sub    rsi,2
  dec    ebx
  jnz    .gap
  mov    rsi,rdi
  mov    ebx,EDT_SEEK
.char:
  fastcall edt_Joins,rsi
  test   eax,eax
  jz     .found
  sub    rsi,2
  dec    ebx
  jnz    .char
  mov    rsi,rdi                                 ; kein Text, sondern etwas Ausgedachtes
.found:
  mov    rax,rsi
  sub    rax,[text]
  shr    rax,1
  ret
endp

; Gehört das Zeichen bei place wohl zu dem davor? Genau wüsste es DirectWrite, aber hier geht es nur darum,
; wo sich ein Absatz ohne jede Lücke teilen lässt.
; Ausgabe: eax = 0 oder nicht 0, zerstört: flüchtige Register
func edt_Joins, place:i
  locals
    .type dd ?
  endl
  movzx  eax,word [rcx]
  cmp    word [rcx-2],TXT_JOINER
  je     .joined
  cmp    eax,300h                                ; davor gibt es keine solchen Zeichen
  jb     .free
  cmp    eax,TXT_JOINER
  je     .joined
  lea    edx,[rax-0FE00h]                        ; wählt eine Form des Zeichens davor
  cmp    edx,0Fh
  jbe    .joined
  lea    edx,[rax-1160h]                         ; Teile koreanischer Silben
  cmp    edx,11FFh-1160h
  jbe    .joined
  mov    edx,eax
  and    edx,0FC00h
  cmp    edx,0DC00h                              ; zweite Hälfte
  je     .joined
  cmp    eax,0DB40h                              ; unsichtbare Zusätze außerhalb der ersten Ebene
  je     .joined
  cmp    eax,0D83Ch
  jne    .type_of
  movzx  eax,word [rcx+2]
  lea    edx,[rax-0DFFBh]                        ; Hautfarben
  cmp    edx,0DFFFh-0DFFBh
  jbe    .joined
  lea    edx,[rax-0DDE6h]                        ; Buchstaben für Flaggen, je zwei gehören zusammen
  cmp    edx,0DDFFh-0DDE6h
  ja     .free
.joined:
  mov    eax,1
  ret
.type_of:
  mov    [.type],0
  mov    rdx,rcx
  invoke GetStringTypeW,CT_CTYPE3,rdx,1,addr .type
  mov    eax,[.type]
  and    eax,C3_NONSPACING+C3_VOWELMARK
  ret
.free:
  xor    eax,eax
  ret
endp

; Trägt Abschnitte ein, sie gelten danach als nie gesetzt. Der erste muss schon wissen, wo er beginnt.
; Zerstört: flüchtige Register
func edt_Fill uses rbx rsi rdi r12, editor:i, first:l, count:l
  mov    rbx,[editor]
  fastcall edt_Part,rbx,[first]
  mov    rsi,rax
  mov    edi,[rsi+EDTPART.start]
  mov    r12d,[count]
.next:
  dec    r12d
  js     .done
  mov    [rsi+EDTPART.start],edi
  mov    [rsi+EDTPART.width],-1
  fastcall edt_Cut,[rbx+CONTROL.text],edi,[rbx+FIELD.length]
  mov    edx,eax
  sub    edx,edi
  mov    edi,eax
  fastcall edt_Guess,rbx,rdx
  mov    [rsi+EDTPART.rows],eax
  add    rsi,sizeof.EDTPART
  jmp    .next
.done:
  ret
endp

; --- Gesetzte Abschnitte ---

; Bestimmt, wie hoch eine Reihe ist.
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func edt_Start uses rbx, editor:i
  mov    rbx,[editor]
  cmp    [rbx+EDITOR.row_height],0
  jne    .ready
  mov    rcx,[rbx+WIDGET.view]
  mov    eax,[rcx+VIEW.dpi]
  mov    [rbx+EDITOR.dpi],eax
  fastcall ctl_FontOf,rbx
  test   rax,rax
  jz     .failed
  fastcall txt_RowHeight,rax,addr rbx+EDITOR.baseline
  test   eax,eax
  jz     .failed
  mov    [rbx+EDITOR.row_height],eax
  fastcall edt_Room,rbx
  mov    [rbx+EDITOR.room],eax
  lea    eax,[rax*5]                             ; ein Zeichen ist im Mittel 0,4 mal so breit wie hoch
  mov    ecx,[rbx+EDITOR.row_height]
  add    ecx,ecx
  xor    edx,edx
  div    ecx
  cmp    eax,1
  adc    eax,0
  mov    [rbx+EDITOR.per_row],eax
.ready:
  mov    eax,1
.failed:
  ret
endp

; Ausgabe: eax = Breite für den Text in Pixeln, mindestens 1, zerstört: flüchtige Register
func edt_Room uses rbx rsi, editor:i
  mov    rbx,[editor]
  fastcall fld_Px,rbx,FLD_INSET
  mov    esi,eax
  fastcall ctl_Px,rbx,EDT_RIGHT
  add    esi,eax
  mov    eax,[rbx+WIDGET.rect.right]
  sub    eax,[rbx+WIDGET.rect.left]
  sub    eax,esi
  mov    ecx,1
  cmp    eax,ecx
  cmovl  eax,ecx
  ret
endp

; Braucht der Text die waagerechte Leiste?
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func edt_IsWide, editor:i
  xor    eax,eax
  cmp    [rcx+EDITOR.unwrapped],0
  je     .done
  fastcall ctl_Px,rcx,EDT_CARET
  mov    rcx,[editor]
  add    eax,[rcx+EDITOR.wide]
  cmp    eax,[rcx+EDITOR.room]
  setg   al
  movzx  eax,al
.done:
  ret
endp

; Ausgabe: eax = Zahl der Reihen, die ganz ins Bild passen, mindestens 1, auch wenn ihre Höhe gerade unbekannt ist;
;          zerstört: flüchtige Register
func edt_Page uses rbx rsi, editor:i
  mov    rbx,[editor]
  mov    esi,[rbx+WIDGET.rect.bottom]
  sub    esi,[rbx+WIDGET.rect.top]
  fastcall fld_Px,rbx,2*EDT_TOP
  sub    esi,eax
  fastcall edt_IsWide,rbx
  test   eax,eax
  jz     .no_bar
  mov    edx,BAR_WIDTH-EDT_TOP/2                 ; der Abstand nach unten zählt zum Teil schon dazu
  mov    eax,BAR_WIDTH
  test   [rbx+FIELD.flags],FLD_BARE
  cmovnz edx,eax
  fastcall ctl_Px,rbx,edx
  sub    esi,eax
.no_bar:
  mov    eax,1
  mov    ecx,[rbx+EDITOR.row_height]
  test   ecx,ecx
  jz     .done
  cmp    esi,ecx
  jl     .done
  mov    eax,esi
  xor    edx,edx
  div    ecx
.done:
  ret
endp

; Ausgabe: rax = TXTLAYOUT eines Abschnitts, wenn es ihn gerade gibt, sonst 0, zerstört: rcx, rdx, r8
func edt_Find uses rdi, editor:i, part:l
  mov    r8,rcx
  lea    rdi,[rcx+EDITOR.keys]
  mov    eax,edx
  mov    ecx,EDT_SLOTS
  repne  scasd
  jne    .none
  mov    edx,EDT_SLOTS-1
  sub    edx,ecx
  mov    rax,[r8+rdx*8+EDITOR.layouts]
  ret
.none:
  xor    eax,eax
  ret
endp

; Gibt einen Platz frei. Zerstört: flüchtige Register
func edt_DropSlot, editor:i, slot:l
  mov    edx,edx
  cmp    [rcx+rdx*4+EDITOR.keys],-1
  je     .done
  mov    [rcx+rdx*4+EDITOR.keys],-1
  mov    eax,[rcx+rdx*4+EDITOR.sizes]
  sub    [rcx+EDITOR.cached],eax
  xor    eax,eax
  xchg   rax,[rcx+rdx*8+EDITOR.layouts]
  fastcall txt_LayoutFree,rax
.done:
  ret
endp

; Gibt alle frei. Zerstört: flüchtige Register
func edt_DropAll uses rsi, editor:i
  xor    esi,esi
.next:
  fastcall edt_DropSlot,[editor],esi
  inc    esi
  cmp    esi,EDT_SLOTS
  jb     .next
  ret
endp

; Ein Abschnitt sieht anders aus, ohne dass sich der Text geändert hat. Zerstört: flüchtige Register
func edt_Drop uses rsi, editor:i, part:l
  fastcall edt_Part,rcx,rdx
  mov    [rax+EDTPART.width],-1
  xor    esi,esi
  mov    rcx,[editor]
  mov    eax,[part]
.next:
  cmp    [rcx+rsi*4+EDITOR.keys],eax
  je     .found
  inc    esi
  cmp    esi,EDT_SLOTS
  jb     .next
  ret
.found:
  fastcall edt_DropSlot,rcx,esi
  ret
endp

; Steht die laufende Eingabe der Eingabemethode in diesem Abschnitt?
; Ausgabe: eax = Stelle des Cursors im Abschnitt, sonst -1, zerstört: flüchtige Register
func edt_ShownIn uses rbx, editor:i, part:l
  mov    rbx,[editor]
  cmp    [rbx+CONTROL.shown],0
  je     .no
  fastcall edt_PartAt,rbx,[rbx+FIELD.caret]
  cmp    eax,[part]
  jne    .no
  fastcall edt_Part,rbx,rax
  mov    ecx,[rax+EDTPART.start]
  mov    eax,[rbx+FIELD.caret]
  sub    eax,ecx
  ret
.no:
  mov    eax,-1
  ret
endp

; Setzt einen Abschnitt oder holt ihn aus dem Speicher. Danach steht fest, wie viele Reihen er hat. Das Ergebnis
; gilt nur bis zum nächsten Aufruf.
; Ausgabe: rax = TXTLAYOUT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func edt_Layout uses rbx rsi rdi r12 r13 r14 r15, editor:i, part:l
  locals
    .size TXTSIZE
    .copy dq ?
    .font dq ?
  endl
  mov    rbx,[editor]
  fastcall edt_Find,rbx,[part]
  test   rax,rax
  jnz    .done
  xor    r12d,r12d                               ; r12 = TXTLAYOUT
  mov    [.copy],0
  fastcall edt_Start,rbx
  test   eax,eax
  jz     .failed
  fastcall ctl_FontOf,rbx
  mov    [.font],rax
  test   rax,rax
  jz     .failed
  fastcall edt_Bounds,rbx,[part]
  mov    r13,[rbx+CONTROL.text]
  lea    r13,[r13+rax*2]                         ; r13, r14d = Text und Länge
  mov    r14d,edx
  sub    r14d,eax
  fastcall edt_ShownIn,rbx,[part]
  test   eax,eax
  js     .plain
  mov    r15d,eax
  mov    ecx,[rbx+FIELD.ime_length]
  add    ecx,r14d
  lea    rcx,[rcx*2+2]
  fastcall mem_Alloc,rcx
  mov    [.copy],rax
  test   rax,rax
  jz     .failed
  mov    rdi,rax
  mov    rsi,r13
  mov    ecx,r15d
  rep    movsw
  mov    rdx,rsi
  mov    rsi,[rbx+CONTROL.shown]
  mov    ecx,[rbx+FIELD.ime_length]
  rep    movsw
  mov    rsi,rdx
  mov    ecx,r14d
  sub    ecx,r15d
  rep    movsw
  mov    r13,[.copy]
  add    r14d,[rbx+FIELD.ime_length]
.plain:
  mov    r8d,[rbx+EDITOR.room]
  mov    eax,TXT_LEFT+TXT_TOP+TXT_WRAP
  cmp    [rbx+EDITOR.unwrapped],0
  je     .create
  mov    r8d,EDT_WIDE
  mov    eax,TXT_LEFT+TXT_TOP
.create:
  mov    r10d,eax
  fastcall txt_LayoutPart,[.font],r13,r8d,0,r10d,r14d
  mov    r12,rax
  test   rax,rax
  jz     .failed
  fastcall txt_SetRows,r12,[rbx+EDITOR.row_height],[rbx+EDITOR.baseline]
  test   eax,eax
  jz     .failed
  fastcall txt_Measure,r12,addr .size
  test   eax,eax
  jz     .failed

  mov    esi,[rbx+EDITOR.turn]                   ; der älteste Platz
  lea    eax,[rsi+1]
  and    eax,EDT_SLOTS-1
  mov    [rbx+EDITOR.turn],eax
  fastcall edt_DropSlot,rbx,esi
  mov    edi,esi
.older:                                          ; und weitere, wenn es sonst zu viel wird
  mov    eax,[rbx+EDITOR.cached]
  add    eax,r14d
  cmp    eax,EDT_CACHED
  jbe    .store
  inc    edi
  and    edi,EDT_SLOTS-1
  cmp    edi,esi
  je     .store
  fastcall edt_DropSlot,rbx,edi
  jmp    .older
.store:
  mov    eax,[part]
  mov    [rbx+rsi*4+EDITOR.keys],eax
  mov    [rbx+rsi*4+EDITOR.sizes],r14d
  mov    [rbx+rsi*8+EDITOR.layouts],r12
  add    [rbx+EDITOR.cached],r14d

  xor    ecx,ecx
  cmp    [rbx+EDITOR.unwrapped],0
  cmovne ecx,[.size.width]
  mov    r9d,ecx
  fastcall edt_Known,rbx,[part],[.size.lines],r9d
  fastcall mem_Free,[.copy]
  mov    rax,r12
.done:
  ret
.failed:
  fastcall mem_Free,[.copy]
  fastcall txt_LayoutFree,r12
  xor    eax,eax
  ret
endp

; Merkt sich, wie groß ein Abschnitt wirklich ist. Zerstört: flüchtige Register
func edt_Known, editor:i, part:l, rows:l, width:l
  mov    eax,edx
  shl    rax,4
  add    rax,[rcx+EDITOR.parts]
  mov    [rax+EDTPART.width],r9d
  cmp    r9d,[rcx+EDITOR.wide]
  jle    .rows
  mov    [rcx+EDITOR.wide],r9d
.rows:
  cmp    r8d,[rax+EDTPART.rows]
  je     .done
  mov    [rax+EDTPART.rows],r8d
  inc    edx
  cmp    edx,[rcx+EDITOR.sum]
  jae    .done
  mov    [rcx+EDITOR.sum],edx
.done:
  ret
endp

; Sorgt dafür, dass die Reihen eines Abschnitts gezählt sind, und nicht geschätzt.
; Ausgabe: eax = Zahl der Reihen, bei einem Fehler doch geschätzt, zerstört: flüchtige Register
func edt_Rows uses rbx, editor:i, part:l
  mov    rbx,[editor]
  fastcall edt_Part,rbx,rdx
  cmp    [rax+EDTPART.width],0
  jge    .ready
  fastcall edt_Bounds,rbx,[part]
  cmp    eax,edx
  jne    .create
  fastcall edt_ShownIn,rbx,[part]
  test   eax,eax
  jns    .create
  fastcall edt_Known,rbx,[part],1,0              ; leere Zeilen gibt es oft
  jmp    .ready
.create:
  fastcall edt_Layout,rbx,[part]
.ready:
  fastcall edt_Part,rbx,[part]
  mov    eax,[rax+EDTPART.rows]
  ret
endp

; --- Reihen ---

; Geht von einer Reihe aus nach unten oder mit negativem delta nach oben, höchstens bis zum Rand.
; Ausgabe: eax = Abschnitt, edx = Reihe darin, zerstört: flüchtige Register
func edt_Walk uses rbx rsi rdi, editor:i, part:l, row:l, delta:l
  mov    rbx,[editor]
  mov    esi,[part]
  mov    edi,[row]
  add    edi,[delta]
.up:
  test   edi,edi
  jns    .down
  test   esi,esi
  jz     .first
  dec    esi
  fastcall edt_Rows,rbx,esi
  add    edi,eax
  jmp    .up
.first:
  xor    edi,edi
.down:
  fastcall edt_Rows,rbx,esi
  cmp    edi,eax
  jb     .done
  lea    ecx,[rsi+1]
  cmp    ecx,[rbx+EDITOR.count]
  jae    .last
  sub    edi,eax
  inc    esi
  jmp    .down
.last:
  lea    edi,[rax-1]
.done:
  mov    eax,esi
  mov    edx,edi
  ret
endp

; Vergleicht die oberste sichtbare Reihe mit einer anderen.
; Ausgabe: eax < 0, wenn sie davor liegt, 0, wenn es dieselbe ist, sonst eax > 0, zerstört: nichts weiter
func edt_CompareTop, editor:i, part:l, row:l
  mov    eax,[rcx+EDITOR.top_part]
  sub    eax,edx
  jnz    .done
  mov    eax,[rcx+EDITOR.top_row]
  sub    eax,r8d
.done:
  ret
endp

; Lässt oben die erste Zeile stehen, wenn der Text kürzer als das Bild ist, und sonst unten keine Lücke.
; Ausgabe: eax = 1, wenn sich die oberste Reihe dabei geändert hat, zerstört: flüchtige Register
func edt_Limit uses rbx rsi rdi, editor:i
  mov    rbx,[editor]
  xor    esi,esi
  fastcall edt_Rows,rbx,[rbx+EDITOR.top_part]
  cmp    [rbx+EDITOR.top_row],eax
  jb     .inside
  dec    eax
  mov    [rbx+EDITOR.top_row],eax
  inc    esi
.inside:
  fastcall edt_Page,rbx
  mov    edi,1
  sub    edi,eax
  mov    eax,[rbx+EDITOR.count]
  dec    eax
  mov    dword [editor],eax
  fastcall edt_Rows,rbx,eax
  lea    r8d,[rax-1]
  fastcall edt_Walk,rbx,dword [editor],r8d,edi
  mov    [rbx+EDITOR.ended],1
  mov    r8d,edx
  mov    edx,eax
  fastcall edt_CompareTop,rbx,rdx,r8
  test   eax,eax
  jz     .done
  jg     .move
  mov    [rbx+EDITOR.ended],0
  jmp    .done
.move:
  mov    [rbx+EDITOR.top_part],edx
  mov    [rbx+EDITOR.top_row],r8d
  mov    esi,1
.done:
  mov    eax,esi
  ret
endp

; Stellt alles auf den Text ein: misst, was zu sehen ist, dann Leisten und Cursor. Gezeichnet wird nichts. Scheitert
; das, ist es kein Fehler der Funktion, die den Text geändert hat.
; Ausgabe: eax = 1, wenn dabei gescrollt wurde, zerstört: flüchtige Register
func edt_Settle uses rbx rsi rdi r12 r13, editor:i
  mov    rbx,[editor]
  mov    eax,[core_error_ui]
  mov    dword [editor],eax
  xor    r12d,r12d                               ; r12d = Ergebnis
  cmp    [rbx+EDITOR.across],0
  je     .done                                   ; wird gerade angelegt oder freigegeben
  fastcall edt_Start,rbx
  test   eax,eax
  jz     .done
  mov    esi,[rbx+EDITOR.top_part]
  fastcall edt_Page,rbx
  lea    edi,[rax+1]                             ; eine ist unten vielleicht angeschnitten
  add    edi,[rbx+EDITOR.top_row]
  cmp    [rbx+FIELD.length],EDT_EXACT
  ja     .visible
  cmp    [rbx+EDITOR.count],EDT_SLOTS
  ja     .visible
  xor    esi,esi
  mov    edi,7FFFFFFFh
.visible:
  cmp    esi,[rbx+EDITOR.count]
  jae    .measured
  fastcall edt_Rows,rbx,esi
  inc    esi
  sub    edi,eax
  jg     .visible
.measured:
  fastcall edt_Limit,rbx
  mov    r12d,eax

  xor    edi,edi                                 ; edi, esi = Breite des Texts und größte Verschiebung
  cmp    [rbx+EDITOR.unwrapped],0
  je     .no_width
  fastcall ctl_Px,rbx,EDT_CARET
  mov    edi,eax
  add    edi,[rbx+EDITOR.wide]
.no_width:
  mov    esi,edi
  sub    esi,[rbx+EDITOR.room]
  mov    eax,0
  cmovs  esi,eax
  cmp    [rbx+FIELD.scroll],esi
  jle    .bars
  mov    [rbx+FIELD.scroll],esi
  mov    r12d,1
.bars:
  xor    r8d,r8d
  mov    eax,BAR_WIDTH
  test   esi,esi
  cmovnz r8d,eax
  fastcall bar_Place,[rbx+EDITOR.bar],0,r8d
  fastcall bar_Place,[rbx+EDITOR.across],0,BAR_WIDTH
  fastcall bar_Set,[rbx+EDITOR.across],edi,[rbx+EDITOR.room],[rbx+FIELD.scroll]
  fastcall edt_Sum,rbx
  fastcall edt_Page,rbx
  mov    r13d,eax
  fastcall edt_Part,rbx,[rbx+EDITOR.top_part]
  mov    esi,[rax+EDTPART.row]
  add    esi,[rbx+EDITOR.top_row]
  fastcall edt_Part,rbx,[rbx+EDITOR.count]
  mov    edx,[rax+EDTPART.row]
  fastcall bar_Set,[rbx+EDITOR.bar],edx,r13d,esi
  fastcall edt_PlaceCaret,rbx
.done:
  mov    eax,dword [editor]
  mov    [core_error_ui],eax
  mov    eax,r12d
  ret
endp

; Wo steht der Cursor? Eingabe: spot = EDTSPOT
; Ausgabe: eax = 1, bei Fehler 0, dann gilt die erste Reihe seines Abschnitts, zerstört: flüchtige Register
func edt_Spot uses rbx rsi rdi r12, editor:i, spot:i
  locals
    .hit TXTHIT
  endl
  mov    rbx,[editor]
  mov    rdi,[spot]
  xor    r12d,r12d                               ; r12d = 1: hinter dem Zeichen davor
  fastcall edt_PartAt,rbx,[rbx+FIELD.caret]
  mov    [rdi+EDTSPOT.part],eax
  mov    [rdi+EDTSPOT.row],0
  mov    [rdi+EDTSPOT.x],0
  fastcall edt_Part,rbx,rax
  mov    esi,[rbx+FIELD.caret]
  sub    esi,[rax+EDTPART.start]                 ; esi = Stelle im Abschnitt
  cmp    [rbx+CONTROL.shown],0
  je     .no_input
  add    esi,[rbx+FIELD.ime_caret]
  jmp    .layout
.no_input:
  cmp    [rbx+EDITOR.tail],0
  je     .layout
  cmp    [rbx+FIELD.caret],0
  je     .layout
  inc    r12d
  dec    esi
  jns    .layout                                 ; sonst steht er am Ende des Abschnitts davor
  mov    esi,[rax+EDTPART.start]
  sub    esi,[rax-sizeof.EDTPART+EDTPART.start]
  dec    esi
  dec    [rdi+EDTSPOT.part]
.layout:
  fastcall edt_Layout,rbx,[rdi+EDTSPOT.part]
  test   rax,rax
  jz     .failed
  fastcall txt_HitPosition,rax,esi,addr .hit,r12d
  test   eax,eax
  jz     .failed
  mov    eax,[.hit.top]
  xor    edx,edx
  div    [rbx+EDITOR.row_height]
  mov    [rdi+EDTSPOT.row],eax
  mov    eax,[.hit.x]                            ; Leerzeichen am Ende einer Reihe ragen hinaus
  cmp    [rbx+EDITOR.unwrapped],0
  jne    .store
  cmp    eax,[rbx+EDITOR.room]
  cmovg  eax,[rbx+EDITOR.room]
.store:
  mov    [rdi+EDTSPOT.x],eax
  mov    eax,1
.failed:
  ret
endp

; Rechnet aus, wo der Cursor im Fenster steht, und setzt ihn dorthin. Zerstört: flüchtige Register
func edt_PlaceCaret uses rbx, editor:i
  mov    rbx,[editor]
  fastcall edt_CaretBox,rbx
  mov    [rbx+EDITOR.shows],ecx
  mov    [rbx+FIELD.caret_x],eax
  mov    [rbx+FIELD.caret_top],edx
  add    edx,[rbx+EDITOR.row_height]
  mov    [rbx+FIELD.caret_bottom],edx
  fastcall fld_PlaceCaret,rbx
  ret
endp

; Begrenzt eine Höhe auf die ganz sichtbaren Reihen.
; Eingabe und Ausgabe (eax): Pixel der View, zerstört: flüchtige Register
func edt_Inside uses rbx rsi, editor:i, y:l
  mov    rbx,[editor]
  fastcall edt_Start,rbx
  test   eax,eax
  jz     .done
  fastcall fld_Px,rbx,EDT_TOP
  mov    esi,eax
  add    esi,[rbx+WIDGET.rect.top]
  cmp    [y],esi
  jge    .bottom
  mov    [y],esi
.bottom:
  fastcall edt_Page,rbx
  imul   eax,[rbx+EDITOR.row_height]
  lea    eax,[rax+rsi-1]
  cmp    eax,esi
  cmovl  eax,esi
  cmp    [y],eax
  jle    .done
  mov    [y],eax
.done:
  mov    eax,[y]
  ret
endp

; Der Strich an einer Stelle des Texts, die zuletzt edt_Hit gefunden hat, siehe drag.inc.
; Eingabe: box = RECT, gesetzt werden left, top und bottom, zerstört: flüchtige Register
func edt_LineFor uses rbx rsi rdi, editor:i, position:l, box:i
  mov    rbx,[editor]
  mov    esi,[rbx+FIELD.caret]
  mov    edi,[rbx+EDITOR.tail]
  mov    [rbx+FIELD.caret],edx
  mov    eax,[rbx+EDITOR.tail_hit]
  mov    [rbx+EDITOR.tail],eax
  fastcall edt_CaretBox,rbx
  mov    [rbx+FIELD.caret],esi
  mov    [rbx+EDITOR.tail],edi
  mov    r8,[box]
  mov    [r8+RECT.left],eax
  mov    [r8+RECT.top],edx
  add    edx,[rbx+EDITOR.row_height]
  mov    [r8+RECT.bottom],edx
  ret
endp

; Lage des Cursors in Pixeln der View.
; Ausgabe: eax = x, edx = Oberkante, FLD_AWAY, wenn er nicht zu sehen ist, ecx = 1, wenn doch, sonst 0
; Zerstört: flüchtige Register
func edt_CaretBox uses rbx rsi rdi r12, editor:i
  locals
    .spot  EDTSPOT
    .shows dd ?
  endl
  mov    rbx,[editor]
  mov    [.shows],0
  mov    r12d,FLD_AWAY                           ; r12d = Oberkante, solange er nicht zu sehen ist
  fastcall edt_Spot,rbx,addr .spot
  fastcall edt_Page,rbx
  mov    esi,eax
  mov    eax,[.spot.part]
  mov    edi,[.spot.row]                         ; edi = Reihen unter der obersten
  sub    edi,[rbx+EDITOR.top_row]
  mov    ecx,[rbx+EDITOR.top_part]
  sub    eax,ecx
  js     .place
  mov    edx,ecx
  shl    rdx,4
  add    rdx,[rbx+EDITOR.parts]
.next:
  dec    eax
  js     .rows
  add    edi,[rdx+EDTPART.rows]
  add    rdx,sizeof.EDTPART
  cmp    edi,esi
  jl     .next
.rows:
  cmp    edi,esi
  jae    .place                                  ; davor oder dahinter
  fastcall ctl_Px,rbx,EDT_CARET
  mov    ecx,[.spot.x]
  sub    ecx,[rbx+FIELD.scroll]
  js     .place
  add    eax,ecx
  cmp    [rbx+EDITOR.unwrapped],0
  je     .inside
  cmp    eax,[rbx+EDITOR.room]
  jg     .place
.inside:
  mov    [.shows],1
  fastcall fld_Px,rbx,EDT_TOP
  mov    r12d,edi
  imul   r12d,[rbx+EDITOR.row_height]
  add    r12d,eax
  add    r12d,[rbx+WIDGET.rect.top]
.place:
  fastcall fld_Px,rbx,FLD_INSET
  add    eax,[.spot.x]
  sub    eax,[rbx+FIELD.scroll]
  add    eax,[rbx+WIDGET.rect.left]
  mov    edx,r12d
  mov    ecx,[.shows]
  ret
endp

; Scrollt so wenig wie möglich, bis der Cursor zu sehen ist.
; Ausgabe: eax = 1, wenn gescrollt wurde, zerstört: flüchtige Register
func edt_Reveal uses rbx rsi rdi, editor:i
  locals
    .spot EDTSPOT
  endl
  mov    rbx,[editor]
  xor    esi,esi
  fastcall edt_Spot,rbx,addr .spot
  test   eax,eax
  jz     .done
  fastcall edt_CompareTop,rbx,[.spot.part],[.spot.row]
  test   eax,eax
  jle    .below
  mov    edx,[.spot.part]
  mov    r8d,[.spot.row]
  jmp    .move
.below:
  fastcall edt_Page,rbx
  mov    r9d,1
  sub    r9d,eax
  fastcall edt_Walk,rbx,[.spot.part],[.spot.row],r9d
  mov    r8d,edx
  mov    edx,eax
  fastcall edt_CompareTop,rbx,rdx,r8
  test   eax,eax
  jns    .across
.move:
  mov    [rbx+EDITOR.top_part],edx
  mov    [rbx+EDITOR.top_row],r8d
  inc    esi
.across:
  cmp    [rbx+EDITOR.unwrapped],0
  je     .done
  fastcall ctl_Px,rbx,EDT_CARET
  add    eax,[.spot.x]
  sub    eax,[rbx+EDITOR.room]                   ; so weit muss der Text mindestens verschoben sein
  mov    edx,[rbx+FIELD.scroll]
  cmp    edx,eax
  cmovl  edx,eax
  mov    eax,[.spot.x]
  cmp    edx,eax
  cmovg  edx,eax
  cmp    edx,[rbx+FIELD.scroll]
  je     .done
  mov    [rbx+FIELD.scroll],edx
  mov    esi,1
.done:
  mov    eax,esi
  ret
endp

; Wie fld_Update: Text, Cursor oder Auswahl haben sich geändert. Zerstört: flüchtige Register
func edt_Update uses rbx rsi, editor:i, repaint:l
  mov    rbx,[editor]
  mov    esi,[core_error_ui]
  cmp    [rbx+EDITOR.across],0
  je     .done
  fastcall edt_Start,rbx
  test   eax,eax
  jz     .done
  cmp    [rbx+EDITOR.hold],0
  jne    .settle
  fastcall edt_Reveal,rbx
  or     [repaint],eax
  fastcall edt_Settle,rbx
  or     [repaint],eax
  fastcall edt_Reveal,rbx                        ; die waagerechte Leiste ist vielleicht erst jetzt da
  test   eax,eax
  jz     .placed
  or     [repaint],eax
.settle:
  mov    [rbx+EDITOR.hold],0
  fastcall edt_Settle,rbx
  or     [repaint],eax
.placed:
  cmp    [repaint],0
  je     .done
  fastcall wgt_Invalidate,rbx
.done:
  mov    [core_error_ui],esi
  ret
endp

; Ist ein Editor mit dem Fokus höher als der Scrollbereich, in dem er liegt, soll dort die Reihe mit dem Cursor zu
; sehen sein.
; Ausgabe: rax, rdx = ihre Kanten ab seiner Oberkante, logisch, edx = 0: das gilt hier nicht
; Zerstört: flüchtige Register
func edt_CaretRow uses rbx rsi, widget:i
  mov    rbx,[widget]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .none
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .none
  cmp    [rbx+EDITOR.shows],0
  je     .none
  fastcall scr_Room,[rbx+WIDGET.area],1
  cmp    [rbx+WIDGET.height],eax
  jle    .none
  mov    ecx,[rbx+FIELD.caret_top]
  sub    ecx,[rbx+WIDGET.rect.top]
  fastcall pop_Unscale,rcx,[rbx+EDITOR.dpi]
  mov    esi,eax
  mov    ecx,[rbx+FIELD.caret_bottom]
  sub    ecx,[rbx+WIDGET.rect.top]
  fastcall pop_Unscale,rcx,[rbx+EDITOR.dpi]
  lea    edx,[rax+1]
  mov    eax,esi
  ret
.none:
  xor    edx,edx
  ret
endp

; --- Lage und Größe ---

; Ausgabe: eax = Stelle des ersten Zeichens in der obersten Reihe, zur Not in ihrem Abschnitt, ohne Fehlercode;
;          zerstört: flüchtige Register
func edt_TopText uses rbx, editor:i
  locals
    .start dd ?
    .stop  dd ?
  endl
  mov    rbx,[editor]
  mov    eax,[core_error_ui]
  mov    dword [editor],eax
  mov    [.start],0
  cmp    [rbx+EDITOR.top_row],0
  je     .done
  fastcall edt_Find,rbx,[rbx+EDITOR.top_part]    ; neu gesetzt wäre er vielleicht schon anders umbrochen
  test   rax,rax
  jz     .done
  fastcall txt_Row,rax,[rbx+EDITOR.top_row],addr .start,addr .stop
.done:
  mov    eax,dword [editor]
  mov    [core_error_ui],eax
  fastcall edt_Part,rbx,[rbx+EDITOR.top_part]
  mov    eax,[rax+EDTPART.start]
  add    eax,[.start]
  ret
endp

; Breite, DPI oder Umbruch sind anders: setzt alles neu. Oben bleibt derselbe Text stehen, am Ende das Ende, und ein
; Cursor, der zu sehen war, bleibt im Bild. Scheitert das, holt es edt_Start später nach, ein Fehler ist es nicht.
; Eingabe: top = Ergebnis von edt_TopText vor der Änderung, zerstört: flüchtige Register
func edt_Refit uses rbx rsi rdi, editor:i, top:l
  locals
    .hit   TXTHIT
    .error dd ?
  endl
  mov    rbx,[editor]
  mov    eax,[core_error_ui]
  mov    [.error],eax
  fastcall edt_DropAll,rbx
  mov    [rbx+EDITOR.row_height],0
  mov    [rbx+EDITOR.wide],0
  mov    [rbx+EDITOR.goal],-1
  mov    [rbx+EDITOR.tail],0
  mov    [rbx+EDITOR.sum],0
  fastcall edt_Start,rbx
  mov    dword [editor],eax
  mov    rsi,[rbx+EDITOR.parts]
  mov    edi,[rbx+EDITOR.count]
.part:
  mov    [rsi+EDTPART.width],-1
  cmp    dword [editor],0
  je     .next
  mov    edx,[rsi+sizeof.EDTPART+EDTPART.start]
  sub    edx,[rsi+EDTPART.start]
  fastcall edt_Guess,rbx,rdx
  mov    [rsi+EDTPART.rows],eax
.next:
  add    rsi,sizeof.EDTPART
  dec    edi
  jnz    .part
  cmp    dword [editor],0
  je     .done

  mov    eax,[rbx+EDITOR.top_part]
  or     eax,[rbx+EDITOR.top_row]
  jz     .reveal
  cmp    [rbx+EDITOR.ended],0
  jne    .end
  mov    [rbx+EDITOR.top_row],0
  fastcall edt_Part,rbx,[rbx+EDITOR.top_part]
  mov    eax,[rax+EDTPART.start]
  cmp    eax,[top]
  je     .reveal
  fastcall edt_Locate,rbx,[top],addr .hit
  test   eax,eax
  jz     .reveal
  mov    eax,[.hit.top]
  xor    edx,edx
  div    [rbx+EDITOR.row_height]
  mov    [rbx+EDITOR.top_row],eax
  jmp    .reveal
.end:
  fastcall edt_ToEnd,rbx
.reveal:
  mov    eax,[rbx+EDITOR.shows]
  xor    eax,1
  mov    [rbx+EDITOR.hold],eax
  fastcall edt_Update,rbx,1
.done:
  mov    eax,[.error]
  mov    [core_error_ui],eax
  ret
endp

; Scrollt ans Ende, edt_Settle macht den Rest. Zerstört: flüchtige Register
func edt_ToEnd, editor:i
  mov    eax,[rcx+EDITOR.count]
  dec    eax
  mov    [rcx+EDITOR.top_part],eax
  mov    [rcx+EDITOR.top_row],7FFFFFFFh
  ret
endp

; --- Scrollen ---

; Macht eine Reihe zur obersten, soweit es geht.
; Ausgabe: eax = 1, wenn sich etwas bewegt hat, zerstört: flüchtige Register
func edt_ScrollTo uses rbx rsi rdi, editor:i, part:l, row:l
  mov    rbx,[editor]
  mov    esi,[rbx+EDITOR.top_part]
  mov    edi,[rbx+EDITOR.top_row]
  mov    eax,[part]
  mov    [rbx+EDITOR.top_part],eax
  mov    eax,[row]
  mov    [rbx+EDITOR.top_row],eax
  fastcall edt_Settle,rbx
  xor    esi,[rbx+EDITOR.top_part]
  xor    edi,[rbx+EDITOR.top_row]
  xor    eax,eax
  or     esi,edi
  jz     .done
  fastcall wgt_Invalidate,rbx
  fastcall win_Rehover,[rbx+WIDGET.view]
  mov    eax,1
.done:
  ret
endp

; Scrollt um Reihen, positiv = nach unten. Ausgabe wie edt_ScrollTo
func edt_ScrollBy uses rbx, editor:i, delta:l
  mov    rbx,[editor]
  xor    eax,eax
  cmp    [rbx+EDITOR.across],0
  je     .done
  fastcall edt_Start,rbx
  test   eax,eax
  jz     .done
  fastcall edt_Walk,rbx,[rbx+EDITOR.top_part],[rbx+EDITOR.top_row],[delta]
  mov    r8d,edx
  mov    edx,eax
  fastcall edt_ScrollTo,rbx,rdx,r8
.done:
  ret
endp

; Scrollt den Text ohne Umbruch zur Seite, x = neue Verschiebung in Pixeln. Ausgabe wie edt_ScrollTo
func edt_SlideTo uses rbx rsi, editor:i, x:i
  mov    rbx,[editor]
  mov    esi,[rbx+FIELD.scroll]
  mov    rax,[x]
  xor    ecx,ecx
  test   rax,rax
  cmovs  rax,rcx
  mov    ecx,7FFFFFFFh
  cmp    rax,rcx
  cmovg  rax,rcx
  mov    [rbx+FIELD.scroll],eax
  fastcall edt_Settle,rbx
  xor    eax,eax
  cmp    esi,[rbx+FIELD.scroll]
  je     .done
  fastcall wgt_Invalidate,rbx
  mov    eax,1
.done:
  ret
endp

; Die senkrechte Leiste will zu einer Reihe, gezählt ab Anfang des Texts. Zerstört: flüchtige Register
func edt_BarTo uses rbx rsi, editor:i, value:i
  mov    rbx,[editor]
  fastcall edt_Sum,rbx
  fastcall edt_Part,rbx,[rbx+EDITOR.count]
  mov    esi,[rax+EDTPART.row]
  fastcall edt_Page,rbx
  sub    esi,eax                                 ; größte Stelle der Leiste
  mov    eax,[rbx+EDITOR.count]
  dec    eax
  mov    r8d,7FFFFFFFh
  movsxd rdx,esi
  cmp    [value],rdx                             ; ganz unten muss es auch dann das Ende sein, wenn Reihen nur
  jge    .scroll                                 ; geschätzt sind
  mov    rdx,[value]
  xor    eax,eax
  test   rdx,rdx
  cmovs  rdx,rax
  mov    esi,edx
  fastcall edt_PartOfRow,rbx,edx
  mov    dword [value],eax
  fastcall edt_Part,rbx,rax
  mov    r8d,esi
  sub    r8d,[rax+EDTPART.row]
  mov    eax,dword [value]
.scroll:
  mov    edx,eax
  fastcall edt_ScrollTo,rbx,rdx,r8
  ret
endp

; Wo steht der sichtbare Teil? Für Screenreader, senkrecht in Reihen und waagerecht in Pixeln.
; Eingabe: box = vier DWORD, siehe acc_ScrollBox, axis = 0 waagerecht, 1 senkrecht, zerstört: flüchtige Register
func edt_ScrollBox uses rbx rsi, editor:i, box:i, axis:l
  mov    rbx,[editor]
  mov    rsi,[box]
  cmp    [axis],0
  je     .side
  fastcall edt_Sum,rbx
  fastcall edt_Page,rbx
  mov    [rsi+8],eax
  fastcall edt_Part,rbx,[rbx+EDITOR.top_part]
  mov    ecx,[rax+EDTPART.row]
  add    ecx,[rbx+EDITOR.top_row]
  mov    [rsi],ecx
  fastcall edt_Part,rbx,[rbx+EDITOR.count]
  mov    eax,[rax+EDTPART.row]
  jmp    .most
.side:
  mov    eax,[rbx+FIELD.scroll]
  mov    [rsi],eax
  mov    eax,[rbx+EDITOR.room]
  mov    [rsi+8],eax
  xor    eax,eax
  cmp    [rbx+EDITOR.unwrapped],0
  je     .most
  fastcall ctl_Px,rbx,EDT_CARET
  add    eax,[rbx+EDITOR.wide]
.most:
  mov    [rsi+12],eax
  xor    ecx,ecx
  sub    eax,[rsi+8]                             ; was unter dem Bild nur geschätzt ist, zählt je Zeile mindestens als eine
  cmovs  eax,ecx
  mov    [rsi+4],eax
  ret
endp

; Scrollt an eine Stelle von edt_ScrollBox. Bis zu einer Seite weit zählt jede Reihe einzeln, weiter weg sind manche
; vielleicht nur geschätzt. Jenseits von Anfang und Ende: genau dorthin. Zerstört: flüchtige Register
func edt_ScrollRow uses rbx, editor:i, value:i
  locals
    .box rd 4
  endl
  mov    rbx,[editor]
  fastcall edt_ScrollBox,rbx,addr .box,1
  movsxd rcx,[.box]
  mov    rdx,[value]
  sub    rdx,rcx
  movsxd rcx,[.box+8]
  cmp    rdx,rcx
  jg     .far
  neg    rcx
  cmp    rdx,rcx
  jl     .far
  fastcall edt_ScrollBy,rbx,edx
  ret
.far:
  fastcall edt_BarTo,rbx,[value]
  ret
endp

; --- Stellen im Text ---

; Wie fld_Locate, aber hit.top und hit.bottom zählen ab der Oberkante des Abschnitts. Ein Zeilenvorschub ist
; ein Zeichen.
func edt_Locate uses rbx rsi rdi r12, editor:i, position:l, hit:i
  mov    rbx,[editor]
  fastcall edt_PartAt,rbx,[position]
  mov    r12d,eax
  fastcall edt_Bounds,rbx,rax
  mov    esi,eax                                 ; esi = Anfang des Abschnitts
  xor    edi,edi                                 ; edi = 1 beim Zeilenvorschub
  cmp    edx,r8d
  je     .no_break
  cmp    edx,[position]
  sete   dil
.no_break:
  fastcall edt_Layout,rbx,r12d
  test   rax,rax
  jz     .failed
  mov    [editor],rax
  fastcall edt_ShownIn,rbx,r12d
  mov    edx,[position]
  sub    edx,esi
  test   eax,eax
  js     .find
  cmp    edx,eax
  jb     .find
  add    edx,[rbx+FIELD.ime_length]
.find:
  fastcall txt_HitPosition,[editor],edx,[hit],0
  test   eax,eax
  jz     .failed
  fastcall edt_FromPart,rbx,r12d,[hit]
  mov    rcx,[hit]
  add    [rcx+TXTHIT.stop],edi
  mov    eax,1
.failed:
  ret
endp

; Macht aus Stellen im gesetzten Abschnitt Stellen im Text. Zerstört: flüchtige Register
func edt_FromPart uses rsi, editor:i, part:l, hit:i
  mov    rsi,[hit]
  irps member, start stop edge
  { fastcall edt_InText,[editor],[part],[rsi+TXTHIT.#member]
    mov    [rsi+TXTHIT.#member],eax }
  ret
endp

; Ebenso eine einzelne Stelle. In der laufenden Eingabe ist es immer die Stelle, an der sie steht.
; Ausgabe: eax, zerstört: flüchtige Register
func edt_InText uses rbx rsi, editor:i, part:l, position:l
  mov    rbx,[editor]
  mov    esi,[position]
  fastcall edt_ShownIn,rbx,[part]
  test   eax,eax
  js     .plain
  cmp    esi,eax
  jbe    .plain
  sub    esi,[rbx+FIELD.ime_length]
  cmp    esi,eax
  cmovl  esi,eax
.plain:
  fastcall edt_Part,rbx,[part]
  mov    eax,[rax+EDTPART.start]
  add    eax,esi
  ret
endp

; Sucht das Zeichen an einer Stelle in einer Reihe, daneben das äußerste. EDITOR.tail_hit sagt danach, ob
; hit.edge das Ende dieser Reihe meint. Wer den Cursor dorthin setzt, nimmt edt_Go.
; Eingabe: x = Pixel ab der linken Kante des Texts, hit = TXTHIT
; Ausgabe: eax = 1, bei Fehler 0, zerstört: flüchtige Register
func edt_HitRow uses rbx rsi rdi r12, editor:i, part:l, row:l, x:l, hit:i
  locals
    .edge TXTHIT
  endl
  mov    rbx,[editor]
  mov    rdi,[hit]
  mov    [rbx+EDITOR.tail_hit],0
  fastcall edt_Layout,rbx,[part]
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  mov    r8d,[row]
  imul   r8d,[rbx+EDITOR.row_height]
  mov    r12d,r8d
  mov    eax,[rbx+EDITOR.row_height]
  shr    eax,1
  add    r8d,eax
  fastcall txt_HitPoint,rsi,[x],r8d,rdi
  test   eax,eax
  jz     .failed
  mov    eax,[rdi+TXTHIT.edge]
  cmp    eax,[rdi+TXTHIT.start]
  je     .found
  fastcall txt_HitPosition,rsi,eax,addr .edge,0
  test   eax,eax
  jz     .failed
  cmp    [.edge.top],r12d
  jne    .tail
  fastcall edt_Bounds,rbx,[part]                 ; am Ende eines Abschnitts, der mitten im Absatz endet
  cmp    edx,r8d
  jne    .found
  cmp    r8d,[rbx+FIELD.length]
  je     .found
  sub    r8d,eax
  cmp    [rdi+TXTHIT.edge],r8d
  jne    .found
.tail:
  mov    [rbx+EDITOR.tail_hit],1
.found:
  fastcall edt_FromPart,rbx,[part],rdi
  mov    eax,1
  ret
.failed:
  xor    eax,eax
  ret
endp

; Ebenso das Zeichen unter der Maus. Neben dem Bild ist es höchstens die nächste Reihe.
; Eingabe: x, y in Pixeln der View, hit = TXTHIT
func edt_Hit uses rbx rsi rdi, editor:i, x:l, y:l, hit:i
  mov    rbx,[editor]
  fastcall edt_Start,rbx
  test   eax,eax
  jz     .failed
  fastcall edt_Page,rbx
  mov    edi,eax
  fastcall fld_Px,rbx,EDT_TOP
  mov    ecx,[y]
  sub    ecx,[rbx+WIDGET.rect.top]
  mov    esi,-1
  js     .row
  xor    esi,esi
  sub    ecx,eax
  js     .row
  mov    eax,ecx
  xor    edx,edx
  div    [rbx+EDITOR.row_height]
  cmp    eax,edi
  cmova  eax,edi
  mov    esi,eax
.row:
  fastcall edt_Walk,rbx,[rbx+EDITOR.top_part],[rbx+EDITOR.top_row],esi
  mov    esi,eax
  mov    edi,edx
  fastcall fld_Px,rbx,FLD_INSET
  mov    r9d,[x]
  sub    r9d,[rbx+WIDGET.rect.left]
  sub    r9d,eax
  add    r9d,[rbx+FIELD.scroll]
  fastcall edt_HitRow,rbx,esi,edi,r9d,[hit]
.failed:
  ret
endp

; Wie fld_Move, für hit.edge aus dem letzten Aufruf von edt_HitRow oder edt_Hit. Zerstört: flüchtige Register
func edt_Go, editor:i, position:l, extend:l
  mov    eax,[rcx+EDITOR.tail_hit]
  mov    [rcx+EDITOR.tail_next],eax
  fastcall fld_Move,rcx,rdx,r8
  ret
endp

; Ausgabe: eax = Anfang des Absatzes, in dem eine Stelle liegt, zerstört: flüchtige Register
func edt_LineStart, editor:i, position:l
  mov    r8,[rcx+CONTROL.text]
  mov    eax,edx
.next:
  test   eax,eax
  jz     .done
  cmp    word [r8+rax*2-2],10
  je     .done
  dec    eax
  jmp    .next
.done:
  ret
endp

; Ausgabe: eax = sein Ende ohne den Zeilenvorschub, zerstört: flüchtige Register
func edt_LineStop, editor:i, position:l
  mov    r8,[rcx+CONTROL.text]
  mov    eax,edx
.next:
  cmp    eax,[rcx+FIELD.length]
  jae    .done
  cmp    word [r8+rax*2],10
  je     .done
  inc    eax
  jmp    .next
.done:
  ret
endp

; --- Für Screenreader, siehe range.inc ---

; Die Reihe oder der Absatz mit einer Stelle, der Zeilenvorschub gehört dazu. Am Ende des Texts ist es der letzte.
; Eingabe: whole = 1 für den Absatz
; Ausgabe: eax, edx = Anfang und Ende, bei einem Fehler des Layouts immer der Absatz, zerstört: flüchtige Register
func edt_LineAt uses rbx rsi rdi, editor:i, position:l, whole:l
  locals
    .hit   TXTHIT
    .start dd ?
    .stop  dd ?
  endl
  mov    rbx,[editor]
  cmp    [whole],0
  jne    .paragraph
  fastcall edt_Locate,rbx,[position],addr .hit
  test   eax,eax
  jz     .paragraph
  fastcall edt_PartAt,rbx,[position]
  mov    esi,eax
  mov    eax,[.hit.top]
  xor    edx,edx
  div    [rbx+EDITOR.row_height]
  fastcall edt_RowText,rbx,esi,eax
  test   edx,edx
  jnz    .done
.paragraph:
  fastcall edt_LineStart,rbx,[position]
  mov    esi,eax
  fastcall edt_LineStop,rbx,[position]
  mov    edx,eax
  cmp    eax,[rbx+FIELD.length]
  jae    .last
  inc    edx
.last:
  mov    eax,esi
.done:
  ret
endp

; Welcher Text steht in einer Reihe? Der Zeilenvorschub gehört dazu.
; Ausgabe: eax, edx = Anfang und Ende, bei einem Fehler und in einer leeren Reihe am Ende eines leeren Texts beide 0
; Zerstört: flüchtige Register
func edt_RowText uses rbx, editor:i, part:l, row:l
  locals
    .start dd ?
    .stop  dd ?
  endl
  mov    rbx,[editor]
  fastcall edt_Layout,rbx,[part]
  test   rax,rax
  jz     .failed
  fastcall txt_Row,rax,[row],addr .start,addr .stop
  test   eax,eax
  jz     .failed
  fastcall edt_InText,rbx,[part],[.start]
  mov    [.start],eax
  fastcall edt_InText,rbx,[part],[.stop]
  mov    [.stop],eax
  fastcall edt_Bounds,rbx,[part]
  mov    eax,[.stop]
  cmp    eax,edx
  cmovae eax,r8d
  mov    edx,eax
  mov    eax,[.start]
  ret
.failed:
  xor    eax,eax
  xor    edx,edx
  ret
endp

; Welcher Text ist zu sehen? Ausgabe: eax, edx = Anfang und Ende, zerstört: flüchtige Register
func edt_Visible uses rbx rsi, editor:i
  mov    rbx,[editor]
  fastcall edt_Start,rbx
  test   eax,eax
  jz     .none
  fastcall edt_RowText,rbx,[rbx+EDITOR.top_part],[rbx+EDITOR.top_row]
  mov    esi,eax
  fastcall edt_Page,rbx
  lea    r9d,[rax-1]
  fastcall edt_Walk,rbx,[rbx+EDITOR.top_part],[rbx+EDITOR.top_row],r9d
  mov    r8d,edx
  mov    edx,eax
  fastcall edt_RowText,rbx,rdx,r8
  mov    eax,esi
  cmp    edx,eax
  cmovb  edx,eax
  ret
.none:
  xor    eax,eax
  xor    edx,edx
  ret
endp

; Wie txt_RangeRects, aber nur, was zu sehen ist. Oben zählt ab der Oberkante des Editors.
; Eingabe: start < stop, count = DWORD für die Anzahl
func edt_RangeRects uses rbx rsi rdi r12 r13 r14 r15, editor:i, start:l, stop:l, count:i
  locals
    .room   dd ?                                 ; so viele passen noch in den Block
    .number dd ?
    .top    dd ?                                 ; Oberkante des Texts
  endl
  mov    rbx,[editor]
  mov    rax,[count]
  mov    dword [rax],0
  fastcall edt_Page,rbx
  lea    eax,[rax*8+16]                          ; mehr als eines je Reihe sind es nur bei gemischter
  mov    [.room],eax                             ; Leserichtung
  shl    rax,4
  fastcall mem_Alloc,rax
  mov    [editor],rax
  mov    r15,rax                                 ; r15 = nächster Platz
  test   rax,rax
  jz     .done
  fastcall fld_Px,rbx,EDT_TOP
  mov    [.top],eax
  mov    r13d,eax                                ; r13d = Oberkante des Abschnitts r12d
  mov    eax,[rbx+EDITOR.top_row]
  imul   eax,[rbx+EDITOR.row_height]
  sub    r13d,eax
  mov    r12d,[rbx+EDITOR.top_part]
.part:
  cmp    r12d,[rbx+EDITOR.count]
  jae    .done
  mov    eax,[rbx+WIDGET.rect.bottom]
  sub    eax,[rbx+WIDGET.rect.top]
  cmp    r13d,eax
  jge    .done
  fastcall edt_Bounds,rbx,r12d
  cmp    eax,[stop]
  jae    .done
  mov    ecx,[start]                             ; ecx, edx = Teil des Bereichs in diesem Abschnitt
  cmp    ecx,eax
  cmovb  ecx,eax
  cmp    edx,[stop]
  cmova  edx,[stop]
  cmp    ecx,edx
  jae    .next
  mov    esi,edx
  sub    esi,eax
  mov    edi,ecx
  sub    edi,eax
  fastcall edt_ShownIn,rbx,r12d
  test   eax,eax
  js     .plain
  mov    ecx,[rbx+FIELD.ime_length]
  lea    edx,[rdi+rcx]
  add    ecx,esi
  cmp    edi,eax                                 ; dahinter ist alles um die laufende Eingabe verschoben
  cmovae edi,edx
  cmp    esi,eax
  cmova  esi,ecx
.plain:
  sub    esi,edi
  fastcall edt_Layout,rbx,r12d
  test   rax,rax
  jz     .next
  fastcall txt_RangeRects,rax,edi,esi,addr .number
  mov    r14,rax
  test   rax,rax
  jz     .next
  mov    rsi,rax
.rect:
  dec    [.number]
  js     .free
  add    [rsi+RECT.top],r13d
  add    [rsi+RECT.bottom],r13d
  mov    eax,[rsi+RECT.bottom]
  cmp    eax,[.top]
  jle    .skip
  mov    eax,[rbx+WIDGET.rect.bottom]
  sub    eax,[rbx+WIDGET.rect.top]
  cmp    [rsi+RECT.top],eax
  jge    .skip
  cmp    [.room],0
  je     .skip
  dec    [.room]
  movups xmm0,dqword [rsi]
  movups dqword [r15],xmm0
  add    r15,sizeof.RECT
  mov    rax,[count]
  inc    dword [rax]
.skip:
  add    rsi,sizeof.RECT
  jmp    .rect
.free:
  fastcall mem_Free,r14
.next:
  fastcall edt_Rows,rbx,r12d
  imul   eax,[rbx+EDITOR.row_height]
  add    r13d,eax
  inc    r12d
  jmp    .part
.done:
  mov    rax,[editor]
  ret
endp

; Scrollt zu einer Stelle, ohne den Cursor zu bewegen. Eingabe: top = 1: sie soll oben stehen, sonst unten, falls
; sie noch nicht zu sehen ist. Zerstört: flüchtige Register
func edt_Show uses rbx rsi rdi, editor:i, position:l, top:l
  locals
    .hit TXTHIT
  endl
  mov    rbx,[editor]
  fastcall edt_Locate,rbx,[position],addr .hit
  test   eax,eax
  jz     .done
  fastcall edt_PartAt,rbx,[position]
  mov    esi,eax                                 ; esi, edi = Abschnitt und Reihe
  mov    eax,[.hit.top]
  xor    edx,edx
  div    [rbx+EDITOR.row_height]
  mov    edi,eax
  fastcall edt_CompareTop,rbx,esi,edi
  test   eax,eax
  jg     .scroll
  fastcall edt_Page,rbx
  mov    r9d,1
  sub    r9d,eax
  fastcall edt_Walk,rbx,esi,edi,r9d
  mov    [position],eax
  mov    dword [editor],edx
  fastcall edt_CompareTop,rbx,[position],dword [editor]
  test   eax,eax
  jns    .done
  cmp    [top],0
  jne    .scroll
  mov    esi,[position]
  mov    edi,dword [editor]
.scroll:
  fastcall edt_ScrollTo,rbx,esi,edi
.done:
  ret
endp

; --- Text ändern ---

; Wie fld_Clean, aber jeder Zeilenumbruch wird ein Zeilenvorschub, und Tabulatoren bleiben.
func edt_Clean uses rsi rdi, target:i, source:i, count:l
  mov    rdi,[target]
  mov    rsi,[source]
  mov    ecx,[count]
.next:
  dec    ecx
  js     .done
  lodsw
  movzx  eax,ax
  cmp    eax,' '
  jb     .control
  lea    edx,[rax-7Fh]
  cmp    edx,9Fh-7Fh
  jbe    .upper
  cmp    eax,2028h
  je     .break
  cmp    eax,2029h
  je     .break
.store:
  stosw
  jmp    .next
.upper:
  cmp    eax,85h
  jne    .next
.break:
  mov    eax,10
  jmp    .store
.control:
  cmp    eax,9
  je     .store
  cmp    eax,13
  jne    .no_pair
  cmp    word [rsi],10                           ; ein Umbruch aus zwei Zeichen
  je     .next
.no_pair:
  lea    edx,[rax-10]
  cmp    edx,13-10
  jbe    .break
  jmp    .next
.done:
  mov    rax,rdi
  sub    rax,[target]
  shr    rax,1
  ret
endp

; Setzt den Inhalt neu, siehe fld_SetText
func edt_SetText uses rbx rsi rdi r12 r13, editor:i, text:s
  mov    rbx,[editor]
  mov    [rbx+EDITOR.split],0
  xor    r12d,r12d                               ; r12, r13 = neuer Text und neue Abschnitte
  xor    r13d,r13d
  xor    esi,esi                                 ; esi = Länge
  cmp    [text],0
  je     .measured
  invoke lstrlenW,[text]
  mov    esi,eax
.measured:
  cmp    esi,EDT_MAX
  ja     .too_long
  fastcall edt_Start,rbx
  test   eax,eax
  jz     .failed
  lea    rcx,[rsi*2+2]
  fastcall mem_Alloc,rcx
  mov    r12,rax
  test   rax,rax
  jz     .failed
  lea    eax,[rsi+1]
  mov    dword [editor],eax                      ; Platz im Block
  fastcall edt_Clean,r12,[text],esi
  mov    esi,eax
  fastcall edt_Count,r12,0,esi
  mov    edi,eax                                 ; edi = Zahl der Abschnitte
  lea    ecx,[rax+16]
  mov    dword [text],ecx
  shl    rcx,4
  fastcall mem_Alloc,rcx
  mov    r13,rax
  test   rax,rax
  jz     .failed

  cmp    [rbx+CONTROL.shown],0
  je     .swap
  fastcall fld_Unshow,rbx
  fastcall ime_Cancel,[rbx+WIDGET.view]
.swap:
  fastcall edt_DropAll,rbx
  mov    rcx,[rbx+CONTROL.text]
  mov    [rbx+CONTROL.text],r12
  fastcall mem_Free,rcx
  mov    rcx,[rbx+EDITOR.parts]
  mov    [rbx+EDITOR.parts],r13
  fastcall mem_Free,rcx
  mov    eax,dword [editor]
  mov    [rbx+EDITOR.text_room],eax
  mov    eax,dword [text]
  mov    [rbx+EDITOR.part_room],eax
  mov    [rbx+EDITOR.count],edi
  mov    [rbx+FIELD.length],esi
  mov    eax,edi
  shl    rax,4
  mov    [r13+rax+EDTPART.start],esi
  fastcall edt_Fill,rbx,0,edi
  mov    [rbx+EDITOR.sum],0
  mov    [rbx+EDITOR.top_part],0
  mov    [rbx+EDITOR.top_row],0
  mov    [rbx+EDITOR.wide],0
  mov    [rbx+FIELD.scroll],0
  mov    [rbx+EDITOR.tail_next],0
  fastcall fld_StepsFree,addr rbx+FIELD.undo
  fastcall fld_StepsFree,addr rbx+FIELD.redo
  fastcall fld_Select,rbx,0,0
  fastcall wgt_Invalidate,rbx
  fastcall acc_Note,rbx,ACC_NEW_VALUE
  mov    eax,1
  ret
.too_long:
  fastcall core_Fail,AUI_ERROR_TEXT_TOO_LONG
.failed:
  fastcall mem_Free,r12
  xor    eax,eax
  ret
endp

; Zählt die Abschnitte ab einer Stelle, an der einer beginnt, bis zum Ende des Texts.
; Ausgabe: eax, mindestens 1, zerstört: flüchtige Register
func edt_Count uses rbx rsi rdi, text:i, start:l, length:l
  mov    rbx,[text]
  mov    esi,[start]
  xor    edi,edi
.next:
  inc    edi
  fastcall edt_Cut,rbx,esi,[length]
  cmp    eax,esi
  je     .done
  mov    esi,eax
  cmp    eax,[length]
  jb     .next
  cmp    word [rbx+rax*2-2],10                   ; dahinter steht noch eine leere Zeile
  je     .next
.done:
  mov    eax,edi
  ret
endp

; Sorgt für Platz im Text und bei den Abschnitten.
; Eingabe: length = neue Länge des Texts, parts = so viele Abschnitte können es werden, ohne das Ende
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func edt_Reserve uses rbx rsi, editor:i, length:l, parts:l
  mov    rbx,[editor]
  mov    esi,[length]
  cmp    esi,[rbx+EDITOR.text_room]              ; die Null braucht auch Platz
  jb     .parts
  mov    eax,esi
  shr    eax,1
  lea    esi,[rsi+rax+64]
  mov    eax,EDT_MAX+1
  cmp    esi,eax
  cmova  esi,eax
  lea    rcx,[rsi*2]
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  mov    [rbx+EDITOR.text_room],esi
  mov    rsi,[rbx+CONTROL.text]
  mov    [rbx+CONTROL.text],rax
  mov    r8d,[rbx+FIELD.length]
  lea    r8,[r8*2+2]
  invoke RtlMoveMemory,rax,rsi,r8
  fastcall mem_Free,rsi
.parts:
  mov    esi,[parts]
  cmp    esi,[rbx+EDITOR.part_room]
  jb     .ready
  mov    eax,esi
  shr    eax,1
  lea    esi,[rsi+rax+16]
  mov    ecx,esi
  shl    rcx,4
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  mov    [rbx+EDITOR.part_room],esi
  mov    rsi,[rbx+EDITOR.parts]
  mov    [rbx+EDITOR.parts],rax
  mov    r8d,[rbx+EDITOR.count]
  inc    r8d
  shl    r8,4
  invoke RtlMoveMemory,rax,rsi,r8
  fastcall mem_Free,rsi
.ready:
  mov    eax,1
.failed:
  ret
endp

; Ersetzt den Text von start bis stop und bringt die Abschnitte in Ordnung. Cursor, Verlauf und Anzeige sind
; Sache des Aufrufers. Bei einem Fehler ändert sich nichts.
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func edt_Replace uses rbx rsi rdi r12 r13 r14 r15, editor:i, start:l, stop:l, text:i, count:l
  locals
    .length dd ?                                 ; neue Länge des Texts
    .delta  dd ?                                 ; um so viel rückt der Text dahinter
    .first  dd ?                                 ; erster Abschnitt, der neu geteilt wird
    .shift  dd ?                                 ; um so viele rücken die Abschnitte dahinter
    .widest dd ?                                 ; 1 = der breiteste ist vielleicht weg
  endl
  mov    rbx,[editor]
  mov    eax,[count]
  sub    eax,[stop]
  add    eax,[start]
  mov    [.delta],eax
  add    eax,[rbx+FIELD.length]
  mov    [.length],eax
  cmp    eax,EDT_MAX
  ja     .too_long

  xor    r8d,r8d                                 ; Höchstens so viele Abschnitte werden es: für jeden neuen
  mov    rdi,[text]                              ; Zeilenvorschub einer mehr, und jeder geteilte Absatz kann
  mov    ecx,[count]                             ; anders zerfallen
  mov    eax,10
.break:
  jecxz  .counted
  repne  scasw
  jne    .counted
  inc    r8d
  jmp    .break
.counted:
  mov    eax,[.length]
  xor    edx,edx
  mov    ecx,EDT_PIECE-EDT_SEEK
  div    ecx
  add    r8d,eax
  add    r8d,[rbx+EDITOR.count]
  add    r8d,2
  fastcall edt_Reserve,rbx,[.length],r8d
  test   eax,eax
  jz     .failed
  mov    [rbx+EDITOR.split],0                    ; erst jetzt, vorher könnte der Aufrufer es noch einmal versuchen

  fastcall edt_PartAt,rbx,[start]
  mov    esi,eax
  fastcall edt_Part,rbx,rax
  mov    ecx,[rax+EDTPART.start]
  test   ecx,ecx
  jz     .first_found
  mov    rdx,[rbx+CONTROL.text]
  cmp    word [rdx+rcx*2-2],10
  je     .first_found
  dec    esi                                     ; mitten im Absatz: Wo er beginnt, hängt vom Text dahinter ab
.first_found:
  mov    [.first],esi

  mov    rdi,[rbx+CONTROL.text]
  mov    eax,[stop]
  lea    rdx,[rdi+rax*2]
  mov    ecx,[start]
  add    ecx,[count]
  lea    rcx,[rdi+rcx*2]
  mov    r8d,[rbx+FIELD.length]
  sub    r8d,eax
  lea    r8,[r8*2+2]
  mov    r10,rcx
  invoke RtlMoveMemory,r10,rdx,r8
  mov    ecx,[start]
  lea    rcx,[rdi+rcx*2]
  mov    r8d,[count]
  add    r8,r8
  mov    r10,rcx
  invoke RtlMoveMemory,r10,[text],r8
  mov    eax,[.length]
  mov    [rbx+FIELD.length],eax

  ; Wie viele neue Abschnitte sind es, bis einer wieder dort beginnt, wo schon vorher einer begann?
  mov    r15d,[.first]
  fastcall edt_Part,rbx,r15d
  mov    esi,[rax+EDTPART.start]                 ; esi = Anfang des neuen
  xor    r12d,r12d                               ; r12d = Zahl der neuen
  inc    r15d                                    ; r15d = der erste alte, der bleibt
  lea    r14,[rax+sizeof.EDTPART]                ; r14 = EDTPART dazu
.cut:
  inc    r12d
  fastcall edt_Cut,rdi,esi,[.length]
  cmp    eax,[.length]
  je     .last
  mov    esi,eax
  sub    eax,[.delta]                            ; eax = dieselbe Stelle im alten Text
  cmp    eax,[stop]
  jl     .cut
.old:
  cmp    r15d,[rbx+EDITOR.count]
  jae    .cut
  cmp    [r14+EDTPART.start],eax
  je     .joined
  ja     .cut
  inc    r15d
  add    r14,sizeof.EDTPART
  jmp    .old
.last:
  cmp    eax,esi
  je     .no_rest
  cmp    word [rdi+rax*2-2],10
  jne    .no_rest
  inc    r12d                                    ; die leere Zeile am Ende
.no_rest:
  mov    r15d,[rbx+EDITOR.count]
.joined:

  xor    r8d,r8d                                 ; geht der breiteste verloren?
  mov    edx,[.first]
  shl    rdx,4
  add    rdx,[rbx+EDITOR.parts]
  mov    ecx,[.first]
  mov    eax,[rbx+EDITOR.wide]
  test   eax,eax                                 ; mit Umbruch gibt es keinen
  jz     .widths
.width:
  cmp    ecx,r15d
  jae    .widths
  cmp    [rdx+EDTPART.width],eax
  jl     .narrow
  inc    r8d
.narrow:
  add    rdx,sizeof.EDTPART
  inc    ecx
  jmp    .width
.widths:
  mov    [.widest],r8d

  mov    eax,[.first]
  add    eax,r12d
  sub    eax,r15d
  mov    [.shift],eax
  mov    r8d,[rbx+EDITOR.count]                  ; alle dahinter rücken nach, auch das Ende
  sub    r8d,r15d
  inc    r8d
  mov    r13d,r8d                                ; r13d = wie viele
  mov    edx,r15d
  shl    rdx,4
  add    rdx,[rbx+EDITOR.parts]
  movsxd rcx,eax
  shl    rcx,4
  add    rcx,rdx
  mov    r14,rcx
  test   eax,eax
  jz     .placed
  shl    r8,4
  mov    r10,rcx
  invoke RtlMoveMemory,r10,rdx,r8
.placed:
  mov    eax,[.delta]
  test   eax,eax
  jz     .moved
.start:
  add    [r14+EDTPART.start],eax
  add    r14,sizeof.EDTPART
  dec    r13d
  jnz    .start
.moved:
  mov    eax,[.shift]
  add    [rbx+EDITOR.count],eax

  xor    esi,esi                                 ; gesetzte Abschnitte behalten, soweit es sie noch gibt
.slot:
  mov    eax,[rbx+rsi*4+EDITOR.keys]
  cmp    eax,[.first]
  jl     .next_slot                              ; auch -1
  cmp    eax,r15d
  jae    .shift_slot
  fastcall edt_DropSlot,rbx,esi
  jmp    .next_slot
.shift_slot:
  add    eax,[.shift]
  mov    [rbx+rsi*4+EDITOR.keys],eax
.next_slot:
  inc    esi
  cmp    esi,EDT_SLOTS
  jb     .slot

  mov    eax,[rbx+EDITOR.top_part]
  cmp    eax,[.first]
  jb     .top_done
  cmp    eax,r15d
  jb     .top_inside
  add    eax,[.shift]
  jmp    .top
.top_inside:
  mov    ecx,[.first]
  add    ecx,r12d
  dec    ecx
  cmp    eax,ecx
  cmova  eax,ecx
.top:
  mov    [rbx+EDITOR.top_part],eax
.top_done:

  fastcall edt_Fill,rbx,[.first],r12d
  mov    eax,[.first]
  cmp    eax,[rbx+EDITOR.sum]
  jae    .summed
  mov    [rbx+EDITOR.sum],eax
.summed:
  cmp    [.widest],0
  je     .done
  xor    eax,eax
  mov    ecx,[rbx+EDITOR.count]
  mov    rdx,[rbx+EDITOR.parts]
.wide:
  cmp    [rdx+EDTPART.width],eax
  cmovg  eax,[rdx+EDTPART.width]
  add    rdx,sizeof.EDTPART
  dec    ecx
  jnz    .wide
  mov    [rbx+EDITOR.wide],eax
.done:
  mov    eax,1
  ret
.too_long:
  fastcall core_Fail,AUI_ERROR_TEXT_TOO_LONG
.failed:
  xor    eax,eax
  ret
endp

; Der Benutzer ersetzt den Text von start bis stop, siehe fld_Edit
func edt_Edit uses rbx rsi rdi r12 r13 r14 r15, editor:i, start:l, stop:l, text:i, count:l, kind:l
  locals
    .hit  TXTHIT
    .kept dd ?                                   ; Zeichen im Block rdi
  endl
  mov    rbx,[editor]
  test   [rbx+FIELD.flags],FLD_READONLY
  jnz    .failed
  mov    r12d,[start]
  mov    r13d,[stop]
  sub    r13d,r12d                               ; r12d, r13d = Stelle und Zahl der Zeichen, die verschwinden
  mov    eax,r13d
  or     eax,[count]
  jz     .failed

  ; Setzt es den letzten Schritt fort? Dann kommen die gelöschten Zeichen nur zu seinen dazu
  xor    r14d,r14d                               ; r14 = EDTSTEP, der fortgesetzt wird, oder 0
  mov    eax,[kind]
  test   eax,eax
  jz     .new
  cmp    eax,[rbx+FIELD.group]
  jne    .new
  mov    r14,[rbx+FIELD.undo]
  test   r14,r14
  jz     .new
  mov    ecx,[r14+EDTSTEP.start]
  cmp    eax,FLD_TYPE
  jne    .erase
  add    ecx,[r14+EDTSTEP.length]
  cmp    ecx,r12d
  jne    .apart
  test   r13d,r13d
  jnz    .apart
  jmp    .text
.erase:
  mov    edx,[r14+EDTSTEP.length]
  or     edx,[count]
  jnz    .apart
  mov    edx,r12d
  cmp    eax,FLD_BACK
  jne    .place
  add    edx,r13d
.place:
  cmp    edx,ecx
  je     .text
.apart:
  xor    r14d,r14d
.new:
.text:
  xor    r15d,r15d                               ; r15 = neuer Schritt oder 0
  xor    edi,edi                                 ; rdi = Text, den der Schritt sich merkt, oder 0
  test   r14,r14
  jnz    .keep
  fastcall mem_Alloc,sizeof.EDTSTEP
  mov    r15,rax
  test   rax,rax
  jz     .undo
.keep:
  mov    [.kept],r13d
  test   r13d,r13d
  jz     .replace
  xor    esi,esi
  test   r14,r14
  jz     .alloc
  mov    esi,[r14+EDTSTEP.count]
.alloc:
  add    [.kept],esi
  mov    ecx,[.kept]
  lea    rcx,[rcx*2+2]
  fastcall mem_Alloc,rcx
  mov    rdi,rax
  test   rax,rax
  jz     .undo
  mov    r8d,r13d                                ; Rücktaste: die neuen davor, sonst dahinter
  xor    r9d,r9d
  cmp    [kind],FLD_BACK
  cmovne r9d,esi
  mov    rdx,[rbx+CONTROL.text]
  lea    rdx,[rdx+r12*2]
  lea    rcx,[rdi+r9*2]
  add    r8,r8
  mov    r10,rcx
  invoke RtlMoveMemory,r10,rdx,r8
  test   esi,esi
  jz     .replace
  xor    r9d,r9d
  cmp    [kind],FLD_BACK
  cmove  r9d,r13d
  lea    rcx,[rdi+r9*2]
  lea    r8,[rsi*2]
  mov    r10,rcx
  invoke RtlMoveMemory,r10,[r14+EDTSTEP.text],r8

.replace:
  fastcall edt_Replace,rbx,r12d,[stop],[text],[count]
  test   eax,eax
  jz     .undo
  fastcall fld_StepsFree,addr rbx+FIELD.redo
  test   r14,r14
  jz     .push
  mov    eax,[count]
  add    [r14+EDTSTEP.length],eax
  test   rdi,rdi
  jz     .stored
  mov    [r14+EDTSTEP.start],r12d
  mov    eax,[.kept]
  mov    [r14+EDTSTEP.count],eax
  xchg   rdi,[r14+EDTSTEP.text]
  fastcall mem_Free,rdi
  jmp    .stored
.push:
  mov    [r15+EDTSTEP.text],rdi
  mov    eax,[.kept]
  mov    [r15+EDTSTEP.count],eax
  mov    [r15+EDTSTEP.start],r12d
  mov    eax,[count]
  mov    [r15+EDTSTEP.length],eax
  mov    eax,[rbx+FIELD.caret]
  mov    [r15+EDTSTEP.caret],eax
  mov    eax,[rbx+FIELD.anchor]
  mov    [r15+EDTSTEP.anchor],eax
  mov    rax,[rbx+FIELD.undo]
  mov    [r15+EDTSTEP.next],rax
  mov    [rbx+FIELD.undo],r15
.stored:
  fastcall edt_StepsTrim,addr rbx+FIELD.undo

  add    r12d,[count]                            ; siehe fld_Edit
  fastcall edt_Locate,rbx,r12d,addr .hit
  test   eax,eax
  jz     .placed
  cmp    r12d,[.hit.start]
  cmovne r12d,[.hit.stop]
.placed:
  mov    [rbx+EDITOR.tail_next],0
  fastcall fld_Select,rbx,r12d,r12d
  mov    eax,[kind]
  mov    [rbx+FIELD.group],eax
  fastcall wgt_Invalidate,rbx
  fastcall acc_Note,rbx,ACC_NEW_VALUE
  cmp    [kind],FLD_PROGRAM
  je     .quiet
  fastcall fld_Changed,rbx
.quiet:
  mov    eax,1
  ret
.undo:
  fastcall mem_Free,rdi
  fastcall mem_Free,r15
.failed:
  xor    eax,eax
  ret
endp

; Wie fld_Revert. Der Schritt wird dabei zu seinem Gegenteil.
func edt_Revert uses rbx rsi rdi, editor:i, list:i, other:i
  mov    rbx,[editor]
  test   [rbx+FIELD.flags],FLD_READONLY
  jnz    .done
  mov    rax,[list]
  mov    rsi,[rax]
  test   rsi,rsi
  jz     .done
  xor    edi,edi                                 ; rdi = der Text, der jetzt dort steht
  mov    ecx,[rsi+EDTSTEP.length]
  test   ecx,ecx
  jz     .replace
  lea    rcx,[rcx*2+2]
  fastcall mem_Alloc,rcx
  mov    rdi,rax
  test   rax,rax
  jz     .done
  mov    edx,[rsi+EDTSTEP.start]
  mov    r10,[rbx+CONTROL.text]
  lea    rdx,[r10+rdx*2]
  mov    r8d,[rsi+EDTSTEP.length]
  add    r8,r8
  invoke RtlMoveMemory,rdi,rdx,r8
.replace:
  mov    edx,[rsi+EDTSTEP.start]
  mov    r8d,edx
  add    r8d,[rsi+EDTSTEP.length]
  fastcall edt_Replace,rbx,edx,r8d,[rsi+EDTSTEP.text],[rsi+EDTSTEP.count]
  test   eax,eax
  jz     .undo
  mov    rcx,[list]
  mov    rax,[rsi+EDTSTEP.next]
  mov    [rcx],rax
  mov    rcx,[other]
  mov    rax,[rcx]
  mov    [rsi+EDTSTEP.next],rax
  mov    [rcx],rsi
  xchg   rdi,[rsi+EDTSTEP.text]
  fastcall mem_Free,rdi
  mov    eax,[rsi+EDTSTEP.length]
  xchg   eax,[rsi+EDTSTEP.count]
  mov    [rsi+EDTSTEP.length],eax
  mov    edx,[rbx+FIELD.anchor]
  xchg   edx,[rsi+EDTSTEP.anchor]
  mov    r8d,[rbx+FIELD.caret]
  xchg   r8d,[rsi+EDTSTEP.caret]
  mov    [rbx+EDITOR.tail_next],0
  fastcall fld_Select,rbx,edx,r8d
  fastcall wgt_Invalidate,rbx
  fastcall acc_Note,rbx,ACC_NEW_VALUE
  fastcall fld_Changed,rbx
.done:
  ret
.undo:
  fastcall mem_Free,rdi
  ret
endp

; Lässt höchstens EDT_STEPS Schritte mit zusammen EDT_HISTORY Zeichen übrig, aber immer den neuesten.
; Eingabe: list = Adresse der Liste, zerstört: flüchtige Register
func edt_StepsTrim, list:i
  mov    edx,EDT_STEPS
  mov    r8d,EDT_HISTORY
.next:
  mov    rax,[rcx]
  test   rax,rax
  jz     .done
  dec    edx
  js     .cut
  sub    r8d,[rax+EDTSTEP.count]
  jns    .keep
  xor    r8d,r8d
  cmp    edx,EDT_STEPS-1
  jne    .cut
.keep:
  lea    rcx,[rax+EDTSTEP.next]
  jmp    .next
.cut:
  fastcall fld_StepsFree,rcx
.done:
  ret
endp

; Von fld_Free aufgerufen. Zerstört: flüchtige Register
func edt_Free uses rbx, editor:i
  mov    rbx,[editor]
  fastcall edt_DropAll,rbx
  fastcall mem_Free,[rbx+EDITOR.parts]
  mov    [rbx+EDITOR.parts],0
  xor    ecx,ecx
  xchg   rcx,[rbx+EDITOR.bar]
  fastcall bar_Free,rcx
  xor    ecx,ecx
  xchg   rcx,[rbx+EDITOR.across]
  fastcall bar_Free,rcx
  ret
endp

; Kopiert Text in die Zwischenablage, dort besteht ein Zeilenumbruch aus zwei Zeichen.
; Ausgabe: rax = 1, sonst 0, zerstört: flüchtige Register
func edt_Copy uses rbx rsi rdi r12, editor:i, start:l, count:l
  mov    rbx,[editor]
  mov    rsi,[rbx+CONTROL.text]
  mov    eax,[start]
  lea    rsi,[rsi+rax*2]
  mov    rdi,rsi
  mov    ecx,[count]
  mov    r8d,ecx                                 ; r8d = Länge mit beiden Zeichen
  mov    eax,10
.break:
  jecxz  .counted
  repne  scasw
  jne    .counted
  inc    r8d
  jmp    .break
.counted:
  mov    r12d,r8d
  lea    rcx,[r8*2+2]
  fastcall mem_Alloc,rcx
  mov    [editor],rax
  test   rax,rax
  jz     .failed
  mov    rdi,rax
  mov    ecx,[count]
.next:
  dec    ecx
  js     .write
  lodsw
  cmp    ax,10
  jne    .store
  mov    word [rdi],13
  add    rdi,2
.store:
  stosw
  jmp    .next
.write:
  mov    rcx,[rbx+WIDGET.view]
  mov    rcx,[rcx+VIEW.window]
  fastcall clp_Write,rcx,[editor],r12d
  mov    ebx,eax
  fastcall mem_Free,[editor]
  mov    eax,ebx
.failed:
  ret
endp

; --- Tasten, siehe fld_keys ---

func edt_OnUp, editor:i, ctrl:l, shift:l
  cmp    [ctrl],0
  jne    .paragraph
  fastcall edt_Vertical,[editor],-1,[shift]
  ret
.paragraph:                                      ; an den Anfang dieses Absatzes, von dort an den des vorigen
  mov    rcx,[editor]
  mov    edx,[rcx+FIELD.caret]
  test   edx,edx
  jz     .start
  dec    edx
.start:
  fastcall edt_LineStart,rcx,edx
  fastcall fld_Move,[editor],eax,[shift]
  ret
endp

func edt_OnDown, editor:i, ctrl:l, shift:l
  cmp    [ctrl],0
  jne    .paragraph
  fastcall edt_Vertical,[editor],1,[shift]
  ret
.paragraph:
  mov    rax,[editor]
  fastcall edt_LineStop,rax,[rax+FIELD.caret]
  mov    rcx,[editor]
  cmp    eax,[rcx+FIELD.length]
  jae    .move
  inc    eax
.move:
  fastcall fld_Move,rcx,eax,[shift]
  ret
endp

func edt_OnPrior, editor:i, ctrl:l, shift:l
  fastcall edt_Turn,[editor],-1,[shift]
  ret
endp

func edt_OnNext, editor:i, ctrl:l, shift:l
  fastcall edt_Turn,[editor],1,[shift]
  ret
endp

func edt_OnHome, editor:i, ctrl:l, shift:l
  cmp    [ctrl],0
  jne    .text
  fastcall edt_ToEdge,[editor],0,[shift]
  ret
.text:
  fastcall fld_Move,[editor],0,[shift]
  ret
endp

func edt_OnEnd, editor:i, ctrl:l, shift:l
  cmp    [ctrl],0
  jne    .text
  fastcall edt_ToEdge,[editor],1,[shift]
  ret
.text:
  mov    rax,[editor]
  fastcall fld_Move,rax,[rax+FIELD.length],[shift]
  ret
endp

func edt_OnReturn, editor:i, ctrl:l, shift:l
  fastcall fld_Insert,[editor],addr edt_break,1,FLD_TYPE
  ret
endp

; Bewegt den Cursor um Reihen. Er bleibt in der Spalte, in der er losging, auch über kurze Zeilen hinweg.
; Zerstört: flüchtige Register
func edt_Vertical uses rbx rsi, editor:i, delta:l, extend:l
  locals
    .spot EDTSPOT
    .hit  TXTHIT
  endl
  mov    rbx,[editor]
  fastcall edt_Spot,rbx,addr .spot
  test   eax,eax
  jz     .done
  mov    esi,[rbx+EDITOR.goal]                   ; esi = Spalte
  test   esi,esi
  cmovs  esi,[.spot.x]
  fastcall edt_Walk,rbx,[.spot.part],[.spot.row],[delta]
  mov    r8d,edx
  mov    edx,eax
  fastcall edt_HitRow,rbx,rdx,r8,esi,addr .hit
  test   eax,eax
  jz     .done
  fastcall edt_Go,rbx,[.hit.edge],[extend]
  mov    [rbx+EDITOR.goal],esi
.done:
  ret
endp

; Blättert um eine Seite, der Cursor geht mit. Eingabe: direction = -1 oder 1, zerstört: flüchtige Register
func edt_Turn uses rbx rsi, editor:i, direction:l, extend:l
  mov    rbx,[editor]
  fastcall edt_Page,rbx
  mov    esi,eax
  cmp    eax,1                                   ; eine Reihe bleibt zur Orientierung stehen
  je     .step
  dec    esi
.step:
  imul   esi,[direction]
  cmp    [rbx+EDITOR.shows],0
  je     .move                                   ; dorthin scrollt edt_Update
  fastcall edt_ScrollBy,rbx,esi
.move:
  fastcall edt_Vertical,rbx,esi,[extend]
  ret
endp

; Setzt den Cursor an den Anfang (stop = 0) oder das Ende seiner Reihe. Zerstört: flüchtige Register
func edt_ToEdge uses rbx rsi rdi, editor:i, stop:l, extend:l
  locals
    .spot  EDTSPOT
    .start dd ?
    .stop  dd ?
  endl
  mov    rbx,[editor]
  fastcall edt_Spot,rbx,addr .spot
  test   eax,eax
  jz     .done
  fastcall edt_Layout,rbx,[.spot.part]
  test   rax,rax
  jz     .done
  fastcall txt_Row,rax,[.spot.row],addr .start,addr .stop
  test   eax,eax
  jz     .done
  fastcall edt_Bounds,rbx,[.spot.part]
  mov    esi,eax
  cmp    [stop],0
  jne    .end
  add    esi,[.start]
  jmp    .move
.end:
  add    esi,[.stop]
  xor    eax,eax                                 ; geht der Absatz danach weiter, steht der Cursor am Ende der
  cmp    esi,edx                                 ; Reihe und nicht am Anfang der nächsten
  jb     .tail
  cmp    edx,r8d
  jne    .set_tail
  cmp    esi,[rbx+FIELD.length]
  jae    .set_tail
.tail:
  inc    eax
.set_tail:
  mov    [rbx+EDITOR.tail_next],eax
.move:
  fastcall fld_Move,rbx,esi,[extend]
.done:
  ret
endp

; Fügt einen Tabulator ein, siehe win_OnTab.
; Ausgabe: eax = 1, wenn das Control mit dem Fokus dafür da ist, zerstört: flüchtige Register
func edt_InsertTab uses rbx, widget:i
  mov    rbx,[widget]
  fastcall edt_TakesTab,rbx
  test   eax,eax
  jz     .done
  fastcall fld_Finish,rbx
  fastcall fld_Insert,rbx,addr edt_tab,1,FLD_TYPE
  mov    eax,1
.done:
  ret
endp

; Ausgabe: eax = 1 bei einem Editor, der sich ändern lässt, widget darf 0 sein, zerstört: rcx, rdx
func edt_TakesTab, widget:i
  xor    eax,eax
  test   rcx,rcx
  jz     .done
  lea    rdx,[edt_class]
  cmp    [rcx+OBJECT.class],rdx
  jne    .done
  test   [rcx+FIELD.flags],FLD_READONLY
  sete   al
.done:
  ret
endp

; --- Maus ---

; Ziehen wählt aus. Neben dem Text geht es weiter, solange die Maus dort steht. Zerstört: flüchtige Register
func edt_MouseMove uses rbx, editor:i, x:l, y:l
  mov    rbx,[editor]
  cmp    [rbx+FIELD.clicks.count],1
  jne    .done
  mov    eax,[x]
  mov    ecx,[y]
  mov    edx,eax                                 ; siehe fld_MouseMove
  sub    edx,[rbx+CONTROL.mouse]
  mov    r8d,ecx
  sub    r8d,[rbx+EDITOR.mouse_y]
  or     edx,r8d
  jz     .done
  mov    [rbx+CONTROL.mouse],eax
  mov    [rbx+EDITOR.mouse_y],ecx
  fastcall edt_Pull,rbx
  fastcall edt_Outside,rbx
  test   eax,eax
  jz     .done
  mov    rax,[rbx+WIDGET.view]
  invoke SetTimer,[rax+VIEW.window],EDT_TIMER,EDT_SPEED,0 ; ohne ihn geht es nur mit der Maus weiter
.done:
  ret
endp

; Erweitert die Auswahl bis zur Maus, siehe fld_MouseMove. Zerstört: flüchtige Register
func edt_Pull uses rbx, editor:i
  locals
    .hit TXTHIT
  endl
  mov    rbx,[editor]
  fastcall fld_Finish,rbx
  fastcall edt_Hit,rbx,[rbx+CONTROL.mouse],[rbx+EDITOR.mouse_y],addr .hit
  test   eax,eax
  jz     .done
  fastcall edt_Go,rbx,[.hit.edge],1
.done:
  ret
endp

; Steht die Maus über oder unter dem Text?
; Ausgabe: eax = 0 oder so viele Reihen soll es auf einmal weitergehen, negativ = nach oben, zerstört: flüchtige
; Register
func edt_Outside uses rbx, editor:i
  mov    rbx,[editor]
  cmp    [rbx+EDITOR.row_height],0
  je     .inside
  mov    eax,[rbx+EDITOR.mouse_y]
  mov    ecx,eax
  sub    eax,[rbx+WIDGET.rect.top]
  js     .outside
  mov    eax,ecx
  sub    eax,[rbx+WIDGET.rect.bottom]
  js     .inside
.outside:
  cdq
  or     edx,1                                   ; edx = Richtung
  mov    ecx,eax
  neg    ecx
  cmovns eax,ecx
  mov    ecx,edx
  xor    edx,edx
  div    [rbx+EDITOR.row_height]                 ; je weiter weg, desto schneller
  inc    eax
  mov    edx,8
  cmp    eax,edx
  cmova  eax,edx
  imul   eax,ecx
  ret
.inside:
  xor    eax,eax
  ret
endp

; EDT_TIMER ist abgelaufen. Ausgabe: rax = Ergebnis der Nachricht WM_TIMER
func edt_OnTimer uses rbx rsi rdi, view:i
  mov    rbx,[view]
  mov    rsi,[rbx+VIEW.capture]
  test   rsi,rsi
  jz     .stop
  lea    rax,[edt_class]
  cmp    [rsi+OBJECT.class],rax
  jne    .stop
  cmp    [rsi+FIELD.clicks.count],1
  jne    .stop
  fastcall edt_Outside,rsi
  mov    edi,eax
  test   eax,eax
  jz     .stop
  sar    eax,31                                  ; edt_Hit geht selbst eine Reihe weiter
  or     eax,1
  mov    edx,edi
  sub    edx,eax
  jz     .pull
  fastcall edt_ScrollBy,rsi,edx
.pull:
  fastcall edt_Pull,rsi
  jmp    .done
.stop:
  invoke KillTimer,[rbx+VIEW.window],EDT_TIMER
.done:
  xor    eax,eax
  ret
endp

; --- Nachrichten und Zeichnen ---

; WGTCLASS.event
func edt_Event uses rbx rsi, editor:i, event:l, a:i, b:i
  mov    rbx,[editor]
  mov    eax,[event]
  cmp    eax,WGT_ON_MOVE
  je     .move
  cmp    eax,WGT_ON_WHEEL
  je     .wheel
  cmp    eax,WGT_ON_SIDEWHEEL
  je     .side
  cmp    eax,WGT_ON_SCROLL
  je     .scroll
  cmp    eax,WGT_ON_LAYOUT
  je     .layout
  cmp    eax,WGT_ON_MOVED
  je     .settle
  cmp    eax,WGT_ON_BARLESS
  je     .barless
  cmp    eax,WGT_ON_STATE
  jne    .field
  fastcall bar_Follow,[rbx+EDITOR.bar],dword [a]
  fastcall bar_Follow,[rbx+EDITOR.across],dword [a]
.field:
  fastcall fld_Event,rbx,[event],[a],[b]
  ret

.barless:
  cmp    dword [a],0
  jne    .no_across
  mov    [rbx+EDITOR.bar],0
  jmp    .unused
.no_across:
  mov    [rbx+EDITOR.across],0
  jmp    .unused

.layout:
  cmp    [rbx+EDITOR.across],0
  je     .unused
  mov    rcx,[rbx+WIDGET.view]
  mov    eax,[rcx+VIEW.dpi]
  cmp    eax,[rbx+EDITOR.dpi]
  jne    .refit
  cmp    [rbx+EDITOR.row_height],0
  je     .refit
  fastcall edt_Room,rbx
  cmp    eax,[rbx+EDITOR.room]
  je     .height
  cmp    [rbx+EDITOR.unwrapped],0
  je     .refit
  mov    [rbx+EDITOR.room],eax                   ; ohne Umbruch bleiben alle Reihen, wie sie sind
  jmp    .height
.refit:
  fastcall edt_TopText,rbx
  fastcall edt_Refit,rbx,eax
  jmp    .unused
.height:                                         ; der Text ist noch derselbe
  mov    eax,[rbx+EDITOR.top_part]
  or     eax,[rbx+EDITOR.top_row]
  jz     .reveal
  cmp    [rbx+EDITOR.ended],0
  je     .reveal
  fastcall edt_ToEnd,rbx
.reveal:
  mov    eax,[rbx+EDITOR.shows]
  xor    eax,1
  mov    [rbx+EDITOR.hold],eax
  fastcall edt_Update,rbx,1
  jmp    .unused
.settle:
  fastcall edt_Settle,rbx
.unused:
  xor    eax,eax
  ret

.move:
  fastcall edt_MouseMove,rbx,dword [a],dword [b]
  jmp    .used
.wheel:
  fastcall win_WheelLines                        ; Zeilen je Raste, negativ = eine Seite
  mov    esi,eax
  test   eax,eax
  jns    .lines
  fastcall edt_Page,rbx
  mov    esi,eax
.lines:
  fastcall win_WheelStep,addr rbx+EDITOR.wheel,dword [a],esi
  test   eax,eax                                 ; nur ein Bruchteil, zählt trotzdem als benutzt
  jz     .can_scroll
  fastcall edt_ScrollBy,rbx,eax
  ret
.can_scroll:
  fastcall bar_Shown,[rbx+EDITOR.bar]
  ret
.side:
  fastcall win_WheelLines
  imul   esi,eax,2                               ; eine Zeile ist zur Seite etwa vier Zeichen
  imul   esi,[rbx+EDITOR.row_height]
  test   eax,eax
  jns    .pixels
  mov    esi,[rbx+EDITOR.room]
.pixels:
  fastcall win_WheelStep,addr rbx+EDITOR.side,dword [a],esi
  test   eax,eax
  jz     .can_slide
  movsxd rdx,eax
  movsxd rax,[rbx+FIELD.scroll]
  add    rdx,rax
  fastcall edt_SlideTo,rbx,rdx
  ret
.can_slide:
  fastcall bar_Shown,[rbx+EDITOR.across]
  ret
.scroll:
  cmp    dword [b],0
  jne    .across
  fastcall edt_BarTo,rbx,[a]
  jmp    .used
.across:
  fastcall edt_SlideTo,rbx,[a]
.used:
  mov    eax,1
  ret
endp

; WGTCLASS.draw
func edt_Draw uses rbx rsi rdi r12 r13, editor:i, canvas:i
  mov    rbx,[editor]
  fastcall fld_DrawFrame,rbx,[canvas]
  cmp    [rbx+EDITOR.row_height],0
  je     .done
  cmp    [rbx+EDITOR.parts],0
  je     .done

  fastcall fld_Px,rbx,2                          ; den Clip stellt win_Paint wieder her
  mov    edi,eax
  fastcall ctl_Px,rbx,BAR_WIDTH
  mov    r12d,eax
  fastcall bar_Shown,[rbx+EDITOR.across]
  mov    r13d,[rbx+WIDGET.rect.bottom]           ; r13d = Unterkante des Texts
  test   eax,eax
  cmovz  eax,edi
  cmovnz eax,r12d
  sub    r13d,eax
  fastcall fld_Px,rbx,EDT_TOP
  cmp    [rbx+EDITOR.top_row],0                  ; sonst ragte die Reihe darüber in den Rand
  cmovne edi,eax
  fastcall fld_Px,rbx,FLD_CLIP
  mov    edx,[rbx+WIDGET.rect.left]
  add    edx,eax
  mov    r9d,[rbx+WIDGET.rect.right]
  sub    r9d,r12d
  sub    r9d,edx
  mov    r8d,[rbx+WIDGET.rect.top]
  add    r8d,edi
  mov    eax,r13d
  sub    eax,r8d
  fastcall gfx_ClipIntersect,[canvas],edx,r8d,r9d,eax

  fastcall fld_Px,rbx,FLD_INSET
  mov    r12d,eax
  add    r12d,[rbx+WIDGET.rect.left]
  sub    r12d,[rbx+FIELD.scroll]                 ; r12d, esi = linke obere Ecke des Abschnitts
  fastcall fld_Px,rbx,EDT_TOP
  mov    esi,eax
  add    esi,[rbx+WIDGET.rect.top]
  mov    eax,[rbx+EDITOR.top_row]
  imul   eax,[rbx+EDITOR.row_height]
  sub    esi,eax
  mov    edi,[rbx+EDITOR.top_part]
.next:
  cmp    edi,[rbx+EDITOR.count]
  jae    .done
  cmp    esi,r13d
  jge    .done
  fastcall edt_DrawPart,rbx,[canvas],edi,r12d,esi
  fastcall edt_Part,rbx,edi
  mov    eax,[rax+EDTPART.rows]
  imul   eax,[rbx+EDITOR.row_height]
  add    esi,eax
  inc    edi
  jmp    .next
.done:
  ret
endp

; Zeichnet einen Abschnitt. Eingabe: x, y = linke obere Ecke, zerstört: flüchtige Register
func edt_DrawPart uses rbx rsi rdi r12 r13 r14, editor:i, canvas:i, part:l, x:l, y:l
  locals
    .hit TXTHIT
  endl
  mov    rbx,[editor]
  fastcall edt_ShownIn,rbx,[part]
  mov    r14d,eax                                ; r14d = Stelle der laufenden Eingabe oder -1
  fastcall edt_Bounds,rbx,[part]
  mov    r12d,eax                                ; r12d, r13d = Anfang und Ende, edi = Anfang des nächsten
  mov    r13d,edx
  mov    edi,r8d
  cmp    r12d,r13d
  jne    .text
  test   r14d,r14d
  jns    .text
  cmp    r13d,edi                                ; leer, höchstens ausgewählt
  je     .done
  fastcall edt_IsPicked,rbx,r13d
  test   eax,eax
  jz     .done
.text:
  fastcall edt_Layout,rbx,[part]
  mov    rsi,rax
  test   rax,rax
  jz     .done
  fastcall ctl_Color,rbx,addr ctl_colors_text
  fastcall txt_Draw,[canvas],rsi,[x],[y],eax
  test   r14d,r14d
  jns    .composition
  cmp    [rbx+CONTROL.shown],0
  jne    .done
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .done
  fastcall edt_IsPicked,rbx,r13d
  test   eax,eax
  jz     .no_break
  cmp    r13d,edi
  je     .no_break
  mov    edx,r13d
  sub    edx,r12d
  fastcall txt_HitPosition,rsi,edx,addr .hit,0
  test   eax,eax
  jz     .no_break
  fastcall ctl_Px,rbx,EDT_STRIP
  mov    r8d,[.hit.x]
  add    r8d,[x]
  mov    r9d,[.hit.top]
  add    r9d,[y]
  mov    r10d,eax
  fastcall ctl_Fill,rbx,[canvas],r8d,r9d,r10d,[rbx+EDITOR.row_height],0,[ctl_colors_accent]
.no_break:
  fastcall fld_Edges,rbx
  cmp    eax,r12d
  cmovb  eax,r12d
  cmp    edx,r13d
  cmova  edx,r13d
  cmp    eax,edx
  jae    .done
  sub    edx,eax
  sub    eax,r12d
  mov    r10d,eax
  mov    r11d,edx
  fastcall fld_DrawRange,rbx,[canvas],rsi,[x],[y],r10d,r11d,0
.done:
  ret
.composition:                                    ; siehe fld_Draw
  fastcall fld_DrawRange,rbx,[canvas],rsi,[x],[y],r14d,[rbx+FIELD.ime_length],1
  mov    edi,[rbx+FIELD.ime_stop]
  sub    edi,[rbx+FIELD.ime_start]
  jz     .done
  add    r14d,[rbx+FIELD.ime_start]
  fastcall fld_DrawRange,rbx,[canvas],rsi,[x],[y],r14d,edi,2
  ret
endp

; Ist das Zeichen an dieser Stelle ausgewählt? Ausgabe: eax = 1 oder 0, zerstört: rdx, r8, r9
func edt_IsPicked, editor:i, position:l
  mov    r9d,edx
  fastcall fld_Edges,rcx
  mov    r8d,eax
  xor    eax,eax
  cmp    r9d,r8d
  jb     .done
  cmp    r9d,edx
  setb   al
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

edt_class CTLCLASS <<wgt_Destroy>,edt_Draw,edt_Event,ctl_Free,IDC_IBEAM>,CTL_FONT+CTL_TEXT+CTL_FIELD+CTL_STATE+CTL_LINES,\
                   WGT_FOCUSABLE,FLD_INSET,EDT_RIGHT,sizeof.EDITOR,UIA_EditControlTypeId,ACC_VALUE+ACC_TEXT+ACC_SCROLL
edt_break du 10,0
edt_tab   du 9,0
}
