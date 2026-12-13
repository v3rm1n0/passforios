import passKit
import UIKit

// The app's decryptPassword also drives YubiKeys and progress HUDs, which the extension cannot use.
func decryptPassword(
    in controller: UIViewController,
    with passwordPath: String,
    completion: @escaping (Password) -> Void
) {
    if Defaults.isYubiKeyEnabled {
        Utils.alert(title: "Error", message: "YubiKey is not supported in extension, please use the Pass app instead.", controller: controller)
        return
    }
    DispatchQueue.global(qos: .userInteractive).async {
        do {
            let requestPassphrase = Utils.createRequestPGPKeyPassphraseHandler(controller: controller)
            let password = try PasswordStore.shared.decrypt(path: passwordPath, requestPGPKeyPassphrase: requestPassphrase)
            DispatchQueue.main.async { completion(password) }
        } catch {
            DispatchQueue.main.async {
                Utils.alert(title: "CannotCopyPassword".localize(), message: error.localizedDescription, controller: controller)
            }
        }
    }
}
