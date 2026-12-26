; access/grid.inc - die Tabelle für Screenreader: Zeilen, Zellen und Überschriften, siehe access.inc
;
; Unter der Tabelle liegen die Kopfzeile mit ihren Überschriften und die Zeilen mit ihren Zellen. Wie bei einer
; Liste nennt eine einzige Zahl das Element, in ACCOBJECT.row und überall, wo row steht:
;
;   -1                                    die Tabelle
;   Zeile                                 eine Zeile
;   Zeile + (Spalte+1) shl ACC_COLUMN     eine Zelle
;   ACC_HEAD                              die Kopfzeile
;   ACC_HEAD + Spalte+1                   eine Überschrift
;
; Versteckte Spalten gibt es für Screenreader nicht, ihre Nummern dort zählen nur die sichtbaren.

ACC_COLUMN = 22
ACC_HEAD   = 1 shl 30
assert LST_MAX = 1 shl ACC_COLUMN & (TBL_COLUMNS+1) shl ACC_COLUMN = ACC_HEAD

; Zerlegt row. Ausgabe: eax = Zeile, -1 bei Tabelle und Kopfzeile, edx = Spalte oder -1, zerstört: rcx
func acc_Split, row:l
  mov    eax,-1
  mov    edx,-1
  test   ecx,ecx
  js     .done
  test   ecx,ACC_HEAD
  jnz    .head
  mov    edx,ecx
  shr    edx,ACC_COLUMN
  dec    edx
  mov    eax,ecx
  and    eax,LST_MAX-1
  ret
.head:
  lea    edx,[rcx-ACC_HEAD-1]
.done:
  ret
endp

; Setzt row für eine Zelle oder Überschrift zusammen. Eingabe: row = Zeile, -1 = Kopfzeile; column = Spalte,
; -1 = die ganze Zeile
; Ausgabe: eax, zerstört: rcx, rdx
func acc_Join, row:l, column:l
  lea    eax,[rdx+ACC_HEAD+1]
  test   ecx,ecx
  js     .done
  lea    eax,[rdx+1]
  shl    eax,ACC_COLUMN
  or     eax,ecx
.done:
  ret
endp

; Ist es eine Tabelle? Ausgabe: eax = nicht 0 oder 0, zerstört: rdx, r8
func acc_IsTable, item:i
  fastcall acc_Caps,rcx
  and    eax,CTL_TABLE
  ret
endp

; Sucht die nächste sichtbare Spalte. Eingabe: column = Ausgangspunkt, -1 oder TABLE.count für die erste oder
; letzte, step = 1 oder -1
; Ausgabe: eax = Spalte oder -1, zerstört: rcx, rdx, r9
func acc_NextColumn, table:i, column:l, step:l
  mov    eax,edx
.next:
  add    eax,r8d
  cmp    eax,[rcx+TABLE.count]                   ; auch -1
  jae    .none
  imul   rdx,rax,sizeof.TBLCOLUMN
  add    rdx,[rcx+TABLE.columns]
  cmp    [rdx+TBLCOLUMN.width],0
  je     .next
  ret
.none:
  mov    eax,-1
  ret
endp

; Zählt die sichtbaren Spalten links von einer. Eingabe: column = Spalte, TABLE.count für alle
; Ausgabe: eax, zerstört: rcx, rdx, r8
func acc_CountColumns, table:i, column:l
  xor    eax,eax
  mov    r8,[rcx+TABLE.columns]
.next:
  dec    edx
  js     .done
  cmp    [r8+TBLCOLUMN.width],1
  sbb    eax,-1
  add    r8,sizeof.TBLCOLUMN
  jmp    .next
.done:
  ret
endp

; Gibt es diese Zeile, Zelle oder Überschrift noch? Eingabe: row ab 0
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func acc_Exists, item:i, row:l
  fastcall acc_IsTable,[item]
  test   eax,eax
  jnz    .table
  fastcall acc_Rows,[item]
  cmp    [row],eax
  setl   al
  movzx  eax,al
  ret
.table:
  fastcall acc_Split,[row]
  mov    rcx,[item]
  test   eax,eax
  js     .column
  cmp    eax,[rcx+LIST.count]
  jae    .none
.column:
  test   edx,edx
  js     .found
  dec    edx
  fastcall acc_NextColumn,rcx,edx,1              ; sie selbst, wenn sie zu sehen ist
  inc    eax                                     ; 0, wenn keine mehr kommt
  mov    [item],rax
  fastcall acc_Split,[row]
  inc    edx
  cmp    edx,dword [item]
  jne    .none
.found:
  mov    eax,1
  ret
