# Constants.ps1 - erzeugt src\abi\sdk.inc und tests\Uia.pbi aus den Headern des Windows SDK
#
#   tools\Constants.ps1           schreibt die Dateien neu
#   tools\Constants.ps1 -Check    vergleicht nur; 0 = gleich, 1 = verschieden, 2 = SDK fehlt
#
# Was gebraucht wird, steht in $use. Beide Dateien gehören ins Git, der Build braucht kein SDK.

param([switch]$Check)

. (Join-Path $PSScriptRoot 'Common.ps1')

$SdkVersion = '10.0.26100.0'
$SdkInclude = "C:\Program Files (x86)\Windows Kits\10\Include\$SdkVersion"
$Target     = "$ProjectRoot\src\abi\sdk.inc"
$ClientTarget     = "$ProjectRoot\tests\Uia.pbi"
$ClientInterfaces = 'IUIAutomationCondition', 'IUIAutomationElement', 'IUIAutomationElementArray', 'IUIAutomationTreeWalker',
                    'IUIAutomationEventHandler', 'IUIAutomationPropertyChangedEventHandler',
                    'IUIAutomationStructureChangedEventHandler', 'IUIAutomationFocusChangedEventHandler',
                    'IUIAutomationInvokePattern', 'IUIAutomationTogglePattern', 'IUIAutomationValuePattern',
                    'IUIAutomationRangeValuePattern', 'IUIAutomationSelectionPattern', 'IUIAutomationSelectionItemPattern',
                    'IUIAutomationExpandCollapsePattern', 'IUIAutomationScrollPattern', 'IUIAutomationScrollItemPattern',
                    'IUIAutomationTextRange', 'IUIAutomationTextRangeArray', 'IUIAutomationTextPattern',
                    'IUIAutomationGridPattern', 'IUIAutomationGridItemPattern', 'IUIAutomationTablePattern',
                    'IUIAutomationTableItemPattern', 'IUIAutomationCacheRequest', 'IUIAutomation', 'IUIAutomation2'

