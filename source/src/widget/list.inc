; widget/list.inc - Liste mit vielen Einträgen, auch als Kern der ComboBox (combo.inc)
;
; Für einen Eintrag steht in der Liste nur ein Zeiger auf seinen Text. Gesetzt und gezeichnet werden allein
; die sichtbaren Zeilen, ihre Layouts und Bilder liegen in einem kleinen Zwischenspeicher. 100.000 Einträge
; scrollen deshalb so schnell wie zehn.
;
; LIST.model sagt, wessen Einträge zu sehen sind: normalerweise die eigenen, im Aufklappfenster die der
; ComboBox. CONTROL.value ist der gewählte Eintrag, -1 = keiner. Bei Mehrfachauswahl ist es der Eintrag, auf
; dem die Tastatur steht, und welche gewählt sind, sagt jeweils LSTROW.chosen.

extrn '__imp_CompareStringOrdinal' as CompareStringOrdinal:qword
extrn '__imp_GetTickCount' as GetTickCount:qword

LST_ROW   = 28                                   ; Höhe einer Zeile
LST_FRAME = 2                                    ; Abstand der Zeilen zum Rand
LST_INSET = 10                                   ; Abstand des Texts zu den Seiten
LST_CACHE = 64                                   ; so viele Zeilen behalten ihr Layout, Zweierpotenz
LST_FIRST = 16                                   ; anfänglicher Platz, wächst durch Verdoppeln
LST_MAX   = 1 shl 22                             ; Einträge, die Höhe aller zusammen passt dann in 27 Bit
LST_TYPED = 32                                   ; Zeichen beim Suchen durch Tippen
LST_PAUSE = 1000                                 ; ms, danach beginnt eine neue Suche

; Eingaben des Benutzers, siehe lst_Act
LST_CLICK = 0
LST_MOVE  = 1                                    ; Pfeiltaste und Ähnliches
LST_DRAG  = 2
LST_SPACE = 3

LST_SHIFT = 1
LST_CTRL  = 2

; Wo ein Kontextmenü gewünscht ist, siehe LIST.menu_at
LST_AT_MOUSE = 1
LST_AT_ROW   = 2

; Ein Eintrag. Sein Text folgt direkt dahinter, und auf den zeigt LIST.rows: Wer nur den Text braucht,
; merkt vom Rest nichts.
struct LSTROW
  picture dq ?                                   ; PICDATA oder 0, der Eintrag zählt als Benutzer
  data    dq ?                                   ; gehört dem Programm, siehe ListSetData
  chosen  dd ?                                   ; 1 = gewählt, nur bei Mehrfachauswahl
  cells   dd ?                                   ; Texte hintereinander, einer je Spalte, siehe table.inc
ends

struct LIST
  control      CONTROL
  bar          dq ?                              ; BAR, bei der ComboBox 0
  model        dq ?                              ; LIST mit den Einträgen
  rows         dq ?                              ; Zeiger auf die Texte, davor jeweils ein LSTROW
  capacity     dd ?
  count        dd ?
  top          dd ?                              ; so weit gescrollt, logisch
  hot          dd ?                              ; Zeile unter der Maus oder -1
  wheel        dd ?                              ; Rest des Mausrads
  drop         dd ?                              ; 1 = Liste im Aufklappfenster
  pictures     dd ?                              ; Einträge mit Bild
  multi        dd ?                              ; 1 = Mehrfachauswahl, value ist dann nur der Fokus
  selected     dd ?                              ; gewählte Einträge, nur bei Mehrfachauswahl
  anchor       dd ?                              ; dort beginnt ein Bereich mit Umschalt, -1 = noch nirgends
  low          dd ?                              ; alle gewählten liegen von low bis high, wenn es welche gibt
  high         dd ?
  changed      dd ?                              ; Zeilen, die seit der letzten Meldung an Screenreader anders
  changed_row  dd ?                              ; sind, und die letzte davon, siehe news.inc
  click_time   dd ?
  click_row    dd ?
  typed_time   dd ?
  typed_count  dd ?
  typed        rw LST_TYPED
  keys         rq LST_CACHE                      ; Text, zu dem das Layout gehört
  layouts      rq LST_CACHE
  rasters      rq LST_CACHE                      ; PICRASTER des Bilds oder 0
  popup        dq ?                              ; ComboBox: VIEW des Aufklappfensters oder 0
  inner        dq ?                              ; und die LIST darin
  menu         dd ?                              ; 1 = Kontextmenü meldet sich, siehe lst_AskMenu
  menu_row     dd ?                              ; Zeile der letzten Meldung oder -1
  menu_at      dd ?                              ; dort öffnet MenuShow, LST_AT_..., 0 = unter der Liste
  menu_x       dd ?                              ; Stelle der Maus in Pixeln der View
  menu_y       dd ?
ends

; --- Öffentlich ---

; Liste, aus der der Benutzer einen Eintrag wählt. ControlSetValue und ControlGetValue sind seine Nummer
; ab 0, -1 = keiner; ControlGetText liefert seinen Text. Wählt der Benutzer, kommt AUI::#Event_Change,
; bei Doppelklick und Eingabetaste AUI::#Event_Click. Tippen springt zum nächsten passenden Eintrag.
; Ausgabe: Handle, bei Fehler 0
api ListCreate:i uses rbx rsi, view:i, x:l, y:l, width:l, height:l
  fastcall ctl_Create,addr lst_class,[view],[x],[y],[width],[height],0,0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall wgt_Get,rsi
  mov    rbx,rax
  fastcall lst_Start,rbx
  test   eax,eax
  jz     .no_bar
  mov    rax,rsi
  ret
.no_bar:
  fastcall obj_Free,rsi
  xor    eax,eax
.failed:
  ret
endp

; Hängt einen Eintrag an eine Liste, ComboBox oder Tabelle an, höchstens 4.194.304. Bei einer Tabelle trennt
; Chr(10) die Spalten.
; Ausgabe: Zahl der Einträge danach, bei Fehler 0
api ListAdd:l, list:i, text:s
  fastcall ctl_Get,[list],CTL_LIST
  test   rax,rax
  jz     .failed
  fastcall lst_Insert,rax,[rax+LIST.count],[text]
.failed:
  ret
endp

; Fügt einen Eintrag vor einem anderen ein. Der gewählte bleibt gewählt, auch wenn sich seine Nummer
; ändert.
; Eingabe: index = Nummer des neuen Eintrags, von 0 bis zur Zahl der Einträge
; Ausgabe: Zahl der Einträge danach, bei Fehler 0
api ListInsert:l uses rbx, list:i, index:l, text:s
  fastcall ctl_Get,[list],CTL_LIST
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    edx,[index]
  cmp    edx,[rbx+LIST.count]
  ja     .index
  fastcall lst_Insert,rbx,edx,[text]
  ret
.index:
  fastcall core_Fail,AUI_ERROR_INVALID_INDEX
.failed:
  ret
endp

; Entfernt einen Eintrag. War er gewählt, ist er es danach nicht mehr. Ein Ereignis gibt es dafür nicht.
; Ausgabe: 1, bei Fehler 0
api ListRemove:l uses rbx rsi rdi, list:i, index:l
  fastcall lst_Row,[list],[index]
  test   rax,rax
  jz     .failed
  mov    rbx,rdx
  mov    rcx,[rax]
  mov    rdi,rax
  lea    rsi,[rax+8]
  mov    [list],rcx
  mov    eax,[rcx-sizeof.LSTROW+LSTROW.chosen]
  sub    [rbx+LIST.selected],eax
  cmp    [rcx-sizeof.LSTROW+LSTROW.picture],0
  je     .no_picture
  fastcall lst_CountPicture,rbx,-1
.no_picture:
  fastcall lst_Drop,rbx,[list]
  fastcall lst_FreeRow,[list]
  dec    [rbx+LIST.count]
  mov    ecx,[rbx+LIST.count]
  sub    ecx,[index]
  rep    movsq
  mov    eax,[index]                             ; low und high dürfen danach zu weit sein, nie zu eng
  cmp    [rbx+LIST.low],eax
  jle    .low
  dec    [rbx+LIST.low]
.low:
  cmp    [rbx+LIST.high],eax
  jl     .high
  dec    [rbx+LIST.high]
.high:
  fastcall lst_Without,[rbx+LIST.anchor],eax
  mov    [rbx+LIST.anchor],eax
  fastcall lst_Without,[rbx+LIST.menu_row],[index]
  mov    [rbx+LIST.menu_row],eax
  fastcall lst_Without,[rbx+CONTROL.value],[index]
  mov    [rbx+CONTROL.value],eax
  fastcall lst_Changed,rbx,[index]
  mov    eax,1
.failed:
  ret
endp

; Entfernt alle Einträge.
; Ausgabe: 1, bei Fehler 0
api ListClear:l uses rbx, list:i
  fastcall ctl_Get,[list],CTL_LIST
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall lst_FreeRows,rbx
  mov    [rbx+CONTROL.value],-1
  mov    [rbx+LIST.anchor],-1
  mov    [rbx+LIST.menu_row],-1
  fastcall lst_Changed,rbx,0
  mov    eax,1
.failed:
  ret
endp

; Ausgabe: Zahl der Einträge, bei Fehler 0
api ListCount:l, list:i
  fastcall ctl_Get,[list],CTL_LIST
  test   rax,rax
  jz     .failed
  mov    eax,[rax+LIST.count]
.failed:
  ret
endp

; Ändert den Text eines Eintrags, bei einer Tabelle die ganze Zeile. Sein Bild, sein Datenwert und die Auswahl
; bleiben. Scheitert es, bleibt der alte.
; Ausgabe: 1, bei Fehler 0
api ListSetText:l uses rbx, list:i, index:l, text:s
  fastcall lst_Row,[list],[index]
  test   rax,rax
  jz     .failed
  mov    rbx,rdx
  fastcall lst_NewRow,rbx,[text]
  test   rax,rax
  jz     .failed
  fastcall lst_Replace,rbx,[index],rax
  mov    eax,1
