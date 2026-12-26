; widget/group.inc - Gruppenrahmen: ein Rahmen mit Titel, der Controls zusammenfasst
;
; Er ist ein SCROLL ohne Leiste und scrollt nie. So liegen Controls darin genau wie in einem
; Scrollbereich, siehe scroll.inc: Sie zählen ab seiner linken oberen Ecke, werden an seinem Rand
; abgeschnitten und verschwinden mit ihm.

GRP_TITLE = 24                                   ; Höhe des Titels, darunter beginnt der Rahmen

; Rahmen mit Titel. Controls kommen hinein, indem sie beim Anlegen statt der View diesen Rahmen bekommen.
; Ihre Lage zählt ab seiner linken oberen Ecke, der Titel belegt davon die ersten 24 Einheiten. Ein Layout
; mit LayoutFill() beginnt von selbst darunter. Versteckt man ihn, verschwindet auch der Inhalt, und
; ObjectFree gibt ihn mit frei.
; Eingabe: text = Titel, leer = nur der Rahmen
; Ausgabe: Handle, bei Fehler 0. AUI::#ErrorCode_LayoutConflict heißt: mehr als 32 Bereiche ineinander.
api GroupCreate:i uses rbx, view:i, x:l, y:l, width:l, height:l, text:s
  fastcall scr_Create,addr grp_class,[view],[x],[y],[width],[height],[text],TXT_LEFT+TXT_ELLIPSIS
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall scr_Touch,rbx
  mov    rax,[rbx+OBJECT.handle]
.failed:
  ret
endp

; Platz über einem Layout, das einen Bereich ausfüllt.
; Ausgabe: eax = logische Einheiten, 0, wenn es kein Rahmen mit Titel ist, zerstört: rcx, rdx
func grp_Room, area:i
  xor    eax,eax
  lea    rdx,[grp_class]
  cmp    [rcx+OBJECT.class],rdx
  jne    .done
  mov    rcx,[rcx+CONTROL.text]
  cmp    word [rcx],0
  mov    ecx,GRP_TITLE
  cmovne eax,ecx
.done:
  ret
endp

func grp_Draw uses rbx rsi, group:i, canvas:i
  mov    rbx,[group]
  fastcall grp_Room,rbx
  fastcall ctl_Px,rbx,eax
  mov    esi,[rbx+WIDGET.rect.top]
  add    esi,eax
  mov    r10d,[rbx+WIDGET.rect.right]
  sub    r10d,[rbx+WIDGET.rect.left]
  mov    r11d,[rbx+WIDGET.rect.bottom]
  sub    r11d,esi
  jle    .title
  fastcall ctl_Shape,rbx,[canvas],[rbx+WIDGET.rect.left],esi,r10d,r11d,4,1,addr ctl_colors_line
.title:
  fastcall ctl_DrawText,rbx,[canvas]
  ret
endp

; WGTCLASS.event. Der Text wird bei einer neuen Größe neu gesetzt, alles andere ist wie beim Scrollbereich
func grp_Event, group:i, event:l, a:i, b:i
  fastcall ctl_Common,[group],[event],[a]
  fastcall scr_Event,[group],[event],[a],[b]
  ret
endp

postpone
{
section '.data' data readable writeable align 16

grp_class CTLCLASS <<wgt_Destroy>,grp_Draw,grp_Event,ctl_Free,0>,CTL_SHOW+CTL_TEXT+CTL_AREA,\
          WGT_PASSIVE,0,0,sizeof.SCROLL,UIA_GroupControlTypeId,0
}
