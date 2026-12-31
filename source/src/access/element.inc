; access/element.inc - Elemente: Baum, Lage, Fokus und Eigenschaften, siehe access.inc
;
; Ein Element ist eine VIEW oder ein CONTROL und dazu eine Zeile, -1 = das Ganze, bei Tabellen siehe grid.inc. Funktionen, die eines
; suchen, liefern beides in rax und edx. Zu sehen ist für einen Screenreader jedes sichtbare Control,
; dessen Klasse eine Rolle hat. Zeilen, Spalten und Oberflächen haben keine, was darin liegt, gehört
; direkt zur View oder zum Scrollbereich.

extrn '__imp_CharUpperW' as CharUpperW:qword

ACC_NONE = -1                                    ; diese Eigenschaft gibt es hier nicht

; Der Provider eines Elements. View und Control haben immer denselben, bis sie verschwinden, dann kann
; acc_Drop UIA auffordern, ihn loszulassen. Eine Zeile bekommt jedes Mal einen neuen.
; Ausgabe: rax = ACCOBJECT, bei Fehler 0, zerstört: flüchtige Register
func acc_Element uses rbx rsi rdi, item:i, row:l
  mov    rsi,rcx
  lea    rax,[win_class]
  cmp    [rsi+OBJECT.class],rax
  je     .view
  xor    ebx,ebx                                 ; rbx = Platz für den Provider, bei einer Zeile 0
  test   edx,edx
  jns    .make
  lea    rbx,[rsi+CONTROL.provider]
  mov    rax,[rbx]
  test   rax,rax
  jnz    .known
.make:
  fastcall acc_Make,addr acc_kind_element,rsi,[row]
  mov    rdi,rax
  test   rax,rax
  jz     .failed
  fastcall acc_Element,[rsi+WIDGET.view],-1
  mov    [rdi+ACCOBJECT.root],rax
  test   rax,rax
  jz     .no_root
  mov    rax,rdi
  test   rbx,rbx
  jnz    .keep
  ret
.no_root:
  fastcall acc_Release,rdi
  xor    eax,eax
  ret
.view:
  lea    rbx,[rsi+VIEW.provider]
  mov    rax,[rbx]
  test   rax,rax
  jnz    .known
  cmp    [rsi+VIEW.closing],0                    ; acc_Leave war schon da, niemand gäbe ihn mehr ab
  jne    .failed
  fastcall acc_Make,addr acc_kind_root,rsi,-1
  test   rax,rax
  jz     .failed
.keep:
  mov    [rbx],rax
.known:
  lock   inc [rax+ACCOBJECT.refs]
.failed:
  ret
endp

; Ausgabe: rax = VIEW eines Elements, zerstört: rdx
func acc_View, item:i
  mov    rax,rcx
  lea    rdx,[win_class]
  cmp    [rcx+OBJECT.class],rdx
  je     .done
  mov    rax,[rcx+WIDGET.view]
.done:
  ret
endp

; Ausgabe: eax = CTLCLASS.caps, bei einer VIEW 0, zerstört: rdx, r8
func acc_Caps, item:i
  xor    eax,eax
  mov    rdx,[rcx+OBJECT.class]
  lea    r8,[win_class]
  cmp    rdx,r8
  je     .done
  mov    eax,[rdx+CTLCLASS.caps]
.done:
  ret
endp

; Ausgabe: eax = CTLCLASS.role, bei einer VIEW 0, zerstört: rdx, r8
func acc_Role, item:i
  xor    eax,eax
  mov    rdx,[rcx+OBJECT.class]
  lea    r8,[win_class]
  cmp    rdx,r8
  je     .done
  lea    r8,[ctl_Free]
  cmp    [rdx+WGTCLASS.free],r8                  ; nur dann ist es eine CTLCLASS
  jne    .done
  mov    eax,[rdx+CTLCLASS.role]
.done:
  ret
endp

; Gehört ein Control zum Baum? Ausgabe: eax = 1 oder 0, zerstört: rdx, r8
func acc_IsShown, item:i
  fastcall acc_Role,rcx
  test   eax,eax
  jz     .no
  mov    eax,[rcx+WIDGET.flags]
  and    eax,WGT_VISIBLE+WGT_COVERED
  cmp    eax,WGT_VISIBLE
  jne    .no
  mov    eax,1
  ret
.no:
  xor    eax,eax
  ret
endp

; --- Baum ---

; Ausgabe: eax = Zahl der Zeilen, die ein Element enthält, zerstört: rcx, rdx, r8
func acc_Rows, item:i
  fastcall acc_Caps,rcx
  test   eax,CTL_ROWS
  jnz    .custom
  test   eax,CTL_LIST
  mov    eax,0
  jz     .done
  mov    rcx,[rcx+LIST.model]
  mov    eax,[rcx+LIST.count]
.done:
  ret
.custom:
  mov    eax,[rcx+CUSTOM.rows]
  ret
endp

; Sucht das nächste Control im selben Bereich.
; Eingabe: widget = Ausgangspunkt oder 0 für den Anfang, area = SCROLL oder 0
; Ausgabe: rax = CONTROL oder 0, zerstört: flüchtige Register
func acc_Sibling uses rbx, view:i, widget:i, area:i, backwards:l
  mov    rbx,[widget]
  test   rbx,rbx
  jnz    .step
  mov    rax,[view]
  mov    rbx,[rax+VIEW.first]
  cmp    [backwards],0
  cmovne rbx,[rax+VIEW.last]
.check:
  test   rbx,rbx
  jz     .done
  mov    rax,[area]
  cmp    [rbx+WIDGET.area],rax
  jne    .step
  fastcall acc_IsShown,rbx
  test   eax,eax
  jnz    .done
.step:
  mov    rax,[rbx+WIDGET.next]
  cmp    [backwards],0
  cmovne rax,[rbx+WIDGET.prev]
  mov    rbx,rax
  jmp    .check
.done:
  mov    rax,rbx
  ret
endp

; Geht einen Schritt durch den Baum. Eingabe: direction = NavigateDirection_...
; Ausgabe: rax, edx = Element, rax = 0, wenn es keines gibt, zerstört: flüchtige Register
func acc_Step uses rbx, item:i, row:l, direction:l
  mov    rbx,[item]
  fastcall acc_IsTable,rbx
  test   eax,eax
  jz     .no_table
  cmp    [row],0
  jge    .table
  cmp    [direction],NavigateDirection_FirstChild
  je     .table
  cmp    [direction],NavigateDirection_LastChild
  jne    .no_table
.table:
  fastcall acc_StepGrid,rbx,[row],[direction]
  ret
