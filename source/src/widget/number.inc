; widget/number.inc - Zahlenfeld: ein Textfeld, das nur Zahlen annimmt, mit zwei Pfeilen
;
; Ein NUMBER ist ein FIELD mit dem Flag FLD_NUMBER. Cursor, Auswahl, Verlauf und Zwischenablage kommen
; aus field.inc. Den Wert hält CONTROL.value: Er folgt dem Text, solange dort eine Zahl aus dem erlaubten
; Bereich steht. Beim Tippen darf es zwischendurch auch anders sein, sonst käme man bei 10 bis 20 nie über
; die 1 hinaus. Mit der Eingabetaste oder ohne Fokus räumt num_Settle auf.
;
; Auch mit Nachkommastellen ist der Wert eine ganze Zahl, sie zählt dann die kleinste Stelle: 1250 steht bei zwei
; Stellen als "12,50" da. So rundet beim Zählen nie etwas. Nur num_Format und num_Parse kennen das Komma.

NUM_BUTTON = 24                                  ; Breite der Pfeile
NUM_SIGN   = 8                                   ; Größe der Pfeilspitzen
extrn '__imp_GetLocaleInfoEx' as GetLocaleInfoEx:qword

NUM_MAX    = 11                                  ; Zeichen, so lang ist -2147483648, dazu eines für das Komma
NUM_PLACES = 9                                   ; so viele Nachkommastellen gibt es höchstens
NUM_HUGE   = 1 shl 40                            ; liegt außerhalb jedes Bereichs, ab da zählt num_Parse nicht weiter
NUM_PAGE   = 10                                  ; Schritte mit Bild auf und ab
NUM_TIMER  = 2                                   ; Nummer des Timers im Fenster der View, 1 gehört dem Tooltip
NUM_WAIT   = 400                                 ; ms, bis ein gehaltener Pfeil weiterzählt
NUM_REPEAT = 50                                  ; und dann der Abstand

struct NUMBER
  base  FIELD
  wheel dd ?                                     ; Rest des Mausrads
  held  dd ?                                     ; Pfeil unter der gedrückten Maustaste: 1 hoch, -1 runter, 0 keiner
  over  dd ?                                     ; ebenso der unter der Maus
  decimals dd ?                                  ; Nachkommastellen
  size  dd ?                                     ; ein Schritt, in der kleinsten Stelle
  point dd ?                                     ; Komma oder Punkt, gilt mit decimals > 0
ends

; Eingabefeld für Zahlen mit zwei Pfeilen am rechten Rand, Kommazahlen erlaubt NumberFieldSetDecimals. Der Wert beginnt bei minimum und bleibt
; im Bereich. Ändert ihn der Benutzer, kommt AUI::#Event_Change, auch schon beim Tippen, sobald eine
; erlaubte Zahl dasteht. Mit der Eingabetaste oder ohne Fokus wird aus allem anderen wieder eine Zahl aus dem
; Bereich. ControlSetValue, ControlGetValue und ControlSetRange gelten wie beim Slider, dazu
; TextFieldSetReadOnly und TextFieldSelect. ControlGetText liefert, was gerade dasteht.
; Ausgabe: Handle, bei Fehler 0
api NumberFieldCreate:i uses rbx rsi, view:i, x:l, y:l, width:l, height:l, minimum:l, maximum:l
  fastcall ctl_Create,addr num_class,[view],[x],[y],[width],[height],0,TXT_LEFT+TXT_MIDDLE
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall wgt_Get,rsi
  mov    rbx,rax
  mov    [rbx+FIELD.flags],FLD_NUMBER
  mov    [rbx+NUMBER.size],1
  mov    ecx,[minimum]
  mov    [rbx+CONTROL.value],ecx
  fastcall num_SetRange,rbx,[minimum],[maximum]
  test   eax,eax
  jz     .no_text
  mov    rax,rsi
  ret
.no_text:
  fastcall obj_Free,rsi
  xor    eax,eax
.failed:
  ret
endp

