; access/range.inc - der Text eines Textfelds für Screenreader, siehe access.inc
;
; Ein Textbereich merkt sich Anfang und Ende im Text. Ändert sich der Text, passt acc_Settle beide beim
; nächsten Aufruf an. Einheiten sind Zeichen und Wort, im Editor auch Zeile und Absatz, alles Größere ist der ganze
; Text. Die Grenzen sind dieselben, an denen auch der Cursor hält. Passwortfelder bieten das alles nicht an.
; Während einer laufenden Eingabe der Eingabemethode passt das Layout nicht zum Text, solange gibt es nur
; den ganzen Text als Einheit.

; Ausgabe: eax, edx = Anfang und Ende des Bereichs, zerstört: flüchtige Register
func acc_Range, request:i, field:i
  fastcall acc_Settle,[rcx+ACCCALL.object],rdx
  ret
endp

; Begrenzt einen Bereich auf den Text. Enden, die mitten in einem Zeichen liegen, nehmen es ganz hinein.
; Ausgabe: eax, edx = Anfang und Ende, zerstört: flüchtige Register
func acc_Settle uses rbx rsi rdi r12, range:i, field:i
  locals
    .hit TXTHIT
  endl
  mov    rbx,[range]
  mov    rdi,[field]
  mov    eax,[rdi+FIELD.length]
  mov    esi,[rbx+ACCOBJECT.start]
  cmp    esi,eax
  cmova  esi,eax
  mov    r12d,[rbx+ACCOBJECT.stop]
  cmp    r12d,eax
  cmova  r12d,eax
  cmp    [rdi+CONTROL.shown],0
  jne    .store
  fastcall fld_Locate,rdi,esi,addr .hit
  test   eax,eax
  jz     .store
  cmp    esi,r12d
  mov    esi,[.hit.start]
  cmove  r12d,esi
  je     .store
  fastcall fld_Locate,rdi,r12d,addr .hit
  test   eax,eax
  jz     .store
  cmp    r12d,[.hit.start]
  cmovne r12d,[.hit.stop]
.store:
  mov    [rbx+ACCOBJECT.start],esi
  mov    [rbx+ACCOBJECT.stop],r12d
  mov    eax,esi
  mov    edx,r12d
  ret
endp

; Legt einen Bereich an. Ausgabe: rax = ACCOBJECT, bei Fehler 0, zerstört: flüchtige Register
func acc_MakeRange, field:i, start:l, stop:l
  fastcall acc_Make,addr acc_kind_range,[field],-1
  test   rax,rax
  jz     .done
  mov    ecx,[start]
  mov    [rax+ACCOBJECT.start],ecx
  mov    ecx,[stop]
  mov    [rax+ACCOBJECT.stop],ecx
.done:
  ret
endp

; Ein Bereich, den der Screenreader als Parameter übergibt. Es muss einer von diesem Feld sein.
; Ausgabe: rax = ACCOBJECT oder 0, auf den Text begrenzt, zerstört: flüchtige Register
func acc_OtherRange, range:i, field:i
  test   rcx,rcx
  jz     .none
  lea    r8,[acc_vt_range]
  cmp    [rcx],r8
  jne    .none
  mov    r8,[rdx+OBJECT.handle]
  cmp    [rcx+ACCOBJECT.handle],r8
  jne    .none
  fastcall acc_Settle,rcx,rdx
  mov    rax,[range]
  ret
.none:
  xor    eax,eax
  ret
endp

; Geht eine Einheit weiter oder zurück. Eingabe: unit = TextUnit_...
; Ausgabe: eax = neue Stelle, am Rand dieselbe, zerstört: flüchtige Register
func acc_UnitStep, field:i, position:l, unit:l, backwards:l
  mov    eax,[unit]
  xor    r9d,r9d
  cmp    [rcx+CONTROL.shown],0
  jne    .whole
  cmp    eax,TextUnit_Character
  je     .step
  inc    r9d
  cmp    eax,TextUnit_Word
  je     .step
  fastcall acc_IsLine,rcx,rax
  test   eax,eax
  jnz    .line
  mov    rcx,[field]
