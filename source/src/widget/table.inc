; widget/table.inc - Tabelle: eine Liste mit Spalten und Kopfzeile
;
; Sie ist eine LIST. Zeilen, Auswahl, Tastatur und senkrechtes Scrollen kommen aus list.inc, hier stehen
; Spalten, Kopfzeile, waagerechtes Scrollen und Sortieren.
;
; Eine Zeile bleibt ein einziger Block: Hinter LSTROW liegen die Texte ihrer Spalten hintereinander, jeder
; mit einer Null am Ende. LIST.rows zeigt auf den ersten, wer nur ihn braucht, merkt von den übrigen nichts.
; LSTROW.cells sagt, wie viele es sind. Weiter rechts ist eine Zelle leer.
;
; Alle Breiten sind logisch. Gesetzt und gezeichnet werden nur sichtbare Zellen, LIST.keys sagt auch hier, zu
; welcher Zeile ein Platz im Zwischenspeicher gehört.

extrn '__imp_CompareStringEx' as CompareStringEx:qword

; Ausrichtung und Sortierung einer Spalte, der Build macht daraus zum Beispiel AUI::#Column_Right
AUI_COLUMN_LEFT     = 0                          ; linksbündig
AUI_COLUMN_RIGHT    = 1                          ; rechtsbündig
AUI_COLUMN_CENTER   = 2                          ; zentriert
AUI_COLUMN_NUMBER   = 4                          ; nach Zahlen sortieren, sonst nach Text
AUI_COLUMN_UNSORTED = 16                         ; ein Klick auf die Überschrift sortiert nicht

TBL_HEAD    = 30                                 ; Höhe der Kopfzeile
TBL_INSET   = LST_INSET-LST_FRAME                ; Abstand der Texte zu den Rändern der Spalte
TBL_COLUMNS = 255                                ; so viele Spalten kann es geben
TBL_NARROW  = 24                                 ; schmaler zieht der Benutzer keine
TBL_WIDEST  = 10000
TBL_REACH   = 4                                  ; so nah am Rand greift die Maus ihn
TBL_STEP    = 40                                 ; so weit scrollt eine Pfeiltaste
TBL_LF      = 10                                 ; trennt die Spalten im Text von ListAdd()

; TABLE.grip
TBL_PRESS = 1                                    ; eine Überschrift ist gedrückt
TBL_DRAG  = 2                                    ; der Rand einer Spalte hängt an der Maus

; tbl_Order
TBL_DOWNWARD = 1
TBL_NUMERIC  = 2

struct TBLCOLUMN
  title  dq ?                                    ; Block mit dem Text
  layout dq ?                                    ; TXTLAYOUT der Überschrift oder 0
  width  dd ?                                    ; 0 = versteckt
  flags  dd ?                                    ; AUI_COLUMN_...
ends

struct TABLE
  list       LIST
  across     dq ?                                ; waagerechte BAR
  columns    dq ?                                ; Feld von TBLCOLUMN
  cells      dq ?                                ; TXTLAYOUT oder 0, [Spalte*LST_CACHE + Platz]
  spoken     dq ?                                ; Text für Screenreader, siehe acc_RowName
  count      dd ?                                ; Spalten
  width      dd ?                                ; alle zusammen
  left       dd ?                                ; so weit waagerecht gescrollt
  side       dd ?                                ; Rest des Mausrads
  sorted     dd ?                                ; Spalte mit dem Pfeil oder -1
  descending dd ?
  over       dd ?                                ; Überschrift unter der Maus oder -1
  edge       dd ?                                ; Spalte, an deren rechtem Rand die Maus steht oder zieht, sonst -1
  grip       dd ?                                ; TBL_... oder 0
  pressed    dd ?                                ; gedrückte Überschrift
  drag_x     dd ?                                ; dort begann das Ziehen
  drag_width dd ?                                ; und so breit war die Spalte
ends

; Zeile und Schlüssel beim Sortieren: Zeiger auf die Zelle oder eine Zahl
struct TBLPAIR
  key dq ?
  row dq ?
ends
assert sizeof.TBLPAIR = 16

; --- Öffentlich ---

; Tabelle mit Kopfzeile, zuerst ohne Spalten. Ihre Zeilen sind Einträge wie in einer Liste: ListAdd() hängt
; eine an, Chr(10) trennt die Spalten, und alle Funktionen für Listen gelten auch hier. ListGetText() und
; ControlGetText() liefern den Text der ersten Spalte. Ein Klick auf eine Überschrift sortiert danach und
; meldet AUI::#Event_Sort, am Rand einer Überschrift zieht der Benutzer die Spalte breiter oder schmaler. Ist
; nicht für alle Spalten Platz, scrollt die Tabelle waagerecht.
; Ausgabe: Handle, bei Fehler 0
api TableCreate:i uses rbx rsi, view:i, x:l, y:l, width:l, height:l
  fastcall ctl_Create,addr tbl_class,[view],[x],[y],[width],[height],0,0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall wgt_Get,rsi
  mov    rbx,rax
  mov    [rbx+TABLE.sorted],-1
  mov    [rbx+TABLE.over],-1
  mov    [rbx+TABLE.edge],-1
  fastcall lst_Start,rbx
  test   eax,eax
  jz     .no_bar
  fastcall bar_Create,rbx,1
  mov    [rbx+TABLE.across],rax
  test   rax,rax
  jz     .no_bar
  fastcall lst_Update,rbx
  mov    rax,rsi
  ret
.no_bar:
  fastcall obj_Free,rsi
  xor    eax,eax
.failed:
  ret
endp

; Hängt rechts eine Spalte an. Das geht auch, wenn es schon Zeilen gibt. Höchstens 255 passen hinein, danach ist der
; Fehlercode AUI::#ErrorCode_OutOfMemory.
; Eingabe: width = Breite in Pixeln bei 100 %, 0 bis 10000, 0 versteckt sie; flags = AUI::#Column_..., mit |
; verbunden
; Ausgabe: Zahl der Spalten danach, bei Fehler 0
api TableAddColumn:l uses rbx rsi rdi r12 r13, table:i, title:s, width:l, flags:l
  fastcall ctl_Get,[table],CTL_TABLE
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    esi,[rbx+TABLE.count]
  cmp    esi,TBL_COLUMNS
  jae    .full
  fastcall lst_Copy,[title]
  mov    r12,rax
  test   rax,rax
  jz     .failed
  lea    ecx,[rsi+1]
  imul   rcx,rcx,sizeof.TBLCOLUMN
  fastcall mem_Alloc,rcx
  mov    r13,rax
  test   rax,rax
  jz     .no_columns
  lea    ecx,[rsi+1]
  imul   rcx,rcx,LST_CACHE*8
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .no_cells
  mov    [table],rax
  mov    rdi,rax
  imul   ecx,esi,LST_CACHE
  mov    rdx,rsi
  mov    rsi,[rbx+TABLE.cells]
  rep    movsq
  mov    rdi,r13
  imul   ecx,edx,sizeof.TBLCOLUMN/8
  mov    rsi,[rbx+TABLE.columns]
  rep    movsq
  mov    [rdi+TBLCOLUMN.title],r12               ; rdi steht jetzt auf der neuen
  mov    eax,[flags]
  mov    [rdi+TBLCOLUMN.flags],eax
  fastcall mem_Free,[rbx+TABLE.cells]
  mov    rax,[table]
  mov    [rbx+TABLE.cells],rax
  fastcall mem_Free,[rbx+TABLE.columns]
  mov    [rbx+TABLE.columns],r13
  mov    edx,[rbx+TABLE.count]
  inc    [rbx+TABLE.count]
  fastcall tbl_Resize,rbx,edx,[width]
  mov    eax,[rbx+TABLE.count]
  ret
.no_cells:
  fastcall mem_Free,r13
.no_columns:
  fastcall mem_Free,r12
  xor    eax,eax
  ret
.full:
  fastcall core_Fail,AUI_ERROR_OUT_OF_MEMORY
.failed:
  ret
endp
assert sizeof.TBLCOLUMN mod 8 = 0

; Ausgabe: Zahl der Spalten, auch versteckter, bei Fehler 0
api TableColumnCount:l, table:i
  fastcall ctl_Get,[table],CTL_TABLE
  test   rax,rax
  jz     .failed
  mov    eax,[rax+TABLE.count]
