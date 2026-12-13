//
//  String+Localization.swift
//  passKit
//
//  Created by Danny Moesch on 12.01.19.
//  Copyright © 2019 Bob Sun. All rights reserved.
//

public extension String {
    func localize() -> String {
        #if SWIFT_PACKAGE
            // SwiftPM puts the app target's localizations into pass_pass.bundle next to the executable.
            // swiftlint:disable:next nslocalizedstring_key
            NSLocalizedString(self, bundle: Self.localizationBundle, value: "#\(self)#", comment: "")
        #else
            // swiftlint:disable:next nslocalizedstring_key
            NSLocalizedString(self, bundle: Bundle.main, value: "#\(self)#", comment: "")
        #endif
    }

    func localize(_ firstValue: CVarArg) -> String {
        String(format: localize(), firstValue)
    }

    func localize(_ firstValue: CVarArg, _ secondValue: CVarArg) -> String {
        String(format: localize(), firstValue, secondValue)
    }

    func localize(_ error: Error) -> String {
        localize(error.localizedDescription)
    }
}

#if SWIFT_PACKAGE
    private extension String {
        static let localizationBundle: Bundle = Bundle.main.url(forResource: "pass_pass", withExtension: "bundle").flatMap(Bundle.init(url:)) ?? Bundle.main
    }
#endif