; Stellt ein Zahlenfeld auf Kommazahlen um. Es zeigt immer so viele Nachkommastellen, mit dem Zeichen aus den
; Einstellungen von Windows; tippen lassen sich Komma und Punkt. Wert und Bereich bleiben ganze Zahlen und zählen die
; kleinste Stelle: Bei zwei Stellen steht 1250 für 12,50, und ControlSetRange(feld, 0, 10000) erlaubt 0 bis 100. Beim
; Zählen rundet so nie etwas. Der Wert selbst ändert sich hier nicht.
; Eingabe: decimals = 0 bis 9, 0 = ganze Zahlen; anderes zählt wie der nächste erlaubte Wert
; Ausgabe: 1, bei Fehler 0
api NumberFieldSetDecimals:l uses rbx rsi, field:i, decimals:l
  fastcall num_Get,[field]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    eax,[decimals]
  xor    ecx,ecx
  test   eax,eax
  cmovs  eax,ecx
  mov    ecx,NUM_PLACES
  cmp    eax,ecx
  cmovg  eax,ecx
  cmp    eax,[rbx+NUMBER.decimals]
  je     .done
  mov    rsi,qword [rbx+NUMBER.decimals]
  mov    [rbx+NUMBER.decimals],eax
  fastcall num_Point
  mov    ecx,[rbx+NUMBER.point]
  mov    [decimals],ecx
  mov    [rbx+NUMBER.point],eax
  fastcall num_Put,rbx,[rbx+CONTROL.value]
  test   eax,eax
  jnz    .changed
  mov    [rbx+NUMBER.decimals],esi
  mov    ecx,[decimals]
  mov    [rbx+NUMBER.point],ecx
  ret
.changed:
  fastcall acc_NoteValue,rbx                     ; ein Screenreader kennt den Wert mit Komma
.done:
  mov    eax,1
.failed:
  ret
endp

; Ändert, wie weit Pfeile, Pfeiltasten und Mausrad zählen. Bild auf und ab zählen zehnmal so weit. Am Anfang ist es 1.
; Eingabe: units = Schritt in der kleinsten Stelle, bei zwei Nachkommastellen also 25 für 0,25; unter 1 zählt wie 1
; Ausgabe: 1, bei Fehler 0
api NumberFieldSetStep:l, field:i, units:l
  fastcall num_Get,[field]
  test   rax,rax
  jz     .failed
  mov    ecx,[units]
  mov    edx,1
  cmp    ecx,edx
  cmovl  ecx,edx
  mov    [rax+NUMBER.size],ecx
  mov    eax,1
.failed:
  ret
endp

; Wie ctl_Get, nur für Zahlenfelder. Ausgabe: rax = NUMBER, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func num_Get, control:i
  fastcall ctl_Get,[control],CTL_FIELD+CTL_RANGE
  ret
endp

; --- Zahl und Text ---

; Das Zeichen vor den Nachkommastellen aus den Einstellungen des Benutzers.
; Ausgabe: eax, zerstört: flüchtige Register
func num_Point
  locals
    .text rw 4
  endl
  mov    [.text],0
  invoke GetLocaleInfoEx,0,LOCALE_SDECIMAL,addr .text,4
  movzx  eax,[.text]
  cmp    eax,' '                                 ; was sich mit einer Zahl verwechseln ließe, taugt nicht
  jbe    .default
  cmp    eax,'-'
  je     .default
  lea    edx,[rax-'0']
  cmp    edx,9
  ja     .done
.default:
  mov    eax,'.'
.done:
  ret
endp

; 10 hoch Nachkommastellen, bei allen anderen Controls 1.
; Ausgabe: xmm0 = double, zerstört: rax, rcx
func num_Scale, control:i
  mov    eax,1
  cvtsi2sd xmm0,eax
  mov    rax,[rcx+OBJECT.class]
  mov    eax,[rax+CTLCLASS.caps]
  and    eax,CTL_FIELD+CTL_RANGE
  cmp    eax,CTL_FIELD+CTL_RANGE
  jne    .done
  mov    ecx,[rcx+NUMBER.decimals]
  mov    eax,1
.next:
  dec    ecx
  js     .set
  imul   eax,10
  jmp    .next
.set:
  cvtsi2sd xmm0,eax
.done:
  ret
endp

