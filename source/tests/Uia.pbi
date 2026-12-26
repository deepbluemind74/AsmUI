; Uia.pbi - Schnittstellen und Konstanten von UI Automation, nur für die Tests
; Erzeugt von tools\Constants.ps1 aus dem Windows SDK 10.0.26100.0. Nicht von Hand ändern.

Interface IRawElementProviderSimple Extends IUnknown
  get_ProviderOptions.l(a1.i)
  GetPatternProvider.l(a1.l, a2.i)
  GetPropertyValue.l(a1.l, a2.i)
  get_HostRawElementProvider.l(a1.i)
EndInterface

Interface IRawElementProviderFragment Extends IUnknown
  Navigate.l(a1.l, a2.i)
  GetRuntimeId.l(a1.i)
  get_BoundingRectangle.l(a1.i)
  GetEmbeddedFragmentRoots.l(a1.i)
  SetFocus.l()
  get_FragmentRoot.l(a1.i)
EndInterface

Interface IRawElementProviderFragmentRoot Extends IUnknown
  ElementProviderFromPoint.l(a1.d, a2.d, a3.i)
  GetFocus.l(a1.i)
EndInterface

Interface IInvokeProvider Extends IUnknown
  Invoke.l()
EndInterface

Interface IToggleProvider Extends IUnknown
  Toggle.l()
  get_ToggleState.l(a1.i)
EndInterface

Interface IValueProvider Extends IUnknown
  SetValue.l(a1.i)
  get_Value.l(a1.i)
  get_IsReadOnly.l(a1.i)
EndInterface

Interface IRangeValueProvider Extends IUnknown
  SetValue.l(a1.d)
  get_Value.l(a1.i)
  get_IsReadOnly.l(a1.i)
  get_Maximum.l(a1.i)
  get_Minimum.l(a1.i)
  get_LargeChange.l(a1.i)
  get_SmallChange.l(a1.i)
EndInterface

Interface ISelectionProvider Extends IUnknown
  GetSelection.l(a1.i)
  get_CanSelectMultiple.l(a1.i)
  get_IsSelectionRequired.l(a1.i)
EndInterface

Interface ISelectionItemProvider Extends IUnknown
  Select.l()
  AddToSelection.l()
  RemoveFromSelection.l()
  get_IsSelected.l(a1.i)
  get_SelectionContainer.l(a1.i)
EndInterface

Interface IExpandCollapseProvider Extends IUnknown
  Expand.l()
  Collapse.l()
  get_ExpandCollapseState.l(a1.i)
EndInterface

Interface IScrollProvider Extends IUnknown
  Scroll.l(a1.l, a2.l)
  SetScrollPercent.l(a1.d, a2.d)
  get_HorizontalScrollPercent.l(a1.i)
  get_VerticalScrollPercent.l(a1.i)
  get_HorizontalViewSize.l(a1.i)
  get_VerticalViewSize.l(a1.i)
  get_HorizontallyScrollable.l(a1.i)
  get_VerticallyScrollable.l(a1.i)
EndInterface

Interface IScrollItemProvider Extends IUnknown
  ScrollIntoView.l()
EndInterface

Interface ITextProvider Extends IUnknown
  GetSelection.l(a1.i)
  GetVisibleRanges.l(a1.i)
  RangeFromChild.l(a1.i, a2.i)
  RangeFromPoint.l(a1.i, a2.i)
  get_DocumentRange.l(a1.i)
  get_SupportedTextSelection.l(a1.i)
EndInterface

Interface ITextRangeProvider Extends IUnknown
  Clone.l(a1.i)
  Compare.l(a1.i, a2.i)
  CompareEndpoints.l(a1.l, a2.i, a3.l, a4.i)
  ExpandToEnclosingUnit.l(a1.l)
  FindAttribute.l(a1.l, a2.i, a3.l, a4.i)
  FindText.l(a1.i, a2.l, a3.l, a4.i)
  GetAttributeValue.l(a1.l, a2.i)
  GetBoundingRectangles.l(a1.i)
  GetEnclosingElement.l(a1.i)
  GetText.l(a1.l, a2.i)
  Move.l(a1.l, a2.l, a3.i)
  MoveEndpointByUnit.l(a1.l, a2.l, a3.l, a4.i)
  MoveEndpointByRange.l(a1.l, a2.i, a3.l)
  Select.l()
  AddToSelection.l()
  RemoveFromSelection.l()
  ScrollIntoView.l(a1.l)
  GetChildren.l(a1.i)
EndInterface

Interface IGridProvider Extends IUnknown
  GetItem.l(a1.l, a2.l, a3.i)
  get_RowCount.l(a1.i)
  get_ColumnCount.l(a1.i)
EndInterface

Interface IGridItemProvider Extends IUnknown
  get_Row.l(a1.i)
  get_Column.l(a1.i)
  get_RowSpan.l(a1.i)
  get_ColumnSpan.l(a1.i)
  get_ContainingGrid.l(a1.i)
EndInterface

Interface ITableProvider Extends IUnknown
  GetRowHeaders.l(a1.i)
  GetColumnHeaders.l(a1.i)
  get_RowOrColumnMajor.l(a1.i)
EndInterface

Interface ITableItemProvider Extends IUnknown
  GetRowHeaderItems.l(a1.i)
  GetColumnHeaderItems.l(a1.i)
EndInterface

Interface IUIAutomationCondition Extends IUnknown
EndInterface

