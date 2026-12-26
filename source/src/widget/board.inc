; widget/board.inc - Brett: eine Oberfläche mit festen Plätzen, die mit der Größe mitgeht
;
; Ein Brett ist ein LAYOUT, kann also die View ausfüllen oder in Zeilen und Spalten stehen. Es merkt sich
; von jedem Control den Platz im Entwurf und die Ränder, an denen es haftet. Ist das Brett größer als der
; Entwurf, bekommt die Seite am rechten oder unteren Rand den Unterschied dazu. Kleiner als der Entwurf
; wird nichts: Was nicht hineinpasst, ragt hinaus. Den Hintergrund zeichnet das Brett selbst, jedes Mal
; neu und ohne Vorrat, so kostet auch ein großes Fenster keinen Speicher.
;
; Angelegt wird es nur von src\AsmUI_Svg.pbi. Die Controls gehören dem Brett und verschwinden mit ihm.

struct BOARD
  layout LAYOUT
  design rd 2                                    ; Breite und Höhe des Entwurfs, logisch
  names  dq ?                                    ; BOARDNAME, der letzte zuerst
ends

struct BOARDITEM
  item   LAYITEM
  place  rd 4                                    ; x, y, Breite, Höhe im Entwurf
  edges  dd ?                                    ; BRD_..., siehe picture.inc
         dd ?
ends

; Name eines Controls. Es kann auch tiefer liegen, zum Beispiel auf dem Brett in einem Rahmen, und schon
; freigegeben sein, deshalb steht hier sein Handle
struct BOARDNAME
  next   dq ?
  handle dq ?                                    ; danach der Name, nullterminiert
ends

; --- Nur für das Modul AUISvg ---

; Nur für das Modul AUISvg: legt ein Brett an, das ein Bild als Hintergrund zeigt.
; Eingabe: width, height > 0 = Entwurf, Ausgabe: Handle, bei Fehler 0
api BoardCreate:i uses rbx, view:i, width:l, height:l, picture:i
  fastcall pic_Get,[picture]
  test   rax,rax
  jz     .failed
  fastcall ctl_Create,addr brd_class,[view],0,0,0,0,0,0
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall ctl_Get,rbx,0
  mov    ecx,[width]
  mov    [rax+BOARD.design],ecx
  mov    ecx,[height]
  mov    [rax+BOARD.design+4],ecx
  fastcall ctl_SetPicture,rax,[picture]
  mov    rax,rbx
.failed:
  ret
endp

; Nur für das Modul AUISvg: gibt dem Brett ein Control, das noch in keinem Layout ist.
; Eingabe: x bis height = Platz im Entwurf, edges = BRD_...
; Ausgabe: 1, bei Fehler 0, dann gehört das Control weiter dem Aufrufer
api BoardAdd:l uses rbx rsi, board:i, control:i, x:l, y:l, width:l, height:l, edges:l
  fastcall ctl_Get,[board],CTL_BOARD
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall ctl_Get,[control],0
  mov    rsi,rax
  test   rax,rax
  jz     .failed
  fastcall mem_Alloc,sizeof.BOARDITEM
  test   rax,rax
  jz     .failed
  mov    [rax+LAYITEM.widget],rsi
  mov    ecx,[x]
  mov    [rax+BOARDITEM.place],ecx
  mov    ecx,[y]
  mov    [rax+BOARDITEM.place+4],ecx
  mov    ecx,[width]
  mov    [rax+BOARDITEM.place+8],ecx
  mov    ecx,[height]
  mov    [rax+BOARDITEM.place+12],ecx
  mov    ecx,[edges]
  mov    [rax+BOARDITEM.edges],ecx
  fastcall lay_Link,rbx,rax
  mov    eax,1
.failed:
  ret
endp

; Nur für das Modul AUISvg: merkt sich, wie ein Control heißt, das irgendwo auf dem Brett liegt.
; Eingabe: key = Name, darf nicht 0 sein, Ausgabe: 1, bei Fehler 0
api BoardName:l uses rbx rsi rdi, board:i, control:i, key:s
  fastcall ctl_Get,[board],CTL_BOARD
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  invoke lstrlenW,[key]
  lea    rsi,[rax*2+2]
  lea    rcx,[rsi+sizeof.BOARDNAME]
  fastcall mem_Alloc,rcx
  test   rax,rax
  jz     .failed
  mov    rcx,[control]
  mov    [rax+BOARDNAME.handle],rcx
  mov    rcx,[rbx+BOARD.names]
  mov    [rax+BOARDNAME.next],rcx
  mov    [rbx+BOARD.names],rax
  mov    rcx,rsi
  mov    rsi,[key]
  lea    rdi,[rax+sizeof.BOARDNAME]
  rep    movsb
  mov    eax,1