.failed:
  ret
endp

; Ändert die Überschrift einer Spalte.
; Ausgabe: 1, bei Fehler 0
api TableSetColumnTitle:l uses rbx rsi, table:i, column:l, title:s
  fastcall tbl_Column,[table],[column]
  test   rax,rax
  jz     .failed
  mov    rbx,rax
  mov    rsi,rdx
  fastcall lst_Copy,[title]
  test   rax,rax
  jz     .failed
  mov    rcx,[rbx+TBLCOLUMN.title]
  mov    [rbx+TBLCOLUMN.title],rax
  fastcall mem_Free,rcx
  fastcall tbl_ForgetTitle,rsi,[column]
  fastcall wgt_Invalidate,rsi
  fastcall acc_Note,rsi,ACC_NEW_CHILDREN
  mov    eax,1
.failed:
  ret
endp

; Ändert die Breite einer Spalte. Ein Ereignis gibt es dafür nicht, auch nicht, wenn der Benutzer zieht.
; Eingabe: width = Breite in Pixeln bei 100 %, begrenzt auf 0 bis 10000, 0 versteckt sie
; Ausgabe: 1, bei Fehler 0
api TableSetColumnWidth:l uses rbx, table:i, column:l, width:l
  fastcall tbl_Column,[table],[column]
  test   rax,rax
  jz     .failed
  mov    rbx,rdx
  fastcall tbl_Resize,rbx,[column],[width]
  fastcall win_Rehover,[rbx+WIDGET.view]
  mov    eax,1
.failed:
  ret
endp

; Ausgabe: Breite einer Spalte in Pixeln bei 100 %, auch vom Benutzer gezogen, 0 = versteckt oder Fehler
api TableGetColumnWidth:l, table:i, column:l
  fastcall tbl_Column,[table],[column]
  test   rax,rax
  jz     .failed
  mov    eax,[rax+TBLCOLUMN.width]
.failed:
  ret
endp

; Ändert den Text einer Zelle, Chr(10) darin wird zu einem Leerzeichen. Die Reihenfolge der Zeilen bleibt, auch
; in einer sortierten Tabelle. Scheitert es, bleibt der alte Text.
; Ausgabe: 1, bei Fehler 0
api TableSetText:l uses rbx, table:i, row:l, column:l, text:s
  fastcall tbl_Row,[table],[row],[column]
  test   rax,rax
  jz     .failed
  mov    rbx,rdx
  fastcall tbl_NewRow,rax,[column],[text]
  test   rax,rax
  jz     .failed
  fastcall lst_Replace,rbx,[row],rax
  mov    eax,1
.failed:
  ret
endp

; Nur für das Modul AUI, das daraus TableGetText() macht: Zeiger gehen nicht nach außen.
; Ausgabe: Text, gültig bis zur nächsten Änderung, bei Fehler 0
api TableTextPointer:i, table:i, row:l, column:l
  fastcall tbl_Row,[table],[row],[column]
  test   rax,rax
  jz     .failed
  fastcall tbl_Cell,rax,[column]
.failed:
  ret
endp

; Sortiert die Zeilen nach einer Spalte, wie ein Klick auf ihre Überschrift, aber ohne Ereignis. Zeilen mit
; gleichem Inhalt behalten ihre Reihenfolge. Text wird so verglichen, wie es der Benutzer aus Windows kennt:
; ohne Groß- und Kleinschreibung, und „Bild 9“ steht vor „Bild 10“. Mit AUI::#Column_Number zählt die erste Zahl
; im Text, mit Komma oder Punkt; Zeilen ohne Zahl stehen vor allen anderen. Ein Strich direkt hinter einem Buchstaben
; ist kein Minus. Ob „1.234“ mehr als tausend oder etwas mehr als eins ist, richtet sich nach den Einstellungen von
; Windows. Die Auswahl bleibt bei ihren Zeilen, deren Nummern ändern sich. Spätere Änderungen sortiert die Tabelle nicht
; ein.
; Eingabe: column = Spalte ab 0, -1 = nicht sortieren, nur den Pfeil entfernen; descending = 1 absteigend,
; 0 aufsteigend
; Ausgabe: 1, bei Fehler 0, dann bleibt die Reihenfolge
api TableSort:l uses rbx, table:i, column:l, descending:l
  cmp    [column],-1
  je     .unsorted
  fastcall tbl_Column,[table],[column]
  test   rax,rax
  jz     .failed
  xor    r8d,r8d
  cmp    [descending],0
  setne  r8b
  fastcall tbl_Sort,rdx,[column],r8d
  ret
.unsorted:
  fastcall ctl_Get,[table],CTL_TABLE
  test   rax,rax
  jz     .failed
  fastcall tbl_SetSorted,rax,-1,0
  mov    eax,1
.failed:
  ret
endp

; Ausgabe: Spalte, nach der zuletzt sortiert wurde, -1 = keine oder Fehler
api TableSortedBy:l, table:i
  fastcall ctl_Get,[table],CTL_TABLE
  test   rax,rax
  jz     .failed
  mov    eax,[rax+TABLE.sorted]
  ret
.failed:
  mov    eax,-1
  ret
endp

; Ausgabe: 1, wenn die Tabelle absteigend sortiert ist, sonst 0, auch bei Fehler
api TableIsDescending:l, table:i
  fastcall ctl_Get,[table],CTL_TABLE
  test   rax,rax
  jz     .failed
  mov    eax,[rax+TABLE.descending]
.failed:
  ret
endp

; --- Zeilen und Spalten ---

; Prüft Handle und Spalte.
; Ausgabe: rax = TBLCOLUMN, bei Fehler 0 mit Fehlercode, rdx = TABLE, zerstört: flüchtige Register
func tbl_Column, table:i, column:l
  fastcall ctl_Get,[table],CTL_TABLE
  mov    rdx,rax
  test   rax,rax
  jz     .failed
  mov    ecx,[column]
  cmp    ecx,[rdx+TABLE.count]
  jae    .index
  imul   rax,rcx,sizeof.TBLCOLUMN
  add    rax,[rdx+TABLE.columns]
  ret
.index:
  fastcall core_Fail,AUI_ERROR_INVALID_INDEX
.failed:
  ret
endp

; Prüft Handle, Zeile und Spalte.
; Ausgabe: rax = Text der Zeile, bei Fehler 0 mit Fehlercode, rdx = TABLE, zerstört: flüchtige Register
func tbl_Row, table:i, row:l, column:l
  fastcall tbl_Column,[table],[column]
  test   rax,rax
  jz     .failed
  mov    ecx,[row]
  cmp    ecx,[rdx+LIST.count]
  jae    .index
  mov    rax,[rdx+LIST.rows]
  mov    rax,[rax+rcx*8]
  ret
.index:
  fastcall core_Fail,AUI_ERROR_INVALID_INDEX
.failed:
  ret
endp

; Teilt den Text einer neuen Zeile in Spalten. Eingabe: text = in einem Block von lst_NewRow
; Ausgabe: rax = text, zerstört: rcx, rdx
func tbl_Split, text:i
  mov    rax,rcx
  mov    [rax-sizeof.LSTROW+LSTROW.cells],1
  jmp    .check
.next:
  add    rcx,2
.check:
  movzx  edx,word [rcx]
  cmp    edx,TBL_LF
  ja     .next
  je     .split
  test   edx,edx
  jnz    .next
  ret
.split:
  mov    word [rcx],0
  inc    [rax-sizeof.LSTROW+LSTROW.cells]
  jmp    .next
endp

; Sucht die Zelle einer Zeile. Eingabe: text = Text der Zeile
; Ausgabe: rax = Text, leer, wenn die Zeile dort nichts hat, zerstört: rcx, rdx
func tbl_Cell, text:i, column:l
  lea    rax,[txt_empty]
  cmp    edx,[rcx-sizeof.LSTROW+LSTROW.cells]
  jae    .done
  mov    rax,rcx
.column:
  test   edx,edx
  jz     .done
.char:
  add    rax,2
  cmp    word [rax-2],0
  jne    .char
  dec    edx
  jmp    .column
.done:
  ret
endp