Interface IUIAutomationElement Extends IUnknown
  SetFocus.l()
  GetRuntimeId.l(a1.i)
  FindFirst.l(a1.l, a2.i, a3.i)
  FindAll.l(a1.l, a2.i, a3.i)
  FindFirstBuildCache.l(a1.l, a2.i, a3.i, a4.i)
  FindAllBuildCache.l(a1.l, a2.i, a3.i, a4.i)
  BuildUpdatedCache.l(a1.i, a2.i)
  GetCurrentPropertyValue.l(a1.l, a2.i)
  GetCurrentPropertyValueEx.l(a1.l, a2.l, a3.i)
  GetCachedPropertyValue.l(a1.l, a2.i)
  GetCachedPropertyValueEx.l(a1.l, a2.l, a3.i)
  GetCurrentPatternAs.l(a1.l, a2.i, a3.i)
  GetCachedPatternAs.l(a1.l, a2.i, a3.i)
  GetCurrentPattern.l(a1.l, a2.i)
  GetCachedPattern.l(a1.l, a2.i)
  GetCachedParent.l(a1.i)
  GetCachedChildren.l(a1.i)
  get_CurrentProcessId.l(a1.i)
  get_CurrentControlType.l(a1.i)
  get_CurrentLocalizedControlType.l(a1.i)
  get_CurrentName.l(a1.i)
  get_CurrentAcceleratorKey.l(a1.i)
  get_CurrentAccessKey.l(a1.i)
  get_CurrentHasKeyboardFocus.l(a1.i)
  get_CurrentIsKeyboardFocusable.l(a1.i)
  get_CurrentIsEnabled.l(a1.i)
  get_CurrentAutomationId.l(a1.i)
  get_CurrentClassName.l(a1.i)
  get_CurrentHelpText.l(a1.i)
  get_CurrentCulture.l(a1.i)
  get_CurrentIsControlElement.l(a1.i)
  get_CurrentIsContentElement.l(a1.i)
  get_CurrentIsPassword.l(a1.i)
  get_CurrentNativeWindowHandle.l(a1.i)
  get_CurrentItemType.l(a1.i)
  get_CurrentIsOffscreen.l(a1.i)
  get_CurrentOrientation.l(a1.i)
  get_CurrentFrameworkId.l(a1.i)
  get_CurrentIsRequiredForForm.l(a1.i)
  get_CurrentItemStatus.l(a1.i)
  get_CurrentBoundingRectangle.l(a1.i)
  get_CurrentLabeledBy.l(a1.i)
  get_CurrentAriaRole.l(a1.i)
  get_CurrentAriaProperties.l(a1.i)
  get_CurrentIsDataValidForForm.l(a1.i)
  get_CurrentControllerFor.l(a1.i)
  get_CurrentDescribedBy.l(a1.i)
  get_CurrentFlowsTo.l(a1.i)
  get_CurrentProviderDescription.l(a1.i)
  get_CachedProcessId.l(a1.i)
  get_CachedControlType.l(a1.i)
  get_CachedLocalizedControlType.l(a1.i)
  get_CachedName.l(a1.i)
  get_CachedAcceleratorKey.l(a1.i)
  get_CachedAccessKey.l(a1.i)
  get_CachedHasKeyboardFocus.l(a1.i)
  get_CachedIsKeyboardFocusable.l(a1.i)
  get_CachedIsEnabled.l(a1.i)
  get_CachedAutomationId.l(a1.i)
  get_CachedClassName.l(a1.i)
  get_CachedHelpText.l(a1.i)
  get_CachedCulture.l(a1.i)
  get_CachedIsControlElement.l(a1.i)
  get_CachedIsContentElement.l(a1.i)
  get_CachedIsPassword.l(a1.i)
  get_CachedNativeWindowHandle.l(a1.i)
  get_CachedItemType.l(a1.i)
  get_CachedIsOffscreen.l(a1.i)
  get_CachedOrientation.l(a1.i)
  get_CachedFrameworkId.l(a1.i)
  get_CachedIsRequiredForForm.l(a1.i)
  get_CachedItemStatus.l(a1.i)
  get_CachedBoundingRectangle.l(a1.i)
  get_CachedLabeledBy.l(a1.i)
  get_CachedAriaRole.l(a1.i)
  get_CachedAriaProperties.l(a1.i)
  get_CachedIsDataValidForForm.l(a1.i)
  get_CachedControllerFor.l(a1.i)
  get_CachedDescribedBy.l(a1.i)
  get_CachedFlowsTo.l(a1.i)
  get_CachedProviderDescription.l(a1.i)
  GetClickablePoint.l(a1.i, a2.i)
EndInterface

Interface IUIAutomationElementArray Extends IUnknown
  get_Length.l(a1.i)
  GetElement.l(a1.l, a2.i)
EndInterface

Interface IUIAutomationTreeWalker Extends IUnknown
  GetParentElement.l(a1.i, a2.i)
  GetFirstChildElement.l(a1.i, a2.i)
  GetLastChildElement.l(a1.i, a2.i)
  GetNextSiblingElement.l(a1.i, a2.i)
  GetPreviousSiblingElement.l(a1.i, a2.i)
  NormalizeElement.l(a1.i, a2.i)
  GetParentElementBuildCache.l(a1.i, a2.i, a3.i)
  GetFirstChildElementBuildCache.l(a1.i, a2.i, a3.i)
  GetLastChildElementBuildCache.l(a1.i, a2.i, a3.i)
  GetNextSiblingElementBuildCache.l(a1.i, a2.i, a3.i)
  GetPreviousSiblingElementBuildCache.l(a1.i, a2.i, a3.i)
  NormalizeElementBuildCache.l(a1.i, a2.i, a3.i)
  get_Condition.l(a1.i)
EndInterface

Interface IUIAutomationEventHandler Extends IUnknown
  HandleAutomationEvent.l(a1.i, a2.l)
EndInterface

Interface IUIAutomationPropertyChangedEventHandler Extends IUnknown
  HandlePropertyChangedEvent.l(a1.i, a2.l, a3.i)
EndInterface

Interface IUIAutomationStructureChangedEventHandler Extends IUnknown
  HandleStructureChangedEvent.l(a1.i, a2.l, a3.i)
EndInterface

Interface IUIAutomationFocusChangedEventHandler Extends IUnknown
  HandleFocusChangedEvent.l(a1.i)
EndInterface

Interface IUIAutomationInvokePattern Extends IUnknown
  Invoke.l()
EndInterface

Interface IUIAutomationTogglePattern Extends IUnknown
  Toggle.l()
  get_CurrentToggleState.l(a1.i)
  get_CachedToggleState.l(a1.i)
EndInterface

Interface IUIAutomationValuePattern Extends IUnknown
  SetValue.l(a1.i)
  get_CurrentValue.l(a1.i)
  get_CurrentIsReadOnly.l(a1.i)
  get_CachedValue.l(a1.i)
  get_CachedIsReadOnly.l(a1.i)
EndInterface

Interface IUIAutomationRangeValuePattern Extends IUnknown
  SetValue.l(a1.d)
  get_CurrentValue.l(a1.i)
  get_CurrentIsReadOnly.l(a1.i)
  get_CurrentMaximum.l(a1.i)
  get_CurrentMinimum.l(a1.i)
  get_CurrentLargeChange.l(a1.i)
  get_CurrentSmallChange.l(a1.i)
  get_CachedValue.l(a1.i)
  get_CachedIsReadOnly.l(a1.i)
  get_CachedMaximum.l(a1.i)
  get_CachedMinimum.l(a1.i)
  get_CachedLargeChange.l(a1.i)
  get_CachedSmallChange.l(a1.i)
EndInterface

Interface IUIAutomationSelectionPattern Extends IUnknown
  GetCurrentSelection.l(a1.i)
  get_CurrentCanSelectMultiple.l(a1.i)
  get_CurrentIsSelectionRequired.l(a1.i)
  GetCachedSelection.l(a1.i)
  get_CachedCanSelectMultiple.l(a1.i)
  get_CachedIsSelectionRequired.l(a1.i)
