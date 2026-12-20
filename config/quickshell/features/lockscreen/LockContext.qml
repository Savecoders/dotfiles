import QtQuick
import Quickshell
import Quickshell.Services.Pam
import qs.features.lockscreen

Scope {
    id: root

    // These properties are in the context and not individual lock surfaces
    // so all surfaces can share the same state.
    property string currentText: ""
    property bool unlockInProgress: false
    property bool showFailure: false

    signal unlocked()
    signal failed()

    function tryUnlock() {
        if (currentText === "")
            return ;

        root.unlockInProgress = true;
        pam.start();
    }

    onCurrentTextChanged: showFailure = false

    readonly property string _systemPamService: Quickshell.env("QUICKSHELL_PAM_SERVICE") || ""

    PamContext {
        id: pam

        // On NixOS, QUICKSHELL_PAM_SERVICE points to /etc/pam.d/<service> managed by security.pam.services.
        // On Arch/standard installs, fall back to the bundled pam/password.conf.
        configDirectory: root._systemPamService.length > 0 ? "" : "pam"
        config: root._systemPamService.length > 0 ? root._systemPamService : "password.conf"
        onPamMessage: {
            if (this.responseRequired)
                this.respond(root.currentText);

        }
        // pam_unix won't send any important messages so all we need is the completion status.
        onCompleted: (result) => {
            if (result == PamResult.Success)
                root.unlocked();
            else
                root.showFailure = true;
            root.currentText = "";
            root.unlockInProgress = false;
        }
    }

}