.failed:
  ret
endp

; Merkt sich zu einem Eintrag eine beliebige Zahl, zum Beispiel einen Zeiger oder die Nummer eines Datensatzes.
; Sie bleibt bei ihm, auch wenn eine Tabelle sortiert wird oder andere Einträge kommen und gehen.
; Ausgabe: 1, bei Fehler 0
api ListSetData:l, list:i, index:l, value:i
  fastcall lst_Row,[list],[index]
  test   rax,rax
  jz     .failed
  mov    rax,[rax]
  mov    rcx,[value]
  mov    [rax-sizeof.LSTROW+LSTROW.data],rcx
  mov    eax,1
.failed:
  ret
endp

; Ausgabe: Zahl von ListSetData(), ohne sie und bei Fehler 0
api ListGetData:i, list:i, index:l
  fastcall lst_Row,[list],[index]
  test   rax,rax
  jz     .failed
  mov    rax,[rax]
  mov    rax,[rax-sizeof.LSTROW+LSTROW.data]
.failed:
  ret
endp

; Gibt einem Eintrag ein kleines Bild vor dem Text, auch in einer ComboBox. Sobald ein Eintrag eines
; hat, rücken alle Texte so weit ein, dass sie untereinander stehen. Formen mit der Farbe currentColor
; bekommen die Textfarbe. Das Bild darf danach mit ObjectFree() freigegeben werden.
; Eingabe: picture = Handle von PictureLoad(), PictureFromImage(), AUISvg::Load() oder AUISvg::Parse(), 0 = keins
; Ausgabe: 1, bei Fehler 0
api ListSetPicture:l uses rbx rsi rdi, list:i, index:l, picture:i
  fastcall lst_Row,[list],[index]
  test   rax,rax
  jz     .failed
  mov    rbx,rdx
  mov    rsi,[rax]
  xor    edi,edi
  cmp    [picture],0
  je     .set
  fastcall pic_Get,[picture]
  mov    rdi,rax
  test   rax,rax
  jz     .failed
  inc    [rdi+PICDATA.users]
.set:
  mov    rcx,[rsi-sizeof.LSTROW+LSTROW.picture]
  mov    [rsi-sizeof.LSTROW+LSTROW.picture],rdi
  xor    eax,eax
  test   rdi,rdi
  setnz  al
  xor    edx,edx
  test   rcx,rcx
  setnz  dl
  sub    eax,edx
  mov    dword [picture],eax
  fastcall pic_Release,rcx
  fastcall lst_CountPicture,rbx,dword [picture]
  fastcall lst_Drop,rbx,rsi
  fastcall lst_Changed,rbx,[index]
  mov    eax,1
.failed:
  ret
endp

; Lässt den Benutzer mehrere Einträge einer Liste wählen: mit Strg und Umschalt, Maus, Pfeiltasten und
; Leertaste, wie in Windows. ControlGetValue ist dann der Eintrag, auf dem die Tastatur steht, auch wenn er
; nicht gewählt ist; ControlSetValue wählt nur diesen einen. AUI::#Event_Change kommt, wenn sich die
; Auswahl ändert.
; Eingabe: on = 1 oder 0. Beim Ausschalten bleibt höchstens ein Eintrag gewählt. Eine ComboBox kann das nicht.
; Ausgabe: 1, bei Fehler 0
api ListSetMultiSelect:l uses rbx rsi, list:i, on:l
  fastcall ctl_Get,[list],CTL_LIST
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall cmb_Is,rbx
  test   eax,eax
  jnz    .wrong_type
  xor    ecx,ecx
  cmp    [on],0
  setne  cl
  cmp    ecx,[rbx+LIST.multi]
  je     .done
  mov    esi,[rbx+CONTROL.value]
  test   ecx,ecx
  jz     .off
  mov    [rbx+LIST.multi],ecx
  mov    [rbx+LIST.anchor],esi
  fastcall lst_Range,rbx,esi,esi
  jmp    .redraw
.off:
  test   esi,esi                                 ; der mit der Tastatur, wenn er gewählt ist, sonst der erste
  js     .first
  fastcall lst_IsChosen,rbx,esi
  test   eax,eax
  jnz    .keep
.first:
  fastcall lst_NextChosen,rbx,-1
  mov    esi,eax
.keep:
  fastcall lst_Range,rbx,-1,-1
  mov    [rbx+LIST.multi],0
  mov    [rbx+CONTROL.value],esi
.redraw:
  fastcall lst_Told,rbx
.done:
  mov    eax,1
  ret
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; Wählt einen Eintrag oder wählt ihn ab. Die übrigen bleiben, wie sie sind, wenn die Liste mehrere erlaubt.
; Sonst ist höchstens einer gewählt, wie mit ControlSetValue. Ein Ereignis gibt es dafür nicht.
; Eingabe: index = Nummer, -1 = alle, ohne Mehrfachauswahl nur zum Abwählen; selected = 1 oder 0
; Ausgabe: 1, bei Fehler 0
api ListSelect:l uses rbx, list:i, index:l, selected:l
  fastcall ctl_Get,[list],CTL_LIST
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  xor    ecx,ecx
  cmp    [selected],0
  setne  cl
  mov    [selected],ecx
  mov    edx,[index]
  cmp    edx,-1
  je     .all
  cmp    edx,[rbx+LIST.count]
  jae    .index
  cmp    [rbx+LIST.multi],0
  je     .single
  fastcall lst_Mark,rbx,edx,[selected]
  jmp    .told
.single:
  test   ecx,ecx
  jnz    .select
  cmp    edx,[rbx+CONTROL.value]
  jne    .done
  mov    edx,-1
.select:
  fastcall lst_Select,rbx,edx
  jmp    .done
.all:
  cmp    [rbx+LIST.multi],0
  je     .none
  mov    r8d,edx
  test   ecx,ecx
  jz     .range
  mov    r8d,[rbx+LIST.count]
  dec    r8d
  js     .done
  xor    edx,edx
.range:
  fastcall lst_Range,rbx,edx,r8d
.told:
  test   eax,eax
  jz     .done
  fastcall lst_Told,rbx
  jmp    .done
.none:                                           ; alle auf einmal kann eine einfache Liste nur abwählen
  test   ecx,ecx
  jz     .select
.index:
  fastcall core_Fail,AUI_ERROR_INVALID_INDEX
.failed:
  xor    eax,eax
  ret
.done:
  mov    eax,1
  ret
endp

; Ausgabe: 1, wenn der Eintrag gewählt ist, sonst 0, auch bei Fehler
api ListIsSelected:l, list:i, index:l
  fastcall lst_Row,[list],[index]
  test   rax,rax
  jz     .failed
  fastcall lst_IsChosen,rdx,[index]
.failed:
  ret
endp

; Ausgabe: Zahl der gewählten Einträge, bei Fehler 0
api ListSelectedCount:l, list:i
  fastcall ctl_Get,[list],CTL_LIST
  test   rax,rax
  jz     .failed
  mov    rcx,rax
  mov    eax,[rcx+LIST.selected]
  cmp    [rcx+LIST.multi],0
  jne    .failed
  xor    eax,eax
  cmp    [rcx+CONTROL.value],0
  setge  al
.failed:
  ret
endp

; Geht die gewählten Einträge von oben nach unten durch: mit after = -1 beginnen, danach das letzte
; Ergebnis übergeben.
; Ausgabe: Nummer des nächsten gewählten Eintrags nach after, -1 = keiner mehr oder Fehler
api ListNextSelected:l, list:i, after:l
  fastcall ctl_Get,[list],CTL_LIST
  test   rax,rax
  jz     .failed
  fastcall lst_NextChosen,rax,[after]
  ret
.failed:
  mov    eax,-1
  ret
endp

; Meldet, wenn der Benutzer ein Kontextmenü für eine Liste oder Tabelle will (on <> 0): mit der rechten Maustaste, der
; Menütaste oder Umschalt+F10. Dann kommt #Event_Menu, EventData() ist die Liste, und ListMenuRow nennt die Zeile. Der
; Rechtsklick wählt sie wie ein Klick; ist sie bei Mehrfachauswahl schon gewählt, bleibt die Auswahl. MenuShow mit der
; Liste öffnet danach einmal an der Maus, bei der Tastatur unter der Zeile. Am Anfang ist es aus, dann bekommt das Fenster
; des Programms #WM_CONTEXTMENU. Eine ComboBox kann das nicht.
; Ausgabe: 1, bei Fehler 0
api ListEnableMenu:l uses rbx, list:i, on:l
  fastcall ctl_Get,[list],CTL_LIST
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall cmb_Is,rbx
  test   eax,eax
  jnz    .wrong_type
  xor    ecx,ecx
  mov    [rbx+LIST.menu_at],ecx
  cmp    [on],0
  setne  cl
  mov    [rbx+LIST.menu],ecx
  mov    eax,1
  ret
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; Nennt die Zeile, für die der Benutzer zuletzt ein Kontextmenü wollte, siehe ListEnableMenu. Kommen Zeilen dazu, fallen
; welche weg oder sortiert er eine Tabelle, ist es weiter dieselbe Zeile mit ihrer neuen Nummer.
; Ausgabe: Nummer ab 0, -1 = freie Fläche unter den Zeilen, Zeile entfernt, noch keine Meldung oder Fehler
api ListMenuRow:l uses rbx, list:i
  fastcall ctl_Get,[list],CTL_LIST
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall cmb_Is,rbx
  test   eax,eax
  jnz    .wrong_type
  mov    eax,[rbx+LIST.menu_row]
  ret
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  mov    eax,-1
  ret
endp

