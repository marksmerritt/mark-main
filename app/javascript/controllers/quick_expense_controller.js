import HotkeyModalController from "lib/hotkey_modal_controller"

export default class extends HotkeyModalController {
  hotkey = "x"
  focusSelector = "input[type='number']"
  reloadAfterSubmit = true
}