; Legt eine Kopie einer Zeile an, in der eine Zelle anders ist. LSTROW füllt der Aufrufer.
; Eingabe: old = Text der Zeile, text = neue Zelle, 0 zählt als leer
; Ausgabe: rax = Zeiger auf den Text, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func tbl_NewRow uses rbx rsi rdi r12 r13, old:i, column:l, text:s
  mov    rbx,[old]
  lea    rax,[txt_empty]
  cmp    [text],0
  jne    .text
  mov    [text],rax
.text:
  mov    r12d,[rbx-sizeof.LSTROW+LSTROW.cells]   ; r12d = Zellen danach
  mov    eax,[column]
  inc    eax
  cmp    r12d,eax
  cmovl  r12d,eax
  mov    rsi,rbx                                 ; Zeichen der alten Zeile, samt Nullen
  mov    ecx,[rbx-sizeof.LSTROW+LSTROW.cells]
.length:
  add    rsi,2
  cmp    word [rsi-2],0
  jne    .length
  dec    ecx
  jnz    .length
  sub    rsi,rbx
  invoke lstrlenW,[text]
  lea    rcx,[rsi+rax*2+sizeof.LSTROW+2]         ; reicht immer, die alte Zelle fällt ja weg
  mov    eax,r12d
  sub    eax,[rbx-sizeof.LSTROW+LSTROW.cells]
  lea    rcx,[rcx+rax*2]
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  add    rax,sizeof.LSTROW
  mov    [rax-sizeof.LSTROW+LSTROW.cells],r12d
  mov    [old],rax
  mov    rdi,rax
  xor    r13d,r13d                               ; r13d = Spalte
.cell:
  fastcall tbl_Cell,rbx,r13d
  mov    rsi,rax
  mov    ecx,TBL_LF
  cmp    r13d,[column]
  jne    .copy
  mov    rsi,[text]
.copy:
  lodsw
  cmp    ax,cx
  jne    .char
  mov    eax,' '
.char:
  stosw
  test   ax,ax
  jnz    .copy
  inc    r13d
  cmp    r13d,r12d
  jb     .cell
  mov    rax,[old]
.failed:
  ret
endp

; Ändert die Breite einer Spalte und alles, was davon abhängt. Eingabe: width wird begrenzt
; Zerstört: flüchtige Register
func tbl_Resize uses rbx rsi, table:i, column:l, width:l
  mov    rbx,[table]
  xor    eax,eax
  mov    ecx,[width]
  test   ecx,ecx
  cmovs  ecx,eax
  mov    eax,TBL_WIDEST
  cmp    ecx,eax
  cmovg  ecx,eax
  imul   rsi,rdx,sizeof.TBLCOLUMN
  add    rsi,[rbx+TABLE.columns]
  mov    eax,ecx
  sub    eax,[rsi+TBLCOLUMN.width]
  jz     .done
  mov    edx,[rsi+TBLCOLUMN.width]
  mov    [rsi+TBLCOLUMN.width],ecx
  add    [rbx+TABLE.width],eax
  test   edx,edx
  jz     .appears
  test   ecx,ecx
  jnz    .title
.appears:                                        ; oder verschwindet
  fastcall acc_Note,rbx,ACC_NEW_CHILDREN
.title:
  fastcall tbl_ForgetTitle,rbx,[column]
  imul   esi,[column],LST_CACHE*8
  add    rsi,[rbx+TABLE.cells]
  mov    [width],LST_CACHE
.cell:
  mov    rcx,[rsi]
  mov    qword [rsi],0
  fastcall txt_LayoutFree,rcx
  add    rsi,8
  dec    [width]
  jnz    .cell
  fastcall lst_Update,rbx
  fastcall wgt_Invalidate,rbx
.done:
  ret
endp

; Vergisst das Layout einer Überschrift. Zerstört: flüchtige Register
func tbl_ForgetTitle, table:i, column:l
  imul   rdx,rdx,sizeof.TBLCOLUMN
  add    rdx,[rcx+TABLE.columns]
  mov    rcx,[rdx+TBLCOLUMN.layout]
  mov    [rdx+TBLCOLUMN.layout],0
  fastcall txt_LayoutFree,rcx
  ret
endp

; Vergisst alle Überschriften. Zerstört: flüchtige Register
func tbl_ForgetTitles uses rbx rsi, table:i
  mov    rbx,[table]
  mov    esi,[rbx+TABLE.count]
.next:
  dec    esi
  js     .done
  fastcall tbl_ForgetTitle,rbx,esi
  jmp    .next
.done:
  ret
endp

; Vergisst die Zellen auf einem Platz im Zwischenspeicher, von lst_Forget aufgerufen.
; Zerstört: flüchtige Register
func tbl_Forget uses rbx rsi, table:i, slot:l
  mov    rcx,[table]
  mov    esi,[rcx+TABLE.count]
  mov    eax,[slot]
  mov    rbx,[rcx+TABLE.cells]
  lea    rbx,[rbx+rax*8]
.next:
  dec    esi
  js     .done
  mov    rcx,[rbx]
  test   rcx,rcx
  jz     .step
  mov    qword [rbx],0
  fastcall txt_LayoutFree,rcx
.step:
  add    rbx,LST_CACHE*8
  jmp    .next
.done:
  ret
endp

; Gibt alles frei, was nicht schon lst_Free freigegeben hat, von ctl_Free aufgerufen.
; Zerstört: flüchtige Register
func tbl_Free uses rbx rsi, table:i
  mov    rbx,[table]
  mov    rcx,[rbx+TABLE.across]
  mov    [rbx+TABLE.across],0
  fastcall bar_Free,rcx
  fastcall tbl_ForgetTitles,rbx
.next:
  mov    esi,[rbx+TABLE.count]
  dec    esi
  js     .freed
  mov    [rbx+TABLE.count],esi
  imul   rcx,rsi,sizeof.TBLCOLUMN
  add    rcx,[rbx+TABLE.columns]
  fastcall mem_Free,[rcx+TBLCOLUMN.title]
  jmp    .next
.freed:
  fastcall mem_Free,[rbx+TABLE.columns]
  fastcall mem_Free,[rbx+TABLE.cells]
  fastcall mem_Free,[rbx+TABLE.spoken]
  ret
endp

; --- Lage und Scrollen ---

; Sichtbare Breite der Spalten. Ausgabe: eax = logisch, mindestens 0, zerstört: rcx, rdx
func tbl_Wide, table:i
  fastcall bar_Shown,[rcx+LIST.bar]
  imul   eax,eax,LST_FRAME-BAR_WIDTH
  mov    rcx,[table]
  xor    edx,edx
  add    eax,[rcx+WIDGET.width]
  sub    eax,2*LST_FRAME
  cmovs  eax,edx
  ret
endp

; Größte Stelle. Ausgabe: eax, zerstört: rcx, rdx
func tbl_Most, table:i
  fastcall tbl_Wide,rcx
  mov    rcx,[table]
  xor    edx,edx
  sub    eax,[rcx+TABLE.width]
  neg    eax
  cmovs  eax,edx
  ret
endp

; Bestimmt, welche Leisten nötig sind, und stellt die waagerechte ein. Jede nimmt der anderen Platz weg: Zwei
; Durchgänge genügen, denn eine einmal nötige Leiste bleibt es. Die Werte der senkrechten setzt danach
; lst_Update, von dort kommt der Aufruf.
; Zerstört: flüchtige Register
func tbl_Update uses rbx rsi rdi r12 r13, table:i
  mov    rbx,[table]
  cmp    [rbx+TABLE.across],0
  je     .done                                   ; wird gerade angelegt oder freigegeben
  xor    r12d,r12d                               ; r12d, r13d = 1 mit senkrechter und waagerechter Leiste
  xor    r13d,r13d
  mov    dword [table],2
.again:
  xor    edx,edx
  imul   eax,r13d,LST_FRAME-BAR_WIDTH
  add    eax,[rbx+WIDGET.height]
  sub    eax,TBL_HEAD+2*LST_FRAME
  cmovs  eax,edx
  imul   ecx,[rbx+LIST.count],LST_ROW
  cmp    ecx,eax
  setg   al
  movzx  r12d,al
  imul   edi,r12d,LST_FRAME-BAR_WIDTH            ; edi = sichtbare Breite
  add    edi,[rbx+WIDGET.width]
  sub    edi,2*LST_FRAME
  cmovs  edi,edx
  cmp    [rbx+TABLE.width],edi
  setg   al
  movzx  r13d,al
  dec    dword [table]
  jnz    .again
  mov    eax,[rbx+TABLE.width]
  sub    eax,edi
  cmovs  eax,edx
  cmp    [rbx+TABLE.left],eax
  jle    .bars
  mov    [rbx+TABLE.left],eax
  fastcall wgt_Invalidate,rbx