.failed:
  ret
endp

; Nur für das Modul AUISvg: sucht ein Control nach seinem Namen, Groß- und Kleinschreibung zählt.
; Ausgabe: Handle, bei Fehler 0
api BoardFind:i uses rbx rsi rdi, board:i, key:s
  fastcall ctl_Get,[board],CTL_BOARD
  test   rax,rax
  jz     .failed
  mov    rbx,[rax+BOARD.names]
  cmp    [key],0                                 ; so übergibt PureBasic manchen leeren Text
  je     .missing
.item:
  test   rbx,rbx
  jz     .missing
  mov    rsi,[key]
  lea    rdi,[rbx+sizeof.BOARDNAME]
.letter:
  movzx  eax,word [rsi]
  cmp    ax,[rdi]
  jne    .next
  add    rsi,2
  add    rdi,2
  test   eax,eax
  jnz    .letter
  fastcall obj_Get,[rbx+BOARDNAME.handle],0
  test   rax,rax
  jz     .missing                                ; schon freigegeben
  mov    rax,[rbx+BOARDNAME.handle]
  ret
.next:
  mov    rbx,[rbx+BOARDNAME.next]
  jmp    .item
.missing:
  fastcall core_Fail,AUI_ERROR_NAME_NOT_FOUND
.failed:
  ret
endp

; Nur für das Modul AUISvg: Größe des Entwurfs. Eingabe: axis = 0 Breite, 1 Höhe, Ausgabe: bei Fehler 0
api BoardSize:l, board:i, axis:l
  fastcall ctl_Get,[board],CTL_BOARD
  test   rax,rax
  jz     .failed
  mov    ecx,[axis]
  and    ecx,1
  mov    eax,[rax+rcx*4+BOARD.design]
.failed:
  ret
endp

; Nur für das Modul AUISvg: steht für Screenreader an der Stelle, an der das Bild des Bretts einen Text zeigt. Zu sehen
; ist davon nichts, und die Maus geht hindurch. Einen Platz bekommt es mit BoardAdd.
; Eingabe: view wie bei LabelCreate, Ausgabe: Handle, bei Fehler 0
api BoardText:i, view:i, text:s
  fastcall ctl_Create,addr brd_text,[view],0,0,0,0,[text],0
  ret
endp

; Nur für das Modul AUISvg: Breite eines einzeiligen Textes in der Schrift der Controls.
; Ausgabe: logische Einheiten, aufgerundet, bei Fehler 0
api BoardTextWidth:l, view:i, text:s
  fastcall wgt_Host,[view]
  test   rax,rax
  jz     .failed
  fastcall ctl_TextWidth,rax,[text]
.failed:
  ret
endp

; Gibt die Namen frei. Zerstört: flüchtige Register
func brd_Free uses rbx, board:i
  mov    rbx,[board]
.next:
  mov    rcx,[rbx+BOARD.names]
  test   rcx,rcx
  jz     .done
  mov    rax,[rcx+BOARDNAME.next]
  mov    [rbx+BOARD.names],rax
  fastcall mem_Free,rcx
  jmp    .next
.done:
  ret
endp

; --- Anordnen und Zeichnen ---

; Ausgabe: eax = 1, wenn das Control ein Brett ist, sonst 0, zerstört: rcx
func brd_Is, widget:i
  mov    rcx,[rcx+OBJECT.class]
  lea    rax,[brd_class]
  cmp    rcx,rax
  sete   al
  movzx  eax,al
  ret
endp

; Der nächste Nachbar in der Liste der View, der kein Text im Hintergrund ist.
; Eingabe: neighbor = Control, bei dem die Suche beginnt, oder 0, direction = WIDGET.prev oder WIDGET.next
; Ausgabe: rax = Control oder 0, zerstört: rcx
func brd_SkipText, neighbor:i, direction:i
  mov    rax,rcx
  lea    rcx,[brd_text]
