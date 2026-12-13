{
  description = "Build and install pass for iOS from Linux with xtool";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    yubikit-ios = {
      url = "github:Yubico/yubikit-ios/4.7.0";
      flake = false;
    };
    onetimepassword = {
      url = "github:mssun/OneTimePassword/8d59e4abba762d0f1e9aed161081f7b3fe21daa0";
      flake = false;
    };
    gopenpgp = {
      url = "github:mssun/gopenpgp/v2.10.0-passforios";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      gopenpgp,
      yubikit-ios,
      onetimepassword,
      ...
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: rec {
        # Needs the iOS SDK that `xtool sdk install` put into ~/.config/swiftpm, so this is a
        # script to run rather than a sandboxed derivation.
        build-gopenpgp = pkgs.writeShellApplication {
          name = "build-gopenpgp";
          runtimeInputs = [
            pkgs.go
            pkgs.git
            pkgs.coreutils
          ];
          text = ''
            export GOPENPGP_SRC=${gopenpgp}
            export CC_APPLE=${pkgs.llvmPackages.clang-unwrapped}/bin/clang
            export LD64=${pkgs.lld}/bin/ld64.lld
            exec ${./scripts/gopenpgp_build_xtool.sh}
          '';
        };
        default = build-gopenpgp;

        # Upstream's test target points at "Yubikit/YubiKitTests", which does not exist on a
        # case-sensitive filesystem and makes SwiftPM reject the package; drop the tests.
        # xtool builds through a wrapper package with automatic resolution disabled, which
        # SwiftPM refuses for transitive branch dependencies: pin Base32 to its commit instead.
        onetimepassword-patched = pkgs.runCommand "onetimepassword-patched" { } ''
          cp -r ${onetimepassword} $out
          chmod u+w $out $out/Package.swift
          sed -i 's|.branch("1.1.2+spm")|.revision("d185e44c8b355d34d5c6c6ad502c60cba4599f69")|' $out/Package.swift
        '';

        yubikit-ios-patched = pkgs.runCommand "yubikit-ios-patched" { } ''
          cp -r ${yubikit-ios} $out
          chmod u+w $out $out/Package.swift
          sed -i '/\.testTarget(/,/Yubikit\/YubiKitTests"),/d' $out/Package.swift
          # The app links with -ObjC so YubiKit's UIDevice category survives dead stripping, which
          # also keeps YubiKit's bundled copy of MF_Base32Codec and clashes with the Base32 package.
          sed -i 's|path: "YubiKit/YubiKit",|path: "YubiKit/YubiKit",\n            exclude: ["ThirdParties/MF_Base32Additions.m"],|' $out/Package.swift
        '';
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.go
            pkgs.libimobiledevice
            pkgs.usbmuxd
          ];
          # Appended so a patched xtool/swift from the system profile wins when present.
          shellHook = ''
            mkdir -p Packaging
            ln -sfn ${self.packages.${pkgs.stdenv.hostPlatform.system}.yubikit-ios-patched} Packaging/yubikit-ios
            ln -sfn ${self.packages.${pkgs.stdenv.hostPlatform.system}.onetimepassword-patched} Packaging/OneTimePassword
            export PATH="$PATH:${pkgs.xtool}/bin:${pkgs.swift}/bin"
            # The signer opens binaries read-write; the read-only ObjectivePGP xcframework would fail it.
            chmod -R u+w .build/checkouts/ObjectivePGP/Frameworks .build/out/Products/*/ObjectivePGP.framework 2>/dev/null || true
            if [ ! -d go/dist/Gopenpgp.xcframework ]; then
              echo "go/dist/Gopenpgp.xcframework is missing: run 'nix run .#build-gopenpgp' once"
            fi
          '';
        };
      });
    };
}
