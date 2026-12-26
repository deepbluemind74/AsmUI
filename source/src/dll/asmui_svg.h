/* asmui_svg.h - Bilder und Oberflächen aus SVG für AsmUI @VERSION_TEXT@, C und C++, Windows x64

   Erzeugt von tools\Build.ps1. Jede Funktion heißt wie in Referenz.md, statt AUISvg::Load() also AUISvg_Load().

   Linken mit asmui.lib und asmui_svg.lib oder, bei MinGW, direkt mit den DLLs. asmui.dll und asmui_svg.dll müssen aus
   derselben Version stammen, sonst liefert hier alles 0 und AUI_LastError() AUI_ErrorCode_WrongVersion. */

#ifndef ASMUI_SVG_H
#define ASMUI_SVG_H

#include "asmui.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Der Text von AUISvg_Report() gehört AsmUI und gilt bis zum nächsten Aufruf davon. Er ist nie NULL. */
@API@

#ifdef __cplusplus
}
#endif

#endif