EndInterface

Interface IUIAutomationSelectionItemPattern Extends IUnknown
  Select.l()
  AddToSelection.l()
  RemoveFromSelection.l()
  get_CurrentIsSelected.l(a1.i)
  get_CurrentSelectionContainer.l(a1.i)
  get_CachedIsSelected.l(a1.i)
  get_CachedSelectionContainer.l(a1.i)
EndInterface

Interface IUIAutomationExpandCollapsePattern Extends IUnknown
  Expand.l()
  Collapse.l()
  get_CurrentExpandCollapseState.l(a1.i)
  get_CachedExpandCollapseState.l(a1.i)
EndInterface

Interface IUIAutomationScrollPattern Extends IUnknown
  Scroll.l(a1.l, a2.l)
  SetScrollPercent.l(a1.d, a2.d)
  get_CurrentHorizontalScrollPercent.l(a1.i)
  get_CurrentVerticalScrollPercent.l(a1.i)
  get_CurrentHorizontalViewSize.l(a1.i)
  get_CurrentVerticalViewSize.l(a1.i)
  get_CurrentHorizontallyScrollable.l(a1.i)
  get_CurrentVerticallyScrollable.l(a1.i)
  get_CachedHorizontalScrollPercent.l(a1.i)
  get_CachedVerticalScrollPercent.l(a1.i)
  get_CachedHorizontalViewSize.l(a1.i)
  get_CachedVerticalViewSize.l(a1.i)
  get_CachedHorizontallyScrollable.l(a1.i)
  get_CachedVerticallyScrollable.l(a1.i)
EndInterface

Interface IUIAutomationScrollItemPattern Extends IUnknown
  ScrollIntoView.l()
EndInterface

Interface IUIAutomationTextRange Extends IUnknown
  Clone.l(a1.i)
  Compare.l(a1.i, a2.i)
  CompareEndpoints.l(a1.l, a2.i, a3.l, a4.i)
  ExpandToEnclosingUnit.l(a1.l)
  FindAttribute.l(a1.l, a2.i, a3.l, a4.i)
  FindText.l(a1.i, a2.l, a3.l, a4.i)
  GetAttributeValue.l(a1.l, a2.i)
  GetBoundingRectangles.l(a1.i)
  GetEnclosingElement.l(a1.i)
  GetText.l(a1.l, a2.i)
  Move.l(a1.l, a2.l, a3.i)
  MoveEndpointByUnit.l(a1.l, a2.l, a3.l, a4.i)
  MoveEndpointByRange.l(a1.l, a2.i, a3.l)
  Select.l()
  AddToSelection.l()
  RemoveFromSelection.l()
  ScrollIntoView.l(a1.l)
  GetChildren.l(a1.i)
EndInterface

Interface IUIAutomationTextRangeArray Extends IUnknown
  get_Length.l(a1.i)
  GetElement.l(a1.l, a2.i)
EndInterface

Interface IUIAutomationTextPattern Extends IUnknown
  RangeFromPoint.l(a1.q, a2.i)
  RangeFromChild.l(a1.i, a2.i)
  GetSelection.l(a1.i)
  GetVisibleRanges.l(a1.i)
  get_DocumentRange.l(a1.i)
  get_SupportedTextSelection.l(a1.i)
EndInterface

Interface IUIAutomationGridPattern Extends IUnknown
  GetItem.l(a1.l, a2.l, a3.i)
  get_CurrentRowCount.l(a1.i)
  get_CurrentColumnCount.l(a1.i)
  get_CachedRowCount.l(a1.i)
  get_CachedColumnCount.l(a1.i)
EndInterface

Interface IUIAutomationGridItemPattern Extends IUnknown
  get_CurrentContainingGrid.l(a1.i)
  get_CurrentRow.l(a1.i)
  get_CurrentColumn.l(a1.i)
  get_CurrentRowSpan.l(a1.i)
  get_CurrentColumnSpan.l(a1.i)
  get_CachedContainingGrid.l(a1.i)
  get_CachedRow.l(a1.i)
  get_CachedColumn.l(a1.i)
  get_CachedRowSpan.l(a1.i)
  get_CachedColumnSpan.l(a1.i)
EndInterface

Interface IUIAutomationTablePattern Extends IUnknown
  GetCurrentRowHeaders.l(a1.i)
  GetCurrentColumnHeaders.l(a1.i)
  get_CurrentRowOrColumnMajor.l(a1.i)
  GetCachedRowHeaders.l(a1.i)
  GetCachedColumnHeaders.l(a1.i)
  get_CachedRowOrColumnMajor.l(a1.i)
EndInterface

Interface IUIAutomationTableItemPattern Extends IUnknown
  GetCurrentRowHeaderItems.l(a1.i)
  GetCurrentColumnHeaderItems.l(a1.i)
  GetCachedRowHeaderItems.l(a1.i)
  GetCachedColumnHeaderItems.l(a1.i)
EndInterface

Interface IUIAutomationCacheRequest Extends IUnknown
  AddProperty.l(a1.l)
  AddPattern.l(a1.l)
  Clone.l(a1.i)
  get_TreeScope.l(a1.i)
  put_TreeScope.l(a1.l)
  get_TreeFilter.l(a1.i)
  put_TreeFilter.l(a1.i)
  get_AutomationElementMode.l(a1.i)
  put_AutomationElementMode.l(a1.l)
EndInterface