$use = @{
    Methods = [ordered]@{
        IUnknown                 = 'Release'
        IDWriteFactory2          = 'QueryInterface', 'CreateTextFormat', 'CreateEllipsisTrimmingSign', 'CreateTextLayout',
                                   'CreateGlyphRunAnalysis', 'GetSystemFontCollection', 'CreateTypography'
        IDWriteTypography        = , 'AddFontFeature'
        IDWriteFactory5          = 'RegisterFontFileLoader', 'UnregisterFontFileLoader', 'CreateFontCollectionFromFontSet',
                                   'CreateFontSetBuilder', 'CreateInMemoryFontFileLoader'
        IDWriteInMemoryFontFileLoader = , 'CreateInMemoryFontFileReference'
        IDWriteFontFile          = , 'Analyze'
        IDWriteFontSetBuilder1   = 'AddFontSet', 'CreateFontSet', 'AddFontFile'
        IDWriteFontCollection    = 'GetFontFamilyCount', 'GetFontFamily', 'FindFamilyName'
        IDWriteFontFamily        = 'GetFamilyNames', 'GetFirstMatchingFont'
        IDWriteLocalizedStrings  = 'GetStringLength', 'GetString'
        IDWriteFont              = 'GetWeight', 'GetStretch', 'GetStyle'
        IDWriteFontFace          = 'GetMetrics', 'GetGlyphRunOutline'
        ID2D1SimplifiedGeometrySink = , 'Close'
        IDWriteTextLayout1       = , 'SetCharacterSpacing'
        IDWriteTextLayout        = 'QueryInterface', 'SetTextAlignment', 'SetParagraphAlignment', 'SetWordWrapping', 'SetTrimming',
                                   'SetMaxWidth', 'SetMaxHeight', 'SetTypography', 'SetLineSpacing', 'Draw', 'GetLineMetrics', 'GetMetrics', 'GetClusterMetrics', 'HitTestPoint',
                                   'HitTestTextPosition', 'HitTestTextRange'
        IDWriteGlyphRunAnalysis  = 'GetAlphaTextureBounds', 'CreateAlphaTexture'
        IDWriteInlineObject      = , 'Draw'
        IDataObject              = 'GetData', 'QueryGetData'
        IWICImagingFactory       = 'CreateStream', 'CreateDecoderFromStream', 'CreateFormatConverter'
        IWICStream               = , 'InitializeFromMemory'
        IWICBitmapDecoder        = , 'GetFrame'
        IWICBitmapFrameDecode    = 'GetSize', 'GetMetadataQueryReader'
        IWICMetadataQueryReader  = , 'GetMetadataByName'
        IWICFormatConverter      = 'Initialize', 'CopyPixels'
        IDWriteTextRenderer      = 'QueryInterface', 'AddRef', 'Release', 'IsPixelSnappingDisabled',
                                   'GetCurrentTransform', 'GetPixelsPerDip', 'DrawGlyphRun', 'DrawUnderline',
                                   'DrawStrikethrough', 'DrawInlineObject'
    }
    # UI Automation: Schnittstellen, die AsmUI selbst anbietet. Erzeugt wird die Länge der VTable
    Provide = 'IRawElementProviderSimple', 'IRawElementProviderFragment', 'IRawElementProviderFragmentRoot',
              'IInvokeProvider', 'IToggleProvider', 'IValueProvider', 'IRangeValueProvider', 'ISelectionProvider',
              'ISelectionItemProvider', 'IExpandCollapseProvider', 'IScrollProvider', 'IScrollItemProvider',
              'ITextProvider', 'ITextRangeProvider', 'IGridProvider', 'IGridItemProvider', 'ITableProvider',
              'ITableItemProvider'
    # Ziehen und Ablegen: ebenso, aber ohne Deklaration für die Tests, PureBasic kennt sie schon
    Drag    = 'IDropTarget', 'IDropSource', 'IDataObject'
    Guids   = 'IDWriteFactory2', 'IDWriteFactory5', 'IUnknown', 'IDWriteTextLayout1'
    # DEFINE_GUID in wincodec.h
    Formats = , 'GUID_WICPixelFormat32bppPBGRA'
    # const long in UIAutomationClient.h
    Uia     = 'UIA_InvokePatternId', 'UIA_SelectionPatternId', 'UIA_ValuePatternId', 'UIA_RangeValuePatternId',
              'UIA_ScrollPatternId', 'UIA_ExpandCollapsePatternId', 'UIA_SelectionItemPatternId', 'UIA_TextPatternId',
              'UIA_TogglePatternId', 'UIA_ScrollItemPatternId', 'UIA_GridPatternId', 'UIA_GridItemPatternId',
              'UIA_TablePatternId', 'UIA_TableItemPatternId', 'UIA_ItemStatusPropertyId',
              'UIA_MenuClosedEventId',
              'UIA_AutomationFocusChangedEventId', 'UIA_Invoke_InvokedEventId', 'UIA_SelectionItem_ElementSelectedEventId',
              'UIA_SelectionItem_ElementAddedToSelectionEventId', 'UIA_SelectionItem_ElementRemovedFromSelectionEventId',
              'UIA_Selection_InvalidatedEventId',
              'UIA_Text_TextChangedEventId', 'UIA_Text_TextSelectionChangedEventId',
              'UIA_ControlTypePropertyId', 'UIA_LocalizedControlTypePropertyId', 'UIA_NamePropertyId',
              'UIA_AcceleratorKeyPropertyId', 'UIA_AccessKeyPropertyId', 'UIA_HasKeyboardFocusPropertyId', 'UIA_IsKeyboardFocusablePropertyId',
              'UIA_IsEnabledPropertyId', 'UIA_HelpTextPropertyId', 'UIA_IsControlElementPropertyId',
              'UIA_IsContentElementPropertyId', 'UIA_LabeledByPropertyId', 'UIA_IsPasswordPropertyId',
              'UIA_IsOffscreenPropertyId', 'UIA_OrientationPropertyId', 'UIA_FrameworkIdPropertyId',
              'UIA_ValueValuePropertyId', 'UIA_RangeValueValuePropertyId', 'UIA_ExpandCollapseExpandCollapseStatePropertyId',
              'UIA_ToggleToggleStatePropertyId', 'UIA_PositionInSetPropertyId', 'UIA_SizeOfSetPropertyId',
              'UIA_ButtonControlTypeId', 'UIA_CheckBoxControlTypeId', 'UIA_ComboBoxControlTypeId', 'UIA_EditControlTypeId',
              'UIA_ImageControlTypeId', 'UIA_ListItemControlTypeId', 'UIA_ListControlTypeId', 'UIA_MenuControlTypeId',
              'UIA_MenuItemControlTypeId', 'UIA_ProgressBarControlTypeId', 'UIA_RadioButtonControlTypeId',
              'UIA_SliderControlTypeId', 'UIA_TextControlTypeId', 'UIA_ToolTipControlTypeId', 'UIA_PaneControlTypeId',
              'UIA_SeparatorControlTypeId', 'UIA_TabControlTypeId', 'UIA_TabItemControlTypeId', 'UIA_GroupControlTypeId',
              'UIA_SpinnerControlTypeId', 'UIA_MenuBarControlTypeId', 'UIA_CustomControlTypeId',
              'UIA_DataGridControlTypeId', 'UIA_DataItemControlTypeId', 'UIA_HeaderControlTypeId', 'UIA_HeaderItemControlTypeId',
              'UIA_HeadingLevelPropertyId', 'UIA_LandmarkTypePropertyId', 'UIA_LocalizedLandmarkTypePropertyId',
              'UIA_LiveSettingPropertyId', 'UIA_LiveRegionChangedEventId', 'HeadingLevel_None', 'HeadingLevel9',
              'UIA_CustomLandmarkTypeId', 'UIA_FormLandmarkTypeId', 'UIA_MainLandmarkTypeId',
              'UIA_NavigationLandmarkTypeId', 'UIA_SearchLandmarkTypeId',
              'UIA_FontNameAttributeId', 'UIA_FontSizeAttributeId', 'UIA_IsReadOnlyAttributeId'
    UiaEnums = 'ProviderOptions_ServerSideProvider', 'ProviderOptions_UseComThreading', 'NavigateDirection_Parent',
              'NavigateDirection_NextSibling', 'NavigateDirection_PreviousSibling', 'NavigateDirection_FirstChild',
              'NavigateDirection_LastChild', 'ExpandCollapseState_Collapsed',
              'ExpandCollapseState_Expanded', 'OrientationType_Horizontal', 'OrientationType_Vertical', 'ScrollAmount_LargeDecrement',
              'ScrollAmount_SmallDecrement', 'ScrollAmount_NoAmount', 'ScrollAmount_LargeIncrement',
              'ScrollAmount_SmallIncrement', 'StructureChangeType_ChildrenInvalidated', 'RowOrColumnMajor_RowMajor', 'SupportedTextSelection_Single',
              'TextUnit_Character', 'TextUnit_Word', 'TextUnit_Line', 'TextUnit_Paragraph', 'TextUnit_Document', 'TextPatternRangeEndpoint_Start',
              'VT_EMPTY', 'VT_UI2', 'VT_I4', 'VT_R8', 'VT_BSTR', 'VT_BOOL', 'VT_UNKNOWN', 'APTTYPE_MTA',
              'TYMED_HGLOBAL', 'DVASPECT_CONTENT',
              'WICDecodeMetadataCacheOnDemand', 'WICBitmapDitherTypeNone', 'WICBitmapPaletteTypeCustom'
    Structs = 'DWRITE_GLYPH_RUN', 'DWRITE_FONT_METRICS', 'DWRITE_TEXT_METRICS', 'DWRITE_TRIMMING', 'DWRITE_HIT_TEST_METRICS', 'DWRITE_CLUSTER_METRICS', 'DWRITE_LINE_METRICS'
    Enums   = 'DWRITE_FONT_FEATURE_TAG_TABULAR_FIGURES', 'DWRITE_FACTORY_TYPE_SHARED', 'DWRITE_FONT_STYLE_NORMAL', 'DWRITE_FONT_STYLE_ITALIC',
              'DWRITE_FONT_STRETCH_NORMAL', 'DWRITE_TEXT_ALIGNMENT_LEADING', 'DWRITE_TEXT_ALIGNMENT_TRAILING',
              'DWRITE_TEXT_ALIGNMENT_CENTER', 'DWRITE_PARAGRAPH_ALIGNMENT_NEAR', 'DWRITE_PARAGRAPH_ALIGNMENT_FAR',
              'DWRITE_PARAGRAPH_ALIGNMENT_CENTER', 'DWRITE_WORD_WRAPPING_WRAP', 'DWRITE_WORD_WRAPPING_NO_WRAP', 'DWRITE_LINE_SPACING_METHOD_UNIFORM',
              'DWRITE_TRIMMING_GRANULARITY_CHARACTER', 'DWRITE_RENDERING_MODE_NATURAL_SYMMETRIC',
              'DWRITE_GRID_FIT_MODE_DEFAULT', 'DWRITE_TEXT_ANTIALIAS_MODE_GRAYSCALE', 'DWRITE_TEXTURE_ALIASED_1x1',
              'DWMWA_USE_IMMERSIVE_DARK_MODE'
    Defines = [ordered]@{
        'shared\winerror.h'  = 'E_NOINTERFACE', 'E_FAIL', 'E_OUTOFMEMORY', 'E_INVALIDARG', 'E_NOTIMPL', 'DV_E_FORMATETC',
                               'OLE_E_ADVISENOTSUPPORTED', 'DATA_S_SAMEFORMATETC', 'DRAGDROP_S_DROP',
                               'DRAGDROP_S_CANCEL', 'DRAGDROP_S_USEDEFAULTCURSORS'
        'um\oleidl.h'        = 'DROPEFFECT_NONE', 'DROPEFFECT_COPY', 'DROPEFFECT_MOVE', 'DROPEFFECT_LINK'
        'um\libloaderapi.h'  = 'LOAD_LIBRARY_SEARCH_SYSTEM32', 'GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS',
                               'GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT', 'GET_MODULE_HANDLE_EX_FLAG_PIN'
        'um\UIAutomationCoreApi.h' = 'UIA_E_ELEMENTNOTENABLED', 'UIA_E_ELEMENTNOTAVAILABLE', 'UIA_E_INVALIDOPERATION',
                               'UiaAppendRuntimeId', 'UiaRootObjectId'
        'um\winnls.h'        = 'LOCALE_NAME_MAX_LENGTH', 'LOCALE_SDECIMAL', 'NORM_IGNORECASE', 'SORT_DIGITSASNUMBERS', 'CT_CTYPE1', 'C1_ALPHA', 'C1_DIGIT', 'CT_CTYPE3', 'C3_NONSPACING', 'C3_VOWELMARK', 'CSTR_EQUAL'
        'um\wincodec.h'      = , 'WINCODEC_SDK_VERSION1'
        'um\fileapi.h'       = , 'OPEN_EXISTING'
        'um\handleapi.h'     = , 'INVALID_HANDLE_VALUE'
        'um\winnt.h'         = 'GENERIC_READ', 'FILE_SHARE_READ', 'FILE_SHARE_WRITE', 'FILE_SHARE_DELETE', 'FILE_ATTRIBUTE_NORMAL',
                               'LOCALE_NAME_MAX_LENGTH', 'LANG_GERMAN', 'PAGE_EXECUTE', 'PAGE_EXECUTE_READ',
                               'PAGE_EXECUTE_READWRITE', 'PAGE_EXECUTE_WRITECOPY', 'DLL_PROCESS_ATTACH'
        'um\wingdi.h'        = 'BI_RGB', 'DIB_RGB_COLORS', 'OBJ_BITMAP'
        'um\winbase.h'       = , 'GMEM_MOVEABLE'
        'um\winreg.h'        = 'HKEY_CURRENT_USER', 'RRF_RT_REG_DWORD'
        'um\imm.h'           = 'GCS_COMPSTR', 'GCS_COMPATTR', 'GCS_CURSORPOS', 'GCS_RESULTSTR', 'NI_COMPOSITIONSTR',
                               'CPS_CANCEL', 'CFS_POINT', 'CFS_EXCLUDE', 'ISC_SHOWUICOMPOSITIONWINDOW',
                               'IACE_DEFAULT', 'ATTR_TARGET_CONVERTED', 'ATTR_TARGET_NOTCONVERTED'
        'um\winuser.h'       = 'WS_CHILD', 'WS_VISIBLE', 'WS_CLIPSIBLINGS', 'WS_TABSTOP', 'GWL_STYLE', 'GA_ROOT', 'GWLP_USERDATA',
                               'SWP_NOZORDER', 'SWP_NOACTIVATE', 'COLOR_3DFACE', 'COLOR_BTNFACE', 'IDC_ARROW',
                               'COLOR_BTNTEXT', 'COLOR_HIGHLIGHT', 'COLOR_HIGHLIGHTTEXT', 'COLOR_GRAYTEXT', 'SPI_GETHIGHCONTRAST',
                               'HCF_HIGHCONTRASTON', 'WM_GETOBJECT', 'WM_THEMECHANGED', 'WM_SYSCOLORCHANGE',
                               'WM_WININICHANGE', 'WM_SETTINGCHANGE', 'WM_NCACTIVATE', 'WS_ACTIVECAPTION', 'WM_DWMCOLORIZATIONCOLORCHANGED',
                               'TME_LEAVE', 'WH_GETMESSAGE', 'HC_ACTION', 'PM_REMOVE',
                               'VK_TAB', 'VK_SHIFT', 'VK_CONTROL', 'VK_SPACE', 'VK_RETURN', 'VK_LEFT', 'VK_RIGHT',
                               'VK_UP', 'VK_DOWN', 'VK_PRIOR', 'VK_NEXT', 'VK_HOME', 'VK_END', 'VK_BACK',
                               'VK_DELETE', 'VK_INSERT', 'VK_MENU', 'IDC_IBEAM', 'IDC_SIZEWE', 'IDC_SIZENS', 'IDC_SIZEALL', 'IDC_HAND', 'IDC_CROSS',
                               'IDC_NO', 'IDC_WAIT', 'IDC_HELP', 'HTCLIENT', 'CF_UNICODETEXT',
                               'SM_CXDOUBLECLK', 'SM_CYDOUBLECLK', 'SPI_GETCARETWIDTH', 'SPI_GETMENUSHOWDELAY', 'SPI_GETKEYBOARDCUES',
                               'SPI_GETCLIENTAREAANIMATION', 'SM_CXDRAG', 'SM_CYDRAG', 'SM_SWAPBUTTON', 'WM_DESTROY', 'WM_MBUTTONUP', 'MK_LBUTTON', 'MK_RBUTTON',
                               'VK_LBUTTON', 'VK_RBUTTON', 'CF_HDROP',
                               'WS_POPUP', 'WS_EX_NOACTIVATE', 'WS_EX_TOOLWINDOW', 'CS_DROPSHADOW', 'SW_HIDE',
                               'SWP_SHOWWINDOW', 'SWP_NOOWNERZORDER', 'MONITOR_DEFAULTTONEAREST', 'MA_NOACTIVATE',
                               'HTTRANSPARENT', 'EVENT_SYSTEM_FOREGROUND', 'WINEVENT_OUTOFCONTEXT',
                               'VK_ESCAPE', 'VK_F4', 'VK_F10', 'VK_APPS', 'WM_NULL', 'WM_SYSKEYDOWN', 'WM_SYSKEYUP', 'WM_SYSCHAR', 'VK_F1', 'VK_F24', 'WM_TIMER', 'WM_NCHITTEST',
                               'WM_MOUSEACTIVATE', 'WM_RBUTTONDOWN', 'WM_RBUTTONUP', 'WM_MBUTTONDOWN', 'WM_XBUTTONDOWN',
                               'WM_LBUTTONDBLCLK', 'WM_RBUTTONDBLCLK', 'WM_MBUTTONDBLCLK', 'WM_XBUTTONDBLCLK',
                               'WM_NCLBUTTONDOWN', 'WM_NCRBUTTONDOWN', 'WM_NCMBUTTONDOWN', 'WM_NCXBUTTONDOWN',
                               'WM_NCLBUTTONDBLCLK', 'WM_NCRBUTTONDBLCLK', 'WM_NCMBUTTONDBLCLK',
                               'WM_PAINT', 'WM_ERASEBKGND', 'WM_PRINTCLIENT', 'WM_MOUSEMOVE', 'WM_MOUSELEAVE',
                               'WM_LBUTTONDOWN', 'WM_LBUTTONUP', 'WM_CAPTURECHANGED', 'WM_KEYDOWN', 'WM_KEYUP',
                               'WM_CHAR', 'WM_SETFOCUS', 'WM_KILLFOCUS', 'WM_NCDESTROY', 'WM_USER',
                               'WM_DPICHANGED_AFTERPARENT', 'WM_SETCURSOR', 'WM_CONTEXTMENU', 'WM_MOUSEWHEEL', 'WM_MOUSEHWHEEL', 'WHEEL_DELTA', 'MK_CONTROL', 'MK_SHIFT', 'SPI_GETWHEELSCROLLLINES', 'WM_IME_SETCONTEXT',
                               'WM_IME_STARTCOMPOSITION', 'WM_IME_COMPOSITION', 'WM_IME_ENDCOMPOSITION',
                               'WM_APP', 'WM_GETDLGCODE', 'DLGC_WANTARROWS', 'DLGC_WANTCHARS', 'DLGC_WANTALLKEYS', 'GWLP_WNDPROC', 'HWND_MESSAGE'
    }
    # Strukturen mit Zeigern; Reihenfolge so, dass enthaltene Strukturen zuerst kommen
    Records = [ordered]@{
        'shared\windef.h' = 'RECT', 'POINT'
        'um\winuser.h'    = 'WNDCLASSEXW', 'PAINTSTRUCT', 'TRACKMOUSEEVENT', 'MSG', 'MONITORINFO', 'HIGHCONTRASTW', 'WINDOWINFO'
        'um\wingdi.h'     = 'BITMAPINFOHEADER', 'RGNDATAHEADER', 'BITMAP'
        'um\imm.h'        = 'COMPOSITIONFORM', 'CANDIDATEFORM'
        'um\winnt.h'      = , 'MEMORY_BASIC_INFORMATION'
        'um\objidl.h'     = 'FORMATETC', 'STGMEDIUM'
        'um\ShlObj_core.h' = , 'DROPFILES'
    }
}