.none:
  xor    eax,eax
  ret
endp

; Geht in einer Tabelle einen Schritt durch den Baum, siehe acc_Step. Eingabe: direction =
; NavigateDirection_..., bei der Tabelle selbst nur zu den Kindern
; Ausgabe: rax, edx = Element, rax = 0, wenn es keines gibt, zerstört: flüchtige Register
func acc_StepGrid uses rbx rsi rdi, table:i, row:l, direction:l
  mov    rbx,[table]
  fastcall acc_Split,[row]
  mov    esi,eax                                 ; esi = Zeile, edi = Spalte
  mov    edi,edx
  mov    ecx,[direction]
  cmp    ecx,NavigateDirection_Parent
  je     .parent
  cmp    ecx,NavigateDirection_FirstChild
  je     .first
  cmp    ecx,NavigateDirection_LastChild
  je     .last
  mov    r8d,1
  cmp    ecx,NavigateDirection_NextSibling
  je     .sibling
  mov    r8d,-1
  cmp    ecx,NavigateDirection_PreviousSibling
  jne    .none

.sibling:
  test   edi,edi
  js     .row
  fastcall acc_NextColumn,rbx,edi,r8d
.column:
  test   eax,eax
  js     .none
  fastcall acc_Join,esi,eax
  mov    edx,eax
  jmp    .found
.row:
  add    esi,r8d
  cmp    esi,-1                                  ; vor der ersten Zeile steht die Kopfzeile
  je     .head
  cmp    esi,[rbx+LIST.count]
  jae    .none                                   ; auch vor der Kopfzeile
  mov    edx,esi
  jmp    .found

.parent:
  mov    edx,esi
  test   edi,edi
  js     .table
  test   esi,esi
  jns    .found
.head:
  mov    edx,ACC_HEAD
  jmp    .found
.table:
  mov    edx,-1
  jmp    .found

.first:
  cmp    [row],0
  jl     .head
  test   edi,edi
  jns    .none
  fastcall acc_NextColumn,rbx,-1,1
  jmp    .column
.last:
  cmp    [row],0
  jl     .last_row
  test   edi,edi
  jns    .none
  fastcall acc_NextColumn,rbx,[rbx+TABLE.count],-1
  jmp    .column
.last_row:
  mov    edx,[rbx+LIST.count]
  dec    edx
  js     .head
.found:
  mov    rax,rbx
  ret
.none:
  xor    eax,eax
  mov    edx,-1
  ret
endp

; Sucht, was von einer Tabelle an einer Stelle liegt. Eingabe: x, y in Pixeln der View
; Ausgabe: edx = row, -1 = nur die Tabelle selbst, zerstört: flüchtige Register
func acc_AtGrid uses rbx rsi, table:i, x:l, y:l
  mov    rbx,[table]
  mov    esi,-1
  fastcall tbl_InHead,rbx,[y]
  test   eax,eax
  jnz    .column
  mov    rax,[rbx+LIST.bar]
  test   [rax+WIDGET.flags],WGT_VISIBLE
  jz     .no_bar
  mov    ecx,[x]
  cmp    ecx,[rax+WIDGET.rect.left]
  jge    .table
.no_bar:
  mov    rax,[rbx+TABLE.across]
  test   [rax+WIDGET.flags],WGT_VISIBLE
  jz     .row
  mov    ecx,[y]
  cmp    ecx,[rax+WIDGET.rect.top]
  jge    .table
.row:
  fastcall lst_Hit,rbx,[y]
  mov    esi,eax
  test   eax,eax
  js     .table
.column:
  fastcall tbl_ColumnAt,rbx,[x]                  ; -1 rechts daneben, dort liegt nur noch die Zeile
  fastcall acc_Join,esi,eax
  mov    edx,eax
  ret
.table:
  mov    edx,-1
  ret
endp

; Begrenzt ein Rechteck auf Zeile, Zelle, Kopfzeile oder Überschrift.
; Eingabe: rect = sichtbarer Teil der Tabelle in Pixeln der View, zerstört: flüchtige Register
func acc_RectGrid uses rbx rsi rdi r12, table:i, row:l, rect:i
  locals
    .box RECT
  endl
  mov    rbx,[table]
  fastcall acc_Split,[row]
  mov    esi,eax
  mov    edi,edx
  fastcall ctl_Px,rbx,LST_FRAME
  mov    r12d,eax
  fastcall ctl_Px,rbx,TBL_HEAD
  add    eax,[rbx+WIDGET.rect.top]
  mov    ecx,[rbx+WIDGET.rect.left]
  add    ecx,r12d
  mov    [.box.left],ecx
  mov    ecx,[rbx+WIDGET.rect.right]
  sub    ecx,r12d
  mov    [.box.right],ecx
  test   esi,esi
  jns    .row
  mov    [.box.bottom],eax                       ; die Kopfzeile reicht über die senkrechte Leiste
  mov    ecx,[rbx+WIDGET.rect.top]
  add    ecx,r12d
  mov    [.box.top],ecx
  jmp    .column