.bars:
  imul   esi,r13d,BAR_WIDTH
  fastcall bar_Place,[rbx+LIST.bar],TBL_HEAD,esi
  imul   esi,r12d,BAR_WIDTH
  fastcall bar_Place,[rbx+TABLE.across],0,esi
  fastcall bar_Shown,[rbx+TABLE.across]
  mov    esi,eax
  fastcall bar_Set,[rbx+TABLE.across],[rbx+TABLE.width],edi,[rbx+TABLE.left]
  cmp    esi,r13d
  je     .done
  fastcall wgt_Invalidate,rbx
.done:
  ret
endp

; Scrollt waagerecht an eine Stelle. Eingabe: value mit 64 Bit, damit beim Rechnen nichts überläuft
; Ausgabe: eax = 1, wenn sich etwas bewegt hat, zerstört: flüchtige Register
func tbl_ScrollTo uses rbx, table:i, value:i
  mov    rbx,[table]
  fastcall tbl_Most,rbx
  mov    ecx,eax
  mov    rax,[value]
  cmp    rax,rcx
  cmovg  rax,rcx
  xor    ecx,ecx
  test   rax,rax
  cmovs  rax,rcx
  cmp    eax,[rbx+TABLE.left]
  je     .same
  mov    [rbx+TABLE.left],eax
  fastcall tbl_Update,rbx
  fastcall wgt_Invalidate,rbx
  fastcall win_Rehover,[rbx+WIDGET.view]
  mov    eax,1
  ret
.same:
  xor    eax,eax
  ret
endp

; Scrollt waagerecht, bis eine Spalte zu sehen ist, wenn sie nicht ganz hineinpasst, ihr Anfang.
; Zerstört: flüchtige Register
func tbl_Reveal uses rbx rsi rdi, table:i, column:l
  mov    rbx,[table]
  mov    rdx,[rbx+TABLE.columns]
  xor    esi,esi                                 ; esi, edi = Kanten
.next:
  mov    edi,[rdx+TBLCOLUMN.width]
  add    edi,esi
  dec    [column]
  js     .found
  mov    esi,edi
  add    rdx,sizeof.TBLCOLUMN
  jmp    .next
.found:
  fastcall tbl_Wide,rbx
  sub    edi,eax                                 ; mindestens so weit
  mov    eax,[rbx+TABLE.left]
  cmp    eax,edi
  cmovl  eax,edi
  cmp    eax,esi                                 ; der Anfang geht vor
  cmovg  eax,esi
  movsxd rdx,eax
  fastcall tbl_ScrollTo,rbx,rdx
  ret
endp

; Linke Kante einer Spalte, für column = TABLE.count die rechte der letzten.
; Ausgabe: eax = Pixel der View, zerstört: flüchtige Register
func tbl_Side, table:i, column:l
  mov    r9,[rcx+TABLE.columns]
  mov    r8d,LST_FRAME
  sub    r8d,[rcx+TABLE.left]
.next:
  test   edx,edx
  jz     .found
  add    r8d,[r9+TBLCOLUMN.width]
  add    r9,sizeof.TBLCOLUMN
  dec    edx
  jmp    .next
.found:
  mov    rax,[rcx+WIDGET.view]
  movsxd rcx,r8d
  fastcall win_Scale,rcx,[rax+VIEW.dpi]
  mov    rcx,[table]
  add    eax,[rcx+WIDGET.rect.left]
  ret
endp

; Spalte an einer Stelle. Eingabe: x in Pixeln der View
; Ausgabe: eax = Nummer oder -1, zerstört: flüchtige Register
func tbl_ColumnAt uses rbx rsi, table:i, x:l
  mov    rbx,[table]
  xor    esi,esi
.next:
  fastcall tbl_Side,rbx,esi
  cmp    eax,[x]
  jg     .found                                  ; beginnt weiter rechts, also ist es die davor
  inc    esi
  cmp    esi,[rbx+TABLE.count]
  jbe    .next
  xor    esi,esi
.found:
  lea    eax,[rsi-1]
  ret
endp

; Spalte, deren rechter Rand an einer Stelle liegt. Versteckte zählen nicht. Eingabe: x in Pixeln der View
; Ausgabe: eax = Nummer oder -1, zerstört: flüchtige Register
func tbl_EdgeAt uses rbx rsi rdi, table:i, x:l
  mov    rbx,[table]
  mov    esi,[rbx+TABLE.count]
  fastcall ctl_Px,rbx,TBL_REACH
  mov    edi,eax
.next:
  dec    esi
  js     .done
  imul   rax,rsi,sizeof.TBLCOLUMN
  add    rax,[rbx+TABLE.columns]
  cmp    [rax+TBLCOLUMN.width],0
  je     .next
  lea    edx,[rsi+1]
  fastcall tbl_Side,rbx,edx
  sub    eax,[x]
  mov    ecx,eax
  neg    ecx
  cmovns eax,ecx
  cmp    eax,edi
  jg     .next
.done:
  mov    eax,esi
  ret
endp

; Liegt eine Stelle auf der Kopfzeile? Eingabe: y in Pixeln der View
; Ausgabe: eax = 1 oder 0, zerstört: flüchtige Register
func tbl_InHead, table:i, y:l
  fastcall ctl_Px,[table],TBL_HEAD
  mov    rcx,[table]
  add    eax,[rcx+WIDGET.rect.top]
  cmp    [y],eax
  setl   al
  movzx  eax,al
  ret
endp

; --- Eingaben ---

; Merkt sich Überschrift und Rand unter der Maus. Zerstört: flüchtige Register
func tbl_SetOver, table:i, over:l, edge:l
  cmp    [rcx+TABLE.over],edx
  jne    .set
  cmp    [rcx+TABLE.edge],r8d
  je     .done
.set:
  mov    [rcx+TABLE.over],edx
  mov    [rcx+TABLE.edge],r8d
  fastcall wgt_Invalidate,rcx
.done:
  ret
endp

; Bestimmt, was von der Kopfzeile unter der Maus liegt. Eingabe: x, y in Pixeln der View
; Ausgabe: eax = 1, wenn sie auf der Kopfzeile steht, sonst 0, zerstört: flüchtige Register
func tbl_Point uses rbx rsi, table:i, x:l, y:l
  mov    rbx,[table]
  mov    esi,-1
  fastcall tbl_InHead,rbx,[y]
  mov    [y],eax
  test   eax,eax
  mov    eax,-1
  jz     .set
  fastcall tbl_EdgeAt,rbx,[x]
  test   eax,eax
  jns    .set
  fastcall tbl_ColumnAt,rbx,[x]
  mov    esi,eax
  mov    eax,-1
.set:
  mov    r8d,eax
  fastcall tbl_SetOver,rbx,esi,r8d
  mov    eax,[y]
  ret
endp

; Der Benutzer wählt eine Überschrift: zuerst aufsteigend, dann im Wechsel. Zerstört: flüchtige Register
func tbl_Choose uses rbx, table:i, column:l
  mov    rbx,[table]
  imul   rax,rdx,sizeof.TBLCOLUMN
  add    rax,[rbx+TABLE.columns]
  test   [rax+TBLCOLUMN.flags],AUI_COLUMN_UNSORTED
  jnz    .done
  xor    r8d,r8d
  cmp    edx,[rbx+TABLE.sorted]
  jne    .sort
  mov    r8d,[rbx+TABLE.descending]
  xor    r8d,1
.sort:
  fastcall tbl_Sort,rbx,edx,r8d
  test   eax,eax
  jz     .done
  fastcall wgt_Post,rbx,AUI_EVENT_SORT
.done:
  ret
endp