.whole:
  xor    eax,eax
  cmp    [backwards],0
  cmove  eax,[rcx+FIELD.length]
  ret
.step:
  fastcall fld_Step,rcx,edx,[backwards],r9d
  ret
.line:
  shr    eax,1
  mov    r8d,eax
  mov    edx,[position]
  cmp    [backwards],0
  je     .forward
  test   edx,edx
  jz     .start
  dec    edx
  fastcall edt_LineAt,[field],edx,r8d
  ret
.start:
  xor    eax,eax
  ret
.forward:
  fastcall edt_LineAt,[field],edx,r8d
  mov    eax,edx
  ret
endp

; Kennt das Feld Zeile und Absatz? Ausgabe: eax = 1 bei einer Zeile, 2 bei einem Absatz, sonst 0
; Zerstört: rdx
func acc_IsLine, field:i, unit:l
  xor    eax,eax
  mov    r8,[rcx+OBJECT.class]
  test   [r8+CTLCLASS.caps],CTL_LINES
  jz     .done
  sub    edx,TextUnit_Line-1
  cmp    edx,2
  cmovbe eax,edx
.done:
  ret
endp
assert TextUnit_Paragraph = TextUnit_Line+1

; Die Einheit, zu der eine Stelle gehört. Zu einem Wort zählen auch die Leerzeichen dahinter.
; Ausgabe: eax, edx = Anfang und Ende, am Ende des Texts leer, zerstört: flüchtige Register
func acc_UnitAt uses rbx rsi rdi, field:i, position:l, unit:l
  mov    rbx,[field]
  mov    esi,[position]
  cmp    [rbx+CONTROL.shown],0
  jne    .whole
  cmp    [unit],TextUnit_Character
  je     .small
  cmp    [unit],TextUnit_Word
  je     .small
  fastcall acc_IsLine,rbx,[unit]
  test   eax,eax
  jz     .whole
  shr    eax,1
  mov    r8d,eax
  fastcall edt_LineAt,rbx,esi,r8d
  ret
.whole:
  xor    eax,eax
  mov    edx,[rbx+FIELD.length]
  ret
.small:
  mov    eax,esi
  mov    edx,esi
  cmp    esi,[rbx+FIELD.length]
  jae    .done
  cmp    [unit],TextUnit_Character
  je     .stop
  fastcall fld_Class,rbx,esi
  mov    edi,eax
  fastcall fld_Run,rbx,esi,1,edi
  mov    esi,eax
  cmp    edi,FLD_SPACE
  jne    .stop
  test   esi,esi                                 ; der Text beginnt mit Leerzeichen
  jz     .stop
  fastcall fld_Prev,rbx,esi
  fastcall fld_Class,rbx,eax
  fastcall fld_Run,rbx,esi,1,eax
  mov    esi,eax
.stop:
  fastcall acc_UnitStep,rbx,esi,[unit],0
  mov    edx,eax
  mov    eax,esi
.done:
  ret
endp

; Alle Methoden: func(ACCCALL, FIELD), Ausgabe eax = HRESULT, zerstört: flüchtige Register

; --- ITextProvider ---

func acc_GetTextSelection uses rbx, request:i, field:i
  mov    rbx,rcx
  fastcall fld_Edges,[field]
  mov    r8d,edx
  mov    edx,eax
  fastcall acc_MakeRange,[field],edx,r8d
  fastcall acc_PutArray,[rbx+ACCCALL.a],1,rax
  ret
endp

func acc_GetVisibleText uses rbx rsi, request:i, field:i
  locals
    .hit TXTHIT
  endl
  mov    rbx,[field]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  fastcall edt_Visible,rbx
  mov    esi,eax
  mov    r8d,edx
  jmp    .create