.row:
  mov    [.box.top],eax
  mov    ecx,[rbx+WIDGET.rect.bottom]
  sub    ecx,r12d
  mov    [.box.bottom],ecx
  mov    rax,[rbx+LIST.bar]
  test   [rax+WIDGET.flags],WGT_VISIBLE
  jz     .no_bar
  mov    ecx,[rax+WIDGET.rect.left]
  mov    [.box.right],ecx
.no_bar:
  mov    rax,[rbx+TABLE.across]
  test   [rax+WIDGET.flags],WGT_VISIBLE
  jz     .no_across
  mov    ecx,[rax+WIDGET.rect.top]
  mov    [.box.bottom],ecx
.no_across:
  fastcall wgt_Limit,[rect],addr .box
  fastcall lst_Edge,rbx,esi
  mov    [.box.top],eax
  lea    edx,[rsi+1]
  fastcall lst_Edge,rbx,edx
  mov    [.box.bottom],eax
.column:
  fastcall wgt_Limit,[rect],addr .box
  test   edi,edi
  js     .done
  fastcall tbl_Side,rbx,edi
  mov    [.box.left],eax
  lea    edx,[rdi+1]
  fastcall tbl_Side,rbx,edx
  mov    [.box.right],eax
  fastcall wgt_Limit,[rect],addr .box
.done:
  ret
endp

; Name eines Teils der Tabelle, siehe acc_Name. Ausgabe: rax = Text oder 0, zerstört: flüchtige Register
func acc_NameGrid uses rbx, table:i, row:l
  mov    rbx,[table]
  fastcall acc_Split,[row]
  test   eax,eax
  js     .head
  mov    r8,[rbx+LIST.rows]
  mov    rax,[r8+rax*8]
  test   edx,edx
  js     .row
  fastcall tbl_Cell,rax,edx
  ret
.row:
  fastcall acc_RowName,rbx,rax
  ret
.head:
  xor    eax,eax
  test   edx,edx
  js     .done
  imul   rax,rdx,sizeof.TBLCOLUMN
  add    rax,[rbx+TABLE.columns]
  mov    rax,[rax+TBLCOLUMN.title]
.done:
  ret
endp

; Setzt den Namen einer Zeile zusammen, denn mit den Pfeiltasten hört der Benutzer nur ihn: zuerst die erste
; Zelle, dann jede weitere mit ihrer Überschrift, zum Beispiel "Meier; Ort: Köln; Alter: 42". Leere fehlen.
; Eingabe: text = Text der Zeile, Ausgabe: rax = Text, gültig bis zum nächsten Aufruf, bei Speichermangel
; nur die erste Zelle, zerstört: flüchtige Register
func acc_RowName uses rbx rsi rdi r12 r13, table:i, text:i
  mov    rbx,[table]
  xor    r12d,r12d                               ; r12 = bisherige Zeichen, rdi = Ziel oder 0 beim Zählen
  xor    edi,edi
.pass:
  mov    r13d,-1                                 ; r13d = Spalte
.next:
  fastcall acc_NextColumn,rbx,r13d,1
  mov    r13d,eax
  test   eax,eax
  js     .passed
  fastcall tbl_Cell,[text],eax
  mov    rsi,rax
  cmp    word [rax],0
  je     .next
  test   r12d,r12d
  jz     .cell
  fastcall acc_Append,rdi,r12,addr acc_row_comma
  mov    r12,rax
  imul   rdx,r13,sizeof.TBLCOLUMN
  add    rdx,[rbx+TABLE.columns]
  mov    r8,[rdx+TBLCOLUMN.title]
  cmp    word [r8],0
  je     .cell
  fastcall acc_Append,rdi,r12,r8
  mov    r12,rax
  fastcall acc_Append,rdi,r12,addr acc_row_colon
  mov    r12,rax
.cell:
  fastcall acc_Append,rdi,r12,rsi
  mov    r12,rax
  jmp    .next