.no_table:
  xor    r9d,r9d                                 ; r9d = 1 rückwärts
  mov    eax,[direction]
  cmp    eax,NavigateDirection_Parent
  je     .parent
  cmp    eax,NavigateDirection_FirstChild
  je     .child
  cmp    eax,NavigateDirection_NextSibling
  je     .sibling
  mov    r9d,1
  cmp    eax,NavigateDirection_LastChild
  je     .child
  cmp    eax,NavigateDirection_PreviousSibling
  jne    .none

.sibling:
  cmp    [row],0
  jge    .row
  fastcall acc_View,rbx
  cmp    rax,rbx
  je     .none
  fastcall acc_Sibling,rax,rbx,[rbx+WIDGET.area],r9d
  jmp    .whole
.row:
  mov    [direction],r9d
  fastcall acc_Rows,rbx
  mov    edx,[row]
  sub    edx,[direction]
  sub    edx,[direction]
  inc    edx
  cmp    edx,eax                                 ; auch -1
  jae    .none
  jmp    .found

.parent:
  mov    edx,-1
  cmp    [row],0
  jge    .found
  fastcall acc_View,rbx
  cmp    rax,rbx
  je     .none
  cmp    [rbx+WIDGET.area],0
  cmovne rax,[rbx+WIDGET.area]
  jmp    .whole

.child:
  cmp    [row],0
  jge    .none
  mov    [direction],r9d
  fastcall acc_Rows,rbx
  test   eax,eax
  jnz    .edge
  fastcall acc_Caps,rbx
  xor    r8d,r8d                                 ; eine Liste ohne Einträge hat auch keine Controls
  test   eax,CTL_AREA
  cmovnz r8,rbx
  mov    [item],r8
  fastcall acc_View,rbx
  cmp    rax,rbx
  je     .search
  cmp    [item],0
  je     .none
.search:
  fastcall acc_Sibling,rax,0,[item],[direction]
  jmp    .whole
.edge:
  lea    edx,[rax-1]
  xor    eax,eax
  cmp    [direction],0
  cmove  edx,eax
.found:
  mov    rax,rbx
  ret
.none:
  xor    eax,eax
.whole:
  mov    edx,-1
  ret
endp

; Das Element, für das Tasten gerade gelten: der markierte Eintrag eines offenen Aufklappfensters, bei
; Untermenüs der oberste, dann der Eintrag der Menüleiste, sonst das Control mit dem Fokus, bei einer Liste
; die Zeile, auf der er steht.
; Ausgabe: rax, edx = Element oder rax = 0, zerstört: flüchtige Register
func acc_FocusOf uses rbx, view:i
  mov    rbx,[view]
  mov    rax,[pop_view]
  test   rax,rax
  jz     .bar
  mov    rcx,rax
.chain:
  cmp    rcx,rbx
  je     .popup
  mov    rcx,[rcx+VIEW.below]
  test   rcx,rcx
  jnz    .chain
  cmp    [rax+VIEW.owner],rbx
  jne    .view
.popup:
  cmp    [rax+VIEW.popup],POP_LIST
  je     .list
.menu:
  mov    rcx,[rax+VIEW.hover]
  mov    rax,[rax+VIEW.below]
  test   rcx,rcx
  jnz    .marked
  test   rax,rax
  jnz    .menu
.bar:
  mov    rcx,[mbr_mark]
  test   rcx,rcx
  jz     .view
  cmp    [rcx+WIDGET.view],rbx
  je     .marked
  mov    rax,[rbx+VIEW.owner]                    ; gefragt ist das offene Menü selbst
  cmp    [rcx+WIDGET.view],rax
  jne    .view
.marked:
  mov    rax,rcx
  jmp    .whole
