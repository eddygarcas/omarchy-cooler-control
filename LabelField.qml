import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Single-line name editor for a fan header.
//
// Deliberately NOT a Qt text input (TextInput, TextField, TextEdit, or the
// qs.Ui TextField built on them). On Qt builds without the clipboard-offer
// fix (upstream bcbfae6761016974d9185cecee333b5f7aaf0442), merely creating
// a QQuickTextInput subscribes to clipboard changes and reads the offered
// text in q_canPasteChanged, with no byte or time budget. A hostile
// clipboard owner could then stall or exhaust the shared shell without the
// user ever pasting. This control is plain Text plus its own key handling
// and never touches QClipboard: paste keys are swallowed, the mouse only
// focuses (no middle-click selection paste), and there is no selection,
// only a caret.
FocusScope {
  id: field

  // Lets the panel's PanelKeyCatcher recognise an active editor and step
  // aside (`blocked`), so letters like h/j/k/l/x and Space/Return reach it.
  readonly property bool isLabelField: true

  property string text: ""
  property string placeholderText: ""
  property int maxLength: 48
  property color foreground: Commons.Color.foreground
  property color accent: Commons.Color.accent
  property string fontFamily: Style.font.family
  property real fontPixelSize: Style.font.body
  property bool fontBold: false
  property real verticalPadding: Style.spacing.inputPaddingY
  property real horizontalPadding: Style.spacing.controlPaddingX

  property int cursor: 0
  readonly property bool focused: activeFocus

  // Enter, or focus leaving the field: commit. Escape: give up the draft.
  signal editingFinished()
  signal cancelRequested()

  implicitHeight: Math.ceil(valueMetrics.height) + verticalPadding * 2
    + Border.top(_borderSpec) + Border.bottom(_borderSpec)
  implicitWidth: Style.space(120)

  readonly property var _borderSpec: Border.controlSpec(focused ? "focus" : (hover.containsMouse ? "hover-cursor" : "normal"), foreground, accent)

  onTextChanged: if (cursor > text.length) cursor = text.length
  onActiveFocusChanged: {
    if (activeFocus) cursor = text.length
    else editingFinished()
  }

  function setText(next) {
    text = String(next || "").substring(0, maxLength)
  }

  function insert(chunk) {
    var at = Math.min(Math.max(0, cursor), text.length)
    var room = maxLength - text.length
    if (room <= 0) return
    var piece = String(chunk).substring(0, room)
    setText(text.substring(0, at) + piece + text.substring(at))
    cursor = at + piece.length
  }

  function deleteBefore(wholeWord) {
    if (cursor <= 0) return
    var from = cursor - 1
    if (wholeWord) {
      while (from > 0 && text.charAt(from) === " ") from--
      while (from > 0 && text.charAt(from - 1) !== " ") from--
    }
    var at = cursor
    setText(text.substring(0, from) + text.substring(at))
    cursor = from
  }

  function deleteAt() {
    if (cursor >= text.length) return
    setText(text.substring(0, cursor) + text.substring(cursor + 1))
  }

  Keys.onPressed: function(event) {
    var ctrl = !!(event.modifiers & Qt.ControlModifier)
    var shift = !!(event.modifiers & Qt.ShiftModifier)

    if ((ctrl && (event.key === Qt.Key_V || event.key === Qt.Key_Y))
        || (shift && event.key === Qt.Key_Insert)) {
      // Never read the clipboard from this field.
      event.accepted = true
    } else if (event.key === Qt.Key_Escape) {
      cancelRequested()
      event.accepted = true
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      editingFinished()
      event.accepted = true
    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
      // Leave Tab to the panel (it switches panels).
      event.accepted = false
    } else if (event.key === Qt.Key_Backspace) {
      deleteBefore(ctrl)
      event.accepted = true
    } else if (event.key === Qt.Key_Delete) {
      deleteAt()
      event.accepted = true
    } else if (event.key === Qt.Key_Left) {
      cursor = Math.max(0, cursor - 1)
      event.accepted = true
    } else if (event.key === Qt.Key_Right) {
      cursor = Math.min(text.length, cursor + 1)
      event.accepted = true
    } else if (event.key === Qt.Key_Home) {
      cursor = 0
      event.accepted = true
    } else if (event.key === Qt.Key_End) {
      cursor = text.length
      event.accepted = true
    } else if (ctrl && event.key === Qt.Key_U) {
      setText("")
      cursor = 0
      event.accepted = true
    } else if (!ctrl && !(event.modifiers & (Qt.AltModifier | Qt.MetaModifier))
               && event.text !== "" && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127) {
      insert(event.text)
      event.accepted = true
    } else {
      // Swallow everything else so nothing falls through to the panel's
      // navigation while the user is typing a name.
      event.accepted = true
    }
  }

  BorderSurface {
    anchors.fill: parent
    color: Style.controlFill(field.focused, hover.containsMouse, field.foreground, field.accent)
    borderSpec: field._borderSpec
    radius: Style.cornerRadius
  }

  MouseArea {
    id: hover
    anchors.fill: parent
    hoverEnabled: true
    // Left only: a middle click must not become a primary-selection paste.
    acceptedButtons: Qt.LeftButton
    cursorShape: Qt.IBeamCursor
    onClicked: field.forceActiveFocus()
  }

  TextMetrics {
    id: valueMetrics
    font.family: field.fontFamily
    font.pixelSize: field.fontPixelSize
    font.bold: field.fontBold
    text: "Ag"
  }

  TextMetrics {
    id: caretMetrics
    font.family: field.fontFamily
    font.pixelSize: field.fontPixelSize
    font.bold: field.fontBold
    text: field.text.substring(0, field.cursor)
  }

  Item {
    id: textClip
    anchors.fill: parent
    anchors.leftMargin: field.horizontalPadding + Border.left(field._borderSpec)
    anchors.rightMargin: field.horizontalPadding + Border.right(field._borderSpec)
    clip: true

    readonly property real caretX: caretMetrics.advanceWidth
    // Scroll so the caret stays inside the field on long names.
    readonly property real offset: Math.max(0, caretX + Style.space(2) - width)

    Text {
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width
      visible: field.text === ""
      textFormat: Text.PlainText
      text: field.placeholderText
      color: Qt.darker(field.foreground, 1.6)
      font.family: field.fontFamily
      font.pixelSize: field.fontPixelSize
      font.bold: field.fontBold
      elide: Text.ElideRight
    }

    Text {
      id: valueText
      x: -textClip.offset
      anchors.verticalCenter: parent.verticalCenter
      visible: field.text !== ""
      textFormat: Text.PlainText
      text: field.text
      color: field.foreground
      font.family: field.fontFamily
      font.pixelSize: field.fontPixelSize
      font.bold: field.fontBold
    }

    Rectangle {
      x: textClip.caretX - textClip.offset
      anchors.verticalCenter: parent.verticalCenter
      width: Math.max(1, Style.space(1))
      height: Math.max(Style.space(10), valueMetrics.height - Style.space(2))
      visible: field.focused && caretTimer.blinkOn
      color: field.foreground
    }

    Timer {
      id: caretTimer
      interval: 530
      repeat: true
      running: field.focused
      property bool blinkOn: true
      onRunningChanged: if (running) blinkOn = true
      onTriggered: blinkOn = !blinkOn
    }
  }
}