; Schreibt eine Zahl als Text. Eingabe: target = Platz für NUM_MAX+2 Zeichen
; Ausgabe: eax = Zeichen ohne die Null am Ende, zerstört: flüchtige Register
func num_Format uses rbx rdi, number:i, target:i, value:l
  locals
    .digits rw NUM_MAX+1
  endl
  mov    rbx,rcx
  mov    r11d,[rbx+NUMBER.decimals]
  mov    rcx,rdx
  mov    rdi,rdx
  mov    eax,r8d
  test   eax,eax
  jns    .split
  mov    word [rdi],'-'
  add    rdi,2
  neg    eax                                     ; -2147483648 bleibt so und ist ohne Vorzeichen richtig
.split:
  xor    r8d,r8d                                 ; r8d = Zeichen, r10d = Ziffern, von hinten nach vorn
  xor    r10d,r10d
  mov    r9d,10
.digit:
  xor    edx,edx
  div    r9d
  add    edx,'0'
  mov    [.digits+r8*2],dx
  inc    r8d
  inc    r10d
  cmp    r10d,r11d
  ja     .more
  jb     .digit                                  ; mit Nullen auffüllen
  mov    edx,[rbx+NUMBER.point]                  ; davor steht mindestens eine Ziffer
  mov    [.digits+r8*2],dx
  inc    r8d
  jmp    .digit
.more:
  test   eax,eax
  jnz    .digit
.copy:
  dec    r8d
  js     .end
  mov    ax,[.digits+r8*2]
  stosw
  jmp    .copy
.end:
  mov    word [rdi],0
  mov    rax,rdi
  sub    rax,rcx
  shr    eax,1
  ret
endp

; Liest die Zahl im Feld. Andere Zeichen als Ziffern, ein Vorzeichen davor und ein Komma kommen nicht hinein.
; Ausgabe: eax = 1, wenn dort eine steht, sonst 0, rdx = Zahl in der kleinsten Stelle, zerstört: rcx, r8 bis r11
func num_Parse uses rbx rsi, number:i
  mov    rbx,rcx
  mov    r11d,[rbx+NUMBER.decimals]              ; r11d = noch fehlende Stellen
  xor    r10d,r10d                               ; r10d = 1 nach dem Komma, esi = 1 nach einer Ziffer
  xor    esi,esi
  mov    r8d,[rcx+FIELD.length]
  mov    rcx,[rcx+CONTROL.text]
  xor    edx,edx
  xor    r9d,r9d                                 ; r9d = 1 negativ
  xor    eax,eax
  test   r8d,r8d
  jz     .none
  cmp    word [rcx],'-'
  jne    .next
  inc    r9d
  add    rcx,2
  dec    r8d
  jz     .none
.next:
  movzx  eax,word [rcx]
  add    rcx,2
  test   r11d,r11d                               ; bei ganzen Zahlen gibt es keins
  jz     .digit
  cmp    eax,[rbx+NUMBER.point]
  jne    .digit
  inc    r10d
  jmp    .step
.digit:
  lea    rdx,[rdx*5]
  lea    rdx,[rax+rdx*2-'0']
  mov    esi,1
  sub    r11d,r10d
.step:
  dec    r8d
  jnz    .next
  test   esi,esi                                 ; nur ein Komma
  jz     .none
  mov    rax,NUM_HUGE
.fill:
  dec    r11d
  js     .sign
  cmp    rdx,rax
  jae    .sign
  lea    rdx,[rdx*5]
  add    rdx,rdx
  jmp    .fill
.sign:
  mov    rax,rdx
  neg    rax
  test   r9d,r9d
  cmovnz rdx,rax
  mov    eax,1
  ret
.none:
  xor    eax,eax
  ret
endp

; Begrenzt eine Zahl auf den Bereich. Ausgabe: rax, zerstört: rcx, rdx
func num_Limit, number:i, value:i
  mov    rax,rdx
  movsxd rdx,[rcx+CONTROL.maximum]
  cmp    rax,rdx
  cmovg  rax,rdx
  movsxd rdx,[rcx+CONTROL.minimum]
  cmp    rax,rdx
  cmovl  rax,rdx
  ret
endp

