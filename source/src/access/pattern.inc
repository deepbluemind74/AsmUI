; access/pattern.inc - was ein Screenreader mit einem Element tun kann, siehe access.inc
;
; UIA teilt das in Muster auf, zum Beispiel "auslösen", "umschalten" oder "scrollen". CTLCLASS.patterns
; nennt die einer Klasse, je Muster gibt es hier eine Tabelle mit seinen Methoden. Bedient wird mit
; denselben Funktionen wie bei Maus und Tastatur, also melden die Controls auch dieselben Ereignisse.

; CTLCLASS.patterns
ACC_INVOKE     = 1
ACC_TOGGLE     = 2
ACC_VALUE      = 4
ACC_RANGE      = 8
ACC_SELECTION  = 16
ACC_SELECTITEM = 32
ACC_EXPAND     = 64
ACC_SCROLL     = 128
ACC_SCROLLITEM = 256
ACC_TEXT       = 512
ACC_GRID       = 1024
ACC_TABLE      = 2048
ACC_GRIDITEM   = 4096
ACC_TABLEITEM  = 8192

; Ausgabe: eax = Muster eines Elements, ACC_INVOKE und so weiter, zerstört: rcx, rdx, r8
func acc_Patterns, item:i, row:l
  mov    rcx,[item]
  mov    rax,[rcx+OBJECT.class]
  cmp    [row],0
  jl     .no_row
  test   [rax+CTLCLASS.caps],CTL_TABLE
  jnz    .table
  lea    rdx,[cmb_class]
  cmp    rax,rdx
  mov    eax,ACC_SELECTITEM
  mov    edx,ACC_SELECTITEM+ACC_INVOKE+ACC_SCROLLITEM
  cmovne eax,edx
  ret
.table:
  fastcall acc_PatternsGrid,rcx,[row]
  ret
.no_row:
  lea    rdx,[win_class]
  cmp    rax,rdx
  mov    edx,0
  je     .done
  mov    edx,[rax+CTLCLASS.patterns]
  mov    r8,[rcx+WIDGET.view]
  mov    r8d,[r8+VIEW.band]                      ; ein Menü, das scrollt
  or     r8,[rcx+WIDGET.area]
  jz     .no_area
  or     edx,ACC_SCROLLITEM
.no_area:
  test   [rax+CTLCLASS.caps],CTL_ITEM            ; ob ein Eintrag ein Häkchen haben kann, sieht man erst, wenn
  jz     .no_item                                ; es da ist
  cmp    [rcx+MNUITEM.sub],0
  je     .no_sub
  and    edx,not ACC_INVOKE                      ; er löst nichts aus, sondern klappt auf
  or     edx,ACC_EXPAND
.no_sub:
  cmp    [rcx+CONTROL.value],0
  jne    .done
  and    edx,not ACC_TOGGLE
.no_item:
  test   [rax+CTLCLASS.caps],CTL_FIELD
  jz     .done
  test   [rcx+FIELD.flags],FLD_PASSWORD
  jz     .done
  and    edx,not ACC_TEXT
.done:
  mov    eax,edx
  ret
endp

func acc_GetPatternProvider uses rbx rsi, request:i, item:i
  mov    rbx,rcx
  mov    rax,[rbx+ACCCALL.object]
  mov    r10,[item]
  fastcall acc_Patterns,r10,[rax+ACCOBJECT.row]
  lea    rsi,[acc_patterns]
  mov    ecx,dword [rbx+ACCCALL.a]
.next:
  cmp    dword [rsi],0
  je     .none
  cmp    [rsi],ecx
  je     .found
  add    rsi,16
  jmp    .next
.found:
  test   [rsi+4],eax
  jz     .none
  mov    rax,[rbx+ACCCALL.object]
  fastcall acc_Make,qword [rsi+8],[item],[rax+ACCOBJECT.row]
  fastcall acc_Put,[rbx+ACCCALL.b],rax
  ret
.none:
  xor    eax,eax
  ret
endp

; Alle Methoden: func(ACCCALL, CONTROL), Ausgabe eax = HRESULT, zerstört: flüchtige Register

; Schreibt eine Ganzzahl als double. Ausgabe: eax = 0, zerstört: rcx, xmm0
func acc_PutNumber, result:i, value:l
  cvtsi2sd xmm0,edx
  movsd  qword [rcx],xmm0
  xor    eax,eax
  ret
endp

; Schreibt den Wert eines Controls als double, beim Zahlenfeld mit seinen Nachkommastellen.
; Ausgabe: eax = 0, zerstört: flüchtige Register
func acc_PutScaled uses rbx rsi, result:i, item:i, value:i
  mov    rbx,rcx
  mov    rsi,r8
  fastcall num_Scale,rdx
  cvtsi2sd xmm1,rsi
  divsd  xmm1,xmm0
  movsd  qword [rbx],xmm1
  xor    eax,eax
  ret
endp

; --- Auslösen und Umschalten ---

