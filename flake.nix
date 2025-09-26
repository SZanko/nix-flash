{
  description = "A Nix-flake-based Java development environment";

  inputs = {
    #nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
    nixpkgs.url = "github:nixos/nixpkgs/nixos-25.05";
  };

  outputs = inputs:
    let
      javaVersion = 11; # Change this value to update the whole stack

      supportedSystems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forEachSupportedSystem = f: inputs.nixpkgs.lib.genAttrs supportedSystems (system: f {
        pkgs = import inputs.nixpkgs {
          inherit system;
          overlays = [ inputs.self.overlays.default ];
        };
      });
    in
      {
      overlays.default = final: prev:
        let
          jdk = prev."jdk${toString javaVersion}";
        in
          {
          inherit jdk;
          maven = prev.maven.override { jdk_headless = jdk; };
          gradle = prev.gradle.override { java = jdk; };
          lombok = prev.lombok.override { inherit jdk; };

          ant = prev.ant.overrideAttrs (old: {
            nativeBuildInputs = (old.nativeBuildInputs or []) ++ [ prev.makeWrapper ];
            postFixup = (old.postFixup or "") + ''
            wrapProgram $out/bin/ant \
              --set JAVA_HOME ${jdk} \
              --set NIX_JVM ${jdk}/bin/java
            '';
          });
        };

      devShells = forEachSupportedSystem ({ pkgs }: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            gcc
            gradle
            jdk
            maven
            ncurses
            patchelf
            zlib
            ant
          ];

          shellHook =
            let
              loadLombok = "-javaagent:${pkgs.lombok}/share/java/lombok.jar";
              prev = "\${JAVA_TOOL_OPTIONS:+ $JAVA_TOOL_OPTIONS}";
            in
              ''
              export JAVA_TOOL_OPTIONS="${loadLombok}${prev}"
            '';
        };
      });

      packages = forEachSupportedSystem ({ pkgs }: rec {
        royale-version = "0.9.12";

        royale-compiler = pkgs.maven.buildMavenPackage rec {
          pname = "Apache Royale Compiler";
          version = royale-version;
          src = pkgs.fetchFromGitHub {
            owner = "apache";
            repo = "royale-compiler";
            rev = "apache-royale-${royale-version}";
            hash = "sha256-ZjKyf+9jAfJN0KjMlzarNeswEyeuFbD28ZjJuPDyR9Y=";
          };
          meta = with pkgs.lib; {
            description = "Apache Royale Compiler";
            homepage = "https://royale.apache.org/ ";
            license = licenses.asl20;
          };

          nativeBuildInputs = with pkgs; [
            makeWrapper
            jdk
          ];

          mvnHash = "sha256-kLpjMj05uC94/5vGMwMlFzLKNFOKeyNvq/vmB6pHTAo=";

          installPhase = ''
            runHook preInstall

            mkdir -p $out/bin $out/share/royale-compiler
            install -Dm644 royale-compiler/target/jd-cli.jar $out/share/jd-cli

            makeWrapper ${pkgs.jdk}/bin/java $out/bin/jd-cli \
            --add-flags "-jar $out/share/jd-cli/jd-cli.jar"

            runHook postInstall
          '';


        };

        royale-asjs = pkgs.maven.buildMavenPackage rec {
          pname = "Apache Royale ASJS";
          version = royale-version;
          src = pkgs.fetchFromGitHub {
            owner = "apache";
            repo = "royale-asjs";
            rev = "apache-royale-${royale-version}";
            hash = "sha256-/JR0Lu3k9cxhQYgfMkBXafN2++T2gWy+MniVplPT+4w=";
          };
          mvnHash = "sha256-kLpjMj05uC94/5vGMwMlFzLKNFOKeyNvq/vmB6pHTAo=";


          installPhase = ''
          runHook preInstall

          # copy generated jar file(s) to an appropriate location in $out
          install -Dm644 build/foo.jar $out/share/java/foo.jar

          runHook postInstall
          '';
        };
      });
    };
}