; Setzt den Text auf eine Zahl und vergisst den Verlauf. Steht sie schon da, bleibt alles.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func num_Show uses rbx, number:i, value:l
  locals
    .text rw NUM_MAX+2
  endl
  mov    rbx,[number]
  fastcall num_Format,rbx,addr .text,[value]
  fastcall num_Equals,rbx,addr .text,eax
  test   eax,eax
  jnz    .done
  fastcall num_Put,rbx,[value]
.done:
  ret
endp

; Dasselbe auch dann, wenn sie schon da steht
func num_Put uses rbx, number:i, value:l
  locals
    .text rw NUM_MAX+2
  endl
  mov    rbx,[number]
  fastcall num_Format,rbx,addr .text,[value]
  fastcall fld_SetText,rbx,addr .text
  test   eax,eax
  jz     .done
  mov    edx,[rbx+FIELD.length]
  mov    r8d,edx
  fastcall fld_Select,rbx,edx,r8d
  mov    eax,1
.done:
  ret
endp

; Steht dieser Text schon im Feld? Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func num_Equals uses rsi rdi, number:i, text:i, count:l
  xor    eax,eax
  mov    rdi,[rcx+CONTROL.text]
  test   rdi,rdi                                 ; beim Anlegen
  jz     .done
  cmp    [rcx+FIELD.length],r8d
  jne    .done
  mov    rsi,rdx
  mov    ecx,r8d
  cmp    ecx,ecx                                 ; gleich, wenn es nichts zu vergleichen gibt
  repe   cmpsw
  sete   al
.done:
  ret
endp

; --- Vom Programm ---

; Setzt den Wert, begrenzt auf den Bereich. Bei einem Fehler ändert sich nichts.
; Ausgabe: rax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func num_SetValue uses rbx rsi, number:i, value:i
  mov    rbx,[number]
  fastcall num_Limit,rbx,[value]
  mov    rsi,rax
  fastcall num_Show,rbx,esi
  test   eax,eax
  jz     .failed
  fastcall ctl_SetValue,rbx,rsi
  mov    eax,1
.failed:
  ret
endp

; Setzt den Bereich und begrenzt den Wert darauf, sonst wie num_SetValue
func num_SetRange uses rbx rsi rdi, number:i, minimum:l, maximum:l
  mov    rbx,[number]
  mov    rsi,qword [rbx+CONTROL.minimum]         ; beide zusammen
  assert CONTROL.maximum = CONTROL.minimum+4
  mov    eax,[minimum]
  mov    ecx,[maximum]
  cmp    ecx,eax
  cmovl  ecx,eax
  mov    [rbx+CONTROL.minimum],eax
  mov    [rbx+CONTROL.maximum],ecx
  movsxd rdx,[rbx+CONTROL.value]
  fastcall num_SetValue,rbx,rdx
  test   eax,eax
  jz     .failed
  fastcall wgt_Invalidate,rbx                    ; die Pfeile, der Wert ist vielleicht derselbe
  mov    eax,1
  ret
.failed:
  mov    qword [rbx+CONTROL.minimum],rsi
  ret
endp

; --- Vom Benutzer: alle zerstören die flüchtigen Register ---

; Der Text ist ein anderer, von fld_Changed aufgerufen: Der Wert folgt, wenn es eine erlaubte Zahl ist
func num_Typed uses rbx rsi, number:i
  mov    rbx,[number]
  fastcall num_Parse,rbx
  test   eax,eax
  jz     .repaint
  mov    rsi,rdx
  fastcall num_Limit,rbx,rdx
  cmp    rax,rsi
  jne    .repaint
  fastcall ctl_SetValue,rbx,rsi
  test   eax,eax
  jz     .repaint
  fastcall wgt_Post,rbx,AUI_EVENT_CHANGE
.repaint:
  ret
endp

; Ersetzt den Text durch eine Zahl und markiert sie. Mehrere Schritte nacheinander macht Rückgängig auf
; einmal zurück
func num_Enter uses rbx, number:i, value:i
  locals
    .text  rw NUM_MAX+2
    .count dd ?
  endl
  mov    rbx,[number]
  test   [rbx+FIELD.flags],FLD_READONLY
  jnz    .done
  fastcall num_Limit,rbx,[value]
  mov    r10d,eax
  fastcall num_Format,rbx,addr .text,r10d
  mov    [.count],eax
  fastcall num_Equals,rbx,addr .text,eax
  test   eax,eax
  jnz    .select
  fastcall fld_Edit,rbx,0,[rbx+FIELD.length],addr .text,[.count],FLD_STEP
  test   eax,eax
  jz     .done