.no_lines:
  xor    esi,esi
  fastcall fld_Px,rbx,FLD_INSET
  mov    edx,[rbx+WIDGET.rect.left]
  add    edx,eax
  fastcall fld_HitMouse,rbx,edx,0,addr .hit
  test   eax,eax
  cmovnz esi,[.hit.start]
  fastcall fld_Px,rbx,FLD_INSET
  mov    edx,[rbx+WIDGET.rect.right]
  sub    edx,eax
  fastcall fld_HitMouse,rbx,edx,0,addr .hit
  test   eax,eax
  mov    r8d,[rbx+FIELD.length]
  cmovnz r8d,[.hit.stop]
  cmp    r8d,esi
  cmovb  r8d,esi
.create:
  fastcall acc_MakeRange,rbx,esi,r8d
  mov    rcx,[request]
  fastcall acc_PutArray,[rcx+ACCCALL.a],1,rax
  ret
endp

func acc_GetTextAt uses rbx, request:i, field:i
  locals
    .point POINT
    .hit   TXTHIT
  endl
  mov    rbx,[field]
  mov    rax,[rcx+ACCCALL.a]                     ; zwei double
  test   rax,rax
  jz     .invalid
  cvttsd2si edx,qword [rax]
  mov    [.point.x],edx
  cvttsd2si edx,qword [rax+8]
  mov    [.point.y],edx
  mov    rax,[rbx+WIDGET.view]
  invoke ScreenToClient,[rax+VIEW.window],addr .point
  fastcall fld_HitMouse,rbx,[.point.x],[.point.y],addr .hit
  test   eax,eax
  jz     .failed
  fastcall acc_MakeRange,rbx,[.hit.edge],[.hit.edge]
  mov    rcx,[request]
  fastcall acc_Put,[rcx+ACCCALL.b],rax
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
.failed:
  mov    eax,E_FAIL
  ret
endp

func acc_GetDocument uses rbx, request:i, field:i
  mov    rbx,rcx
  mov    r8d,[rdx+FIELD.length]
  fastcall acc_MakeRange,[field],0,r8d
  fastcall acc_Put,[rbx+ACCCALL.a],rax
  ret
endp

func acc_GetTextMode, request:i, field:i
  mov    rcx,[rcx+ACCCALL.a]
  mov    dword [rcx],SupportedTextSelection_Single
  xor    eax,eax
  ret
endp

; --- ITextRangeProvider ---

func acc_CloneRange uses rbx, request:i, field:i
  mov    rbx,rcx
  fastcall acc_Range,rcx,rdx
  mov    r8d,edx
  mov    edx,eax
  fastcall acc_MakeRange,[field],edx,r8d
  fastcall acc_Put,[rbx+ACCCALL.a],rax
  ret
endp

func acc_CompareRange uses rbx rsi rdi, request:i, field:i
  mov    rbx,rcx
  fastcall acc_Range,rcx,rdx
  mov    esi,eax
  mov    edi,edx
  fastcall acc_OtherRange,[rbx+ACCCALL.a],[field]
  test   rax,rax
  jz     .done                                   ; auch ein fremder Bereich ist nur ein anderer
  xor    ecx,ecx
  sub    esi,[rax+ACCOBJECT.start]
  sub    edi,[rax+ACCOBJECT.stop]
  or     esi,edi
  setz   cl
  mov    rax,[rbx+ACCCALL.b]
  mov    [rax],ecx
.done:
  xor    eax,eax
  ret
endp

; Abstand zweier Enden, negativ, wenn das eigene davor liegt
func acc_CompareEnds uses rbx rsi, request:i, field:i
  mov    rbx,rcx
  fastcall acc_Range,rcx,rdx
  mov    esi,eax
  cmp    dword [rbx+ACCCALL.a],TextPatternRangeEndpoint_Start
  cmovne esi,edx
  fastcall acc_OtherRange,[rbx+ACCCALL.b],[field]
  test   rax,rax
  jz     .invalid
  mov    ecx,[rax+ACCOBJECT.start]
  cmp    dword [rbx+ACCCALL.c],TextPatternRangeEndpoint_Start
  cmovne ecx,[rax+ACCOBJECT.stop]
  sub    esi,ecx
  mov    rax,[rbx+ACCCALL.d]
  mov    [rax],esi
  xor    eax,eax
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

