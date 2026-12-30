// All TEA messages for BUI Sheet.

priv enum Msg {
  KeyDownGrid(@common.Keyboard)
  KeyUpShift(@common.Keyboard)
  MouseMoveRoot(@common.Mouse)
  MouseUpRoot
  ResizeView(Double, Double)
  AreaHover(Int)
  AreaActive(Int)
  CellPress(Int, Int)
  CellDblClick(Int, Int)
  ColHeadPress(Int)
  RowHeadPress(Int)
  CornerPress
  GripPressAt(Int, Double)
  GripHoverChange(Int)
  FillPress
  WrapWheel(Double)
  DropdownToggle(String, Double)
  MenuOptionPick(String, Int)
  RecordDown(Double, Double)
  HoverWMsg(String)
  LeaveWMsg(String)
  ClosePopups
  UndoAction
  RedoAction
  BoldAction
  PlainAction
  SortAction(Bool)
  ChartSelectionAction
  SidebarToggleAction
  AddSheetAction
  GoSheetAction(Int)
  SwatchOpenAction(String, Double)
  SwatchColorPick(Int)
  ChartWidthDown(Double)
  ChartWidthWheel(Double)
  EditorMenuShow(Int, Double, Double)
  EditorMenuChoose(EdKind)
  DividerGrab(DividerGeom)
  CornerGrabAt(Int, Double, Double)
  InputFocusMsg(String)
  InputBlurMsg(String)
  InputTextMsg(String, String)
  InputCommitMsg(String, String)
  InputEscMsg(String)
  HelpToggle(Int)
  HelpTryLoad(String)
  SidebarPanelToggle(Int)
  NumScrubDown(String, Double)
  NumWheel(String, Double)
  TextFieldDown(String)
}