.passed:
  mov    rax,rdi
  test   rdi,rdi
  jnz    .done
  lea    rcx,[r12*2+2]
  fastcall mem_Alloc,rcx
  mov    rdi,rax
  test   rax,rax
  jz     .failed
  fastcall mem_Free,[rbx+TABLE.spoken]
  mov    [rbx+TABLE.spoken],rdi
  xor    r12d,r12d
  jmp    .pass
.failed:
  mov    rax,[text]
.done:
  ret
endp

; Hängt einen Text an. Eingabe: target = Anfang des Ziels oder 0, dann wird nur gezählt, length = Zeichen darin
; Ausgabe: rax = Zeichen danach, zerstört: rcx, rdx, r8, r9
func acc_Append, target:i, length:i, text:s
  mov    rax,rdx
.next:
  movzx  r9d,word [r8]
  test   r9d,r9d
  jz     .done
  test   rcx,rcx
  jz     .counted
  mov    [rcx+rax*2],r9w
.counted:
  inc    rax
  add    r8,2
  jmp    .next
.done:
  ret
endp

; Rolle eines Teils der Tabelle, zerstört: rcx, rdx
func acc_RoleGrid, row:l
  fastcall acc_Split,[row]
  test   eax,eax
  js     .head
  mov    eax,UIA_DataItemControlTypeId
  mov    ecx,UIA_TextControlTypeId
  jmp    .choose
.head:
  mov    eax,UIA_HeaderControlTypeId
  mov    ecx,UIA_HeaderItemControlTypeId
.choose:
  test   edx,edx
  cmovns eax,ecx
  ret
endp

; Muster eines Teils der Tabelle, siehe acc_Patterns, zerstört: rcx, rdx
func acc_PatternsGrid, table:i, row:l
  fastcall acc_Split,[row]
  test   edx,edx
  js     .whole
  test   eax,eax
  mov    eax,ACC_GRIDITEM+ACC_TABLEITEM+ACC_SCROLLITEM
  jns    .done
  mov    rcx,[table]
  imul   rdx,rdx,sizeof.TBLCOLUMN
  add    rdx,[rcx+TABLE.columns]
  mov    eax,ACC_SCROLLITEM
  test   [rdx+TBLCOLUMN.flags],AUI_COLUMN_UNSORTED
  jnz    .done
  mov    eax,ACC_SCROLLITEM+ACC_INVOKE
  ret
.whole:
  test   eax,eax
  mov    eax,0
  js     .done
  mov    eax,ACC_SELECTITEM+ACC_INVOKE+ACC_SCROLLITEM
.done:
  ret
endp

; Eigenschaft ItemStatus: wie die Tabelle nach dieser Überschrift sortiert ist
func acc_IsStatus uses rbx, item:i, row:l
  cmp    [row],ACC_HEAD
  jle    .none                                   ; auch -1
  mov    rbx,[item]
  fastcall acc_Split,[row]
  cmp    edx,[rbx+TABLE.sorted]
  jne    .none
  imul   eax,[rbx+TABLE.descending],16
  lea    rbx,[acc_sort_names]
  add    rbx,rax
  invoke GetThreadUILanguage
  and    eax,3FFh                                ; ohne das Land
  mov    rdx,[rbx]
  cmp    eax,LANG_GERMAN
  mov    rax,[rbx+8]
  cmove  rax,rdx
  jmp    .done
.none:
  xor    eax,eax
.done:
  mov    edx,-1
  ret
endp

; --- Tabelle: Größe, Zellen und Überschriften ---

func acc_GetCell uses rbx, request:i, table:i
  mov    rbx,rcx
  mov    eax,dword [rbx+ACCCALL.a]
  cmp    eax,[rdx+LIST.count]
  jae    .invalid
  mov    eax,-1
  mov    [request],-1
.next:                                           ; die wievielte sichtbare Spalte
  mov    r9d,eax
  fastcall acc_NextColumn,[table],r9d,1
  test   eax,eax
  js     .invalid
  inc    dword [request]
  mov    edx,dword [rbx+ACCCALL.b]
  cmp    dword [request],edx
  jne    .next
  mov    edx,eax
  fastcall acc_Join,dword [rbx+ACCCALL.a],edx
  mov    r10d,eax
  fastcall acc_PutElement,[rbx+ACCCALL.c],[table],r10d
  ret
.invalid:
  mov    eax,E_INVALIDARG
  ret
endp

func acc_GetRowCount, request:i, table:i
  mov    rcx,[rcx+ACCCALL.a]
  mov    eax,[rdx+LIST.count]
  mov    [rcx],eax
  xor    eax,eax
  ret
endp