if (-not (Test-Path -LiteralPath $SdkInclude)) { Write-Host "SDK fehlt: $SdkInclude"; exit 2 }

function Read-Header([string]$Name) {
    # Kommentare entfernen, sonst zählen Beispiele darin mit
    [System.IO.File]::ReadAllText("$SdkInclude\$Name") -replace '(?s)/\*.*?\*/', '' -replace '//[^\r\n]*', ''
}

$out = New-Object System.Collections.Generic.List[string]
$out.Add("; abi/sdk.inc - Konstanten, GUIDs, Strukturen und COM-Offsets von Windows")
$out.Add("; Erzeugt von tools\Constants.ps1 aus dem Windows SDK $SdkVersion. Nicht von Hand ändern.")
$out.Add('')

try {
    foreach ($file in $use.Defines.Keys) {
        # Der erste Treffer gilt; winerror.h führt danach Werte für alte 16-Bit-Systeme auf
        $defines = @{}
        $pattern = '(?m)^[ \t]*#[ \t]*define[ \t]+(\w+)[ \t]+(?:_HRESULT_TYPEDEF_|MAKEINTRESOURCE|\(\(HWND\)|\(\(HANDLE\)\(LONG_PTR\)|\(\( HKEY \) \(ULONG_PTR\)\(\(LONG\))?\(? ?' +
                   '(-?\d+|0x[0-9A-Fa-f]+|COLOR_\w+|WM_\w+)L?\)?(?:\s*\))?[ \t]*\r?$'
        foreach ($found in [regex]::Matches((Read-Header $file), $pattern)) {
            $name = $found.Groups[1].Value
            if (-not $defines.ContainsKey($name)) { $defines[$name] = $found.Groups[2].Value }
        }
        foreach ($name in $use.Defines[$file]) {
            $line = "$name = $($defines[$name])"
            if ($defines.ContainsKey($name) -and -not $out.Contains($line)) { $out.Add($line) }
        }
    }

    # Größe und Ausrichtung je Typ; alles andere muss ein Zeiger oder Handle sein
    $sizes = @{ BYTE = 1; WORD = 2; DWORD = 4; LONG = 4; UINT = 4; int = 4; BOOL = 4; ATOM = 2; CLIPFORMAT = 2 }
    $aligns = $sizes.Clone()
    foreach ($file in $use.Records.Keys) {
        # Zeiger sind alle gleich groß, und in der Union von STGMEDIUM steht nichts anderes
        $header = (Read-Header $file) -replace '(?s)\bunion\s*\{[^{}]*\bHGLOBAL\s+(\w+)\s*;[^{}]*\}\s*\w+\s*;', 'PVOID $1;' `
                                      -replace '(?m)^([ \t]*)\w+[ \t]*\*[ \t]*(\w+)[ \t]*;', '$1PVOID $2;'
        foreach ($name in $use.Records[$file]) {
            $match = [regex]::Match($header, "(?s)typedef\s+struct\s+\w+\s*\{([^{}]*)\}\s*u?$name\b")
            if (-not $match.Success) { throw "struct $name nicht gefunden" }
            $out.Add('')
            $out.Add("struct $name")
            $offset = 0; $largest = 1; $pads = 0
            $body = $match.Groups[1].Value -replace '(?s)#ifdef _MAC.*?#endif', '' -replace '(?m)^[ \t]*#(if defined ?\(_WIN64\)|endif)[^\r\n]*', ''
            foreach ($field in $body -split ';' | ForEach-Object Trim | Where-Object { $_ }) {
                if ($field -notmatch '^(\w+)\s+(\w+)\s*(?:\[(\d+)\])?$') { throw "${name}: '$field' ist unbekannt" }
                $type, $label = $Matches[1], $Matches[2]
                $count = if ($Matches.ContainsKey(3)) { [int]$Matches[3] } else { 1 }
                if (-not $sizes.ContainsKey($type)) {
                    if ($type -cnotmatch '^(H[A-Z]+|LP\w+|[WL]PARAM|WNDPROC|PVOID|SIZE_T)$') { throw "${name}: Typ $type ist unbekannt" }
                    $sizes[$type] = $aligns[$type] = 8
                }
                $gap = (-$offset) -band ($aligns[$type] - 1)
                if ($gap) { $out.Add("  pad$pads rb $gap"); $pads++ }
                if ($label -cmatch '^(time)$') { $label = "msg_$label" }       # in FASM belegt
                if ($sizes[$type] -in 1, 2, 4, 8 -and $type -notin 'POINT', 'RECT') {
                    $letter = @{ 1 = 'b'; 2 = 'w'; 4 = 'd'; 8 = 'q' }[$sizes[$type]]
                    $out.Add($(if ($count -eq 1) { "  $label d$letter ?" } else { "  $label r$letter $count" }))
                }
                else { $out.Add("  $label $type") }
                $offset += $gap + $sizes[$type] * $count
                $largest = [Math]::Max($largest, $aligns[$type])
            }
            $gap = (-$offset) -band ($largest - 1)
            if ($gap) { $out.Add("  pad$pads rb $gap") }
            $out.Add('ends')
            $sizes[$name] = $offset + $gap
            $aligns[$name] = $largest
        }
    }

    $dwrite = (Read-Header 'um\dwrite.h') + (Read-Header 'um\dwrite_1.h') + (Read-Header 'um\dwrite_2.h') + (Read-Header 'um\dwrite_3.h')

    $uiaCore = Read-Header 'um\UIAutomationCore.h'
    $uiaClient = Read-Header 'um\UIAutomationClient.h'

    # Werte zählen je enum hoch, solange keiner angegeben ist
    $values = @{}
    foreach ($enum in [regex]::Matches($dwrite + $uiaCore + (Read-Header 'shared\wtypes.h') + (Read-Header 'um\objidlbase.h') + (Read-Header 'um\objidl.h') + (Read-Header 'um\dwmapi.h') + (Read-Header 'um\wincodec.h'), '(?s)\benum\s+\w+\s*\{(.*?)\}')) {
        $next = 0
        foreach ($entry in $enum.Groups[1].Value -split ',') {
            if ($entry -notmatch '^\s*(\w+)\s*(?:=\s*(.+?)\s*)?$') { continue }
            $name = $Matches[1]
            if ($Matches.ContainsKey(2)) {
                $value = $Matches[2]
                if ($value -match '^(0x[0-9A-Fa-f]+|\d+)$') { $next = [int]$value }
                elseif ($values.ContainsKey($value)) { $next = $values[$value] }
                elseif ($value -match '^\(\s*(\w+)\s*\+\s*1\s*\)$') { $next = $values[$Matches[1]] + 1 }
                else { continue }                      # Rechenausdruck, hier nicht gebraucht
            }
            $values[$name] = $next
            $next++
        }
    }
    # Vier Buchstaben, der erste im niedrigsten Byte
    foreach ($found in [regex]::Matches($dwrite, "(\w+)\s*=\s*DWRITE_MAKE_OPENTYPE_TAG\('(.)','(.)','(.)','(.)'\)")) {
        $values[$found.Groups[1].Value] = [BitConverter]::ToInt32([byte[]](2..5 | ForEach-Object { [byte][char]$found.Groups[$_].Value }), 0)
    }
    $out.Add('')
    foreach ($name in $use.Enums + $use.UiaEnums) {
        if (-not $values.ContainsKey($name)) { throw "$name nicht gefunden" }
        $out.Add("$name = $($values[$name])")
    }

    $uia = @{}
    foreach ($found in [regex]::Matches($uiaClient, '(?m)^const long ((?:UIA_|HeadingLevel)\w+)\s*=\s*(\d+);')) {
        $uia[$found.Groups[1].Value] = $found.Groups[2].Value
    }
    foreach ($name in $use.Uia) {
        if (-not $uia.ContainsKey($name)) { throw "$name nicht gefunden" }
        $out.Add("$name = $($uia[$name])")
    }

    foreach ($name in $use.Structs) {
        if ($dwrite -notmatch "(?s)\bstruct\s+$name\s*\{(.*?)\};") { throw "struct $name nicht gefunden" }
        $out.Add('')
        $out.Add("struct $name")
        foreach ($field in $Matches[1] -split ';' | ForEach-Object Trim | Where-Object { $_ }) {
            # Bits liegen zusammen in einem Wort hinter dem letzten Feld
            if ($field -match '^UINT16\s+(\w+)\s*:\s*\d+$') {
                if (-not $out[$out.Count - 1].StartsWith('  bits ')) { $out.Add('  bits dw ?') }
                continue
            }
            if ($field -match '^U?INT16\s+(\w+)$') { $out.Add("  $($Matches[1]) dw ?"); continue }
            if ($field -match '\*\s*(\w+)$') { $out.Add("  $($Matches[1]) dq ?"); continue }
            # Sonst nur Typen mit 4 Byte, dann liegt auch jeder Zeiger ohne Lücke: Zahlen und Aufzählungen
            if ($field -notmatch '^(FLOAT|UINT32|BOOL|DWRITE_\w+)\s+(\w+)$') { throw "${name}: '$field' ist unbekannt" }
            $out.Add("  $($Matches[2]) dd ?")
        }
        $out.Add('ends')
    }

    # Methoden in der Reihenfolge der Deklaration, geerbte zuerst
    $interfaces = @{ IUnknown = [pscustomobject]@{ Guid = '00000000-0000-0000-c000-000000000046'
                                                   Methods = @('QueryInterface', 'AddRef', 'Release') } }
    $pattern = '(?s)interface\s+(?:DWRITE|DX)_DECLARE_INTERFACE\("([^"]+)"\)\s+(\w+)\s*:\s*public\s+(\w+)\s*\{(.*?)\};'
    foreach ($found in [regex]::Matches($dwrite + (Read-Header 'um\d2d1.h'), $pattern)) {
        $name = $found.Groups[2].Value
        $own = @([regex]::Matches($found.Groups[4].Value, 'STDMETHOD(?:_\([^,]+,\s*|\()(\w+)\)') |
                 ForEach-Object { $_.Groups[1].Value })
        # MSVC ordnet überladene Methoden derselben Schnittstelle anders an, untereinander und beim ersten Vorkommen. Stehen
        # sie schon hintereinander, behalten alle übrigen ihren Platz, sonst ist keiner sicher
        $double = @($own | Group-Object | Where-Object Count -gt 1 | ForEach-Object Name)
        foreach ($method in $double) {
            if ([Array]::LastIndexOf($own, $method) - [Array]::IndexOf($own, $method) -ne @($own -ceq $method).Count - 1) { $double = $own }
        }
        $own = @($own | ForEach-Object { if ($double -ccontains $_) { "?$_" } else { $_ } })
        $interfaces[$name] = [pscustomobject]@{
            Guid    = $found.Groups[1].Value
            Methods = @($interfaces[$found.Groups[3].Value].Methods) + $own
        }
    }
    # MIDL schreibt dieselbe Angabe anders auf
    $signatures = @{}
    $pattern = '(?s)MIDL_INTERFACE\("([^"]+)"\)\s+(\w+)\s*:\s*public\s+(\w+)\s*\{(.*?)\};'
    foreach ($found in [regex]::Matches($uiaCore + $uiaClient + (Read-Header 'um\oleidl.h') + (Read-Header 'um\objidl.h') + (Read-Header 'um\wincodec.h'), $pattern)) {
        $name = $found.Groups[2].Value
        $methods = [regex]::Matches($found.Groups[4].Value, '(?s)STDMETHODCALLTYPE\s+(\w+)\s*\((.*?)\)\s*=\s*0')
        $signatures[$name] = $methods
        $interfaces[$name] = [pscustomobject]@{
            Guid    = $found.Groups[1].Value
            Base    = $found.Groups[3].Value
            Methods = @($interfaces[$found.Groups[3].Value].Methods) + @($methods | ForEach-Object { $_.Groups[1].Value })
        }
    }
    $out.Add('')
    $out.Add('; Abstand der Methode in der VTable, bei Überladungen die zuletzt deklarierte')
    foreach ($name in $use.Methods.Keys) {
        foreach ($method in $use.Methods[$name]) {
            $index = [Array]::LastIndexOf($interfaces[$name].Methods, $method)
            if ($index -lt 0) { throw "$name.$method nicht gefunden oder nicht eindeutig" }
            $out.Add("$name.$method = 8*$index")
        }
    }

    foreach ($name in $use.Provide + $use.Drag) {
        $out.Add("$name.end = 8*$($interfaces[$name].Methods.Count)")
    }

    $out.Add('')
    $out.Add('macro sdk_guids')
    $out.Add('{')
    foreach ($name in $use.Guids + $use.Provide + $use.Drag) {
        $part = $interfaces[$name].Guid.ToUpperInvariant() -split '-'
        $bytes = ($part[3] + $part[4]) -replace '(..)(?!$)', '0$1h,' -replace '(..)$', '0$1h'
        $out.Add("IID_$name dd 0$($part[0])h")
        $out.Add("  dw 0$($part[1])h,0$($part[2])h")
        $out.Add("  db $bytes")
    }
    $formats = Read-Header 'um\wincodec.h'
    foreach ($name in $use.Formats) {
        $found = [regex]::Match($formats, "DEFINE_GUID\($name,\s*0x(\w+),\s*0x(\w+),\s*0x(\w+),\s*([^)]*)\)")
        if (-not $found.Success) { throw "$name nicht gefunden" }
        $out.Add("$name dd 0$($found.Groups[1].Value)h")
        $out.Add("  dw 0$($found.Groups[2].Value)h,0$($found.Groups[3].Value)h")
        $out.Add("  db $($found.Groups[4].Value -replace '\s+', '')")
    }
    $out.Add('}')

    foreach ($list in $use.Defines.Values) {
        foreach ($name in $list) {
            if (-not ($out -match "^$name = ")) { throw "$name nicht gefunden" }
        }
    }
    # Deklarationen für den Client in tests\UiaClient.pbi
    $pb = New-Object System.Collections.Generic.List[string]
    $pb.Add('; Uia.pbi - Schnittstellen und Konstanten von UI Automation, nur für die Tests')
    $pb.Add("; Erzeugt von tools\Constants.ps1 aus dem Windows SDK $SdkVersion. Nicht von Hand ändern.")
    $pb.Add('')
    foreach ($name in $use.Provide + $ClientInterfaces) {
        $base = $interfaces[$name].Base
        $pb.Add("Interface $name Extends $base")
        foreach ($method in $signatures[$name]) {
            $index = 0
            $list = foreach ($part in $method.Groups[2].Value -split ',' | ForEach-Object Trim | Where-Object { $_ -and $_ -ne 'void' }) {
                $index++
                # VARIANT und UiaPoint als Wert übergibt x64 als Zeiger, REFIID ist einer, POINT in einem Register
                $type = if ($part -match '[*\[]|\b(BSTR|VARIANT|UiaPoint|UIA_HWND|HWND|LPCWSTR|REFIID|REFGUID)\b') { 'i' }
                        elseif ($part -match '\bdouble\b') { 'd' } elseif ($part -match '\bPOINT\b') { 'q' } else { 'l' }
                "a$index.$type"
            }
            $pb.Add("  $($method.Groups[1].Value).l($($list -join ', '))")
        }
        $pb.Add('EndInterface')
        $pb.Add('')
    }
    foreach ($name in $uia.Keys | Sort-Object) { $pb.Add("#$name = $($uia[$name])") }
    $pattern = '^(ProviderOptions|NavigateDirection|ScrollAmount|SupportedTextSelection|TextUnit|TextPatternRangeEndpoint)_'
    foreach ($name in $values.Keys | Where-Object { $_ -match $pattern } | Sort-Object) { $pb.Add("#$name = $($values[$name])") }
    $class = [regex]::Match($uiaClient, 'DECLSPEC_UUID\("([^"]+)"\)\s*CUIAutomation8;').Groups[1].Value
    if (-not $class) { throw 'CUIAutomation8 nicht gefunden' }
    $pb.Add('')
    $pb.Add('DataSection')
    foreach ($name in @('CUIAutomation8', 'IUnknown') + $use.Provide + $ClientInterfaces) {
        $guid = if ($name -eq 'CUIAutomation8') { $class } else { $interfaces[$name].Guid }
        $part = $guid.ToUpperInvariant() -split '-'
        $bytes = ($part[3] + $part[4]) -replace '(..)(?!$)', '$$$1,' -replace '(..)$', '$$$1'
        $pb.Add("  Guid_${name}: : Data.l `$$($part[0]) : Data.w `$$($part[1]),`$$($part[2]) : Data.b $bytes")
    }
    $pb.Add('EndDataSection')

    $files = @(
        [pscustomobject]@{ Path = $Target; Text = ($out -join "`r`n") + "`r`n"; Bom = $false }
        [pscustomobject]@{ Path = $ClientTarget; Text = ($pb -join "`r`n") + "`r`n"; Bom = $true }
    )
    foreach ($file in $files) {
        if ($Check) {
            $old = [System.IO.File]::ReadAllText($file.Path) -replace '\r?\n', "`r`n"
            if ($old -cne $file.Text) { Write-Host "$($file.Path) passt nicht zum SDK"; exit 1 }
            continue
        }
        [System.IO.File]::WriteAllText($file.Path, $file.Text, (New-Object System.Text.UTF8Encoding $file.Bom))
        Write-Host "Geschrieben: $($file.Path)"
    }
    exit 0
}
catch {
    Write-Host "Constants FAIL: $($_.Exception.Message)"
    exit 1
}
