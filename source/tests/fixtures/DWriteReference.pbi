; DWriteReference.pbi - setzt und zeichnet Text ohne AsmUI, als Vergleich für TextTests.pb
;
; Eigener Weg durch DirectWrite: ein Renderer in PureBasic, der die Glyphen von Windows selbst in
; ein IDWriteBitmapRenderTarget zeichnen lässt. Methoden, die nicht gebraucht werden, heißen nach
; ihrem Platz in der VTable (dwrite.h, dwrite_1.h, dwrite_2.h).

Import "kernel32.lib"
  GetUserDefaultLocaleName.l(*name, size.l)
EndImport

Interface RefFactory Extends IUnknown ; IDWriteFactory2
  P3() : P4() : P5() : P6() : P7() : P8() : P9() : P10() : P11() : P12() : P13() : P14()
  CreateTextFormat.l(*family, *collection, weight.l, style.l, stretch.l, size.f, *locale, *format)
  CreateTypography.l(*typography)
  GetGdiInterop.l(*interop)
  CreateTextLayout.l(*text, length.l, *format, width.f, height.f, *layout)
  P19()
  CreateEllipsisTrimmingSign.l(*format, *sign)
  P21() : P22() : P23() : P24() : P25() : P26() : P27() : P28()
  CreateCustomRenderingParams.l(gamma.f, contrast.f, grayContrast.f, level.f, geometry.l, mode.l, grid.l, *params)
EndInterface

Interface RefLayout Extends IUnknown ; IDWriteTextLayout
  SetTextAlignment.l(value.l)
  SetParagraphAlignment.l(value.l)
  SetWordWrapping.l(value.l)
  P6() : P7() : P8()
  SetTrimming.l(*trimming, *sign)
  SetLineSpacing.l(method.l, height.f, baseline.f)
  P11() : P12() : P13() : P14() : P15() : P16() : P17() : P18() : P19()
  P20() : P21() : P22() : P23() : P24() : P25() : P26() : P27() : P28() : P29()
  P30() : P31() : P32() : P33() : P34() : P35() : P36() : P37() : P38() : P39()
  SetTypography.l(*typography, range.q) : P41() : P42() : P43() : P44() : P45() : P46() : P47() : P48() : P49()
  P50() : P51() : P52() : P53() : P54() : P55() : P56() : P57()
  Draw.l(*context, *renderer, x.f, y.f)
  GetLineMetrics.l(*lines, most.l, *count)
  GetMetrics.l(*metrics)
EndInterface

Interface RefLayout1 Extends RefLayout ; IDWriteTextLayout1
  R61() : R62() : R63() : R64() : R65() : R66() : R67() : R68()
  SetCharacterSpacing.l(leading.f, trailing.f, minimum.f, range.q)
EndInterface

Interface RefTypography Extends IUnknown ; IDWriteTypography
  AddFontFeature.l(feature.q)
EndInterface

Structure RefLine ; DWRITE_LINE_METRICS
  length.l
  trailing.l
  newline.l
  height.f
  baseline.f
  trimmed.l
EndStructure

Interface RefInterop Extends IUnknown ; IDWriteGdiInterop
  P3() : P4() : P5() : P6()
  CreateBitmapRenderTarget.l(dc.i, width.l, height.l, *target)
EndInterface

Interface RefTarget Extends IUnknown ; IDWriteBitmapRenderTarget1
  DrawGlyphRun.l(x.f, y.f, measuring.l, *run, *params, color.l, *box)
  GetMemoryDC.i()
  P5()
  SetPixelsPerDip.l(value.f)
  P7() : P8() : P9() : P10() : P11()
  SetTextAntialiasMode.l(mode.l)
EndInterface

Interface RefInline Extends IUnknown ; IDWriteInlineObject
  Draw.l(*context, *renderer, x.f, y.f, sideways.l, rightToLeft.l, *effect)
EndInterface

