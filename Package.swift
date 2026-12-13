// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "pass",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        // xtool takes the app and its extensions from library products, see xtool.yml.
        .library(name: "pass", targets: ["pass"]),
        .library(name: "passAutoFillExtension", targets: ["passAutoFillExtension"]),
    ],
    dependencies: [
        .package(url: "https://github.com/mattrubin/Base32.git", revision: "d185e44c8b355d34d5c6c6ad502c60cba4599f69"),
        // Patched copy of the pinned mssun/OneTimePassword revision, linked in by the flake dev shell.
        .package(path: "Packaging/OneTimePassword"),
        .package(url: "https://github.com/kishikawakatsumi/KeychainAccess", from: "4.2.2"),
        .package(url: "https://github.com/sunshinejr/SwiftyUserDefaults", from: "5.3.0"),
        .package(url: "https://github.com/leonbreedt/FavIcon", from: "3.1.0"),
        .package(url: "https://github.com/SimplyDanny/objective-git-swift-package", revision: "752ea5689a1c0c0f9a8442df039e842a452cfcf0"),
        .package(url: "https://github.com/krzyzanowskim/ObjectivePGP", from: "0.99.2"),
        .package(url: "https://github.com/apple/swift-collections", from: "1.6.0"),
        // Patched copy of yubikit-ios 4.7.0, linked in by the flake dev shell.
        .package(path: "Packaging/yubikit-ios"),
        .package(url: "https://github.com/SVProgressHUD/SVProgressHUD", from: "2.3.1"),
    ],
    targets: [
        // Built by flake.nix (`nix build .#gopenpgp`) or dropped in by hand, see flake.nix.
        .binaryTarget(name: "Gopenpgp", path: "go/dist/Gopenpgp.xcframework"),

        // SwiftPM cannot mix Swift and Obj-C in one target, so the catcher lives in its own
        // (symlinked) target and is imported into passKit implicitly, see below.
        .target(
            name: "ObjectiveCExceptionCatcher",
            path: "Packaging/ObjectiveCExceptionCatcher"
        ),

        // Plain-file replacements for the asset catalogs, which actool cannot compile on Linux.
        .target(
            name: "PassResources",
            path: "Packaging/Resources",
            resources: [.copy("Assets")]
        ),

        .target(
            name: "passKit",
            dependencies: [
                "Gopenpgp",
                "PassResources",
                "ObjectiveCExceptionCatcher",
                .product(name: "Base32", package: "Base32"),
                .product(name: "OneTimePassword", package: "OneTimePassword"),
                .product(name: "KeychainAccess", package: "KeychainAccess"),
                .product(name: "SwiftyUserDefaults", package: "SwiftyUserDefaults"),
                .product(name: "FavIcon", package: "FavIcon"),
                .product(name: "ObjectiveGit", package: "objective-git-swift-package"),
                .product(name: "ObjectivePGP", package: "ObjectivePGP"),
                .product(name: "DequeModule", package: "swift-collections"),
                .product(name: "YubiKit", package: "yubikit-ios"),
                .product(name: "SVProgressHUD", package: "SVProgressHUD"),
            ],
            path: "passKit",
            exclude: [
                "Info.plist",
                "passKit.h",
                // actool and momc only exist inside Xcode (Mach-O), so SwiftPM cannot compile
                // asset catalogs or Core Data models on Linux.
                "Assets.xcassets",
                "pass.xcdatamodeld",
                "Helpers/ObjectiveCExceptionCatcher.h",
                "Helpers/ObjectiveCExceptionCatcher.m",
            ],
            resources: [
            ],
            swiftSettings: [
                // The Xcode framework's umbrella header (passKit.h) makes UIKit and the catcher
                // visible in every file; emulate that by importing both implicitly.
                .unsafeFlags([
                    "-Xfrontend", "-import-module", "-Xfrontend", "ObjectiveCExceptionCatcher",
                    "-Xfrontend", "-import-module", "-Xfrontend", "UIKit",
                ]),
            ]
        ),

        .target(
            name: "pass",
            dependencies: [
                "passKit",
                "PassResources",
                .product(name: "Base32", package: "Base32"),
                .product(name: "OneTimePassword", package: "OneTimePassword"),
                .product(name: "KeychainAccess", package: "KeychainAccess"),
                .product(name: "SwiftyUserDefaults", package: "SwiftyUserDefaults"),
                .product(name: "FavIcon", package: "FavIcon"),
                .product(name: "ObjectiveGit", package: "objective-git-swift-package"),
                .product(name: "SVProgressHUD", package: "SVProgressHUD"),
                .product(name: "YubiKit", package: "yubikit-ios"),
            ],
            path: "pass",
            exclude: [
                "Info.plist",
                "Assets.xcassets",
                "pass.entitlements",
                "passBeta.entitlements",
                "Helpers/Objective-CBridgingHeader.h",
                "Base.lproj",
                "en.lproj/Intents.intentdefinition",
                "en.lproj/Main.strings",
                "de.lproj/Main.strings",
                "it.lproj/Main.strings",
                "de.lproj/Intents.strings",
                "it.lproj/Intents.strings",
                // Legacy UIKit screens replaced by pass/UI; deleted once the SwiftUI rewrite is verified.
                "Controllers/AboutRepositoryTableViewController.swift",
                "Controllers/AboutTableViewController.swift",
                "Controllers/AddPasswordTableViewController.swift",
                "Controllers/AdvancedSettingsTableViewController.swift",
                "Controllers/AutoCellHeightUITableViewController.swift",
                "Controllers/BasicStaticTableViewController.swift",
                "Controllers/CommitLogsTableViewController.swift",
                "Controllers/EditPasswordTableViewController.swift",
                "Controllers/GeneralSettingsTableViewController.swift",
                "Controllers/GitConfigSettingsTableViewController.swift",
                "Controllers/GitRepositorySettingsTableViewController.swift",
                "Controllers/OpenSourceComponentsTableViewController.swift",
                "Controllers/PGPKeyArmorImportTableViewController.swift",
                "Controllers/PGPKeyFIleImportTableViewController.swift",
                "Controllers/PGPKeyURLImportTableViewController.swift",
                "Controllers/PasswordDetailTableViewController.swift",
                "Controllers/PasswordEditorTableViewController.swift",
                "Controllers/PasswordNavigationViewController.swift",
                "Controllers/RawPasswordViewController.swift",
                "Controllers/SSHKeyArmorImportTableViewController.swift",
                "Controllers/SSHKeyFileImportTableViewController.swift",
                "Controllers/SSHKeyURLImportTableViewController.swift",
                "Controllers/SettingsSplitViewController.swift",
                "Controllers/SettingsTableViewController.swift",
                "Controllers/SpecialThanksTableViewController.swift",
                "Views/FillPasswordTableViewCell.swift",
                "Views/LabelTableViewCell.swift",
                "Views/PasswordDetailTitleTableViewCell.swift",
                "Views/PasswordGeneratorUISlider.swift",
                "Views/PasswordGeneratorUISwitch.swift",
                "Views/PasswordTableViewCell.swift",
                "Views/SliderTableViewCell.swift",
                "Views/SwitchTableViewCell.swift",
                "Views/TextFieldTableViewCell.swift",
                "Views/TextViewTableViewCell.swift",
                "Views/UICodeHighlightingLabel.swift",
                "Views/UILocalizedLabel.swift",
                "Services/PasswordNavigationDataSource.swift",
                "Views/FillPasswordTableViewCell.xib",
                "Views/LabelTableViewCell.xib",
                "Views/PasswordDetailTitleTableViewCell.xib",
                "Views/SliderTableViewCell.xib",
                "Views/SwitchTableViewCell.xib",
                "Views/TextFieldTableViewCell.xib",
                "Views/TextViewTableViewCell.xib",
            ],
            resources: [
                .process("en.lproj/Localizable.strings"),
                .process("en.lproj/Localizable.stringsdict"),
                .process("en.lproj/InfoPlist.strings"),
                .process("de.lproj/Localizable.strings"),
                .process("de.lproj/Localizable.stringsdict"),
                .process("de.lproj/InfoPlist.strings"),
                .process("it.lproj/Localizable.strings"),
                .process("it.lproj/Localizable.stringsdict"),
                .process("it.lproj/InfoPlist.strings"),
            ],
            swiftSettings: [
                .unsafeFlags([
                    "-Xfrontend", "-import-module", "-Xfrontend", "UIKit",
                    "-import-objc-header", "../pass/Helpers/Objective-CBridgingHeader.h",
                ]),
            ],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-ObjC"]),
                // Linking against an SDK older than iOS 26 makes the system fall back to the pre-Liquid-Glass
                // chrome, and xtool links with the deployment target as the SDK version.
                .unsafeFlags(["-Xlinker", "-platform_version", "-Xlinker", "ios", "-Xlinker", "17.0", "-Xlinker", "26.0"]),
            ]
        ),

        // The Xcode extension target is storyboard based, so this one swaps in a SwiftUI list and
        // symlinks the storyboard-free sources from passAutoFillExtension.
        .target(
            name: "passAutoFillExtension",
            dependencies: ["passKit"],
            path: "Packaging/AutoFillExtension",
            swiftSettings: [
                .unsafeFlags(["-Xfrontend", "-import-module", "-Xfrontend", "UIKit"]),
            ],
            linkerSettings: [
                // xtool links the extension from an archive and sets _NSExtensionMain as the entry point, so
                // nothing references the principal class and the linker would drop all of its code.
                .unsafeFlags(["-Xlinker", "-ObjC"]),
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