.select:
  mov    eax,[rbx+FIELD.group]
  mov    [.count],eax
  fastcall fld_Select,rbx,0,[rbx+FIELD.length]
  mov    eax,[.count]
  mov    [rbx+FIELD.group],eax
.done:
  ret
endp

; Zählt von der Zahl im Feld aus weiter, steht dort keine, vom Wert aus. Eingabe: delta = Schritte
func num_Step uses rbx, number:i, delta:l
  mov    rbx,[number]
  fastcall num_Parse,rbx
  test   eax,eax
  jnz    .limit
  movsxd rdx,[rbx+CONTROL.value]
.limit:
  fastcall num_Limit,rbx,rdx
  movsxd rdx,[delta]
  movsxd rcx,[rbx+NUMBER.size]
  imul   rdx,rcx
  add    rdx,rax
  fastcall num_Enter,rbx,rdx
  ret
endp

; Die Eingabe ist zu Ende: Aus einer Zahl außerhalb des Bereichs wird die nächste erlaubte, aus einem
; leeren Feld wieder der letzte Wert
func num_Settle uses rbx rsi, number:i
  mov    rbx,[number]
  fastcall num_Parse,rbx
  movsxd rsi,[rbx+CONTROL.value]
  test   eax,eax
  jz     .show
  fastcall num_Limit,rbx,rdx
  mov    rsi,rax
.show:
  fastcall num_Show,rbx,esi
  test   eax,eax
  jz     .done                                   ; kein Speicher, dann steht der Text eben noch da
  fastcall ctl_SetValue,rbx,rsi
  test   eax,eax
  jz     .done
  fastcall wgt_Post,rbx,AUI_EVENT_CHANGE
.done:
  ret
endp

; Darf dieser Text an die Stelle von start bis stop? Leerzeichen davor und dahinter zählen nicht. Anders als
; beim Textfeld kommt nichts teilweise hinein: Aus "1.234" oder "3,5" soll keine andere Zahl werden. Aus demselben Grund
; gilt der Punkt nur allein als Komma und das Komma als Punkt, so kommen sie beim Tippen an.
; Eingabe: text = Block, darf sich ändern
; Ausgabe: eax = Zeichen ab text, 0 = nein, zerstört: flüchtige Register
func num_Filter uses rbx rsi rdi r12, number:i, text:i, count:l, start:l, stop:l
  mov    rbx,rcx
  mov    rsi,rdx
  mov    rdi,rdx
.lead:
  test   r8d,r8d
  jz     .refused
  cmp    word [rsi],' '
  jne    .tail
  add    rsi,2
  dec    r8d
  jmp    .lead
.tail:
  cmp    word [rsi+r8*2-2],' '
  jne    .trimmed
  dec    r8d
  jmp    .tail
.trimmed:
  mov    eax,[rcx+FIELD.length]
  mov    r10d,[stop]
  sub    eax,r10d
  mov    rdx,[rcx+CONTROL.text]
  test   eax,eax
  jz     .no_rest
  cmp    word [rdx+r10*2],'-'                    ; vor das Vorzeichen kommt nichts
  je     .refused
.no_rest:
  add    eax,r9d
  add    eax,r8d
  mov    edx,NUM_MAX
  xor    r12d,r12d                               ; r12d = 1: Kommazahlen
  cmp    [rcx+NUMBER.decimals],0
  setne  r12b
  add    edx,r12d
  cmp    eax,edx
  ja     .refused
  mov    [count],r8d
  movzx  eax,word [rsi]
  cmp    r8d,1
  jne    .sign
  test   r12d,r12d
  jz     .sign
  mov    edx,[rcx+NUMBER.point]
  cmp    eax,','
  cmove  eax,edx
  cmp    eax,'.'
  cmove  eax,edx
  mov    [rsi],ax
.sign:
  cmp    eax,'-'
  jne    .digits
  test   r9d,r9d
  jnz    .refused
  cmp    [rcx+CONTROL.minimum],0
  jge    .refused
  jmp    .store