func acc_GetColumnCount, request:i, table:i
  mov    rax,[table]
  fastcall acc_CountColumns,rax,[rax+TABLE.count]
  mov    rcx,[request]
  mov    rcx,[rcx+ACCCALL.a]
  mov    [rcx],eax
  xor    eax,eax
  ret
endp

func acc_GetColumnHeaders uses rbx rsi rdi, request:i, table:i
  locals
    .index dd ?
  endl
  mov    rax,[table]
  fastcall acc_CountColumns,rax,[rax+TABLE.count]
  fastcall [acc_SafeArrayCreateVector],VT_UNKNOWN,0,eax
  mov    rbx,rax
  test   rax,rax
  jz     .put
  mov    [.index],0
  mov    esi,-1
.next:
  fastcall acc_NextColumn,[table],esi,1
  mov    esi,eax
  test   eax,eax
  js     .put
  lea    r9d,[rax+ACC_HEAD+1]
  fastcall acc_AddElement,rbx,addr .index,[table],r9d
  test   eax,eax
  jnz    .next
  fastcall [acc_SafeArrayDestroy],rbx            ; gibt auch die Elemente darin frei
  xor    ebx,ebx
.put:
  mov    rax,[request]
  fastcall acc_Put,[rax+ACCCALL.a],rbx
  ret
endp

; Überschriften von Zeilen hat eine Tabelle nicht
func acc_GetNoHeaders, request:i, table:i
  fastcall acc_PutArray,[rcx+ACCCALL.a],0,0
  ret
endp

; --- Zelle ---

func acc_GetRow, request:i, table:i
  mov    rax,[rcx+ACCCALL.object]
  fastcall acc_Split,[rax+ACCOBJECT.row]
  mov    rcx,[request]
  mov    rcx,[rcx+ACCCALL.a]
  mov    [rcx],eax
  xor    eax,eax
  ret
endp

func acc_GetColumn, request:i, table:i
  mov    rax,[rcx+ACCCALL.object]
  fastcall acc_Split,[rax+ACCOBJECT.row]
  fastcall acc_CountColumns,[table],edx
  mov    rcx,[request]
  mov    rcx,[rcx+ACCCALL.a]
  mov    [rcx],eax
  xor    eax,eax
  ret
endp

func acc_GetSpan, request:i, table:i
  mov    rcx,[rcx+ACCCALL.a]
  mov    dword [rcx],1
  xor    eax,eax
  ret
endp

func acc_GetGrid, request:i, table:i
  fastcall acc_PutElement,[rcx+ACCCALL.a],[table],-1
  ret
endp

func acc_GetColumnHeader uses rbx, request:i, table:i
  mov    rbx,rcx
  mov    rax,[rbx+ACCCALL.object]
  fastcall acc_Split,[rax+ACCOBJECT.row]
  fastcall acc_Join,-1,edx
  mov    r10d,eax
  fastcall acc_Element,[table],r10d
  fastcall acc_PutArray,[rbx+ACCCALL.a],1,rax
  ret
endp

acc_interface acc_vt_grid,IGridProvider.end,0,\
  acc_GetCell,3,8,0,\
  acc_GetRowCount,1,4,0,\
  acc_GetColumnCount,1,4,0

acc_interface acc_vt_grid_item,IGridItemProvider.end,0,\
  acc_GetRow,1,4,0,\
  acc_GetColumn,1,4,0,\
  acc_GetSpan,1,4,0,\
  acc_GetSpan,1,4,0,\
  acc_GetGrid,1,8,0

acc_interface acc_vt_table,ITableProvider.end,0,\
  acc_GetNoHeaders,1,8,0,\
  acc_GetColumnHeaders,1,8,0,\
  acc_Nothing,1,4,0
assert RowOrColumnMajor_RowMajor = 0

acc_interface acc_vt_table_item,ITableItemProvider.end,0,\
  acc_GetNoHeaders,1,8,0,\
  acc_GetColumnHeader,1,8,0

postpone
{
section '.data' data readable writeable align 16

acc_kind_grid       dq IID_IGridProvider,acc_vt_grid,0
acc_kind_grid_item  dq IID_IGridItemProvider,acc_vt_grid_item,0
acc_kind_table      dq IID_ITableProvider,acc_vt_table,0
acc_kind_table_item dq IID_ITableItemProvider,acc_vt_table_item,0
acc_sort_names      dq acc_up_german,acc_up_english,acc_down_german,acc_down_english
acc_up_german       du 'aufsteigend sortiert',0
acc_up_english      du 'sorted ascending',0
acc_down_german     du 'absteigend sortiert',0
acc_down_english    du 'sorted descending',0
acc_row_comma       du '; ',0
acc_row_colon       du ': ',0
}
