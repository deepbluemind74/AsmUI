/* asmui.h - AsmUI @VERSION_TEXT@ für C und C++, Windows x64

   Erzeugt von tools\Build.ps1. Jede Funktion heißt wie in Referenz.md, statt AUI::ButtonCreate() also
   AUI_ButtonCreate(), jede Konstante ebenso: AUI_Event_Click statt AUI::#Event_Click. Was für andere Sprachen anders
   ist, steht dort unter "Andere Sprachen".

   Linken mit asmui.lib oder, bei MinGW, direkt mit asmui.dll. */

#ifndef ASMUI_H
#define ASMUI_H

#include <stddef.h>
#include <stdint.h>

#define AUI_VERSION @VERSION@ /* muss zu AUI_Version() passen */

@CONSTANTS@

#ifdef __cplusplus
extern "C" {
#endif

/* Bekommt die Ereignisse, siehe AUI_EventSetCallback(). window ist das Fenster, in dem die View liegt,
   event = AUI_Event_..., handle = Control oder View, info = der Wert aus AUI_EventSetCallback() */
typedef void (*AUI_EventProc)(intptr_t window, int32_t event, intptr_t handle, intptr_t info);

/* Ein eigenes Control, siehe AUI_CustomCreate(). message = AUI_Custom_... */
typedef int32_t (*AUI_CustomProc)(intptr_t control, intptr_t info, int32_t message, int32_t value, float x, float y);

/* intptr_t steht für Handles, Fenster (HWND) und Zeiger. Texte sind UTF-16 mit einer Null am Ende. Was AUI_...GetText()
   und AUI_DropText() liefern, gehört AsmUI und gilt bis zur nächsten Änderung, bei einem Fehler ist es NULL. */
@API@

#ifdef __cplusplus
}
#endif

#endif