func acc_ExpandRange uses rbx, request:i, field:i
  mov    rbx,rcx
  cmp    dword [rbx+ACCCALL.a],TextUnit_Document
  ja     .invalid
  fastcall acc_Range,rcx,rdx
  mov    edx,eax
  fastcall acc_UnitAt,[field],edx,dword [rbx+ACCCALL.a]
  mov    rcx,[rbx+ACCCALL.object]
  mov    [rcx+ACCOBJECT.start],eax
  mov    [rcx+ACCOBJECT.stop],edx
  xor    eax,eax
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

func acc_FindText uses rbx rsi rdi r12 r13, request:i, field:i
  mov    rbx,rcx
  mov    rcx,[rbx+ACCCALL.a]
  test   rcx,rcx
  jz     .invalid
  invoke lstrlenW,rcx
  mov    r12d,eax                                ; r12d = Länge des Gesuchten
  test   eax,eax
  jz     .invalid
  fastcall acc_Range,rbx,[field]
  mov    esi,eax                                 ; esi, edi = erste und letzte mögliche Stelle
  mov    edi,edx
  sub    edi,r12d
.next:
  cmp    esi,edi
  jg     .done
  mov    r13d,esi
  cmp    dword [rbx+ACCCALL.b],0
  cmovne r13d,edi
  mov    rax,[field]
  mov    rcx,[rax+CONTROL.text]
  lea    rcx,[rcx+r13*2]
  xor    eax,eax
  cmp    dword [rbx+ACCCALL.c],0
  setne  al
  invoke CompareStringOrdinal,rcx,r12d,[rbx+ACCCALL.a],r12d,eax
  cmp    eax,CSTR_EQUAL
  je     .found
  cmp    dword [rbx+ACCCALL.b],0
  jne    .back
  inc    esi
  jmp    .next
.back:
  dec    edi
  jmp    .next
.found:
  lea    r8d,[r13+r12]
  fastcall acc_MakeRange,[field],r13d,r8d
  fastcall acc_Put,[rbx+ACCCALL.d],rax
  ret
.done:                                           ; nicht gefunden: 0
  xor    eax,eax
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

; Schrift und Schreibschutz, sonst gibt es keine Formatierung
func acc_GetAttribute uses rbx, request:i, field:i
  mov    rbx,[rcx+ACCCALL.b]
  mov    eax,dword [rcx+ACCCALL.a]
  cmp    eax,UIA_FontNameAttributeId
  je     .font
  cmp    eax,UIA_FontSizeAttributeId
  je     .size
  cmp    eax,UIA_IsReadOnlyAttributeId
  je     .readonly
  fastcall [acc_UiaGetReservedNotSupportedValue],addr rbx+8
  test   eax,eax
  js     .done
  mov    dword [rbx],VT_UNKNOWN
.done:
  ret
.font:
  lea    r8,[ctl_font_name]
  mov    rax,[rdx+CONTROL.font]
  test   rax,rax
  jz     .named
  mov    r8,[rax+FNTDATA.family]
.named:
  fastcall acc_SetVariant,rbx,VT_BSTR,r8,-1
  ret
.size:
  movss  xmm0,[fnt_twelve]
  cmp    [rdx+CONTROL.font],0
  je     .sized
  movss  xmm0,[rdx+CONTROL.font_size]
.sized:
  cvtss2sd xmm0,xmm0
  mulsd  xmm0,[acc_points]
  movq   r8,xmm0
  fastcall acc_SetVariant,rbx,VT_R8,r8,0
  ret
.readonly:
  mov    eax,[rdx+FIELD.flags]
  and    eax,FLD_READONLY
  fastcall acc_SetVariant,rbx,VT_BOOL,rax,0
  ret
endp