; WGTCLASS.event. Was nicht Kopfzeile oder waagerechte Leiste betrifft, macht lst_Event.
func tbl_Event uses rbx rsi, table:i, event:l, a:i, b:i
  mov    rbx,[table]
  mov    eax,[event]
  cmp    eax,WGT_ON_HOVER
  je     .hover
  cmp    eax,WGT_ON_DOWN
  je     .down
  cmp    eax,WGT_ON_MOVE
  je     .move
  cmp    eax,WGT_ON_UP
  je     .up
  cmp    eax,WGT_ON_CANCEL
  je     .cancel
  cmp    eax,WGT_ON_STATE
  je     .state
  cmp    eax,WGT_ON_LAYOUT
  je     .layout
  cmp    eax,WGT_ON_KEYDOWN
  je     .key
  cmp    eax,WGT_ON_SIDEWHEEL
  je     .wheel
  cmp    eax,WGT_ON_SCROLL
  je     .scroll
  cmp    eax,WGT_ON_BARLESS
  jne    .list
  cmp    dword [a],0
  je     .list
  mov    [rbx+TABLE.across],0
.unused:
  xor    eax,eax
  ret
.list:
  fastcall lst_Event,rbx,[event],[a],[b]
  ret

.hover:
  cmp    [rbx+TABLE.grip],TBL_DRAG
  je     .used
  cmp    [rbx+TABLE.grip],TBL_PRESS
  je     .over
  test   [rbx+WIDGET.flags],WGT_PRESSED          ; die Maus zieht gerade durch die Zeilen
  jnz    .list
.over:
  fastcall tbl_Point,rbx,dword [a],dword [b]
  test   eax,eax
  jz     .list
  fastcall lst_SetHot,rbx,-1
  jmp    .used

.down:
  mov    [rbx+TABLE.grip],0
  fastcall tbl_Point,rbx,dword [a],dword [b]
  test   eax,eax
  jz     .list
  mov    [rbx+LIST.click_row],-1
  mov    [rbx+TABLE.grip],TBL_PRESS
  mov    eax,[rbx+TABLE.over]
  mov    [rbx+TABLE.pressed],eax
  mov    ecx,[rbx+TABLE.edge]
  test   ecx,ecx
  js     .redraw
  mov    [rbx+TABLE.grip],TBL_DRAG
  imul   rax,rcx,sizeof.TBLCOLUMN
  add    rax,[rbx+TABLE.columns]
  mov    eax,[rax+TBLCOLUMN.width]
  mov    [rbx+TABLE.drag_width],eax
  mov    eax,dword [a]
  mov    [rbx+TABLE.drag_x],eax
.redraw:
  fastcall wgt_Invalidate,rbx
.used:
  mov    eax,1
  ret

.move:
  cmp    [rbx+TABLE.grip],0
  je     .list
  cmp    [rbx+TABLE.grip],TBL_DRAG
  jne    .used
  mov    r8d,[rbx+TABLE.drag_width]
  mov    eax,dword [a]
  sub    eax,[rbx+TABLE.drag_x]
  jz     .width                                  ; nur angeklickt, da bleibt auch eine sehr schmale
  cdqe
  imul   rax,rax,WIN_DPI
  mov    rcx,[rbx+WIDGET.view]
  mov    ecx,[rcx+VIEW.dpi]
  cqo
  idiv   rcx
  add    r8d,eax
  mov    eax,TBL_NARROW
  cmp    r8d,eax
  cmovl  r8d,eax
.width:
  fastcall tbl_Resize,rbx,[rbx+TABLE.edge],r8d
  jmp    .used

.up:
  mov    esi,[rbx+TABLE.grip]
  test   esi,esi
  jz     .list
  mov    [rbx+TABLE.grip],0
  fastcall wgt_Invalidate,rbx
  test   [rbx+WIDGET.flags],WGT_HOVER
  jz     .left
  fastcall tbl_Point,rbx,dword [a],dword [b]
  cmp    esi,TBL_PRESS
  jne    .used
  mov    edx,[rbx+TABLE.over]
  test   edx,edx
  js     .used
  cmp    edx,[rbx+TABLE.pressed]
  jne    .used
  fastcall tbl_Choose,rbx,edx
  jmp    .used
.left:                                           ; daneben losgelassen
  fastcall tbl_SetOver,rbx,-1,-1
  jmp    .used
.cancel:
  mov    [rbx+TABLE.grip],0
  fastcall tbl_SetOver,rbx,-1,-1
  fastcall wgt_Invalidate,rbx
  jmp    .list

.state:
  fastcall bar_Follow,[rbx+TABLE.across],dword [a]
  test   [rbx+WIDGET.flags],WGT_HOVER
  jnz    .list
  cmp    [rbx+TABLE.grip],TBL_DRAG
  je     .list
  fastcall tbl_SetOver,rbx,-1,-1
  jmp    .list
.layout:
  fastcall lst_Flush,rbx
  fastcall tbl_ForgetTitles,rbx
  fastcall lst_Update,rbx
  jmp    .unused

.key:
  mov    edx,TBL_STEP
  cmp    [a],VK_RIGHT
  je     .roll
  mov    edx,-TBL_STEP
  cmp    [a],VK_LEFT
  jne    .list
.roll:
  movsxd rdx,edx
  movsxd rax,[rbx+TABLE.left]
  add    rdx,rax
  fastcall tbl_ScrollTo,rbx,rdx
  test   eax,eax
  jnz    .used
.is_wide:                                        ; am Ende bleibt die Eingabe hier, wenn es etwas zu scrollen
  fastcall tbl_Most,rbx                          ; gäbe
  test   eax,eax
  setnz  al
  movzx  eax,al
  ret
.wheel:
  fastcall win_WheelLines                        ; Zeilen je Raste, negativ = eine Seite
  imul   esi,eax,LST_ROW
  test   eax,eax
  jns    .lines
  fastcall tbl_Wide,rbx
  mov    esi,eax
.lines:
  fastcall win_WheelStep,addr rbx+TABLE.side,dword [a],esi
  test   eax,eax                                 ; nur ein Bruchteil, zählt trotzdem als benutzt
  jz     .is_wide
  movsxd rdx,eax
  movsxd rax,[rbx+TABLE.left]
  add    rdx,rax
  fastcall tbl_ScrollTo,rbx,rdx
  ret
.scroll:
  cmp    dword [b],0
  je     .list
  fastcall tbl_ScrollTo,rbx,[a]
  jmp    .used
endp

; --- Sortieren ---

; Setzt den Pfeil in eine Überschrift. Die Texte der alten und der neuen haben danach anderen Platz.
; Zerstört: flüchtige Register
func tbl_SetSorted uses rbx, table:i, column:l, descending:l
  mov    rbx,[table]
  cmp    [rbx+TABLE.sorted],0
  jl     .old
  fastcall tbl_ForgetTitle,rbx,[rbx+TABLE.sorted]
.old:
  mov    edx,[column]
  mov    [rbx+TABLE.sorted],edx
  mov    eax,[descending]
  mov    [rbx+TABLE.descending],eax
  test   edx,edx
  jl     .new
  fastcall tbl_ForgetTitle,rbx,edx
.new:
  fastcall wgt_Invalidate,rbx
  ret
endp

; Sortiert die Zeilen durch Mischen von unten nach oben: Der Aufwand ist immer gleich, und gleiche Zeilen
; behalten ihre Reihenfolge, auch absteigend.
; Eingabe: column = vorhandene Spalte, descending = 0 oder 1
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, dann bleibt alles, wie es war
; Zerstört: flüchtige Register
func tbl_Sort uses rbx rsi rdi r12 r13 r14 r15, table:i, column:l, descending:l
  locals
    .block  dq ?
    .value  dq ?                                 ; Zeilen, auf denen Fokus und Anker stehen
    .anchor dq ?
    .menu   dq ?                                 ; und die mit dem Kontextmenü
    .mode   dd ?
  endl
  mov    rbx,[table]
  mov    r12d,[rbx+LIST.count]                   ; r12d = Zeilen
  cmp    r12d,2
  jb     .sorted
  mov    rcx,r12
  shl    rcx,5
  fastcall mem_Alloc,rcx
  mov    [.block],rax
  test   rax,rax
  jz     .failed
  mov    rdi,rax                                 ; rdi = Paare, r14 = Platz zum Mischen
  mov    r14,r12
  shl    r14,4
  add    r14,rax
  mov    rsi,[rbx+LIST.rows]
  mov    eax,[column]
  imul   rax,rax,sizeof.TBLCOLUMN
  add    rax,[rbx+TABLE.columns]
  mov    ecx,[descending]
  test   [rax+TBLCOLUMN.flags],AUI_COLUMN_NUMBER
  jz     .mode_set
  or     ecx,TBL_NUMERIC
