import AuthenticationServices
import passKit
import SwiftUI

// Storyboards cannot be compiled on Linux, so this replaces MainInterface.storyboard and SearchPassword.storyboard.
@objc(PassAutoFillViewController)
final class ExtensionViewController: ASCredentialProviderViewController {
    private lazy var passcodeLock = PasscodeExtensionDisplay(extensionContext: extensionContext)

    private lazy var credentialProvider = CredentialProvider(
        viewController: self,
        extensionContext: extensionContext,
        afterDecryption: NotificationCenterDispatcher.showOTPNotification
    )

    private var hostingController: UIHostingController<EntryListView>?

    override func prepareCredentialList(for serviceIdentifiers: [ASCredentialServiceIdentifier]) {
        passcodeLock.presentPasscodeLockIfNeeded(self) {
            self.view.isHidden = true
        } after: { [unowned self] in
            view.isHidden = false
            credentialProvider.identifier = serviceIdentifiers.first
            let host = serviceIdentifiers.first
                .map(\.identifier)
                .flatMap(URL.init)?.host
            showList(host: host)
        }
    }

    override func provideCredentialWithoutUserInteraction(for credentialIdentity: ASPasswordCredentialIdentity) {
        credentialProvider.identifier = credentialIdentity.serviceIdentifier
        if !PasscodeLock.shared.hasPasscode, Defaults.isRememberPGPPassphraseOn {
            credentialProvider.credentials(for: credentialIdentity)
        } else {
            extensionContext.cancelRequest(withError: NSError(domain: ASExtensionErrorDomain, code: ASExtensionError.userInteractionRequired.rawValue))
        }
    }

    override func prepareInterfaceToProvideCredential(for credentialIdentity: ASPasswordCredentialIdentity) {
        passcodeLock.presentPasscodeLockIfNeeded(self) {
            self.view.isHidden = true
        } after: { [unowned self] in
            credentialProvider.credentials(for: credentialIdentity)
        }
    }

    private func showList(host: String?) {
        hostingController?.willMove(toParent: nil)
        hostingController?.view.removeFromSuperview()
        hostingController?.removeFromParent()

        let entries = PasswordStore.shared.fetchPasswordEntityCoreData(withDir: false).map { PasswordTableEntry($0) }
        let list = EntryListView(
            entries: entries,
            host: host,
            onSelect: { [unowned self] entry in
                credentialProvider.persistAndProvideCredentials(with: entry.passwordEntity.path)
            },
            onCancel: { [unowned self] in
                extensionContext.cancelRequest(withError: NSError(domain: ASExtensionErrorDomain, code: ASExtensionError.userCanceled.rawValue))
            }
        )
        let controller = UIHostingController(rootView: list)
        addChild(controller)
        controller.view.frame = view.bounds
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(controller.view)
        controller.didMove(toParent: self)
        hostingController = controller
    }
}