Interface IUIAutomation Extends IUnknown
  CompareElements.l(a1.i, a2.i, a3.i)
  CompareRuntimeIds.l(a1.i, a2.i, a3.i)
  GetRootElement.l(a1.i)
  ElementFromHandle.l(a1.i, a2.i)
  ElementFromPoint.l(a1.q, a2.i)
  GetFocusedElement.l(a1.i)
  GetRootElementBuildCache.l(a1.i, a2.i)
  ElementFromHandleBuildCache.l(a1.i, a2.i, a3.i)
  ElementFromPointBuildCache.l(a1.q, a2.i, a3.i)
  GetFocusedElementBuildCache.l(a1.i, a2.i)
  CreateTreeWalker.l(a1.i, a2.i)
  get_ControlViewWalker.l(a1.i)
  get_ContentViewWalker.l(a1.i)
  get_RawViewWalker.l(a1.i)
  get_RawViewCondition.l(a1.i)
  get_ControlViewCondition.l(a1.i)
  get_ContentViewCondition.l(a1.i)
  CreateCacheRequest.l(a1.i)
  CreateTrueCondition.l(a1.i)
  CreateFalseCondition.l(a1.i)
  CreatePropertyCondition.l(a1.l, a2.i, a3.i)
  CreatePropertyConditionEx.l(a1.l, a2.i, a3.l, a4.i)
  CreateAndCondition.l(a1.i, a2.i, a3.i)
  CreateAndConditionFromArray.l(a1.i, a2.i)
  CreateAndConditionFromNativeArray.l(a1.i, a2.l, a3.i)
  CreateOrCondition.l(a1.i, a2.i, a3.i)
  CreateOrConditionFromArray.l(a1.i, a2.i)
  CreateOrConditionFromNativeArray.l(a1.i, a2.l, a3.i)
  CreateNotCondition.l(a1.i, a2.i)
  AddAutomationEventHandler.l(a1.l, a2.i, a3.l, a4.i, a5.i)
  RemoveAutomationEventHandler.l(a1.l, a2.i, a3.i)
  AddPropertyChangedEventHandlerNativeArray.l(a1.i, a2.l, a3.i, a4.i, a5.i, a6.l)
  AddPropertyChangedEventHandler.l(a1.i, a2.l, a3.i, a4.i, a5.i)
  RemovePropertyChangedEventHandler.l(a1.i, a2.i)
  AddStructureChangedEventHandler.l(a1.i, a2.l, a3.i, a4.i)
  RemoveStructureChangedEventHandler.l(a1.i, a2.i)
  AddFocusChangedEventHandler.l(a1.i, a2.i)
  RemoveFocusChangedEventHandler.l(a1.i)
  RemoveAllEventHandlers.l()
  IntNativeArrayToSafeArray.l(a1.i, a2.l, a3.i)
  IntSafeArrayToNativeArray.l(a1.i, a2.i, a3.i)
  RectToVariant.l(a1.l, a2.i)
  VariantToRect.l(a1.i, a2.i)
  SafeArrayToRectNativeArray.l(a1.i, a2.i, a3.i)
  CreateProxyFactoryEntry.l(a1.i, a2.i)
  get_ProxyFactoryMapping.l(a1.i)
  GetPropertyProgrammaticName.l(a1.l, a2.i)
  GetPatternProgrammaticName.l(a1.l, a2.i)
  PollForPotentialSupportedPatterns.l(a1.i, a2.i, a3.i)
  PollForPotentialSupportedProperties.l(a1.i, a2.i, a3.i)
  CheckNotSupported.l(a1.i, a2.i)
  get_ReservedNotSupportedValue.l(a1.i)
  get_ReservedMixedAttributeValue.l(a1.i)
  ElementFromIAccessible.l(a1.i, a2.l, a3.i)
  ElementFromIAccessibleBuildCache.l(a1.i, a2.l, a3.i, a4.i)
EndInterface

Interface IUIAutomation2 Extends IUIAutomation
  get_AutoSetFocus.l(a1.i)
  put_AutoSetFocus.l(a1.l)
  get_ConnectionTimeout.l(a1.i)
  put_ConnectionTimeout.l(a1.l)
  get_TransactionTimeout.l(a1.i)
  put_TransactionTimeout.l(a1.l)
EndInterface