; Rechtecke auf dem Bildschirm, je vier double, nur was zu sehen ist
func acc_GetTextBounds uses rbx rsi rdi r12 r13, request:i, field:i
  locals
    .part   RECT
    .bounds rq 4
    .count  dd ?
    .index  dd ?
    .start  dd ?
    .length dd ?
  endl
  mov    rbx,[field]
  xor    esi,esi                                 ; rsi = Block mit Rechtecken, r12d = Zahl der sichtbaren
  xor    r12d,r12d
  fastcall acc_Range,rcx,rdx
  mov    [.start],eax
  sub    edx,eax
  mov    [.length],edx
  jz     .create
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jnz    .lines
  fastcall ctl_Layout,rbx
  test   rax,rax
  jz     .no_memory
  mov    edx,[.start]
  mov    r8d,edx
  add    r8d,[.length]
  cmp    [rbx+CONTROL.shown],0
  je     .plain
  mov    ecx,[rbx+FIELD.ime_length]              ; hinter dem Cursor ist alles um die laufende Eingabe verschoben
  lea    r9d,[rdx+rcx]
  add    ecx,r8d
  cmp    edx,[rbx+FIELD.caret]
  cmovae edx,r9d
  cmp    r8d,[rbx+FIELD.caret]
  cmova  r8d,ecx
.plain:
  sub    r8d,edx
  fastcall txt_RangeRects,rax,edx,r8d,addr .count
  jmp    .rects
.lines:
  mov    r8d,[.start]
  add    r8d,[.length]
  fastcall edt_RangeRects,rbx,[.start],r8d,addr .count
.rects:
  mov    rsi,rax
  test   rax,rax
  jz     .no_memory
  fastcall acc_Visible,rbx,addr .part
  fastcall fld_Px,rbx,FLD_INSET
  mov    r13d,[rbx+WIDGET.rect.left]             ; r13d = Anfang des Texts in Pixeln der View
  add    r13d,eax
  sub    r13d,[rbx+FIELD.scroll]
  mov    rdi,rsi
.rect:
  dec    [.count]
  js     .create
  mov    eax,[rbx+WIDGET.rect.top]
  add    [rdi+RECT.left],r13d
  add    [rdi+RECT.right],r13d
  add    [rdi+RECT.top],eax
  add    [rdi+RECT.bottom],eax
  fastcall wgt_Limit,rdi,addr .part
  mov    eax,[rdi+RECT.left]
  cmp    eax,[rdi+RECT.right]
  jge    .skip
  mov    eax,[rdi+RECT.top]
  cmp    eax,[rdi+RECT.bottom]
  jge    .skip
  fastcall acc_ToScreen,[rbx+WIDGET.view],rdi
  movups xmm0,dqword [rdi]                       ; die sichtbaren nach vorn
  mov    eax,r12d
  shl    eax,4
  movups dqword [rsi+rax],xmm0
  inc    r12d
.skip:
  add    rdi,sizeof.RECT
  jmp    .rect

.create:
  lea    r8d,[r12*4]
  fastcall [acc_SafeArrayCreateVector],VT_R8,0,r8d
  mov    rdi,rax
  test   rax,rax
  jz     .put
  xor    r13d,r13d
.element:
  lea    eax,[r12*4]
  cmp    r13d,eax
  jae    .put
  test   r13d,3
  jnz    .value
  lea    edx,[r13*4]
  add    rdx,rsi
  fastcall acc_SetBounds,addr .bounds,rdx
.value:
  mov    [.index],r13d
  mov    eax,r13d
  and    eax,3
  lea    r8,[.bounds]
  lea    r8,[r8+rax*8]
  fastcall [acc_SafeArrayPutElement],rdi,addr .index,r8
  inc    r13d
  test   eax,eax
  jns    .element
  fastcall [acc_SafeArrayDestroy],rdi
.no_memory:
  xor    edi,edi
.put:
  fastcall mem_Free,rsi
  mov    rcx,[request]
  fastcall acc_Put,[rcx+ACCCALL.a],rdi
  ret
endp

func acc_GetEnclosing, request:i, field:i
  fastcall acc_PutElement,[rcx+ACCCALL.a],[field],-1
  ret
endp