func acc_Invoke uses rbx rsi, request:i, item:i
  mov    rbx,[item]
  mov    rax,[rcx+ACCCALL.object]
  mov    esi,[rax+ACCOBJECT.row]
  cmp    esi,ACC_HEAD
  jg     .column
  test   esi,esi
  jns    .row
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_ITEM
  jnz    .item
  fastcall ctl_Press,rbx
  jmp    .done
.item:
  fastcall mnu_Choose,rbx
  jmp    .done
.column:                                         ; wie ein Klick auf die Überschrift
  lea    edx,[rsi-ACC_HEAD-1]
  fastcall tbl_Choose,rbx,edx
  jmp    .done
.custom:
  movsxd rdx,esi
  fastcall ctl_Change,rbx,rdx
  fastcall wgt_Post,rbx,AUI_EVENT_CLICK
  fastcall cst_ShowRow,rbx,esi
  jmp    .done
.row:                                            ; wie ein Doppelklick, im Aufklappfenster genügt einer
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_ROWS
  jnz    .custom
  cmp    [rbx+LIST.drop],0
  jne    .take
  fastcall lst_Choose,rbx,esi
  fastcall wgt_Post,rbx,AUI_EVENT_CLICK
  jmp    .done
.take:
  fastcall cmb_Take,[rbx+LIST.model],esi
.done:
  xor    eax,eax
  ret
endp

func acc_GetToggle, request:i, item:i
  mov    eax,[rdx+CONTROL.value]
  mov    rcx,[rcx+ACCCALL.a]
  mov    [rcx],eax
  xor    eax,eax
  ret
endp

; --- Wert als Text: Textfeld und ComboBox ---

; Der Benutzer ersetzt den ganzen Text eines Textfelds
func acc_SetText uses rbx rsi rdi, request:i, item:i
  mov    rbx,[item]
  mov    rsi,[rcx+ACCCALL.a]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_FIELD
  jz     .refused
  test   [rbx+FIELD.flags],FLD_READONLY
  jnz    .refused
  xor    edi,edi
  test   rsi,rsi
  jz     .measured
  invoke lstrlenW,rsi
  mov    edi,eax
.measured:
  mov    eax,FLD_MAX
  mov    ecx,EDT_MAX
  mov    rdx,[rbx+OBJECT.class]
  test   [rdx+CTLCLASS.caps],CTL_LINES
  cmovnz eax,ecx
  cmp    edi,eax
  ja     .invalid
  fastcall fld_Finish,rbx
  fastcall fld_Select,rbx,0,[rbx+FIELD.length]
  test   edi,edi
  jz     .erase
  fastcall fld_Insert,rbx,rsi,edi,FLD_SINGLE
  jmp    .done
.erase:
  fastcall fld_Erase,rbx,0,0,FLD_SINGLE
.done:
  xor    eax,eax
  ret
.refused:
  mov    eax,UIA_E_INVALIDOPERATION
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

func acc_GetText, request:i, item:i
  mov    r8,[rcx+ACCCALL.a]
  fastcall acc_PutValue,r8,[item]
  ret
endp

; Text eines Textfelds oder gewählter Eintrag einer ComboBox. Ein Passwort besteht wie auf dem Bildschirm
; nur aus Punkten.
; Eingabe: result = Platz für den BSTR
func acc_PutValue uses rbx rsi, result:i, item:i
  mov    rbx,[item]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_FIELD
  jz     .combo
  test   [rbx+FIELD.flags],FLD_PASSWORD
  jnz    .password
  fastcall acc_PutText,[result],[rbx+CONTROL.text],[rbx+FIELD.length]
  ret
.combo:
  lea    rdx,[txt_empty]
  mov    eax,[rbx+CONTROL.value]
  test   eax,eax
  js     .put
  mov    rdx,[rbx+LIST.model]
  mov    rdx,[rdx+LIST.rows]
  mov    rdx,[rdx+rax*8]
.put:
  fastcall acc_PutText,[result],rdx,-1
  ret
.password:
  fastcall ctl_Layout,rbx
  test   rax,rax
  jz     .failed
  fastcall txt_Mask,rax,[rbx+CONTROL.text]
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall acc_PutText,[result],rsi,-1
  mov    ebx,eax
  fastcall mem_Free,rsi
  mov    eax,ebx
  ret
.failed:
  mov    eax,E_OUTOFMEMORY
  ret
endp

; Kann ihn der Benutzer nicht ändern? Bei einer ComboBox nicht durch Tippen
func acc_IsReadOnly, request:i, item:i
  mov    eax,1
  mov    r8,[rdx+OBJECT.class]
  test   [r8+CTLCLASS.caps],CTL_FIELD
  jz     .put
  mov    eax,[rdx+FIELD.flags]
  and    eax,FLD_READONLY
  assert FLD_READONLY = 1
.put:
  mov    rcx,[rcx+ACCCALL.a]
  mov    [rcx],eax
  xor    eax,eax
  ret