.view:
  xor    eax,eax
  cmp    [rbx+VIEW.active],0
  je     .whole
  mov    rbx,[rbx+VIEW.focus]
  test   rbx,rbx
  jz     .whole
  fastcall acc_IsShown,rbx
  test   eax,eax
  jz     .whole
  mov    rax,rbx
  mov    rcx,[rbx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_LIST+CTL_ROWS
  jz     .whole
  lea    rdx,[cmb_class]
  cmp    rcx,rdx
  je     .whole
  jmp    .row
.list:
  mov    rax,[pop_owner]
  mov    rax,[rax+LIST.inner]
.row:
  mov    edx,[rax+CONTROL.value]                 ; -1, wenn nichts gewählt ist
  ret
.whole:
  mov    edx,-1
  ret
endp

; Sucht das Element an einer Stelle, auch Labels und gesperrte Controls. Text im Hintergrund einer SVG-Oberfläche
; liegt unter allen Controls, nur nicht unter den Bereichen, in denen er steht.
; Eingabe: x, y in Pixeln der View, Ausgabe: rax, edx = Element, notfalls die View selbst, rax = 0, wenn ein eigenes
; Control bei der Frage nach seinen Zeilen verschwindet
; Zerstört: flüchtige Register
func acc_At uses rbx rsi, view:i, x:l, y:l
  locals
    .part RECT
  endl
  mov    rax,[view]
  mov    rbx,[rax+VIEW.last]
  xor    esi,esi                                 ; rsi = der oberste Text im Hintergrund oder 0
.next:
  test   rbx,rbx
  jz     .none
  fastcall acc_IsShown,rbx
  test   eax,eax
  jz     .step
  fastcall wgt_Clip,rbx,addr .part
  test   eax,eax
  jz     .step
  mov    eax,[x]
  cmp    eax,[.part.left]
  jl     .step
  cmp    eax,[.part.right]
  jge    .step
  mov    eax,[y]
  cmp    eax,[.part.top]
  jl     .step
  cmp    eax,[.part.bottom]
  jl     .found
.step:
  mov    rbx,[rbx+WIDGET.prev]
  jmp    .next
.found:
  mov    rcx,[rbx+OBJECT.class]
  lea    rax,[brd_text]
  cmp    rcx,rax
  je     .text
  mov    rax,rsi
  test   rsi,rsi
  jz     .control
.around:
  mov    rax,[rax+WIDGET.area]
  cmp    rax,rbx
  je     .behind
  test   rax,rax
  jnz    .around
.control:
  mov    rax,rbx
  mov    edx,-1
  test   [rcx+CTLCLASS.caps],CTL_TABLE
  jnz    .table
  test   [rcx+CTLCLASS.caps],CTL_ROWS
  jnz    .custom
  lea    r8,[lst_class]
  cmp    rcx,r8
  jne    .done
  fastcall bar_Shown,[rbx+LIST.bar]
  test   eax,eax
  jz     .row
  mov    rax,[rbx+LIST.bar]
  mov    ecx,[x]
  mov    edx,-1
  cmp    ecx,[rax+WIDGET.rect.left]
  jge    .list
.row:
  fastcall lst_Hit,rbx,[y]
  mov    edx,eax
.list:
  mov    rax,rbx
  ret
.table:
  fastcall acc_AtGrid,rbx,[x],[y]
  mov    rax,rbx
  ret
.custom:
  fastcall cst_RowAt,rbx,[x],[y]
  mov    edx,eax
  xor    eax,eax
  cmp    [rbx+OBJECT.handle],0
  cmovne rax,rbx
  ret
.text:
  test   rsi,rsi
  cmovz  rsi,rbx
  jmp    .step
.none:
  test   rsi,rsi
  cmovz  rsi,[view]
.behind:
  mov    rax,rsi
  mov    edx,-1
.done:
  ret
endp

; Der sichtbare Teil eines Controls oder einer Zeile auf dem Bildschirm.
; Eingabe: rect = RECT für das Ergebnis, Ausgabe: eax = 0, wenn nichts zu sehen ist, sonst 1
; Zerstört: flüchtige Register
func acc_Rect uses rbx rsi rdi, item:i, row:l, rect:i
  locals
    .box RECT
  endl
  mov    rbx,[item]
  mov    rdi,[rect]
  cmp    [row],0
  jl     .known
  fastcall acc_Caps,rbx
  test   eax,CTL_ROWS
  jz     .known
  fastcall cst_Ask,rbx,[row],addr .box           ; zuerst, danach kann alles andere anders sein
  test   eax,eax
  jz     .none
.known:
  fastcall acc_IsShown,rbx
  test   eax,eax
  jz     .none
  mov    rsi,[rbx+WIDGET.view]
  cmp    [rsi+VIEW.popup],0
  je     .open
  fastcall pop_IsOpen,rsi
  test   eax,eax
  jz     .none
.open:
  fastcall acc_Visible,rbx,rdi
  cmp    [row],0
  jl     .limited
  lea    rax,[cmb_class]                         ; die Einträge zeigt erst ihr Aufklappfenster
  cmp    [rbx+OBJECT.class],rax
  je     .none
  fastcall acc_Caps,rbx
  test   eax,CTL_TABLE
  jnz    .table
  test   eax,CTL_ROWS
  jnz    .limit
  fastcall ctl_Px,rbx,LST_FRAME
  mov    ecx,[rbx+WIDGET.rect.left]
  add    ecx,eax
  mov    [.box.left],ecx
  mov    ecx,[rbx+WIDGET.rect.right]
  sub    ecx,eax
  mov    [.box.right],ecx
  mov    ecx,[rbx+WIDGET.rect.top]
  add    ecx,eax
  mov    [.box.top],ecx
  mov    ecx,[rbx+WIDGET.rect.bottom]
  sub    ecx,eax
  mov    [.box.bottom],ecx
  fastcall bar_Shown,[rbx+LIST.bar]
  test   eax,eax
  jz     .no_bar
  mov    rax,[rbx+LIST.bar]
  mov    eax,[rax+WIDGET.rect.left]
  mov    [.box.right],eax
.no_bar:
  fastcall wgt_Limit,rdi,addr .box
  fastcall lst_Edge,rbx,[row]
  mov    [.box.top],eax
  mov    edx,[row]
  inc    edx
  fastcall lst_Edge,rbx,edx
  mov    [.box.bottom],eax
.limit:
  fastcall wgt_Limit,rdi,addr .box
  jmp    .limited
.table:
  fastcall acc_RectGrid,rbx,[row],rdi
.limited:
  mov    eax,[rdi+RECT.left]
  cmp    eax,[rdi+RECT.right]
  jge    .none
  mov    eax,[rdi+RECT.top]
  cmp    eax,[rdi+RECT.bottom]
  jge    .none
  fastcall acc_ToScreen,rsi,rdi
  ret
.none:
  xor    eax,eax
  ret
endp

; Der Teil eines Controls, den Scrollbereiche und Fenster zeigen, in Pixeln der View.
; Eingabe: rect = RECT für das Ergebnis, leer ist es bei left >= right oder top >= bottom
; Zerstört: flüchtige Register
func acc_Visible, item:i, rect:i
  locals
    .box RECT
  endl
  fastcall wgt_Clip,rcx,rdx
  mov    [.box.right],0
  mov    [.box.bottom],0
  mov    rax,[item]
  mov    rax,[rax+WIDGET.view]
  invoke GetClientRect,[rax+VIEW.window],addr .box ; scheitert es, bleibt nichts übrig
  mov    [.box.left],0
  mov    [.box.top],0
  fastcall wgt_Limit,[rect],addr .box
  ret
endp

; Rechnet ein Rechteck der View in Pixel des Bildschirms um. Ausgabe: eax = 1, bei Fehler 0
; Zerstört: flüchtige Register
func acc_ToScreen uses rbx rsi, view:i, rect:i
  mov    rbx,[rcx+VIEW.window]
  mov    rsi,rdx
  invoke ClientToScreen,rbx,rsi
  test   eax,eax
  jz     .done
  invoke ClientToScreen,rbx,addr rsi+RECT.right
.done:
  ret
endp

; --- Name ---

; Das Label, das ein Control ohne eigene Beschriftung benennt: das unmittelbar davor angelegte. Text im Hintergrund
; einer SVG-Oberfläche zählt dabei nicht.
; Ausgabe: rax = CONTROL oder 0, zerstört: flüchtige Register
func acc_LabelOf, item:i
  xor    eax,eax
  mov    rdx,[rcx+OBJECT.class]
  test   [rdx+CTLCLASS.caps],CTL_FIELD+CTL_RANGE+CTL_LIST+CTL_ROWS
  jz     .done
  fastcall brd_SkipText,[rcx+WIDGET.prev],WIDGET.prev
  mov    r8,rax
  xor    eax,eax
  test   r8,r8
  jz     .done
  mov    rcx,[item]
  lea    r9,[ctl_label]
  cmp    [r8+OBJECT.class],r9
  jne    .done
  mov    r9,[rcx+WIDGET.area]
  cmp    [r8+WIDGET.area],r9
  jne    .done
  mov    r9,[r8+CONTROL.text]
  cmp    word [r9],0
  cmovne rax,r8
.done:
  ret
endp

; Name eines Elements. Es gilt der erste, den es gibt: ControlSetAccessibleName(), die eigene
; Beschriftung, das Label davor, der Tooltip. Bei der Zeile eines eigenen Controls antwortet das Programm, danach kann
; das Control freigegeben sein, siehe cst_Ask.
; Ausgabe: rax = Text oder 0, edx = Zeichen oder -1 für alle, zerstört: flüchtige Register
func acc_Name uses rbx, item:i, row:l
  mov    rbx,[item]
  cmp    [row],0
  jge    .row
  fastcall acc_View,rbx
  cmp    rax,rbx
  je     .view
  fastcall acc_Caps,rbx
  test   eax,CTL_LIST
  jz     .own
  mov    rcx,[rbx+LIST.model]                    ; die Liste im Aufklappfenster heißt wie ihre ComboBox
  mov    rbx,rcx
.own:
  mov    rax,[rbx+CONTROL.access]
  test   rax,rax
  jnz    .whole
  fastcall acc_Caps,rbx
  test   eax,CTL_CLOSE
  jnz    .close
  test   eax,CTL_PAGE
  jnz    .page
  test   eax,CTL_FIELD
  jnz    .label
  test   eax,CTL_TEXT
  jz     .label
  mov    rcx,[rbx+CONTROL.text]
  cmp    word [rcx],0
  je     .label
  test   eax,CTL_ITEM
  jz     .shown
  fastcall mnu_Label,rbx                         ; ohne & und Tastenkürzel
  jmp    .whole
.shown:
  fastcall ctl_Shown,rbx
  jmp    .whole
.close:
  fastcall acc_InLanguage,addr acc_close_names
  jmp    .whole
.page:                                           ; heißt wie ihr Reiter
  xor    eax,eax
  mov    rcx,[rbx+TABPAGE.head]
  test   rcx,rcx
  jz     .whole                                  ; er ist beim Freigeben schon weg
  fastcall acc_Name,rcx,-1
  ret
.label:
  fastcall acc_LabelOf,rbx
  test   rax,rax
  jz     .tooltip
  fastcall ctl_Shown,rax
  jmp    .whole
.tooltip:
  mov    rax,[rbx+CONTROL.tooltip]
.whole:
  mov    edx,-1
  ret
.row:
  fastcall acc_Caps,rbx
  test   eax,CTL_TABLE
  jnz    .table
  test   eax,CTL_ROWS
  jnz    .custom
  mov    rax,[rbx+LIST.model]
  mov    rax,[rax+LIST.rows]
  mov    ecx,[row]
  mov    rax,[rax+rcx*8]
  jmp    .whole
.custom:
  fastcall cst_Ask,rbx,[row],0
  test   eax,eax
  jz     .whole
  mov    rax,[rbx+CUSTOM.row_text]
  jmp    .whole
.table:
  fastcall acc_NameGrid,rbx,[row]
  jmp    .whole
.view:                                           ; ein Untermenü heißt wie sein Eintrag, ein Tooltip wie
  xor    eax,eax                                 ; sein Text
  mov    rcx,[rbx+VIEW.entry]
  test   rcx,rcx
  jz     .no_entry
  fastcall mnu_Label,rcx
  jmp    .whole
.no_entry:
  cmp    [rbx+VIEW.popup],POP_TIP
  jne    .whole
  mov    rax,[rbx+VIEW.first]
  test   rax,rax
  jz     .whole
  mov    rax,[rax+CONTROL.text]
  jmp    .whole
endp

; --- Eigenschaften: func(item, row), Ausgabe rax = Wert, ACC_NONE bei Zahlen und 0 bei allem anderen
; heißt: gibt es nicht. Bei Texten ist edx die Zahl der Zeichen oder -1 für alle. Zerstört: flüchtige

func acc_IsRole uses rbx, item:i, row:l
  mov    rbx,rcx
  cmp    [row],0
  jl     .no_row
  fastcall acc_IsTable,rbx
  test   eax,eax
  mov    eax,UIA_ListItemControlTypeId
  jz     .done
  fastcall acc_RoleGrid,[row]
  ret
.no_row:
  fastcall acc_View,rbx
  cmp    rax,rbx
  je     .view
  mov    rax,[rbx+OBJECT.class]
  mov    eax,[rax+CTLCLASS.role]
  ret
.view:
  mov    ecx,[rbx+VIEW.popup]
  mov    eax,UIA_PaneControlTypeId
  cmp    ecx,POP_LIST                            ; auch 0
  jbe    .done
  mov    eax,UIA_ToolTipControlTypeId
  cmp    ecx,POP_TIP
  je     .done
  mov    eax,UIA_MenuControlTypeId
.done:
  ret
endp

; Ein Schalter ist für UIA ein Button, der umschaltet, ein Drehregler ein Slider. Vorgelesen werden soll das
; Richtige
func acc_IsRoleName, item:i, row:l
  xor    eax,eax
  lea    r9,[acc_switch_names]
  lea    r8,[ctl_switch]
  cmp    [rcx+OBJECT.class],r8
  je     .found
  lea    r9,[acc_knob_names]
  lea    r8,[knb_class]
  cmp    [rcx+OBJECT.class],r8
  jne    .done
.found:
  fastcall acc_InLanguage,r9
.done:
  mov    edx,-1
  ret
endp

; Ein Wort in der Sprache des Benutzers. Eingabe: names = Zeiger auf das deutsche und das englische
; Ausgabe: rax = Text, zerstört: flüchtige Register
func acc_InLanguage uses rbx, names:i
  mov    rbx,rcx
  invoke GetThreadUILanguage
  and    eax,3FFh                                ; ohne das Land
  mov    rdx,[rbx]
  cmp    eax,LANG_GERMAN
  mov    rax,[rbx+8]
  cmove  rax,rdx
  ret
endp

func acc_IsHelp uses rbx, item:i, row:l
  xor    ebx,ebx
  test   edx,edx
  jns    .done
  fastcall acc_View,rcx
  cmp    rax,rcx
  je     .done
  fastcall acc_Caps,rcx
  test   eax,CTL_CLOSE                           ; "Schließen" allein sagt nicht, was
  jnz    .close
  mov    rcx,[item]
  mov    rbx,[rcx+CONTROL.tooltip]
  fastcall acc_Name,rcx,-1
  cmp    rax,rbx                                 ; nicht zweimal dasselbe
  jne    .done
  xor    ebx,ebx
.done:
  mov    rax,rbx
  mov    edx,-1
  ret
.close:
  mov    rcx,[item]
  mov    rcx,[rcx+TABCLOSE.head]
  test   rcx,rcx
  jz     .done
  fastcall acc_Name,rcx,-1
  ret
endp

func acc_IsKeys uses rbx, item:i, row:l
  mov    rbx,rcx
  fastcall acc_Caps,rcx
  test   eax,CTL_ITEM
  mov    eax,0
  jz     .done
  fastcall mnu_Keys,rbx
.done:
  mov    edx,-1
  ret
endp

; Der unterstrichene Buchstabe: "Alt+D" in der Menüleiste und bei Controls, auch wenn er in ihrem Label steht, "D" in
; einem Menü
func acc_IsAccessKey uses rbx, item:i, row:l
  mov    rbx,rcx
  fastcall acc_Caps,rcx
  test   eax,CTL_ITEM
  jz     .control
  fastcall mnu_Parse,[rbx+CONTROL.text],0,9
  jmp    .parsed
.control:
  lea    rax,[ctl_label]                         ; ein Label bedient niemand
  cmp    [rbx+OBJECT.class],rax
  je     .none
  fastcall acc_LabelOf,rbx
  test   rax,rax
  cmovz  rax,rbx
  fastcall ltr_Of,rax
.parsed:
  test   eax,eax
  js     .none
  invoke CharUpperW,rdx                          ; mit einem Zeichen statt eines Zeigers wandelt es dieses um
  mov    [acc_key+8],ax
  mov    rcx,[rbx+OBJECT.class]
  lea    rdx,[mbr_head]
  lea    rax,[acc_key]
  cmp    rcx,rdx
  je     .done
  test   [rcx+CTLCLASS.caps],CTL_ITEM
  jz     .done
  add    rax,8
  jmp    .done
.none:
  xor    eax,eax
.done:
  mov    edx,-1
  ret
endp

; Ebene einer Überschrift
func acc_IsHeading, item:i, row:l
  mov    rax,ACC_NONE
  test   edx,edx
  jns    .done
  lea    r8,[win_class]
  cmp    [rcx+OBJECT.class],r8
  je     .done
  mov    ecx,[rcx+CONTROL.heading]
  test   ecx,ecx
  jz     .done
  lea    eax,[rcx+HeadingLevel_None]
.done:
  ret
endp

; Ausgabe: eax = AUI_LANDMARK_... einer VIEW oder eines Controls, bei einer Zeile 0, zerstört: r8
func acc_LandmarkOf, item:i, row:l
  xor    eax,eax
  test   edx,edx
  jns    .done
  lea    r8,[win_class]
  cmp    [rcx+OBJECT.class],r8
  je     .view
  mov    eax,[rcx+CONTROL.landmark]
  ret
.view:
  mov    eax,[rcx+VIEW.landmark]
.done:
  ret
endp

func acc_IsLandmark, item:i, row:l
  fastcall acc_LandmarkOf,rcx,edx
  lea    rcx,[acc_landmarks]
  mov    ecx,[rcx+rax*4]
  mov    rax,ACC_NONE
  test   ecx,ecx
  jz     .done
  mov    eax,ecx
.done:
  ret
endp

; Wie ein Bereich heißt, für den UIA keine eigene Art hat
func acc_IsLandmarkName uses rbx, item:i, row:l
  fastcall acc_LandmarkOf,rcx,edx
  cmp    eax,AUI_LANDMARK_REGION
  mov    eax,0
  jne    .done
  fastcall acc_InLanguage,addr acc_region_names
.done:
  mov    edx,-1
  ret
endp

func acc_IsLive, item:i, row:l
  mov    rax,ACC_NONE
  test   edx,edx
  jns    .done
  lea    r8,[win_class]
  cmp    [rcx+OBJECT.class],r8
  je     .done
  mov    ecx,[rcx+WIDGET.live]
  test   ecx,ecx
  jz     .done
  mov    eax,ecx
.done:
  ret
endp

func acc_IsFocused uses rbx, item:i, row:l
  mov    rbx,rcx
  fastcall acc_View,rcx
  fastcall acc_FocusOf,rax
  lea    rcx,[win_class]
  cmp    [rbx+OBJECT.class],rcx
  je     .view
  cmp    rax,rbx
  sete   al
  cmp    edx,[row]
  sete   cl
  and    al,cl
  movzx  eax,al
  ret
.view:                                           ; für Windows hat ihn immer das Fenster, hier nur, solange
  mov    rcx,ACC_NONE                            ; ihn kein Control darin hat
  test   rax,rax
  mov    eax,0
  cmovz  rax,rcx
  ret
endp

func acc_IsFocusable uses rbx, item:i, row:l
  mov    rbx,rcx
  fastcall acc_View,rcx
  cmp    rax,rbx
  je     .none
  cmp    [row],0
  jl     .no_row
  cmp    [row],LST_MAX                           ; bei einer Tabelle nur ihre Zeilen
  jge    .no
  lea    rax,[cmb_class]                         ; ihre Einträge bekommen ihn nur im Aufklappfenster
  cmp    [rbx+OBJECT.class],rax
  je     .no
  jmp    .enabled
.no_row:
  fastcall acc_Caps,rbx
  test   eax,CTL_ITEM
  jz     .no_item
.enabled:
  mov    eax,[rbx+WIDGET.flags]
  and    eax,WGT_ENABLED
  shr    eax,1
  assert WGT_ENABLED = 2
  ret
.no_item:
  mov    eax,[rbx+WIDGET.flags]
  and    eax,WGT_TABMASK
  cmp    eax,WGT_TABSTOP
  jne    .no
  fastcall scr_IsStop,rbx
  ret
.no:
  xor    eax,eax
  ret
.none:
  mov    rax,ACC_NONE
  ret
endp

func acc_IsEnabled, item:i, row:l
  fastcall acc_View,rcx
  cmp    rax,rcx
  mov    rax,ACC_NONE
  je     .done
  mov    eax,[rcx+WIDGET.flags]
  and    eax,WGT_ENABLED
  shr    eax,1
.done:
  ret
endp

; Ein Bild ohne Namen ist nur Schmuck und wird übergangen, ebenso der Text eines eigenen Controls
func acc_IsControl, item:i, row:l
  mov    rdx,[rcx+OBJECT.class]
  mov    eax,1
  lea    r8,[ctl_image]
  cmp    rdx,r8
  je     .image
  lea    r8,[cst_classes+AUI_ROLE_IMAGE*sizeof.CTLCLASS]
  cmp    rdx,r8
  je     .image
  lea    r8,[cst_classes+AUI_ROLE_TEXT*sizeof.CTLCLASS]
  cmp    rdx,r8
  jne    .done
.image:
  fastcall acc_Name,rcx,-1
  test   rax,rax
  setnz  al
  movzx  eax,al
.done:
  ret
endp

func acc_IsContent, item:i, row:l
  xor    eax,eax
  cmp    edx,ACC_HEAD                            ; Kopfzeile und Überschriften gehören nicht zum Inhalt
  jge    .done
  lea    r8,[mnu_line]
  cmp    [rcx+OBJECT.class],r8
  je     .done
  fastcall acc_IsControl,rcx,edx
.done:
  ret
endp

func acc_IsLabel, item:i, row:l
  xor    eax,eax
  test   edx,edx
  jns    .done
  fastcall acc_View,rcx
  cmp    rax,rcx
  mov    eax,0
  je     .done
  cmp    [rcx+CONTROL.access],0
  jne    .done
  fastcall acc_LabelOf,rcx
  test   rax,rax
  jz     .done
  mov    [item],rax
  fastcall acc_IsShown,rax                       ; ein verborgenes benennt, ist aber kein Element
  test   eax,eax
  jz     .done
  fastcall acc_Element,[item],-1
.done:
  ret
endp

func acc_IsPassword uses rbx, item:i, row:l
  mov    rbx,rcx
  fastcall acc_Caps,rcx
  test   eax,CTL_FIELD
  mov    rax,ACC_NONE
  jz     .done
  xor    eax,eax
  test   [rbx+FIELD.flags],FLD_PASSWORD
  setnz  al
.done:
  ret
endp

func acc_IsOffscreen uses rbx, item:i, row:l
  locals
    .rect RECT
  endl
  mov    rbx,rcx
  fastcall acc_View,rcx
  cmp    rax,rbx
  mov    rax,ACC_NONE
  je     .done
  fastcall acc_Rect,rbx,[row],addr .rect
  xor    eax,1
.done:
  ret
endp

func acc_IsOrientation, item:i, row:l
  mov    rdx,rcx
  mov    rcx,[rcx+OBJECT.class]
  lea    rax,[tab_class]
  cmp    rcx,rax
  je     .tabs
  lea    rax,[ctl_slider]
  cmp    rcx,rax
  je     .flat
  lea    rax,[ctl_progress]
  cmp    rcx,rax
.flat:
  mov    eax,OrientationType_Horizontal
  mov    rcx,ACC_NONE
  cmovne rax,rcx
  ret
.tabs:                                           ; oben liegende Reiter sind der Normalfall und nennen keine
  mov    eax,OrientationType_Vertical
  mov    rcx,ACC_NONE
  cmp    [rdx+TABS.vertical],0
  cmove  rax,rcx
  ret
endp

func acc_IsFramework, item:i, row:l
  lea    rax,[acc_framework]
  mov    edx,-1
  ret
endp

func acc_IsPosition, item:i, row:l
  fastcall acc_SetOf,rcx,edx
  ret
endp

func acc_IsSetSize, item:i, row:l
  fastcall acc_SetOf,rcx,edx
  mov    eax,edx
  cdqe
  ret
endp

; Der wievielte von wie vielen: Zeile, Optionsfeld seiner Gruppe oder Eintrag eines Menüs, auch der Leiste.
; Ausgabe: rax, edx = Nummer ab 1 und Anzahl oder beide ACC_NONE, zerstört: flüchtige Register
func acc_SetOf uses rbx rsi rdi r12, item:i, row:l
  mov    rbx,[item]
  cmp    [row],0
  jl     .no_row
  cmp    [row],LST_MAX                           ; Zellen und Überschriften haben eigene Nummern
  jge    .none
  fastcall acc_Rows,rbx
  mov    edx,eax
  mov    eax,[row]
  inc    eax
  ret
.no_row:
  fastcall acc_IsShown,rbx                       ; eine View nicht
  test   eax,eax
  jz     .none
  cmp    [rbx+WIDGET.group],0
  jne    .count
  fastcall acc_Caps,rbx
  test   eax,CTL_ITEM
  jz     .none
.count:
  mov    rax,[rbx+WIDGET.view]
  mov    rsi,[rax+VIEW.first]
  xor    edi,edi                                 ; edi = Anzahl, r12d = Nummer
  xor    r12d,r12d
.next:
  test   rsi,rsi
  jz     .counted
  mov    rax,[rsi+WIDGET.group]
  cmp    rax,[rbx+WIDGET.group]
  jne    .step
  mov    rax,[rsi+OBJECT.class]
  cmp    rax,[rbx+OBJECT.class]
  jne    .step
  test   [rax+CTLCLASS.caps],CTL_ITEM
  jz     .same
  mov    rax,[rsi+WIDGET.area]                   ; nicht die einer zweiten Leiste
  cmp    rax,[rbx+WIDGET.area]
  jne    .step
.same:
  fastcall acc_IsShown,rsi
  test   eax,eax
  jz     .step
  inc    edi
  cmp    rsi,rbx
  cmove  r12d,edi
.step:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .next
.counted:
  mov    eax,r12d
  mov    edx,edi
  ret
.none:
  mov    rax,ACC_NONE
  mov    edx,ACC_NONE
  ret
endp

; Füllt einen VARIANT.
; Eingabe: type = VT_..., value und length wie bei den Eigenschaften, VT_UNKNOWN verbraucht die Referenz
; Ausgabe: eax = HRESULT, bei Fehler oder ohne Wert ist er leer, zerstört: flüchtige Register
func acc_SetVariant uses rbx, variant:i, type:l, value:i, length:l
  mov    rbx,[variant]
  mov    qword [rbx],VT_EMPTY
  mov    rax,[value]
  mov    edx,[type]
  cmp    edx,VT_R8
  je     .store
  cmp    edx,VT_BSTR
  je     .text
  cmp    edx,VT_UNKNOWN
  je     .pointer
  cmp    rax,ACC_NONE
  je     .done
  cmp    edx,VT_BOOL
  jne    .store
  neg    eax                                     ; VARIANT_TRUE ist -1
  jmp    .store
.text:
  test   rax,rax
  jz     .done
  mov    qword [rbx+8],0
  fastcall acc_PutText,addr rbx+8,rax,[length]
  test   eax,eax
  jnz    .failed
  mov    dword [rbx],VT_BSTR
  jmp    .done
.pointer:
  test   rax,rax
  jz     .done
.store:
  mov    [rbx+8],rax
  mov    [rbx],edx
.done:
  xor    eax,eax
.failed:
  ret
endp

; --- IRawElementProviderSimple: func(ACCCALL, Element) oder bei ACC_ALWAYS func(ACCCALL), Ausgabe
; eax = HRESULT ---

func acc_GetOptions, request:i
  mov    rcx,[rcx+ACCCALL.a]
  mov    dword [rcx],ProviderOptions_ServerSideProvider+ProviderOptions_UseComThreading
  xor    eax,eax
  ret
endp

func acc_GetPropertyValue uses rbx, request:i, item:i
  mov    eax,dword [rcx+ACCCALL.a]
  lea    rbx,[acc_properties]
.next:
  cmp    dword [rbx],0
  je     .none
  cmp    [rbx],eax
  je     .found
  add    rbx,16
  jmp    .next
.found:
  mov    r8,[rcx+ACCCALL.object]
  mov    r9,[item]
  fastcall qword [rbx+8],r9,[r8+ACCOBJECT.row]
  mov    r9,[item]
  cmp    [r9+OBJECT.handle],0                    ; das Programm hat es bei der Frage nach einer Zeile freigegeben
  je     .gone
  mov    r9d,edx
  mov    r8,rax
  mov    rax,[request]
  fastcall acc_SetVariant,[rax+ACCCALL.b],dword [rbx+4],r8,r9d
  ret
.none:
  xor    eax,eax
  ret
.gone:
  mov    eax,UIA_E_ELEMENTNOTAVAILABLE
  ret
endp

func acc_GetHost, request:i
  mov    rax,[rcx+ACCCALL.object]
  cmp    [rax+ACCOBJECT.root],0
  jne    .none
  mov    rdx,[rcx+ACCCALL.a]
  fastcall [acc_UiaHostProviderFromHwnd],[rax+ACCOBJECT.window],rdx
  ret
.none:
  xor    eax,eax
  ret
endp

; --- IRawElementProviderFragment ---

func acc_Navigate uses rbx, request:i, item:i
  mov    rbx,rcx
  mov    rax,[rbx+ACCCALL.object]
  mov    r10,[item]
  fastcall acc_Step,r10,[rax+ACCOBJECT.row],dword [rbx+ACCCALL.a]
  mov    r8d,edx
  fastcall acc_PutFragment,[rbx+ACCCALL.b],rax,r8d
  ret
endp

; Die Kennung eines Elements: Handle und Zeile. Die View hat schon eine über ihr Fenster
func acc_GetRuntimeId uses rbx rsi, request:i
  locals
    .id    rd 4
    .index dd ?
  endl
  mov    rbx,rcx
  mov    rdx,[rbx+ACCCALL.object]
  cmp    [rdx+ACCOBJECT.root],0
  je     .none
  mov    [.id],UiaAppendRuntimeId
  mov    rax,[rdx+ACCOBJECT.handle]
  mov    [.id+4],eax
  shr    rax,32
  mov    [.id+8],eax
  mov    eax,[rdx+ACCOBJECT.row]
  mov    [.id+12],eax
  fastcall [acc_SafeArrayCreateVector],VT_I4,0,4
  mov    rsi,rax
  test   rax,rax
  jz     .put
  mov    [.index],0
.next:
  mov    eax,[.index]
  lea    r8,[.id]
  lea    r8,[r8+rax*4]
  fastcall [acc_SafeArrayPutElement],rsi,addr .index,r8
  test   eax,eax
  js     .failed
  inc    [.index]
  cmp    [.index],4
  jb     .next
.put:
  fastcall acc_Put,[rbx+ACCCALL.a],rsi
  ret
.failed:
  fastcall [acc_SafeArrayDestroy],rsi
  mov    eax,E_OUTOFMEMORY
  ret
.none:
  xor    eax,eax
  ret
endp

; Lage auf dem Bildschirm als x, y, Breite, Höhe. Bei der View bleibt sie leer, die kennt UIA selbst
func acc_GetBounds uses rbx, request:i, item:i
  locals
    .rect RECT
  endl
  mov    rbx,rcx
  mov    rax,[rbx+ACCCALL.object]
  mov    r10,[item]
  fastcall acc_Rect,r10,[rax+ACCOBJECT.row],addr .rect
  test   eax,eax
  jz     .none
  fastcall acc_SetBounds,[rbx+ACCCALL.a],addr .rect
.done:
  xor    eax,eax
  ret
.none:
  mov    rcx,[item]
  cmp    [rcx+OBJECT.handle],0                   ; wie in acc_GetPropertyValue
  jne    .done
  mov    eax,UIA_E_ELEMENTNOTAVAILABLE
  ret
endp

; Schreibt ein RECT als vier double: x, y, Breite, Höhe. Zerstört: rax, xmm0
func acc_SetBounds, target:i, rect:i
  cvtsi2sd xmm0,[rdx+RECT.left]
  movsd  qword [rcx],xmm0
  cvtsi2sd xmm0,[rdx+RECT.top]
  movsd  qword [rcx+8],xmm0
  mov    eax,[rdx+RECT.right]
  sub    eax,[rdx+RECT.left]
  cvtsi2sd xmm0,eax
  movsd  qword [rcx+16],xmm0
  mov    eax,[rdx+RECT.bottom]
  sub    eax,[rdx+RECT.top]
  cvtsi2sd xmm0,eax
  movsd  qword [rcx+24],xmm0
  ret
endp

; Holt den Tastaturfokus. Bei einer Zeile wird sie gewählt, wie mit den Pfeiltasten
func acc_SetFocus uses rbx rsi, request:i, item:i
  mov    rbx,[item]
  mov    rax,[rcx+ACCCALL.object]
  mov    esi,[rax+ACCOBJECT.row]
  fastcall acc_View,rbx
  cmp    rax,rbx                                 ; das Fenster selbst holt sich UIA
  je     .done
  fastcall acc_Usable,rbx
  test   eax,eax
  jnz    .failed
  fastcall acc_IsFocusable,rbx,esi
  test   eax,eax
  jz     .refused
  mov    rcx,[rbx+WIDGET.view]
  cmp    [rcx+VIEW.popup],0
  jne    .popup
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_ITEM
  jnz    .bar
  fastcall win_ShowCues,rcx,1
  mov    rax,[rbx+OBJECT.handle]
  mov    [item],rax
  fastcall win_FocusWidget,rbx                   ; dabei kann das Programm das Control freigeben
  fastcall wgt_Get,[item]
  test   rax,rax
  jz     .gone
  mov    rcx,[rbx+WIDGET.view]
  cmp    [rcx+VIEW.active],0
  je     .refused
  cmp    [rcx+VIEW.lent],0                       ; UIA gibt den Fokus zuerst dem Fenster. Kam er dabei aus einem Gadget,
  je     .note                                   ; ist auch das Control von vorhin wieder ein neues
  mov    [rcx+VIEW.known],0
  mov    [rcx+VIEW.held],0                       ; und der Benutzer war nie dort
.note:
  fastcall win_NoteFocus,rcx,1
  fastcall scr_Reveal,rbx
  test   esi,esi
  js     .done
  fastcall acc_Caps,rbx
  test   eax,CTL_ROWS
  jnz    .custom
  fastcall lst_Choose,rbx,esi
  jmp    .done
.custom:
  fastcall cst_Choose,rbx,esi
  jmp    .done
.bar:                                            ; wie mit Alt
  invoke GetFocus
  test   rax,rax
  jz     .refused                                ; ein anderes Programm hat die Tastatur
  fastcall pop_Close
  fastcall mbr_Activate,rbx
  jmp    .done
.popup:
  test   esi,esi
  jns    .row
  fastcall pop_CloseAbove,rcx
  fastcall mnu_Mark,[rbx+WIDGET.view],rbx
  jmp    .done
.row:
  fastcall lst_Choose,rbx,esi                    ; markiert dort nur
.done:
  xor    eax,eax
  ret
.gone:
  mov    eax,UIA_E_ELEMENTNOTAVAILABLE
  ret
.refused:
  mov    eax,UIA_E_INVALIDOPERATION
.failed:
  ret
endp

func acc_GetRoot, request:i
  mov    rdx,[rcx+ACCCALL.object]
  mov    rax,[rdx+ACCOBJECT.root]
  test   rax,rax
  cmovz  rax,rdx
  lock   inc [rax+ACCOBJECT.refs]
  add    rax,16                                  ; IRawElementProviderFragmentRoot ist die dritte Schnittstelle
  mov    rcx,[rcx+ACCCALL.a]
  mov    [rcx],rax
  xor    eax,eax
  ret
endp

; --- IRawElementProviderFragmentRoot ---

func acc_FromPoint uses rbx, request:i, item:i
  locals
    .point POINT
  endl
  mov    rbx,rcx
  cvttsd2si eax,[rbx+ACCCALL.a]
  mov    [.point.x],eax
  cvttsd2si eax,[rbx+ACCCALL.b]
  mov    [.point.y],eax
  mov    rax,[item]
  invoke ScreenToClient,[rax+VIEW.window],addr .point
  test   eax,eax
  jz     .done
  fastcall acc_At,[item],[.point.x],[.point.y]
  mov    r8d,edx
  fastcall acc_PutFragment,[rbx+ACCCALL.c],rax,r8d
  ret
.done:
  ret
endp

func acc_GetFocus uses rbx, request:i, item:i
  mov    rbx,rcx
  fastcall acc_FocusOf,[item]
  mov    r8d,edx
  fastcall acc_PutFragment,[rbx+ACCCALL.a],rax,r8d
  ret
endp

; Methoden, die nichts zu sagen haben: Das Ergebnis bleibt 0
func acc_Nothing, request:i, item:i
  xor    eax,eax
  ret
endp

; Methoden, die es hier nicht gibt
func acc_Refuse, request:i, item:i
  mov    eax,UIA_E_INVALIDOPERATION
  ret
endp

acc_interface acc_vt_simple,IRawElementProviderSimple.end,0,\
  acc_GetOptions,1,4,ACC_ALWAYS,\
  acc_GetPatternProvider,2,8,0,\
  acc_GetPropertyValue,2,8,0,\
  acc_GetHost,1,8,ACC_ALWAYS

acc_interface acc_vt_fragment,IRawElementProviderFragment.end,1,\
  acc_Navigate,2,8,0,\
  acc_GetRuntimeId,1,8,ACC_ALWAYS,\
  acc_GetBounds,1,32,0,\
  acc_Nothing,1,8,0,\
  acc_SetFocus,0,0,0,\
  acc_GetRoot,1,8,ACC_ALWAYS

acc_interface acc_vt_root,IRawElementProviderFragmentRoot.end,2,\
  acc_FromPoint,3,8,ACC_DOUBLES,\
  acc_GetFocus,1,8,0

postpone
{
section '.data' data readable writeable align 16

acc_kind_element dq IID_IRawElementProviderSimple,acc_vt_simple,IID_IRawElementProviderFragment,acc_vt_fragment,0
acc_kind_root    dq IID_IRawElementProviderSimple,acc_vt_simple,IID_IRawElementProviderFragment,acc_vt_fragment
                 dq IID_IRawElementProviderFragmentRoot,acc_vt_root,0

macro acc_property id,type,function
\{ dd id,type
   dq function \}

acc_properties:
  acc_property UIA_ControlTypePropertyId,VT_I4,acc_IsRole
  acc_property UIA_LocalizedControlTypePropertyId,VT_BSTR,acc_IsRoleName
  acc_property UIA_NamePropertyId,VT_BSTR,acc_Name
  acc_property UIA_HelpTextPropertyId,VT_BSTR,acc_IsHelp
  acc_property UIA_AcceleratorKeyPropertyId,VT_BSTR,acc_IsKeys
  acc_property UIA_AccessKeyPropertyId,VT_BSTR,acc_IsAccessKey
  acc_property UIA_HasKeyboardFocusPropertyId,VT_BOOL,acc_IsFocused
  acc_property UIA_IsKeyboardFocusablePropertyId,VT_BOOL,acc_IsFocusable
  acc_property UIA_IsEnabledPropertyId,VT_BOOL,acc_IsEnabled
  acc_property UIA_IsControlElementPropertyId,VT_BOOL,acc_IsControl
  acc_property UIA_IsContentElementPropertyId,VT_BOOL,acc_IsContent
  acc_property UIA_LabeledByPropertyId,VT_UNKNOWN,acc_IsLabel
  acc_property UIA_IsPasswordPropertyId,VT_BOOL,acc_IsPassword
  acc_property UIA_IsOffscreenPropertyId,VT_BOOL,acc_IsOffscreen
  acc_property UIA_OrientationPropertyId,VT_I4,acc_IsOrientation
  acc_property UIA_FrameworkIdPropertyId,VT_BSTR,acc_IsFramework
  acc_property UIA_PositionInSetPropertyId,VT_I4,acc_IsPosition
  acc_property UIA_SizeOfSetPropertyId,VT_I4,acc_IsSetSize
  acc_property UIA_ItemStatusPropertyId,VT_BSTR,acc_IsStatus
  acc_property UIA_HeadingLevelPropertyId,VT_I4,acc_IsHeading
  acc_property UIA_LandmarkTypePropertyId,VT_I4,acc_IsLandmark
  acc_property UIA_LocalizedLandmarkTypePropertyId,VT_BSTR,acc_IsLandmarkName
  acc_property UIA_LiveSettingPropertyId,VT_I4,acc_IsLive
  dd 0

; In der Reihenfolge von AUI_LANDMARK_...
acc_landmarks      dd 0,UIA_MainLandmarkTypeId,UIA_NavigationLandmarkTypeId,UIA_SearchLandmarkTypeId,UIA_FormLandmarkTypeId,\
                      UIA_CustomLandmarkTypeId
assert $-acc_landmarks = (AUI_LANDMARK_REGION+1)*4

acc_framework      du 'AsmUI',0
acc_key            du 'Alt+?',0
acc_switch_german  du 'Schalter',0
acc_switch_english du 'toggle switch',0
acc_knob_german    du 'Drehregler',0
acc_knob_english   du 'knob',0
acc_region_german  du 'Bereich',0
acc_region_english du 'region',0
acc_close_german   du 'Schließen',0
acc_close_english  du 'Close',0
align 8
acc_close_names    dq acc_close_german,acc_close_english
acc_region_names   dq acc_region_german,acc_region_english
acc_switch_names   dq acc_switch_german,acc_switch_english
acc_knob_names     dq acc_knob_german,acc_knob_english
}