; Eingabe: höchstens so viele Zeichen, -1 = alle
func acc_GetRangeText uses rbx, request:i, field:i
  mov    rbx,rcx
  cmp    dword [rbx+ACCCALL.a],-1
  jl     .invalid
  fastcall acc_Range,rcx,rdx
  sub    edx,eax
  xor    ecx,ecx
  cmovs  edx,ecx
  mov    ecx,dword [rbx+ACCCALL.a]               ; -1 ist ohne Vorzeichen die größte Zahl
  cmp    edx,ecx
  cmova  edx,ecx
  mov    r8d,edx
  mov    rdx,[field]
  mov    rdx,[rdx+CONTROL.text]
  lea    rdx,[rdx+rax*2]
  fastcall acc_PutText,[rbx+ACCCALL.b],rdx,r8d
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

; Verschiebt den Bereich um Einheiten und macht ihn genau eine groß. Ein leerer bleibt leer. Geht es
; nicht weiter, bleibt er, wie er ist.
func acc_MoveRange uses rbx rsi rdi r12 r13 r14, request:i, field:i
  mov    rbx,rcx
  mov    rdi,rdx
  cmp    dword [rbx+ACCCALL.a],TextUnit_Document
  ja     .invalid
  fastcall acc_Range,rcx,rdx
  mov    esi,eax                                 ; esi = Stelle, r14d = 1 bei einem leeren Bereich
  xor    r14d,r14d
  cmp    eax,edx
  sete   r14b
  je     .start
  fastcall acc_UnitAt,rdi,esi,dword [rbx+ACCCALL.a]
  mov    esi,eax
.start:
  mov    r12d,dword [rbx+ACCCALL.b]              ; r12d = noch zu gehen, r13d = gegangen
  xor    r13d,r13d
.next:
  test   r12d,r12d
  jz     .moved
  xor    r9d,r9d
  test   r12d,r12d
  sets   r9b
  fastcall acc_UnitStep,rdi,esi,dword [rbx+ACCCALL.a],r9d
  cmp    eax,esi
  je     .moved
  test   r12d,r12d
  js     .back
  cmp    eax,[rdi+FIELD.length]
  jb     .forward
  test   r14d,r14d                               ; dort beginnt keine Einheit mehr
  jz     .moved
.forward:
  dec    r12d
  inc    r13d
  mov    esi,eax
  jmp    .next
.back:
  inc    r12d
  dec    r13d
  mov    esi,eax
  jmp    .next
.moved:
  mov    rax,[rbx+ACCCALL.c]
  mov    [rax],r13d
  test   r13d,r13d
  jz     .done
  mov    eax,esi
  mov    edx,esi
  test   r14d,r14d
  jnz    .store
  fastcall acc_UnitAt,rdi,esi,dword [rbx+ACCCALL.a]
.store:
  mov    rcx,[rbx+ACCCALL.object]
  mov    [rcx+ACCOBJECT.start],eax
  mov    [rcx+ACCOBJECT.stop],edx
.done:
  xor    eax,eax
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

; Verschiebt ein Ende. Kommt es am anderen vorbei, nimmt es das mit
func acc_MoveEnd uses rbx rsi rdi r12 r13, request:i, field:i
  mov    rbx,rcx
  mov    rdi,rdx
  cmp    dword [rbx+ACCCALL.b],TextUnit_Document
  ja     .invalid
  fastcall acc_Range,rcx,rdx
  mov    esi,eax
  cmp    dword [rbx+ACCCALL.a],TextPatternRangeEndpoint_Start
  cmovne esi,edx
  mov    r12d,dword [rbx+ACCCALL.c]
  xor    r13d,r13d
.next:
  test   r12d,r12d
  jz     .moved
  xor    r9d,r9d
  test   r12d,r12d
  sets   r9b
  fastcall acc_UnitStep,rdi,esi,dword [rbx+ACCCALL.b],r9d
  cmp    eax,esi
  je     .moved
  mov    esi,eax
  mov    eax,1
  mov    ecx,-1
  test   r12d,r12d
  cmovs  eax,ecx
  sub    r12d,eax
  add    r13d,eax
  jmp    .next
.moved:
  mov    rax,[rbx+ACCCALL.d]
  mov    [rax],r13d
  fastcall acc_SetEnd,[rbx+ACCCALL.object],dword [rbx+ACCCALL.a],esi
  xor    eax,eax
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