endp

; --- Wert als Zahl: Slider, Drehregler, Zahlenfeld und Fortschrittsbalken ---

func acc_SetNumber, request:i, item:i
  fastcall acc_IsLocked,rdx
  test   eax,eax
  jnz    .refused
  fastcall num_Scale,[item]
  movapd xmm2,xmm0
  mov    rcx,[request]
  mov    rdx,[item]
  movsd  xmm0,qword [rcx+ACCCALL.a]
  cvtsi2sd xmm1,[rdx+CONTROL.minimum]
  divsd  xmm1,xmm2                               ; genau die Grenze, die der Client auch erfährt
  comisd xmm0,xmm1
  jb     .invalid                                ; auch, wenn es keine Zahl ist
  cvtsi2sd xmm1,[rdx+CONTROL.maximum]
  divsd  xmm1,xmm2
  comisd xmm0,xmm1
  ja     .invalid
  mulsd  xmm0,xmm2
  cvtsd2si rax,xmm0
  fastcall ctl_Change,rdx,rax
  xor    eax,eax
  ret
.refused:
  mov    eax,UIA_E_INVALIDOPERATION
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

func acc_GetNumber, request:i, item:i
  movsxd r8,[rdx+CONTROL.value]
  fastcall acc_PutScaled,[rcx+ACCCALL.a],rdx,r8
  ret
endp

func acc_IsFixed, request:i, item:i
  fastcall acc_IsLocked,rdx
  mov    rcx,[request]
  mov    rcx,[rcx+ACCCALL.a]
  mov    [rcx],eax
  xor    eax,eax
  ret
endp

; Stellt den Wert nur das Programm, wie bei Fortschrittsbalken und schreibgeschütztem Zahlenfeld?
; Ausgabe: eax = 1 oder 0, zerstört: rcx
func acc_IsLocked, item:i
  xor    eax,eax
  test   [rcx+WIDGET.flags],WGT_FOCUSABLE
  setz   al
  mov    rdx,[rcx+OBJECT.class]
  test   [rdx+CTLCLASS.caps],CTL_FIELD
  jz     .done
  mov    eax,[rcx+FIELD.flags]
  and    eax,FLD_READONLY
  assert FLD_READONLY = 1
.done:
  ret
endp

func acc_GetMaximum, request:i, item:i
  movsxd r8,[rdx+CONTROL.maximum]
  fastcall acc_PutScaled,[rcx+ACCCALL.a],rdx,r8
  ret
endp

func acc_GetMinimum, request:i, item:i
  movsxd r8,[rdx+CONTROL.minimum]
  fastcall acc_PutScaled,[rcx+ACCCALL.a],rdx,r8
  ret
endp

; Bild auf und ab, siehe ctl_SliderEvent und num_Event
func acc_GetLargeChange, request:i, item:i
  mov    rcx,[rcx+ACCCALL.a]
  mov    r8,[rdx+OBJECT.class]
  test   [r8+CTLCLASS.caps],CTL_FIELD
  jnz    .number
  movsxd rax,[rdx+CONTROL.maximum]
  movsxd r8,[rdx+CONTROL.minimum]
  sub    rax,r8
  xor    edx,edx
  mov    r8d,10
  div    r8
  mov    edx,1
  cmp    rax,rdx
  cmova  edx,eax
  fastcall acc_PutNumber,rcx,edx
  ret
.number:
  movsxd r8,[rdx+NUMBER.size]
  imul   r8,NUM_PAGE
  fastcall acc_PutScaled,rcx,rdx,r8
  ret
endp

func acc_GetSmallChange, request:i, item:i
  mov    r8,[rdx+OBJECT.class]
  test   [r8+CTLCLASS.caps],CTL_FIELD
  mov    r8d,1
  jz     .put
  movsxd r8,[rdx+NUMBER.size]
.put:
  fastcall acc_PutScaled,[rcx+ACCCALL.a],rdx,r8
  ret
endp

; --- Auswahl: Liste, ComboBox, Reiter, Optionsfeld und ihre Zeilen ---