#HeadingLevel_None = 80050
#HeadingLevel1 = 80051
#HeadingLevel2 = 80052
#HeadingLevel3 = 80053
#HeadingLevel4 = 80054
#HeadingLevel5 = 80055
#HeadingLevel6 = 80056
#HeadingLevel7 = 80057
#HeadingLevel8 = 80058
#HeadingLevel9 = 80059
#UIA_AcceleratorKeyPropertyId = 30006
#UIA_AccessKeyPropertyId = 30007
#UIA_ActiveTextPositionChangedEventId = 20036
#UIA_AfterParagraphSpacingAttributeId = 40042
#UIA_AnimationStyleAttributeId = 40000
#UIA_AnnotationAnnotationTypeIdPropertyId = 30113
#UIA_AnnotationAnnotationTypeNamePropertyId = 30114
#UIA_AnnotationAuthorPropertyId = 30115
#UIA_AnnotationDateTimePropertyId = 30116
#UIA_AnnotationObjectsAttributeId = 40032
#UIA_AnnotationObjectsPropertyId = 30156
#UIA_AnnotationPatternId = 10023
#UIA_AnnotationTargetPropertyId = 30117
#UIA_AnnotationTypesAttributeId = 40031
#UIA_AnnotationTypesPropertyId = 30155
#UIA_AppBarControlTypeId = 50040
#UIA_AriaPropertiesPropertyId = 30102
#UIA_AriaRolePropertyId = 30101
#UIA_AsyncContentLoadedEventId = 20006
#UIA_AutomationFocusChangedEventId = 20005
#UIA_AutomationIdPropertyId = 30011
#UIA_AutomationPropertyChangedEventId = 20004
#UIA_BackgroundColorAttributeId = 40001
#UIA_BeforeParagraphSpacingAttributeId = 40041
#UIA_BoundingRectanglePropertyId = 30001
#UIA_BulletStyleAttributeId = 40002
#UIA_ButtonControlTypeId = 50000
#UIA_CalendarControlTypeId = 50001
#UIA_CapStyleAttributeId = 40003
#UIA_CaretBidiModeAttributeId = 40039
#UIA_CaretPositionAttributeId = 40038
#UIA_CenterPointPropertyId = 30165
#UIA_ChangesEventId = 20034
#UIA_CheckBoxControlTypeId = 50002
#UIA_ClassNamePropertyId = 30012
#UIA_ClickablePointPropertyId = 30014
#UIA_ComboBoxControlTypeId = 50003
#UIA_ControllerForPropertyId = 30104
#UIA_ControlTypePropertyId = 30003
#UIA_CultureAttributeId = 40004
#UIA_CulturePropertyId = 30015
#UIA_CustomControlTypeId = 50025
#UIA_CustomLandmarkTypeId = 80000
#UIA_CustomNavigationPatternId = 10033
#UIA_DataGridControlTypeId = 50028
#UIA_DataItemControlTypeId = 50029
#UIA_DescribedByPropertyId = 30105
#UIA_DockDockPositionPropertyId = 30069
#UIA_DockPatternId = 10011
#UIA_DocumentControlTypeId = 50030
#UIA_Drag_DragCancelEventId = 20027
#UIA_Drag_DragCompleteEventId = 20028
#UIA_Drag_DragStartEventId = 20026
#UIA_DragDropEffectPropertyId = 30139
#UIA_DragDropEffectsPropertyId = 30140
#UIA_DragGrabbedItemsPropertyId = 30144
#UIA_DragIsGrabbedPropertyId = 30138
#UIA_DragPatternId = 10030
#UIA_DropTarget_DragEnterEventId = 20029
#UIA_DropTarget_DragLeaveEventId = 20030
#UIA_DropTarget_DroppedEventId = 20031
#UIA_DropTargetDropTargetEffectPropertyId = 30142
#UIA_DropTargetDropTargetEffectsPropertyId = 30143
#UIA_DropTargetPatternId = 10031
#UIA_EditControlTypeId = 50004
#UIA_ExpandCollapseExpandCollapseStatePropertyId = 30070
#UIA_ExpandCollapsePatternId = 10005
#UIA_FillColorPropertyId = 30160
#UIA_FillTypePropertyId = 30162
#UIA_FlowsFromPropertyId = 30148
#UIA_FlowsToPropertyId = 30106
#UIA_FontNameAttributeId = 40005
#UIA_FontSizeAttributeId = 40006
#UIA_FontWeightAttributeId = 40007
#UIA_ForegroundColorAttributeId = 40008
#UIA_FormLandmarkTypeId = 80001
#UIA_FrameworkIdPropertyId = 30024
#UIA_FullDescriptionPropertyId = 30159
#UIA_GridColumnCountPropertyId = 30063
#UIA_GridItemColumnPropertyId = 30065
#UIA_GridItemColumnSpanPropertyId = 30067
#UIA_GridItemContainingGridPropertyId = 30068
#UIA_GridItemPatternId = 10007
#UIA_GridItemRowPropertyId = 30064
#UIA_GridItemRowSpanPropertyId = 30066
#UIA_GridPatternId = 10006
#UIA_GridRowCountPropertyId = 30062
#UIA_GroupControlTypeId = 50026
#UIA_HasKeyboardFocusPropertyId = 30008
#UIA_HeaderControlTypeId = 50034
#UIA_HeaderItemControlTypeId = 50035
#UIA_HeadingLevelPropertyId = 30173
#UIA_HelpTextPropertyId = 30013
#UIA_HorizontalTextAlignmentAttributeId = 40009
#UIA_HostedFragmentRootsInvalidatedEventId = 20025
#UIA_HyperlinkControlTypeId = 50005
#UIA_ImageControlTypeId = 50006
#UIA_IndentationFirstLineAttributeId = 40010
#UIA_IndentationLeadingAttributeId = 40011
#UIA_IndentationTrailingAttributeId = 40012
#UIA_InputDiscardedEventId = 20022
#UIA_InputReachedOtherElementEventId = 20021
#UIA_InputReachedTargetEventId = 20020
#UIA_Invoke_InvokedEventId = 20009
#UIA_InvokePatternId = 10000
#UIA_IsActiveAttributeId = 40036
#UIA_IsAnnotationPatternAvailablePropertyId = 30118
#UIA_IsContentElementPropertyId = 30017
#UIA_IsControlElementPropertyId = 30016
#UIA_IsCustomNavigationPatternAvailablePropertyId = 30151
#UIA_IsDataValidForFormPropertyId = 30103
#UIA_IsDialogPropertyId = 30174
#UIA_IsDockPatternAvailablePropertyId = 30027
#UIA_IsDragPatternAvailablePropertyId = 30137
#UIA_IsDropTargetPatternAvailablePropertyId = 30141
#UIA_IsEnabledPropertyId = 30010
#UIA_IsExpandCollapsePatternAvailablePropertyId = 30028
#UIA_IsGridItemPatternAvailablePropertyId = 30029
#UIA_IsGridPatternAvailablePropertyId = 30030
#UIA_IsHiddenAttributeId = 40013
#UIA_IsInvokePatternAvailablePropertyId = 30031
#UIA_IsItalicAttributeId = 40014
#UIA_IsItemContainerPatternAvailablePropertyId = 30108
#UIA_IsKeyboardFocusablePropertyId = 30009
#UIA_IsLegacyIAccessiblePatternAvailablePropertyId = 30090
#UIA_IsMultipleViewPatternAvailablePropertyId = 30032
#UIA_IsObjectModelPatternAvailablePropertyId = 30112
#UIA_IsOffscreenPropertyId = 30022
#UIA_IsPasswordPropertyId = 30019
#UIA_IsPeripheralPropertyId = 30150
#UIA_IsRangeValuePatternAvailablePropertyId = 30033
#UIA_IsReadOnlyAttributeId = 40015
#UIA_IsRequiredForFormPropertyId = 30025
#UIA_IsScrollItemPatternAvailablePropertyId = 30035
#UIA_IsScrollPatternAvailablePropertyId = 30034
#UIA_IsSelectionItemPatternAvailablePropertyId = 30036
#UIA_IsSelectionPattern2AvailablePropertyId = 30168
#UIA_IsSelectionPatternAvailablePropertyId = 30037
#UIA_IsSpreadsheetItemPatternAvailablePropertyId = 30132
#UIA_IsSpreadsheetPatternAvailablePropertyId = 30128
#UIA_IsStylesPatternAvailablePropertyId = 30127
#UIA_IsSubscriptAttributeId = 40016
#UIA_IsSuperscriptAttributeId = 40017
#UIA_IsSynchronizedInputPatternAvailablePropertyId = 30110
#UIA_IsTableItemPatternAvailablePropertyId = 30039
#UIA_IsTablePatternAvailablePropertyId = 30038
#UIA_IsTextChildPatternAvailablePropertyId = 30136
#UIA_IsTextEditPatternAvailablePropertyId = 30149
#UIA_IsTextPattern2AvailablePropertyId = 30119
#UIA_IsTextPatternAvailablePropertyId = 30040
#UIA_IsTogglePatternAvailablePropertyId = 30041
#UIA_IsTransformPattern2AvailablePropertyId = 30134
#UIA_IsTransformPatternAvailablePropertyId = 30042
#UIA_IsValuePatternAvailablePropertyId = 30043
#UIA_IsVirtualizedItemPatternAvailablePropertyId = 30109
#UIA_IsWindowPatternAvailablePropertyId = 30044
#UIA_ItemContainerPatternId = 10019
#UIA_ItemStatusPropertyId = 30026
#UIA_ItemTypePropertyId = 30021
#UIA_LabeledByPropertyId = 30018
#UIA_LandmarkTypePropertyId = 30157
#UIA_LayoutInvalidatedEventId = 20008
#UIA_LegacyIAccessibleChildIdPropertyId = 30091
#UIA_LegacyIAccessibleDefaultActionPropertyId = 30100
#UIA_LegacyIAccessibleDescriptionPropertyId = 30094
#UIA_LegacyIAccessibleHelpPropertyId = 30097
#UIA_LegacyIAccessibleKeyboardShortcutPropertyId = 30098
#UIA_LegacyIAccessibleNamePropertyId = 30092
#UIA_LegacyIAccessiblePatternId = 10018
#UIA_LegacyIAccessibleRolePropertyId = 30095
#UIA_LegacyIAccessibleSelectionPropertyId = 30099
#UIA_LegacyIAccessibleStatePropertyId = 30096
#UIA_LegacyIAccessibleValuePropertyId = 30093
#UIA_LevelPropertyId = 30154
#UIA_LineSpacingAttributeId = 40040
#UIA_LinkAttributeId = 40035
#UIA_ListControlTypeId = 50008
#UIA_ListItemControlTypeId = 50007
#UIA_LiveRegionChangedEventId = 20024
#UIA_LiveSettingPropertyId = 30135
#UIA_LocalizedControlTypePropertyId = 30004
#UIA_LocalizedLandmarkTypePropertyId = 30158
#UIA_MainLandmarkTypeId = 80002
#UIA_MarginBottomAttributeId = 40018
#UIA_MarginLeadingAttributeId = 40019
#UIA_MarginTopAttributeId = 40020
#UIA_MarginTrailingAttributeId = 40021
#UIA_MenuBarControlTypeId = 50010
#UIA_MenuClosedEventId = 20007
#UIA_MenuControlTypeId = 50009
#UIA_MenuItemControlTypeId = 50011
#UIA_MenuModeEndEventId = 20019
#UIA_MenuModeStartEventId = 20018
#UIA_MenuOpenedEventId = 20003
#UIA_MultipleViewCurrentViewPropertyId = 30071
#UIA_MultipleViewPatternId = 10008
#UIA_MultipleViewSupportedViewsPropertyId = 30072
#UIA_NamePropertyId = 30005
#UIA_NativeWindowHandlePropertyId = 30020
#UIA_NavigationLandmarkTypeId = 80003
#UIA_NotificationEventId = 20035
#UIA_ObjectModelPatternId = 10022
#UIA_OptimizeForVisualContentPropertyId = 30111
#UIA_OrientationPropertyId = 30023
#UIA_OutlineColorPropertyId = 30161
#UIA_OutlineStylesAttributeId = 40022
#UIA_OutlineThicknessPropertyId = 30164
#UIA_OverlineColorAttributeId = 40023
#UIA_OverlineStyleAttributeId = 40024
#UIA_PaneControlTypeId = 50033
#UIA_PositionInSetPropertyId = 30152
#UIA_ProcessIdPropertyId = 30002
#UIA_ProgressBarControlTypeId = 50012
#UIA_ProviderDescriptionPropertyId = 30107
#UIA_RadioButtonControlTypeId = 50013
#UIA_RangeValueIsReadOnlyPropertyId = 30048
#UIA_RangeValueLargeChangePropertyId = 30051
#UIA_RangeValueMaximumPropertyId = 30050
#UIA_RangeValueMinimumPropertyId = 30049
#UIA_RangeValuePatternId = 10003
#UIA_RangeValueSmallChangePropertyId = 30052
#UIA_RangeValueValuePropertyId = 30047
#UIA_RotationPropertyId = 30166
#UIA_RuntimeIdPropertyId = 30000
#UIA_SayAsInterpretAsAttributeId = 40043
#UIA_SayAsInterpretAsMetadataId = 100000
#UIA_ScrollBarControlTypeId = 50014
#UIA_ScrollHorizontallyScrollablePropertyId = 30057
#UIA_ScrollHorizontalScrollPercentPropertyId = 30053
#UIA_ScrollHorizontalViewSizePropertyId = 30054
#UIA_ScrollItemPatternId = 10017
#UIA_ScrollPatternId = 10004
#UIA_ScrollVerticallyScrollablePropertyId = 30058
#UIA_ScrollVerticalScrollPercentPropertyId = 30055
#UIA_ScrollVerticalViewSizePropertyId = 30056
#UIA_SearchLandmarkTypeId = 80004
#UIA_Selection_InvalidatedEventId = 20013
#UIA_Selection2CurrentSelectedItemPropertyId = 30171
#UIA_Selection2FirstSelectedItemPropertyId = 30169
#UIA_Selection2ItemCountPropertyId = 30172
#UIA_Selection2LastSelectedItemPropertyId = 30170
#UIA_SelectionActiveEndAttributeId = 40037
#UIA_SelectionCanSelectMultiplePropertyId = 30060
#UIA_SelectionIsSelectionRequiredPropertyId = 30061
#UIA_SelectionItem_ElementAddedToSelectionEventId = 20010
#UIA_SelectionItem_ElementRemovedFromSelectionEventId = 20011
#UIA_SelectionItem_ElementSelectedEventId = 20012
#UIA_SelectionItemIsSelectedPropertyId = 30079
#UIA_SelectionItemPatternId = 10010
#UIA_SelectionItemSelectionContainerPropertyId = 30080
#UIA_SelectionPattern2Id = 10034
#UIA_SelectionPatternId = 10001
#UIA_SelectionSelectionPropertyId = 30059
#UIA_SemanticZoomControlTypeId = 50039
#UIA_SeparatorControlTypeId = 50038
#UIA_SizeOfSetPropertyId = 30153
#UIA_SizePropertyId = 30167
#UIA_SliderControlTypeId = 50015
#UIA_SpinnerControlTypeId = 50016
#UIA_SplitButtonControlTypeId = 50031
#UIA_SpreadsheetItemAnnotationObjectsPropertyId = 30130
#UIA_SpreadsheetItemAnnotationTypesPropertyId = 30131
#UIA_SpreadsheetItemFormulaPropertyId = 30129
#UIA_SpreadsheetItemPatternId = 10027
#UIA_SpreadsheetPatternId = 10026
#UIA_StatusBarControlTypeId = 50017
#UIA_StrikethroughColorAttributeId = 40025
#UIA_StrikethroughStyleAttributeId = 40026
#UIA_StructureChangedEventId = 20002
#UIA_StyleIdAttributeId = 40034
#UIA_StyleNameAttributeId = 40033
#UIA_StylesExtendedPropertiesPropertyId = 30126
#UIA_StylesFillColorPropertyId = 30122
#UIA_StylesFillPatternColorPropertyId = 30125
#UIA_StylesFillPatternStylePropertyId = 30123
#UIA_StylesPatternId = 10025
#UIA_StylesShapePropertyId = 30124
#UIA_StylesStyleIdPropertyId = 30120
#UIA_StylesStyleNamePropertyId = 30121
#UIA_SummaryChangeId = 90000
#UIA_SynchronizedInputPatternId = 10021
#UIA_SystemAlertEventId = 20023
#UIA_TabControlTypeId = 50018
#UIA_TabItemControlTypeId = 50019
#UIA_TableColumnHeadersPropertyId = 30082
#UIA_TableControlTypeId = 50036
#UIA_TableItemColumnHeaderItemsPropertyId = 30085
#UIA_TableItemPatternId = 10013
#UIA_TableItemRowHeaderItemsPropertyId = 30084
#UIA_TablePatternId = 10012
#UIA_TableRowHeadersPropertyId = 30081
#UIA_TableRowOrColumnMajorPropertyId = 30083
#UIA_TabsAttributeId = 40027
#UIA_Text_TextChangedEventId = 20015
#UIA_Text_TextSelectionChangedEventId = 20014
#UIA_TextChildPatternId = 10029
#UIA_TextControlTypeId = 50020
#UIA_TextEdit_ConversionTargetChangedEventId = 20033
#UIA_TextEdit_TextChangedEventId = 20032
#UIA_TextEditPatternId = 10032
#UIA_TextFlowDirectionsAttributeId = 40028
#UIA_TextPattern2Id = 10024
#UIA_TextPatternId = 10014
#UIA_ThumbControlTypeId = 50027
#UIA_TitleBarControlTypeId = 50037
#UIA_TogglePatternId = 10015
#UIA_ToggleToggleStatePropertyId = 30086
#UIA_ToolBarControlTypeId = 50021
#UIA_ToolTipClosedEventId = 20001
#UIA_ToolTipControlTypeId = 50022
#UIA_ToolTipOpenedEventId = 20000
#UIA_Transform2CanZoomPropertyId = 30133
#UIA_Transform2ZoomLevelPropertyId = 30145
#UIA_Transform2ZoomMaximumPropertyId = 30147
#UIA_Transform2ZoomMinimumPropertyId = 30146
#UIA_TransformCanMovePropertyId = 30087
#UIA_TransformCanResizePropertyId = 30088
#UIA_TransformCanRotatePropertyId = 30089
#UIA_TransformPattern2Id = 10028
#UIA_TransformPatternId = 10016
#UIA_TreeControlTypeId = 50023
#UIA_TreeItemControlTypeId = 50024
#UIA_UnderlineColorAttributeId = 40029
#UIA_UnderlineStyleAttributeId = 40030
#UIA_ValueIsReadOnlyPropertyId = 30046
#UIA_ValuePatternId = 10002
#UIA_ValueValuePropertyId = 30045
#UIA_VirtualizedItemPatternId = 10020
#UIA_VisualEffectsPropertyId = 30163
#UIA_Window_WindowClosedEventId = 20017
#UIA_Window_WindowOpenedEventId = 20016
#UIA_WindowCanMaximizePropertyId = 30073
#UIA_WindowCanMinimizePropertyId = 30074
#UIA_WindowControlTypeId = 50032
#UIA_WindowIsModalPropertyId = 30077
#UIA_WindowIsTopmostPropertyId = 30078
#UIA_WindowPatternId = 10009
#UIA_WindowWindowInteractionStatePropertyId = 30076
#UIA_WindowWindowVisualStatePropertyId = 30075
#NavigateDirection_FirstChild = 3
#NavigateDirection_LastChild = 4
#NavigateDirection_NextSibling = 1
#NavigateDirection_Parent = 0
#NavigateDirection_PreviousSibling = 2
#ProviderOptions_ClientSideProvider = 1
#ProviderOptions_HasNativeIAccessible = 128
#ProviderOptions_NonClientAreaProvider = 4
#ProviderOptions_OverrideProvider = 8
#ProviderOptions_ProviderOwnsSetFocus = 16
#ProviderOptions_RefuseNonClientSupport = 64
#ProviderOptions_ServerSideProvider = 2
#ProviderOptions_UseClientCoordinates = 256
#ProviderOptions_UseComThreading = 32
#ScrollAmount_LargeDecrement = 0
#ScrollAmount_LargeIncrement = 3
#ScrollAmount_NoAmount = 2
#ScrollAmount_SmallDecrement = 1
#ScrollAmount_SmallIncrement = 4
#SupportedTextSelection_Multiple = 2
#SupportedTextSelection_None = 0
#SupportedTextSelection_Single = 1
#TextPatternRangeEndpoint_End = 1
#TextPatternRangeEndpoint_Start = 0
#TextUnit_Character = 0
#TextUnit_Document = 6
#TextUnit_Format = 1
#TextUnit_Line = 3
#TextUnit_Page = 5
#TextUnit_Paragraph = 4
#TextUnit_Word = 2