.next:
  test   rax,rax
  jz     .done
  cmp    [rax+OBJECT.class],rcx
  jne    .done
  mov    rax,[rax+rdx]
  jmp    .next
.done:
  ret
endp

; Um wie viel ist das Brett größer als der Entwurf?
; Eingabe: axis = 0 Breite, 1 Höhe, Ausgabe: eax >= 0, zerstört: rdx
func brd_Extra, board:i, axis:i
  mov    eax,[rcx+rdx*4+WIDGET.width]
  sub    eax,[rcx+rdx*4+BOARD.design]
  mov    edx,0
  cmovs  eax,edx
  ret
endp

; Legt alle Controls auf ihren Platz. Zerstört: flüchtige Register
func brd_Arrange uses rbx rsi rdi r12, board:i
  locals
    .box rd 4
  endl
  mov    rbx,[board]
  fastcall brd_Extra,rbx,0
  mov    edi,eax                                 ; edi, r12d = zusätzliche Breite und Höhe
  fastcall brd_Extra,rbx,1
  mov    r12d,eax
  mov    rsi,[rbx+LAYOUT.first]
.item:
  test   rsi,rsi
  jz     .done
  movups xmm0,dqword [rsi+BOARDITEM.place]
  movups dqword [.box],xmm0
  mov    eax,[rbx+WIDGET.x]
  add    [.box],eax
  mov    eax,[rbx+WIDGET.y]
  add    [.box+4],eax
  mov    eax,[rsi+BOARDITEM.edges]
  test   eax,BRD_CENTER
  jnz    .center
  test   eax,BRD_RIGHT
  jz     .vertical
  test   eax,BRD_LEFT
  jnz    .wider
  add    [.box],edi
  jmp    .vertical
.center:                                         ; nur bei Text im Hintergrund, er rückt um die Hälfte mit
  mov    ecx,edi
  shr    ecx,1
  add    [.box],ecx
  jmp    .vertical
.wider:
  add    [.box+8],edi
.vertical:
  test   eax,BRD_MIDDLE
  jnz    .middle
  test   eax,BRD_BOTTOM
  jz     .place
  test   eax,BRD_TOP
  jnz    .higher
  add    [.box+4],r12d
  jmp    .place
.middle:
  mov    ecx,r12d
  shr    ecx,1
  add    [.box+4],ecx
  jmp    .place
.higher:
  add    [.box+12],r12d
.place:
  mov    rcx,[rsi+LAYITEM.widget]
  movups xmm0,dqword [.box]
  movups xmm1,dqword [rcx+WIDGET.x]
  pcmpeqd xmm0,xmm1
  pmovmskb eax,xmm0
  cmp    eax,0FFFFh
  je     .next
  fastcall wgt_Resize,rcx,[.box],[.box+4],[.box+8],[.box+12]
.next:
  mov    rsi,[rsi+LAYITEM.next]
  jmp    .item
.done:
  ret
endp

; WGTCLASS.draw: der Hintergrund. Bei hohem Kontrast bleiben davon nur die Farben des Designs, denn zu
; allen anderen passt die Schrift der Controls darauf nicht. Zerstört: flüchtige Register
func brd_Draw uses rbx rsi rdi, board:i, canvas:i
  mov    rbx,[board]
  fastcall brd_Extra,rbx,0
  mov    esi,eax
  fastcall brd_Extra,rbx,1
  mov    edi,eax
  mov    rax,[rbx+WIDGET.view]
  mov    r10d,[rax+VIEW.dpi]
  fastcall pic_DrawBoard,[rbx+CONTROL.picture],[canvas],[rbx+WIDGET.rect.left],[rbx+WIDGET.rect.top],r10d,\
           esi,edi,[ctl_colors_text],[thm_contrast]
  ret
endp

postpone
{
section '.data' data readable writeable align 16

brd_class CTLCLASS <<wgt_Destroy>,brd_Draw,ctl_PassiveEvent,ctl_Free,0>,CTL_LAYOUT+CTL_BOARD,WGT_PASSIVE,0,0,\
          sizeof.BOARD,0,0
brd_text  CTLCLASS <<wgt_Destroy>,lay_Draw,ctl_PassiveEvent,ctl_Free,0>,CTL_SHOW+CTL_TEXT,WGT_PASSIVE,0,0,\
          sizeof.CONTROL,UIA_TextControlTypeId,0
}