.mode_set:
  mov    [.mode],ecx
  fastcall num_Point
  mov    [tbl_point],eax
  xor    r13d,r13d
.key:
  mov    rax,[rsi+r13*8]
  mov    r15,r13
  shl    r15,4
  mov    [rdi+r15+TBLPAIR.row],rax
  fastcall tbl_Cell,rax,[column]
  test   [.mode],TBL_NUMERIC
  jz     .text
  fastcall tbl_Number,rax
.text:
  mov    [rdi+r15+TBLPAIR.key],rax
  inc    r13d
  cmp    r13d,r12d
  jb     .key

  mov    r13d,1                                  ; r13d = Länge der sortierten Stücke
.pass:
  xor    r15d,r15d
.piece:
  fastcall tbl_Merge,rdi,r14,r15d,r13d,r12d,[.mode]
  lea    r15d,[r15+r13*2]
  cmp    r15d,r12d
  jb     .piece
  xchg   rdi,r14
  add    r13d,r13d
  cmp    r13d,r12d
  jb     .pass

  xor    eax,eax
  mov    edx,[rbx+CONTROL.value]
  test   edx,edx
  js     .no_value
  mov    rax,[rsi+rdx*8]
.no_value:
  mov    [.value],rax
  xor    eax,eax
  mov    edx,[rbx+LIST.anchor]
  test   edx,edx
  js     .no_anchor
  mov    rax,[rsi+rdx*8]
.no_anchor:
  mov    [.anchor],rax
  xor    eax,eax
  mov    edx,[rbx+LIST.menu_row]
  test   edx,edx
  js     .no_menu
  mov    rax,[rsi+rdx*8]
.no_menu:
  mov    [.menu],rax
  mov    ecx,-1                                  ; ecx = letzte gewählte Zeile
  xor    r13d,r13d
.store:
  mov    r15,r13
  shl    r15,4
  mov    rax,[rdi+r15+TBLPAIR.row]
  mov    [rsi+r13*8],rax
  cmp    rax,[.value]
  jne    .value_known
  mov    [rbx+CONTROL.value],r13d
.value_known:
  cmp    rax,[.anchor]
  jne    .anchor_known
  mov    [rbx+LIST.anchor],r13d
.anchor_known:
  cmp    rax,[.menu]
  jne    .menu_known
  mov    [rbx+LIST.menu_row],r13d
.menu_known:
  cmp    [rbx+LIST.selected],0                   ; sonst müsste jede Zeile in den Zwischenspeicher
  je     .step
  cmp    [rax-sizeof.LSTROW+LSTROW.chosen],0
  je     .step
  test   ecx,ecx
  jns    .not_first
  mov    [rbx+LIST.low],r13d
.not_first:
  mov    ecx,r13d
  mov    [rbx+LIST.high],ecx
.step:
  inc    r13d
  cmp    r13d,r12d
  jb     .store
  fastcall mem_Free,[.block]
  fastcall lst_Changed,rbx,0
  fastcall lst_Reveal,rbx,[rbx+CONTROL.value]
  fastcall acc_NoteView,[rbx+WIDGET.view],ACC_NEW_FOCUS ; die Zeile mit dem Fokus hat eine neue Nummer
.sorted:
  fastcall tbl_SetSorted,rbx,[column],[descending]
  mov    eax,1
.failed:
  ret
endp

; Mischt zwei sortierte Stücke, die hintereinander liegen, das zweite kann kürzer sein oder fehlen.
; Eingabe: source, target = Felder von TBLPAIR, start = erstes Paar, length = eines Stücks, count = Paare im
; Feld, mode = TBL_DOWNWARD, TBL_NUMERIC
; Zerstört: flüchtige Register
func tbl_Merge uses rbx rsi rdi r12 r13 r14, source:i, target:i, start:l, length:l, count:l, mode:l
  mov    eax,[start]                             ; rsi bis r12 = erstes, rbx bis r13 = zweites Stück
  mov    r10,rax
  shl    r10,4
  lea    rsi,[rcx+r10]
  lea    rdi,[rdx+r10]
  mov    r13d,[count]
  lea    r12d,[rax+r9]
  cmp    r12d,r13d
  cmova  r12d,r13d
  lea    r14d,[rax+r9*2]
  cmp    r14d,r13d
  cmova  r14d,r13d
  shl    r12,4
  add    r12,rcx
  mov    rbx,r12
  shl    r14,4
  lea    r13,[rcx+r14]
  cmp    rbx,r13
  je     .first
  lea    rcx,[r12-sizeof.TBLPAIR]                ; schon in der richtigen Reihenfolge?
  fastcall tbl_Order,rcx,rbx,[mode]
  test   eax,eax
  jz     .first
.next:
  fastcall tbl_Order,rsi,rbx,[mode]
  test   eax,eax
  jnz    .take
  movups xmm0,dqword [rsi]
  movups dqword [rdi],xmm0
  add    rsi,sizeof.TBLPAIR
  add    rdi,sizeof.TBLPAIR
  cmp    rsi,r12
  jb     .next
  jmp    .second
.take:
  movups xmm0,dqword [rbx]
  movups dqword [rdi],xmm0
  add    rbx,sizeof.TBLPAIR
  add    rdi,sizeof.TBLPAIR
  cmp    rbx,r13
  jb     .next
.first:                                          ; der Rest des ersten, vom zweiten ist nichts übrig oder
  mov    rcx,r12                                 ; alles, dann steht es gleich dahinter
  sub    rcx,rsi
  shr    ecx,3
  rep    movsq
.second:
  mov    rcx,r13
  sub    rcx,rbx
  shr    ecx,3
  mov    rsi,rbx
  rep    movsq
  ret
endp

; Gehört das zweite Paar vor das erste? Bei Gleichstand nicht.
; Ausgabe: eax = nicht 0 oder 0, zerstört: flüchtige Register
func tbl_Order, first:i, second:i, mode:l
  mov    rax,[rcx+TBLPAIR.key]
  mov    rdx,[rdx+TBLPAIR.key]
  test   [mode],TBL_NUMERIC
  jz     .text
  test   [mode],TBL_DOWNWARD
  jz     .compare
  xchg   rax,rdx
.compare:
  cmp    rax,rdx
  setg   al
  movzx  eax,al
  ret
.text:
  mov    r10,rax
  mov    r11,rdx
  invoke CompareStringEx,0,NORM_IGNORECASE+SORT_DIGITSASNUMBERS,r10,-1,r11,-1,0,0,0
  mov    ecx,CSTR_EQUAL+1
  test   [mode],TBL_DOWNWARD
  jz     .check
  mov    ecx,CSTR_EQUAL-1
.check:
  cmp    eax,ecx                                 ; 0 = Fehler, zählt als Gleichstand
  sete   al
  movzx  eax,al
  ret
endp
assert CSTR_EQUAL = 2

; Liest die erste Zahl eines Texts. Kommt ein Punkt oder Komma als letztes Trennzeichen genau einmal vor, trennt
; es die Nachkommastellen ab, alle übrigen gliedern nur: 1.234.567,8 ist gut eine Million. Stehen dahinter genau drei
; Ziffern und kam kein anderes Zeichen vor, entscheidet Windows: Mit Komma als Dezimalzeichen ist 1.234 mehr als
; tausend und 1,234 etwas mehr als eins. Gliedern kann ein Zeichen nur nach ein bis drei Ziffern, deren erste keine 0
; ist: 0.125 und 1234.567 sind überall Kommazahlen.
; Vorher muss tbl_point stimmen. Direkt hinter einem Buchstaben ist ein Strich kein Minus: A-12 ist zwölf.
; Ausgabe: rax = Schlüssel, der sich wie die Zahl vergleichen lässt, ohne Zahl kleiner als alle
; Zerstört: flüchtige Register
func tbl_Number uses rbx, text:s
  locals
    .at dq ?
  endl
  mov    r8,rcx
  xor    ebx,ebx                                 ; ebx = 1 nach einem Minus