DataSection
  Guid_CUIAutomation8: : Data.l $E22AD333 : Data.w $B25F,$460C : Data.b $83,$D0,$05,$81,$10,$73,$95,$C9
  Guid_IUnknown: : Data.l $00000000 : Data.w $0000,$0000 : Data.b $C0,$00,$00,$00,$00,$00,$00,$46
  Guid_IRawElementProviderSimple: : Data.l $D6DD68D1 : Data.w $86FD,$4332 : Data.b $86,$66,$9A,$BE,$DE,$A2,$D2,$4C
  Guid_IRawElementProviderFragment: : Data.l $F7063DA8 : Data.w $8359,$439C : Data.b $92,$97,$BB,$C5,$29,$9A,$7D,$87
  Guid_IRawElementProviderFragmentRoot: : Data.l $620CE2A5 : Data.w $AB8F,$40A9 : Data.b $86,$CB,$DE,$3C,$75,$59,$9B,$58
  Guid_IInvokeProvider: : Data.l $54FCB24B : Data.w $E18E,$47A2 : Data.b $B4,$D3,$EC,$CB,$E7,$75,$99,$A2
  Guid_IToggleProvider: : Data.l $56D00BD0 : Data.w $C4F4,$433C : Data.b $A8,$36,$1A,$52,$A5,$7E,$08,$92
  Guid_IValueProvider: : Data.l $C7935180 : Data.w $6FB3,$4201 : Data.b $B1,$74,$7D,$F7,$3A,$DB,$F6,$4A
  Guid_IRangeValueProvider: : Data.l $36DC7AEF : Data.w $33E6,$4691 : Data.b $AF,$E1,$2B,$E7,$27,$4B,$3D,$33
  Guid_ISelectionProvider: : Data.l $FB8B03AF : Data.w $3BDF,$48D4 : Data.b $BD,$36,$1A,$65,$79,$3B,$E1,$68
  Guid_ISelectionItemProvider: : Data.l $2ACAD808 : Data.w $B2D4,$452D : Data.b $A4,$07,$91,$FF,$1A,$D1,$67,$B2
  Guid_IExpandCollapseProvider: : Data.l $D847D3A5 : Data.w $CAB0,$4A98 : Data.b $8C,$32,$EC,$B4,$5C,$59,$AD,$24
  Guid_IScrollProvider: : Data.l $B38B8077 : Data.w $1FC3,$42A5 : Data.b $8C,$AE,$D4,$0C,$22,$15,$05,$5A
  Guid_IScrollItemProvider: : Data.l $2360C714 : Data.w $4BF1,$4B26 : Data.b $BA,$65,$9B,$21,$31,$61,$27,$EB
  Guid_ITextProvider: : Data.l $3589C92C : Data.w $63F3,$4367 : Data.b $99,$BB,$AD,$A6,$53,$B7,$7C,$F2
  Guid_ITextRangeProvider: : Data.l $5347AD7B : Data.w $C355,$46F8 : Data.b $AF,$F5,$90,$90,$33,$58,$2F,$63
  Guid_IGridProvider: : Data.l $B17D6187 : Data.w $0907,$464B : Data.b $A1,$68,$0E,$F1,$7A,$15,$72,$B1
  Guid_IGridItemProvider: : Data.l $D02541F1 : Data.w $FB81,$4D64 : Data.b $AE,$32,$F5,$20,$F8,$A6,$DB,$D1
  Guid_ITableProvider: : Data.l $9C860395 : Data.w $97B3,$490A : Data.b $B5,$2A,$85,$8C,$C2,$2A,$F1,$66
  Guid_ITableItemProvider: : Data.l $B9734FA6 : Data.w $771F,$4D78 : Data.b $9C,$90,$25,$17,$99,$93,$49,$CD
  Guid_IUIAutomationCondition: : Data.l $352FFBA8 : Data.w $0973,$437C : Data.b $A6,$1F,$F6,$4C,$AF,$D8,$1D,$F9
  Guid_IUIAutomationElement: : Data.l $D22108AA : Data.w $8AC5,$49A5 : Data.b $83,$7B,$37,$BB,$B3,$D7,$59,$1E
  Guid_IUIAutomationElementArray: : Data.l $14314595 : Data.w $B4BC,$4055 : Data.b $95,$F2,$58,$F2,$E4,$2C,$98,$55
  Guid_IUIAutomationTreeWalker: : Data.l $4042C624 : Data.w $389C,$4AFC : Data.b $A6,$30,$9D,$F8,$54,$A5,$41,$FC
  Guid_IUIAutomationEventHandler: : Data.l $146C3C17 : Data.w $F12E,$4E22 : Data.b $8C,$27,$F8,$94,$B9,$B7,$9C,$69
  Guid_IUIAutomationPropertyChangedEventHandler: : Data.l $40CD37D4 : Data.w $C756,$4B0C : Data.b $8C,$6F,$BD,$DF,$EE,$B1,$3B,$50
  Guid_IUIAutomationStructureChangedEventHandler: : Data.l $E81D1B4E : Data.w $11C5,$42F8 : Data.b $97,$54,$E7,$03,$6C,$79,$F0,$54
  Guid_IUIAutomationFocusChangedEventHandler: : Data.l $C270F6B5 : Data.w $5C69,$4290 : Data.b $97,$45,$7A,$7F,$97,$16,$94,$68
  Guid_IUIAutomationInvokePattern: : Data.l $FB377FBE : Data.w $8EA6,$46D5 : Data.b $9C,$73,$64,$99,$64,$2D,$30,$59
  Guid_IUIAutomationTogglePattern: : Data.l $94CF8058 : Data.w $9B8D,$4AB9 : Data.b $8B,$FD,$4C,$D0,$A3,$3C,$8C,$70
  Guid_IUIAutomationValuePattern: : Data.l $A94CD8B1 : Data.w $0844,$4CD6 : Data.b $9D,$2D,$64,$05,$37,$AB,$39,$E9
  Guid_IUIAutomationRangeValuePattern: : Data.l $59213F4F : Data.w $7346,$49E5 : Data.b $B1,$20,$80,$55,$59,$87,$A1,$48
  Guid_IUIAutomationSelectionPattern: : Data.l $5ED5202E : Data.w $B2AC,$47A6 : Data.b $B6,$38,$4B,$0B,$F1,$40,$D7,$8E
  Guid_IUIAutomationSelectionItemPattern: : Data.l $A8EFA66A : Data.w $0FDA,$421A : Data.b $91,$94,$38,$02,$1F,$35,$78,$EA
  Guid_IUIAutomationExpandCollapsePattern: : Data.l $619BE086 : Data.w $1F4E,$4EE4 : Data.b $BA,$FA,$21,$01,$28,$73,$87,$30
  Guid_IUIAutomationScrollPattern: : Data.l $88F4D42A : Data.w $E881,$459D : Data.b $A7,$7C,$73,$BB,$BB,$7E,$02,$DC
  Guid_IUIAutomationScrollItemPattern: : Data.l $B488300F : Data.w $D015,$4F19 : Data.b $9C,$29,$BB,$59,$5E,$36,$45,$EF
  Guid_IUIAutomationTextRange: : Data.l $A543CC6A : Data.w $F4AE,$494B : Data.b $82,$39,$C8,$14,$48,$11,$87,$A8
  Guid_IUIAutomationTextRangeArray: : Data.l $CE4AE76A : Data.w $E717,$4C98 : Data.b $81,$EA,$47,$37,$1D,$02,$8E,$B6
  Guid_IUIAutomationTextPattern: : Data.l $32EBA289 : Data.w $3583,$42C9 : Data.b $9C,$59,$3B,$6D,$9A,$1E,$9B,$6A
  Guid_IUIAutomationGridPattern: : Data.l $414C3CDC : Data.w $856B,$4F5B : Data.b $85,$38,$31,$31,$C6,$30,$25,$50
  Guid_IUIAutomationGridItemPattern: : Data.l $78F8EF57 : Data.w $66C3,$4E09 : Data.b $BD,$7C,$E7,$9B,$20,$04,$89,$4D
  Guid_IUIAutomationTablePattern: : Data.l $620E691C : Data.w $EA96,$4710 : Data.b $A8,$50,$75,$4B,$24,$CE,$24,$17
  Guid_IUIAutomationTableItemPattern: : Data.l $0B964EB3 : Data.w $EF2E,$4464 : Data.b $9C,$79,$61,$D6,$17,$37,$A2,$7E
  Guid_IUIAutomationCacheRequest: : Data.l $B32A92B5 : Data.w $BC25,$4078 : Data.b $9C,$08,$D7,$EE,$95,$C4,$8E,$03
  Guid_IUIAutomation: : Data.l $30CBE57D : Data.w $D9D0,$452A : Data.b $AB,$13,$7A,$C5,$AC,$48,$25,$EE
  Guid_IUIAutomation2: : Data.l $34723AFF : Data.w $0C9D,$49D0 : Data.b $98,$96,$7A,$B5,$2D,$F8,$CD,$8A
EndDataSection