.digits:
  movzx  eax,word [rsi]
  lea    edx,[rax-'0']
  cmp    edx,9
  jbe    .store
  test   r12d,r12d
  jz     .refused
  cmp    eax,[rcx+NUMBER.point]
  jne    .refused
.store:
  add    rsi,2
  mov    [rdi],ax
  add    rdi,2
  dec    r8d
  jnz    .digits
  test   r12d,r12d
  jz     .taken

  ; Zusammen mit dem Rest darf es nur ein Komma geben und dahinter nicht zu viele Stellen
  mov    r11d,-1                                 ; r11d = Stellen hinter dem Komma, -1 = noch keins
  mov    eax,[count]
  lea    rdx,[rax*2]
  mov    r12,rdi
  sub    r12,rdx                                 ; r12 = der bereinigte Text
  mov    rdi,[rbx+CONTROL.text]
  fastcall num_Places,rbx,rdi,[start],r11d
  fastcall num_Places,rbx,r12,[count],eax
  mov    r9d,eax
  mov    r8d,[rbx+FIELD.length]
  mov    r10d,[stop]
  sub    r8d,r10d
  lea    rdx,[rdi+r10*2]
  fastcall num_Places,rbx,rdx,r8d,r9d
  cmp    eax,[rbx+NUMBER.decimals]
  jg     .refused
.taken:
  mov    eax,[count]
  ret
.refused:
  xor    eax,eax
  ret
endp

; Zählt die Stellen hinter dem Komma in einem Teil einer Zahl.
; Eingabe: places = Stellen davor, -1 = noch kein Komma
; Ausgabe: eax = places für den nächsten Teil, NUM_HUGE shr 20 oder mehr nach einem zweiten Komma
; Zerstört: rdx, r8, r10
func num_Places, number:i, text:i, count:l, places:l
  mov    eax,r9d
.next:
  dec    r8d
  js     .done
  movzx  r10d,word [rdx]
  add    rdx,2
  cmp    r10d,[rcx+NUMBER.point]
  jne    .digit
  test   eax,eax
  js     .point
  add    eax,NUM_HUGE shr 20
.point:
  add    eax,1
  jmp    .next
.digit:
  cmp    eax,-1
  je     .next
  inc    eax
  jmp    .next
.done:
  ret
endp

; --- Pfeile ---

; Welcher Pfeil liegt an dieser Stelle? Eingabe: x, y in Pixeln der View
; Ausgabe: eax = 1 hoch, -1 runter, 0 keiner, zerstört: flüchtige Register
func num_ButtonAt uses rbx, number:i, x:l, y:l
  mov    rbx,[number]
  fastcall ctl_Px,rbx,NUM_BUTTON
  mov    ecx,[rbx+WIDGET.rect.right]
  sub    ecx,eax
  xor    eax,eax
  cmp    [x],ecx
  jl     .done
  fastcall ctl_Middle,rbx,0
  mov    ecx,1
  cmp    [y],eax
  mov    eax,-1
  cmovl  eax,ecx
.done:
  ret
endp

; Merkt sich den Pfeil unter der Maus. Eingabe: button = 1, -1 oder 0
func num_SetOver, number:i, button:l
  cmp    [rcx+NUMBER.over],edx
  je     .done
  mov    [rcx+NUMBER.over],edx
  fastcall wgt_Invalidate,rcx
.done:
  ret
endp

; Die Maustaste ist oben oder der Vorgang abgebrochen
func num_Release uses rbx, number:i
  mov    rbx,[number]
  cmp    [rbx+NUMBER.held],0
  je     .done
  mov    [rbx+NUMBER.held],0
  mov    rax,[rbx+WIDGET.view]
  invoke KillTimer,[rax+VIEW.window],NUM_TIMER
  fastcall wgt_Invalidate,rbx
.done:
  ret
endp