.search:
  movzx  eax,word [r8]
  test   eax,eax
  jz     .none
  lea    ecx,[rax-'0']
  cmp    ecx,10
  jb     .digits
  cmp    eax,'-'
  je     .minus
  cmp    eax,2212h
  je     .minus
  cmp    eax,'.'
  je     .point
  cmp    eax,','
  jne    .skip
.point:                                          ; ,5 ist eine Zahl
  movzx  ecx,word [r8+2]
  sub    ecx,'0'
  cmp    ecx,10
  jb     .digits
  jmp    .skip
.minus:
  mov    [.at],r8
  cmp    r8,[text]
  je     .negative
  movzx  ecx,word [r8-2]
  invoke IsCharAlphaNumericW,ecx
  mov    r8,[.at]
  test   eax,eax
  jnz    .skip
.negative:
  mov    ebx,1
.skip:
  add    r8,2
  jmp    .search
.none:
  mov    rax,8000000000000000h
  ret

.digits:
  xorps  xmm0,xmm0
  movsd  xmm1,[tbl_one]                          ; xmm1 = Teiler für die Stellen nach dem letzten Zeichen
  movsd  xmm2,[tbl_ten]
  xor    edx,edx                                 ; edx, r10d = letztes Trennzeichen, so oft kam es vor
  xor    r10d,r10d
  xor    r9d,r9d                                 ; r9d = Ziffern dahinter
  xor    r11d,r11d                               ; r11d = 0, solange ein einzelnes auch gliedern könnte
.next:
  movzx  eax,word [r8]
  add    r8,2
  lea    ecx,[rax-'0']
  cmp    ecx,10
  jae    .mark
  mulsd  xmm0,xmm2
  cvtsi2sd xmm3,ecx
  addsd  xmm0,xmm3
  mulsd  xmm1,xmm2
  inc    r9d
  jmp    .next
.mark:
  cmp    eax,'.'
  je     .separator
  cmp    eax,','
  jne    .end
.separator:
  test   edx,edx
  jnz    .counted
  lea    ecx,[r9-1]                              ; das erste
  cmp    ecx,3
  jae    .decimal_only
  neg    rcx                                     ; r8 steht schon dahinter, die erste Ziffer bei r8-4-2*rcx
  cmp    word [r8+rcx*2-4],'0'
  jne    .counted
.decimal_only:
  mov    r11d,1
.counted:
  movsd  xmm1,[tbl_one]
  xor    r9d,r9d
  inc    r10d
  cmp    eax,edx
  je     .next
  or     r11d,edx
  mov    edx,eax
  mov    r10d,1
  jmp    .next
.end:
  cmp    r10d,1
  jne    .whole
  cmp    r9d,3
  jne    .decimal
  test   r11d,r11d
  jnz    .decimal
  cmp    edx,[tbl_point]
  jne    .whole
.decimal:
  divsd  xmm0,xmm1
.whole:
  movq   rax,xmm0                                ; bei positiven Zahlen wachsen die Bits mit dem Wert
  test   ebx,ebx
  jz     .done
  neg    rax
.done:
  ret
endp

; --- Zeichnen ---

; Setzt die Überschrift einer Spalte, falls das noch nicht geschehen ist.
; Ausgabe: rax = TXTLAYOUT, bei Fehler oder ohne Platz 0, zerstört: flüchtige Register
func tbl_Title uses rbx rsi rdi, table:i, column:l
  mov    rbx,[table]
  imul   rsi,rdx,sizeof.TBLCOLUMN
  add    rsi,[rbx+TABLE.columns]
  mov    rax,[rsi+TBLCOLUMN.layout]
  test   rax,rax
  jnz    .done
  mov    edx,[rsi+TBLCOLUMN.width]
  sub    edx,2*TBL_INSET
  mov    eax,[column]
  cmp    eax,[rbx+TABLE.sorted]
  jne    .no_arrow
  sub    edx,CTL_BOX
.no_arrow:
  xor    eax,eax
  test   edx,edx
  jle    .done
  fastcall ctl_Px,rbx,edx
  mov    edi,eax
  fastcall ctl_Px,rbx,TBL_HEAD
  mov    [table],rax
  fastcall ctl_Font,[rbx+WIDGET.view]
  test   rax,rax
  jz     .done
  mov    r10,rax
  mov    r11d,[rsi+TBLCOLUMN.flags]
  and    r11d,AUI_COLUMN_RIGHT+AUI_COLUMN_CENTER
  or     r11d,TXT_MIDDLE+TXT_ELLIPSIS
  fastcall txt_LayoutCreate,r10,[rsi+TBLCOLUMN.title],edi,dword [table],r11d
  mov    [rsi+TBLCOLUMN.layout],rax
.done:
  ret
endp
assert AUI_COLUMN_RIGHT = TXT_RIGHT & AUI_COLUMN_CENTER = TXT_CENTER & AUI_COLUMN_LEFT = TXT_LEFT

; Setzt den Text einer Zelle, falls das noch nicht geschehen ist. Der Platz im Zwischenspeicher muss zur Zeile
; gehören.
; Eingabe: cell = Text, room = logische Breite dafür, slot = Stelle für das Layout, flags = der Spalte
; Ausgabe: rax = TXTLAYOUT, bei Fehler oder ohne Platz 0, zerstört: flüchtige Register
func tbl_Layout uses rbx rsi, table:i, cell:i, room:l, slot:i, flags:l
  mov    rbx,[table]
  mov    rsi,[slot]
  mov    rax,[rsi]
  test   rax,rax
  jnz    .done
  cmp    [room],0
  jle    .done
  mov    rcx,[cell]
  cmp    word [rcx],0
  je     .done
  fastcall ctl_Px,rbx,[room]
  mov    [room],eax
  fastcall ctl_Px,rbx,LST_ROW
  mov    [table],rax
  fastcall ctl_Font,[rbx+WIDGET.view]
  test   rax,rax
  jz     .done
  mov    r10,rax
  mov    r11d,[flags]
  and    r11d,AUI_COLUMN_RIGHT+AUI_COLUMN_CENTER
  or     r11d,TXT_MIDDLE+TXT_ELLIPSIS
  fastcall txt_LayoutCreate,r10,[cell],[room],dword [table],r11d
  mov    [rsi],rax
.done:
  ret
endp

; Zeichnet die Zellen einer Zeile, von lst_Draw aufgerufen.
; Eingabe: top, bottom = Kanten der Zeile in Pixeln, color = Textfarbe, zerstört: flüchtige Register
func tbl_DrawRow uses rbx rsi rdi r12 r13 r14 r15, table:i, canvas:i, row:l, top:l, bottom:l, color:l
  locals
    .clip   rd 4
    .column dd ?
    .inset  dd ?
    .indent dd ?
    .slot   dd ?
  endl
  mov    rbx,[table]
  mov    eax,[row]
  mov    ecx,eax
  and    ecx,LST_CACHE-1
  mov    [.slot],ecx
  mov    rdx,[rbx+LIST.rows]
  mov    r12,[rdx+rax*8]                         ; r12 = Text der Zeile
  cmp    [rbx+rcx*8+LIST.keys],r12
  je     .cached
  mov    edx,ecx
  fastcall lst_Forget,rbx,edx
  mov    ecx,[.slot]
  mov    [rbx+rcx*8+LIST.keys],r12
.cached:
  fastcall ctl_Px,rbx,TBL_INSET
  mov    [.inset],eax
  fastcall lst_Indent,rbx
  mov    [.indent],eax
  mov    rsi,[rbx+TABLE.columns]
  mov    r13,[rbx+TABLE.cells]
  mov    ecx,[.slot]
  lea    r13,[r13+rcx*8]                         ; r13 = Layout der Zelle
  mov    [.column],0
  fastcall tbl_Side,rbx,0
  mov    edi,eax                                 ; edi, r14d = Kanten der Spalte