Structure RefMetrics ; DWRITE_TEXT_METRICS
  left.f
  top.f
  width.f
  fullWidth.f
  height.f
  layoutWidth.f
  layoutHeight.f
  bidi.l
  lines.l
EndStructure

Structure RefTrimming ; DWRITE_TRIMMING
  granularity.l
  delimiter.l
  count.l
EndStructure

#RefW = 420 : #RefH = 160

Global RefFactory.RefFactory, RefTarget.RefTarget, RefParams.IUnknown, *RefBits, RefColor, RefFailed, RefBaseline.f ; Grundlinie des letzten Stücks
Global RefLocale$ = Space(85)

Procedure RefCheck(result.l, line)
  If result < 0
    PrintN("FAIL  Referenz, Zeile " + Str(line) + ": $" + Hex(result, #PB_Long))
    End 1
  EndIf
EndProcedure

Procedure.l RefQueryInterface(*this, *iid, *object.Integer)
  *object\i = 0
  ProcedureReturn #E_NOINTERFACE
EndProcedure

Procedure.l RefAddRef(*this)
  ProcedureReturn 1
EndProcedure

Procedure.l RefSnapping(*this, *context, *disabled.Long)
  *disabled\l = #False
  ProcedureReturn 0
EndProcedure

Procedure.l RefTransform(*this, *context, *matrix)
  FillMemory(*matrix, 24)
  PokeF(*matrix, 1.0) : PokeF(*matrix + 12, 1.0)
  ProcedureReturn 0
EndProcedure

Procedure.l RefPixels(*this, *context, *pixels.Float)
  *pixels\f = 1.0
  ProcedureReturn 0
EndProcedure

Procedure.l RefGlyphRun(*this, *context, x.f, y.f, measuring.l, *run, *description, *effect)
  Protected box.RECT
  RefBaseline = y
  ProcedureReturn RefTarget\DrawGlyphRun(x, y, measuring, *run, RefParams, RefColor, @box)
EndProcedure

Procedure.l RefLine(*this, *context, x.f, y.f, *line, *effect)
  ProcedureReturn 0
EndProcedure

Procedure.l RefInlineObject(*this, *context, x.f, y.f, *object.RefInline, sideways.l, rightToLeft.l, *effect)
  ProcedureReturn *object\Draw(*context, *this, x, y, sideways, rightToLeft, *effect)
EndProcedure

DataSection
  RefRendererMethods:
  Data.i @RefQueryInterface(), @RefAddRef(), @RefAddRef(), @RefSnapping(), @RefTransform(), @RefPixels()
  Data.i @RefGlyphRun(), @RefLine(), @RefLine(), @RefInlineObject()
  RefRenderer:
  Data.i ?RefRendererMethods
  RefFactoryID: ; IID_IDWriteFactory2
  Data.l $0439FC60
  Data.w $CA44, $4994
  Data.a $8D, $EE, $3A, $9A, $F7, $B7, $32, $EC
  RefLayout1ID: ; IID_IDWriteTextLayout1
  Data.l $9064D822
  Data.w $80A7, $465C
  Data.a $A9, $86, $DF, $65, $F7, $8B, $8F, $EB
  RefTargetID: ; IID_IDWriteBitmapRenderTarget1
  Data.l $791E8298
  Data.w $3EF3, $4230
  Data.a $98, $80, $C9, $BD, $EC, $C4, $20, $64
EndDataSection

Prototype.l RefCreateFactory(type.l, *iid, *factory)

Procedure RefStart()
  Protected create.RefCreateFactory, interop.RefInterop, target.IUnknown, bitmap.BITMAP
  create = GetProcAddress_(LoadLibrary_("dwrite.dll"), Ascii("DWriteCreateFactory"))
  RefCheck(create(0, ?RefFactoryID, @RefFactory), #PB_Compiler_Line)
  RefCheck(RefFactory\GetGdiInterop(@interop), #PB_Compiler_Line)
  RefCheck(interop\CreateBitmapRenderTarget(0, #RefW, #RefH, @target), #PB_Compiler_Line)
  RefCheck(target\QueryInterface(?RefTargetID, @RefTarget), #PB_Compiler_Line)
  target\Release() : interop\Release()
  RefCheck(RefTarget\SetPixelsPerDip(1.0), #PB_Compiler_Line)
  RefCheck(RefTarget\SetTextAntialiasMode(1), #PB_Compiler_Line) ; Graustufen
  RefCheck(RefFactory\CreateCustomRenderingParams(1.8, 0.5, 1.0, 0.0, 0, 5, 0, @RefParams), #PB_Compiler_Line)
  GetObject_(GetCurrentObject_(RefTarget\GetMemoryDC(), #OBJ_BITMAP), SizeOf(BITMAP), @bitmap)
  *RefBits = bitmap\bmBits
  If *RefBits = 0 Or bitmap\bmWidthBytes <> #RefW * 4 : RefCheck(-1, #PB_Compiler_Line) : EndIf
  GetUserDefaultLocaleName(@RefLocale$, 85)
EndProcedure

; Flags wie TXT_... in src\text\text.inc. Ergebnis: RefLayout, der Aufrufer gibt es frei
Procedure RefLayoutCreate(family$, size.f, weight, italic, text$, w, h, flags)
  Protected format.IUnknown, sign.IUnknown, layout.RefLayout, trimming.RefTrimming
  RefCheck(RefFactory\CreateTextFormat(@family$, 0, weight, italic * 2, 5, size, @RefLocale$, @format), #PB_Compiler_Line)
  RefCheck(RefFactory\CreateTextLayout(@text$, Len(text$), format, w, h, @layout), #PB_Compiler_Line)
  RefCheck(layout\SetTextAlignment(flags & 3), #PB_Compiler_Line)
  RefCheck(layout\SetParagraphAlignment(flags >> 2 & 3), #PB_Compiler_Line)
  If flags & 16 = 0 : RefCheck(layout\SetWordWrapping(1), #PB_Compiler_Line) : EndIf
  If flags & 32
    RefCheck(RefFactory\CreateEllipsisTrimmingSign(format, @sign), #PB_Compiler_Line)
    trimming\granularity = 1
    RefCheck(layout\SetTrimming(@trimming, sign), #PB_Compiler_Line)
    sign\Release()
  EndIf
  format\Release()
  ProcedureReturn layout
EndProcedure

; Abstand hinter jedem Zeichen und gleich breite Ziffern
Procedure RefStyle(*layout.RefLayout, spacing.f, tabular)
  Protected *more.RefLayout1, typography.RefTypography
  If spacing <> 0
    RefCheck(*layout\QueryInterface(?RefLayout1ID, @*more), #PB_Compiler_Line)
    RefCheck(*more\SetCharacterSpacing(0, spacing, 0, $FFFFFFFF00000000), #PB_Compiler_Line) : *more\Release()
  EndIf
  If tabular
    RefCheck(RefFactory\CreateTypography(@typography), #PB_Compiler_Line)
    RefCheck(typography\AddFontFeature($16D756E74), #PB_Compiler_Line) ; tnum
    RefCheck(*layout\SetTypography(typography, $FFFFFFFF00000000), #PB_Compiler_Line) : typography\Release()
  EndIf
EndProcedure

; Zeichnet auf einen einfarbigen Grund nach *RefBits, color und ground sind $RRGGBB
Procedure RefDraw(*layout.RefLayout, x, y, color, ground)
  Protected i
  GdiFlush_()
  DisableDebugger
  For i = 0 To #RefW * #RefH - 1 : PokeL(*RefBits + i * 4, ground) : Next
  EnableDebugger
  RefColor = RGB(color >> 16 & 255, color >> 8 & 255, color & 255)
  RefCheck(*layout\Draw(0, ?RefRenderer, x, y), #PB_Compiler_Line)
  GdiFlush_()
EndProcedure