; Ein Pfeil bleibt gedrückt. Steht die Maus gerade daneben, pausiert er.
; Ausgabe: rax = Ergebnis der Nachricht WM_TIMER
func num_OnTimer uses rbx rsi, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  mov    rsi,[rbx+VIEW.capture]
  test   rsi,rsi
  jz     .stop
  lea    rax,[num_class]
  cmp    [rsi+OBJECT.class],rax
  jne    .stop
  cmp    [rsi+NUMBER.held],0
  je     .stop
  invoke SetTimer,[rbx+VIEW.window],NUM_TIMER,NUM_REPEAT,0
  mov    eax,[rsi+NUMBER.over]
  cmp    eax,[rsi+NUMBER.held]
  jne    .done
  fastcall num_Step,rsi,eax
  jmp    .done
.stop:
  invoke KillTimer,[rbx+VIEW.window],NUM_TIMER
.done:
  xor    eax,eax
  ret
endp

; --- Nachrichten und Zeichnen ---

; WGTCLASS.event
func num_Event uses rbx, number:i, event:l, a:i, b:i
  mov    rbx,[number]
  mov    eax,[event]
  cmp    eax,WGT_ON_KEYDOWN
  je     .key
  cmp    eax,WGT_ON_WHEEL
  je     .wheel
  cmp    eax,WGT_ON_DOWN
  je     .down
  cmp    eax,WGT_ON_MOVE
  je     .move
  cmp    eax,WGT_ON_HOVER
  je     .hover
  cmp    eax,WGT_ON_UP
  je     .up
  cmp    eax,WGT_ON_CANCEL
  je     .up
  cmp    eax,WGT_ON_STATE
  je     .state
.field:
  fastcall fld_Event,rbx,[event],[a],[b]
  ret

.key:
  mov    rcx,[a]
  mov    edx,1
  cmp    rcx,VK_UP
  je     .step
  mov    edx,NUM_PAGE
  cmp    rcx,VK_PRIOR
  je     .step
  mov    edx,-1
  cmp    rcx,VK_DOWN
  je     .step
  mov    edx,-NUM_PAGE
  cmp    rcx,VK_NEXT
  je     .step
  cmp    rcx,VK_RETURN
  jne    .field
  fastcall num_Settle,rbx
  jmp    .field                                  ; das meldet sie, siehe fld_Submit
.step:
  fastcall num_Step,rbx,edx
  jmp    .used

.wheel:                                          ; ohne Fokus scrollt, worin es liegt
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .unused
  fastcall win_WheelStep,addr rbx+NUMBER.wheel,dword [a],1
  neg    eax
  jz     .used
  fastcall num_Step,rbx,eax
  jmp    .used

.down:
  fastcall num_ButtonAt,rbx,dword [a],dword [b]
  test   eax,eax
  jz     .field
  mov    [rbx+FIELD.clicks.count],0                    ; Ziehen wählt keinen Text aus
  test   [rbx+FIELD.flags],FLD_READONLY
  jnz    .used
  mov    [rbx+NUMBER.held],eax
  mov    [rbx+NUMBER.over],eax
  fastcall num_Step,rbx,eax
  fastcall wgt_Invalidate,rbx
  mov    rax,[rbx+WIDGET.view]
  invoke SetTimer,[rax+VIEW.window],NUM_TIMER,NUM_WAIT,0 ; ohne ihn zählt er nur einmal
  jmp    .used
.move:
  cmp    [rbx+NUMBER.held],0
  je     .field
  jmp    .used
.hover:
  fastcall num_ButtonAt,rbx,dword [a],dword [b]
  fastcall num_SetOver,rbx,eax
  jmp    .used
.up:
  fastcall num_Release,rbx
  jmp    .used

.state:
  test   [rbx+WIDGET.flags],WGT_HOVER
  jnz    .hovered
  fastcall num_SetOver,rbx,0
.hovered:
  fastcall fld_Event,rbx,[event],[a],[b]
  test   dword [a],WGT_FOCUSED
  jz     .unused
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jnz    .unused
  fastcall num_Settle,rbx
.unused:
  xor    eax,eax
  ret
.used:
  mov    eax,1
  ret
endp

; WGTCLASS.draw
func num_Draw uses rbx rsi, number:i, canvas:i
  locals
    .clip rd 4
  endl
  mov    rbx,[number]
  mov    rsi,[canvas]
  movups xmm0,dqword [rsi+GFXCANVAS.clip_left]
  movups dqword [.clip],xmm0
  fastcall fld_Draw,rbx,rsi
  movups xmm0,dqword [.clip]
  movups dqword [rsi+GFXCANVAS.clip_left],xmm0
  fastcall num_Glyph,[rbx+WIDGET.view],0
  fastcall num_DrawButton,rbx,rsi,rax,1
  fastcall num_Glyph,[rbx+WIDGET.view],1
  fastcall num_DrawButton,rbx,rsi,rax,-1
  ret