.next:
  mov    eax,[.column]
  cmp    eax,[rbx+TABLE.count]
  jae    .done
  cmp    edi,[rbx+WIDGET.rect.right]
  jge    .done
  lea    edx,[rax+1]
  fastcall tbl_Side,rbx,edx
  mov    r14d,eax
  cmp    r14d,edi
  je     .step
  cmp    r14d,[rbx+WIDGET.rect.left]
  jle    .step
  mov    r15d,[rsi+TBLCOLUMN.width]              ; r15d = Platz für den Text
  sub    r15d,2*TBL_INSET
  mov    r9d,edi
  add    r9d,[.inset]
  cmp    [.column],0
  jne    .text
  cmp    [.indent],0
  je     .text
  sub    r15d,CTL_ICON+CTL_ICON_GAP
  mov    [.indent],r9d
  mov    rcx,[canvas]                            ; das Bild darf nicht in die nächste Spalte ragen
  movups xmm0,dqword [rcx+GFXCANVAS.clip_left]
  movups dqword [.clip],xmm0
  mov    r9d,r14d
  sub    r9d,edi
  mov    eax,[bottom]
  sub    eax,[top]
  fastcall gfx_ClipIntersect,rcx,edi,[top],r9d,eax
  fastcall lst_DrawIcon,rbx,[canvas],[row],[.indent],[top],[bottom],[color]
  mov    rcx,[canvas]
  movups xmm0,dqword [.clip]
  movups dqword [rcx+GFXCANVAS.clip_left],xmm0
  fastcall ctl_Px,rbx,CTL_ICON+CTL_ICON_GAP
  add    eax,[.indent]
  mov    r9d,eax
.text:
  mov    [.indent],r9d                           ; ab hier die linke Kante des Texts
  fastcall tbl_Cell,r12,[.column]
  fastcall tbl_Layout,rbx,rax,r15d,r13,[rsi+TBLCOLUMN.flags]
  test   rax,rax
  jz     .step
  fastcall txt_Draw,[canvas],rax,[.indent],[top],[color]
.step:
  mov    edi,r14d
  add    rsi,sizeof.TBLCOLUMN
  add    r13,LST_CACHE*8
  inc    [.column]
  jmp    .next
.done:
  ret
endp

; Zeichnet die Kopfzeile, von lst_Draw aufgerufen. Zerstört: flüchtige Register
func tbl_DrawHead uses rbx rsi rdi r12 r13 r14 r15, table:i, canvas:i
  locals
    .clip   rd 4
    .inset  dd ?
    .pixel  dd ?
    .height dd ?
    .ink    dd ?
    .title  dd ?                                 ; Textfarbe dieser Spalte
  endl
  mov    rbx,[table]
  mov    rcx,[canvas]
  movups xmm0,dqword [rcx+GFXCANVAS.clip_left]
  movups dqword [.clip],xmm0
  fastcall ctl_Px,rbx,1
  mov    [.pixel],eax
  fastcall ctl_Px,rbx,TBL_INSET
  mov    [.inset],eax
  fastcall ctl_Px,rbx,TBL_HEAD
  mov    [.height],eax
  mov    eax,[ctl_colors_text]
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jnz    .color
  mov    eax,[ctl_colors_text+CTL_DISABLED*4]
.color:
  mov    [.ink],eax
  fastcall ctl_Px,rbx,LST_FRAME                  ; außen bleibt der Rahmen frei
  mov    edi,[rbx+WIDGET.rect.left]
  add    edi,eax
  mov    r8d,[rbx+WIDGET.rect.top]
  add    r8d,eax
  mov    r9d,[rbx+WIDGET.rect.right]
  sub    r9d,eax
  sub    r9d,edi
  neg    eax
  add    eax,[.height]
  fastcall gfx_ClipIntersect,[canvas],edi,r8d,r9d,eax
  mov    r9d,[rbx+WIDGET.rect.top]               ; Strich unter der Kopfzeile
  add    r9d,[.height]
  sub    r9d,[.pixel]
  mov    r10d,[rbx+WIDGET.rect.right]
  sub    r10d,edi
  fastcall ctl_Fill,rbx,[canvas],edi,r9d,r10d,[.pixel],0,[ctl_colors_line]

  xor    r12d,r12d                               ; r12d = Spalte
  mov    rsi,[rbx+TABLE.columns]
  fastcall tbl_Side,rbx,0
  mov    edi,eax                                 ; edi, r14d = ihre Kanten
.next:
  cmp    r12d,[rbx+TABLE.count]
  jae    .done
  cmp    edi,[rbx+WIDGET.rect.right]
  jge    .done
  lea    edx,[r12+1]
  fastcall tbl_Side,rbx,edx
  mov    r14d,eax
  cmp    r14d,edi
  je     .step
  cmp    r14d,[rbx+WIDGET.rect.left]
  jl     .step
  mov    eax,[.ink]
  mov    [.title],eax
  cmp    r12d,[rbx+TABLE.over]
  jne    .rim
  test   [rsi+TBLCOLUMN.flags],AUI_COLUMN_UNSORTED
  jnz    .rim
  mov    r15d,[ctl_colors_row+CTL_HOVER*4]
  cmp    [rbx+TABLE.grip],TBL_PRESS
  jne    .fill
  cmp    r12d,[rbx+TABLE.pressed]
  jne    .fill
  mov    r15d,[ctl_colors_row+CTL_PRESSED*4]
  mov    eax,[ctl_colors_row_text+CTL_PRESSED*4] ; bei hohem Kontrast nur so lesbar
  mov    [.title],eax
.fill:
  fastcall ctl_Px,rbx,LST_FRAME
  mov    r13d,eax
  mov    r9d,[rbx+WIDGET.rect.top]
  add    r9d,eax
  mov    r10d,r14d
  sub    r10d,edi
  sub    r10d,eax
  mov    r11d,[.height]
  sub    r11d,eax
  sub    r11d,eax
  fastcall ctl_Fill,rbx,[canvas],edi,r9d,r10d,r11d,3,r15d
.rim:                                            ; Strich am rechten Rand, zum Ziehen in der Akzentfarbe
  mov    r15d,[ctl_colors_line]
  cmp    r12d,[rbx+TABLE.edge]
  jne    .line
  mov    r15d,[ctl_color_stripe]
.line:
  fastcall ctl_Px,rbx,TBL_HEAD/4
  mov    r13d,eax
  mov    r8d,r14d
  sub    r8d,[.pixel]
  mov    r9d,[rbx+WIDGET.rect.top]
  add    r9d,eax
  mov    r11d,[.height]
  sub    r11d,eax
  sub    r11d,eax
  fastcall ctl_Fill,rbx,[canvas],r8d,r9d,[.pixel],r11d,0,r15d
  fastcall tbl_Title,rbx,r12d
  test   rax,rax
  jz     .arrow
  mov    r8d,edi
  add    r8d,[.inset]
  fastcall txt_Draw,[canvas],rax,r8d,[rbx+WIDGET.rect.top],[.title]
.arrow:
  cmp    r12d,[rbx+TABLE.sorted]
  jne    .step
  cmp    [rsi+TBLCOLUMN.width],TBL_INSET+CTL_BOX
  jl     .step
  fastcall num_Glyph,[rbx+WIDGET.view],[rbx+TABLE.descending]
  mov    r13,rax
  test   rax,rax
  jz     .step
  fastcall ctl_Px,rbx,CTL_BOX
  mov    r8d,r14d
  sub    r8d,[.inset]
  sub    r8d,eax
  mov    r9d,[.height]
  sub    r9d,eax
  sar    r9d,1
  add    r9d,[rbx+WIDGET.rect.top]
  fastcall txt_Draw,[canvas],r13,r8d,r9d,[.title]
.step:
  mov    edi,r14d
  add    rsi,sizeof.TBLCOLUMN
  inc    r12d
  jmp    .next
.done:
  mov    rcx,[canvas]
  movups xmm0,dqword [.clip]
  movups dqword [rcx+GFXCANVAS.clip_left],xmm0
  ret
endp

postpone
{
section '.data' data readable writeable align 16

tbl_class CTLCLASS <<wgt_Destroy>,lst_Draw,tbl_Event,ctl_Free,0>,CTL_STATE+CTL_VALUE+CTL_LIST+CTL_TABLE,\
          WGT_FOCUSABLE,0,0,sizeof.TABLE,UIA_DataGridControlTypeId,ACC_SELECTION+ACC_SCROLL+\
          ACC_GRID+ACC_TABLE
tbl_one   dq 1.0
tbl_ten   dq 10.0
tbl_point dd 0                                   ; Dezimalzeichen von Windows, solange sortiert wird
}