func acc_GetSelection uses rbx rsi rdi r13, request:i, item:i
  locals
    .index dd ?
  endl
  mov    rbx,[rcx+ACCCALL.a]
  mov    rax,[rdx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_TABS
  jz     .no_tabs
  mov    rax,[rdx+TABS.shown]
  test   rax,rax
  jz     .none
  fastcall acc_Element,rax,-1
  fastcall acc_PutArray,rbx,1,rax
  ret
.no_tabs:
  mov    rsi,[item]
  test   [rax+CTLCLASS.caps],CTL_LIST
  jz     .single
  cmp    [rsi+LIST.multi],0
  jne    .several
.single:
  mov    edx,[rsi+CONTROL.value]
  test   edx,edx
  js     .none
  fastcall acc_Element,rsi,edx
  fastcall acc_PutArray,rbx,1,rax
  ret
.several:
  fastcall [acc_SafeArrayCreateVector],VT_UNKNOWN,0,[rsi+LIST.selected]
  mov    r13,rax
  test   rax,rax
  jz     .filled
  mov    edi,-1                                  ; edi = Zeile
  mov    [.index],0
.next:
  fastcall lst_NextChosen,rsi,edi
  mov    edi,eax
  test   eax,eax
  js     .filled
  fastcall acc_AddElement,r13,addr .index,rsi,edi
  test   eax,eax
  jnz    .next
  fastcall [acc_SafeArrayDestroy],r13            ; gibt auch die Elemente darin frei
  xor    r13d,r13d
.filled:
  fastcall acc_Put,rbx,r13
  ret
.none:
  fastcall acc_PutArray,rbx,0,0
  ret
endp

func acc_Select uses rbx rsi, request:i, item:i
  mov    rbx,[item]
  mov    rax,[rcx+ACCCALL.object]
  mov    esi,[rax+ACCOBJECT.row]
  test   esi,esi
  jns    .row
  fastcall ctl_Change,rbx,1                      ; Optionsfeld oder Reiter
  jmp    .done
.custom:
  fastcall cst_Choose,rbx,esi
  jmp    .done
.row:
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_ROWS
  jnz    .custom
  cmp    [rbx+LIST.drop],0
  jne    .take
  fastcall cmb_Is,rbx
  test   eax,eax
  jnz    .combo
  fastcall lst_Choose,rbx,esi
  jmp    .done
.take:
  mov    rcx,[rbx+LIST.model]
  mov    rbx,rcx
.combo:
  fastcall cmb_Take,rbx,esi
.done:
  xor    eax,eax
  ret
endp

; Können mehrere Zeilen gewählt sein?
func acc_IsMultiple, request:i, item:i
  xor    eax,eax
  mov    r8,[rdx+OBJECT.class]
  test   [r8+CTLCLASS.caps],CTL_LIST
  jz     .put
  mov    eax,[rdx+LIST.multi]
.put:
  mov    rcx,[rcx+ACCCALL.a]
  mov    [rcx],eax
  xor    eax,eax
  ret
endp

; Wählt bei Mehrfachauswahl eine Zeile dazu oder ab, wie Strg+Klick, aber der Fokus bleibt.
; Eingabe: on = 1 oder 0, Ausgabe: eax = 1, 0 = das ist keine solche Zeile, zerstört: flüchtige Register
func acc_Pick uses rbx, request:i, item:i, on:l
  mov    rbx,[item]
  mov    rcx,[rcx+ACCCALL.object]
  xor    eax,eax
  mov    edx,[rcx+ACCOBJECT.row]
  test   edx,edx
  js     .done
  mov    r8,[rbx+OBJECT.class]
  test   [r8+CTLCLASS.caps],CTL_LIST             ; ein eigenes Control kennt nur eine gewählte
  jz     .done
  cmp    [rbx+LIST.multi],0
  je     .done
  fastcall lst_Mark,rbx,edx,[on]
  test   eax,eax
  jz     .same
  fastcall lst_Told,rbx
  fastcall wgt_Post,rbx,AUI_EVENT_CHANGE
.same:
  mov    eax,1
.done:
  ret
endp

; Sonst geht nicht mehr als ein Eintrag
func acc_AddSelection, request:i, item:i
  fastcall acc_Pick,rcx,rdx,1
  test   eax,eax
  jnz    .done
  fastcall acc_IsChosen,[request],[item]
  test   eax,eax
  jnz    .done
  mov    rdx,[item]
  cmp    [rdx+CONTROL.value],0                   ; -1 hat nur eine Liste ohne Auswahl, ein Optionsfeld nie: Dort
  jge    .refused                                ; kann ein anderes der Gruppe gewählt sein
  fastcall acc_Select,[request],rdx
.done:
  xor    eax,eax
  ret
.refused:
  mov    eax,UIA_E_INVALIDOPERATION
  ret
endp

; Abwählen kann der Benutzer nur bei Mehrfachauswahl
func acc_RemoveSelection, request:i, item:i
  fastcall acc_Pick,rcx,rdx,0
  test   eax,eax
  jnz    .picked
  fastcall acc_IsChosen,[request],[item]
  test   eax,eax
  mov    eax,0
  mov    ecx,UIA_E_INVALIDOPERATION
  cmovnz eax,ecx
  ret
.picked:
  xor    eax,eax
  ret
endp

func acc_GetChosen, request:i, item:i
  fastcall acc_IsChosen,rcx,rdx
  mov    rcx,[request]
  mov    rcx,[rcx+ACCCALL.a]
  mov    [rcx],eax
  xor    eax,eax
  ret
endp

; Ausgabe: eax = 1, wenn Zeile oder Optionsfeld gewählt ist, sonst 0, zerstört: rcx, rdx, r8
func acc_IsChosen, request:i, item:i
  mov    rcx,[rcx+ACCCALL.object]
  mov    ecx,[rcx+ACCOBJECT.row]
  mov    eax,[rdx+CONTROL.value]
  test   ecx,ecx
  js     .done
  mov    r8,[rdx+OBJECT.class]
  test   [r8+CTLCLASS.caps],CTL_ROWS
  jnz    .custom
  mov    r8d,ecx
  fastcall lst_IsChosen,rdx,r8d
.done:
  ret
.custom:
  cmp    eax,ecx
  sete   al
  movzx  eax,al
  ret
endp

func acc_GetContainer, request:i, item:i
  mov    r9,rcx
  mov    r8,rdx
  xor    eax,eax
  mov    rcx,[r9+ACCCALL.object]
  cmp    [rcx+ACCOBJECT.row],0
  jge    .put
  mov    rcx,[r8+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_HEAD
  jz     .done                                   ; eine Gruppe von Optionsfeldern ist kein eigenes Element
  mov    r8,[r8+WIDGET.area]
.put:
  fastcall acc_PutElement,[r9+ACCCALL.a],r8,-1
.done:
  ret
endp

; --- ComboBox, Untermenü und Menü der Leiste auf- und zuklappen ---

; Ausgabe: eax = 1, wenn es offen ist, sonst 0, zerstört: flüchtige Register
func acc_IsOpen, item:i
  fastcall acc_Caps,rcx
  test   eax,CTL_ITEM
  jnz    .menu
  fastcall cmb_IsOpen,[item]
  ret
.menu:
  mov    rax,[item]
  mov    rcx,[rax+MNUITEM.sub]
  xor    eax,eax
  test   rcx,rcx
  jz     .done
  fastcall pop_IsOpen,rcx
.done:
  ret
endp

func acc_Expand, request:i, item:i
  fastcall acc_IsOpen,rdx
  test   eax,eax
  jnz    .done
  fastcall acc_Caps,[item]
  test   eax,CTL_ITEM
  jnz    .menu
  fastcall cmb_Open,[item]
  jmp    .opened
.menu:
  mov    rcx,[item]
  cmp    [rcx+MNUITEM.sub],0                     ; schon fort, wenn das Fenster gerade verschwindet
  je     .opened
  lea    rax,[mbr_head]
  cmp    [rcx+OBJECT.class],rax
  je     .bar
  fastcall mnu_OpenSub,rcx,1
  jmp    .opened
.bar:
  fastcall mbr_Open,rcx,1
.opened:
  fastcall acc_IsOpen,[item]
  test   eax,eax
  jz     .refused                                ; ohne Einträge
.done:
  xor    eax,eax
  ret
.refused:
  mov    eax,UIA_E_INVALIDOPERATION
  ret
endp

func acc_Collapse, request:i, item:i
  fastcall acc_Caps,[item]
  test   eax,CTL_ITEM
  jz     .combo
  mov    rcx,[item]
  fastcall pop_CloseFrom,[rcx+MNUITEM.sub]
  jmp    .done
.combo:
  fastcall cmb_Close,[item]
.done:
  xor    eax,eax
  ret
endp

func acc_GetExpand, request:i, item:i
  fastcall acc_IsOpen,rdx
  assert ExpandCollapseState_Collapsed = 0 & ExpandCollapseState_Expanded = 1
  mov    rcx,[request]
  mov    rcx,[rcx+ACCCALL.a]
  mov    [rcx],eax
  xor    eax,eax
  ret
endp

; --- Scrollen: Scrollbereich, Liste, Tabelle und Editor. axis = 0 waagerecht, 1 senkrecht ---

; Stelle, Ende, sichtbare und ganze Länge in einer Richtung, logisch, beim Editor in Reihen und Pixeln. Ende 0 = dort
; scrollt nichts.
; Eingabe: box = vier DWORD dafür, zerstört: flüchtige Register
func acc_ScrollBox uses rbx rsi, item:i, box:i, axis:l
  mov    rbx,[item]
  mov    rsi,[box]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LIST
  jnz    .list
  test   [rax+CTLCLASS.caps],CTL_LINES
  jnz    .lines
  fastcall scr_Spot,rbx,[axis]
  mov    ecx,[rax]
  mov    [rsi],ecx
  mov    ecx,[rdx]
  mov    [rsi+4],ecx
  fastcall scr_Room,rbx,[axis]
  mov    [rsi+8],eax
  mov    eax,[rbx+SCROLL.content]
  cmp    [axis],0
  cmove  eax,[rbx+SCROLL.wide]
  mov    [rsi+12],eax
  ret
.lines:
  fastcall edt_ScrollBox,rbx,rsi,[axis]
  ret
.list:
  cmp    [axis],0
  je     .across
  mov    eax,[rbx+LIST.top]
  mov    [rsi],eax
  fastcall lst_Most,rbx
  mov    [rsi+4],eax
  fastcall lst_Page,rbx
  mov    [rsi+8],eax
  mov    rax,[rbx+LIST.model]
  imul   eax,[rax+LIST.count],LST_ROW
  mov    [rsi+12],eax
  ret
.across:
  mov    dword [rsi+4],0
  test   [rax+CTLCLASS.caps],CTL_TABLE
  jz     .done
  mov    eax,[rbx+TABLE.left]
  mov    [rsi],eax
  fastcall tbl_Most,rbx
  mov    [rsi+4],eax
  fastcall tbl_Wide,rbx
  mov    [rsi+8],eax
  mov    eax,[rbx+TABLE.width]
  mov    [rsi+12],eax
.done:
  ret
endp

; Scrollt wie der Benutzer. Eingabe: value = neue Stelle, zerstört: flüchtige Register
func acc_ScrollTo, item:i, value:i, axis:l
  mov    rcx,[item]
  mov    rax,[rcx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LIST
  jnz    .list
  test   [rax+CTLCLASS.caps],CTL_LINES
  jnz    .lines
  fastcall scr_Spot,rcx,[axis]
  movsxd rdx,dword [rax]
  sub    [value],rdx
  fastcall scr_ScrollBy,[item],[value],[axis]
  ret
.lines:
  cmp    [axis],0
  je     .side
  fastcall edt_ScrollRow,rcx,[value]
  ret
.side:
  fastcall edt_SlideTo,rcx,[value]
  ret
.list:
  cmp    [axis],0
  je     .across
  fastcall lst_ScrollTo,rcx,[value]
  ret
.across:
  fastcall tbl_ScrollTo,rcx,[value]
  ret
endp

; Scrollt in beiden Richtungen, nachdem feststeht, dass beide erlaubt sind.
; Eingabe: target = zwei QWORD mit den neuen Stellen, -1 = dort bleiben
; Ausgabe: eax = 0, zerstört: flüchtige Register
func acc_ScrollBoth uses rbx rsi, item:i, target:i
  mov    rbx,[target]
  xor    esi,esi
.next:
  mov    rdx,[rbx+rsi*8]
  cmp    rdx,-1
  je     .step
  fastcall acc_ScrollTo,[item],rdx,esi
.step:
  inc    esi
  cmp    esi,2
  jb     .next
  xor    eax,eax
  ret
endp

func acc_Scroll uses rbx rsi rdi, request:i, item:i
  locals
    .box    rd 4
    .target rq 2
  endl
  mov    rbx,[item]
  mov    rdi,rcx
  xor    esi,esi                                 ; esi = Richtung
.next:
  mov    [.target+rsi*8],-1
  mov    ecx,dword [rdi+rsi*8+ACCCALL.a]
  cmp    ecx,ScrollAmount_NoAmount
  je     .step
  cmp    ecx,ScrollAmount_SmallIncrement
  ja     .invalid
  fastcall acc_ScrollBox,rbx,addr .box,esi
  cmp    [.box+4],0
  je     .refused
  mov    eax,TBL_STEP                            ; ein Schritt ist wie eine Pfeiltaste oder eine Zeile
  mov    edx,LST_ROW
  test   esi,esi
  cmovnz eax,edx
  mov    edx,SCR_STEP
  mov    rcx,[rbx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_LIST
  cmovz  eax,edx
  test   [rcx+CTLCLASS.caps],CTL_LINES
  jz     .step_known
  mov    eax,[rbx+EDITOR.row_height]             ; zur Seite so weit wie eine Zeile am Mausrad
  add    eax,eax
  mov    edx,1
  test   esi,esi
  cmovnz eax,edx
.step_known:
  mov    ecx,dword [rdi+rsi*8+ACCCALL.a]
  cmp    ecx,ScrollAmount_LargeIncrement
  je     .page
  cmp    ecx,ScrollAmount_LargeDecrement
  jne    .direction
.page:
  mov    eax,[.box+8]
.direction:
  cmp    ecx,ScrollAmount_NoAmount
  ja     .move
  neg    eax
.move:
  xor    ecx,ecx
  add    eax,[.box]
  cmovs  eax,ecx                                 ; -1 hieße bleiben
  mov    [.target+rsi*8],rax
.step:
  inc    esi
  cmp    esi,2
  jb     .next
  fastcall acc_ScrollBoth,rbx,addr .target
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
.refused:
  mov    eax,UIA_E_INVALIDOPERATION
  ret
endp
assert ScrollAmount_LargeDecrement < 2 & ScrollAmount_SmallDecrement < 2 & ScrollAmount_NoAmount = 2
assert ScrollAmount_LargeIncrement > 2 & ScrollAmount_SmallIncrement = 4
assert ACCCALL.b = ACCCALL.a+8

; In Prozent, -1 lässt eine Richtung, wie sie ist
func acc_SetScroll uses rbx rsi rdi, request:i, item:i
  locals
    .box    rd 4
    .target rq 2
  endl
  mov    rbx,[item]
  mov    rdi,rcx
  xor    esi,esi                                 ; esi = Richtung
.next:
  mov    [.target+rsi*8],-1
  movsd  xmm0,qword [rdi+rsi*8+ACCCALL.a]
  comisd xmm0,[acc_minus_one]
  jp     .check                                  ; keine Zahl
  je     .step
.check:
  fastcall acc_ScrollBox,rbx,addr .box,esi
  cmp    [.box+4],0
  je     .refused
  movsd  xmm0,qword [rdi+rsi*8+ACCCALL.a]
  xorpd  xmm1,xmm1
  comisd xmm0,xmm1
  jb     .invalid                                ; auch, wenn es keine Zahl ist
  comisd xmm0,[acc_hundred]
  ja     .invalid
  cvtsi2sd xmm1,[.box+4]
  mulsd  xmm0,xmm1
  divsd  xmm0,[acc_hundred]
  cvtsd2si rax,xmm0
  mov    rcx,[rbx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_LINES
  jz     .target_known
  mov    rcx,-7FFFFFFFh                          ; der Anfang gilt genau, auch wenn Reihen davor nur geschätzt sind.
  test   eax,eax                                 ; Die letzte Seite ist immer gemessen, siehe edt_Limit
  cmovz  rax,rcx
.target_known:
  mov    [.target+rsi*8],rax
.step:
  inc    esi
  cmp    esi,2
  jb     .next
  fastcall acc_ScrollBoth,rbx,addr .target
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
.refused:
  mov    eax,UIA_E_INVALIDOPERATION
  ret
endp

; Schreibt eine Stelle oder den sichtbaren Teil in Prozent.
; Eingabe: axis = Richtung, part = 0 Stelle, 8 sichtbarer Teil, none = Wert, wenn dort nichts scrollt
; Ausgabe: eax = 0, zerstört: flüchtige Register
func acc_PutPercent uses rbx, request:i, item:i, axis:l, part:l, none:l
  locals
    .box rd 4
  endl
  mov    rbx,[rcx+ACCCALL.a]
  fastcall acc_ScrollBox,[item],addr .box,[axis]
  cmp    [.box+4],0
  je     .none
  lea    rdx,[.box]
  mov    eax,[part]
  cvtsi2sd xmm0,dword [rdx+rax]
  mulsd  xmm0,[acc_hundred]
  cvtsi2sd xmm1,dword [rdx+rax+4]
  divsd  xmm0,xmm1
  movsd  qword [rbx],xmm0
  xor    eax,eax
  ret
.none:
  fastcall acc_PutNumber,rbx,[none]
  ret
endp

func acc_GetScrollX, request:i, item:i
  fastcall acc_PutPercent,rcx,rdx,0,0,-1
  ret
endp

func acc_GetScrollY, request:i, item:i
  fastcall acc_PutPercent,rcx,rdx,1,0,-1
  ret
endp

func acc_GetViewX, request:i, item:i
  fastcall acc_PutPercent,rcx,rdx,0,8,100
  ret
endp

func acc_GetViewY, request:i, item:i
  fastcall acc_PutPercent,rcx,rdx,1,8,100
  ret
endp

; Ist in einer Richtung etwas zu scrollen? Ausgabe: eax = 0, zerstört: flüchtige Register
func acc_PutCanScroll, request:i, item:i, axis:l
  locals
    .box rd 4
  endl
  fastcall acc_ScrollBox,[item],addr .box,[axis]
  xor    eax,eax
  cmp    [.box+4],0
  setne  al
  mov    rcx,[request]
  mov    rcx,[rcx+ACCCALL.a]
  mov    [rcx],eax
  xor    eax,eax
  ret
endp

func acc_CanScrollX, request:i, item:i
  fastcall acc_PutCanScroll,rcx,rdx,0
  ret
endp

func acc_CanScrollY, request:i, item:i
  fastcall acc_PutCanScroll,rcx,rdx,1
  ret
endp

; Scrollt, bis das Element zu sehen ist
func acc_Reveal, request:i, item:i
  mov    rax,[rcx+ACCCALL.object]
  mov    r8,[rdx+OBJECT.class]
  test   [r8+CTLCLASS.caps],CTL_ROWS
  jnz    .custom
  fastcall acc_Split,[rax+ACCOBJECT.row]
  mov    dword [request],edx
  mov    edx,eax
  fastcall lst_Reveal,[item],edx                 ; ein ganzes Control hat -1, dann geschieht hier nichts
  cmp    dword [request],0
  jl     .no_column
  fastcall tbl_Reveal,[item],dword [request]
.no_column:
  fastcall scr_Reveal,[item]
  fastcall mnu_Reveal,[item]
  xor    eax,eax
  ret
.custom:                                         ; das Programm zuletzt, es kann den Bereich darum weiterscrollen
  mov    eax,[rax+ACCOBJECT.row]
  mov    dword [request],eax
  fastcall scr_Reveal,[item]
  fastcall cst_ShowRow,[item],dword [request]    ; beim ganzen Control -1, dann geschieht nichts
  xor    eax,eax
  ret
endp

acc_interface acc_vt_invoke,IInvokeProvider.end,0,\
  acc_Invoke,0,0,ACC_ACTION

acc_interface acc_vt_toggle,IToggleProvider.end,0,\
  acc_Invoke,0,0,ACC_ACTION,\
  acc_GetToggle,1,4,0

acc_interface acc_vt_value,IValueProvider.end,0,\
  acc_SetText,0,0,ACC_ACTION,\
  acc_GetText,1,8,0,\
  acc_IsReadOnly,1,4,0

acc_interface acc_vt_range_value,IRangeValueProvider.end,0,\
  acc_SetNumber,0,0,ACC_ACTION+ACC_DOUBLES,\
  acc_GetNumber,1,8,0,\
  acc_IsFixed,1,4,0,\
  acc_GetMaximum,1,8,0,\
  acc_GetMinimum,1,8,0,\
  acc_GetLargeChange,1,8,0,\
  acc_GetSmallChange,1,8,0

acc_interface acc_vt_selection,ISelectionProvider.end,0,\
  acc_GetSelection,1,8,0,\
  acc_IsMultiple,1,4,0,\
  acc_Nothing,1,4,0

acc_interface acc_vt_selection_item,ISelectionItemProvider.end,0,\
  acc_Select,0,0,ACC_ACTION,\
  acc_AddSelection,0,0,ACC_ACTION,\
  acc_RemoveSelection,0,0,ACC_ACTION,\
  acc_GetChosen,1,4,0,\
  acc_GetContainer,1,8,0

acc_interface acc_vt_expand,IExpandCollapseProvider.end,0,\
  acc_Expand,0,0,ACC_ACTION,\
  acc_Collapse,0,0,ACC_ACTION,\
  acc_GetExpand,1,4,0

acc_interface acc_vt_scroll,IScrollProvider.end,0,\
  acc_Scroll,0,0,0,\
  acc_SetScroll,0,0,ACC_DOUBLES,\
  acc_GetScrollX,1,8,0,\
  acc_GetScrollY,1,8,0,\
  acc_GetViewX,1,8,0,\
  acc_GetViewY,1,8,0,\
  acc_CanScrollX,1,4,0,\
  acc_CanScrollY,1,4,0

acc_interface acc_vt_scroll_item,IScrollItemProvider.end,0,\
  acc_Reveal,0,0,0

postpone
{
section '.data' data readable writeable align 16

acc_minus_one dq -1.0
acc_hundred   dq 100.0

macro acc_pattern id,bit,kind
\{ dd id,bit
   dq kind \}

acc_patterns:
  acc_pattern UIA_InvokePatternId,ACC_INVOKE,acc_kind_invoke
  acc_pattern UIA_TogglePatternId,ACC_TOGGLE,acc_kind_toggle
  acc_pattern UIA_ValuePatternId,ACC_VALUE,acc_kind_value
  acc_pattern UIA_RangeValuePatternId,ACC_RANGE,acc_kind_range_value
  acc_pattern UIA_SelectionPatternId,ACC_SELECTION,acc_kind_selection
  acc_pattern UIA_SelectionItemPatternId,ACC_SELECTITEM,acc_kind_selection_item
  acc_pattern UIA_ExpandCollapsePatternId,ACC_EXPAND,acc_kind_expand
  acc_pattern UIA_ScrollPatternId,ACC_SCROLL,acc_kind_scroll
  acc_pattern UIA_ScrollItemPatternId,ACC_SCROLLITEM,acc_kind_scroll_item
  acc_pattern UIA_TextPatternId,ACC_TEXT,acc_kind_text
  acc_pattern UIA_GridPatternId,ACC_GRID,acc_kind_grid
  acc_pattern UIA_GridItemPatternId,ACC_GRIDITEM,acc_kind_grid_item
  acc_pattern UIA_TablePatternId,ACC_TABLE,acc_kind_table
  acc_pattern UIA_TableItemPatternId,ACC_TABLEITEM,acc_kind_table_item
  dd 0

align 8
acc_kind_invoke         dq IID_IInvokeProvider,acc_vt_invoke,0
acc_kind_toggle         dq IID_IToggleProvider,acc_vt_toggle,0
acc_kind_value          dq IID_IValueProvider,acc_vt_value,0
acc_kind_range_value    dq IID_IRangeValueProvider,acc_vt_range_value,0
acc_kind_selection      dq IID_ISelectionProvider,acc_vt_selection,0
acc_kind_selection_item dq IID_ISelectionItemProvider,acc_vt_selection_item,0
acc_kind_expand         dq IID_IExpandCollapseProvider,acc_vt_expand,0
acc_kind_scroll         dq IID_IScrollProvider,acc_vt_scroll,0
acc_kind_scroll_item    dq IID_IScrollItemProvider,acc_vt_scroll_item,0
}