; Tauscht den Block eines Eintrags aus. Bild, Datenwert und Auswahl ziehen um.
; Eingabe: index = vorhandener Eintrag, text = Text in einem Block von lst_NewRow oder tbl_NewRow
; Zerstört: flüchtige Register
func lst_Replace uses rbx rdi, list:i, index:l, text:i
  mov    rbx,[list]
  mov    rax,[rbx+LIST.rows]
  mov    rdi,[rax+rdx*8]
  mov    [rax+rdx*8],r8
  movups xmm0,dqword [rdi-sizeof.LSTROW]
  movups dqword [r8-sizeof.LSTROW],xmm0
  mov    ecx,[rdi-sizeof.LSTROW+LSTROW.chosen]
  mov    [r8-sizeof.LSTROW+LSTROW.chosen],ecx
  mov    [rdi-sizeof.LSTROW+LSTROW.picture],0
  fastcall lst_Drop,rbx,rdi
  fastcall lst_FreeRow,rdi
  fastcall lst_Changed,rbx,[index]
  ret
endp
assert LSTROW.picture = 0 & LSTROW.data = 8

; Legt den Block für einen Eintrag an: LSTROW und dahinter der Text, 0 zählt als leer. Bei einer Tabelle wird
; er in Spalten geteilt.
; Ausgabe: rax = Zeiger auf den Text, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func lst_NewRow uses rsi rdi, list:i, text:s
  mov    rsi,[text]
  lea    rax,[txt_empty]
  test   rsi,rsi
  cmovz  rsi,rax
  invoke lstrlenW,rsi
  lea    rdi,[rax*2+2]
  lea    rcx,[rdi+sizeof.LSTROW]
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  add    rax,sizeof.LSTROW
  mov    rcx,rdi
  mov    rdi,rax
  rep    movsb
  mov    rcx,[list]
  mov    rcx,[rcx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_TABLE
  jz     .failed
  fastcall tbl_Split,rax
.failed:
  ret
endp

; Gibt einen Eintrag samt Bild frei. Zerstört: flüchtige Register
func lst_FreeRow, text:i
  fastcall pic_Release,[rcx-sizeof.LSTROW+LSTROW.picture]
  mov    rcx,[text]
  sub    rcx,sizeof.LSTROW
  fastcall mem_Free,rcx
  ret
endp

; Ein Bild kam oder ging. Beim ersten und nach dem letzten ändert sich der Platz für die Texte.
; Eingabe: change = 1, 0 oder -1, zerstört: flüchtige Register
func lst_CountPicture uses rbx, list:i, change:l
  mov    rbx,[list]
  mov    ecx,[rbx+LIST.pictures]
  mov    eax,[change]
  add    eax,ecx
  mov    [rbx+LIST.pictures],eax
  test   ecx,ecx
  setz   cl
  test   eax,eax
  setz   al
  cmp    al,cl
  je     .done
  fastcall lst_Flush,rbx
  fastcall wgt_Invalidate,rbx
.done:
  ret
endp

; Nummer einer Zeile, nachdem eine andere entfernt wurde. Ausgabe: eax = -1, wenn es sie selbst war
; Zerstört: nichts weiter
func lst_Without, row:l, removed:l
  mov    eax,ecx
  cmp    ecx,edx
  jl     .done
  dec    eax
  cmp    ecx,edx
  jg     .done
  mov    eax,-1
.done:
  ret
endp

; Nur für das Modul AUI, das daraus ListGetText() macht: Zeiger gehen nicht nach außen.
; Ausgabe: Text, gültig bis zur nächsten Änderung, bei Fehler 0
api ListTextPointer:i, list:i, index:l
  fastcall lst_Row,[list],[index]
  test   rax,rax
  jz     .failed
  mov    rax,[rax]
.failed:
  ret
endp

; --- Einträge ---

; Prüft Handle und Nummer.
; Ausgabe: rax = Adresse des Zeigers auf den Text, bei Fehler 0 mit Fehlercode, rdx = LIST
; Zerstört: flüchtige Register
func lst_Row, list:i, index:l
  fastcall ctl_Get,[list],CTL_LIST
  mov    rdx,rax
  test   rax,rax
  jz     .failed
  mov    ecx,[index]
  cmp    ecx,[rdx+LIST.count]
  jae    .index
  mov    rax,[rdx+LIST.rows]
  lea    rax,[rax+rcx*8]
  ret
.index:
  fastcall core_Fail,AUI_ERROR_INVALID_INDEX
.failed:
  ret
endp

; Kopiert einen Text, 0 zählt als leer.
; Ausgabe: rax = Block, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func lst_Copy uses rsi rdi, text:s
  mov    rsi,[text]
  lea    rax,[txt_empty]
  test   rsi,rsi
  cmovz  rsi,rax
  invoke lstrlenW,rsi
  lea    rdi,[rax*2+2]
  fastcall mem_Alloc,rdi
  test   rax,rax
  jz     .failed
  mov    rcx,rdi
  mov    rdi,rax
  rep    movsb
.failed:
  ret
endp

; Eingabe: index = 0 bis LIST.count
; Ausgabe: eax = Zahl der Einträge danach, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func lst_Insert uses rbx rsi rdi, list:i, index:l, text:s
  mov    rbx,[list]
  mov    eax,[rbx+LIST.count]
  cmp    eax,LST_MAX
  jae    .full
  cmp    eax,[rbx+LIST.capacity]
  jb     .has_room
  mov    esi,LST_FIRST                           ; Platz verdoppeln
  add    eax,eax
  cmovnz esi,eax
  lea    rcx,[rsi*8]
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  mov    [rbx+LIST.capacity],esi
  mov    rsi,[rbx+LIST.rows]
  mov    [rbx+LIST.rows],rax
  mov    rdi,rax
  mov    ecx,[rbx+LIST.count]
  mov    rdx,rsi
  rep    movsq
  fastcall mem_Free,rdx
.has_room:
  fastcall lst_NewRow,rbx,[text]
  test   rax,rax
  jz     .failed
  mov    r8,rax
  mov    rdx,[rbx+LIST.rows]
  mov    ecx,[rbx+LIST.count]
  mov    eax,[index]
  sub    ecx,eax
  lea    rdi,[rdx+rax*8]                         ; die folgenden um eins nach hinten, von hinten her
  jz     .store
.shift:
  mov    r9,[rdi+rcx*8-8]
  mov    [rdi+rcx*8],r9
  dec    ecx
  jnz    .shift
.store:
  mov    [rdi],r8
  inc    [rbx+LIST.count]
  macro lst_after member                         ; Zeilen dahinter rücken um eins weiter, -1 bleibt
  { xor    ecx,ecx
    cmp    [rbx+member],eax
    setge  cl
    add    [rbx+member],ecx }
  lst_after CONTROL.value
  lst_after LIST.anchor
  lst_after LIST.menu_row
  lst_after LIST.low
  lst_after LIST.high
  purge lst_after
  fastcall lst_Changed,rbx,[index]
  mov    eax,[rbx+LIST.count]
  ret
.full:
  fastcall core_Fail,AUI_ERROR_OUT_OF_MEMORY
.failed:
  xor    eax,eax
  ret
endp

; Zahl oder Texte der Einträge sind anders. Neu gezeichnet wird nur, was zu sehen ist.
; Eingabe: row = erster geänderter Eintrag, zerstört: flüchtige Register
func lst_Changed uses rbx, list:i, row:l
  mov    rbx,[list]
  mov    eax,[rbx+LIST.count]
  dec    eax
  mov    [rbx+CONTROL.maximum],eax
  mov    [rbx+LIST.click_row],-1
  cmp    [rbx+LIST.changed],0                    ; changed_row stimmt vielleicht nicht mehr
  je     .numbered
  mov    [rbx+LIST.changed],2
.numbered:
  fastcall acc_Note,rbx,ACC_NEW_CHILDREN
  fastcall cmb_Is,rbx
  test   eax,eax
  jz     .list
  fastcall cmb_Close,rbx                         ; beim nächsten Aufklappen stimmt alles wieder
  fastcall wgt_Invalidate,rbx
  ret
.list:
  fastcall lst_Page,rbx
  add    eax,[rbx+LIST.top]
  imul   ecx,[row],LST_ROW
  cmp    ecx,eax
  jge    .update
  mov    [rbx+LIST.hot],-1
  fastcall wgt_Invalidate,rbx
.update:
  fastcall lst_Update,rbx
  ret
endp

; Gibt alle Einträge und ihren Platz frei. Zerstört: flüchtige Register
func lst_FreeRows uses rbx rsi, list:i
  mov    rbx,[list]
  fastcall lst_Flush,rbx
  mov    esi,[rbx+LIST.count]
.next:
  dec    esi
  js     .freed
  mov    rax,[rbx+LIST.rows]
  mov    rcx,[rax+rsi*8]
  cmp    [rbx+LIST.pictures],0                   ; spart bei 100.000 Einträgen ohne Bild jedes Mal einen Aufruf
  jne    .pictures
  sub    rcx,sizeof.LSTROW
  fastcall mem_Free,rcx
  jmp    .next
.pictures:
  fastcall lst_FreeRow,rcx
  jmp    .next
.freed:
  fastcall mem_Free,[rbx+LIST.rows]
  mov    [rbx+LIST.rows],0
  mov    [rbx+LIST.count],0
  mov    [rbx+LIST.capacity],0
  mov    [rbx+LIST.selected],0
  mov    [rbx+LIST.pictures],0
  ret
endp

; Von ctl_Free aufgerufen. Zerstört: flüchtige Register
func lst_Free uses rbx, list:i
  mov    rbx,[list]
  fastcall cmb_Free,rbx
  mov    rcx,[rbx+LIST.bar]
  mov    [rbx+LIST.bar],0
  fastcall bar_Free,rcx
  fastcall lst_FreeRows,rbx
  ret
endp

; Bereitet eine frisch angelegte Liste vor.
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func lst_Start uses rbx, list:i
  mov    rbx,[list]
  mov    [rbx+LIST.model],rbx
  fastcall lst_Reset,rbx
  fastcall bar_Create,rbx,0
  mov    [rbx+LIST.bar],rax
  test   rax,rax
  jz     .failed
  fastcall bar_Place,rax,0,0
  mov    eax,1
.failed:
  ret
endp

; Setzt die Werte einer leeren Liste. Zerstört: nichts weiter
func lst_Reset, list:i
  mov    [rcx+CONTROL.value],-1
  mov    [rcx+CONTROL.minimum],-1
  mov    [rcx+CONTROL.maximum],-1
  mov    [rcx+LIST.hot],-1
  mov    [rcx+LIST.click_row],-1
  mov    [rcx+LIST.anchor],-1
  mov    [rcx+LIST.menu_row],-1
  ret
endp

; --- Was gewählt ist ---

; Ist eine Zeile gewählt? Eingabe: row = vorhandene Zeile, Ausgabe: eax = 1 oder 0, zerstört: rdx, r8
func lst_IsChosen, list:i, row:l
  cmp    [rcx+LIST.multi],0
  jne    .multi
  xor    eax,eax
  cmp    edx,[rcx+CONTROL.value]
  sete   al
  ret
.multi:
  mov    edx,edx
  mov    r8,[rcx+LIST.rows]
  mov    r8,[r8+rdx*8]
  mov    eax,[r8-sizeof.LSTROW+LSTROW.chosen]
  ret
endp

; Sucht die nächste gewählte Zeile. Eingabe: after = -1 für die erste
; Ausgabe: eax = Nummer oder -1, zerstört: rcx, rdx, r8, r9
func lst_NextChosen, list:i, after:l
  mov    eax,[rcx+CONTROL.value]
  cmp    [rcx+LIST.multi],0
  jne    .multi
  cmp    eax,edx
  jg     .done
  jmp    .none
.multi:
  cmp    [rcx+LIST.selected],0
  je     .none
  cmp    edx,LST_MAX                             ; sonst liefe die Zahl über
  jge    .none
  lea    eax,[rdx+1]
  cmp    eax,[rcx+LIST.low]
  cmovl  eax,[rcx+LIST.low]
  mov    r8,[rcx+LIST.rows]
.next:
  cmp    eax,[rcx+LIST.high]
  jg     .none
  mov    r9,[r8+rax*8]
  cmp    [r9-sizeof.LSTROW+LSTROW.chosen],0
  jne    .done
  inc    eax
  jmp    .next
.none:
  mov    eax,-1
.done:
  ret
endp

; Wählt eine Zeile oder wählt sie ab, nur bei Mehrfachauswahl. low und high umschließen immer alle gewählten,
; so muss nie die ganze Liste durchsucht werden.
; Eingabe: on = 1 oder 0, Ausgabe: eax = 1, wenn sich etwas geändert hat, sonst 0
; Zerstört: rdx, r8, r9
func lst_Mark, list:i, row:l, on:l
  mov    edx,edx
  mov    r9,[rcx+LIST.rows]
  mov    r9,[r9+rdx*8]
  xor    eax,eax
  cmp    [r9-sizeof.LSTROW+LSTROW.chosen],r8d
  je     .done
  mov    [r9-sizeof.LSTROW+LSTROW.chosen],r8d
  mov    [rcx+LIST.changed_row],edx
  inc    [rcx+LIST.changed]
  test   r8d,r8d
  jz     .off
  inc    [rcx+LIST.selected]
  cmp    [rcx+LIST.selected],1
  jne    .widen
  mov    [rcx+LIST.low],edx
  mov    [rcx+LIST.high],edx
.widen:
  cmp    edx,[rcx+LIST.low]
  jge    .low
  mov    [rcx+LIST.low],edx
.low:
  cmp    edx,[rcx+LIST.high]
  jle    .high
  mov    [rcx+LIST.high],edx
.high:
  mov    eax,1
  ret
.off:
  dec    [rcx+LIST.selected]
  mov    eax,1
.done:
  ret
endp

; Wählt genau einen Bereich und sonst nichts, nur bei Mehrfachauswahl.
; Eingabe: first, last = in beliebiger Reihenfolge, beide -1 = nichts
; Ausgabe: eax = 1, wenn sich etwas geändert hat, sonst 0, zerstört: flüchtige Register
func lst_Range uses rbx rsi rdi r12 r13, list:i, first:l, last:l
  mov    rbx,[list]
  mov    esi,[first]
  mov    edi,[last]
  cmp    esi,edi
  jle    .ordered
  xchg   esi,edi
.ordered:
  mov    r13d,[rbx+LIST.changed]
  cmp    [rbx+LIST.selected],0
  je     .select
  mov    r12d,[rbx+LIST.low]
.clear:
  cmp    r12d,[rbx+LIST.high]
  jg     .select
  cmp    r12d,esi
  jl     .off
  cmp    r12d,edi
  jle    .keep
.off:
  fastcall lst_Mark,rbx,r12d,0
.keep:
  inc    r12d
  jmp    .clear
.select:
  mov    r12d,esi
  test   esi,esi
  js     .done
  mov    [rbx+LIST.low],esi
  mov    [rbx+LIST.high],edi
.next:
  fastcall lst_Mark,rbx,r12d,1
  inc    r12d
  cmp    r12d,edi
  jle    .next
.done:
  xor    eax,eax
  cmp    r13d,[rbx+LIST.changed]
  setne  al
  ret
endp

; Die Auswahl ist anders. Zerstört: flüchtige Register
func lst_Told, list:i
  fastcall wgt_Invalidate,[list]
  fastcall acc_NoteValue,[list]
  ret
endp

; --- Lage und Scrollen ---

; Höhe der Kopfzeile. Ausgabe: eax = logisch, 0 bei Listen, zerstört: rdx
func lst_Head, list:i
  mov    rdx,[rcx+OBJECT.class]
  xor    eax,eax
  test   [rdx+CTLCLASS.caps],CTL_TABLE
  mov    edx,TBL_HEAD
  cmovnz eax,edx
  ret
endp

; Höhe, in der Zeilen zu sehen sind. Ausgabe: eax = logisch, mindestens 0, zerstört: rdx
func lst_Page, list:i
  lea    rdx,[cmb_class]                         ; eine ComboBox blättert wie ihr Aufklappfenster
  mov    eax,CMB_ROWS*LST_ROW
  cmp    [rcx+OBJECT.class],rdx
  je     .done
  fastcall lst_Head,rcx
  mov    rcx,[list]
  neg    eax
  jz     .height
  mov    rdx,[rcx+TABLE.across]                  ; die waagerechte Leiste schließt unten bündig ab
  test   rdx,rdx
  jz     .height
  test   [rdx+WIDGET.flags],WGT_VISIBLE
  jz     .height
  sub    eax,BAR_WIDTH-LST_FRAME
.height:
  add    eax,[rcx+WIDGET.height]
  sub    eax,2*LST_FRAME
  jns    .done
  xor    eax,eax
.done:
  ret
endp

; Größte Stelle. Ausgabe: eax, zerstört: rcx, rdx
func lst_Most, list:i
  fastcall lst_Page,[list]
  mov    rcx,[list]
  mov    rcx,[rcx+LIST.model]
  imul   edx,[rcx+LIST.count],LST_ROW
  sub    edx,eax
  mov    eax,0
  cmovns eax,edx
  ret
endp

; Begrenzt die Stelle und stellt die Leiste ein. Kommt oder geht sie, ändert sich der Platz für die Texte.
; Zerstört: flüchtige Register
func lst_Update uses rbx rsi, list:i
  mov    rbx,[list]
  cmp    [rbx+LIST.bar],0
  je     .done
  fastcall lst_Head,rbx
  test   eax,eax
  jz     .no_table
  fastcall tbl_Update,rbx
.no_table:
  fastcall lst_Most,rbx
  cmp    [rbx+LIST.top],eax
  jle    .bar
  mov    [rbx+LIST.top],eax
  fastcall wgt_Invalidate,rbx
.bar:
  fastcall bar_Shown,[rbx+LIST.bar]
  mov    esi,eax
  fastcall lst_Page,rbx
  mov    rcx,[rbx+LIST.model]
  imul   edx,[rcx+LIST.count],LST_ROW
  fastcall bar_Set,[rbx+LIST.bar],edx,eax,[rbx+LIST.top]
  fastcall bar_Shown,[rbx+LIST.bar]
  cmp    eax,esi
  je     .done
  fastcall lst_Flush,rbx
  fastcall wgt_Invalidate,rbx
.done:
  ret
endp

; Scrollt an eine Stelle. Eingabe: value mit 64 Bit, damit beim Rechnen nichts überläuft
; Ausgabe: eax = 1, wenn sich etwas bewegt hat, zerstört: flüchtige Register
func lst_ScrollTo uses rbx, list:i, value:i
  mov    rbx,[list]
  fastcall lst_Most,rbx
  mov    ecx,eax
  mov    rax,[value]
  cmp    rax,rcx
  cmovg  rax,rcx
  xor    ecx,ecx
  test   rax,rax
  cmovs  rax,rcx
  cmp    eax,[rbx+LIST.top]
  je     .same
  mov    [rbx+LIST.top],eax
  fastcall lst_Update,rbx
  fastcall wgt_Invalidate,rbx
  fastcall win_Rehover,[rbx+WIDGET.view]
  mov    eax,1
  ret
.same:
  xor    eax,eax
  ret
endp

; Scrollt, bis eine Zeile ganz zu sehen ist. Eingabe: row, -1 ist erlaubt, zerstört: flüchtige Register
func lst_Reveal uses rbx, list:i, row:l
  mov    rbx,[list]
  cmp    [row],0
  jl     .done
  fastcall lst_Page,rbx
  imul   ecx,[row],LST_ROW                       ; rcx, rdx = obere und untere Kante
  lea    edx,[rcx+LST_ROW]
  sub    edx,eax                                 ; mindestens so weit
  mov    eax,[rbx+LIST.top]
  cmp    eax,edx
  cmovl  eax,edx
  cmp    eax,ecx                                 ; oben geht vor
  cmovg  eax,ecx
  movsxd rdx,eax
  fastcall lst_ScrollTo,rbx,rdx
.done:
  ret
endp

; Obere Kante einer Zeile.
; Ausgabe: eax = Pixel der View, zerstört: flüchtige Register
func lst_Edge, list:i, row:l
  fastcall lst_Head,rcx
  mov    r9,[list]
  movsxd rcx,[row]
  imul   rcx,rcx,LST_ROW
  lea    rcx,[rcx+rax+LST_FRAME]
  movsxd rax,[r9+LIST.top]
  sub    rcx,rax
  mov    rax,[r9+WIDGET.view]
  fastcall win_Scale,rcx,[rax+VIEW.dpi]
  mov    r9,[list]
  add    eax,[r9+WIDGET.rect.top]
  ret
endp

; Zeile an einer Stelle, auch außerhalb des sichtbaren Teils.
; Eingabe: y in Pixeln der View, Ausgabe: eax = Nummer, auch negativ oder zu groß
; Zerstört: flüchtige Register
func lst_At uses rbx rsi, list:i, y:l
  mov    rbx,[list]
  mov    eax,[y]
  sub    eax,[rbx+WIDGET.rect.top]
  cdqe
  imul   rax,rax,WIN_DPI
  mov    rcx,[rbx+WIDGET.view]
  mov    ecx,[rcx+VIEW.dpi]
  cqo
  idiv   rcx
  movsxd rcx,[rbx+LIST.top]
  lea    rsi,[rax+rcx-LST_FRAME]
  fastcall lst_Head,rbx
  sub    rsi,rax
  mov    rax,rsi
  mov    ecx,LST_ROW
  cqo
  idiv   rcx
  mov    esi,eax                                 ; bis auf eine Zeile genau, den Rest entscheiden die
.up:                                             ; gerundeten Kanten
  fastcall lst_Edge,rbx,esi
  cmp    eax,[y]
  jle    .down
  dec    esi
  jmp    .up
.down:
  lea    edx,[rsi+1]
  fastcall lst_Edge,rbx,edx
  cmp    eax,[y]
  jg     .found
  inc    esi
  jmp    .down
.found:
  mov    eax,esi
  ret
endp

; Wie lst_At, aber nur vorhandene Zeilen und nicht unter der Kopfzeile.
; Ausgabe: eax = Nummer oder -1, zerstört: flüchtige Register
func lst_Hit, list:i, y:l
  fastcall lst_Head,[list]
  test   eax,eax
  jz     .row
  fastcall tbl_InHead,[list],[y]
  test   eax,eax
  jnz    .none
.row:
  fastcall lst_At,[list],[y]
  mov    rcx,[list]
  mov    rcx,[rcx+LIST.model]
  mov    edx,-1
  cmp    eax,[rcx+LIST.count]
  cmovae eax,edx
  ret
.none:
  mov    eax,-1
  ret
endp

; --- Auswahl und Eingaben ---

; Das Programm wählt. Eingabe: value wird begrenzt, zerstört: flüchtige Register
func lst_Select uses rbx, list:i, value:l
  mov    rbx,[list]
  fastcall cmb_Close,rbx
  movsxd rdx,[value]
  fastcall ctl_SetValue,rbx,rdx
  cmp    [rbx+LIST.multi],0
  je     .reveal
  mov    eax,[rbx+CONTROL.value]
  mov    [rbx+LIST.anchor],eax
  fastcall lst_Range,rbx,eax,eax
  test   eax,eax
  jz     .reveal
  fastcall lst_Told,rbx
.reveal:
  fastcall lst_Reveal,rbx,[rbx+CONTROL.value]
  ret
endp

; Der Benutzer wählt eine Zeile, wie mit einem einfachen Klick. Im Aufklappfenster ist das nur eine
; Markierung, gültig wird sie erst später.
; Eingabe: row wird begrenzt, zerstört: flüchtige Register
func lst_Choose, list:i, row:l
  fastcall lst_Act,[list],[row],LST_CLICK,0
  ret
endp

; Eine Eingabe des Benutzers gilt einer Zeile. Umschalt wählt den Bereich vom Anker bis dort, Strg ändert
; nur diese eine oder bewegt allein den Fokus. Den Anker setzt jede Eingabe ohne Umschalt, die eine Zeile
; wählt. So machen es Listen in Windows. Ohne Mehrfachauswahl zählt nur die Zeile.
; Eingabe: row wird begrenzt, abwählen kann bei einfacher Auswahl nur das Programm; action = LST_CLICK bis
; LST_SPACE; keys = LST_SHIFT, LST_CTRL
; Zerstört: flüchtige Register
func lst_Act uses rbx rsi rdi r12 r13, list:i, row:l, action:l, keys:l
  mov    rbx,[list]
  mov    esi,[row]
  xor    eax,eax
  test   esi,esi
  cmovs  esi,eax
  cmp    esi,[rbx+CONTROL.maximum]
  cmovg  esi,[rbx+CONTROL.maximum]
  cmp    [rbx+LIST.multi],0
  jne    .multi
  movsxd rdx,esi
  fastcall ctl_SetValue,rbx,rdx
  mov    r12d,eax
  jmp    .reveal

.multi:
  test   esi,esi                                 ; leere Liste
  js     .done
  mov    edi,[rbx+LIST.anchor]                   ; edi = Anker
  test   edi,edi
  jns    .anchored
  mov    edi,[rbx+CONTROL.value]
  test   edi,edi
  cmovs  edi,esi
.anchored:
  mov    r13d,[rbx+LIST.changed]
  mov    ecx,[keys]
  mov    eax,[action]
  cmp    eax,LST_DRAG
  je     .drag
  cmp    eax,LST_CLICK
  jne    .no_add
  cmp    ecx,LST_SHIFT+LST_CTRL
  je     .add
.no_add:
  test   ecx,LST_SHIFT
  jnz    .range
  test   ecx,LST_CTRL
  jz     .plain
  cmp    eax,LST_MOVE
  je     .cursor
  fastcall lst_IsChosen,rbx,esi                  ; umschalten
  xor    eax,1
  fastcall lst_Mark,rbx,esi,eax
  mov    edi,esi
  jmp    .chosen
.plain:
  cmp    eax,LST_SPACE
  je     .also
  mov    edi,esi
.range:
  fastcall lst_Range,rbx,edi,esi
  jmp    .chosen
.drag:                                           ; mit Strg soll der Klick gelten, nicht das Ziehen
  test   ecx,LST_CTRL
  jnz    .done
  jmp    .range
.also:
  fastcall lst_Mark,rbx,esi,1
  jmp    .chosen
.add:                                            ; der Bereich kommt dazu
  mov    r12d,edi
.next:
  fastcall lst_Mark,rbx,r12d,1
  cmp    r12d,esi
  je     .chosen
  setl   al
  movzx  eax,al
  lea    r12d,[r12+rax*2-1]
  jmp    .next
.chosen:
  mov    [rbx+LIST.anchor],edi
.cursor:
  movsxd rdx,esi
  fastcall ctl_SetValue,rbx,rdx
  xor    r12d,r12d
  cmp    r13d,[rbx+LIST.changed]
  je     .reveal
  inc    r12d
  fastcall lst_Told,rbx
.reveal:
  fastcall lst_Reveal,rbx,[rbx+CONTROL.value]
  test   r12d,r12d
  jz     .done
  cmp    [rbx+LIST.drop],0
  jne    .done
  fastcall wgt_Post,rbx,AUI_EVENT_CHANGE
.done:
  ret
endp

; Ausgabe: eax = LST_SHIFT und LST_CTRL, soweit gedrückt, zerstört: flüchtige Register
func lst_Keys uses rbx
  fastcall fld_IsDown,VK_CONTROL
  lea    ebx,[rax*2]
  fastcall fld_IsDown,VK_SHIFT
  or     eax,ebx
  ret
endp

; Der Benutzer will ein Kontextmenü. Danach ist die Zeile gewählt und hat den Fokus. Solange eine Maustaste etwas
; festhält, geschieht nichts. Eingabe: at = LST_AT_..., x, y = Stelle der Maus in Pixeln der View
; Ausgabe: eax = 0: nicht gewünscht, dann bekommt das Programm WM_CONTEXTMENU, sonst 1; zerstört: flüchtige Register
func lst_AskMenu uses rbx rsi, list:i, at:l, x:l, y:l
  mov    rbx,[list]
  cmp    [rbx+LIST.menu],0
  je     .unused
  mov    rax,[rbx+WIDGET.view]
  cmp    [rax+VIEW.capture],0
  jne    .used
  mov    esi,[rbx+CONTROL.value]
  cmp    [at],LST_AT_ROW
  je     .row
  fastcall lst_Head,rbx
  test   eax,eax
  jz     .rows
  fastcall tbl_InHead,rbx,[y]
  test   eax,eax
  jnz    .unused
.rows:
  mov    rsi,[rbx+OBJECT.handle]
  fastcall win_FocusWidget,rbx                   ; dabei kann das Programm die Liste freigeben oder sperren
  fastcall wgt_Get,rsi
  test   rax,rax
  jz     .used
  mov    rbx,rax
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .used
  fastcall win_NoteFocus,[rbx+WIDGET.view],1
  fastcall lst_Hit,rbx,[y]
  mov    esi,eax
  mov    [rbx+LIST.click_row],-1                 ; links, rechts, links ist kein Doppelklick
.row:
  mov    [rbx+LIST.menu_row],esi
  test   esi,esi
  js     .post
  xor    eax,eax
  cmp    [rbx+LIST.multi],0
  je     .pick
  fastcall lst_IsChosen,rbx,esi
.pick:
  mov    r8d,LST_CLICK
  xor    r9d,r9d
  test   eax,eax
  jz     .act
  mov    r8d,LST_MOVE                            ; schon gewählt: Nur der Fokus kommt hierher, die anderen bleiben
  mov    r9d,LST_CTRL
.act:
  fastcall lst_Act,rbx,esi,r8d,r9d
.post:
  mov    eax,[at]
  mov    [rbx+LIST.menu_at],eax
  mov    eax,[x]
  mov    [rbx+LIST.menu_x],eax
  mov    eax,[y]
  mov    [rbx+LIST.menu_y],eax
  fastcall wgt_Post,rbx,AUI_EVENT_MENU
.used:
  mov    eax,1
  ret
.unused:
  xor    eax,eax
  ret
endp

; Obere Kante einer Zeile auf dem Bildschirm, höchstens so weit, wie die Liste reicht: Sie kann weggescrollt sein.
; Eingabe: rect = RECT der Liste, Bildschirmkoordinaten, Ausgabe: eax, zerstört: flüchtige Register
func lst_EdgeIn, list:i, row:l, rect:i
  fastcall lst_Edge,[list],[row]
  mov    rcx,[list]
  mov    rdx,[rect]
  sub    eax,[rcx+WIDGET.rect.top]
  add    eax,[rdx+RECT.top]
  cmp    eax,[rdx+RECT.top]
  cmovl  eax,[rdx+RECT.top]
  cmp    eax,[rdx+RECT.bottom]
  cmovg  eax,[rdx+RECT.bottom]
  ret
endp

; Wo ein gerade gemeldetes Kontextmenü aufklappt. Das gilt einmal, danach wieder unter der ganzen Liste.
; Eingabe: control = beliebiges Control, rect = RECT, Bildschirmkoordinaten
; Ausgabe: eax = 1: rect ist gesetzt, 0 = kein solches; zerstört: flüchtige Register
func lst_MenuAnchor uses rbx rsi, control:i, rect:i
  mov    rbx,[control]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LIST
  jz     .none
  xor    eax,eax
  xchg   eax,[rbx+LIST.menu_at]
  test   eax,eax
  jz     .none
  mov    rsi,[rect]
  cmp    eax,LST_AT_ROW
  je     .row
  mov    eax,[rbx+LIST.menu_x]
  mov    [rsi+RECT.left],eax
  mov    eax,[rbx+LIST.menu_y]
  mov    [rsi+RECT.top],eax
  mov    rax,[rbx+WIDGET.view]
  invoke ClientToScreen,[rax+VIEW.window],rsi
  mov    rax,qword [rsi]
  mov    qword [rsi+RECT.right],rax
  jmp    .set
.row:
  cmp    [rbx+LIST.menu_row],0                   ; inzwischen entfernt, oder es war keine gewählt
  jl     .none
  fastcall pop_Anchor,rbx,rsi
  mov    edx,[rbx+LIST.menu_row]
  inc    edx
  fastcall lst_EdgeIn,rbx,edx,rsi
  mov    [rsi+RECT.bottom],eax
  fastcall lst_EdgeIn,rbx,[rbx+LIST.menu_row],rsi
  mov    [rsi+RECT.top],eax
.set:
  mov    eax,1
  ret
.none:
  xor    eax,eax
  ret
endp
assert LST_SHIFT = 1 & LST_CTRL = 2

; Merkt sich die Zeile unter der Maus. Im Aufklappfenster markiert die Maus sie gleich.
; Eingabe: row = Nummer oder -1, zerstört: flüchtige Register
func lst_SetHot, list:i, row:l
  mov    rcx,[list]
  mov    eax,[row]
  cmp    [rcx+LIST.drop],0
  jne    .mark
  cmp    eax,[rcx+LIST.hot]
  je     .done
  mov    [rcx+LIST.hot],eax
  fastcall wgt_Invalidate,rcx
  ret
.mark:
  test   eax,eax
  js     .done
  movsxd rdx,[row]
  fastcall ctl_SetValue,rcx,rdx                  ; ohne lst_Reveal, sonst liefe die Liste davon
.done:
  ret
endp

; Tasten, die die Auswahl bewegen.
; Eingabe: key = VK_..., Ausgabe: eax = 1, wenn es eine davon war, zerstört: flüchtige Register
func lst_Key uses rbx rsi rdi, list:i, key:i
  mov    rbx,[list]
  mov    esi,[rbx+CONTROL.value]
  fastcall lst_Page,rbx
  xor    edx,edx
  mov    ecx,LST_ROW
  div    ecx
  mov    edi,1                                   ; edi = Zeilen auf einer Seite, eine bleibt stehen
  dec    eax
  cmp    eax,edi
  cmovg  edi,eax
  mov    rcx,[key]
  cmp    rcx,VK_DOWN
  je     .down
  cmp    rcx,VK_UP
  je     .up
  cmp    rcx,VK_NEXT
  je     .page_down
  cmp    rcx,VK_PRIOR
  je     .page_up
  cmp    rcx,VK_HOME
  je     .home
  cmp    rcx,VK_END
  je     .end
  cmp    rcx,'A'
  je     .all
.unused:
  xor    eax,eax
  ret
.all:                                            ; Strg+A, AltGr meldet auch Strg
  cmp    [rbx+LIST.multi],0
  je     .unused
  fastcall lst_Keys
  cmp    eax,LST_CTRL
  jne    .unused
  fastcall fld_IsDown,VK_MENU
  test   eax,eax
  jnz    .unused
  mov    rax,[rbx+LIST.model]
  mov    eax,[rax+LIST.count]
  dec    eax
  js     .used
  fastcall lst_Range,rbx,0,eax
  test   eax,eax
  jz     .used
  fastcall lst_Told,rbx
  fastcall wgt_Post,rbx,AUI_EVENT_CHANGE
  jmp    .used
.down:
  mov    rax,[rbx+LIST.model]                    ; weiter geht es nicht, dann ändert sich auch nichts
  lea    ecx,[rsi+1]
  cmp    ecx,[rax+LIST.count]
  jae    .edge
  inc    esi
  jmp    .choose
.up:
  dec    esi
  cmp    esi,-1
  jne    .choose
.edge:
  cmp    [rbx+LIST.multi],0
  jne    .used
  jmp    .choose
.page_down:
  xor    eax,eax                                 ; ohne Auswahl vom ersten Eintrag aus
  test   esi,esi
  cmovs  esi,eax
  add    esi,edi
  jmp    .choose
.page_up:
  sub    esi,edi
  jmp    .choose
.home:
  xor    esi,esi
  jmp    .choose
.end:
  mov    esi,LST_MAX
.choose:
  mov    rax,[rbx+LIST.model]
  cmp    [rax+LIST.count],0
  je     .used
  fastcall lst_Keys
  fastcall lst_Act,rbx,esi,LST_MOVE,eax
.used:
  mov    eax,1
  ret
endp

; Die Leertaste wählt bei Mehrfachauswahl die Zeile mit dem Fokus. Ohne Strg gehört sie mitten im Tippen zum
; Gesuchten.
; Ausgabe: eax = 1, wenn sie benutzt wurde, zerstört: flüchtige Register
func lst_Space uses rbx rsi, list:i
  mov    rbx,[list]
  cmp    [rbx+LIST.multi],0
  je     .unused
  fastcall lst_Keys
  mov    esi,eax
  test   eax,LST_CTRL
  jnz    .choose
  fastcall lst_IsTyping,rbx
  test   eax,eax
  jnz    .unused
.choose:
  mov    [rbx+LIST.typed_count],0
  fastcall lst_Act,rbx,[rbx+CONTROL.value],LST_SPACE,esi
  mov    eax,1
  ret
.unused:
  xor    eax,eax
  ret
endp

; Ausgabe: eax = 1, wenn gerade ein Eintrag durch Tippen gesucht wird, zerstört: flüchtige Register
func lst_IsTyping uses rbx, list:i
  mov    rbx,[list]
  xor    eax,eax
  cmp    [rbx+LIST.typed_count],0
  je     .done
  invoke GetTickCount
  sub    eax,[rbx+LIST.typed_time]
  cmp    eax,LST_PAUSE
  setbe  al
  movzx  eax,al
.done:
  ret
endp

; Tippen sucht einen Eintrag, der so beginnt. Mehrmals derselbe Buchstabe geht die Einträge damit der
; Reihe nach durch.
; Ausgabe: eax = 1, wenn das Zeichen zur Suche gehört, zerstört: flüchtige Register
func lst_Type uses rbx rsi rdi r12 r13, list:i, char:l
  mov    rbx,[list]
  invoke GetTickCount
  mov    edx,eax
  sub    edx,[rbx+LIST.typed_time]
  mov    [rbx+LIST.typed_time],eax
  cmp    edx,LST_PAUSE
  jbe    .running
  mov    [rbx+LIST.typed_count],0
.running:
  mov    ecx,[rbx+LIST.typed_count]
  mov    eax,[char]
  cmp    eax,' '
  jb     .unused
  jne    .letter
  test   ecx,ecx                                 ; am Anfang ist die Leertaste keine Suche
  jz     .unused
.letter:
  cmp    ecx,LST_TYPED
  jae    .used
  mov    [rbx+rcx*2+LIST.typed],ax
  inc    ecx
  mov    [rbx+LIST.typed_count],ecx
  mov    rsi,[rbx+LIST.model]
  mov    r12d,[rsi+LIST.count]
  test   r12d,r12d
  jz     .used
  mov    edi,[rbx+CONTROL.value]                 ; edi = Zeile, r12d = noch zu prüfen, r13d = Länge
  mov    r13d,ecx
.same:                                           ; lauter gleiche Zeichen?
  cmp    ax,[rbx+rcx*2-2+LIST.typed]
  jne    .check
  dec    ecx
  jnz    .same
  mov    r13d,1
  inc    edi                                     ; dann ab dem nächsten
.check:
  test   edi,edi
  jns    .not_first
  xor    edi,edi
.not_first:
  cmp    edi,[rsi+LIST.count]
  jb     .compare
  xor    edi,edi
.compare:
  mov    rax,[rsi+LIST.rows]
  mov    rcx,[rax+rdi*8]
  xor    edx,edx
.length:                                         ; kürzer als das Getippte?
  cmp    word [rcx+rdx*2],0
  je     .next
  inc    edx
  cmp    edx,r13d
  jb     .length
  invoke CompareStringOrdinal,rcx,r13d,addr rbx+LIST.typed,r13d,1
  cmp    eax,CSTR_EQUAL
  je     .found
.next:
  inc    edi
  dec    r12d
  jnz    .check
  jmp    .used
.found:
  fastcall lst_Choose,rbx,edi
.used:
  mov    eax,1
  ret
.unused:
  xor    eax,eax
  ret
endp

; WGTCLASS.event der Liste, auch im Aufklappfenster
func lst_Event uses rbx rsi, list:i, event:l, a:i, b:i
  mov    rbx,[list]
  mov    eax,[event]
  cmp    eax,WGT_ON_LAYOUT
  je     .layout
  cmp    eax,WGT_ON_STATE
  je     .state
  cmp    eax,WGT_ON_HOVER
  je     .hover
  cmp    eax,WGT_ON_DOWN
  je     .down
  cmp    eax,WGT_ON_MOVE
  je     .move
  cmp    eax,WGT_ON_UP
  je     .up
  cmp    eax,WGT_ON_WHEEL
  je     .wheel
  cmp    eax,WGT_ON_SCROLL
  je     .scroll
  cmp    eax,WGT_ON_KEYDOWN
  je     .key
  cmp    eax,WGT_ON_CHAR
  je     .char
  cmp    eax,WGT_ON_MENU
  je     .menu
  cmp    eax,WGT_ON_MENUKEY
  je     .menu_key
  cmp    eax,WGT_ON_BARLESS
  jne    .unused
  mov    [rbx+LIST.bar],0
.unused:
  xor    eax,eax
  ret

.layout:
  fastcall lst_Flush,rbx
  fastcall bar_Place,[rbx+LIST.bar],0,0
  fastcall lst_Update,rbx
  jmp    .unused
.state:
  fastcall bar_Follow,[rbx+LIST.bar],dword [a]
  test   dword [a],WGT_FOCUSED                   ; mit dem Fokus endet auch das Suchen durch Tippen
  jz     .no_focus
  mov    [rbx+LIST.typed_count],0
.no_focus:
  test   [rbx+WIDGET.flags],WGT_HOVER
  jnz    .unused
  fastcall lst_SetHot,rbx,-1
  jmp    .unused
.hover:
  fastcall lst_Hit,rbx,dword [b]
  fastcall lst_SetHot,rbx,eax
  jmp    .used

.down:
  fastcall drg_Press,rbx,dword [a],dword [b]
  mov    eax,dword [b]
  mov    [rbx+CONTROL.mouse],eax
  fastcall lst_Hit,rbx,eax
  mov    esi,eax
  test   eax,eax
  js     .used
  fastcall lst_Keys
  mov    dword [a],eax
  cmp    [rbx+WIDGET.drags],0                    ; mehrere gewählte Zeilen soll man zusammen ziehen können: Erst das
  je     .act                                    ; Loslassen wählt dann diese eine
  cmp    [rbx+LIST.multi],0
  je     .act
  test   eax,LST_SHIFT
  jnz    .act
  fastcall lst_IsChosen,rbx,esi
  test   eax,eax
  jz     .act
  mov    [drg_late],1
  mov    [drg_late_row],esi
  mov    eax,dword [a]
  mov    [drg_late_keys],eax
  jmp    .acted
.act:
  fastcall lst_Act,rbx,esi,LST_CLICK,dword [a]
.acted:
  cmp    [rbx+LIST.drop],0
  jne    .used
  cmp    [rbx+LIST.multi],0
  je     .counted
  cmp    dword [a],0
  je     .counted
  mov    [rbx+LIST.click_row],-1                 ; mit Strg oder Umschalt sind es zwei einzelne
  jmp    .used
.counted:
  invoke GetMessageTime                          ; zweimal schnell auf dieselbe Zeile?
  mov    [a],rax
  invoke GetDoubleClickTime
  mov    ecx,dword [a]
  mov    edx,ecx
  sub    ecx,[rbx+LIST.click_time]
  mov    [rbx+LIST.click_time],edx
  mov    edx,[rbx+LIST.click_row]
  mov    [rbx+LIST.click_row],esi
  cmp    edx,esi
  jne    .used
  cmp    ecx,eax
  ja     .used
  mov    [rbx+LIST.click_row],-1                 ; ein dritter Klick beginnt von vorn
  jmp    .click
.move:                                           ; Ziehen wählt, über den Rand hinaus scrollt es
  fastcall drg_Pull,rbx,dword [a],dword [b]
  test   eax,eax
  jz     .choose
  cmp    [drg_state],DRG_ASKED
  jne    .used
  mov    [rbx+LIST.click_row],-1                 ; danach ist ein Klick wieder der erste
  jmp    .used
.choose:
  mov    eax,dword [b]
  cmp    eax,[rbx+CONTROL.mouse]                 ; Windows meldet Bewegungen auch ohne Bewegung
  je     .used
  mov    [rbx+CONTROL.mouse],eax
  mov    [rbx+LIST.click_row],-1
  mov    rcx,[rbx+LIST.model]
  cmp    [rcx+LIST.count],0
  je     .used
  fastcall lst_At,rbx,eax
  mov    esi,eax
  fastcall lst_Keys
  fastcall lst_Act,rbx,esi,LST_DRAG,eax
  jmp    .used
.up:
  cmp    [rbx+LIST.drop],0
  je     .late
  test   [rbx+WIDGET.flags],WGT_HOVER
  jz     .used
  fastcall lst_Hit,rbx,dword [b]
  test   eax,eax
  js     .used
  mov    rcx,[rbx+LIST.model]
  movsxd r8,eax
  fastcall wgt_Send,rcx,WGT_ON_CHOOSE,r8,0
  jmp    .used
.late:
  xor    eax,eax
  xchg   eax,[drg_late]
  test   eax,eax
  jz     .used
  cmp    [drg_state],DRG_ARMED                   ; sonst hat er sie gezogen
  jne    .used
  mov    edx,[drg_late_row]
  cmp    edx,[rbx+LIST.count]                    ; inzwischen entfernt
  jae    .used
  fastcall lst_Act,rbx,edx,LST_CLICK,[drg_late_keys]
  jmp    .used

.wheel:
  fastcall win_WheelLines                        ; Zeilen je Raste, negativ = eine Seite
  imul   esi,eax,LST_ROW
  test   eax,eax
  jns    .lines
  fastcall lst_Page,rbx
  mov    esi,eax
.lines:
  fastcall win_WheelStep,addr rbx+LIST.wheel,dword [a],esi
  test   eax,eax                                 ; nur ein Bruchteil, zählt trotzdem als benutzt
  jnz    .roll
  fastcall lst_Most,rbx
  test   eax,eax
  setnz  al
  movzx  eax,al
  ret
.roll:
  movsxd rdx,eax
  movsxd rax,[rbx+LIST.top]
  add    rdx,rax
  fastcall lst_ScrollTo,rbx,rdx
  ret
.scroll:
  fastcall lst_ScrollTo,rbx,[a]
  jmp    .used

.key:
  cmp    [a],VK_RETURN
  je     .return
  cmp    [a],VK_SPACE
  je     .space
  fastcall lst_Key,rbx,[a]
  ret
.space:
  fastcall lst_Space,rbx
  ret
.return:
  cmp    [rbx+CONTROL.value],0
  jl     .unused
  bt     dword [b],30                            ; Wiederholung einer gehaltenen Taste
  jc     .used
.click:
  fastcall wgt_Post,rbx,AUI_EVENT_CLICK
.used:
  mov    eax,1
  ret
.char:
  fastcall lst_Type,rbx,dword [a]
  ret
.menu:
  fastcall lst_AskMenu,rbx,LST_AT_MOUSE,dword [a],dword [b]
  ret
.menu_key:
  fastcall lst_AskMenu,rbx,LST_AT_ROW,0,0
  ret
endp

; --- Zeichnen ---

; Vergisst alle gesetzten Zeilen. Zerstört: flüchtige Register
func lst_Flush uses rbx rsi, list:i
  mov    rbx,[list]
  mov    esi,LST_CACHE-1
.next:
  fastcall lst_Forget,rbx,esi
  dec    esi
  jns    .next
  ret
endp

; Vergisst einen Platz im Zwischenspeicher. Zerstört: flüchtige Register
func lst_Forget uses rbx, list:i, slot:l
  mov    eax,[slot]
  lea    rbx,[rcx+rax*8+LIST.keys]
  mov    qword [rbx],0
  mov    rcx,[rbx+LIST.layouts-LIST.keys]
  mov    qword [rbx+LIST.layouts-LIST.keys],0
  fastcall txt_LayoutFree,rcx
  mov    rcx,[rbx+LIST.rasters-LIST.keys]
  mov    qword [rbx+LIST.rasters-LIST.keys],0
  fastcall mem_Free,rcx
  fastcall lst_Head,[list]
  test   eax,eax
  jz     .done
  fastcall tbl_Forget,[list],[slot]
.done:
  ret
endp

; Vergisst eine Zeile, deren Text gleich verschwindet. Sonst gälte ihr Layout für den nächsten Text an
; derselben Adresse. Zerstört: flüchtige Register
func lst_Drop uses rbx rsi, list:i, text:i
  mov    rbx,[list]
  mov    esi,LST_CACHE-1
.next:
  mov    rax,[rbx+rsi*8+LIST.keys]
  cmp    rax,[text]
  jne    .step
  fastcall lst_Forget,rbx,esi
.step:
  dec    esi
  jns    .next
  ret
endp

; Setzt den Text einer Zeile, falls das noch nicht geschehen ist.
; Eingabe: width, height = Kasten in Pixeln
; Ausgabe: rax = TXTLAYOUT, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func lst_Layout uses rbx rsi rdi, list:i, row:l, width:l, height:l
  mov    rbx,[list]
  mov    rax,[rbx+LIST.model]
  mov    rax,[rax+LIST.rows]
  mov    ecx,[row]
  mov    rsi,[rax+rcx*8]
  and    ecx,LST_CACHE-1
  lea    rdi,[rbx+rcx*8+LIST.keys]
  mov    rax,[rdi+LIST.layouts-LIST.keys]
  cmp    [rdi],rsi
  je     .done
  mov    edx,ecx
  fastcall lst_Forget,rbx,edx
  fastcall ctl_Font,[rbx+WIDGET.view]
  test   rax,rax
  jz     .done
  fastcall txt_LayoutCreate,rax,rsi,[width],[height],TXT_LEFT+TXT_MIDDLE+TXT_ELLIPSIS
  test   rax,rax
  jz     .done
  mov    [rdi],rsi
  mov    [rdi+LIST.layouts-LIST.keys],rax
.done:
  ret
endp

; So weit rücken Bilder die Texte ein. Ausgabe: eax in Pixeln, zerstört: rcx, rdx
func lst_Indent, list:i
  xor    eax,eax
  mov    rdx,[rcx+LIST.model]
  cmp    [rdx+LIST.pictures],0
  je     .done
  fastcall ctl_Px,rcx,CTL_ICON+CTL_ICON_GAP
.done:
  ret
endp

; Zeichnet das Bild einer Zeile, wenn sie eins hat. Vorher muss lst_Layout für sie gelaufen sein.
; Eingabe: x, top, bottom = linke Kante und Zeile in Pixeln, color = Textfarbe, zerstört: flüchtige Register
func lst_DrawIcon uses rbx rsi rdi, list:i, canvas:i, row:l, x:l, top:l, bottom:l, color:l
  mov    rbx,[list]
  mov    rax,[rbx+LIST.model]
  mov    rax,[rax+LIST.rows]
  mov    ecx,[row]
  mov    rax,[rax+rcx*8]
  mov    rsi,[rax-sizeof.LSTROW+LSTROW.picture]
  test   rsi,rsi
  jz     .done
  and    ecx,LST_CACHE-1
  lea    rdi,[rbx+rcx*8+LIST.rasters]
  fastcall ctl_Px,rbx,CTL_ICON
  mov    r8d,[bottom]
  sub    r8d,[top]
  sub    r8d,eax
  sar    r8d,1
  add    r8d,[top]
  mov    [top],r8d
  mov    [bottom],eax
  mov    r10d,255
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jnz    .draw
  mov    r8d,[ctl_colors_text]                   ; gesperrt nur schwach, wie in ctl_DrawPicture
  mov    [color],r8d
  mov    r10d,CTL_FADED
.draw:
  fastcall pic_Draw,rdi,rsi,[canvas],[x],[top],[bottom],[bottom],[color],r10d
.done:
  ret
endp

; WGTCLASS.draw
func lst_Draw uses rbx rsi rdi r12 r13 r14 r15, list:i, canvas:i
  locals
    .height dd ?
    .inset  dd ?
    .indent dd ?
    .bottom dd ?
    .chosen dd ?
    .ink    dd ?
    .head   dd ?
  endl
  mov    rbx,[list]
  cmp    [rbx+LIST.drop],0
  jne    .popup
  fastcall ctl_DrawField,rbx,[canvas],0
  jmp    .framed
.popup:
  fastcall ctl_Frame,rbx,[canvas],0,GFX_FILL,[ctl_colors_field]
  fastcall ctl_Px,rbx,1
  fastcall ctl_Frame,rbx,[canvas],0,eax,[ctl_colors_line]
.framed:
  fastcall ctl_Px,rbx,LST_FRAME
  mov    esi,eax
  mov    r12d,[rbx+WIDGET.rect.left]             ; r12d, r13d = linke Kante und Breite der Zeilen
  add    r12d,eax
  mov    r13d,[rbx+WIDGET.rect.right]
  sub    r13d,eax
  fastcall bar_Shown,[rbx+LIST.bar]
  test   eax,eax
  jz     .no_bar
  mov    rax,[rbx+LIST.bar]
  mov    r13d,[rax+WIDGET.rect.left]
.no_bar:
  sub    r13d,r12d
  mov    eax,[rbx+WIDGET.rect.bottom]
  sub    eax,esi
  mov    [.bottom],eax
  fastcall lst_Head,rbx
  mov    [.head],eax
  test   eax,eax
  jz     .rows
  fastcall tbl_DrawHead,rbx,[canvas]
  fastcall bar_Shown,[rbx+TABLE.across]
  test   eax,eax
  jz     .rows
  mov    rax,[rbx+TABLE.across]
  mov    eax,[rax+WIDGET.rect.top]
  mov    [.bottom],eax
.rows:
  mov    eax,[.head]
  add    eax,LST_FRAME
  fastcall ctl_Px,rbx,eax
  mov    r8d,eax
  add    r8d,[rbx+WIDGET.rect.top]
  mov    eax,[.bottom]
  sub    eax,r8d
  fastcall gfx_ClipIntersect,[canvas],r12d,r8d,r13d,eax ; den Clip stellt win_Paint wieder her
  fastcall ctl_Px,rbx,LST_ROW
  mov    [.height],eax
  fastcall ctl_Px,rbx,LST_INSET-LST_FRAME
  mov    [.inset],eax
  fastcall lst_Indent,rbx
  mov    [.indent],eax
  xor    edx,edx
  mov    eax,[rbx+LIST.top]
  mov    ecx,LST_ROW
  div    ecx
  mov    esi,eax                                 ; esi = Zeile, edi = ihre obere Kante
  fastcall lst_Edge,rbx,esi
  mov    edi,eax
.row:
  mov    rax,[rbx+LIST.model]
  cmp    esi,[rax+LIST.count]
  jae    .done
  cmp    edi,[.bottom]
  jge    .done
  lea    edx,[rsi+1]
  fastcall lst_Edge,rbx,edx
  mov    r14d,eax                                ; r14d = untere Kante
  fastcall lst_IsChosen,rbx,esi
  mov    [.chosen],eax
  mov    r15d,[ctl_colors_row+CTL_PRESSED*4]
  test   eax,eax
  jnz    .marked
  mov    r15d,[ctl_colors_row+CTL_HOVER*4]
  cmp    esi,[rbx+LIST.hot]
  jne    .text
.marked:
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jnz    .fill
  mov    r15d,[ctl_colors_row+CTL_DISABLED*4]
.fill:
  mov    r10d,r14d
  sub    r10d,edi
  fastcall ctl_Fill,rbx,[canvas],r12d,edi,r13d,r10d,3,r15d
  cmp    [.chosen],0                             ; ein farbiger Strich, damit die Auswahl auch ohne
  je     .text                                   ; Farbunterschied zu erkennen ist
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jz     .text
  mov    eax,r14d
  sub    eax,edi
  shr    eax,2
  mov    [list],rax                              ; ein Viertel oben und unten frei
  fastcall ctl_Px,rbx,3
  mov    r15d,eax
  mov    rax,[list]
  mov    r10d,r14d
  sub    r10d,edi
  sub    r10d,eax
  sub    r10d,eax
  add    eax,edi
  fastcall ctl_Fill,rbx,[canvas],r12d,eax,r15d,r10d,1,[ctl_color_stripe]
.text:
  mov    r9d,[ctl_colors_text]
  mov    ecx,[ctl_colors_row_text+CTL_PRESSED*4]
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jnz    .color
  mov    r9d,[ctl_colors_text+CTL_DISABLED*4]
  mov    ecx,[ctl_colors_row_text+CTL_DISABLED*4]
.color:
  cmp    [.chosen],0
  cmovne r9d,ecx
  mov    [.ink],r9d
  cmp    [rbx+LIST.multi],0                      ; nur dort kann der Fokus auf einer anderen Zeile stehen
  je     .no_focus
  cmp    esi,[rbx+CONTROL.value]
  jne    .no_focus
  fastcall ctl_ShowFocus,rbx
  test   eax,eax
  jz     .no_focus
  fastcall lst_DrawFocus,rbx,[canvas],r12d,edi,r13d,r14d,[.ink]
.no_focus:
  cmp    [.head],0
  je     .single
  fastcall tbl_DrawRow,rbx,[canvas],esi,edi,r14d,[.ink]
  jmp    .next
.single:
  mov    r8d,r13d
  sub    r8d,[.inset]
  sub    r8d,[.inset]
  sub    r8d,[.indent]
  fastcall lst_Layout,rbx,esi,r8d,[.height]
  mov    r15,rax
  test   rax,rax
  jz     .next
  mov    r9d,r12d
  add    r9d,[.inset]
  fastcall lst_DrawIcon,rbx,[canvas],esi,r9d,edi,r14d,[.ink]
  mov    r8d,r12d
  add    r8d,[.inset]
  add    r8d,[.indent]
  fastcall txt_Draw,[canvas],r15,r8d,edi,[.ink]
.next:
  mov    edi,r14d
  inc    esi
  jmp    .row
.done:
  ret
endp

; Rahmen um die Zeile, auf der die Tastatur steht. Zerstört: flüchtige Register
func lst_DrawFocus uses rbx rsi, list:i, canvas:i, x:l, top:l, width:l, bottom:l, color:l
  locals
    .paint GFXPAINT
  endl
  mov    rbx,[list]
  mov    [.paint.type],GFX_SOLID
  mov    eax,[color]
  mov    [.paint.color1],eax
  fastcall ctl_Px,rbx,3
  mov    esi,eax
  fastcall ctl_Px,rbx,1
  mov    r10d,eax
  mov    eax,[bottom]
  sub    eax,[top]
  fastcall gfx_Shape,[canvas],[x],[top],[width],eax,esi,r10d,addr .paint
  ret
endp

postpone
{
section '.data' data readable writeable align 16

lst_class CTLCLASS <<wgt_Destroy>,lst_Draw,lst_Event,ctl_Free,0>,CTL_STATE+CTL_VALUE+CTL_LIST,\
          WGT_FOCUSABLE,0,0,sizeof.LIST,UIA_ListControlTypeId,ACC_SELECTION+ACC_SCROLL
}