endp

; Der kleine Pfeil nach oben (down = 0) oder unten, auch für Tabelle und Menü.
; Ausgabe: rax = TXTLAYOUT, bei Fehler 0, zerstört: flüchtige Register
func num_Glyph, view:i, down:l
  mov    r10,rcx
  test   edx,edx
  jnz    .down
  fastcall ctl_Glyph,r10,addr r10+VIEW.more,addr ctl_chevron_font,addr num_up_text,NUM_SIGN
  ret
.down:
  fastcall ctl_Glyph,r10,addr r10+VIEW.less,addr ctl_chevron_font,addr ctl_chevron_text,NUM_SIGN
  ret
endp

; Zeichnet einen Pfeil. Geht es in dieser Richtung nicht weiter, sieht er gesperrt aus.
; Eingabe: sign = TXTLAYOUT oder 0, button = 1 oder -1, zerstört: flüchtige Register
func num_DrawButton uses rbx rsi rdi r12 r13 r14, number:i, canvas:i, sign:i, button:l
  mov    rbx,[number]
  fastcall ctl_Px,rbx,2                          ; esi, edi = linke obere Ecke, r12d, r13d = Größe
  mov    r14d,eax
  fastcall ctl_Px,rbx,NUM_BUTTON
  mov    esi,[rbx+WIDGET.rect.right]
  sub    esi,eax
  mov    r12d,eax
  sub    r12d,r14d
  fastcall ctl_Middle,rbx,0
  mov    edi,eax
  mov    r13d,[rbx+WIDGET.rect.bottom]
  sub    r13d,r14d
  sub    r13d,edi
  cmp    [button],0
  jl     .placed
  mov    edi,[rbx+WIDGET.rect.top]
  add    edi,r14d
  mov    r13d,eax
  sub    r13d,edi
.placed:
  mov    r14d,[ctl_colors_text+CTL_DISABLED*4]   ; r14d = Farbe
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jz     .sign
  test   [rbx+FIELD.flags],FLD_READONLY
  jnz    .sign
  mov    eax,[rbx+CONTROL.value]
  mov    ecx,[rbx+CONTROL.minimum]
  cmp    [button],0
  cmovg  ecx,[rbx+CONTROL.maximum]
  cmp    eax,ecx
  je     .sign
  mov    r14d,[ctl_colors_text]
  mov    eax,[button]
  cmp    eax,[rbx+NUMBER.over]
  jne    .sign
  mov    r10d,[ctl_colors_row+CTL_HOVER*4]
  cmp    eax,[rbx+NUMBER.held]
  jne    .fill
  mov    r10d,[ctl_colors_row+CTL_PRESSED*4]
  mov    r14d,[ctl_colors_row_text+CTL_PRESSED*4]
.fill:
  mov    r11d,r13d
  fastcall ctl_Fill,rbx,[canvas],esi,edi,r12d,r11d,3,r10d
.sign:
  cmp    [sign],0
  je     .done
  fastcall ctl_Px,rbx,CTL_BOX                    ; das Zeichen steht mittig in diesem Quadrat
  sub    r12d,eax
  sar    r12d,1
  add    r12d,esi
  sub    r13d,eax
  sar    r13d,1
  add    r13d,edi
  fastcall txt_Draw,[canvas],[sign],r12d,r13d,r14d
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

num_class CTLCLASS <<wgt_Destroy>,num_Draw,num_Event,ctl_Free,IDC_IBEAM>,CTL_FONT+CTL_FIELD+CTL_STATE+CTL_VALUE+CTL_RANGE,\
                   WGT_FOCUSABLE,FLD_INSET,FLD_INSET+NUM_BUTTON,sizeof.NUMBER,UIA_SpinnerControlTypeId,\
                   ACC_RANGE+ACC_TEXT
num_up_text dw 0E70Eh,0
}