; Setzt ein Ende. Eingabe: end = TextPatternRangeEndpoint_..., zerstört: rax
func acc_SetEnd, range:i, which:l, position:l
  cmp    edx,TextPatternRangeEndpoint_Start
  jne    .stop
  mov    [rcx+ACCOBJECT.start],r8d
  cmp    r8d,[rcx+ACCOBJECT.stop]
  jbe    .done
  mov    [rcx+ACCOBJECT.stop],r8d
  ret
.stop:
  mov    [rcx+ACCOBJECT.stop],r8d
  cmp    r8d,[rcx+ACCOBJECT.start]
  jae    .done
  mov    [rcx+ACCOBJECT.start],r8d
.done:
  ret
endp

func acc_MoveEndTo uses rbx, request:i, field:i
  mov    rbx,rcx
  fastcall acc_Range,rcx,rdx
  fastcall acc_OtherRange,[rbx+ACCCALL.b],[field]
  test   rax,rax
  jz     .invalid
  mov    r8d,[rax+ACCOBJECT.start]
  cmp    dword [rbx+ACCCALL.c],TextPatternRangeEndpoint_Start
  cmovne r8d,[rax+ACCOBJECT.stop]
  fastcall acc_SetEnd,[rbx+ACCCALL.object],dword [rbx+ACCCALL.a],r8d
  xor    eax,eax
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

func acc_SelectRange uses rbx, request:i, field:i
  mov    rbx,rcx
  fastcall fld_Finish,[field]
  fastcall acc_Range,rbx,[field]
  mov    r8d,edx
  mov    edx,eax
  fastcall fld_SelectWhole,[field],edx,r8d
  xor    eax,eax
  ret
endp

func acc_RevealRange uses rbx, request:i, field:i
  mov    rbx,rcx
  mov    rax,[rdx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LINES
  jz     .no_lines
  fastcall acc_Range,rcx,rdx
  mov    edx,eax
  fastcall edt_Show,[field],edx,dword [rbx+ACCCALL.a]
.no_lines:
  fastcall scr_Reveal,[field]
  xor    eax,eax
  ret
endp

acc_interface acc_vt_text,ITextProvider.end,0,\
  acc_GetTextSelection,1,8,ACC_PLAIN,\
  acc_GetVisibleText,1,8,ACC_PLAIN,\
  acc_Refuse,2,8,ACC_PLAIN,\
  acc_GetTextAt,2,8,ACC_PLAIN,\
  acc_GetDocument,1,8,ACC_PLAIN,\
  acc_GetTextMode,1,4,ACC_PLAIN

acc_interface acc_vt_range,ITextRangeProvider.end,0,\
  acc_CloneRange,1,8,ACC_PLAIN,\
  acc_CompareRange,2,4,ACC_PLAIN,\
  acc_CompareEnds,4,4,ACC_PLAIN,\
  acc_ExpandRange,0,0,ACC_PLAIN,\
  acc_Nothing,4,8,ACC_PLAIN,\
  acc_FindText,4,8,ACC_PLAIN,\
  acc_GetAttribute,2,8,ACC_PLAIN,\
  acc_GetTextBounds,1,8,ACC_PLAIN,\
  acc_GetEnclosing,1,8,ACC_PLAIN,\
  acc_GetRangeText,2,8,ACC_PLAIN,\
  acc_MoveRange,3,4,ACC_PLAIN,\
  acc_MoveEnd,4,4,ACC_PLAIN,\
  acc_MoveEndTo,0,0,ACC_PLAIN,\
  acc_SelectRange,0,0,ACC_PLAIN+ACC_ACTION,\
  acc_Refuse,0,0,ACC_PLAIN,\
  acc_Refuse,0,0,ACC_PLAIN,\
  acc_RevealRange,0,0,ACC_PLAIN,\
  acc_Nothing,1,8,ACC_PLAIN

postpone
{
section '.data' data readable writeable align 16

acc_kind_text   dq IID_ITextProvider,acc_vt_text,0
acc_kind_range  dq IID_ITextRangeProvider,acc_vt_range,0
acc_points      dq 0.75                          ; Punkt je logische Einheit
}
